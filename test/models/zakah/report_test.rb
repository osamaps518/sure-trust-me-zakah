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

  test "example X: an unknown year before a confirmed start holds nothing back, and the running cycle follows that start" do
    seed_example_x

    report = Zakah::Report.new(@user)

    assert_equal [ Date.new(2026, 4, 19), Date.new(2027, 4, 9), false ],
                 [ report.hawl.confirmed_start_on, report.hawl.anniversary_on, report.hawl.complete ]
    assert_equal [ [ Date.new(2023, 5, 22), false ] ], listed_years

    travel_to_family_day(@user, Date.new(2027, 4, 10))

    assert_equal [ [ Date.new(2027, 4, 9), true, :due, Money.new(250, "USD") ], [ Date.new(2023, 5, 22), false, :unknown, nil ] ],
                 Zakah::Report.new(@user).years.map { |year| [ year.anniversary_on, year.provisional?, year.outcome, year.due ] }
  end

  test "example X: an unknown year still holds back a start on its anniversary, or one not confirmed" do
    seed_example_x
    [ { hawl_start_on: Date.new(2023, 5, 22) }, { hawl_confirmed_at: nil } ].each do |start|
      @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 4, 19), hawl_confirmed_at: Time.current, **start)

      [ HAWL_TODAY, Date.new(2027, 4, 10) ].each do |day|
        travel_to_family_day(@user, day)
        report = Zakah::Report.new(@user)

        assert_equal Date.new(2023, 5, 22), report.hawl.anniversary_on, "#{start} on #{day}"
        assert_equal [ [ Date.new(2023, 5, 22), false ] ], listed_years
      end
    end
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

  test "example X needs recording for the unknown year's re-check, then for the year after the start, waiting on its prices" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_x

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?

    travel_to_family_day(@user, Date.new(2027, 4, 10))

    assert Zakah::Report.new(@user).needs_recording?

    ExchangeRate.where(from_currency: "XAG", date: Date.new(2026, 4, 13)..).delete_all
    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  test "example X: the unknown year's prices waiting to retry hold back only its own re-check" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_x
    ExchangeRate.stubs(:import_provider_rates).returns(0)
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2022, 12, 31)).delete_all
    wait_to_retry(Date.new(2022, 6, 1)..Date.new(2023, 5, 22))

    assert_not Zakah::Report.new(@user).needs_recording?

    travel_to_family_day(@user, Date.new(2027, 4, 10))
    wait_to_retry(Date.new(2022, 6, 1)..Date.new(2023, 5, 22))

    assert Zakah::Report.new(@user).needs_recording?
  end

  test "example X: with two unknown years, each one's prices are checked on their own" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_x
    Zakah::YearRecorder.new(@user).record_pending
    travel_to_family_day(@user, Date.new(2027, 4, 10))
    @user.zakah_years.create!(anniversary_on: Date.new(2027, 4, 9), start_on: Date.new(2026, 4, 19), outcome: "unknown")
    ExchangeRate.stubs(:import_provider_rates).returns(0)
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2022, 12, 31)).delete_all
    wait_to_retry(Date.new(2022, 6, 1)..Date.new(2023, 5, 22))
    travel 1.minute
    @user.zakah_setting.update!(madhab: "hanafi")

    assert Zakah::Report.new(@user).needs_recording?

    Zakah::YearRecorder.new(@user).record_pending

    assert_not Zakah::Report.new(@user).needs_recording?
  end

  test "with no answer in the accounts form the state is setup" do
    seed_example_a
    ZakahAccountSetting.where(user: @user).delete_all

    report = read_report
    assert_equal :setup, report.state
    assert_no_facts report
  end

  test "example I is below nisab by $195.00" do
    seed_example_i

    report = read_report
    assert_equal :below_nisab, report.state
    assert_equal Money.new(195, "USD"), report.amount_to_nisab
    assert_no_facts report, except: :amount_to_nisab
  end

  test "example A with no start confirmed is start found, with no amount so far though the net is $30,000.00" do
    seed_example_a(confirm: false)

    report = read_report
    assert_equal :start_found, report.state
    assert_equal Money.new(30_000, "USD"), report.net.net.amount
    assert_no_facts report
  end

  test "example A while the hawl runs counts the days left and the amount so far" do
    seed_example_a(today: Date.new(2026, 6, 6))

    report = read_report
    assert_equal :hawl_running, report.state
    assert_equal 10, report.days_left
    assert_equal Money.new(250, "USD"), report.amount_so_far
    assert_no_facts report, except: %i[days_left amount_so_far]

    assert_equal 1, read_report(Date.new(2026, 6, 15)).days_left
  end

  test "example A on the day after the anniversary leads with the provisional year" do
    seed_example_a

    report = read_report
    assert_equal :year_due, report.state
    assert report.headline_year.provisional?
    assert_equal [ HAWL_ANNIVERSARY_ON, Money.new(500, "USD") ], [ report.headline_year.anniversary_on, report.headline_year.due ]
    assert_no_facts report, except: :headline_year
  end

  test "example J is a reset" do
    seed_example_j

    report = read_report
    assert_equal :reset, report.state
    assert_equal Date.new(2025, 10, 31), report.hawl.found_start_on
    assert_no_facts report
  end

  test "example L is incomplete, blocked by Bitcoin's missing ruling" do
    seed_example_l(confirm: false)

    report = read_report
    assert_equal :incomplete, report.state
    assert_equal Zakah::Gap.new(reason: :needs_review, subject: accounts(:crypto)), report.blocker
    assert_no_facts report, except: :blocker
  end

  test "a due year comes before setup, and before a reset until it is paid" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    answers = ZakahAccountSetting.where(user: @user).map(&:attributes)
    ZakahAccountSetting.where(user: @user).delete_all

    assert_equal :year_due, read_report(Date.new(2026, 6, 25)).state

    ZakahAccountSetting.insert_all!(answers)
    create_balance(account: accounts(:depository), date: Date.new(2026, 6, 20), balance: 100)

    assert_equal :year_due, read_report.state

    @user.zakah_years.sole.update!(paid_on: Date.new(2026, 6, 25))

    assert_equal :reset, read_report.state
  end

  test "a year with nothing due never leads, so the start found after it does" do
    seed_example_c(Date.new(2026, 6, 25), Date.new(2026, 6, 20) => 1000)
    record_on(HAWL_TODAY)

    report = read_report(Date.new(2026, 6, 25))
    assert_equal :start_found, report.state
    assert_equal Date.new(2026, 6, 20), report.hawl.found_start_on
  end

  test "the accounts form saved with nothing ticked is below nisab by the whole nisab, not setup" do
    seed_example_a(confirm: false)
    ZakahAccountSetting.where(user: @user).update_all(included: false)

    report = read_report
    assert_equal :below_nisab, report.state
    assert_equal Money.new(595, "USD"), report.amount_to_nisab
  end

  test "a recorded due year leads for 28 days from the day it was written, then the next hawl does" do
    seed_example_a(today: Date.new(2026, 7, 15))
    record_on(HAWL_TODAY)

    report = read_report(Date.new(2026, 7, 14))
    assert report.years.sole.headline?
    assert_equal :year_due, report.state

    report = read_report(Date.new(2026, 7, 15))
    assert_not report.years.sole.headline?
    assert_nil report.headline_year
    assert_equal :hawl_running, report.state
    assert_equal 326, report.days_left
  end

  test "the 28 days count in days of the family's time zone" do
    seed_example_a(today: Date.new(2026, 7, 14))
    @user.family.update!(timezone: "America/New_York")
    @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: "due", due_amount: 500,
                              currency: "USD", created_at: Time.utc(2026, 6, 17, 2, 30))

    assert_equal :year_due, read_report(Date.new(2026, 7, 13)).state
    assert_equal :hawl_running, read_report(Date.new(2026, 7, 14)).state
  end

  test "example B: the newer of two years in their headline time leads" do
    seed_example_a(today: Date.new(2027, 6, 7))
    record_on(Date.new(2027, 6, 7))

    report = read_report
    assert_equal [ true, true ], report.years.map(&:headline?)
    assert_equal Date.new(2027, 6, 6), report.headline_year.anniversary_on
  end

  test "a provisional year always leads, and a paid year never does" do
    seed_example_a(today: Date.new(2026, 9, 1))

    assert_equal :year_due, read_report.state

    travel_to_family_day(@user, HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    year = @user.zakah_years.sole
    year.mark_paid(on: HAWL_TODAY)

    assert_equal :hawl_running, read_report(Date.new(2026, 6, 25)).state

    year.undo_payment

    assert_equal :year_due, read_report.state
  end

  test "a due row written 40 days back, or saved before this round, never leads" do
    seed_example_a(today: Date.new(2026, 7, 27))
    year = save_due_year(@user, HAWL_ANNIVERSARY_ON, 500)
    year.update_columns(start_on: HAWL_START_ON, created_at: 40.days.ago)

    assert_nil read_report.headline_year

    year.update_columns(start_on: nil, created_at: 1.day.ago)

    report = read_report
    assert_not report.years.sole.headline?
    assert_nil report.headline_year
  end

  test "example G: an unknown year blocks with its own reason, and once its walk is due, with the year itself" do
    seed_example_g
    Zakah::YearRecorder.new(@user).record_pending

    report = read_report
    assert_equal :incomplete, report.state
    assert_equal Zakah::Gap.new(reason: :before_history, subject: accounts(:depository), on: Date.new(2026, 3, 19)), report.blocker

    create_balance(account: accounts(:depository), date: Date.new(2022, 5, 31), balance: 400)
    create_balance(account: accounts(:depository), date: Date.new(2022, 6, 1), balance: 10_000)

    report = read_report
    assert_equal Money.new(250, "USD"), report.result.due
    assert_equal :incomplete, report.state
    assert_nil report.headline_year
    assert_equal [ Zakah::Gap.new(reason: :earlier_year_unknown, on: Date.new(2023, 5, 22)) ], report.blockers
    assert_equal "The year due 2023-05-22 isn't worked out yet, so later years wait for it.", report.blocker.message
    assert_equal [ [ Date.new(2023, 5, 22), false ] ], listed_years
  end

  test "an unknown year saved before this round, with a paid year after it, blocks the cycle that completes after" do
    seed_example_a(today: Date.new(2027, 6, 7))
    @user.zakah_years.create!(anniversary_on: HAWL_START_ON, outcome: "unknown")
    save_due_year(@user, HAWL_ANNIVERSARY_ON, 500).update!(paid_on: HAWL_TODAY)

    report = read_report
    assert_equal Money.new(750, "USD"), report.result.due
    assert_equal :incomplete, report.state
    assert_equal Zakah::Gap.new(reason: :earlier_year_unknown, on: HAWL_START_ON), report.blocker
    assert_equal [ [ HAWL_ANNIVERSARY_ON, false ], [ HAWL_START_ON, false ] ], listed_years
  end

  test "each year says whether Recalculate is offered on it: unpaid, recorded and with no paid year after it" do
    seed_example_a(today: Date.new(2027, 6, 7))
    travel_to_family_day(@user, HAWL_TODAY)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, false ] ], recalculable_years

    travel_to_family_day(@user, Date.new(2027, 6, 7))
    first, second = Zakah::YearRecorder.new(@user).record_pending.years

    assert_equal [ [ Date.new(2027, 6, 6), true ], [ HAWL_ANNIVERSARY_ON, true ] ], recalculable_years

    second.mark_paid(on: Date.new(2027, 6, 7))

    assert_equal [ [ Date.new(2027, 6, 6), false ], [ HAWL_ANNIVERSARY_ON, false ] ], recalculable_years

    second.undo_payment
    first.mark_paid(on: HAWL_TODAY)

    assert_equal [ [ Date.new(2027, 6, 6), true ], [ HAWL_ANNIVERSARY_ON, false ] ], recalculable_years
  end

  test "Recalculate is offered on a year with nothing due, and on example G's unknown year" do
    seed_example_c(HAWL_TODAY)
    record_on(HAWL_TODAY)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, true ] ], recalculable_years

    [ ZakahYear, ZakahSetting, ZakahAccountSetting, ExchangeRate ].each(&:delete_all)
    seed_example_g
    Zakah::YearRecorder.new(@user).record_pending

    assert_equal [ [ Date.new(2023, 5, 22), true ] ], recalculable_years
  end

  test "Recalculate isn't offered on an unknown row saved before this round with a paid year after it" do
    seed_example_a(today: Date.new(2027, 6, 7))
    @user.zakah_years.create!(anniversary_on: HAWL_START_ON, outcome: "unknown")
    save_due_year(@user, HAWL_ANNIVERSARY_ON, 500).update!(paid_on: HAWL_TODAY)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, false ], [ HAWL_START_ON, false ] ], recalculable_years
  end

  test "the reason that leads an incomplete card, and how many follow it" do
    seed_example_l(confirm: false)

    assert_equal [ Zakah::Gap.new(reason: :needs_review, subject: accounts(:crypto)) ], read_report.blockers
  end

  test "example M: a day that couldn't be compared before today leads, with its cause after it" do
    @user = users(:family_admin)
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
    answer_other_accounts

    blockers = read_report.blockers
    assert_equal Zakah::Gap.new(reason: :hawl_day_unknown, on: Date.new(2026, 3, 18)), blockers.first
    assert_equal 2, blockers.size
  end

  test "example N: a missing metal price leads, gold before silver" do
    seed_example_a(confirm: false)
    ExchangeRate.where(from_currency: "XAG").delete_all

    assert_equal [ Zakah::Gap.new(reason: :missing_metal_quote, subject: :silver, on: HAWL_TODAY) ], read_report.blockers

    ExchangeRate.where(from_currency: "XAU").delete_all

    blockers = read_report.blockers
    assert_equal Zakah::Gap.new(reason: :missing_metal_quote, subject: :gold, on: HAWL_TODAY), blockers.first
    assert_equal 2, blockers.size
  end

  test "wealth above nisab further back than the history checked leads with the history's limit" do
    @user = users(:family_admin)
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2024, 1, 1) => 10_000)
    seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
    answer_other_accounts

    assert_equal [ Zakah::Gap.new(reason: :hawl_history_limit, on: Date.new(2025, 6, 17)) ], read_report.blockers
  end

  test "the madhab's name" do
    seed_example_a

    assert_equal "Maliki", read_report.madhab_name

    @user.zakah_setting.update!(madhab: "hanafi")
    assert_equal "Hanafi", read_report.madhab_name

    @user.zakah_setting.update!(madhab: "custom", custom_madhab_name: "Family rules")
    assert_equal "Family rules", read_report.madhab_name

    @user.zakah_setting.update!(custom_madhab_name: nil)
    assert_equal "My rules", read_report.madhab_name
  end

  test "the accounts counted are every ticked account, debts included" do
    seed_example_o

    assert_equal 2, read_report.counted_accounts_count

    ZakahAccountSetting.where(user: @user).update_all(included: false)

    assert_equal 0, read_report.counted_accounts_count
  end

  test "example D: the account never asked about" do
    seed_example_a
    seed_new_savings

    assert_equal [ "New savings" ], read_report.never_asked_accounts.map(&:name)
  end

  test "left out are the unticked accounts the app can't rule on" do
    seed_example_a
    collectable = ZakahAccountSetting.find_by!(user: @user, account: accounts(:other_asset))
    collectable.update!(asset_kind: "savings_gold")

    assert_equal [ "Bitcoin", "Collectable Account" ], read_report.left_out_accounts.map(&:name)

    ZakahAccountSetting.where(user: @user, account: [ accounts(:crypto), accounts(:other_asset) ]).update_all(included: true)

    assert_empty read_report.left_out_accounts
    assert_not ZakahAccountSetting.find_by!(user: @user, account: accounts(:connected)).included
  end

  test "a recorded year names its own madhab, count and accounts left out, not today's" do
    accounts(:crypto).update_columns(status: "disabled")
    seed_example_a
    record_on(HAWL_TODAY)
    @user.zakah_setting.update!(madhab: "hanafi")
    accounts(:crypto).update_columns(status: "active")
    ZakahAccountSetting.create!(user: @user, account: accounts(:crypto), included: false)

    report = read_report
    year = report.years.sole
    assert_equal [ "Maliki", 1, [] ], [ year.madhab_name, year.counted_accounts_count, year.left_out_accounts ]
    assert_equal [ "Hanafi", [ "Bitcoin" ] ], [ report.madhab_name, report.left_out_accounts.map(&:name) ]
  end

  test "the families estimate is the headline year's, and only while it leads" do
    seed_example_a(today: Date.new(2026, 7, 20))
    record_on(HAWL_TODAY)
    ExchangeRate.create!(from_currency: "AUD", to_currency: "USD", date: HAWL_ANNIVERSARY_ON, rate: 0.5)

    report = read_report(Date.new(2026, 6, 25))
    assert_equal :hawl_pending, report.result.status
    assert_equal 10, report.family_food.families

    report = read_report(Date.new(2026, 7, 20))
    assert_equal :hawl_running, report.state
    assert_not report.years.sole.paid?
    assert_nil report.family_food
  end

  test "a recorded year that leads queues its food-pack rate on its anniversary, in the currency it was recorded in" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_on(HAWL_TODAY)
    @user.family.update!(currency: "EUR")
    food_window = ->(args) do
      args.second.any? { |request| request.values_at(:from, :to, :end_date) == [ "AUD", "USD", HAWL_ANNIVERSARY_ON ] }
    end

    report = nil
    assert_enqueued_with(job: Zakah::PriceHistoryImportJob, args: food_window) do
      report = Zakah::Report.new(@user, import_prices: true)
    end

    assert_equal :year_due, report.state
    assert_equal HAWL_ANNIVERSARY_ON, report.headline_year.anniversary_on
  end

  test "example K: a dip the Hanafi rule passes over runs on with no amount so far" do
    @user = users(:family_admin)
    today = Date.new(2026, 3, 10)
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, Date.new(2026, 3, 1) => 400)
    seed_metal_quotes(HAWL_START_ON - 7.months, today)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")

    report = read_report
    assert_equal :hawl_running, report.state
    assert_equal 98, report.days_left
    assert_nil report.amount_so_far
  end

  test "example L while the hawl runs has no amount so far" do
    seed_example_l(today: Date.new(2026, 6, 6))

    report = read_report
    assert_equal :hawl_running, report.state
    assert_nil report.amount_so_far
  end

  test "example O's amount so far is after its debt" do
    seed_example_o

    assert_equal Money.new(225, "USD"), read_report.amount_so_far
  end

  test "example C before the job is below nisab by the anniversary's figures" do
    seed_example_c(Date.new(2026, 6, 25), Date.new(2026, 6, 20) => 1000)

    [ HAWL_TODAY, Date.new(2026, 6, 25) ].each do |day|
      report = read_report(day)
      assert_equal :below_nisab, report.state
      assert_equal Money.new(195, "USD"), report.amount_to_nisab
    end
  end

  test "Confirm starts a new hawl from a date found after every recorded anniversary, and corrects one on or before" do
    seed_example_a(confirm: false)
    assert_equal HAWL_START_ON, read_report.hawl.found_start_on
    assert_equal :new_hawl, read_report.confirm_meaning

    confirm_start
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: "unknown")

    report = read_report
    assert_equal [ :reset, Date.new(2025, 10, 31) ], [ report.state, report.hawl.found_start_on ]
    assert_equal :correct, report.confirm_meaning
  end

  test "Confirm corrects a start cleared with a year on record" do
    seed_example_a
    record_on(HAWL_TODAY)
    @user.zakah_years.sole.mark_paid(on: HAWL_TODAY)
    @user.zakah_setting.update!(hawl_start_on: nil, hawl_confirmed_at: nil)

    report = read_report
    assert_equal HAWL_START_ON, report.hawl.found_start_on
    assert_equal :correct, report.confirm_meaning
  end

  test "Confirm has no meaning when no date is found" do
    seed_example_i

    assert_nil read_report.confirm_meaning
  end

  private
    # Records what is pending on the given day, then comes back to today.
    def record_on(day)
      today = Date.current
      travel_to_family_day(@user, day)
      Zakah::YearRecorder.new(@user).record_pending
      travel_to_family_day(@user, today)
    end

    # Builds the report, checking that reading it changes no zakah row.
    def read_report(today = nil)
      travel_to_family_day(@user, today) if today
      report = nil
      assert_no_changes -> { zakah_rows } do
        report = Zakah::Report.new(@user)
        report.state
      end
      report
    end

    def zakah_rows
      [ ZakahYear, ZakahSetting, ZakahAccountSetting ].map { |model| model.where(user: @user).order(:id).map(&:attributes) }
    end

    # Each state's own facts are nil outside it.
    def assert_no_facts(report, except: [])
      (%i[headline_year days_left amount_so_far amount_to_nisab blocker] - Array(except)).each do |fact|
        assert_nil report.public_send(fact), "#{fact} in #{report.state}"
      end
    end

    # Example I: 400 in Checking Account on every day, read on 2026-06-17.
    def seed_example_i
      @user = users(:family_admin)
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, Date.new(2024, 1, 1) => 400)
      seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
      answer_other_accounts
    end

    # Example D's account: never asked about, 5,000 from 2026-01-10.
    def seed_new_savings
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                                accountable: Depository.new, status: "active")
      create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)
      savings
    end

    def listed_years = Zakah::Report.new(@user).years.map { |year| [ year.anniversary_on, year.provisional? ] }

    def recalculable_years = Zakah::Report.new(@user).years.map { |year| [ year.anniversary_on, year.recalculable? ] }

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
      @user = users(:family_admin)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      answer_other_accounts
      confirm_start if confirm
    end

    # Example J: 10,000 from the confirmed start, 200 from 2025-10-01, and
    # 10,000 again from 2025-10-31, read on 2025-12-01.
    def seed_example_j
      @user = users(:family_admin)
      today = Date.new(2025, 12, 1)
      travel_to_family_day(@user, today)
      seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, Date.new(2025, 10, 1) => 200,
                                    Date.new(2025, 10, 31) => 10_000)
      seed_metal_quotes(HAWL_START_ON - 7.months, today)
      answer_other_accounts
      confirm_start
    end

    # Example C: Hanafi, below nisab on the anniversary, read on today.
    def seed_example_c(today, extra = {})
      @user = users(:family_admin)
      travel_to_family_day(@user, today)
      seed_checking_balances(@user, { HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                      HAWL_ANNIVERSARY_ON => 400 }.merge(extra))
      seed_metal_quotes(HAWL_START_ON - 7, today)
      answer_other_accounts
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    end

    # Example O: Example A on 2026-06-06, plus Credit Card ticked and owing
    # 1,000 on every day.
    def seed_example_o
      seed_example_a(today: Date.new(2026, 6, 6))
      card = accounts(:credit_card)
      ZakahAccountSetting.find_by!(user: @user, account: card).update!(included: true)
      card.balances.delete_all
      create_balance(account: card, date: Date.new(2024, 1, 1), balance: 1000)
    end

    # Example L: Example A, plus Bitcoin ticked and holding 2,000 every day.
    def seed_example_l(**)
      seed_example_a(**)
      bitcoin = accounts(:crypto)
      ZakahAccountSetting.find_by!(user: @user, account: bitcoin).update!(included: true)
      create_balance(account: bitcoin, date: Date.new(2024, 1, 1), balance: 2000)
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

    # Example X: example G with 2023-05-22 recorded as unknown, then the
    # stored start moved to 2026-04-19 a minute later, with every day of the
    # year from it priced. Read on 2026-06-17.
    def seed_example_x
      seed_example_g
      Zakah::YearRecorder.new(@user).record_pending
      travel 1.minute
      @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 4, 19))
      seed_metal_quotes(Date.new(2026, 4, 13), Date.new(2027, 4, 10))
    end

    # Imports the prices missing in range, and has the import find none, so
    # they wait to retry.
    def wait_to_retry(range)
      Zakah::PriceHistory.new(Zakah::NetWealth.new(@user), today: Date.current).import_range_if_missing(range)
      perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)
    end

    def save_due_year(user, anniversary_on, amount)
      user.zakah_years.create!(anniversary_on: anniversary_on, outcome: "due", due_amount: amount, currency: "USD")
    end
end
