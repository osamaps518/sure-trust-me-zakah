require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::SummaryViewTest < ActionView::TestCase
  include ZakahWalkTestHelper

  helper ZakahHelper

  setup do
    @user = users(:family_admin)
    @user.family.update!(date_format: "%Y-%m-%d")
    Current.stubs(:family).returns(@user.family)
    Current.stubs(:user).returns(@user)
  end

  test "setup: three steps to the first estimate, the first naming the madhab, and Choose accounts" do
    seed_example_a(confirm: false)
    ZakahAccountSetting.where(user: @user).delete_all

    render_summary

    assert_card :setup, pill: "Getting started", headline: "Three steps to your first estimate"
    assert_select "[data-zakah-setup-steps] li", count: 3
    assert_select "[data-zakah-setup-steps] li:nth-child(1)", text: /\AYour numbers follow Maliki\.\s+Change it if you follow another madhab\.\z/ do
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path
    end
    assert_select "[data-zakah-setup-steps] li:nth-child(2)", text: "Choose the accounts that hold your wealth."
    assert_select "[data-zakah-setup-steps] li:nth-child(3)", text: "Confirm the day your wealth first reached nisab."
    assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: "Choose accounts"
    assert_asks "How do I set up my zakah?"
    assert_select "[data-zakah-summary-net], [data-zakah-summary-nisab], [role=img], button[aria-haspopup=dialog]",
                  count: 0
  end

  test "below nisab: the amount still needed, and when the hawl starts" do
    seed_example_i

    render_summary

    assert_card :below_nisab, pill: "Below nisab", headline: "$195.00 below nisab",
                              text: "Your hawl starts the day your net zakatable wealth reaches $595.00."
    assert_select "[data-zakah-actions]", count: 0
    assert_select "[role=img][aria-label='Net zakatable wealth is below nisab']", count: 1
    assert_asks "How is my nisab calculated, and how close am I to reaching it?"
  end

  test "start found: the date found, its anniversary, Confirm this date and Use another date" do
    seed_example_a(today: Date.new(2026, 6, 6), confirm: false)

    render_summary

    assert_card :start_found, pill: "Nisab reached", headline: "You reached nisab on 2025-06-26 (1 Muharram 1447 AH)",
                              text: "With this start date, your hawl anniversary is 2026-06-16 (1 Muharram 1448 AH)."
    assert_select "[data-zakah-actions]" do
      assert_select "form[action=?][method=post] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "form input[name='_method'][value='patch']"
      assert_select "form input[name='zakah_setting[hawl_start_on]'][value='2025-06-26']"
      assert_select "form input[name='meaning'][value='new_hawl']"
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path, text: "Use another date"
    end
    assert_asks "What does reaching nisab on this date mean for my zakah?"
  end

  test "hawl running: the days left and its end date, with no ring and no bar above nisab" do
    seed_example_a(today: Date.new(2026, 6, 6))

    render_summary

    assert_card :hawl_running, pill: "Hawl running", headline: "10 days left",
                               text: "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH)."
    assert_select "[data-zakah-actions]", count: 0
    assert_asks "What happens when my hawl ends?"
    assert_select "[role=progressbar], [role=img][aria-label='Net zakatable wealth is below nisab']", count: 0
    assert_select "[data-zakah-summary-net]", text: "$10,000.00"

    travel_to_family_day(@user, Date.new(2026, 6, 15))
    render_summary

    assert_select "[data-zakah-headline]", text: "1 day left"
  end

  test "year due: the amount with Mark as paid for that year right after it, then its date and rate" do
    seed_example_a

    render_summary

    assert_card :year_due, pill: "Zakah due", headline: "$500.00",
                           text: "Due since 2026-06-16 (1 Muharram 1448 AH). 2.5% of the net zakatable wealth held that day."
    assert_select "[data-zakah-headline] + [data-zakah-actions] a[href=?][data-turbo-frame=modal]", new_zakah_year_payment_path("2026-06-16"),
                  text: "Mark as paid"
    assert_select "[data-zakah-actions]", count: 1
    assert_asks "How was my zakah for the year due 2026-06-16 (1 Muharram 1448 AH) worked out?"
    assert_select "[role=img][aria-label='Net zakatable wealth is below nisab']", count: 0
  end

  test "net and nisab are two tiles, each a label over its amount, with the metal and the ask button under the nisab" do
    seed_example_a

    render_summary

    assert_select "[data-zakah-summary] [data-zakah-stat]", count: 2 do |(net, nisab)|
      assert_equal "Net zakatable wealth $20,000.00", net.text.squish
      assert_select net, ".privacy-sensitive[data-zakah-summary-net]", text: "$20,000.00"
      assert_equal "Nisab $595.00 (silver)", nisab.text.squish
      assert_select nisab, ".privacy-sensitive[data-zakah-summary-nisab]", text: "$595.00"
      assert_select nisab, "input[name='chat[content]'][value=?]", I18n.t("zakah.ask.nisab")
    end
  end

  test "while the hawl runs above nisab, the estimate is the first of three tiles, marked as one that can change" do
    seed_example_a(today: Date.new(2026, 6, 6))

    render_summary

    assert_stats "Estimated zakah $250.00 An estimate at current figures, so it can change.",
                 "Net zakatable wealth $10,000.00", "Nisab $595.00 (silver)"
    assert_select "[data-zakah-stat] .privacy-sensitive[data-zakah-summary-estimate]", text: "$250.00"
    assert_select "[data-zakah-stat] input[name='chat[content]'][value=?]", I18n.t("zakah.ask.nisab"), count: 1
  end

  test "a provisional year due explains its amount from the total, the debts and the surplus to the rate" do
    seed_example_a
    { credit_card: [ 15_000, {} ], vehicle: [ 10_000, { debt_offset: "surplus" } ] }.each do |name, (balance, answers)|
      accounts(name).balances.delete_all
      ZakahAccountSetting.find_by!(user: @user, account: accounts(name)).update!(included: true, **answers)
      create_balance(account: accounts(name), date: Date.new(2024, 1, 1), balance: balance)
    end

    render_summary

    assert_card :year_due, headline: "$375.00"
    assert_select "button[aria-label='How this amount was calculated'] svg rect[width='16'][height='20']"
    assert_select "[data-zakah-explanation=due]" do
      assert_explanation_row :total, "$20,000.00"
      assert_explanation_row :eligible_debt, "$15,000.00"
      assert_explanation_row :surplus_applied, "$10,000.00"
      assert_explanation_row :deducted, "−$5,000.00"
      assert_explanation_row :net, "$15,000.00"
      assert_explanation_row :nisab, "$595.00", label: "Nisab (silver)"
      assert_select "p", text: I18n.t("zakah.summary_explanation.reached", date: "2026-06-16 (1 Muharram 1448 AH)")
      assert_explanation_row :due, "$15,000.00 × 2.5% = $375.00"
    end
  end

  test "a recorded year due shows its own figures and families estimate, not the running cycle's" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    ExchangeRate.create!(from_currency: "AUD", to_currency: "USD", date: HAWL_ANNIVERSARY_ON, rate: 0.5)

    render_summary

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_select "[data-zakah-summary-net]", text: "$20,000.00"
    assert_select "[data-zakah-summary-nisab]", text: "$595.00"
    assert_select "p", text: /\(silver\)/
    assert_select "[data-zakah-explanation=due] [data-zakah-explanation-row=due] dd", text: "$20,000.00 × 2.5% = $500.00"
    assert_select "[data-zakah-family-food] .privacy-sensitive", text: "10 families"
    assert_no_match "$30,000.00", rendered
  end

  test "a recorded year due gives the rate it was recorded under, under the headline and in the popover" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    year = @user.zakah_years.sole
    year.update_columns(due_amount: 600, record: year.record.deep_merge("rules" => { "rate" => "0.03" }))

    render_summary

    assert_card :year_due, headline: "$600.00",
                           text: "Due since 2026-06-16 (1 Muharram 1448 AH). 3% of the net zakatable wealth held that day."
    assert_select "[data-zakah-explanation=due] [data-zakah-explanation-row=due] dd", text: "$20,000.00 × 3% = $600.00"
  end

  test "reset: why the hawl started again, when it reached nisab again, and Confirm this date" do
    seed_example_j

    render_summary

    assert_card :reset, pill: "Hawl reset", headline: "Your hawl started again",
                        text: "Your wealth fell below nisab, so that year no longer counts."
    assert_reset_facts "Fell below nisab 2025-10-01 9 Rabi al-Thani 1447 AH $200.00, nisab $595.00",
                       "Year that no longer counts 2025-06-26 Began on 1 Muharram 1447 AH",
                       "Reached nisab again 2025-10-31 9 Jumada al-Ula 1447 AH"
    assert_select "[data-zakah-reset-facts] .privacy-sensitive" do |amounts|
      assert_equal %w[$200.00 $595.00], amounts.map(&:text)
    end
    assert_select "[data-zakah-actions]" do
      assert_select "form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "form input[name='zakah_setting[hawl_start_on]'][value='2025-10-31']"
      assert_select "form input[name='meaning'][value='new_hawl']"
    end
    assert_asks "Why did my hawl start again?"
  end

  test "reset after an unknown year: Confirm corrects the date, as the date found is before that year's anniversary" do
    seed_example_a
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: "unknown")

    render_summary

    assert_select "[data-zakah-summary=reset] [data-zakah-actions]" do
      assert_select "form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "form input[name='zakah_setting[hawl_start_on]'][value='2025-10-31']"
      assert_select "form input[name='meaning'][value='correct']"
    end
  end

  test "a reset with an account never asked about says so first, with Review accounts and no Confirm until it is answered" do
    seed_example_j
    savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 0, currency: "USD",
                              accountable: Depository.new, status: "active")
    create_balance(account: savings, date: Date.new(2024, 1, 1), balance: 0)

    render_summary

    assert_select "[data-zakah-summary=reset]" do
      assert_select "[data-zakah-answer=never_asked] + [data-zakah-text] + [data-zakah-reset-facts]", text: /2025-10-01.*2025-10-31/m
      assert_select "div:has(> [data-zakah-headline]) + [data-zakah-answer=never_asked]", text: /\AWarning:/ do
        assert_select "p", text: "New savings was added since you chose your accounts. If money moved into it, the drop may not be real. " \
                                 "Choose for it first."
        assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: "Review accounts"
      end
      assert_select "[data-zakah-actions]", count: 0
    end

    [ true, false ].each do |included|
      ZakahAccountSetting.where(user: @user, account: savings).delete_all
      ZakahAccountSetting.create!(user: @user, account: savings, included: included)
      render_summary

      assert_select "[data-zakah-summary=reset]" do
        assert_select "[data-zakah-answer=never_asked]", count: 0
        assert_select "[data-zakah-actions] form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      end
    end
  end

  test "several accounts never asked about before a reset are named together" do
    seed_example_j(return_to_nisab: false)
    %w[New\ savings Gold\ box].each do |name|
      Account.create!(family: @user.family, owner: @user, name: name, balance: 0, currency: "USD", accountable: Depository.new,
                      status: "active")
    end

    render_summary

    assert_select "[data-zakah-answer=never_asked] p",
                  text: "Gold box and New savings were added since you chose your accounts. If money moved into one of them, " \
                        "the drop may not be real. Choose for them first."
    assert_select "[data-zakah-answer=never_asked] a", text: "Review accounts"
  end

  test "a reset below nisab today waits for nisab, with no Confirm" do
    seed_example_j(return_to_nisab: false)

    render_summary

    assert_card :reset, pill: "Hawl reset", headline: "Your hawl year no longer counts"
    assert_select "[data-zakah-text]", count: 0
    assert_reset_facts "Fell below nisab 2025-10-01 9 Rabi al-Thani 1447 AH $200.00, nisab $595.00",
                       "That hawl year 2025-06-26 Began on 1 Muharram 1447 AH",
                       "A new hawl starts when your wealth reaches nisab again."
    assert_select "[role=img][aria-label='Net zakatable wealth is below nisab']", count: 1
    assert_select "[data-zakah-actions]", count: 0
    assert_asks "Why does my hawl year no longer count?"
  end

  test "a reset whose return to nisab can't be found gives a lower bound and the start-date form" do
    start = HAWL_START_ON
    today = start + 9
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today, step: 1, metals: { "XAU" => 100 })
    [ start - 1, start, start + 7 ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }
    answer_other_accounts
    confirm_start

    render_summary

    assert_card :reset, pill: "Hawl reset", headline: "Your hawl year no longer counts"
    assert_select "[data-zakah-text]", count: 0
    assert_reset_facts "Fell below nisab 2025-06-28 3 Muharram 1447 AH $400.00, nisab $595.00",
                       "That hawl year 2025-06-26 Began on 1 Muharram 1447 AH",
                       "The day it reached nisab again can't be found. Above nisab since at least 2025-07-03."
    assert_select "[data-zakah-actions]" do
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path, text: "Confirm your hawl start date"
      assert_select "button", count: 0
    end
    assert_asks "Why does my hawl year no longer count?"
  end

  test "a reset when today can't be compared with nisab says so, not that the day can't be found" do
    start = HAWL_START_ON
    today = start + 9
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today, step: 1, metals: { "XAU" => 100 })
    [ start - 1, start ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }
    answer_other_accounts
    confirm_start

    render_summary

    assert_card :reset, pill: "Hawl reset", headline: "Your hawl year no longer counts"
    assert_reset_facts "Fell below nisab 2025-06-28 3 Muharram 1447 AH $400.00, nisab $595.00",
                       "That hawl year 2025-06-26 Began on 1 Muharram 1447 AH",
                       "Your wealth could not be compared with nisab on 2025-07-05."
  end

  test "incomplete: the blocker's message, with no count when nothing follows it, and no popover" do
    seed_example_l(confirm: false)

    render_summary

    assert_card :incomplete, pill: "Estimate incomplete", headline: "Bitcoin has no settled ruling in this madhab yet."
    assert_select "[data-zakah-more]", count: 0
    assert_asks "Bitcoin has no settled ruling in this madhab yet. How does this affect my zakah estimate, and what can I do about it?"
    assert_select "button[aria-haspopup=dialog]", count: 0
    assert_select "[data-zakah-actions] form[action=?][method=post]", zakah_accounts_path, count: 1 do
      assert_select "input[name='_method'][value='patch']"
      assert_select "input[type=hidden][name^='accounts']", count: 1
      assert_select "input[type=hidden][name=?][value='0']", "accounts[#{accounts(:crypto).id}][included]"
      assert_select "button", text: "Leave it out"
    end
    assert_select "[data-zakah-actions] a", count: 0
  end

  test "incomplete: a day that couldn't be compared leads, with how many more follow" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
    answer_other_accounts

    render_summary

    assert_card :incomplete, headline: "Your wealth could not be compared with nisab on 2026-03-18."
    assert_select "[data-zakah-more]", text: "1 more to review"
    assert_select "[data-zakah-more] a", count: 0
    assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path,
                  text: "Confirm your hawl start date", count: 1
  end

  test "incomplete: a missing price once the import has run has no action" do
    seed_example_a(confirm: false)
    ExchangeRate.where(from_currency: %w[XAU XAG]).delete_all

    render_summary

    assert_card :incomplete, pill: "Estimate incomplete", headline: "Gold price unavailable for this date."
    assert_select "[data-zakah-more]", text: "1 more to review"
    assert_select "[data-zakah-actions]", count: 0
  end

  test "incomplete: an earlier unknown year holds the cycle back, with Recalculate on it and no popover though its result is due" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
    answer_other_accounts
    confirm_start(Date.new(2022, 6, 1))
    Zakah::YearRecorder.new(@user).record_pending
    create_balance(account: accounts(:depository), date: Date.new(2022, 5, 31), balance: 400)
    create_balance(account: accounts(:depository), date: Date.new(2022, 6, 1), balance: 10_000)

    render_summary

    assert_card :incomplete, headline: "The year due 2023-05-22 isn't worked out yet, so later years wait for it."
    assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", new_zakah_year_recalculation_path("2023-05-22"),
                  text: "Recalculate", count: 1
    assert_select "[data-zakah-more], button[aria-haspopup=dialog]", count: 0
    assert_equal [], other_years
  end

  test "incomplete: an earlier unknown year with a paid year after it offers the start-date form" do
    seed_example_a(today: Date.new(2027, 6, 7))
    @user.zakah_years.create!(anniversary_on: HAWL_START_ON, outcome: "unknown")
    @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD",
                              paid_on: HAWL_TODAY)

    render_summary

    assert_card :incomplete, headline: "The year due 2025-06-26 isn't worked out yet, so later years wait for it."
    assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path,
                  text: "Confirm your hawl start date", count: 1
    assert_select "[data-zakah-actions] a", text: "Recalculate", count: 0
  end

  test "while prices import and a price is missing, the card says the history is downloading" do
    seed_example_a(confirm: false)
    ExchangeRate.where(from_currency: "XAG").delete_all
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new(importing: true))

    render_summary(import_prices: true)

    assert_card :incomplete, pill: "Preparing your price history…",
                             headline: "Gold, silver and exchange rate history is downloading. Reload the page in a minute."
    assert_select "span", text: "Estimate incomplete", count: 0
    assert_select "[data-zakah-actions], [data-zakah-more]", count: 0
  end

  test "a completed hawl below nisab before it is recorded speaks of its anniversary" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400)
    seed_metal_quotes(HAWL_START_ON - 7, HAWL_TODAY)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")

    render_summary

    assert_card :below_nisab, headline: "$195.00 below nisab",
                              text: "Below nisab on the hawl anniversary of 2026-06-16 (1 Muharram 1448 AH)."
    assert_no_match "Your hawl starts the day", rendered
    assert_select "[data-zakah-explanation=below_nisab]" do
      assert_select "p", text: I18n.t("zakah.summary_explanation.below", date: "2026-06-16 (1 Muharram 1448 AH)")
      assert_select "[data-zakah-explanation-row=due]", count: 0
    end
  end

  test "a running hawl with no estimate says only when it ends, over two tiles" do
    today = Date.new(2026, 3, 10)
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, Date.new(2026, 3, 1) => 400)
    seed_metal_quotes(HAWL_START_ON - 7.months, today)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")

    render_summary

    assert_card :hawl_running, headline: "98 days left", text: "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH)."
    assert_stats "Net zakatable wealth $400.00", "Nisab $595.00 (silver)"
    assert_no_match(/estimated zakah/i, rendered)
  end

  test "the valuation date, the madhab with Change, and how many accounts count, under every state but setup" do
    seed_example_a(today: Date.new(2026, 6, 6))

    render_summary

    assert_select "[data-zakah-answers] [data-zakah-valued-on]", text: "Valued on 2026-06-06"
    assert_answer :madhab, "Your numbers follow Maliki. Change" do
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change"
    end
    assert_answer :counted, "Counting 1 of 10 accounts"

    ZakahAccountSetting.where(user: @user).delete_all
    render_summary

    assert_select "[data-zakah-summary=setup]"
    assert_select "[data-zakah-answer]", count: 0
  end

  test "the count is every ticked account of every account the user can see, debts included, and 0 with nothing ticked" do
    accounts(:vehicle).update!(owner: users(:family_member))
    seed_example_a(today: Date.new(2026, 6, 6))
    card = accounts(:credit_card)
    ZakahAccountSetting.find_by!(user: @user, account: card).update!(included: true)
    card.balances.delete_all
    create_balance(account: card, date: Date.new(2024, 1, 1), balance: 1000)

    render_summary

    assert_answer :counted, "Counting 2 of 9 accounts"

    ZakahAccountSetting.where(user: @user).update_all(included: false)
    render_summary

    assert_answer :counted, "Counting 0 of 9 accounts"

    @user.family.accounts.where.not(id: card.id).update_all(status: "disabled")
    render_summary

    assert_answer :counted, "Counting 0 of 1 account"
  end

  test "an account never asked about is named in a warning under the headline, with Review accounts, and only while one is" do
    seed_example_a
    render_summary

    assert_select "[data-zakah-answer=never_asked]", count: 0

    seed_new_savings
    render_summary

    assert_select "[data-zakah-summary=year_due] div:has(> [data-zakah-headline]) + [data-zakah-answer=never_asked]", text: /\AWarning:/ do
      assert_select "p", text: "New since you chose your accounts: New savings. It isn't counted until you choose."
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: "Review accounts"
    end
    assert_select "[data-zakah-actions] a", text: "Mark as paid"
  end

  test "the warning about an account never asked about is there while the hawl runs" do
    seed_example_a(today: Date.new(2026, 6, 6))
    assert_warns_of_new_savings :hawl_running
  end

  test "the warning about an account never asked about is there with a start found, which can still be confirmed" do
    seed_example_a(confirm: false)
    assert_warns_of_new_savings :start_found
    assert_select "[data-zakah-actions] form[action=?] button", zakah_hawl_path, text: "Confirm this date"
  end

  test "the warning about an account never asked about is there below nisab" do
    seed_example_i
    assert_warns_of_new_savings :below_nisab
  end

  test "the warning about an account never asked about is there while the estimate is incomplete" do
    seed_example_l
    assert_warns_of_new_savings :incomplete
  end

  test "a recorded year due says the rules and count it was worked out under, not today's, with one link to its record" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    @user.zakah_setting.update!(madhab: "hanafi")
    card = accounts(:credit_card)
    ZakahAccountSetting.find_by!(user: @user, account: card).update!(included: true)
    create_balance(account: card, date: Date.new(2024, 1, 1), balance: 1000)
    ZakahAccountSetting.find_by!(user: @user, account: accounts(:crypto)).update!(included: true)

    render_summary

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_answer :record, "This year used Maliki rules and 1 account."
    assert_select "[data-zakah-answers] a", count: 1
    assert_select "[data-zakah-answers] a[href='#zakah-record-2026-06-16'][data-turbo=false][data-action='click->zakah-disclosures#open']",
                  text: "View this year's record"
    assert_select "[data-zakah-answer=madhab], [data-zakah-answer=counted], [data-zakah-answer=left_out], [data-zakah-valued-on]", count: 0
  end

  test "a recorded year due under the user's own rules gives the name saved with it, and counts its accounts" do
    seed_example_a(today: Date.new(2026, 6, 25))
    @user.zakah_setting.update!(madhab: "custom", custom_madhab_name: "Family rules",
                                custom_rules: { "worn_jewelry" => "counted", "debt_method" => "none", "hawl_break" => "any_day" })
    card = accounts(:credit_card)
    ZakahAccountSetting.find_by!(user: @user, account: card).update!(included: true)
    create_balance(account: card, date: Date.new(2024, 1, 1), balance: 1000)
    record_on(HAWL_TODAY)
    @user.zakah_setting.update!(custom_madhab_name: "New rules")

    render_summary

    assert_answer :record, "This year used your own rules (Family rules) and 2 accounts."
  end

  test "a provisional year due keeps today's answers, with no link to a record" do
    seed_example_a

    render_summary

    assert_select "[data-zakah-summary=year_due]"
    assert_answer :madhab, "Your numbers follow Maliki. Change"
    assert_answer :counted, "Counting 1 of 10 accounts"
    assert_select "[data-zakah-answer=record], a[href^='#zakah-record-']", count: 0
  end

  test "a recorded year due with no record says so, with no link and no count" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    @user.zakah_years.sole.update_columns(record: {})

    render_summary

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_select "[data-zakah-answers]" do |footers|
      assert_equal "No record of what counted for this year.", footers.first.text.squish
    end
    assert_select "[data-zakah-answers] a", count: 0
  end

  test "each other unpaid due year has its line linking to its row in the history, newest first, and the year that leads has none" do
    seed_example_a(today: Date.new(2028, 5, 26))
    record_on(Date.new(2027, 6, 7))
    travel_to_family_day(@user, Date.new(2027, 6, 7))
    render_summary

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$750.00"
    assert_equal [ "2026-06-16" ], other_years
    assert_select "[data-zakah-other-year='2026-06-16']" do |lines|
      assert_equal "$500.00 due since 2026-06-16 (1 Muharram 1448 AH). See in zakah history", lines.first.text.squish
      assert_select "a", count: 1
      assert_select "a[href='#zakah-year-2026-06-16'][data-turbo=false]", text: "See in zakah history"
    end

    travel_to_family_day(@user, Date.new(2028, 5, 26))
    render_summary

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$750.00"
    assert_select "[data-zakah-actions] a[href=?]", new_zakah_year_payment_path("2028-05-25")
    assert_equal [ "2027-06-06", "2026-06-16" ], other_years
    assert_select "[data-zakah-other-year='2027-06-06'] a[href='#zakah-year-2027-06-06']"
  end

  test "a paid year, a year with nothing due and an unknown year have no line" do
    seed_example_a(today: Date.new(2027, 6, 7))
    record_on(Date.new(2027, 6, 7))
    @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON).mark_paid(on: Date.new(2027, 6, 7))
    render_summary

    assert_select "[data-zakah-summary=year_due]"
    assert_equal [], other_years

    reset_zakah_data
    seed_example_c
    Zakah::YearRecorder.new(@user).record_pending
    render_summary

    assert_equal "nothing_due", ZakahYear.sole.outcome
    assert_equal [], other_years
  end

  test "a due year past its 28 days has its line in every state, setup and below nisab included" do
    seed_example_a(today: Date.new(2026, 7, 27))
    record_on(HAWL_TODAY)
    render_summary

    assert_select "[data-zakah-summary=hawl_running]"
    assert_equal [ "2026-06-16" ], other_years

    ZakahAccountSetting.where(user: @user).delete_all
    render_summary

    assert_select "[data-zakah-summary=setup]"
    assert_equal [ "2026-06-16" ], other_years

    reset_zakah_data
    seed_example_c
    record_on(HAWL_TODAY)
    travel_to_family_day(@user, Date.new(2026, 6, 25))
    year = @user.zakah_years.create!(anniversary_on: Date.new(2025, 6, 26), start_on: Date.new(2024, 7, 7), outcome: "due",
                                     due_amount: 500, currency: "USD")
    year.update_columns(created_at: 40.days.ago)
    render_summary

    assert_select "[data-zakah-summary=below_nisab]"
    assert_equal [ "2025-06-26" ], other_years
  end

  test "left out names an unticked account the app can't rule on, never another unticked one" do
    accounts(:crypto).update_columns(status: "disabled")
    seed_example_a(today: Date.new(2026, 6, 6))
    render_summary

    assert_not ZakahAccountSetting.find_by!(user: @user, account: accounts(:connected)).included
    assert_select "[data-zakah-answer=left_out]", count: 0

    accounts(:crypto).update_columns(status: "active")
    ZakahAccountSetting.create!(user: @user, account: accounts(:crypto), included: false)
    render_summary

    assert_answer :left_out, "Of the accounts not counted, Bitcoin needs review or a gold weight."
  end

  test "left out names two accounts, and counts three with a link to the assets step" do
    seed_example_a(today: Date.new(2026, 6, 6))
    leave_out_crypto("Coins")
    render_summary

    assert_answer :left_out, "Of the accounts not counted, Bitcoin and Coins need review or a gold weight."

    leave_out_crypto("Ether")
    render_summary

    assert_answer :left_out, "Of the accounts not counted, 3 need review or a gold weight. See them" do
      assert_select "a[href='#zakah-step-assets'][data-turbo=false][data-action='click->zakah-disclosures#open']", text: "See them"
    end
  end

  private
    def leave_out_crypto(name)
      account = Account.create!(family: @user.family, owner: @user, name: name, balance: 10, currency: "USD",
                                accountable: Crypto.new, status: "active")
      ZakahAccountSetting.create!(user: @user, account: account, included: false)
    end

    def assert_explanation_row(key, value, label: nil)
      assert_select "[data-zakah-explanation-row=#{key}]" do
        assert_select "dt", text: label if label
        assert_select "dd.privacy-sensitive", text: value
      end
    end

    # What the tiles say, in order.
    def assert_stats(*stats)
      assert_select "[data-zakah-summary] [data-zakah-stat]" do |shown|
        assert_equal stats, shown.map { |stat| stat.text.squish }
      end
    end

    def assert_answer(key, text, &)
      assert_select("[data-zakah-answer=#{key}]", count: 1) do |lines|
        assert_equal text, lines.first.text.squish
        yield if block_given?
      end
    end

    def assert_warns_of_new_savings(state)
      seed_new_savings
      render_summary

      assert_select "[data-zakah-summary=#{state}] div:has(> [data-zakah-headline]) + [data-zakah-answer=never_asked] a[href=?]",
                    edit_zakah_accounts_path, text: "Review accounts"
    end

    # The anniversaries of the unpaid years listed under the card, top to bottom.
    def other_years = css_select("[data-zakah-other-year]").map { |line| line["data-zakah-other-year"] }

    def render_summary(import_prices: false)
      render partial: "zakah/summary", locals: { report: Zakah::Report.new(@user, import_prices: import_prices) }
    end

    def assert_card(state, headline:, pill: nil, text: nil)
      assert_select "[data-zakah-summary=#{state}]" do
        assert_select "span", text: pill if pill
        assert_select "[data-zakah-headline]", text: headline
        assert_select "[data-zakah-text]", text: text if text
      end
    end

    # What a reset's row of facts says, in order: two tiles, then the third or the sentence in its place.
    def assert_reset_facts(*facts)
      assert_select "[data-zakah-summary=reset] [data-zakah-reset-facts] > *" do |shown|
        assert_equal facts, shown.map { |fact| fact.text.squish }
      end
    end

    def assert_asks(question)
      assert_select "[data-zakah-summary] input[name='chat[content]']" do |inputs|
        assert_equal question, inputs.first["value"]
      end
    end

    # Records what is pending on the given day, then comes back to today.
    def record_on(day)
      today = Date.current
      travel_to_family_day(@user, day)
      Zakah::YearRecorder.new(@user).record_pending
      travel_to_family_day(@user, today)
    end

    # Every visible account but Checking Account answered in the accounts form.
    def answer_other_accounts
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: false)
      end
    end

    def confirm_start(start_on = HAWL_START_ON)
      ZakahSetting.create!(user: @user, hawl_start_on: start_on, hawl_confirmed_at: Time.current)
    end

    # Example A, read on today, with every other account answered.
    def seed_example_a(today: HAWL_TODAY, confirm: true)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      answer_other_accounts
      confirm_start if confirm
    end

    # Example I: 400 in Checking Account on every day, read on 2026-06-17.
    def seed_example_i
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, Date.new(2024, 1, 1) => 400)
      seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
      answer_other_accounts
    end

    # Example J: 10,000 from the confirmed start, 200 from 2025-10-01, and
    # 10,000 again from 2025-10-31 unless it stays at 200, read on 2025-12-01.
    def seed_example_j(return_to_nisab: true)
      today = Date.new(2025, 12, 1)
      travel_to_family_day(@user, today)
      balances = { HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, Date.new(2025, 10, 1) => 200 }
      balances[Date.new(2025, 10, 31)] = 10_000 if return_to_nisab
      seed_checking_balances(@user, balances)
      seed_metal_quotes(HAWL_START_ON - 7.months, today)
      answer_other_accounts
      confirm_start
    end

    # Example C: Hanafi, below nisab on the anniversary, read on 2026-06-17.
    def seed_example_c
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                    HAWL_ANNIVERSARY_ON => 400)
      seed_metal_quotes(HAWL_START_ON - 7, Date.new(2026, 6, 25))
      answer_other_accounts
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    end

    # Clears the years, answers and prices, to seed another example in the same test.
    def reset_zakah_data
      [ ZakahYear, ZakahSetting, ZakahAccountSetting, ExchangeRate ].each(&:delete_all)
    end

    # Example D's account: never asked about, 5,000 from 2026-01-10.
    def seed_new_savings
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                                accountable: Depository.new, status: "active")
      create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)
      savings
    end

    # Example L: Example A, plus Bitcoin ticked and holding 2,000 every day.
    def seed_example_l(**)
      seed_example_a(**)
      bitcoin = accounts(:crypto)
      ZakahAccountSetting.find_by!(user: @user, account: bitcoin).update!(included: true)
      create_balance(account: bitcoin, date: Date.new(2024, 1, 1), balance: 2000)
    end
end
