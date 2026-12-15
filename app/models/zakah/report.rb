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
  def self.left_out_accounts(settings, rules) = left_out_treatments(settings, rules).keys

  # Those accounts, each with its ruling: :review or :pure_gold_weight.
  def self.left_out_treatments(settings, rules)
    settings.reject(&:included)
            .to_h { |setting| [ setting.account, Zakah::Classification.treatment(setting.account, setting.asset_kind, rules) ] }
            .select { |_, treatment| treatment.in?(%i[review pure_gold_weight]) }
  end

  # Whether a ZakahYear holds the years after it back: it is unknown, and the
  # user's stored start, under the ZakahSetting given, isn't confirmed and
  # later than its anniversary (docs/adr-zakah/ADR-0019).
  def self.holds_back?(year, setting)
    year.outcome_unknown? && !(setting.hawl_confirmed_at.present? && setting.hawl_start_on&.after?(year.anniversary_on))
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
  # the read, unless an unknown row holds the years after it back (project.md
  # D6, docs/adr-zakah/ADR-0019). The rows are read once,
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
  # to lead with, which happens only while an unknown row holds the years
  # after it back, is :incomplete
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
  # :earlier_year_unknown, on the anniversary of the oldest unknown row that
  # holds the years after it back.
  def blockers
    return [] unless state == :incomplete
    return [ Zakah::Gap.new(reason: :earlier_year_unknown, on: oldest_holding_row.anniversary_on) ] if result.status == :due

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

  # The meaning the card's Confirm this date sends with the date found:
  # :correct when that date is on or before the latest recorded anniversary,
  # else :new_hawl; nil when no date is found
  # (docs/design-zakah/completed-years.md).
  def confirm_meaning
    found_on = hawl.found_start_on or return
    latest = rows.first

    latest && found_on <= latest.anniversary_on ? :correct : :new_hawl
  end

  # How many families the headline year's amount could feed, priced on its
  # anniversary (Zakah::FamilyFood); nil outside :year_due.
  def family_food
    return @family_food if defined?(@family_food)

    @family_food = headline_year && Zakah::FamilyFood.for(headline_year.due, on: headline_year.anniversary_on)
  end

  # From today's answers: the madhab's name; how many accounts are ticked,
  # debts and exempt ones included, and of how many the user can see; the
  # accounts never asked about; and the accounts left out, alone or with their
  # rulings. A recorded Year gives the madhab, the ticked count and the
  # accounts left out from its record.
  def madhab_name = self.class.madhab_name(rules.key, setting.custom_madhab_name)

  def counted_accounts_count = breakdown.lines.size

  def visible_accounts_count = user.accessible_accounts.visible.count

  def never_asked_accounts = @never_asked_accounts ||= self.class.never_asked_accounts(user)

  def left_out_accounts = left_out_treatments.keys

  def left_out_treatments
    @left_out_treatments ||= self.class.left_out_treatments(
      ZakahAccountSetting.accessible_for(user).visible.merge(Account.alphabetically).preload(account: :accountable), rules
    )
  end

  # Whether a visit could change what Zakah::YearRecorder finds: a year it
  # would walk has prices neither importing nor waiting to retry. Those years
  # are the provisional year, and each unknown row older than the newest
  # zakah answer that the recorder reaches: every one that holds nothing
  # back, and the oldest that does, standing for the rows after it. Never
  # while an account was never asked about
  # (docs/design-zakah/completed-years.md). Queues and claims nothing.
  def needs_recording?
    years = years_to_record
    return false if years.empty? || never_asked_accounts.any?

    history = Zakah::PriceHistory.new(@net_wealth, today: today)
    years.any? do |range|
      prices = range && history.range_status(range)
      !(prices&.importing || prices&.retry_at)
    end
  end

  private
    def rows = @rows ||= user.zakah_years.order(anniversary_on: :desc).to_a

    # The dates of each year needs_recording? checks, nil for one whose start
    # isn't known.
    def years_to_record
      answered_at = [ user.zakah_setting&.updated_at, ZakahAccountSetting.where(user: user).maximum(:updated_at) ].compact.max
      behind = ->(row) { answered_at.present? && row.updated_at < answered_at }
      holding, freed = rows.select(&:outcome_unknown?).reverse.partition { |row| holds_back?(row) }
      rechecks = freed.select(&behind)
      rechecks << holding.first if holding.any?(&behind)

      ranges = rechecks.map { |row| dates_of(row) }
      provisional_year ? [ provisional_year.start_on..provisional_year.anniversary_on, *ranges ] : ranges
    end

    # A row's dates, from its start or, for a row saved before the record
    # existed, from the start before it. Nil when that start isn't known.
    def dates_of(row)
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

    def oldest_holding_row = rows.reverse.find { |row| holds_back?(row) }

    def holds_back?(row) = self.class.holds_back?(row, setting)

    # The running cycle's year once it has completed from a confirmed start:
    # the oldest with no row, as the walk starts after the latest row. None
    # while an unknown row holds the years after it back, as nothing is
    # recorded after it.
    def provisional_year
      return if rows.any? { |row| holds_back?(row) } || !hawl.complete

      Year.new(anniversary_on: hawl.anniversary_on, start_on: hawl.confirmed_start_on,
               outcome: Zakah::YearRecorder::OUTCOMES.fetch(result.status).to_sym, due: result.due, paid_on: nil,
               record: nil, currency: user.family.primary_currency_code, provisional: true, created_at: nil, headline: true)
    end

    # While the newest row is unknown and holds the years after it back, the
    # running cycle stays on that year, walked as the recorder walks it
    # again, not from its anniversary.
    def walk_options
      row = rows.first
      return {} unless row && holds_back?(row)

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
