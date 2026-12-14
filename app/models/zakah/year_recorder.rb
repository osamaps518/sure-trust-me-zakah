# Records a user's completed hawl years: the only code that creates a year's
# row or changes anything in it but paid_on (project.md D6,
# docs/adr-zakah/ADR-0009). Each year is worked out and saved under a lock on
# the user's zakah_settings row, in the family's time zone: one year per lock
# when recording, every affected year under one when recalculating
# (docs/adr-zakah/ADR-0018) or answering the start-date form
# (docs/adr-zakah/ADR-0020). The row and its record:
# docs/design-zakah/completed-years.md.
class Zakah::YearRecorder
  # years: the rows written, oldest first. stop: why recording stopped, or
  # nil when no completed year is left to record.
  Result = Data.define(:years, :stop)

  # reason is :prices_importing (retry_at: when the import may be asked for
  # again, nil while it runs), :never_asked (accounts: the visible accounts
  # with no answer), :unknown (year: the row recorded as unknown),
  # :start_before_recorded (year: the latest recorded year) or
  # :paid_year_in_the_way (year: the paid year).
  Stop = Data.define(:reason, :retry_at, :accounts, :year) do
    def initialize(reason:, retry_at: nil, accounts: [], year: nil) = super
  end

  # A year's result: outcome (:due, :nothing_due or :unknown), due (Money,
  # or nil) and start_on, the start it was counted from (nil for a row saved
  # before the record existed).
  Outcome = Data.define(:outcome, :due, :start_on)

  # Why a recalculation or a corrected start removes a year. reason is
  # :hawl_broke (on: the day the hawl broke), :nothing_due or :unknown (on:
  # the anniversary of the earlier year that came out so), or
  # :start_corrected (on: the corrected start).
  Removal = Data.define(:reason, :on)

  # One year a recalculation or a corrected start affects: its Outcome
  # before (nil for a year a corrected start adds, with no row), and after
  # (nil when the year is removed, with removal saying why). record_differs:
  # the record, or the currency, worked out now isn't the one stored.
  Change = Data.define(:anniversary_on, :year_id, :before, :after, :removal, :record_differs)

  # changes: oldest first. digest: of the changes and of what applying them
  # would write; for a corrected start, of its start too, and of the start
  # stored when it was worked out, with its confirmation.
  Preview = Data.define(:changes, :digest)

  OUTCOMES = { due: "due", below_nisab: "nothing_due", incomplete: "unknown" }.freeze

  attr_reader :user

  def initialize(user)
    @user = user
  end

  # Re-checks each year recorded as unknown, then records each completed year
  # with no row, oldest first, until none is left or one stops it: its prices
  # are missing (docs/adr-zakah/ADR-0010), an account was never asked about
  # (docs/adr-zakah/ADR-0011), or a row that holds the years after it back is
  # still unknown. The re-check of a row that holds nothing back, one before
  # the user's confirmed start, stops only itself (docs/adr-zakah/ADR-0019).
  # Never removes a row.
  def record_pending
    in_family_zone do
      years = []
      stop = recheck_unknown_years(years) || record_new_years(years)
      Result.new(years: years, stop: stop)
    end
  end

  # For Mark paid: the row of the completed year that ends on anniversary_on,
  # recorded first if it has none. Doesn't wait for accounts never asked
  # about, and lists them in the record (docs/adr-zakah/ADR-0011); waits for
  # prices only while their import runs, then counts the days still missing
  # as unchecked (docs/adr-zakah/ADR-0010). Returns the row; a Stop
  # (:prices_importing, or :unknown while an unknown row holds the years
  # after it back); or nil when no completed year with no row ends on that
  # date.
  def record_for_payment(anniversary_on)
    in_family_zone do
      locked do
        user.zakah_years.find_by(anniversary_on: anniversary_on) ||
          record_next(anniversary_on: anniversary_on, requested: true, answers: false)
      end
    end
  end

  # Recalculate's preview for the recorded year that ends on anniversary_on:
  # that year and each unpaid year that follows from it, each walked again
  # from its own row's start with the user's answers as they are now
  # (docs/adr-zakah/ADR-0018). Writes no row. Returns the Preview; a Stop,
  # :prices_importing while the years' prices import, or :never_asked; or nil
  # when Recalculate isn't offered on that year: it has no row, it is paid,
  # or a later year is paid.
  def preview_recalculation(anniversary_on)
    in_family_zone do
      steps = locked { recalculation(anniversary_on) }
      steps.is_a?(Array) ? preview_of(steps) : steps
    end
  end

  # Saves Recalculate on the year that ends on anniversary_on, if a preview
  # worked out again under the locks on the settings row and the user's year
  # rows has the digest given: rows updated in place, keeping created_at, and
  # removed rows deleted, in one transaction. Returns true once saved; the
  # new Preview, saving nothing, when its digest differs; or what
  # preview_recalculation returns in place of a Preview.
  def apply_recalculation(anniversary_on, digest)
    in_family_zone do
      locked do
        user.zakah_years.lock.load
        steps = recalculation(anniversary_on)
        applied(steps, digest) { save_recalculation(steps) }
      end
    end
  end

  # "Correct my original date": the preview of the years from start_on, each
  # walked from the anniversary of the one before while that one is due, with
  # the user's answers as they are now (docs/adr-zakah/ADR-0020). Each unpaid
  # row on or after start_on is a change: walked again to the same
  # anniversary, or removed (:start_corrected, on: start_on); each year with
  # no row is added, with no before. Writes nothing. Returns the Preview,
  # whose digest covers start_on too, and the start stored now with its
  # confirmation; or a Stop: :paid_year_in_the_way with the oldest paid year
  # on or after start_on, :prices_importing while the years' prices import,
  # or :never_asked.
  def preview_correction(start_on)
    in_family_zone do
      locked do |setting|
        steps = correction(start_on)
        steps.is_a?(Array) ? preview_of(steps, start: correcting(setting, start_on)) : steps
      end
    end
  end

  # Saves the correction to start_on, if a preview worked out again under the
  # locks on the settings row and the user's year rows has the digest given:
  # the unpaid rows on or after start_on deleted, each year walked created as
  # a new row, and start_on saved as the user's confirmed start, in one
  # transaction. Returns true once saved; the new Preview, saving nothing,
  # when its digest differs; or the Stop preview_correction returns. Raises
  # ActiveRecord::RecordInvalid for a date the setting refuses.
  def apply_correction(start_on, digest)
    in_family_zone do
      locked do |setting|
        user.zakah_years.lock.load
        steps = correction(start_on)
        applied(steps, digest, start: correcting(setting, start_on)) { save_correction(setting, start_on, steps) }
      end
    end
  end

  # The start "I already paid those years" would store for date: its latest
  # anniversary on or before today in the family's time zone, or date itself
  # when it has none yet. The start-date form shows it before anything is
  # saved (docs/design-zakah/completed-years.md). Saves nothing and takes no
  # lock.
  def latest_anniversary(date)
    in_family_zone do
      net_wealth = Zakah::NetWealth.new(user)
      start_on = date
      while (next_on = Zakah::Hawl.new(user, net_wealth: net_wealth, start_on: start_on).saved_anniversary_on) &&
            next_on <= today
        start_on = next_on
      end
      start_on
    end
  end

  # "I already paid those years": saves the date's latest anniversary on or
  # before today, or the date itself when it has none yet, as the user's
  # confirmed start. Writes no row and waits for nothing
  # (docs/adr-zakah/ADR-0020). Returns the start saved; or a Stop,
  # :start_before_recorded with the latest recorded year, when that start is
  # on or before its anniversary, saving nothing. Raises
  # ActiveRecord::RecordInvalid for a date the setting refuses.
  def already_paid(date)
    in_family_zone do
      locked do |setting|
        start_on = latest_anniversary(date)
        start_before_recorded(start_on) || confirm_start(setting, start_on)
      end
    end
  end

  # "Start a new hawl": records each completed year under the old start that
  # ended before start_on, oldest first, then saves start_on as the user's
  # confirmed start, all in one transaction (docs/adr-zakah/ADR-0020). Waits
  # for accounts never asked about, and for prices only while they import.
  # Records nothing past an unknown row that holds the years after it back.
  # Returns the rows recorded; or a Stop, saving nothing: :prices_importing,
  # :never_asked, or :start_before_recorded with the latest recorded year,
  # when start_on is on or before its anniversary. Raises
  # ActiveRecord::RecordInvalid for a date the setting refuses.
  def start_new_hawl(start_on)
    in_family_zone do
      locked do |setting|
        start_before_recorded(start_on) || all_or_nothing do
          years = record_years_before(start_on)
          confirm_start(setting, start_on) unless years.is_a?(Stop)
          years
        end
      end
    end
  end

  private
    attr_reader :today

    # One year of a recalculation: its row, its Change, and its attributes
    # worked out again (nil for a removed year, or one whose walk doesn't end
    # on its anniversary).
    Step = Data.define(:year, :change, :attributes)
    private_constant :Step

    def in_family_zone
      Time.use_zone(user.family.resolved_time_zone) do
        @today = Date.current
        yield
      end
    end

    # The Steps of Recalculate on the year that ends on anniversary_on,
    # oldest first; a Stop; or nil when it isn't offered on that year. Once a
    # year's hawl breaks, or it comes out with nothing due or unknown, the
    # years after it are removed.
    def recalculation(anniversary_on)
      years = user.zakah_years.where(anniversary_on: anniversary_on..).order(:anniversary_on).to_a
      return unless years.first&.anniversary_on == anniversary_on && years.none?(&:paid?)

      removal = nil
      following(years).map do |year|
        next removed(year, removal) if removal

        walked = rewalk(year)
        return walked if walked.is_a?(Stop)
        next removed(year, removal = walked) if walked.is_a?(Removal)

        removal = Removal.new(reason: walked[:outcome].to_sym, on: year.anniversary_on) if walked && walked[:outcome] != "due"
        recalculated(year, walked)
      end
    end

    # The first year and each one after it that follows from the one before
    # it: counted from its anniversary, or saved before the record existed
    # (docs/design-zakah/completed-years.md).
    def following(years)
      years.slice_when { |year, later| later.start_on && later.start_on != year.anniversary_on }.first
    end

    # Walks a recorded year again from its own start, or, for a row saved
    # before the record existed, as the latest year saved before it, waiting
    # for prices only while they import. Returns the row's attributes; a
    # Removal when its hawl broke; a Stop; or nil when that walk doesn't end
    # on the row's anniversary.
    def rewalk(year)
      walked = walk(rewalk_options(year), anniversary_on: year.anniversary_on, requested: true)
      return walked unless walked.is_a?(Walk)

      status = walked.status
      if status.reset
        Removal.new(reason: :hawl_broke, on: status.reset.on)
      elsif status.complete
        attributes_for(status, walked.net_wealth)
      end
    end

    def rewalk_options(year)
      year.start_on ? { start_on: year.start_on } : { saved_before: year.anniversary_on }
    end

    def removed(year, removal)
      Step.new(year: year, attributes: nil,
               change: Change.new(anniversary_on: year.anniversary_on, year_id: year.id, before: outcome_of(year),
                                  after: nil, removal: removal, record_differs: false))
    end

    # A year that stays: with its attributes worked out again, or as it is
    # when they are nil.
    def recalculated(year, attributes)
      before = outcome_of(year)
      after = attributes ? outcome_of(ZakahYear.new(attributes)) : before
      record_differs = attributes.present? &&
                       (attributes.fetch(:record).as_json != year.record || attributes.fetch(:currency) != year.currency)
      Step.new(year: year, attributes: attributes,
               change: Change.new(anniversary_on: year.anniversary_on, year_id: year.id, before: before, after: after,
                                  removal: nil, record_differs: record_differs))
    end

    def outcome_of(year) = Outcome.new(outcome: year.outcome.to_sym, due: year.due, start_on: year.start_on)

    def preview_of(steps, start: nil)
      Preview.new(changes: steps.map(&:change), digest: digest(steps, start))
    end

    # What a correction's digest covers of the start: start_on, and the start
    # stored on the locked setting with its confirmation, so a preview is
    # stale once another request saves a start (docs/adr-zakah/ADR-0020).
    def correcting(setting, start_on) = [ start_on, setting.hawl_start_on, setting.hawl_confirmed_at ]

    # Of a corrected start's start (correcting), of each change's row, before
    # and after, each amount with its currency, whether its record differs,
    # and of the record and currency applying it would write.
    def digest(steps, start)
      side = ->(outcome) { outcome && [ outcome.outcome, outcome.due&.amount&.to_s, outcome.due&.currency&.iso_code, outcome.start_on ] }
      Digest::SHA256.hexdigest([ start, steps.map do |step|
        change = step.change
        [ change.year_id, change.anniversary_on, side.(change.before), side.(change.after), change.removal&.to_h,
          change.record_differs, step.attributes&.fetch(:record), step.attributes&.fetch(:currency) ]
      end ].to_json)
    end

    # What an apply answers for steps worked out again under the locks: them,
    # when they are a Stop or nil; their new Preview when its digest isn't
    # digest; else true, once the block has saved them.
    def applied(steps, digest, start: nil)
      return steps unless steps.is_a?(Array)

      preview = preview_of(steps, start: start)
      return preview unless preview.digest == digest

      yield
      true
    end

    # The Steps of a correction to start_on, oldest first: each unpaid row on
    # or after it, and each year walked from it; or a Stop.
    def correction(start_on)
      rows = user.zakah_years.where(anniversary_on: start_on..).order(:anniversary_on).to_a
      paid = rows.find(&:paid?)
      return Stop.new(reason: :paid_year_in_the_way, year: paid) if paid

      walked = years_from(start_on)
      return walked if walked.is_a?(Stop)

      rows_by = rows.index_by(&:anniversary_on)
      walked_by = walked.index_by { |attributes| attributes.fetch(:anniversary_on) }
      (rows_by.keys | walked_by.keys).sort.map do |anniversary_on|
        year = rows_by[anniversary_on]
        attributes = walked_by[anniversary_on]
        if attributes.nil? then removed(year, Removal.new(reason: :start_corrected, on: start_on))
        elsif year then recalculated(year, attributes)
        else added(attributes)
        end
      end
    end

    # The attributes of each year from start_on that has ended, oldest first,
    # each walked from the anniversary of the one before while that one is
    # due, as the user's own request; or the Stop of a year that waits.
    def years_from(start_on)
      years = []
      while start_on
        outcome = assess({ start_on: start_on }, requested: true)
        return outcome if outcome.is_a?(Stop)
        break unless outcome

        years << outcome
        start_on = (outcome.fetch(:anniversary_on) if outcome.fetch(:outcome) == "due")
      end
      years
    end

    # A year a corrected start adds: no row and no before, and a record that
    # differs from none.
    def added(attributes)
      Step.new(year: nil, attributes: attributes,
               change: Change.new(anniversary_on: attributes.fetch(:anniversary_on), year_id: nil, before: nil,
                                  after: outcome_of(ZakahYear.new(attributes)), removal: nil, record_differs: true))
    end

    # Deletes each row of the correction and creates each year walked as a
    # new row, then saves start_on as the user's confirmed start.
    def save_correction(setting, start_on, steps)
      steps.filter_map(&:year).each(&:destroy!)
      steps.filter_map(&:attributes).each { |attributes| user.zakah_years.create!(attributes) }
      confirm_start(setting, start_on)
    end

    # Deletes each removed row, and updates in place each row whose outcome,
    # amount, start or record differs.
    def save_recalculation(steps)
      steps.each do |step|
        change = step.change
        if change.removal
          step.year.destroy!
        elsif change.after != change.before || change.record_differs
          step.year.update!(step.attributes)
        end
      end
    end

    # Holds the lock on the user's zakah_settings row, created first if
    # missing, and reads the user afresh under it. Yields that row.
    def locked
      setting = ZakahSetting.create_or_find_by!(user: user)
      setting.with_lock do
        user.reload
        yield setting
      end
    end

    # The Stop :start_before_recorded, with the latest recorded year, when
    # start_on is on or before its anniversary; else nil.
    def start_before_recorded(start_on)
      latest = user.zakah_years.order(:anniversary_on).last
      Stop.new(reason: :start_before_recorded, year: latest) if latest && start_on <= latest.anniversary_on
    end

    # Runs the block in a transaction of its own, rolled back when it answers
    # a Stop, so an answer that stops saves nothing. Returns the block's
    # answer.
    def all_or_nothing
      answer = nil
      ZakahYear.transaction(requires_new: true) do
        answer = yield
        raise ActiveRecord::Rollback if answer.is_a?(Stop)
      end
      answer
    end

    # Records each completed year under the stored start that ended before
    # start_on, oldest first, as the user's own request, and none past an
    # unknown row that holds the years after it back. Returns the rows; or the
    # Stop of a year that waits.
    def record_years_before(start_on)
      years = []
      loop do
        outcome = record_next(before: start_on, requested: true)
        return years if outcome.nil? || (outcome.is_a?(Stop) && outcome.reason == :unknown)
        return outcome if outcome.is_a?(Stop)

        years << outcome
      end
    end

    # Saves start_on as the user's confirmed start on the locked setting, and
    # returns it. Raises ActiveRecord::RecordInvalid for a date the setting
    # refuses.
    def confirm_start(setting, start_on)
      setting.confirm_hawl_start(start_on) || raise(ActiveRecord::RecordInvalid, setting)
      start_on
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
    # following from it. Otherwise touches the row and returns nil. A Stop
    # leaves the row as it was, and is returned only while the row holds the
    # years after it back.
    def recheck(id)
      year = user.zakah_years.outcome_unknown.find_by(id: id)
      return unless year

      outcome = assess(rewalk_options(year), anniversary_on: year.anniversary_on)
      return (outcome if holds_back?(year)) if outcome.is_a?(Stop)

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
      when "nothing_due" then !following(user.zakah_years.where(anniversary_on: year.anniversary_on..).order(:anniversary_on).to_a).many?
      else false
      end
    end

    def holds_back?(year) = Zakah::Report.holds_back?(year, user.zakah_setting_or_default)

    # The next completed year with no row (the one ending on anniversary_on,
    # if given), saved; a Stop, :unknown with the oldest unknown row that
    # holds the years after it back, while there is one; or nil when there is
    # none. options: as walk takes them.
    def record_next(**options)
      unknown = user.zakah_years.outcome_unknown.order(:anniversary_on).find { |year| holds_back?(year) }
      return Stop.new(reason: :unknown, year: unknown) if unknown

      outcome = assess({}, **options)
      outcome.is_a?(Hash) ? user.zakah_years.create!(outcome) : outcome
    end

    # Walks the year Zakah::Hawl.new gives with walk_options. Returns its
    # row's attributes once it has completed from a confirmed start; a Stop
    # while it waits for prices or answers; nil when no such year has
    # completed, or its hawl broke. options: as walk takes them.
    def assess(walk_options, **options)
      walked = walk(walk_options, **options)
      return walked unless walked.is_a?(Walk)

      attributes_for(walked.status, walked.net_wealth) if walked.status.complete
    end

    # A year's walk: the walk's Zakah::Hawl::Status today, and the net wealth
    # it was valued with.
    Walk = Data.define(:status, :net_wealth)
    private_constant :Walk

    # Walks the year Zakah::Hawl.new gives with walk_options, once it has
    # ended (on anniversary_on, if given; before the date before, if given),
    # after waiting for its prices and, with answers: true, for accounts never
    # asked about. requested: the user's own request, which waits for prices
    # only while they import. Returns the Walk; a Stop; or nil when no such
    # year has ended.
    def walk(walk_options, anniversary_on: nil, before: nil, requested: false, answers: true)
      net_wealth = Zakah::NetWealth.new(user)
      hawl = Zakah::Hawl.new(user, net_wealth: net_wealth, **walk_options)
      start_on = hawl.saved_start_on
      ends_on = hawl.saved_anniversary_on
      return unless start_on && ends_on && ends_on <= today
      return if (anniversary_on && ends_on != anniversary_on) || (before && ends_on >= before)

      stop = wait_for_prices(net_wealth, start_on..ends_on, requested: requested) || (wait_for_answers if answers)
      stop || Walk.new(status: hawl.status(today), net_wealth: net_wealth)
    end

    # Imports the year's prices if any day has none, and waits while any day
    # still has none, an import that couldn't be queued included. The user's
    # own requests wait only while the import runs (docs/adr-zakah/ADR-0010).
    def wait_for_prices(net_wealth, year, requested:)
      history = Zakah::PriceHistory.new(net_wealth, today: today)
      prices = history.import_range_if_missing(year)
      waits = requested ? prices.importing : history.range_missing?(year)
      Stop.new(reason: :prices_importing, retry_at: prices.retry_at) if waits
    end

    # Waits while a visible account has no answer in the accounts form
    # (docs/adr-zakah/ADR-0011).
    def wait_for_answers
      accounts = Zakah::Report.never_asked_accounts(user)
      Stop.new(reason: :never_asked, accounts: accounts) if accounts.any?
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
        left_out: Zakah::Report.left_out_accounts(settings, rules).map(&:name),
        never_asked: Zakah::Report.never_asked_accounts(user).map(&:name),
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
