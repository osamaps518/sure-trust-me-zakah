require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::ReportTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ZakahWalkTestHelper

  test "confirmation changes the valuation from today to the completed anniversary" do
    user = users(:family_admin)
    travel_to_family_day(user, HAWL_TODAY)
    seed_anniversary_example(user)

    proposed = Zakah::Report.new(user)
    assert_equal :incomplete, proposed.result.status
    assert_equal HAWL_START_ON, proposed.hawl.found_start_on
    assert_equal HAWL_TODAY, proposed.valued_on
    assert_equal Money.new(30_000, "USD"), proposed.net.net.amount
    assert_includes proposed.result.gaps.map(&:reason), :hawl_start_unconfirmed

    assert user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    confirmed = Zakah::Report.new(user)
    assert_equal HAWL_ANNIVERSARY_ON, confirmed.valued_on
    assert_equal Money.new(20_000, "USD"), confirmed.net.net.amount
    assert_equal :due, confirmed.result.status
    assert_equal Money.new(500, "USD"), confirmed.result.due
  end

  test "a saved year is listed and the next hawl starts at its anniversary" do
    user = users(:family_admin)
    travel_to_family_day(user, HAWL_TODAY)
    seed_anniversary_example(user)
    user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    year = save_due_year(user, HAWL_ANNIVERSARY_ON, 500)

    report = Zakah::Report.new(user)

    assert_equal [ [ year.anniversary_on, false ] ], report.years.map { |listed| [ listed.anniversary_on, listed.provisional? ] }
    assert_equal HAWL_ANNIVERSARY_ON, report.hawl.confirmed_start_on
    assert_not report.hawl.complete
    assert_equal HAWL_START_ON, user.zakah_setting.reload.hawl_start_on
  end

  test "saved years are listed newest first and the hawl starts at the latest one" do
    user = users(:family_admin)
    today = Date.new(2027, 6, 7)
    travel_to_family_day(user, today)
    seed_anniversary_example(user, through: today)
    user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    save_due_year(user, HAWL_ANNIVERSARY_ON, 500)
    save_due_year(user, Date.new(2027, 6, 6), 750)

    report = Zakah::Report.new(user)

    assert_equal [ Date.new(2027, 6, 6), HAWL_ANNIVERSARY_ON ], report.years.map(&:anniversary_on)
    assert_equal [ Money.new(750, "USD"), Money.new(500, "USD") ], report.years.map(&:due)
    assert_equal Date.new(2027, 6, 6), report.hawl.confirmed_start_on
  end

  test "a completed hawl with no saved year is valued without saving it" do
    user = users(:family_admin)
    travel_to_family_day(user, HAWL_TODAY)
    seed_anniversary_example(user)
    user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)

    report = Zakah::Report.new(user)

    assert report.hawl.complete
    assert_equal Money.new(500, "USD"), report.result.due
    assert_empty user.zakah_years
  end

  test "example A: the completed year is listed as provisional until it is recorded" do
    seed_example_a

    year = Zakah::Report.new(@user).years.sole

    assert_equal [ HAWL_ANNIVERSARY_ON, HAWL_START_ON, :due, Money.new(500, "USD"), nil, nil ],
                 [ year.anniversary_on, year.start_on, year.outcome, year.due, year.paid_on, year.record ]
    assert year.provisional?
    assert_not year.paid?

    Zakah::YearRecorder.new(@user).record_pending
    year = Zakah::Report.new(@user).years.sole

    assert_equal [ HAWL_ANNIVERSARY_ON, HAWL_START_ON, :due, Money.new(500, "USD"), nil ],
                 [ year.anniversary_on, year.start_on, year.outcome, year.due, year.paid_on ]
    assert_not year.provisional?
    assert_equal "20000.00", year.record.dig("figures", "net")
  end

  test "example B: only the oldest year with no row is provisional, above the recorded ones" do
    seed_example_a(today: Date.new(2027, 6, 7))

    assert_equal [ [ HAWL_ANNIVERSARY_ON, true ] ], listed_years

    save_due_year(@user, HAWL_ANNIVERSARY_ON, 500)
    years = Zakah::Report.new(@user).years

    assert_equal [ [ Date.new(2027, 6, 6), true ], [ HAWL_ANNIVERSARY_ON, false ] ],
                 years.map { |year| [ year.anniversary_on, year.provisional? ] }
    assert_equal [ Money.new(750, "USD"), Money.new(500, "USD") ], years.map(&:due)
    assert_equal HAWL_ANNIVERSARY_ON, years.first.start_on
  end

  test "example G: nothing follows a year recorded as unknown, and the running cycle stays on it" do
    seed_example_g
    Zakah::YearRecorder.new(@user).record_pending

    report = Zakah::Report.new(@user)

    assert_equal [ [ Date.new(2023, 5, 22), false ] ], listed_years
    assert_equal :unknown, report.years.sole.outcome
    assert_equal Date.new(2023, 5, 22), report.hawl.anniversary_on
  end

  test "an unknown year saved before the record lists the paid year after it, and nothing provisional" do
    seed_example_a(today: Date.new(2027, 6, 7))
    @user.zakah_years.create!(anniversary_on: HAWL_START_ON, outcome: "unknown")
    save_due_year(@user, HAWL_ANNIVERSARY_ON, 500).update!(paid_on: HAWL_TODAY)

    report = Zakah::Report.new(@user)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, false, :paid ], [ HAWL_START_ON, false, :unknown ] ],
                 report.years.map { |year| [ year.anniversary_on, year.provisional?, year.status ] }
    assert_not report.needs_recording?
  end

  test "the years and the running cycle come from one read of the saved years" do
    seed_example_a
    inserted = false
    insert_after_first_read = ->(*, payload) do
      next if inserted || !payload[:sql].include?('FROM "zakah_years"')

      inserted = true
      save_due_year(@user, HAWL_ANNIVERSARY_ON, 500)
    end

    report = ActiveSupport::Notifications.subscribed(insert_after_first_read, "sql.active_record") { Zakah::Report.new(@user) }

    assert inserted
    assert_equal [ [ HAWL_ANNIVERSARY_ON, true ] ], report.years.map { |year| [ year.anniversary_on, year.provisional? ] }
    assert report.hawl.complete
    assert_equal HAWL_ANNIVERSARY_ON, report.hawl.anniversary_on
  end

  test "a completed year with no row needs recording, until it is recorded" do
    seed_example_a

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  test "an account never asked about holds the recording back" do
    seed_example_a
    seed_new_savings

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  test "a year waits while its prices import, and until the retry once the import has run" do
    seed_example_a
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2025, 7, 21)).delete_all
    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?

    ExchangeRate.stubs(:import_provider_rates).returns(0)
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)

    assert_not Zakah::Report.new(@user).needs_recording?

    travel Zakah::PriceHistory::RETRY_AFTER + 1.minute

    assert Zakah::Report.new(@user).needs_recording?
  end

  test "an unknown year needs recording only after an answer newer than its last check" do
    seed_example_g
    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?

    travel 1.minute
    @user.zakah_setting.update!(madhab: "hanafi")

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?

    travel 1.minute
    savings = seed_new_savings

    assert_not Zakah::Report.new(@user).needs_recording?

    ZakahAccountSetting.create!(user: @user, account: savings, included: false)

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  test "an unknown year with a newer answer waits while its prices import" do
    seed_example_g
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    Zakah::YearRecorder.new(@user).record_pending
    travel 1.minute
    @user.zakah_setting.update!(madhab: "hanafi")
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2022, 12, 31)).delete_all

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  private
    # Example D's account: never asked about, 5,000 from 2026-01-10.
    def seed_new_savings
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                                accountable: Depository.new, status: "active")
      create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)
      savings
    end

    def listed_years = Zakah::Report.new(@user).years.map { |year| [ year.anniversary_on, year.provisional? ] }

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
    def seed_example_a(today: HAWL_TODAY)
      @user = users(:family_admin)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      answer_other_accounts
      confirm_start
    end

    # Example G: a start in 2022, a history from 2026-03-19, and every day of
    # the first year priced.
    def seed_example_g
      @user = users(:family_admin)
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
      seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
      answer_other_accounts
      confirm_start(Date.new(2022, 6, 1))
    end

    def save_due_year(user, anniversary_on, amount)
      user.zakah_years.create!(anniversary_on: anniversary_on, outcome: "due", due_amount: amount, currency: "USD")
    end
end
