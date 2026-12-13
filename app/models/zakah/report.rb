# The Zakah page and assistant use the same valuation from the hawl walk.
# The report reads and never writes a zakah table (project.md D4).
class Zakah::Report
  attr_reader :user, :today, :setting, :rules, :prices, :hawl, :net, :comparison, :result

  def initialize(user, today: Date.current, import_prices: false)
    @user = user
    @today = today
    @setting = user.zakah_setting_or_default
    @rules = setting.rules
    @net_wealth = Zakah::NetWealth.new(user, rules: rules)
    @import_prices = import_prices
    evaluate
  end

  def breakdown = hawl.valuation_breakdown
  def nisab = hawl.valuation_nisab
  def valued_on = hawl.complete ? hawl.anniversary_on : today

  def difference_from_nisab
    net.net.amount - nisab.threshold if comparison.status != :incomplete
  end

  def hawl_history
    return unless hawl.start_breakdown

    @hawl_history ||= Zakah::Hawl.history_check(hawl.start_breakdown, on: hawl.confirmed_start_on || hawl.found_start_on)
  end

  # The completed years as Zakah::Report::Year, newest first: the recorded
  # rows, and above them the oldest completed year with no row, worked out on
  # the read, unless a row is unknown (project.md D6). The rows are read once,
  # and the running cycle walks from the same read.
  def years = @years ||= [ provisional_year, *rows.map { |row| Year.recorded(row) } ].compact

  def calendar = @calendar ||= Zakah::Calendar.for(rules.hawl.value.fetch(:calendar))

  # Whether a visit could change what Zakah::YearRecorder finds: a completed
  # year has no row, or an unknown row is older than the newest zakah answer.
  # Never while an account was never asked about, or while the prices of the
  # year the recorder walks first are importing or waiting to retry
  # (docs/design-zakah/completed-years.md). Queues and claims nothing.
  def needs_recording?
    return false unless provisional_year || unknown_row_behind_answers?
    return false if never_asked_accounts?

    prices = first_year_to_record&.then { |range| Zakah::PriceHistory.new(@net_wealth, today: today).range_status(range) }
    !(prices&.importing || prices&.retry_at)
  end

  private
    def rows = @rows ||= user.zakah_years.order(anniversary_on: :desc).to_a

    def unknown_row_behind_answers?
      answered_at = [ user.zakah_setting&.updated_at, ZakahAccountSetting.where(user: user).maximum(:updated_at) ].compact.max
      answered_at.present? && rows.any? { |row| row.outcome_unknown? && row.updated_at < answered_at }
    end

    def never_asked_accounts?
      user.accessible_accounts.visible.where.not(id: ZakahAccountSetting.where(user: user).select(:account_id)).exists?
    end

    # The dates of the year the recorder walks first: the oldest unknown row,
    # else the provisional year. Nil when the start of that year isn't known.
    def first_year_to_record
      row = rows.select(&:outcome_unknown?).last
      return provisional_year&.then { |year| year.start_on..year.anniversary_on } unless row

      start_on = row.start_on || Zakah::Hawl.new(user, net_wealth: @net_wealth, saved_before: row.anniversary_on,
                                                       saved_years: rows).saved_start_on
      start_on..row.anniversary_on if start_on && start_on < row.anniversary_on
    end

    def newest_unknown_row = rows.first&.outcome_unknown? ? rows.first : nil

    # The running cycle's year once it has completed from a confirmed start:
    # the oldest with no row, as the walk starts after the latest row. None
    # while any row is unknown, as nothing is recorded after it.
    def provisional_year
      return if rows.any?(&:outcome_unknown?) || !hawl.complete

      Year.new(anniversary_on: hawl.anniversary_on, start_on: hawl.confirmed_start_on,
               outcome: Zakah::YearRecorder::OUTCOMES.fetch(result.status).to_sym, due: result.due, paid_on: nil,
               record: nil, currency: user.family.primary_currency_code, provisional: true)
    end

    # While the newest row is unknown, the running cycle stays on that year,
    # walked as the recorder walks it again, not from its anniversary.
    def walk_options
      row = newest_unknown_row
      return {} unless row

      row.start_on ? { start_on: row.start_on } : { saved_before: row.anniversary_on }
    end

    def evaluate
      walk = Zakah::Hawl.new(user, net_wealth: @net_wealth, saved_years: rows, **walk_options)
      if @import_prices
        @prices = Zakah::PriceHistory.new(@net_wealth, today: today,
                                          valued_on: [ walk.saved_anniversary_on || today, today ].min,
                                          hawl_start_on: walk.saved_start_on || Zakah::PriceHistory.recent_start(today))
                                     .import_if_missing
      end
      @hawl = walk.status(today)
      @net = Zakah::Calculator.net(breakdown, rules: rules)
      @comparison = Zakah::Calculator.compare(net: net.net, nisab: nisab)
      @result = Zakah::Calculator.result(hawl: hawl, comparison: comparison, net: net.net, rules: rules)
    end
end
