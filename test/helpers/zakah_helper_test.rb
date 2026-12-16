require "test_helper"
require "ostruct"

class ZakahHelperTest < ActionView::TestCase
  include ApplicationHelper
  include ZakahHelper
  include BalanceTestHelper

  test "a gap names its account and date in the family's date format" do
    Current.stubs(:family).returns(families(:dylan_family))
    families(:dylan_family).stubs(:date_format).returns("%d.%m.%Y")
    gap = Zakah::Gap.new(reason: :missing_fx_rate, subject: accounts(:depository), on: Date.new(2026, 1, 5))

    assert_equal "Checking Account: no exchange rate for 05.01.2026.", zakah_gap_message(gap)
  end

  test "an account the app can't rule on is left out: a PATCH of the accounts form with that account alone, unticked" do
    { needs_review: accounts(:crypto), needs_gold_weight: accounts(:other_asset) }.each do |reason, account|
      assert_equal({ text: "Leave it out", href: zakah_accounts_path, method: :patch,
                     params: { accounts: { account.id => { included: "0" } } } },
                   zakah_gap_action(Zakah::Gap.new(reason: reason, subject: account)), reason)
    end
  end

  test "a missing debt answer opens the debts form, and the hawl's reasons the start-date form" do
    assert_equal({ text: "Review your debts", href: edit_zakah_debts_path, frame: :modal },
                 zakah_gap_action(Zakah::Gap.new(reason: :missing_debt_offset, subject: accounts(:property))))
    %i[hawl_history_limit hawl_day_unknown missing_anniversary outside_calendar_range].each do |reason|
      assert_equal({ text: "Confirm your hawl start date", href: edit_zakah_hawl_path, frame: :modal },
                   zakah_gap_action(Zakah::Gap.new(reason: reason, on: Date.new(2025, 6, 26))), reason)
    end
  end

  test "an earlier unknown year's way out is Recalculate where it is offered on that year, else the start-date form" do
    gap = Zakah::Gap.new(reason: :earlier_year_unknown, on: Date.new(2023, 5, 22))

    assert_equal({ text: "Recalculate", href: new_zakah_year_recalculation_path("2023-05-22"), frame: :modal },
                 zakah_gap_action(gap, year: report_year(Date.new(2023, 5, 22), recalculable: true)))
    assert_equal({ text: "Confirm your hawl start date", href: edit_zakah_hawl_path, frame: :modal },
                 zakah_gap_action(gap, year: report_year(Date.new(2023, 5, 22), recalculable: false)))
  end

  test "nisab reached on a lost anniversary: Recalculate on the year that ended the day before" do
    gap = Zakah::Gap.new(reason: :nisab_on_lost_anniversary, on: Date.new(2026, 6, 17))

    assert_equal({ text: "Recalculate", href: new_zakah_year_recalculation_path("2026-06-16"), frame: :modal },
                 zakah_gap_action(gap, year: report_year(Date.new(2026, 6, 16), recalculable: true)))
  end

  test "a missing price and a missing amount have no way out, and other reasons keep theirs" do
    assert_nil zakah_gap_action(Zakah::Gap.new(reason: :missing_metal_quote, subject: :gold))
    assert_nil zakah_gap_action(Zakah::Gap.new(reason: :missing_amount, subject: :zakatable_total))
    assert_equal({ text: "Choose a kind", href: edit_zakah_accounts_path, frame: :modal },
                 zakah_gap_action(Zakah::Gap.new(reason: :missing_asset_kind, subject: accounts(:investment))))
    assert_equal({ text: "View account", href: account_path(accounts(:depository)), frame: :_top },
                 zakah_gap_action(Zakah::Gap.new(reason: :before_history, subject: accounts(:depository), on: Date.new(2026, 3, 19))))
  end

  test "the two messages say what the account lacks, not that it stays ticked" do
    assert_equal "Bitcoin has no settled ruling in this madhab yet.",
                 zakah_gap_message(Zakah::Gap.new(reason: :needs_review, subject: accounts(:crypto)))
    assert_equal "Collectable Account is valued by its pure gold weight, which you can't enter yet.",
                 zakah_gap_message(Zakah::Gap.new(reason: :needs_gold_weight, subject: accounts(:other_asset)))
  end

  test "the account-type hint sits only beside a needs-review ruling" do
    assert_includes zakah_ruling_hint(accounts(:crypto), :review), I18n.t("zakah.lines.type_ruling")
    assert_nil zakah_ruling_hint(accounts(:depository), :full_balance)
    assert_nil zakah_ruling_hint(accounts(:depository), :overdrawn)
    assert_nil zakah_ruling_hint(accounts(:vehicle), :exempt)
  end

  test "a gap about an amount reads without an account" do
    gap = Zakah::Gap.new(reason: :missing_amount, subject: :eligible_debt)

    assert_equal I18n.t("zakah.gaps.missing_amount"), zakah_gap_message(gap)
  end

  test "missing metal quotes name each metal" do
    assert_equal "Gold price unavailable for this date.",
                 zakah_gap_message(Zakah::Gap.new(reason: :missing_metal_quote, subject: :gold))
    assert_equal "Silver price unavailable for this date.",
                 zakah_gap_message(Zakah::Gap.new(reason: :missing_metal_quote, subject: :silver))
  end

  test "an unknown amount reads Unknown" do
    assert_equal I18n.t("zakah.unknown_amount"), zakah_amount(nil)
  end

  test "valuation gaps win over historical dates and keep distinct accounts" do
    day = Date.new(2026, 6, 17)
    checking = accounts(:depository)
    loan = accounts(:loan)
    today = Zakah::Gap.new(reason: :missing_fx_rate, subject: checking, on: day)
    older = today.with(subject: Account.find(checking.id), on: day - 5)
    debt = today.with(subject: loan)

    groups = gap_groups(lines: [ gap_line(checking, today), gap_line(loan, debt, treatment: :debt) ],
                        amount_gaps: { zakatable_total: [ today ], eligible_debt: [ debt ] },
                        hawl: [ older ], history: [ older ], result: [ older, debt ])

    assert_equal [ today, debt ], groups.dig(:assets, :owned)
    assert_equal [ today, debt ], groups.dig(:assets, :blocking)
    assert_equal [ :assets ], groups.dig(:total, :inherited)
    assert_equal [ :assets ], groups.dig(:debts, :inherited)
    assert_equal [ :assets ], groups.dig(:hawl, :inherited)
  end

  test "an exempt asset's unanswered offset belongs to debts" do
    home = accounts(:property)
    offset = Zakah::Gap.new(reason: :missing_debt_offset, subject: home)
    groups = gap_groups(lines: [ gap_line(home, offset, treatment: :exempt) ])

    assert_empty groups.dig(:assets, :owned)
    assert_equal [ :debts ], groups.dig(:assets, :inherited)
    assert_equal [ offset ], groups.dig(:debts, :owned)
    assert_empty groups.dig(:debts, :blocking)
    assert_equal "zakah-step-debts", zakah_step_anchor(:debts)
  end

  test "gold and silver are distinct gaps, suppressed while quotes prepare" do
    gold = Zakah::Gap.new(reason: :missing_metal_quote, subject: :gold)
    silver = gold.with(subject: :silver)
    unknown_day = Zakah::Gap.new(reason: :hawl_day_unknown, on: Date.new(2026, 6, 17))
    groups = gap_groups(nisab: [ gold, silver ], hawl: [ unknown_day, gold, silver ])

    assert_equal [ gold, silver ], groups.dig(:nisab, :owned)
    assert_equal [ unknown_day ], groups.dig(:hawl, :owned)
    assert_equal [ :nisab ], groups.dig(:hawl, :inherited)

    preparing = gap_groups(nisab: [ gold, silver ], hawl: [ unknown_day, gold, silver ], preparing_prices: true)

    assert_empty preparing.values.flat_map { |group| group.fetch(:owned) }
    assert_empty preparing.dig(:hawl, :inherited)

    account_gap = Zakah::Gap.new(reason: :no_accounts_chosen)
    with_other_gap = gap_groups(nisab: [ gold ], hawl: [ unknown_day, gold, account_gap ], preparing_prices: true)

    assert_equal [ unknown_day ], with_other_gap.dig(:hawl, :owned)
    assert_equal [ account_gap ], with_other_gap.dig(:assets, :owned)
  end

  test "with no accounts chosen the hawl step leaves the uncompared day to step 1, and still owns its other gaps" do
    unknown_day = Zakah::Gap.new(reason: :hawl_day_unknown, on: Date.new(2026, 6, 17))
    calendar = Zakah::Gap.new(reason: :outside_calendar_range)
    not_chosen = Zakah::Gap.new(reason: :no_accounts_chosen)

    [ false, true ].each do |preparing|
      groups = gap_groups(amount_gaps: { zakatable_total: [ not_chosen ] }, hawl: [ unknown_day, not_chosen ],
                          result: [ unknown_day, not_chosen ], preparing_prices: preparing)

      assert_equal [ not_chosen ], groups.dig(:assets, :owned)
      assert_empty groups.dig(:hawl, :owned)
      assert_equal [ :assets ], groups.dig(:hawl, :inherited)
    end

    groups = gap_groups(amount_gaps: { zakatable_total: [ not_chosen ] }, hawl: [ unknown_day, not_chosen, calendar ])

    assert_equal [ calendar ], groups.dig(:hawl, :owned)
  end

  test "figure gaps and defensive result gaps are assigned to the relevant steps" do
    total = Zakah::Gap.new(reason: :missing_amount, subject: :zakatable_total)
    debt = total.with(subject: :eligible_debt)
    surplus = total.with(subject: :surplus_assets)
    threshold = total.with(subject: :nisab_threshold)
    calendar = Zakah::Gap.new(reason: :outside_calendar_range)
    groups = gap_groups(net: [ total ], deductible: [ debt ], surplus: [ surplus ], comparison: [ threshold ], result: [ calendar ])

    assert_equal [ total ], groups.dig(:total, :owned)
    assert_equal [ surplus, debt ], groups.dig(:debts, :owned)
    assert_equal [ threshold ], groups.dig(:nisab, :owned)
    assert_equal [ calendar ], groups.dig(:hawl, :owned)
    assert_equal [ :total ], groups.dig(:nisab, :inherited)
  end

  test "the wealth bar below nisab leaves room past the nisab mark" do
    threshold = Money.new(1000, "USD")

    { -50 => 0.0, 0 => 0.0, 990 => 90.0 }.each do |net, net_percent|
      assert_equal({ net_percent: net_percent, threshold_percent: 90.91 }, zakah_wealth_bar(Money.new(net, "USD"), threshold), "net #{net}")
    end
  end

  test "there is no wealth bar at or above nisab" do
    threshold = Money.new(1000, "USD")

    [ 1000, 2000 ].each { |net| assert_nil zakah_wealth_bar(Money.new(net, "USD"), threshold), "net #{net}" }
  end

  test "the wealth bar requires known values and a positive threshold" do
    amount = Money.new(595, "USD")

    assert_nil zakah_wealth_bar(nil, amount)
    assert_nil zakah_wealth_bar(amount, nil)
    assert_nil zakah_wealth_bar(Money.new(-5, "USD"), Money.new(0, "USD"))
  end

  test "the rate reads as a percentage without trailing zeros" do
    assert_equal "2.5%", zakah_rate(Zakah::Madhabs::Maliki.new.rate.value)
  end

  test "total sections add up to the zakatable total, leaving out what it doesn't count" do
    Balance.delete_all
    user = users(:family_admin)
    day = Date.new(2026, 6, 1)
    { depository: [ 5_000 ], connected: [ -200 ], property: [ 3_000, "for_resale" ], vehicle: [ 20_000 ] }.each do |name, (balance, kind)|
      ZakahAccountSetting.create!(user: user, account: accounts(name), included: true, asset_kind: kind)
      create_balance(account: accounts(name), date: day, balance: balance)
    end
    net_wealth = Zakah::NetWealth.new(user)
    breakdown = net_wealth.on(day)

    sections = zakah_total_sections(breakdown, net_wealth.rules)

    assert_equal %i[depository for_resale], sections.map { |section| section[:key] }
    assert_equal [ accounts(:depository), accounts(:property) ], sections.flat_map { |section| section[:lines].map(&:account) }
    assert_equal Money.new(8_000, "USD"), breakdown.zakatable_total
    assert_equal breakdown.zakatable_total, sections.sum(Money.new(0, "USD")) { |section| section[:subtotal] }
  end

  test "a ruling key reads as the kind the user gave, or the account type" do
    assert_equal I18n.t("zakah.asset_kinds.trading"), zakah_ruling_key_label(:trading)
    assert_equal I18n.t("zakah.total.sections.depository"), zakah_ruling_key_label(:depository)
  end

  test "a step's sources are a closed disclosure: each ruling in plain words, its links under it, opening in a new tab" do
    html = zakah_step_sources(:nisab, Zakah::Madhabs::Maliki.new)

    assert_select_in html, "details[data-zakah-sources=nisab]:not([open]) > summary", text: "Sources (1)"
    assert_equal [ "The nisab is the value of 85 g of gold or 595 g of silver, whichever is lower.",
                   "Zakah is 2.5% of all your net wealth, not just the part above the nisab." ],
                 css_select_in(html, "[data-zakah-source-ruling] p").map { |text| text.text.squish }
    assert_select_in html, "[data-zakah-source-ruling] a[href='https://www.islamweb.net/en/fatwa/470932/'][target=_blank]",
                     text: /\AIslamweb fatwa 470932 \(English\)/, count: 2
  end

  test "Assets lists the rulings of the counted lines' kinds and of interest, and jewelry's only when it is counted" do
    lines = %i[vehicle depository depository].map { |key| ruling_line(key) } + [ ruling_line(nil) ]

    html = zakah_step_sources(:assets, Zakah::Madhabs::Maliki.new, lines: lines)

    assert_equal [ "Bank balances and cash count in full.", "A car isn't zakatable.",
                   "Interest you earn isn't zakah: give all of it away." ],
                 css_select_in(html, "[data-zakah-source-ruling] p").map { |text| text.text.squish }
    assert_select_in html, "summary", text: "Sources (3)"

    html = zakah_step_sources(:assets, Zakah::Madhabs::Hanafi.new, lines: lines)

    assert_select_in html, "a[href='https://www.islamweb.net/en/fatwa/82925/']", count: 0

    html = zakah_step_sources(:assets, Zakah::Madhabs::Hanafi.new, lines: [ ruling_line(:worn_jewelry) ])

    assert_equal [ "Worn jewelry is zakatable, at its value.", "Interest you earn isn't zakah: give all of it away." ],
                 css_select_in(html, "[data-zakah-source-ruling] p").map { |text| text.text.squish }
    assert_select_in html, "a[href='https://www.islamweb.net/en/fatwa/82925/']", text: /\AIslamweb fatwa 82925 \(English\)/
  end

  test "a source that isn't Islamweb keeps its own label, and a ruling with no source adds no line" do
    html = zakah_step_sources(:debts, Zakah::Madhabs::Maliki.new)

    assert_select_in html, "a[href='https://www.dar-alifta.org/ar/fatwa/details/15928']", text: /\ADar al-Ifta 15928/
    assert_select_in html, "a", text: /\AIslamweb fatwa 119873 \(Arabic\)/

    rules = Zakah::Madhabs::Maliki.new
    rules.stubs(:combine_for_nisab).returns(Zakah::Ruling.new(value: %i[cash], sources: []))
    assert_nil zakah_step_sources(:total, rules)
  end

  test "a rule note keeps its sentence and lists no source: the step's sources do" do
    rules = Zakah::Madhabs::Hanafi.new
    notes = {
      worn_jewelry: "Hanafi view: worn jewelry is zakatable. It counts at the account's value.",
      debt_method: "Hanafi view: debts you owe are deducted in full."
    }

    notes.each do |rule, sentence|
      html = zakah_rule_note(rules, rule)

      assert_select_in html, "[data-zakah-rule-note]", text: sentence
      assert_select_in html, "a", count: 0
    end
    assert_select_in zakah_step_sources(:assets, rules, lines: [ ruling_line(:worn_jewelry) ]), "a[href='https://www.islamweb.net/en/fatwa/82925/']"
    assert_select_in zakah_step_sources(:debts, rules), "a[href='https://www.dar-alifta.org/ar/fatwa/details/15928']"
    rules.hawl_break.sources.each { |source| assert_select_in zakah_step_sources(:hawl, rules), "a[href=?]", source.url }
  end

  private
    def ruling_line(key)
      Zakah::NetWealth::Line.new(account: accounts(:depository), gaps: [], treatment: :full_balance, value: nil,
                                 ruling_key: key, debt_offset: nil, history_starts_on: nil)
    end

    def assert_select_in(html, *selector, **options, &)
      assert_select Nokogiri::HTML::DocumentFragment.parse(html), *selector, **options, &
    end

    def css_select_in(html, selector) = Nokogiri::HTML::DocumentFragment.parse(html).css(selector)

    def gap_line(account, gap, treatment: :full_balance)
      Zakah::NetWealth::Line.new(account: account, gaps: [ gap ], treatment: treatment, value: nil,
                               ruling_key: nil, debt_offset: nil, history_starts_on: nil)
    end

    def gap_groups(lines: [], amount_gaps: {}, net: [], deductible: [], surplus: [], nisab: [], comparison: [],
                   hawl: [], history: [], result: [], preparing_prices: false)
      breakdown = Zakah::NetWealth::Breakdown.new(lines: lines, amount_gaps: amount_gaps, gaps: [],
                                                zakatable_total: nil, eligible_debt: nil, surplus_assets: nil,
                                                earned_interest: nil, interest_owed: nil)
      figures = OpenStruct.new(net: OpenStruct.new(gaps: net), deductible: OpenStruct.new(gaps: deductible),
                               surplus_applied: OpenStruct.new(gaps: surplus))
      zakah_gap_groups(breakdown: breakdown, net: figures, nisab: OpenStruct.new(gaps: nisab),
                       comparison: OpenStruct.new(gaps: comparison), hawl: OpenStruct.new(gaps: hawl),
                       history: OpenStruct.new(gaps: history), result: OpenStruct.new(gaps: result), preparing_prices: preparing_prices)
    end

    def report_year(anniversary_on, recalculable:)
      Zakah::Report::Year.new(anniversary_on: anniversary_on, start_on: nil, outcome: :unknown, due: nil, paid_on: nil,
                              record: {}, currency: "USD", provisional: false, recalculable: recalculable)
    end
end
