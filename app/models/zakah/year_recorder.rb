# Records a user's completed hawl years: the only code that creates a year's
# row or changes anything in it but paid_on (project.md D6,
# docs/adr-zakah/ADR-0009). Each year is worked out and saved under a lock on
# the user's zakah_settings row, one year per lock, in the family's time zone.
# The row and its record: docs/design-zakah/completed-years.md.
class Zakah::YearRecorder
  # years: the rows written, oldest first. stop: why recording stopped, or
  # nil when no completed year is left to record.
  Result = Data.define(:years, :stop)

  # reason is :prices_importing (retry_at: when the import may be asked for
  # again, nil while it runs), :never_asked (accounts: the visible accounts
  # with no answer) or :unknown (year: the row recorded as unknown).
  Stop = Data.define(:reason, :retry_at, :accounts, :year) do
    def initialize(reason:, retry_at: nil, accounts: [], year: nil) = super
  end

  OUTCOMES = { due: "due", below_nisab: "nothing_due", incomplete: "unknown" }.freeze

  attr_reader :user

  def initialize(user)
    @user = user
  end

  # Re-checks each year recorded as unknown, then records each completed year
  # with no row, oldest first, until none is left or one stops it: its prices
  # are missing (docs/adr-zakah/ADR-0010), an account was never asked about
  # (docs/adr-zakah/ADR-0011), or a row is still unknown. Never removes a
  # row.
  def record_pending
    Time.use_zone(user.family.resolved_time_zone) do
      @today = Date.current
      years = []
      stop = recheck_unknown_years(years) || record_new_years(years)
      Result.new(years: years, stop: stop)
    end
  end

  # For Mark paid: the row of the completed year that ends on anniversary_on,
  # recorded first if it has none. Doesn't wait for accounts never asked
  # about, and lists them in the record (docs/adr-zakah/ADR-0011); waits for
  # prices only while their import runs or couldn't be queued, then counts
  # the days still missing as unchecked (docs/adr-zakah/ADR-0010). Returns the row; a Stop
  # (:prices_importing, or :unknown while a row is unknown); or nil when no
  # completed year with no row ends on that date.
  def record_for_payment(anniversary_on)
    Time.use_zone(user.family.resolved_time_zone) do
      @today = Date.current
      locked { user.zakah_years.find_by(anniversary_on: anniversary_on) || record_next(anniversary_on: anniversary_on, paying: true) }
    end
  end

  private
    attr_reader :today

    # Holds the lock on the user's zakah_settings row, created first if
    # missing, and reads the user afresh under it.
    def locked
      ZakahSetting.create_or_find_by!(user: user).with_lock do
        user.reload
        yield
      end
    end

    # Oldest first, adding each one given an outcome to years. Returns the
    # Stop that ended it, if one did.
    def recheck_unknown_years(years)
      user.zakah_years.outcome_unknown.order(:anniversary_on).ids.each do |id|
        outcome = locked { recheck(id) }
        return outcome if outcome.is_a?(Stop)

        years << outcome if outcome
      end
      nil
    end

    def record_new_years(years)
      loop do
        outcome = locked { record_next }
        return outcome unless outcome.is_a?(ZakahYear)

        years << outcome
      end
    end

    # Walks a year recorded as unknown again from its own start, or, for a
    # row saved before the record existed, as the latest year saved before
    # it. Saves an outcome the row may take: due, or nothing due with no row
    # after it. Otherwise touches the row and returns nil. A Stop leaves the
    # row as it was.
    def recheck(id)
      year = user.zakah_years.outcome_unknown.find_by(id: id)
      return unless year

      walk = year.start_on ? { start_on: year.start_on } : { saved_before: year.anniversary_on }
      outcome = assess(walk, anniversary_on: year.anniversary_on)
      return outcome if outcome.is_a?(Stop)

      if outcome && settles?(year, outcome.fetch(:outcome))
        year.update!(outcome)
        year
      else
        year.touch
        nil
      end
    end

    def settles?(year, outcome)
      case outcome
      when "due" then true
      when "nothing_due" then !user.zakah_years.exists?(anniversary_on: (year.anniversary_on + 1)..)
      else false
      end
    end

    # The next completed year with no row (the one ending on anniversary_on,
    # if given), saved; a Stop, :unknown with the oldest unknown row while
    # there is one; or nil when there is none. paying: as assess takes it.
    def record_next(anniversary_on: nil, paying: false)
      unknown = user.zakah_years.outcome_unknown.order(:anniversary_on).first
      return Stop.new(reason: :unknown, year: unknown) if unknown

      outcome = assess({}, anniversary_on: anniversary_on, paying: paying)
      outcome.is_a?(Hash) ? user.zakah_years.create!(outcome) : outcome
    end

    # Walks the year Zakah::Hawl.new gives with walk_options. Returns its
    # row's attributes once it has completed from a confirmed start (on
    # anniversary_on, if given); a Stop while it waits for prices or answers;
    # nil when no such year has completed, or its hawl broke. paying: true
    # waits for prices only while they import, and not for answers.
    def assess(walk_options, anniversary_on: nil, paying: false)
      net_wealth = Zakah::NetWealth.new(user)
      walk = Zakah::Hawl.new(user, net_wealth: net_wealth, **walk_options)
      start_on = walk.saved_start_on
      ends_on = walk.saved_anniversary_on
      return unless start_on && ends_on && ends_on <= today
      return if anniversary_on && ends_on != anniversary_on

      stop = wait_for_prices(net_wealth, start_on..ends_on, paying: paying) || (wait_for_answers unless paying)
      return stop if stop

      status = walk.status(today)
      attributes_for(status, net_wealth) if status.complete && status.confirmed_start_on == start_on
    end

    # Imports the year's prices if any day has none, and waits while any day
    # still has none. Paying waits only while the import runs, or when none
    # could be asked for (docs/adr-zakah/ADR-0010).
    def wait_for_prices(net_wealth, year, paying:)
      prices = Zakah::PriceHistory.new(net_wealth, today: today).import_range_if_missing(year)
      waits = paying ? prices.importing || (prices.missing && !prices.retry_at) : prices.missing
      Stop.new(reason: :prices_importing, retry_at: prices.retry_at) if waits
    end

    # Waits while a visible account has no answer in the accounts form
    # (docs/adr-zakah/ADR-0011).
    def wait_for_answers
      accounts = never_asked_accounts
      Stop.new(reason: :never_asked, accounts: accounts) if accounts.any?
    end

    def never_asked_accounts
      user.accessible_accounts.visible.alphabetically
          .where.not(id: ZakahAccountSetting.where(user: user).select(:account_id)).to_a
    end

    def attributes_for(status, net_wealth)
      rules = net_wealth.rules
      net = Zakah::Calculator.net(status.valuation_breakdown, rules: rules)
      comparison = Zakah::Calculator.compare(net: net.net, nisab: status.valuation_nisab)
      result = Zakah::Calculator.result(hawl: status, comparison: comparison, net: net.net, rules: rules)

      { anniversary_on: status.anniversary_on, start_on: status.confirmed_start_on,
        outcome: OUTCOMES.fetch(result.status), due_amount: result.due&.amount,
        currency: user.family.primary_currency_code,
        record: record(status, net, result, net_wealth) }
    end

    def record(status, net, result, net_wealth)
      rules = net_wealth.rules
      breakdown = status.valuation_breakdown
      nisab = status.valuation_nisab
      settings = ZakahAccountSetting.accessible_for(user).visible.merge(Account.alphabetically)
                                    .preload(account: :accountable).to_a
      kinds = settings.to_h { |setting| [ setting.account_id, setting.asset_kind ] }
      metals = nisab.metal_values.index_by(&:metal)

      {
        rules: rules_record(rules),
        nisab: { threshold: decimal(nisab.threshold), metal: nisab.basis&.to_s,
                 gold_per_gram: decimal(metals[:gold]&.per_gram), silver_per_gram: decimal(metals[:silver]&.per_gram) },
        figures: { zakatable_total: decimal(breakdown.zakatable_total), debt_deducted: decimal(net.deductible.amount),
                   surplus_used: decimal(net.surplus_applied.amount), net: decimal(net.net.amount) },
        accounts: breakdown.lines.map do |line|
          { name: line.account.name, accountable_type: line.account.accountable_type,
            asset_kind: kinds[line.account.id], treatment: line.treatment&.to_s, value: decimal(line.value) }
        end,
        left_out: left_out(settings, rules),
        never_asked: never_asked_accounts.map(&:name),
        days: { total: (status.anniversary_on - status.confirmed_start_on).to_i,
                unchecked: unchecked_days(status, net_wealth) },
        gaps: result.gaps.map { |gap| gap_record(gap) }
      }
    end

    def rules_record(rules)
      setting = user.zakah_setting
      choices = rules.custom? ? setting.custom_choices : Zakah::Madhabs::Custom.choices_of(rules.key)
      { madhab: rules.key, name: (setting.custom_madhab_name if rules.custom?), **choices.symbolize_keys,
        rate: rules.rate.value.to_s("F") }
    end

    # The unticked accounts whose ruling is "review" or needs a gold weight
    # (journey.md D9).
    def left_out(settings, rules)
      settings.reject(&:included).filter_map do |setting|
        treatment = Zakah::Classification.treatment(setting.account, setting.asset_kind, rules)
        setting.account.name if treatment.in?(%i[review pure_gold_weight])
      end
    end

    # The days after the start, through the anniversary, the walk couldn't
    # compare with the nisab (docs/adr-zakah/ADR-0010).
    def unchecked_days(status, net_wealth)
      from = status.confirmed_start_on + 1
      to = status.anniversary_on
      breakdowns = net_wealth.between(from, to)
      thresholds = Zakah::Nisab.new(user).between(from, to)
      (from..to).count do |day|
        net = Zakah::Calculator.net(breakdowns.fetch(day), rules: net_wealth.rules).net
        Zakah::Calculator.compare(net: net, nisab: thresholds.fetch(day)).status == :incomplete
      end
    end

    def gap_record(gap)
      { reason: gap.reason.to_s, account: (gap.subject.name if gap.subject.is_a?(Account)),
        metal: (gap.subject.to_s if gap.reason == :missing_metal_quote), on: gap.on&.iso8601 }
    end

    # Money as a decimal string at its currency's precision, with a point and
    # no grouping in any locale, or nil.
    def decimal(money)
      money && ActiveSupport::NumberHelper.number_to_rounded(money.amount, precision: money.currency.default_precision,
                                                                           separator: ".", delimiter: "")
    end
end
