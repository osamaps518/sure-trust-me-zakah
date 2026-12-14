# The hawl can need quotes outside normal account sync windows. Queue those
# imports without calling the provider from the page.
class Zakah::PriceHistory
  # Cap how long the page shows "preparing" if the job stalls.
  PENDING_TTL = 15.minutes
  # Back off between page loads when the provider couldn't fill a range.
  RETRY_AFTER = 6.hours

  # importing: a queued import will fill a missing window. retry_at: when a
  # page load may queue again the windows a failed import left missing.
  Status = Data.define(:importing, :retry_at) do
    def initialize(importing: false, retry_at: nil)
      super
    end
  end

  attr_reader :user, :today

  def self.recent_start(today) = today - 1.year

  def initialize(net_wealth, today:, valued_on: today, hawl_start_on: nil)
    @net_wealth = net_wealth
    @user = net_wealth.user
    @today = today
    @valued_on = valued_on
    @hawl_start_on = hawl_start_on
  end

  # The families estimate is best effort: a missing food-pack rate is queued
  # with the rest but never shows prices as preparing or failed.
  def import_if_missing
    missing = missing_windows
    enqueue([ *missing, missing_food_window(@valued_on, currency) ].compact.uniq)
    status(missing)
  end

  # Queues the food-pack rate into currency (a code) on the Date on, when no
  # stored rate covers it: a recorded year's families estimate, priced on its
  # anniversary in its own currency. Shows nothing as preparing or failed.
  def import_food_if_missing(on:, currency:)
    enqueue([ missing_food_window(on, currency) ].compact)
  end

  def missing? = missing_windows.any?

  # Queues an import of every day in range (Dates) with a stored price
  # missing: gold, silver and the rates the user's accounts need for it,
  # including a holding's rate on a balance row carried into the range's
  # first days. Imports pass clear_cache: true and claim their own keys, apart
  # from a page load's. Returns the range's Status (journey.md D4).
  def import_range_if_missing(range)
    missing = range_missing_windows(range)
    enqueue(missing, clear_cache: true)
    status(missing, clear_cache: true)
  end

  # The Status import_range_if_missing would return, without queueing or
  # claiming anything.
  def range_status(range) = status(range_missing_windows(range), clear_cache: true)

  # Whether a day in range (Dates) has no stored price, by the check
  # import_range_if_missing made, so it holds when that import couldn't be
  # queued too.
  def range_missing?(range) = range_missing_windows(range).any?

  private
    def family = user.family

    def currency = family.primary_currency_code

    def recent_start = @recent_start ||= self.class.recent_start(today)

    def rate_dates
      @rate_dates ||= Hash.new { |pairs, pair| pairs[pair] = Set.new }.tap do |dates|
        Zakah::MetalPrice::METALS.each_value do |code|
          next if code == currency

          dates[[ code, currency ]].merge(recent_start..today)
          dates[[ code, currency ]] << @valued_on if @valued_on < recent_start
        end
        merge_rate_dates(dates, @net_wealth.rate_windows_between(recent_start, today))
        [ @valued_on, @hawl_start_on ].compact.uniq.each do |date|
          merge_rate_dates(dates, @net_wealth.rate_windows_on(date)) if date < recent_start
        end
      end
    end

    def merge_rate_dates(dates, windows)
      windows.each do |pair, ranges|
        ranges.each { |range| dates[pair].merge(range) }
      end
    end

    def range_rate_dates(range)
      Hash.new { |pairs, pair| pairs[pair] = Set.new }.tap do |dates|
        Zakah::MetalPrice::METALS.each_value do |code|
          dates[[ code, currency ]].merge(range) unless code == currency
        end
        merge_rate_dates(dates, @net_wealth.rate_windows_between(range.begin, range.end))
      end
    end

    # Keep a year for the hawl walk. Older import targets only need their
    # own quote lookback, even when the saved start is decades ago.
    def windows = @windows ||= group_windows(rate_dates, recent_start..today)

    # Dates inside span share one import of span; each earlier date gets its
    # own, with the quote lookback before it.
    def group_windows(rate_dates, span)
      rate_dates.flat_map do |pair, dates|
        dates.group_by { |date| date < span.begin ? date..date : span }.map do |range, needed_dates|
          [ [ *pair, range.begin - Zakah::Rates::LOOKBACK_DAYS, range.end ], needed_dates ]
        end
      end.to_h
    end

    def missing_windows = missing_in(rate_dates, windows)

    def range_missing_windows(range)
      @range_missing_windows ||= Hash.new do |windows, dates_range|
        dates = range_rate_dates(dates_range)
        windows[dates_range] = missing_in(dates, group_windows(dates, dates_range))
      end
      @range_missing_windows[range]
    end

    def missing_in(rate_dates, windows)
      rates = Zakah::Rates.load(rate_dates.transform_values { |dates| dates.map { |date| date..date } })
      windows.filter_map do |window, dates|
        from, to = window
        window if dates.any? { |date| rates.find_or_fetch_rate(from: from, to: to, date: date).nil? }
      end
    end

    # The families estimate prices its food pack on the day it values, in the
    # zakah's currency.
    def missing_food_window(on, to)
      from = Zakah::FamilyFood::COST_CURRENCY
      return if from == to

      rates = Zakah::Rates.load({ [ from, to ] => [ on..on ] })
      return if rates.find_or_fetch_rate(from: from, to: to, date: on)

      [ from, to, on - Zakah::Rates::LOOKBACK_DAYS, on ]
    end

    def status(missing, clear_cache: false)
      return Status.new if missing.empty?

      keys = ->(kind) { missing.map { |window| key(kind, window, clear_cache) } }
      return Status.new(importing: true) if Rails.cache.read_multi(*keys.(:pending)).any?

      attempts = Rails.cache.read_multi(*keys.(:attempt)).values
      Status.new(retry_at: attempts.map { |attempt| attempt.fetch(:retry_at) }.min)
    end

    def enqueue(missing, clear_cache: false)
      claimed = []
      token = SecureRandom.uuid
      missing.each do |window|
        attempt = { token: token, retry_at: Time.current.utc + RETRY_AFTER }
        next unless Rails.cache.write(key(:attempt, window, clear_cache), attempt, expires_in: RETRY_AFTER, unless_exist: true)

        claimed << window
        Rails.cache.write(key(:pending, window, clear_cache), token, expires_in: PENDING_TTL)
      end
      return if claimed.empty?

      imports = claimed.map do |window|
        from, to, start_date, end_date = window
        request = { from: from, to: to, start_date: start_date, end_date: end_date, pending_key: key(:pending, window, clear_cache) }
        clear_cache ? request.merge(clear_cache: true) : request
      end
      enqueued = Zakah::PriceHistoryImportJob.perform_later(family, imports, token)
    rescue StandardError => error
      Rails.logger.error("Zakah price history could not be queued: #{error.class}: #{error.message}")
    ensure
      unless enqueued
        claimed.each do |window|
          pending_key = key(:pending, window, clear_cache)
          attempt_key = key(:attempt, window, clear_cache)
          Rails.cache.delete(pending_key) if Rails.cache.read(pending_key) == token
          Rails.cache.delete(attempt_key) if Rails.cache.read(attempt_key)&.fetch(:token) == token
        end
      end
    end

    # A clear_cache import claims keys of its own, so a page load's plain
    # claim on the same window can't hold it back.
    def key(kind, window, clear_cache = false)
      [ "zakah_price_history", kind, *window, *("clear_cache" if clear_cache) ].join(":")
    end
end
