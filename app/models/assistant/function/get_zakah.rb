class Assistant::Function::GetZakah < Assistant::Function
  LIST_LIMIT = 8

  class << self
    def name = "get_zakah"

    def description
      <<~INSTRUCTIONS
        Use for any question about the user's zakah, including the hawl, nisab and account rulings.
        Answer only from this report and its cited sources. Never calculate zakah or extend a ruling.
        `days_left`, `amount_to_nisab` and `amount_so_far` are worked out already: quote them.
        When `more_accounts` is false and no `account_name` was given, an account in none of `accounts`, `never_asked` or `left_out` isn't counted: the user left it unticked, or Sure no longer shows it to them (disabled, or no longer shared).
        In `year_due`, explain the due year from `due_year.record`: the other figures describe the running cycle.
        For questions the report and sources do not answer, suggest asking a qualified scholar.
      INSTRUCTIONS
    end
  end

  def strict_mode? = false

  def params_schema
    build_schema(properties: {
      account_name: { type: "string", description: "Exact account name to focus the list. Totals always cover the full report." }
    })
  end

  def call(params = {})
    return { error: I18n.t("preview.not_enabled") } unless user.preview_features_enabled?
    return { error: I18n.t("zakah.not_enabled") } unless user.zakah_enabled?

    report = Time.use_zone(family.resolved_time_zone) { Zakah::Report.new(user) }
    accounts, lines = account_list(report.breakdown.lines, params["account_name"].presence)
    gaps = [ report.blocker, *report.result.gaps, *report.comparison.gaps ].compact.map(&:message).uniq
    {
      state: report.state,
      days_left: report.days_left,
      amount_to_nisab: report.amount_to_nisab&.format,
      amount_so_far: report.amount_so_far&.format,
      due_year: due_year(report.headline_year),
      valued_on: report.valued_on.iso8601,
      currency: family.primary_currency_code,
      madhab: report.madhab_name,
      hawl: hawl_dates(report.hawl),
      net_zakatable_wealth: report.net.net.amount&.format,
      deductible_debt: report.net.deductible.amount&.format,
      nisab_threshold: report.nisab.threshold&.format,
      nisab_rule: report.rules.nisab.value.fetch(:basis),
      nisab_basis: report.nisab.basis,
      counted_accounts: report.counted_accounts_count,
      accounts: accounts.first(LIST_LIMIT),
      more_accounts: accounts.size > LIST_LIMIT,
      never_asked: report.never_asked_accounts.map(&:name),
      left_out: report.left_out_accounts.map(&:name),
      years: report.years.first(LIST_LIMIT).map { |year| listed_year(year) },
      more_years: report.years.size > LIST_LIMIT,
      gaps: gaps.first(LIST_LIMIT),
      more_gaps: gaps.size > LIST_LIMIT,
      sources: sources(report.rules, lines)
    }.compact
  end

  private
    def year_details(year)
      { anniversary_on: year.anniversary_on.iso8601, due: year.due&.format, currency: year.currency }.compact
    end

    # The headline year, with its stored record once it has one; nil when
    # no year leads.
    def due_year(year)
      year_details(year).merge(record: year.record.presence).compact if year
    end

    def listed_year(year)
      year_details(year).merge(outcome: year.outcome, paid_on: year.paid_on&.iso8601, provisional: year.provisional?).compact
    end

    def hawl_dates(hawl)
      {
        start_on: (hawl.confirmed_start_on || hawl.found_start_on)&.iso8601,
        confirmed: hawl.confirmed_start_on.present?,
        anniversary_on: hawl.anniversary_on&.iso8601,
        anniversary_hijri: hawl.anniversary_hijri&.formatted,
        above_nisab_since_at_least: hawl.since_at_least_on&.iso8601,
        reset_on: hawl.reset&.on&.iso8601,
        note: (I18n.t("zakah.summary.first_year_only") if hawl.next_anniversary_reached)
      }.compact
    end

    def account_list(lines, name)
      selected = name ? lines.select { |line| line.account.name == name } : lines
      [ selected.first(LIST_LIMIT + 1).map { |line| account_details(line) }, selected.first(LIST_LIMIT) ]
    end

    def account_details(line)
      treatment = line.overdrawn? ? :overdrawn : line.treatment
      {
        name: line.account.name,
        ruling: line.ruling_key,
        treatment: I18n.t("zakah.treatments.#{treatment || :unknown}"),
        gaps: line.gaps.map(&:message).presence
      }.compact
    end

    def sources(rules, lines)
      rulings = { rate: rules.rate, nisab: rules.nisab, hawl: rules.hawl, debts: rules.debts }
      rulings.merge!(rules.assets.slice(*lines.filter_map(&:ruling_key).uniq))
      by_source = Hash.new { |hash, source| hash[source] = [] }
      rulings.each do |topic, ruling|
        ruling.sources.uniq.each { |source| by_source[source] << topic }
      end
      by_source.map { |source, topics| { title: source.label, url: source.url, topics: topics } }
    end
end
