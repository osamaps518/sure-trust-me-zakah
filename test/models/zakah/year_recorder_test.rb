require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

# The examples are Batch 1's (docs/specs-zakah/journey.md): A, one year due
# 500.00; B, two years; C, nothing due; D, an account never asked about;
# E, a hidden drop; F, prices the provider can't give; G, a start older than
# the history; H, a late history.
class Zakah::YearRecorderTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ZakahWalkTestHelper

  setup do
    @user = users(:family_admin)
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    accounts(:crypto).update_columns(status: "disabled")
    answer_other_accounts(included: false)
  end

  test "example A: recording what is pending writes the year with its record, once" do
    seed_example_a

    result = record_pending

    year = @user.zakah_years.sole
    assert_equal [ year ], result.years
    assert_nil result.stop
    assert_equal HAWL_ANNIVERSARY_ON, year.anniversary_on
    assert_equal HAWL_START_ON, year.start_on
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_not year.paid?
    assert_equal({
      "rules" => { "madhab" => "maliki", "name" => nil, "worn_jewelry" => "exempt", "debt_method" => "surplus_first",
                   "hawl_break" => "any_day", "rate" => "0.025" },
      "nisab" => { "threshold" => "595.00", "metal" => "silver", "gold_per_gram" => "100.00", "silver_per_gram" => "1.00" },
      "figures" => { "zakatable_total" => "20000.00", "debt_deducted" => "0.00", "surplus_used" => "0.00", "net" => "20000.00" },
      "accounts" => [ { "name" => "Checking Account", "accountable_type" => "Depository", "asset_kind" => nil,
                        "treatment" => "full_balance", "value" => "20000.00" } ],
      "left_out" => [],
      "never_asked" => [],
      "days" => { "total" => 355, "unchecked" => 0 },
      "gaps" => []
    }, year.record)

    assert_no_changes -> { ZakahYear.pluck(:id, :outcome, :updated_at) } do
      assert_equal [], record_pending.years
    end
  end

  test "the record copies the user's own rules and the accounts left out on the day it is written" do
    seed_example_a
    @user.zakah_setting.update!(madhab: "custom", custom_madhab_name: "Family rules",
                                custom_rules: { "worn_jewelry" => "counted", "debt_method" => "full", "hawl_break" => "at_ends" })
    coins = accounts(:crypto)
    coins.update_columns(name: "Coins", status: "active")
    ZakahAccountSetting.create!(user: @user, account: coins, included: false)
    accounts(:connected).update_columns(name: "Savings")

    record_pending

    record = @user.zakah_years.sole.record
    assert_equal({ "madhab" => "custom", "name" => "Family rules", "worn_jewelry" => "counted", "debt_method" => "full",
                   "hawl_break" => "at_ends", "rate" => "0.025" }, record["rules"])
    assert_equal [ "Coins" ], record["left_out"]
  end

  test "example B: one run writes both years, the older first" do
    seed_example_a(today: Date.new(2027, 6, 7))

    result = record_pending

    assert_equal [ [ HAWL_ANNIVERSARY_ON, HAWL_START_ON, 500 ], [ Date.new(2027, 6, 6), HAWL_ANNIVERSARY_ON, 750 ] ],
                 result.years.map { |year| [ year.anniversary_on, year.start_on, year.due_amount ] }
    assert_equal result.years.map(&:id), @user.zakah_years.order(:anniversary_on).ids
    assert_equal "30000.00", @user.zakah_years.find_by!(anniversary_on: Date.new(2027, 6, 6)).record.dig("figures", "net")
    assert_nil result.stop
  end

  test "example C: a year with nothing due is recorded and starts no other" do
    seed_example_c(Date.new(2026, 6, 25))

    record_pending

    year = @user.zakah_years.sole
    assert year.outcome_nothing_due?
    assert_nil year.due_amount
    assert_equal HAWL_START_ON, year.start_on

    travel_to_family_day(@user, Date.new(2027, 7, 1))
    assert_no_difference("ZakahYear.count") { record_pending }
  end

  test "example E: a year is not recorded until every day has a price, and the drop then shows" do
    travel_to_family_day(@user, Date.new(2027, 12, 1))
    seed_checking_balances(@user, HAWL_START_ON - 1 => 10_000, Date.new(2025, 10, 1) => 100, Date.new(2025, 10, 31) => 10_000)
    seed_metal_quotes(Date.new(2026, 12, 1), Date.new(2027, 12, 1))
    seed_metal_quotes(HAWL_ANNIVERSARY_ON - 5, HAWL_ANNIVERSARY_ON, step: 1)
    confirm_start

    result = assert_year_imported { record_pending }

    assert_equal :prices_importing, result.stop.reason
    assert_equal 0, ZakahYear.count

    ExchangeRate.stubs(:import_provider_rates).returns(0)
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)
    seed_metal_quotes(HAWL_START_ON - 5, HAWL_ANNIVERSARY_ON - 6)

    result = nil
    assert_no_enqueued_jobs { result = record_pending }

    assert_nil result.stop
    assert_equal 0, ZakahYear.count
  end

  test "example F: once the import has run, the job waits for its retry and queues nothing" do
    seed_example_f
    ExchangeRate.stubs(:import_provider_rates).returns(0)
    assert_year_imported(%w[XAG]) { record_pending }
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)

    result = nil
    assert_no_enqueued_jobs { result = record_pending }

    assert_equal :prices_importing, result.stop.reason
    assert_equal Time.current + Zakah::PriceHistory::RETRY_AFTER, result.stop.retry_at
    assert_equal 0, ZakahYear.count
  end

  test "example D: an account never asked about holds the year back until it is answered" do
    seed_example_a
    savings = seed_new_savings

    result = record_pending

    assert_equal 0, ZakahYear.count
    assert_equal :never_asked, result.stop.reason
    assert_equal [ savings ], result.stop.accounts

    setting = ZakahAccountSetting.create!(user: @user, account: savings, included: true)
    record_pending

    year = @user.zakah_years.sole
    assert_equal Money.new(625, "USD"), year.due
    assert_equal [ [ "Checking Account", "20000.00" ], [ "New savings", "5000.00" ] ],
                 year.record["accounts"].map { |line| line.values_at("name", "value") }

    year.destroy!
    setting.update!(included: false)
    record_pending

    year = @user.zakah_years.sole
    assert_equal Money.new(500, "USD"), year.due
    assert_equal [ "Checking Account" ], year.record["accounts"].map { |line| line["name"] }
  end

  test "example H: a year with days before the history is recorded, counting them unchecked" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000, HAWL_ANNIVERSARY_ON => 20_000, HAWL_TODAY => 30_000)
    seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY)
    confirm_start

    record_pending

    year = @user.zakah_years.sole
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_equal({ "total" => 355, "unchecked" => 265 }, year.record["days"])
  end

  test "example G: a year that can't be worked out is recorded as unknown and nothing after it" do
    seed_example_g

    result = record_pending

    year = @user.zakah_years.sole
    assert_equal Date.new(2023, 5, 22), year.anniversary_on
    assert year.outcome_unknown?
    assert_nil year.due_amount
    assert_equal({ "total" => 355, "unchecked" => 355 }, year.record["days"])
    assert_nil year.record.dig("figures", "net")
    assert_equal [ [ "Checking Account", nil ] ], year.record["accounts"].map { |line| line.values_at("name", "value") }
    assert_equal [ { "reason" => "before_history", "account" => "Checking Account", "metal" => nil, "on" => "2026-03-19" } ],
                 year.record["gaps"]
    assert_equal :unknown, result.stop.reason
    assert_equal year, result.stop.year

    result = record_pending

    assert_equal [ year ], @user.zakah_years.to_a
    assert_equal :unknown, result.stop.reason
  end

  test "an unknown year saved before the record holds back every later year, and the paid year after it stays" do
    seed_example_a(today: Date.new(2027, 6, 7))
    unknown = ZakahYear.create!(user: @user, anniversary_on: HAWL_START_ON, outcome: "unknown")
    paid = ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD",
                             paid_on: HAWL_TODAY)

    result = record_pending

    assert_equal :unknown, result.stop.reason
    assert_equal unknown, result.stop.year
    assert_equal [ unknown, paid ], @user.zakah_years.order(:anniversary_on).to_a
    assert_equal paid, record_for_payment(HAWL_ANNIVERSARY_ON)
    assert_equal :unknown, record_for_payment(Date.new(2027, 6, 6)).reason
    assert_equal 2, ZakahYear.count
  end

  test "a year whose import couldn't be queued is not recorded, and the next run asks for it again" do
    seed_example_f
    Zakah::PriceHistoryImportJob.stubs(:perform_later).raises(StandardError, "queue unavailable")

    result = record_pending

    assert_equal :prices_importing, result.stop.reason
    assert_equal 0, ZakahYear.count

    Zakah::PriceHistoryImportJob.unstub(:perform_later)

    assert Zakah::Report.new(@user).needs_recording?
    assert_equal :prices_importing, assert_year_imported(%w[XAG]) { record_pending }.stop.reason
  end

  test "the record's amounts are decimal strings with a point, whatever the locale" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000,
                                  HAWL_ANNIVERSARY_ON => BigDecimal("20000.50"), HAWL_TODAY => 30_000)
    seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY)
    confirm_start

    I18n.with_locale(:de) { record_pending }

    net = @user.zakah_years.sole.record.dig("figures", "net")
    assert_equal "20000.50", net
    assert_equal Money.new(BigDecimal("20000.50"), "USD"), Zakah::Report.new(@user).years.sole.money(net)
  end

  test "re-checking an unknown year that now gives an amount makes it due, keeping when it was recorded" do
    seed_example_a
    year = record_unknown_year

    result = record_pending

    year.reload
    assert_equal [ year ], result.years
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_equal HAWL_START_ON, year.start_on
    assert_equal "20000.00", year.record.dig("figures", "net")
    assert_equal 1.day.ago, year.created_at
  end

  test "re-checking a year that is still unknown only moves its updated_at" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, HAWL_TODAY => 30_000)
    seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY)
    confirm_start
    year = record_unknown_year

    result = record_pending

    assert_equal :unknown, result.stop.reason
    assert_equal [], result.years
    assert_rechecked_unknown year
  end

  test "re-checking example C makes the year nothing due, unless a row follows it" do
    seed_example_c(Date.new(2026, 6, 25))
    year = record_unknown_year

    record_pending

    assert year.reload.outcome_nothing_due?

    year.update_columns(outcome: "unknown", updated_at: 1.day.ago)
    travel_to_family_day(@user, Date.new(2027, 6, 7))
    later = ZakahYear.create!(user: @user, anniversary_on: Date.new(2027, 6, 6), start_on: HAWL_ANNIVERSARY_ON,
                              outcome: "due", due_amount: 750, currency: "USD", updated_at: 1.day.ago)

    assert_no_changes -> { later.reload.attributes } do
      record_pending
    end
    assert_rechecked_unknown year
  end

  test "re-checking a year whose hawl now breaks keeps the row, unknown" do
    seed_example_a
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    year = record_unknown_year

    record_pending

    assert_rechecked_unknown year
  end

  test "a re-check that stops for prices or for an account never asked about leaves the row as it was" do
    seed_example_a
    year = record_unknown_year
    savings = seed_new_savings

    assert_no_changes -> { year.reload.updated_at } do
      assert_equal :never_asked, record_pending.stop.reason
    end

    ZakahAccountSetting.create!(user: @user, account: savings, included: false)
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2025, 7, 21)).delete_all

    assert_no_changes -> { year.reload.updated_at } do
      assert_equal :prices_importing, record_pending.stop.reason
    end
  end

  test "the re-check walks the year from its own start after the stored start has moved" do
    seed_example_a(today: Date.new(2026, 8, 2))
    @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 8, 1))
    year = record_unknown_year

    record_pending

    assert_equal Money.new(500, "USD"), year.reload.due
    assert_equal HAWL_START_ON, year.start_on
  end

  test "an unknown row saved before the record existed is walked from the start before it, if it ends there" do
    seed_example_a
    year = record_unknown_year
    year.update_columns(start_on: nil)

    record_pending

    assert year.reload.outcome_due?
    assert_equal HAWL_START_ON, year.start_on

    year.update_columns(outcome: "unknown", due_amount: nil, start_on: nil, updated_at: 1.day.ago)
    @user.zakah_setting.update!(hawl_start_on: HAWL_START_ON + 1)

    record_pending

    assert_rechecked_unknown year
  end

  test "paying records the year without waiting for answers, naming the accounts never asked about" do
    seed_example_a
    seed_new_savings

    year = record_for_payment

    assert_equal @user.zakah_years.sole, year
    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_not year.paid?
    assert_equal [ "New savings" ], year.record["never_asked"]
    assert_equal [ "Checking Account" ], year.record["accounts"].map { |line| line["name"] }
  end

  test "paying waits for prices while their import runs, and records once it has run" do
    seed_example_f

    result = assert_year_imported(%w[XAG]) { record_for_payment }

    assert_equal :prices_importing, result.reason
    assert_equal 0, ZakahYear.count

    ExchangeRate.stubs(:import_provider_rates).returns(0)
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)

    year = record_for_payment

    assert year.outcome_due?
    assert_equal Money.new(500, "USD"), year.due
    assert_equal({ "total" => 355, "unchecked" => 25 }, year.record["days"])
  end

  test "paying a year that has a row answers the row, and a date that isn't a completed year nothing" do
    seed_example_a
    row = record_pending.years.sole

    assert_no_changes -> { row.reload.attributes } do
      assert_equal row, record_for_payment
    end
    assert_nil record_for_payment(Date.new(2026, 6, 15))
  end

  test "the family's time zone decides the day, outside a request" do
    @user.family.update!(timezone: "Pacific/Auckland")
    seed_anniversary_example(@user)
    travel_to Time.utc(2026, 6, 15, 11)
    confirm_start

    assert_no_difference("ZakahYear.count") { record_pending }

    travel_to Time.utc(2026, 6, 15, 13)
    record_pending

    assert_equal HAWL_ANNIVERSARY_ON, @user.zakah_years.sole.anniversary_on
  end

  private
    def record_pending = Zakah::YearRecorder.new(@user).record_pending

    def record_for_payment(anniversary_on = HAWL_ANNIVERSARY_ON) = Zakah::YearRecorder.new(@user).record_for_payment(anniversary_on)

    # Every visible account but Checking Account answered in the accounts form.
    def answer_other_accounts(included:)
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: included)
      end
    end

    def confirm_start(start_on = HAWL_START_ON, **attributes)
      ZakahSetting.create!(user: @user, hawl_start_on: start_on, hawl_confirmed_at: Time.current, **attributes)
    end

    # Example A, read on today.
    def seed_example_a(today: HAWL_TODAY)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      confirm_start
    end

    # The year that ended on 2026-06-16, recorded as unknown a day ago.
    def record_unknown_year
      ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: "unknown",
                        created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    def assert_rechecked_unknown(year)
      before = year.attributes
      year.reload

      assert_equal before.except("updated_at"), year.attributes.except("updated_at")
      assert_equal Time.current, year.updated_at
    end

    # Example D's account: never asked about, 5,000 from 2026-01-10.
    def seed_new_savings
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                                accountable: Depository.new, status: "active")
      create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)
      savings
    end

    # Example F: Example A with no silver price before 2025-07-22.
    def seed_example_f
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, HAWL_ANNIVERSARY_ON => 20_000,
                                    HAWL_TODAY => 30_000)
      seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY, metals: { "XAU" => 100 })
      seed_metal_quotes(Date.new(2025, 7, 22), HAWL_TODAY, metals: { "XAG" => 1 })
      confirm_start
    end

    # Example G: a start in 2022, a history from 2026-03-19, and every day of
    # the first year priced.
    def seed_example_g
      travel_to_family_day(@user, HAWL_TODAY)
      seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
      seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
      confirm_start(Date.new(2022, 6, 1))
    end

    # Queues the import of every day of Example A's year, for the metals given.
    def assert_year_imported(metals = %w[XAG XAU], &block)
      start_date = HAWL_START_ON - Zakah::Rates::LOOKBACK_DAYS
      year = ->(args) do
        imports = args.second.map { |request| request.values_at(:from, :start_date, :end_date, :clear_cache) }
        imports.sort == metals.map { |metal| [ metal, start_date, HAWL_ANNIVERSARY_ON, true ] }
      end
      result = nil
      assert_enqueued_with(job: Zakah::PriceHistoryImportJob, args: year) { result = block.call }
      result
    end

    # Example C: Hanafi, below nisab on the anniversary.
    def seed_example_c(today, extra = {})
      travel_to_family_day(@user, today)
      seed_checking_balances(@user, { HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                      HAWL_ANNIVERSARY_ON => 400 }.merge(extra))
      seed_metal_quotes(HAWL_START_ON - 1, Date.new(2027, 7, 1))
      confirm_start(madhab: "hanafi")
    end
end
