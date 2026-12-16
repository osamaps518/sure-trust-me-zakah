# Presentation for the Zakah page and its forms.
module ZakahHelper
  STEP_ORDER = %i[assets total debts nisab hawl].freeze
  GAP_OWNERS = {
    missing_debt_offset: :debts,
    missing_metal_quote: :nisab,
    missing_anniversary: :hawl,
    hawl_day_unknown: :hawl,
    hawl_history_limit: :hawl,
    hawl_start_unconfirmed: :hawl,
    nisab_on_lost_anniversary: :hawl,
    outside_calendar_range: :hawl
  }.freeze
  AMOUNT_OWNERS = {
    zakatable_total: :total,
    eligible_debt: :debts,
    surplus_assets: :debts,
    nisab_threshold: :nisab
  }.freeze

  def zakah_step_anchor(key) = "zakah-step-#{key}"

  def zakah_year_anchor(anniversary_on) = "zakah-year-#{anniversary_on.iso8601}"

  def zakah_step_number(key) = STEP_ORDER.index(key) + 1

  def zakah_hawl_figure(hawl)
    return format_date(hawl.anniversary_on) if hawl.anniversary_on
    return t("zakah.hawl.below_today_short") if hawl.below_nisab_today

    t("zakah.unknown_amount")
  end

  def zakah_gap_groups(breakdown:, net:, nisab:, comparison:, hawl:, history:, result:, preparing_prices:)
    step_gaps = {
      assets: breakdown.asset_lines.flat_map(&:gaps),
      total: breakdown.total_gaps,
      debts: breakdown.debt_lines.flat_map(&:gaps) + breakdown.debt_gaps + net.surplus_applied.gaps + net.deductible.gaps,
      nisab: nisab.gaps + net.net.gaps + comparison.gaps,
      hawl: hawl.gaps + (history&.gaps || [])
    }
    # Prefer valuation-day gaps when one subject has the same gap in older history.
    valuation_gaps = step_gaps.except(:hawl).values.flatten + breakdown.gaps + breakdown.amount_gaps.values.flatten
    hidden_reasons = preparing_prices ? zakah_preparing_gap_reasons(hawl.gaps) : []
    hidden_reasons += %i[hawl_day_unknown] if breakdown.total_gaps.include?(Zakah::NetWealth::NO_ACCOUNTS_CHOSEN)
    visible_gaps = (valuation_gaps + step_gaps.fetch(:hawl) + result.gaps).reject { |gap| hidden_reasons.include?(gap.reason) }
    gap_key = ->(gap) { [ gap.reason, gap.subject ] }
    by_owner = visible_gaps.uniq(&gap_key).group_by { |gap| zakah_gap_owner(gap) }
    blocking_keys = result.gaps.to_set(&gap_key)

    STEP_ORDER.index_with do |step|
      owners = step_gaps.fetch(step).filter_map { |gap| zakah_gap_owner(gap) unless hidden_reasons.include?(gap.reason) }
      owned = by_owner.fetch(step, [])
      blocking = owned.select { |gap| blocking_keys.include?(gap_key.call(gap)) }
      { owned: owned, blocking: blocking, inherited: STEP_ORDER & (owners - [ step ]) }
    end
  end

  # A gap's way out: the options of a DS::Link, or of a DS::Button when it
  # carries a method (Leave it out unticks that one account). Nil for a reason
  # nothing the user does can settle (docs/design-zakah/the-card.md, ADR-0017).
  # year: the report's Zakah::Report::Year the gap names, for the two reasons
  # whose way out is Recalculate on it: an earlier unknown year, else the
  # start-date form; and nisab reached on a lost anniversary, else none.
  def zakah_gap_action(gap, year: nil)
    recalculate = { text: t("zakah.history.recalculate"), href: new_zakah_year_recalculation_path(year.anniversary_on.iso8601),
                    frame: :modal } if year&.recalculable?
    case gap.reason
    when :earlier_year_unknown
      recalculate || { text: t("zakah.hawl.open_form"), href: edit_zakah_hawl_path, frame: :modal }
    when :nisab_on_lost_anniversary
      recalculate
    when :missing_asset_kind, :unclassified_asset
      { text: t("zakah.gap_actions.choose_kind"), href: edit_zakah_accounts_path, frame: :modal }
    when :missing_debt_offset
      { text: t("zakah.debts.open_form"), href: edit_zakah_debts_path, frame: :modal }
    when :hawl_history_limit, :hawl_day_unknown, :missing_anniversary, :outside_calendar_range
      { text: t("zakah.hawl.open_form"), href: edit_zakah_hawl_path, frame: :modal }
    when :needs_review, :needs_gold_weight
      if zakah_open_account?(gap.subject)
        { text: t("zakah.gap_actions.leave_out"), href: zakah_accounts_path, method: :patch,
          params: { accounts: { gap.subject.id => { included: "0" } } } }
      end
    when :before_history, :no_balance_history, :missing_fx_rate, :negative_cash, :unsupported_currency
      if zakah_open_account?(gap.subject)
        { text: t("zakah.gap_actions.view_account"), href: account_path(gap.subject), frame: :_top }
      end
    end
  end

  # A gap's reason as a sentence, naming its subject and date when known.
  def zakah_gap_message(gap)
    gap.message(date: gap.on && format_date(gap.on))
  end

  # The message of a year's stored record's first gap: why the year was
  # recorded as unknown, shown on its line and in Mark paid's error. Nil
  # for a record with no gap, or none (docs/design-zakah/completed-years.md).
  def zakah_record_reason(record)
    gap = record&.dig("gaps", 0) or return

    metal = gap["metal"] && t("zakah.metals.#{gap["metal"]}")
    t("zakah.gaps.#{gap["reason"]}", account: gap["account"], metal: metal, date: gap["on"] && format_date(Date.iso8601(gap["on"])))
  end

  # What Recalculate's preview (Zakah::YearRecorder::Preview) shows: :lines
  # when a year's outcome or amount changes, or a year is removed;
  # :same_results when only a start or a record differs; :nothing_changes
  # when Save would write nothing (docs/design-zakah/completed-years.md).
  def zakah_recalculation_kind(preview)
    changes = preview.changes
    if changes.any? { |change| change.removal || change.before.outcome != change.after.outcome || change.before.due != change.after.due }
      :lines
    elsif changes.any? { |change| change.before != change.after || change.record_differs }
      :same_results
    else
      :nothing_changes
    end
  end

  # A line of a preview: a year before and after, a year a corrected start
  # adds, or why a year is removed. Dates are in the family's format,
  # without the Hijri date.
  def zakah_recalculation_line(change)
    date = format_date(change.anniversary_on)
    if (removal = change.removal)
      t("zakah.recalculations.lines.removed.#{removal.reason}", date: date, on: format_date(removal.on))
    elsif change.before.nil?
      t("zakah.recalculations.lines.added", date: date, after: zakah_outcome_label(change.after))
    else
      t("zakah.recalculations.lines.change", date: date, before: zakah_outcome_label(change.before),
                                             after: zakah_outcome_label(change.after))
    end
  end

  # An id for the <dialog> of a form that a save answered with 422 shows
  # again: "zakah-<name>-" and eight hex digits, new on every render, so each
  # render's dialog is a new element that opens itself
  # (docs/design-zakah/completed-years.md).
  def zakah_dialog_id(name) = "zakah-#{name}-#{SecureRandom.hex(4)}"

  def zakah_amount(money) = money ? format_money(money) : t("zakah.unknown_amount")

  # The card's bar below nisab, as percents of its width: the net's fill and
  # the nisab's mark. The bar ends a tenth past nisab. Nil at or above nisab,
  # and without a net or a positive nisab (docs/design-zakah/the-card.md).
  def zakah_wealth_bar(net, threshold)
    return unless net && threshold&.positive? && net.amount < threshold.amount

    maximum = threshold.amount * BigDecimal("1.1")
    {
      net_percent: (net.amount / maximum * 100).clamp(0, 100).round(2).to_f,
      threshold_percent: (threshold.amount / maximum * 100).round(2).to_f
    }
  end

  def zakah_treatment_label(treatment) = t("zakah.treatments.#{treatment || :unknown}")

  # Step 2's sections: the lines zakatable_total adds up, grouped by asset
  # ruling in the madhab's order. A subtotal is nil while a value is unknown.
  def zakah_total_sections(breakdown, rules)
    groups = breakdown.total_lines.group_by(&:ruling_key)
    rules.assets.keys.filter_map do |key|
      lines = groups[key] or next
      values = lines.map(&:value)
      { key: key, lines: lines, subtotal: (values.reduce(:+) if values.all?) }
    end
  end

  # The kind the user gives an account, or the type that decides its ruling.
  def zakah_ruling_key_label(key)
    kinds = ZakahAccountSetting::ASSET_KINDS.values.flatten
    kinds.include?(key.to_s) ? t("zakah.asset_kinds.#{key}") : t("zakah.total.sections.#{key}")
  end

  def zakah_asset_kind_options(account)
    Zakah::Classification.kind_choices(account).map { |kind| [ t("zakah.asset_kinds.#{kind}"), kind ] }
  end

  # How an account's type alone decides its ruling, where the form asks no kind.
  def zakah_type_ruling_label(account, rules)
    treatment = Zakah::Classification.treatment(account, nil, rules)
    zakah_treatment_label(treatment) if treatment
  end

  # A reason beside the ruling (treatment): a needs-review ruling comes from
  # the account type, and an untyped investment may be a pension.
  def zakah_ruling_hint(account, treatment)
    hint = if treatment == :review && Zakah::Classification.ruling_key(account, nil)
      t("zakah.lines.type_ruling")
    elsif account.investment? && account.subtype.blank?
      t("zakah.lines.pension_hint")
    end
    tag.span(hint, class: "block text-xs text-secondary") if hint
  end

  def zakah_surplus_first?(rules) = rules.debts.value.fetch(:method) == :surplus_first

  def zakah_madhab_name(key) = t("zakah.madhabs.names.#{key}")

  # One line under a card when the rules followed differ from the default
  # madhab's on a rule (worn_jewelry, debt_method or hawl_break): what the rule
  # is and whose view it is. Its sources are in the step's (zakah_step_sources).
  def zakah_rule_note(rules, rule)
    return unless zakah_rule_differs?(rules, rule)

    ruling = rules.public_send(rule)
    view = (rules.custom? ? rules.holders(rule) : [ rules.key ]).map { |key| zakah_madhab_name(key) }.to_sentence
    who = t(rules.custom? ? "zakah.rule_notes.your_choice" : "zakah.rule_notes.madhab_view", view: view)
    render "zakah/rule_note", who: who, rule: t("zakah.rule_notes.#{rule}.#{ruling.value}")
  end

  # A step's closed Sources disclosure (zakah/sources): each ruling the step
  # (assets, total, debts, nisab or hawl) follows, in plain words, with the
  # links to its sources. Assets lists the rulings of its lines' kinds
  # (Zakah::NetWealth::Line#ruling_key), worn jewelry's when its rule note
  # shows, and earned interest's. A ruling with no source adds no line; nil
  # when none of the step's rulings cites one.
  def zakah_step_sources(step, rules, lines: [])
    rulings = zakah_step_rulings(step, rules, lines).filter_map do |text, ruling|
      { text: text, sources: ruling.sources.uniq } if ruling.sources.any?
    end
    render "zakah/sources", step: step, rulings: rulings if rulings.any?
  end

  # A source's link text: "Islamweb fatwa 470932 (English)" for an Islamweb
  # fatwa, else the source's own label. Zakah::Source#label stays as the
  # assistant's tool returns it.
  def zakah_source_text(source)
    return source.label unless URI(source.url).host == "www.islamweb.net"

    language, number = source.label.split("/")
    t("zakah.sources.islamweb", number: number, language: t("zakah.sources.languages.#{language}"))
  end

  # An option of the custom rules form, naming the madhabs that hold it.
  def zakah_custom_option_label(rule, option)
    holders = Zakah::Madhabs::Custom::OPTIONS.fetch(rule).fetch(option).map { |key| zakah_madhab_name(key) }.to_sentence
    t("zakah.madhabs.edit.option", option: t("zakah.madhabs.edit.options.#{rule}.#{option}"), holders: holders)
  end

  # What "Start from" fills in for each madhab.
  def zakah_custom_presets = Zakah::Madhab.keys.index_with { |key| Zakah::Madhabs::Custom.choices_of(key) }

  # A rate, a fraction such as 0.025, as a percentage: "2.5%".
  def zakah_rate(rate) = number_to_percentage(rate * 100, precision: 2, strip_insignificant_zeros: true)

  # Debts are ticked in the accounts form, not the debts form.
  def zakah_select_debts_note
    link = render(DS::Link.new(text: t("zakah.debts.accounts_link"), href: edit_zakah_accounts_path, variant: :default, frame: :modal))
    tag.p(t("zakah.debts.select_debts_html", accounts_link: link), class: "text-sm text-secondary")
  end

  def zakah_debt_offset_options
    ZakahAccountSetting::DEBT_OFFSETS.map { |offset| [ t("zakah.debt_offsets.#{offset}"), offset ] }
  end

  # A Gregorian date in the family's date format, with its Hijri date when known.
  def zakah_date(date, hijri)
    gregorian = format_date(date)
    return gregorian if hijri.nil?

    t("zakah.dates.both", gregorian: gregorian, hijri: zakah_hijri_date(hijri))
  end

  def zakah_hijri_date(hijri) = hijri.formatted

  # The figures behind the card (Zakah::Report): the headline year's own, from
  # its record, once it has one; else the running cycle's. A Hash of total,
  # deducted, net and nisab (Money, nil when unknown), basis (:gold, :silver
  # or nil) and rate (a BigDecimal fraction), with eligible_debt and
  # surplus_applied when debts are deducted after surplus assets. A record
  # keeps no eligible debt, so a recorded year has neither
  # (docs/design-zakah/the-card.md).
  def zakah_card_figures(report)
    year = report.headline_year
    if (record = year&.record.presence)
      figures = record.fetch("figures", {})
      return { total: year.money(figures["zakatable_total"]), deducted: year.money(figures["debt_deducted"]),
               net: year.money(figures["net"]), nisab: year.money(record.dig("nisab", "threshold")),
               basis: record.dig("nisab", "metal")&.to_sym, rate: BigDecimal(record.dig("rules", "rate")) }
    end

    breakdown = report.breakdown
    net = report.net
    figures = { total: breakdown.zakatable_total, deducted: net.deductible.amount, net: net.net.amount,
                nisab: report.nisab.threshold, basis: report.nisab.basis, rate: report.rules.rate.value }
    return figures unless zakah_surplus_first?(report.rules) && breakdown.owed_lines.any?

    figures.merge(eligible_debt: breakdown.eligible_debt, surplus_applied: net.surplus_applied.amount)
  end

  # The amount rows of a year's record (Zakah::Report::Year), keyed by their
  # label in zakah.history.record, in order: nisab, metal ("Silver, $1.25 per
  # gram"), total, debt_deducted, surplus_used and net. A row the record lacks
  # is left out: metal without the metal or its price per gram, the debt rows
  # when nothing was deducted, total in a record from before this round
  # (docs/design-zakah/completed-years.md).
  def zakah_record_amounts(year)
    nisab = year.record["nisab"] || {}
    figures = year.record["figures"] || {}
    metal = nisab["metal"]
    price = nisab["#{metal}_per_gram"] if metal
    debt, surplus = figures.values_at("debt_deducted", "surplus_used").map { |amount| amount if amount.to_d.positive? }
    { nisab: zakah_amount(year.money(nisab["threshold"])),
      metal: (t("zakah.history.record.metal_price", metal: t("zakah.metals.#{metal}"), price: zakah_amount(year.money(price))) if price),
      total: (zakah_amount(year.money(figures["zakatable_total"])) if figures["zakatable_total"]),
      debt_deducted: (t("zakah.summary_explanation.minus", amount: zakah_amount(year.money(debt))) if debt),
      surplus_used: (zakah_amount(year.money(surplus)) if surplus),
      net: zakah_amount(year.money(figures["net"])) }.compact
  end

  private
    # [text, Zakah::Ruling] pairs for a step's sources, in the step's order.
    def zakah_step_rulings(step, rules, lines)
      case step
      when :assets
        keys = lines.map(&:ruling_key)
        keys << :worn_jewelry if zakah_rule_differs?(rules, :worn_jewelry)
        assets = rules.assets.select { |key, _| keys.include?(key) }.map do |key, ruling|
          [ t(key == :worn_jewelry ? "zakah.sources.rulings.assets.worn_jewelry.#{ruling.value}" : "zakah.sources.rulings.assets.#{key}"), ruling ]
        end
        assets + [ [ t("zakah.sources.rulings.earned_interest"), rules.earned_interest ] ]
      when :total
        [ [ t("zakah.sources.rulings.combine_for_nisab"), rules.combine_for_nisab ] ]
      when :debts
        [ [ t("zakah.sources.rulings.debts.#{rules.debts.value.fetch(:method)}"), rules.debts ] ]
      when :hawl
        [ [ t("zakah.sources.rulings.hawl.#{rules.hawl.value.fetch(:break_below_nisab)}"), rules.hawl ] ]
      when :nisab
        nisab = rules.nisab.value
        [ [ t("zakah.sources.rulings.nisab.#{nisab.fetch(:basis)}", gold: nisab.fetch(:gold_grams), silver: nisab.fetch(:silver_grams)), rules.nisab ],
          [ t("zakah.sources.rulings.rate", rate: zakah_rate(rules.rate.value)), rules.rate ] ]
      end
    end

    def zakah_rule_differs?(rules, rule)
      rules.public_send(rule).value != Zakah::Madhab.for(ZakahSetting.column_defaults.fetch("madhab")).public_send(rule).value
    end

    def zakah_open_account?(subject) = subject.is_a?(Account) && subject.persisted? && !subject.pending_deletion?

    # A year's result in a preview: its amount when due, else its status in
    # the history's words.
    def zakah_outcome_label(outcome)
      outcome.outcome == :due ? format_money(outcome.due) : t("zakah.history.status.#{outcome.outcome}")
    end

    def zakah_gap_owner(gap)
      return AMOUNT_OWNERS.fetch(gap.subject, :hawl) if gap.reason == :missing_amount

      GAP_OWNERS.fetch(gap.reason, :assets)
    end

    # When the blocking hawl day only lacks metal prices, the preparing notice
    # explains both the missing quotes and the comparison they prevent.
    def zakah_preparing_gap_reasons(hawl_gaps)
      reasons = hawl_gaps.map(&:reason)
      if reasons.include?(:missing_metal_quote) && (reasons - %i[missing_metal_quote hawl_day_unknown]).empty?
        %i[missing_metal_quote hawl_day_unknown]
      else
        %i[missing_metal_quote]
      end
    end
end
