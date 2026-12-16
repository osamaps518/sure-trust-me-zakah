require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::HawlViewTest < ActionView::TestCase
  include ZakahWalkTestHelper
  include ZakahHelper

  helper ZakahHelper

  setup do
    @user = users(:family_admin)
    travel_to_family_day(@user, HAWL_TODAY)
    @rules = Zakah::Madhabs::Maliki.new
    Current.stubs(:family).returns(families(:dylan_family))
    families(:dylan_family).stubs(:date_format).returns("%d.%m.%Y")
  end

  test "explains the term and shows the real gaps when there is no start date" do
    seed_checking_balances(@user, HAWL_TODAY => 1000)

    html = render_hawl(status)

    assert_select_in html, "#zakah-step-hawl p", text: "Hawl: one full Hijri year in which your wealth never falls below the nisab."
    assert_includes html, I18n.t("zakah.hawl.no_start_on")
    assert_select_in html, "[data-zakah-hawl=anniversary]", count: 0
    assert_select_in html, "details#zakah-step-hawl[open] [data-zakah-gaps] li p",
                     text: "Your wealth could not be compared with nisab on 17.06.2026."
    assert_select_in html, "[data-zakah-gaps] li p + a[href='#{edit_zakah_hawl_path}'][data-turbo-frame=modal]",
                     text: I18n.t("zakah.hawl.open_form"), count: 1
    assert_select_in html, "div.flex > a[href='#{edit_zakah_hawl_path}'][data-turbo-frame=modal]", text: I18n.t("zakah.hawl.open_form"), count: 1
    assert_select_in html, "form[action='#{zakah_hawl_path}']", count: 0
  end

  test "the hawl rule in the words of a madhab whose hawl breaks only when all the wealth is gone" do
    at_ends = "Hawl: one full Hijri year. Your wealth must reach the nisab when it starts and when it ends; " \
              "a dip in between doesn't break it, losing all of it does."
    custom = ZakahSetting.new(madhab: "custom", custom_rules: { "worn_jewelry" => "exempt", "debt_method" => "none", "hawl_break" => "at_ends" })

    [ Zakah::Madhabs::Hanafi.new, custom.rules ].each do |rules|
      @rules = rules
      html = render_hawl(status)

      assert_select_in html, "#zakah-step-hawl p", text: at_ends, count: 1
      assert_select_in html, "[data-zakah-rule-note]", count: 0
      assert_no_match "never falls below", html
    end
  end

  test "the step ends with the hawl's sources, closed, with those of the rule that breaks it" do
    seed_checking_balances(@user, HAWL_TODAY => 1000)

    html = render_hawl(status)

    assert_select_in html, "details#zakah-step-hawl > div > details[data-zakah-sources=hawl]:last-child:not([open]) > summary",
                     text: "Sources (7)"

    @rules = Zakah::Madhabs::Hanafi.new
    html = render_hawl(status)

    @rules.hawl_break.sources.each { |source| assert_select_in html, "[data-zakah-sources=hawl] a[href='#{source.url}']" }
    assert_select_in html, "[data-zakah-sources=hawl] a", text: /\AIslamicPortal 175831/
    assert_select_in html, "[data-zakah-sources=hawl] [data-zakah-source-ruling] p", text: /losing all of it breaks it/
  end

  test "proposes the found date and previews a past anniversary, leaving Confirm to the card" do
    seed_anniversary_example(@user)

    html = render_hawl(status)

    assert_tile html, :found, "Date found from your history 26.06.2025 1 Muharram 1447 AH"
    assert_tile html, :anniversary, "Hawl would complete on 16.06.2026 1 Muharram 1448 AH"
    assert_select_in html, "#zakah-step-hawl > summary", text: /1 to review/
    assert_select_in html, "[data-zakah-gaps] li p", text: I18n.t("zakah.gaps.hawl_start_unconfirmed")
    assert_select_in html, "[data-zakah-gaps] a", count: 0
    assert_select_in html, "div.flex > a[href='#{edit_zakah_hawl_path}'][data-turbo-frame=modal]", text: "Use a different date"
    assert_select_in html, "form[action='#{zakah_hawl_path}'], button", count: 0
  end

  test "a history gap shows the known lower bound and dates the blocking comparison" do
    seed_checking_balances(@user, HAWL_TODAY - 10 => 400, HAWL_TODAY - 9 => 1000)
    seed_metal_quotes(HAWL_TODAY - 10, HAWL_TODAY, step: 1, metals: { "XAU" => 100 })
    [ HAWL_TODAY - 9, HAWL_TODAY - 2 ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }

    html = render_hawl(status)

    assert_select_in html, "[data-zakah-hawl=since_at_least]", text: "Above nisab since at least 15.06.2026."
    assert_select_in html, "[data-zakah-gaps] li p", text: "Your wealth could not be compared with nisab on 14.06.2026."
    assert_select_in html, "[data-zakah-gaps] li p", text: "Silver price unavailable for this date.", count: 0
    assert_select_in html, "[data-zakah-hawl=found], [data-zakah-hawl=anniversary]", count: 0
    assert_select_in html, "form[action='#{zakah_hawl_path}']", count: 0
  end

  test "shows the found date alongside the confirmed date and their anniversary in the family's date format" do
    seed_anniversary_example(@user)
    confirm(HAWL_START_ON)

    html = render_hawl(status(HAWL_ANNIVERSARY_ON - 1))

    assert_tile html, :found, "Date found from your history 26.06.2025 1 Muharram 1447 AH"
    assert_tile html, :start, "Your start date 26.06.2025 1 Muharram 1447 AH"
    assert_tile html, :anniversary, "Hawl completes on 16.06.2026 1 Muharram 1448 AH"
    assert_select_in html, "form[action='#{zakah_hawl_path}']", count: 0
    assert_select_in html, "a[href='#{edit_zakah_hawl_path}'][data-turbo-frame=modal]", text: "Change your start date"
    assert_select_in html, "details[open], [data-zakah-gaps]", count: 0
  end

  test "says when the hawl is complete" do
    confirm(HAWL_START_ON)

    html = render_hawl(status)

    assert_tile html, :anniversary, "Hawl completed on 16.06.2026 1 Muharram 1448 AH"
    assert_select_in html, "form[action='#{zakah_hawl_path}']", count: 0
  end

  test "a date outside the calendar shows without a Hijri date, with the reason" do
    confirm(Date.new(1900, 1, 1))

    html = render_hawl(status)

    assert_tile html, :start, "Your start date 01.01.1900"
    assert_select_in html, "[data-zakah-hawl=anniversary]", count: 0
    assert_includes html, I18n.t("zakah.gaps.outside_calendar_range")
  end

  test "warns about the low that resets a saved start and shows the proven restart" do
    start = HAWL_START_ON
    today = start + 5
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today)
    confirm(start)

    html = render_hawl(status(today))

    assert_select_in html, "[data-zakah-hawl=reset] p.privacy-sensitive",
                     text: "Your start date of 26.06.2025 no longer counts. On 28.06.2025, your net wealth was $400.00, below the nisab of $595.00."
    assert_select_in html, "[data-zakah-hawl=reset] p",
                     text: "If this history is wrong, correct the account’s balance history in Sure."
    assert_no_match "A new hawl starts", html
    assert_tile html, :found, "Your hawl restarted on 29.06.2025 4 Muharram 1447 AH"
    assert_select_in html, "[data-zakah-hawl=start]", count: 0
    assert_select_in html, "form[action='#{zakah_hawl_path}']", count: 0
  end

  test "a reset with no restart found says when a new hawl starts, and how to correct a wrong history" do
    start = HAWL_START_ON
    today = start + 2
    seed_checking_balances(@user, start - 1 => 400, start => 1000, today => 400)
    seed_metal_quotes(start - 1, today)
    confirm(start)

    html = render_hawl(status(today))

    assert_select_in html, "[data-zakah-hawl=reset] p",
                     text: "A new hawl starts when your wealth reaches nisab again. If this history is wrong, correct the account’s balance history in Sure."
    assert_select_in html, "[data-zakah-hawl=found]", count: 0
  end

  test "a reset above nisab whose return can't be found doesn't say a new hawl is waiting" do
    start = HAWL_START_ON
    today = start + 9
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today, step: 1, metals: { "XAU" => 100 })
    [ start - 1, start, start + 7 ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }
    confirm(start)

    html = render_hawl(status(today))

    assert_select_in html, "[data-zakah-hawl=reset] p:not(.privacy-sensitive)",
                     text: "If this history is wrong, correct the account’s balance history in Sure."
    assert_no_match "A new hawl starts", html
    assert_select_in html, "[data-zakah-hawl=since_at_least]", text: "Above nisab since at least 03.07.2025."
  end

  test "a reset when today can't be compared with nisab doesn't say a new hawl is waiting" do
    start = HAWL_START_ON
    today = start + 9
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today, step: 1, metals: { "XAU" => 100 })
    [ start - 1, start ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }
    confirm(start)

    html = render_hawl(status(today))

    assert_select_in html, "[data-zakah-hawl=reset] p:not(.privacy-sensitive)",
                     text: "If this history is wrong, correct the account’s balance history in Sure."
    assert_no_match "A new hawl starts", html
    assert_select_in html, "[data-zakah-gaps] li p", text: "Your wealth could not be compared with nisab on 05.07.2025."
  end

  test "warnings on the start date refer to assets and keep each account's history start in hawl" do
    account = accounts(:depository)
    history = Zakah::Hawl::HistoryCheck.new(
      gaps: [ Zakah::Gap.new(reason: :before_history, subject: account, on: Date.new(2025, 9, 1)),
              Zakah::Gap.new(reason: :missing_fx_rate, subject: account, on: Date.new(2025, 6, 26)) ],
      accounts: [ [ account, Date.new(2025, 9, 1) ] ]
    )

    confirm(HAWL_START_ON)
    html = render_hawl(status, history: history)

    assert_select_in html, "[data-zakah-hawl=history] li", text: "#{account.name}: history starts on 01.09.2025"
    assert_select_in html, "details[open], [data-zakah-gaps]", count: 0
    assert_select_in html, "[data-zakah-inherited-gaps=hawl] a.text-link[href='#zakah-step-assets']", text: "See step 1"
    assert_select_in html, "[data-zakah-hawl=enter_yourself]", text: I18n.t("zakah.hawl.history.enter_yourself")
  end

  test "no history section when the start date's net wealth has no history gaps" do
    history = Zakah::Hawl::HistoryCheck.new(gaps: [], accounts: [])

    confirm(HAWL_START_ON)
    html = render_hawl(status, history: history)

    assert_select_in html, "[data-zakah-hawl=history]", count: 0
    assert_select_in html, "[data-zakah-hawl=enter_yourself]", count: 0
    assert_select_in html, "details[open], [data-zakah-gaps], [data-zakah-inherited-gaps]", count: 0
  end

  test "the start-date form asks for the start of the current zakah year, and no question before a date is sent" do
    @setting = ZakahSetting.new(user: @user)
    @removable = true

    html = render(template: "zakah/hawl/edit")

    assert_select_in html, "label[for=zakah_setting_hawl_start_on]", text: "Start of your current zakah year"
    assert_includes html, "The day your current hawl began. Zakah is due one Hijri year later."
    assert_select_in html, "p#zakah_setting_hawl_start_on_help_text", text: "Leave it empty to remove your date."
    assert_select_in html, "fieldset, input[type=radio]", count: 0
  end

  test "the question has three answers, each saying what it does" do
    @setting = ZakahSetting.new(user: @user, hawl_start_on: Date.new(2022, 6, 1))
    @latest_anniversary = Date.new(2026, 4, 19)

    html = render(template: "zakah/hawl/edit")

    assert_select_in html, "fieldset legend", text: "What does this date mean for the zakah years that have already ended?"
    { "already_paid" => [ "I already paid those years",
                          "Your zakah year starts on 19.04.2026, its latest anniversary. Nothing earlier is recorded." ],
      "correct" => [ "Correct my original date", "See which years change before anything is saved." ],
      "new_hawl" => [ "Start a new hawl", "Your recorded years stay as they are." ] }.each do |meaning, (label, description)|
      assert_select_in html, "label[data-zakah-meaning=#{meaning}]" do
        assert_select "input[type=radio][name=meaning][value=#{meaning}]"
        assert_select "div", text: label
        assert_select "div", text: description
      end
    end
    assert_select_in html, "p#zakah_setting_hawl_start_on_help_text", count: 0
  end

  private
    def render_hawl(hawl, history: nil)
      breakdown = hawl.valuation_breakdown
      nisab = hawl.valuation_nisab
      net = Zakah::Calculator.net(breakdown, rules: @rules)
      comparison = Zakah::Calculator.compare(net: net.net, nisab: nisab)
      result = Zakah::Calculator.result(hawl: hawl, comparison: comparison, net: net.net, rules: @rules)
      gap_groups = zakah_gap_groups(breakdown: breakdown, net: net, nisab: nisab, comparison: comparison, hawl: hawl,
                                    history: history, result: result, preparing_prices: false)
      calendar = Zakah::Calendar.for(@rules.hawl.value.fetch(:calendar))
      render(partial: "zakah/hawl", locals: { hawl: hawl, history: history, rules: @rules, calendar: calendar, gap_groups: gap_groups })
    end

    def confirm(date)
      assert @user.create_zakah_setting!.confirm_hawl_start(date)
    end

    def status(today = HAWL_TODAY) = Zakah::Hawl.new(@user).status(today)

    def assert_tile(html, hook, text)
      assert_select_in(html, "[data-zakah-hawl=#{hook}][data-zakah-stat]", count: 1) { |(tile)| assert_equal text, tile.text.squish }
    end

    def assert_select_in(html, selector, **options, &)
      assert_select Nokogiri::HTML::DocumentFragment.parse(html), selector, **options, &
    end
end
