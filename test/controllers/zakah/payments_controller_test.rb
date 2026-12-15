require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

# The examples are Batch 1's (docs/specs-zakah/journey.md): A, one year due
# 500.00; C, nothing due; D, an account never asked about; F, prices the
# provider can't give; G, a start older than the history.
class Zakah::PaymentsControllerTest < ActionDispatch::IntegrationTest
  include ZakahWalkTestHelper

  setup do
    Balance.delete_all
    @user = users(:family_admin)
    @user.update!(preferences: (@user.preferences || {}).merge("preview_features_enabled" => true, "zakah_enabled" => true))
    @user.family.update!(date_format: "%d.%m.%Y")
    accounts(:crypto).update_columns(status: "disabled")
    @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
      ZakahAccountSetting.create!(user: @user, account: account, included: false)
    end
    travel_to_family_day(@user, HAWL_TODAY)
    sign_in @user
    ensure_tailwind_build
  end

  test "paying a recorded year on a date, then undoing, keeps the year and the hawl" do
    seed_example_a(Date.new(2026, 6, 20))
    setting = @user.zakah_setting
    confirmed_at = setting.hawl_confirmed_at
    Zakah::YearRecorder.new(@user).record_pending
    year = @user.zakah_years.sole
    recorded = year.attributes.except("paid_on", "updated_at")

    get new_zakah_year_payment_path("2026-06-16")

    assert_response :success
    assert_select "p", text: "$500.00 for the zakah year that ended on 16.06.2026"
    assert_select "input[type=date][name=paid_on][value='2026-06-20']"

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-18", expected_due: "500.00" }

    assert_redirected_to zakah_path
    get zakah_path
    assert_select "[data-zakah-anniversary='2026-06-16'][data-zakah-year=paid]" do
      assert_select "span", text: "Paid on 18.06.2026"
      assert_select "form[action=?] button[data-turbo-confirm]", zakah_year_payment_path("2026-06-16"), text: "Undo" do |buttons|
        assert_equal "Undo this payment?", JSON.parse(buttons.first["data-turbo-confirm"]).fetch("title")
      end
      assert_select "a", text: "Mark as paid", count: 0
    end

    delete zakah_year_payment_path("2026-06-16")

    assert_redirected_to zakah_path
    get zakah_path
    assert_select "[data-zakah-anniversary='2026-06-16'][data-zakah-year=due]" do
      assert_select "p", text: "$500.00"
      assert_select "a[href=?]", new_zakah_year_payment_path("2026-06-16"), text: "Mark as paid"
      assert_select "details[data-zakah-record]"
    end
    assert_equal recorded, year.reload.attributes.except("paid_on", "updated_at")
    assert_equal HAWL_START_ON, setting.reload.hawl_start_on
    assert_equal confirmed_at, setting.hawl_confirmed_at
  end

  test "paying a year no job has recorded records it and marks it paid, in that request" do
    seed_example_a

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }

    assert_redirected_to zakah_path
    year = @user.zakah_years.sole
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_equal HAWL_START_ON, year.start_on
    assert_equal "20000.00", year.record.dig("figures", "net")
    assert_equal HAWL_TODAY, year.paid_on
  end

  test "prices the provider can't give don't block paying, and the history counts the unchecked days" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    ExchangeRate.stubs(:import_provider_rates).returns(0)
    seed_example_f
    Zakah::YearRecorder.new(@user).record_pending
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)
    Zakah::YearRecorder.new(@user).record_pending

    get zakah_path

    assert_equal 0, ZakahYear.count
    assert_select "[data-zakah-anniversary='2026-06-16'][data-zakah-year=due]" do
      assert_select "span", text: "Not recorded yet"
      assert_select "a", text: "Mark as paid"
    end

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }

    year = @user.zakah_years.sole
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_equal HAWL_TODAY, year.paid_on
    get zakah_path
    assert_select "[data-zakah-anniversary='2026-06-16'] [data-zakah-unchecked-days]", text: "25 of 355 days couldn't be checked."
  end

  test "a year whose prices are still importing is neither recorded nor paid" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_f

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }

    assert_redirected_to zakah_path
    assert_equal "This year can't be worked out yet, so it can't be marked as paid. Prices for this year are still coming in.",
                 flash[:alert]
    assert_equal 0, ZakahYear.count
  end

  test "a start older than the history lists one year that can't be worked out, and can't be paid" do
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
    ZakahSetting.create!(user: @user, hawl_start_on: Date.new(2022, 6, 1), hawl_confirmed_at: Time.current)
    Zakah::RecordYearsJob.perform_now(@user)

    get zakah_path

    assert_select "[data-zakah-history] [data-zakah-year]", count: 1
    assert_select "[data-zakah-anniversary='2023-05-22'][data-zakah-year=unknown]" do
      assert_select "span", text: "Not worked out yet"
      assert_select "p.tabular-nums", count: 0
      assert_select "a", text: "Mark as paid", count: 0
      assert_select "[data-zakah-year-reason]", text: "Checking Account: its balance history starts on 19.03.2026, " \
                                                      "and not from a recorded zero, so the days before are unknown."
    end

    post zakah_year_payment_path("2023-05-22"), params: { paid_on: "2026-06-17", expected_due: "0" }

    assert_redirected_to zakah_path
    assert_equal "This year can't be worked out yet, so it can't be marked as paid. Checking Account: its balance history " \
                 "starts on 19.03.2026, and not from a recorded zero, so the days before are unknown.", flash[:alert]
    assert_not @user.zakah_years.sole.paid?

    post zakah_year_payment_path("2024-05-10"), params: { paid_on: "2026-06-17", expected_due: "0" }
    assert_response :not_found
  end

  test "paying the year after a start confirmed after an unknown year records it and marks it paid, in that request" do
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
    setting = ZakahSetting.create!(user: @user, hawl_start_on: Date.new(2022, 6, 1), hawl_confirmed_at: Time.current)
    Zakah::RecordYearsJob.perform_now(@user)
    setting.update!(hawl_start_on: Date.new(2026, 4, 19))
    seed_metal_quotes(Date.new(2026, 4, 13), Date.new(2027, 4, 10))
    travel_to_family_day(@user, Date.new(2027, 4, 10))
    sign_in @user

    post zakah_year_payment_path("2027-04-09"), params: { paid_on: "2027-04-10", expected_due: "250.00" }

    assert_redirected_to zakah_path
    year = @user.zakah_years.find_by!(anniversary_on: Date.new(2027, 4, 9))
    assert_equal [ Money.new(250, "USD"), Date.new(2026, 4, 19), Date.new(2027, 4, 10) ], [ year.due, year.start_on, year.paid_on ]
    assert @user.zakah_years.find_by!(anniversary_on: Date.new(2023, 5, 22)).outcome_unknown?
  end

  test "a malformed date or amount is refused before the year is recorded" do
    seed_example_a

    [ { paid_on: "2026-06-32", expected_due: "500.00" }, { paid_on: { day: "17" }, expected_due: "500.00" },
      { paid_on: "2026-06-17", expected_due: [ "500.00" ] }, { paid_on: "2026-06-17", expected_due: "500.00oops" } ].each do |params|
      post zakah_year_payment_path("2026-06-16"), params: params
      assert_response :bad_request
    end
    assert_equal 0, ZakahYear.count
  end

  test "a date that isn't one of the user's completed years is not found" do
    year = create_year("due", due_amount: 500)
    users(:family_member).zakah_years.create!(anniversary_on: Date.new(2025, 6, 26), outcome: "due", due_amount: 500, currency: "USD")

    [ "2026-06-15", "abc", year.id.to_s, "2025-06-26" ].each do |anniversary|
      get new_zakah_year_payment_path(anniversary)
      assert_response :not_found
      post zakah_year_payment_path(anniversary), params: { paid_on: "2026-06-17", expected_due: "500.00" }
      assert_response :not_found
      delete zakah_year_payment_path(anniversary)
      assert_response :not_found
    end
    assert_equal [ nil, nil ], ZakahYear.pluck(:paid_on)
  end

  test "with zakah turned off the payment routes go to the dashboard" do
    year = create_year("due", due_amount: 500)
    @user.update!(preferences: @user.preferences.merge("zakah_enabled" => false))

    get new_zakah_year_payment_path("2026-06-16")
    assert_redirected_to root_path
    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }
    assert_redirected_to root_path
    delete zakah_year_payment_path("2026-06-16")
    assert_redirected_to root_path
    assert_not year.reload.paid?
  end

  test "the dialog names the year and its amount, and offers the family's today" do
    @user.family.update!(timezone: "America/New_York")
    travel_to Time.utc(2026, 6, 20, 2)
    create_year("due", due_amount: 500)

    get new_zakah_year_payment_path("2026-06-16")

    assert_response :success
    assert_select "h2", text: "Mark 16.06.2026 as paid"
    assert_select "p", text: "$500.00 for the zakah year that ended on 16.06.2026"
    assert_select "label", text: /\ADate paid/
    assert_select "input[type=date][name=paid_on][value='2026-06-19']"
    assert_select "input[type=hidden][name=expected_due]"
    assert_select "button[type=submit]", text: "Mark as paid"
  end

  test "marking a recorded year paid takes the date and the amount the dialog showed" do
    year = create_year("due", due_amount: 500)

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-18", expected_due: "500.00" }
    assert_response :unprocessable_entity
    assert_select "p", text: /The date paid can't be after today\./
    assert_not year.reload.paid?

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "400.00" }
    assert_response :unprocessable_entity
    assert_select "p", text: /This year's amount is now \$500\.00\. Check it, then mark it as paid\./
    assert_not year.reload.paid?

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }
    assert_redirected_to zakah_path
    assert_equal HAWL_TODAY, year.reload.paid_on

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-10", expected_due: "500.00" }
    assert_equal HAWL_TODAY, year.reload.paid_on

    year.undo_payment
    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-01", expected_due: "500.00" }
    assert_equal Date.new(2026, 6, 1), year.reload.paid_on
  end

  test "a year with nothing due is not found, and one saved unknown before the record can't be paid" do
    create_year("nothing_due")
    unknown = create_year("unknown", on: Date.new(2025, 6, 26))

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "0" }
    assert_response :not_found

    post zakah_year_payment_path("2025-06-26"), params: { paid_on: "2026-06-17", expected_due: "0" }
    assert_redirected_to zakah_path
    assert_equal "This year can't be worked out yet, so it can't be marked as paid.", flash[:alert]
    assert_not unknown.reload.paid?
  end

  test "a year recalculated after it is found for payment, before its lock, is checked again under the lock" do
    year = create_year("due", due_amount: 500)
    found = ZakahYear.find(year.id)
    outcome = nil
    Zakah::YearRecorder.any_instance.stubs(:record_for_payment).with do
      ZakahYear.where(id: year.id).update_all(outcome: outcome, due_amount: nil)
      true
    end.returns(found)

    %w[nothing_due unknown].each do |recalculated|
      outcome = recalculated
      ZakahYear.where(id: year.id).update_all(outcome: "due", due_amount: 500)
      found.reload

      post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }

      if recalculated == "nothing_due"
        assert_response :not_found
      else
        assert_redirected_to zakah_path
        assert_equal "This year can't be worked out yet, so it can't be marked as paid.", flash[:alert]
      end
      assert_nil year.reload.paid_on
    end
  end

  test "paying a year not recorded yet records it, and marks it only at the amount the dialog showed" do
    seed_example_a

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "400.00" }

    assert_response :unprocessable_entity
    assert_select "p", text: "$500.00 for the zakah year that ended on 16.06.2026"
    assert_select "p", text: /This year's amount is now \$500\.00\. Check it, then mark it as paid\./
    year = @user.zakah_years.sole
    assert_equal Money.new(500, "USD"), year.due
    assert_not year.paid?
  end

  test "paying a year with an account never asked about records it anyway, naming the account" do
    seed_example_a
    savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                              accountable: Depository.new, status: "active")
    create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-17", expected_due: "500.00" }

    year = @user.zakah_years.sole
    assert_equal Money.new(500, "USD"), year.due
    assert_equal HAWL_TODAY, year.paid_on
    assert_equal [ "New savings" ], year.record["never_asked"]
    assert_equal [ "Checking Account" ], year.record["accounts"].map { |line| line["name"] }
  end

  test "undo clears the date paid and keeps the rest, and changes nothing on an unpaid year" do
    paid = create_year("due", due_amount: 500, paid_on: HAWL_TODAY, record: { "days" => { "total" => 355, "unchecked" => 0 } })
    unpaid = create_year("due", on: Date.new(2025, 6, 26), due_amount: 250)
    kept = paid.attributes.except("paid_on", "updated_at")

    delete zakah_year_payment_path("2026-06-16")

    assert_redirected_to zakah_path
    assert_nil paid.reload.paid_on
    assert_equal kept, paid.attributes.except("paid_on", "updated_at")

    assert_no_changes -> { unpaid.reload.attributes } do
      delete zakah_year_payment_path("2025-06-26")
    end
  end

  private
    def create_year(outcome, on: HAWL_ANNIVERSARY_ON, due_amount: nil, **attributes)
      @user.zakah_years.create!(anniversary_on: on, start_on: (HAWL_START_ON if on == HAWL_ANNIVERSARY_ON), outcome: outcome,
                                due_amount: due_amount, currency: "USD", **attributes)
    end

    # Example A with its start confirmed, read on today.
    def seed_example_a(today = HAWL_TODAY)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
    end

    # Example F: Example A with no silver price before 2025-07-22.
    def seed_example_f
      seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, HAWL_ANNIVERSARY_ON => 20_000,
                                    HAWL_TODAY => 30_000)
      seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY, metals: { "XAU" => 100 })
      seed_metal_quotes(Date.new(2025, 7, 22), HAWL_TODAY, metals: { "XAG" => 1 })
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
    end
end
