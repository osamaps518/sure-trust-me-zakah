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
    assert_select "[data-zakah-summary-net], [data-zakah-summary-nisab], [role=img], [role=progressbar], button[aria-haspopup=dialog]",
                  count: 0
  end

  test "below nisab: the amount still needed, and when the hawl starts" do
    seed_example_i

    render_summary

    assert_card :below_nisab, pill: "Below nisab", headline: "$195.00 below nisab",
                              text: "Your hawl starts the day your net zakatable wealth reaches $595.00."
    assert_select "[data-zakah-actions]", count: 0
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

  test "hawl running: the days left and the amount so far, with the ring" do
    seed_example_a(today: Date.new(2026, 6, 6))

    render_summary

    assert_card :hawl_running, pill: "Hawl running", headline: "10 days left",
                               text: "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH). So far: $250.00, an estimate until that day."
    assert_select "[data-zakah-actions]", count: 0
    assert_asks "What happens when my hawl ends?"
    assert_select "[role=progressbar][aria-label='345 of 355 days elapsed']"
    assert_select "[data-zakah-summary-net]", text: "$10,000.00"

    travel_to_family_day(@user, Date.new(2026, 6, 15))
    render_summary

    assert_select "[data-zakah-headline]", text: "1 day left"
  end

  test "year due: the amount, its date and rate, and Mark as paid for that year" do
    seed_example_a

    render_summary

    assert_card :year_due, pill: "Zakah due", headline: "$500.00",
                           text: "Due since 2026-06-16 (1 Muharram 1448 AH). 2.5% of the net zakatable wealth held that day."
    assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", new_zakah_year_payment_path("2026-06-16"),
                  text: "Mark as paid"
    assert_asks "How was my zakah for the year due 2026-06-16 (1 Muharram 1448 AH) worked out?"
    assert_select "[role=progressbar]", count: 0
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
    assert_select "[role=progressbar]", count: 0
  end

  test "reset: why the hawl started again, when it reached nisab again, and Confirm this date" do
    seed_example_j

    render_summary

    assert_card :reset, pill: "Hawl reset", headline: "Your hawl started again",
                        text: "On 2025-10-01 (9 Rabi al-Thani 1447 AH) your net zakatable wealth fell to $200.00, below the nisab of " \
                              "$595.00, so the year that began on 2025-06-26 (1 Muharram 1447 AH) no longer counts. It reached nisab " \
                              "again on 2025-10-31 (9 Jumada al-Ula 1447 AH)."
    assert_select "[data-zakah-actions]" do
      assert_select "form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "form input[name='zakah_setting[hawl_start_on]'][value='2025-10-31']"
      assert_select "form input[name='meaning'][value='new_hawl']"
    end
    assert_asks "Why did my hawl start again?"
  end

  test "a reset below nisab today waits for nisab, with no Confirm" do
    seed_example_j(return_to_nisab: false)

    render_summary

    assert_select "[data-zakah-summary=reset] [data-zakah-text]", text: /no longer counts\. A new hawl starts when your wealth reaches nisab again\.\z/
    assert_select "[data-zakah-actions]", count: 0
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

    assert_select "[data-zakah-summary=reset] [data-zakah-text]",
                  text: /no longer counts\. The day it reached nisab again can't be found\. Above nisab since at least 2025-07-03\.\z/
    assert_select "[data-zakah-actions]" do
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path, text: "Confirm your hawl start date"
      assert_select "button", count: 0
    end
  end

  test "incomplete: the blocker's message, with no count when nothing follows it, and no popover" do
    seed_example_l(confirm: false)

    render_summary

    assert_card :incomplete, pill: "Estimate incomplete", headline: "Bitcoin has no settled ruling in this madhab yet."
    assert_select "[data-zakah-more]", count: 0
    assert_asks "Bitcoin has no settled ruling in this madhab yet. How does this affect my zakah estimate, and what can I do about it?"
    assert_select "button[aria-haspopup=dialog]", count: 0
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
  end

  test "incomplete: a missing price once the import has run has no action" do
    seed_example_a(confirm: false)
    ExchangeRate.where(from_currency: %w[XAU XAG]).delete_all

    render_summary

    assert_card :incomplete, pill: "Estimate incomplete", headline: "Gold price unavailable for this date."
    assert_select "[data-zakah-more]", text: "1 more to review"
    assert_select "[data-zakah-actions]", count: 0
  end

  test "incomplete: an earlier unknown year holds the cycle back, with no action and no popover though its result is due" do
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
    assert_select "[data-zakah-actions], [data-zakah-more], button[aria-haspopup=dialog]", count: 0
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
  end

  test "a running hawl with no amount so far says only when it ends" do
    today = Date.new(2026, 3, 10)
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, Date.new(2026, 3, 1) => 400)
    seed_metal_quotes(HAWL_START_ON - 7.months, today)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")

    render_summary

    assert_card :hawl_running, headline: "98 days left", text: "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH)."
    assert_no_match "So far", rendered
  end

  private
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

    # Example L: Example A, plus Bitcoin ticked and holding 2,000 every day.
    def seed_example_l(**)
      seed_example_a(**)
      bitcoin = accounts(:crypto)
      ZakahAccountSetting.find_by!(user: @user, account: bitcoin).update!(included: true)
      create_balance(account: bitcoin, date: Date.new(2024, 1, 1), balance: 2000)
    end
end
