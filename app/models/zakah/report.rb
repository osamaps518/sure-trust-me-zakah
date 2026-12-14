# The Zakah page and assistant use the same valuation from the hawl walk.
# The report reads and never writes a zakah table (project.md D4).
class Zakah::Report
  # How long a recorded due year leads the card, in days of the family's time
  # zone from the day its row was written (docs/adr-zakah/ADR-0015).
  HEADLINE_DAYS = 28

  attr_reader :user, :today, :setting, :rules, :prices, :hawl, :net, :comparison, :result

  # The name of a madhab by its key, or for "custom" the user's own rules'
  # name, "My rules" when it has none.
  def self.madhab_name(key, custom_name)
    return I18n.t("zakah.madhabs.names.#{key}") unless key == Zakah::Madhab::CUSTOM

    custom_name.presence || I18n.t("zakah.madhabs.default_custom_name")
  end

  # The visible accounts the user can open that have no answer in the
  # accounts form: never asked about (docs/adr-zakah/ADR-0011).
  def self.never_asked_accounts(user)
    user.accessible_accounts.visible.alphabetically
        .where.not(id: ZakahAccountSetting.where(user: user).select(:account_id)).to_a
  end

  # The accounts of the given ZakahAccountSettings that are unticked and
  # whose ruling under rules is "review" or needs a gold weight: left out
  # (journey.md D9).
  def self.left_out_accounts(settings, rules)
    settings.reject(&:included).filter_map do |setting|
      treatment = Zakah::Classification.treatment(setting.account, setting.asset_kind, rules)
      setting.account if treatment.in?(%i[review pure_gold_weight])
    end
  end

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

  def hawl_history
    return unless hawl.start_breakdown

    @hawl_history ||= Zakah::Hawl.history_check(hawl.start_breakdown, on: hawl.confirmed_start_on || hawl.found_start_on)
  end

  # The completed years as Zakah::Report::Year, newest first: the recorded
  # rows, and above them the oldest completed year with no row, worked out on
  # the read, unless a row is unknown (project.md D6). The rows are read once,
  # and the running cycle walks from the same read. Recalculate is offered on
  # each row with no paid year from it on.
  def years
    @years ||= begin
      paid_from = false
      recorded = rows.map do |row|
        paid_from ||= row.paid?
        Year.recorded(row, headline: headline_time?(row), recalculable: !paid_from)
      end
      [ provisional_year, *recorded ].compact
    end
  end

  def calendar = @calendar ||= Zakah::Calendar.for(rules.hawl.value.fetch(:calendar))

  # The one state the card leads with: the first of these that applies, in
  # this order (docs/adr-zakah/ADR-0014). A due running cycle with no year
  # to lead with, which happens only while a row is unknown, is :incomplete
  # (docs/design-zakah/the-card.md).
  def state
    @state ||= if headline_year then :year_due
    elsif breakdown.total_gaps.include?(Zakah::NetWealth::NO_ACCOUNTS_CHOSEN) then :setup
    elsif hawl.reset then :reset
    elsif hawl.found_start_on && hawl.confirmed_start_on.nil? then :start_found
    elsif result.status.in?(%i[incomplete due]) then :incomplete
    elsif result.status == :below_nisab then :below_nisab
    else :hawl_running
    end
  end

  # The year the card leads with: the newest unpaid due year in its headline
  # time (docs/adr-zakah/ADR-0015). Nil when none is.
  def headline_year
    return @headline_year if defined?(@headline_year)

    @headline_year = years.find { |year| year.headline? && year.status == :due }
  end

  # Days until the anniversary, in :hawl_running; else nil.
  def days_left = ((hawl.anniversary_on - today).to_i if state == :hawl_running)

  # The nisab minus the net, as Money, in :below_nisab; else nil.
  def amount_to_nisab = (nisab.threshold - net.net.amount if state == :below_nisab)

  # The running cycle's net times the rate, in :hawl_running while the net is
  # at or above nisab; else nil. Not final until the anniversary.
  def amount_so_far
    return unless state == :hawl_running && comparison.status == :at_or_above_nisab

    Zakah::Calculator.due_amount(net.net.amount, rules)
  end

  # In :incomplete, the Zakah::Gaps that block the result, in order; else
  # empty. A day the walk couldn't compare is left out when it is today, so
  # its cause leads. In the case with no year to lead with, the one gap is
  # :earlier_year_unknown, on the oldest unknown row's anniversary.
  def blockers
    return [] unless state == :incomplete
    return [ Zakah::Gap.new(reason: :earlier_year_unknown, on: oldest_unknown_row.anniversary_on) ] if result.status == :due

    result.gaps.reject { |gap| gap.reason == :hawl_day_unknown && gap.on == today }
  end

  def blocker = blockers.first

  # The year in years the blocker names, whose Recalculate may be its way
  # out: the unknown year later years wait for, or the year that ended the
  # day before nisab was reached on its lost anniversary. Nil for any other
  # blocker (docs/design-zakah/the-card.md).
  def blocker_year
    on = case blocker&.reason
    when :earlier_year_unknown then blocker.on
    when :nisab_on_lost_anniversary then blocker.on - 1
    end
    years.find { |year| year.anniversary_on == on } if on
  end

  # How many families the headline year's amount could feed, priced on its
  # anniversary (Zakah::FamilyFood); nil outside :year_due.
  def family_food
    return @family_food if defined?(@family_food)

    @family_food = headline_year && Zakah::FamilyFood.for(headline_year.due, on: headline_year.anniversary_on)
  end

  # From today's answers: the madhab's name; how many accounts are ticked,
  # debts and exempt ones included; the accounts never asked about; and the
  # accounts left out. A recorded Year gives the first, second and last from
  # its record.
  def madhab_name = self.class.madhab_name(rules.key, setting.custom_madhab_name)

  def counted_accounts_count = breakdown.lines.size

  def never_asked_accounts = @never_asked_accounts ||= self.class.never_asked_accounts(user)

  def left_out_accounts
    @left_out_accounts ||= self.class.left_out_accounts(
      ZakahAccountSetting.accessible_for(user).visible.merge(Account.alphabetically).preload(account: :accountable), rules
    )
  end

  # Whether a visit could change what Zakah::YearRecorder finds: a completed
  # year has no row, or an unknown row is older than the newest zakah answer.
  # Never while an account was never asked about, or while the prices of the
  # year the recorder walks first are importing or waiting to retry
  # (docs/design-zakah/completed-years.md). Queues and claims nothing.
  def needs_recording?
    return false unless provisional_year || unknown_row_behind_answers?
    return false if never_asked_accounts.any?

    prices = first_year_to_record&.then { |range| Zakah::PriceHistory.new(@net_wealth, today: today).range_status(range) }
    !(prices&.importing || prices&.retry_at)
  end

  private
    def rows = @rows ||= user.zakah_years.order(anniversary_on: :desc).to_a

    def unknown_row_behind_answers?
      answered_at = [ user.zakah_setting&.updated_at, ZakahAccountSetting.where(user: user).maximum(:updated_at) ].compact.max
      answered_at.present? && rows.any? { |row| row.outcome_unknown? && row.updated_at < answered_at }
    end

    # The dates of the year the recorder walks first: the oldest unknown row,
    # else the provisional year. Nil when the start of that year isn't known.
    def first_year_to_record
      row = oldest_unknown_row
      return provisional_year&.then { |year| year.start_on..year.anniversary_on } unless row

      start_on = row.start_on || Zakah::Hawl.new(user, net_wealth: @net_wealth, saved_before: row.anniversary_on,
                                                       saved_years: rows).saved_start_on
      start_on..row.anniversary_on if start_on && start_on < row.anniversary_on
    end

    # Whether a row is in its headline time: written less than HEADLINE_DAYS
    # days ago, counted in days of the family's time zone as today is. A row
    # saved before the record existed (no start_on) never is.
    def headline_time?(row)
      written_on = row.created_at.in_time_zone(user.family.resolved_time_zone).to_date
      row.start_on.present? && today < written_on + HEADLINE_DAYS
    end

    def oldest_unknown_row = rows.select(&:outcome_unknown?).last

    def newest_unknown_row = rows.first&.outcome_unknown? ? rows.first : nil

    # The running cycle's year once it has completed from a confirmed start:
    # the oldest with no row, as the walk starts after the latest row. None
    # while any row is unknown, as nothing is recorded after it.
    def provisional_year
      return if rows.any?(&:outcome_unknown?) || !hawl.complete

      Year.new(anniversary_on: hawl.anniversary_on, start_on: hawl.confirmed_start_on,
               outcome: Zakah::YearRecorder::OUTCOMES.fetch(result.status).to_sym, due: result.due, paid_on: nil,
               record: nil, currency: user.family.primary_currency_code, provisional: true, created_at: nil, headline: true)
    end

    # While the newest row is unknown, the running cycle stays on that year,
    # walked as the recorder walks it again, not from its anniversary.
    def walk_options
      row = newest_unknown_row
      return {} unless row

      row.start_on ? { start_on: row.start_on } : { saved_before: row.anniversary_on }
    end

    # The page's import runs before the walk, which reuses the history it
    # prepared. It queues the running cycle's prices with the food-pack rate
    # for its valuation day, which is a provisional year's anniversary. A
    # recorded year that leads has its own anniversary and currency, so its
    # food-pack rate is queued once the walk shows it leads.
    def evaluate
      walk = Zakah::Hawl.new(user, net_wealth: @net_wealth, saved_years: rows, **walk_options)
      if @import_prices
        history = Zakah::PriceHistory.new(@net_wealth, today: today,
                                          valued_on: [ walk.saved_anniversary_on || today, today ].min,
                                          hawl_start_on: walk.saved_start_on || Zakah::PriceHistory.recent_start(today))
        @prices = history.import_if_missing
      end
      @hawl = walk.status(today)
      @net = Zakah::Calculator.net(breakdown, rules: rules)
      @comparison = Zakah::Calculator.compare(net: net.net, nisab: nisab)
      @result = Zakah::Calculator.result(hawl: hawl, comparison: comparison, net: net.net, rules: rules)
      return unless history && headline_year && !headline_year.provisional?

      history.import_food_if_missing(on: headline_year.anniversary_on, currency: headline_year.currency)
    end
end
