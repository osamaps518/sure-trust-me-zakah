require "application_system_test_case"
require_relative "../support/zakah_walk_test_helper"

class ZakahTest < ApplicationSystemTestCase
  include ZakahWalkTestHelper

  STEPS = %w[assets total debts nisab hawl].freeze
  PHONE = [ 390, 844 ].freeze
  BOTTOM_BAR = "nav[data-viewport-target=bottomNav]".freeze

  setup do
    @user = users(:family_admin)
    @user.update!(locale: "en", preferences: (@user.preferences || {}).merge(
      "preview_features_enabled" => true,
      "zakah_enabled" => false
    ))
    # The page reads stored rates only; Zakah::PriceHistoryImportJob downloads what is missing.
    ExchangeRate.expects(:find_or_fetch_rate).never
  end

  test "a preview user turns Zakah on in preferences and opens it from the nav" do
    sign_in @user
    visit settings_preferences_path

    find("label[for='user_zakah_enabled']").click
    # The form auto-submits; wait for the save before leaving the page.
    wait_until { @user.reload.zakah_enabled? }
    assert @user.zakah_enabled?

    visit root_path
    nav_link = find("nav > ul > li:has(> a[href='#{portfolio_path}']) + li > a[href='#{zakah_path}']",
                    text: I18n.t("layouts.application.nav.zakah"))
    nav_link.click

    assert_selector "h1", text: I18n.t("zakah.show.title")
    assert_equal STEPS, rendered_steps
    assert_selector "header + section[data-zakah-summary=setup] + ol"
  end

  test "confirming a found hawl, starting a new hawl through the question, and seeing a reset from balance history" do
    travel_to_family_day(@user, HAWL_TODAY)
    @user.family.update!(date_format: "%d.%m.%Y")
    account = seed_anniversary_example(@user)
    answer_other_accounts
    enable_zakah
    sign_in @user
    visit zakah_path

    within("[data-zakah-step=hawl]") do
      assert_selector "[data-zakah-hawl=found] p", text: "26.06.2025"
      assert_selector "[data-zakah-hawl=anniversary]", text: "Hawl would complete on\n16.06.2026\n1 Muharram 1448 AH"
      assert_no_button "Confirm this date"
    end
    within("[data-zakah-summary=start_found]") do
      assert_selector "[data-zakah-headline]", text: "You reached nisab on 26.06.2025 (1 Muharram 1447 AH)"
      assert_selector "[data-zakah-summary-net]", text: "$30,000.00"
      click_button "Confirm this date"
    end

    within("[data-zakah-summary=year_due]") do
      assert_selector "[data-zakah-headline]", text: "$500.00"
      assert_text "Due since 16.06.2026 (1 Muharram 1448 AH)."
      assert_no_text I18n.t("zakah.summary.first_year_only")
    end
    assert_equal HAWL_START_ON, @user.reload.zakah_setting.hawl_start_on

    assert_selector "details#zakah-step-hawl:not([open])"
    find("#zakah-step-hawl > summary").send_keys(:enter)
    assert_selector "details#zakah-step-hawl[open] [data-zakah-hawl=start]", text: "Your start date\n26.06.2025\n1 Muharram 1447 AH"
    assert_selector "[data-zakah-history] [data-zakah-year=due]", text: I18n.t("zakah.history.not_recorded")
    within("[data-zakah-step=hawl]") { click_link I18n.t("zakah.hawl.change_form") }
    within("dialog[open]") do
      field = find("input[type=date][name='zakah_setting[hawl_start_on]']")
      execute_script("arguments[0].value = arguments[1]", field, HAWL_TODAY.iso8601)
      assert_equal HAWL_TODAY.iso8601, field.value
      click_button "Save"
    end
    within("dialog[open]") do
      assert_selector "fieldset legend", text: "What does this date mean for the zakah years that have already ended?"
      assert_equal %w[already_paid correct new_hawl], all("input[type=radio][name=meaning]", visible: :all).map(&:value)
      find("label[data-zakah-meaning=new_hawl]").click
      click_button "Save"
    end
    assert_no_selector "dialog[open]"
    within("[data-zakah-history] [data-zakah-year][data-zakah-anniversary='2026-06-16']") do
      assert_selector "p.tabular-nums", text: "$500.00"
      assert_text "Due"
      assert_no_text I18n.t("zakah.history.not_recorded")
    end
    assert_equal HAWL_TODAY, @user.reload.zakah_setting.hawl_start_on
    open_step("hawl")
    assert_selector "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]",
                    text: "Hawl completes on\n07.06.2027\n2 Muharram 1449 AH"

    within("[data-zakah-history] [data-zakah-year][data-zakah-anniversary='2026-06-16']") { click_link "Recalculate" }
    within("dialog[open]") do
      assert_selector "h2", text: "Recalculate with your answers today"
      assert_text "Nothing changes."
      assert_no_button "Save these results"
      click_button I18n.t("shared.cancel")
    end
    assert_no_selector "dialog[open]"
    within("[data-zakah-history] [data-zakah-year][data-zakah-anniversary='2026-06-16']") do
      assert_selector "p.tabular-nums", text: "$500.00"
      assert_text "Due"
    end

    travel_to_family_day(@user, HAWL_TODAY + 1)
    seed_metal_quotes(HAWL_TODAY + 1)
    create_balance(account: account, date: HAWL_TODAY + 1, balance: 400)
    visit zakah_path

    open_step("hawl")
    within("[data-zakah-step=hawl] [data-zakah-hawl=reset]") do
      assert_text "Your start date of 17.06.2026 no longer counts."
      assert_text "On 18.06.2026, your net wealth was $400.00, below the nisab of $595.00."
    end
  end

  test "example U: the answered start-date form shows the correction's preview, then saves it" do
    seed_example_a(Date.new(2027, 6, 7))
    Zakah::YearRecorder.new(@user).record_pending
    sign_in @user
    visit zakah_path

    send_start_date("2025-07-10", meaning: "correct")

    assert_selector "dialog[open] [data-zakah-recalculation-line]", count: 3
    within("dialog[open]") do
      assert_equal [
        "2026-06-16 $500.00 Removed because your zakah years now count from 2025-07-10",
        "2026-06-30 No record $750.00 Added",
        "2027-06-06 $750.00 Removed because your zakah years now count from 2025-07-10"
      ], all("[data-zakah-recalculation-line]").map { |line| line.text.squish }
      click_button "Save these results"
    end

    assert_text "Hawl start date corrected."
    assert_no_selector "dialog[open]"
    assert_equal [ "2026-06-30" ], all("[data-zakah-history] [data-zakah-year]").map { |year| year["data-zakah-anniversary"] }
    assert_selector "[data-zakah-history] [data-zakah-year=due] p.tabular-nums", text: "$750.00"
  end

  test "example A recorded: a new hawl before the recorded anniversary is refused in the open form" do
    seed_example_a(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    sign_in @user
    visit zakah_path

    send_start_date("2026-03-01", meaning: "new_hawl")

    assert_selector "dialog[open]", text: "Choose a date after 2026-06-16, your latest recorded anniversary, or choose \"Correct my original date\"."
    within("dialog[open]") { assert_checked_field "meaning", with: "new_hawl", visible: :all }
    assert_equal HAWL_START_ON, @user.zakah_setting.reload.hawl_start_on
  end

  test "Recalculate shows each newer preview in the open dialog when its results change twice before Save" do
    seed_example_a(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    sign_in @user
    visit zakah_path

    within("[data-zakah-history] [data-zakah-year][data-zakah-anniversary='2026-06-16']") { click_link "Recalculate" }
    within("dialog[open]") { assert_text(/2026-06-16\s+\$500\.00\s+Removed\s+because the hawl broke on 2025-10-01/) }

    [ Date.new(2025, 9, 1), Date.new(2025, 8, 1) ].each do |drop|
      create_balance(account: accounts(:depository), date: drop, balance: 100)
      within("dialog[open]") { click_button "Save changes" }

      assert_selector "dialog[open]", text: /2026-06-16\s+\$500\.00\s+Removed\s+because the hawl broke on #{drop.iso8601}/
      within("dialog[open]") { assert_text I18n.t("zakah.recalculations.create.changed") }
    end
  end

  test "Recalculate's preview fits a phone with large amounts, Tab reaches its buttons, and Escape closes it unsaved" do
    seed_example_a(Date.new(2027, 6, 7))
    Zakah::YearRecorder.new(@user).record_pending
    accounts(:depository).balances.find_by!(date: HAWL_ANNIVERSARY_ON).update!(balance: 98_765_432_109, cash_balance: 98_765_432_109,
                                                                               start_cash_balance: 98_765_432_109)
    sign_in_on_phone
    visit zakah_path

    within("[data-zakah-history] [data-zakah-anniversary='2026-06-16']") { click_link "Recalculate" }

    assert_selector "dialog[open] h2", text: "Review changes"
    assert_equal [ "2026-06-16 Recorded $500.00 Updated $2,469,135,802.73", "2027-06-06 Recorded $750.00 Updated $750.00" ],
                 all("[data-zakah-recalculation-line]").map { |line| line.text.squish }
    assert_preview_fits_the_phone
    find("dialog[open] button[aria-label='#{I18n.t("ds.dialog.close")}']").send_keys(:tab)
    assert_equal I18n.t("shared.cancel"), page.active_element.text
    page.active_element.send_keys(:tab)
    assert_equal "Save changes", page.active_element.text
    page.active_element.send_keys(:escape)
    assert_no_selector "dialog[open]"
    assert_equal [ 500, 750 ], @user.zakah_years.order(:anniversary_on).pluck(:due_amount)
  end

  test "closing Recalculate's Nothing changes shows a year worked out after the page was opened" do
    seed_example_a(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    year = @user.zakah_years.sole
    worked_out = year.slice(:outcome, :due_amount)
    year.update!(outcome: "unknown", due_amount: nil)
    sign_in @user
    visit zakah_path
    assert_selector "[data-zakah-history] [data-zakah-year=unknown]"

    year.update!(worked_out)
    within("[data-zakah-history] [data-zakah-year]") { click_link "Recalculate" }
    within("dialog[open]") do
      assert_text "Nothing changes."
      click_button I18n.t("shared.cancel")
    end

    assert_selector "[data-zakah-history] [data-zakah-year=due] p.tabular-nums", text: "$500.00"
    assert_no_selector "dialog[open]"
  end

  test "Escape closes Recalculate's Nothing changes with a fresh page too" do
    seed_example_a(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    sign_in @user
    visit zakah_path

    within("[data-zakah-history] [data-zakah-year=due]") { click_link "Recalculate" }
    within("dialog[open]") { assert_text "Nothing changes." }
    @user.zakah_years.sole.mark_paid(on: HAWL_TODAY)
    find("dialog[open] button", text: I18n.t("shared.cancel")).send_keys(:escape)

    assert_selector "[data-zakah-history] [data-zakah-year=paid]"
    assert_no_selector "dialog[open]"
  end

  test "Mark as paid shows its refusal in the open dialog each time a date after today is sent" do
    seed_example_a(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    sign_in @user
    visit zakah_path

    within("[data-zakah-history] [data-zakah-year][data-zakah-anniversary='2026-06-16']") { click_link "Mark as paid" }

    [ HAWL_TODAY + 1, HAWL_TODAY + 2 ].each do |paid_on|
      within("dialog[open]") do
        field = find("input[type=date][name=paid_on]")
        execute_script("arguments[0].removeAttribute('max'); arguments[0].value = arguments[1]", field, paid_on.iso8601)
        click_button "Mark as paid"
      end

      assert_selector "dialog[open] input[name=paid_on][value='#{paid_on.iso8601}']"
      within("dialog[open]") { assert_text "The date paid can't be after today." }
    end
    assert_nil @user.zakah_years.sole.paid_on
  end

  test "a missing kind opens its step and can be repaired in the accounts form" do
    enable_zakah
    account = accounts(:investment)
    ZakahAccountSetting.create!(user: @user, account: account, included: true)
    create_balance(account: account, date: Date.current, balance: 10_000, cash_balance: 5_000)
    sign_in @user
    visit zakah_path

    assert_selector "[data-zakah-summary=incomplete]"
    within("#zakah-step-assets[open] [data-zakah-gaps]") do
      assert_text I18n.t("zakah.gaps.missing_asset_kind", account: account.name)
      click_link I18n.t("zakah.gap_actions.choose_kind")
    end
    within("dialog[open]") { assert_text I18n.t("zakah.accounts.edit.title") }
  end

  test "each feature form opens in the modal from its step" do
    enable_zakah
    ZakahAccountSetting.create!(user: @user, account: accounts(:vehicle), included: true)
    sign_in @user
    visit zakah_path

    [
      [ "assets", "zakah.assets.open_form", "zakah.accounts.edit.title" ],
      [ "debts", "zakah.debts.open_form", "zakah.debts.edit.title" ],
      [ "hawl", "zakah.hawl.open_form", "zakah.hawl.edit.title" ]
    ].each do |step, link_key, title_key|
      open_step(step)
      within("[data-zakah-step=#{step}]") { click_link I18n.t(link_key), match: :first }

      within("dialog[open]") do
        assert_text I18n.t(title_key)
        click_button I18n.t("shared.cancel")
      end
      assert_no_selector "dialog[open]"
    end
  end

  test "on a wide page the four steps after Assets sit two by two, and on a phone all five are stacked" do
    enable_zakah
    @user.update!(show_sidebar: false, show_ai_sidebar: false)
    sign_in @user
    visit zakah_path

    assert_equal STEPS, rendered_steps
    assets, total, debts, nisab, hawl = step_boxes
    assert_in_delta assets["width"], debts["right"] - total["left"], 1
    assert_equal [ total["top"], nisab["top"] ], [ debts["top"], hawl["top"] ]
    assert_operator debts["left"], :>, total["right"]
    assert_operator nisab["top"], :>, total["bottom"]

    resize_to_phone
    step_boxes.each_cons(2) { |above, below| assert_operator below["top"], :>=, above["bottom"] }
  end

  test "a step's Sources opens and closes by keyboard, its links are next in the tab order, and on a phone nothing scrolls sideways" do
    enable_zakah
    ZakahAccountSetting.create!(user: @user, account: accounts(:other_asset), included: true, asset_kind: "worn_jewelry")
    ZakahSetting.find_or_initialize_by(user: @user).update!(madhab: "hanafi")
    sign_in_on_phone
    visit zakah_path
    open_step("assets")

    sources = "#zakah-step-assets details[data-zakah-sources=assets]"
    assert_selector "#{sources}:not([open])"
    find("#{sources} > summary").send_keys(:enter)
    assert_selector "#{sources}[open] a[href='https://www.islamweb.net/en/fatwa/82925/']"
    assert_equal [ 0, 0, 0 ], page.evaluate_script(<<~JS)
      [document.documentElement, document.getElementById("main"), document.getElementById("zakah-step-assets")]
        .map((box) => box.scrollWidth - box.clientWidth)
    JS

    find("#{sources} > summary").send_keys(:tab)
    assert page.evaluate_script("document.activeElement === document.querySelector('#{sources} a')")
    find("#{sources} > summary").send_keys(:enter)
    assert_selector "#{sources}:not([open])"
  end

  test "choosing Hanafi in Start from checks its three choices, and saving stores Hanafi" do
    enable_zakah
    sign_in @user
    visit zakah_path

    click_link I18n.t("zakah.madhabs.edit_custom")
    within("dialog[open]") do
      assert_text "Your madhab"
      assert_checked_field "zakah_setting[custom_rules][hawl_break]", with: "any_day", visible: :all
      find("#start_from_trigger").click
      find("[role=option][data-value=hanafi]").click

      assert_checked_field "zakah_setting[custom_rules][worn_jewelry]", with: "counted", visible: :all
      assert_checked_field "zakah_setting[custom_rules][debt_method]", with: "full", visible: :all
      assert_checked_field "zakah_setting[custom_rules][hawl_break]", with: "at_ends", visible: :all
      click_button I18n.t("zakah.save")
    end

    assert_text "Madhab saved."
    assert_equal "hanafi", @user.reload.zakah_setting.madhab
  end

  test "the debts step and form link straight to account selection and creation" do
    enable_zakah
    @user.family.accounts.update_all(status: "disabled")
    sign_in @user
    visit zakah_path

    open_step("debts")
    within("[data-zakah-step=debts]") { click_link I18n.t("zakah.debts.accounts_link") }
    within("dialog[open]") do
      assert_text I18n.t("zakah.accounts.edit.empty")
      click_button I18n.t("shared.cancel")
    end
    assert_no_selector "dialog[open]"

    visit edit_zakah_debts_path
    within("dialog[open]") do
      assert_text I18n.t("zakah.debts.edit.title")
      click_link I18n.t("zakah.debts.accounts_link")
    end
    within("dialog[open]") do
      assert_text I18n.t("zakah.accounts.edit.empty")
      click_link I18n.t("zakah.accounts.edit.add_account")
    end

    assert_selector "turbo-frame#modal dialog[open]", text: I18n.t("accounts.new.title")
  end

  test "on a phone, Zakah follows Plan in the bottom bar, and it opens the card, no wider than the screen" do
    seed_example_a(Date.new(2026, 6, 6))
    sign_in_on_phone

    names = all("#{BOTTOM_BAR} a", minimum: 1).map(&:text)
    plan, zakah = %w[plan zakah].map { |key| I18n.t("layouts.application.nav.#{key}") }
    assert_equal zakah, names[names.index(plan) + 1]
    assert_bottom_bar_fits_the_phone
    find("#{BOTTOM_BAR} a[href='#{zakah_path}']").click

    assert_current_path zakah_path
    assert_selector "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "10 days left"
    assert_card_fits_the_phone
  end

  test "turning zakah on stays on Preferences, which then links to the page" do
    sign_in @user
    visit settings_preferences_path
    assert_selector "label[for='user_zakah_enabled']"
    assert_no_link "Open the Zakah page"

    find("label[for='user_zakah_enabled']").click

    assert_link "Open the Zakah page", href: zakah_path
    assert_current_path settings_preferences_path
    click_link "Open the Zakah page"

    assert_current_path zakah_path
    assert_selector "h1", text: I18n.t("zakah.show.title")
  end

  test "on a phone, the card with a second year's line is no wider than the screen" do
    seed_example_a(Date.new(2027, 6, 7))
    Zakah::YearRecorder.new(@user).record_pending
    sign_in_on_phone
    visit zakah_path

    assert_selector "[data-zakah-summary=year_due] [data-zakah-other-year='2026-06-16']"
    assert_card_fits_the_phone
  end

  test "an older unpaid year's line jumps to its row in the history, where closing Recalculate's Nothing changes still reloads" do
    seed_example_a(Date.new(2027, 6, 7))
    Zakah::YearRecorder.new(@user).record_pending
    sign_in_on_phone
    visit zakah_path

    row = "[data-zakah-history] [data-zakah-anniversary='2026-06-16']"
    assert_selector row
    assert_not on_screen?(row)
    within("[data-zakah-other-year='2026-06-16']") { click_link "See in zakah history" }
    wait_until { on_screen?(row) }
    assert on_screen?(row)

    within(row) { click_link "Recalculate" }
    within("dialog[open]") do
      assert_text "Nothing changes."
      @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON).mark_paid(on: Date.new(2027, 6, 7))
      click_button I18n.t("shared.cancel")
    end
    assert_selector "#{row}[data-zakah-year=paid]"
  end

  test "by keyboard, the card's link opens the leading year's record alone and focuses it, and pressed again keeps it open" do
    seed_example_a(Date.new(2027, 6, 7))
    accounts(:depository).update!(name: "Joint household savings 0x71C7656EC7ab88b098defB751B7401B5f6d8976F")
    Zakah::YearRecorder.new(@user).record_pending
    sign_in_on_phone
    visit zakah_path

    record = "#zakah-record-2027-06-06"
    assert_card_fits_the_phone
    assert_no_selector "[data-zakah-record][open]"
    2.times do
      find_link("View this year's record").send_keys(:enter)

      assert_selector "[data-zakah-record][open]", count: 1
      assert_selector "#{record}[open] > summary:focus", text: "What counted"
      wait_until { on_screen?("#{record} > summary", "span") }
      assert on_screen?("#{record} > summary", "span")
      assert_current_path zakah_path
    end
    assert_card_fits_the_phone
  end

  test "See them opens the accounts left out, and closing Recalculate's Nothing changes still reloads" do
    later = Date.new(2026, 7, 20)
    seed_example_a(HAWL_TODAY, through: later)
    %w[Coins Ether Litecoin].each do |name|
      ZakahAccountSetting.create!(user: @user, account: create_crypto_account(name), included: false)
    end
    Zakah::YearRecorder.new(@user).record_pending
    travel_to_family_day(@user, later)
    sign_in @user
    visit zakah_path

    assert_no_selector "details#zakah-step-assets[open]"
    click_link "See them"
    assert_selector "details#zakah-step-assets[open] [data-zakah-left-out]"

    within("[data-zakah-history] [data-zakah-year=due]") { click_link "Recalculate" }
    within("dialog[open]") do
      assert_text "Nothing changes."
      @user.zakah_years.sole.mark_paid(on: HAWL_TODAY)
      click_button I18n.t("shared.cancel")
    end
    assert_selector "[data-zakah-history] [data-zakah-year=paid]"
  end

  test "Confirm this date sits beside a reset's facts, and under them on a phone" do
    seed_example_j_moved
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    ZakahAccountSetting.create!(user: @user, account: Account.find_by!(name: "New savings"), included: false)
    sign_in @user
    visit zakah_path

    assert_selector "[data-zakah-summary=reset] [data-zakah-reset-facts] [data-zakah-stat]", count: 3
    facts, actions = boxes("reset-facts", "actions")
    assert_operator actions["left"], :>=, facts["right"]
    assert_operator actions["top"], :<, facts["bottom"]

    resize_to_phone
    facts, actions = boxes("reset-facts", "actions")
    assert_operator actions["top"], :>=, facts["bottom"]
    assert_card_fits_the_phone
  end

  test "on a phone, the card with the longest text, a reset with an account never asked about, is no wider than the screen" do
    seed_example_j_moved
    sign_in_on_phone
    visit zakah_path

    assert_selector "[data-zakah-summary=reset] [data-zakah-answer=never_asked]"
    assert_card_fits_the_phone
  end

  test "on a phone, the warning about a new account with a long unbroken name is no wider than the screen" do
    seed_example_a(HAWL_TODAY)
    create_crypto_account("0x71C7656EC7ab88b098defB751B7401B5f6d8976F")
    sign_in_on_phone
    visit zakah_path

    assert_selector "[data-zakah-answer=never_asked]"
    assert_card_fits_the_phone
  end

  test "on a phone, the accounts form stacks each account with nothing sideways, and saves its answers" do
    enable_zakah
    account = accounts(:investment)
    sign_in_on_phone
    visit edit_zakah_accounts_path

    within("dialog[open]") { assert_text I18n.t("zakah.accounts.edit.title") }
    assert_form_fits_the_phone

    switch, name, kind = account_row_boxes(account, "label[for='#{dom_id(account, :zakah_included)}']", "th span", ".form-field")
    assert [ switch, name, kind ].all? { |box| box["width"].positive? && box["height"].positive? }, [ switch, name, kind ].inspect
    assert_operator name["top"], :<, switch["bottom"]
    assert_operator switch["top"], :<, name["bottom"]
    assert_operator kind["top"], :>=, [ switch["bottom"], name["bottom"] ].max
    assert_operator kind["left"], :<=, switch["left"]
    assert_operator kind["right"], :>=, name["right"]

    ruling, = account_row_boxes(accounts(:depository), "td span.text-secondary")
    assert ruling["width"].positive? && ruling["height"].positive? && ruling["left"] >= 0 && ruling["right"] <= PHONE.first, ruling.inspect

    within("dialog[open]") do
      find("label[for='#{dom_id(account, :zakah_included)}']").click
      select I18n.t("zakah.asset_kinds.trading"), from: dom_id(account, :zakah_asset_kind)
      click_button I18n.t("zakah.save")
    end

    assert_no_selector "dialog[open]"
    setting = ZakahAccountSetting.find_by!(user: @user, account: account)
    assert_equal [ true, "trading" ], [ setting.included, setting.asset_kind ]
  end

  test "on a phone, the debt-offset form fits an asset with a long unbroken name, and saves its answer" do
    enable_zakah
    vehicle = accounts(:vehicle)
    vehicle.update!(name: "0x71C7656EC7ab88b098defB751B7401B5f6d8976F")
    ZakahAccountSetting.create!(user: @user, account: vehicle, included: true)
    sign_in_on_phone
    visit edit_zakah_debts_path

    within("dialog[open]") { assert_text I18n.t("zakah.debts.edit.title") }
    widths = page.evaluate_script(<<~JS)
      (() => {
        const doc = document.documentElement, main = document.getElementById("main");
        const dialog = document.querySelector("dialog[open]");
        const scrollers = [...dialog.querySelectorAll("*")].filter((box) => ["auto", "scroll"].includes(getComputedStyle(box).overflowX));
        const frame = dialog.querySelector("form").getBoundingClientRect();
        const parts = [...dialog.querySelectorAll("tbody tr span, tbody tr select")];
        const hidden = parts.filter((part) => { const box = part.getBoundingClientRect(); return box.width === 0 || box.height === 0; });
        const outside = parts.filter((part) => {
          const box = part.getBoundingClientRect();
          return box.left < Math.max(frame.left, 0) || box.right > Math.min(frame.right, doc.clientWidth);
        });
        return { doc: doc.scrollWidth - doc.clientWidth, main: main.scrollWidth - main.clientWidth,
                 scrollers: scrollers.map((box) => box.scrollWidth - box.clientWidth), parts: parts.length,
                 hidden: hidden.map((part) => part.textContent.trim() || part.id),
                 outside: outside.map((part) => part.textContent.trim() || part.id) };
      })()
    JS
    assert_operator widths["scrollers"].size, :>=, 1, widths.inspect
    assert_equal [ 0, 0, [ 0 ] * widths["scrollers"].size, 3, [], [] ],
                 widths.values_at("doc", "main", "scrollers", "parts", "hidden", "outside"), widths.inspect

    within("dialog[open]") do
      select I18n.t("zakah.debt_offsets.surplus"), from: dom_id(vehicle, :zakah_debt_offset)
      click_button I18n.t("zakah.save")
    end

    assert_no_selector "dialog[open]"
    assert_equal "surplus", ZakahAccountSetting.find_by!(user: @user, account: vehicle).debt_offset
  end

  test "on a phone, the bottom bar has no Zakah entry with zakah off, or without preview features" do
    sign_in_on_phone
    assert_selector "#{BOTTOM_BAR} a[href='#{transactions_path}']"
    assert_no_selector "#{BOTTOM_BAR} a[href='#{zakah_path}']"

    @user.update!(preferences: @user.preferences.merge("zakah_enabled" => true, "preview_features_enabled" => false))
    visit root_path
    assert_selector "#{BOTTOM_BAR} a[href='#{budgets_path}']"
    assert_no_selector "#{BOTTOM_BAR} a[href='#{zakah_path}']"
  end

  private
    def sign_in_on_phone
      sign_in @user
      resize_to_phone
    end

    # Sizes the viewport, not the window, to the phone: the window's frame takes some of its height.
    def resize_to_phone
      page.current_window.resize_to(*PHONE)
      viewport = page.evaluate_script("[window.innerWidth, window.innerHeight]")
      window = page.current_window.size
      page.current_window.resize_to(*window.zip(PHONE, viewport).map { |outer, wanted, inner| outer + wanted - inner })
      assert_equal PHONE, page.evaluate_script("[window.innerWidth, window.innerHeight]")
    end

    # Every entry of the bottom bar is inside the screen and none overlaps the next.
    def assert_bottom_bar_fits_the_phone
      edges = page.evaluate_script(<<~JS)
        [...document.querySelectorAll(#{"#{BOTTOM_BAR} a".to_json})].flatMap((entry) => {
          const box = entry.getBoundingClientRect();
          return [box.left, box.right];
        })
      JS
      assert_equal edges.sort, edges
      assert_operator edges.first, :>=, 0
      assert_operator edges.last, :<=, PHONE.first
    end

    # Whether the middle of an element's first line, the first tag in it, is in view with nothing over it.
    def on_screen?(selector, tag = "p")
      page.evaluate_script(<<~JS)
        (() => {
          const line = document.querySelector(#{"#{selector} #{tag}".to_json}), box = line.getBoundingClientRect();
          return line.contains(document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2));
        })()
      JS
    end

    # Where each step sits on the screen, in order.
    def step_boxes
      page.evaluate_script("[...document.querySelectorAll('[data-zakah-step]')].map((step) => step.getBoundingClientRect().toJSON())")
    end

    # Where the card's parts sit on the screen, each named by its data-zakah- hook.
    def boxes(*names)
      page.evaluate_script(<<~JS)
        #{names.to_json}.map((name) => document.querySelector(`[data-zakah-${name}]`).getBoundingClientRect().toJSON())
      JS
    end

    # The card's right edge, what overflows inside it, and how far the document and #main scroll sideways.
    def assert_card_fits_the_phone
      widths = page.evaluate_script(<<~JS)
        (() => {
          const doc = document.documentElement, main = document.getElementById("main");
          const card = document.querySelector("[data-zakah-summary]");
          const rect = card.getBoundingClientRect();
          return { screen: doc.clientWidth, card_left: rect.left, card_right: rect.right,
                   card: card.scrollWidth - card.clientWidth, doc: doc.scrollWidth - doc.clientWidth,
                   main: main.scrollWidth - main.clientWidth };
        })()
      JS

      assert_operator widths["card_left"], :>=, 0, widths.inspect
      assert_operator widths["card_right"], :<=, widths["screen"], widths.inspect
      assert_operator widths["card"], :<=, 0, widths.inspect
      assert_operator widths["doc"], :<=, 0, widths.inspect
      assert_operator widths["main"], :<=, 0, widths.inspect
    end

    # How far the document and the open dialog's scroll boxes scroll sideways, and each part of the
    # preview's table that sits outside the table.
    def assert_preview_fits_the_phone
      widths = page.evaluate_script(<<~JS)
        (() => {
          const doc = document.documentElement, dialog = document.querySelector("dialog[open]");
          const scrollers = [doc, ...dialog.querySelectorAll("*")].filter((box) => box === doc || ["auto", "scroll"].includes(getComputedStyle(box).overflowX));
          const table = dialog.querySelector("table").getBoundingClientRect();
          const outside = [...dialog.querySelectorAll("tbody th, tbody span")].filter((part) => {
            const box = part.getBoundingClientRect();
            return box.left < table.left || box.right > table.right;
          }).map((part) => part.textContent.trim());
          return { sideways: Math.max(...scrollers.map((box) => box.scrollWidth - box.clientWidth)), outside: outside,
                   table_right: table.right, screen: doc.clientWidth };
        })()
      JS

      assert_equal [ 0, [] ], widths.values_at("sideways", "outside"), widths.inspect
      assert_operator widths["table_right"], :<=, widths["screen"], widths.inspect
    end

    # How far the document, #main and every scroll box in the open dialog scroll sideways, and each
    # account's name, switch, kind select and ruling text that sits outside the screen or its section.
    def assert_form_fits_the_phone
      widths = page.evaluate_script(<<~JS)
        (() => {
          const doc = document.documentElement, main = document.getElementById("main");
          const dialog = document.querySelector("dialog[open]");
          const scrollers = [...dialog.querySelectorAll("*")].filter((box) => ["auto", "scroll"].includes(getComputedStyle(box).overflowX));
          const outside = [...dialog.querySelectorAll("form section")].flatMap((section) => {
            const frame = section.getBoundingClientRect();
            return [...section.querySelectorAll("tr span, tr label, tr select")].filter((part) => {
              const box = part.getBoundingClientRect();
              return box.width > 0 && (box.left < Math.max(frame.left, 0) || box.right > Math.min(frame.right, doc.clientWidth));
            }).map((part) => part.textContent.trim() || part.id || part.htmlFor);
          });
          return { doc: doc.scrollWidth - doc.clientWidth, main: main.scrollWidth - main.clientWidth,
                   scrollers: scrollers.map((box) => box.scrollWidth - box.clientWidth), outside: outside };
        })()
      JS

      assert_operator widths["scrollers"].size, :>=, 2, widths.inspect
      assert_equal [ 0, 0, [ 0 ] * widths["scrollers"].size, [] ],
                   widths.values_at("doc", "main", "scrollers", "outside"), widths.inspect
    end

    # Where each of the parts, CSS selectors, sits in the accounts form's row of account.
    def account_row_boxes(account, *parts)
      page.evaluate_script(<<~JS)
        (() => {
          const row = document.getElementById(#{dom_id(account, :zakah_included).to_json}).closest("tr");
          return #{parts.to_json}.map((part) => row.querySelector(part).getBoundingClientRect().toJSON());
        })()
      JS
    end

    # Example A read on today, with its start confirmed and every other account answered.
    def seed_example_a(today, through: today)
      travel_to_family_day(@user, today)
      @user.family.update!(date_format: "%Y-%m-%d")
      seed_anniversary_example(@user, through: through)
      answer_other_accounts
      assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
      enable_zakah
    end

    # Example J-moved, read on 2025-12-01: Checking Account falls to 200 on 2025-10-01 and stays there,
    # and the other 9,800 sits from that day in "New savings", an account never asked about.
    def seed_example_j_moved
      travel_to_family_day(@user, Date.new(2025, 12, 1))
      @user.family.update!(date_format: "%Y-%m-%d")
      seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, Date.new(2025, 10, 1) => 200)
      seed_metal_quotes(HAWL_START_ON - 7.months, Date.new(2025, 12, 1))
      answer_other_accounts
      assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 0, currency: "USD",
                                accountable: Depository.new, status: "active")
      { HAWL_START_ON - 1 => 0, Date.new(2025, 10, 1) => 9_800 }.each do |date, balance|
        create_balance(account: savings, date: date, balance: balance)
      end
      enable_zakah
    end

    def create_crypto_account(name)
      Account.create!(family: @user.family, owner: @user, name: name, balance: 10, currency: "USD",
                      accountable: Crypto.new, status: "active")
    end

    def answer_other_accounts
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: false)
      end
    end

    # Opens the start-date form from the hawl step, sends date, and once the
    # form asks what it means, answers meaning and sends it again.
    def send_start_date(date, meaning:)
      open_step("hawl")
      within("[data-zakah-step=hawl]") { click_link I18n.t("zakah.hawl.change_form") }
      within("dialog[open]") do
        execute_script("arguments[0].value = arguments[1]", find("input[type=date][name='zakah_setting[hawl_start_on]']"), date)
        click_button "Save"
      end
      within("dialog[open] fieldset") { find("label[data-zakah-meaning=#{meaning}]").click }
      within("dialog[open]") { click_button "Save" }
    end

    def open_step(key)
      find("details#zakah-step-#{key}:not([open]) > summary").click if has_selector?("details#zakah-step-#{key}:not([open])", wait: 0)
    end

    def enable_zakah
      @user.update!(preferences: @user.preferences.merge("zakah_enabled" => true))
    end

    def rendered_steps
      assert_selector "[data-zakah-step]", count: STEPS.size
      all("[data-zakah-step]").map { |step| step["data-zakah-step"] }
    end
end
