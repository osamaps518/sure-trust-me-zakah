require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

# The examples are Batch 1's (docs/specs-zakah/journey.md): A, one year due
# 500.00; B, two years; C, nothing due; D, an account never asked about;
# E, a hidden drop; F, prices the provider can't give; G, a start older than
# the history; H, a late history. Recalculate's are Batch 3's: Q, a forgotten
# account; R, a drop found later; S, nothing due after all; T, a late history;
# U, a corrected start; V, a EUR account; W, a year saved before this round; X, after a year that
# can't be worked out; Y, an account that adds nothing.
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

  test "example X: the years after a start confirmed after an unknown year are recorded, and the unknown year stays" do
    unknown = seed_example_x

    result = record_pending

    year = @user.zakah_years.find_by!(anniversary_on: Date.new(2027, 4, 9))
    assert_equal [ year ], result.years
    assert_nil result.stop
    assert_equal [ :due, usd(250), Date.new(2026, 4, 19) ], [ year.outcome.to_sym, year.due, year.start_on ]
    assert_equal({ "total" => 355, "unchecked" => 0 }, year.record["days"])
    assert unknown.reload.outcome_unknown?
  end

  test "example X: the unknown year's prices waiting to retry stop only its own re-check" do
    unknown = seed_example_x
    ExchangeRate.stubs(:import_provider_rates).returns(0)
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2022, 12, 31)).delete_all
    wait_to_retry(Date.new(2022, 6, 1)..Date.new(2023, 5, 22))

    year = record_pending.years.sole

    assert_equal [ Date.new(2027, 4, 9), usd(250) ], [ year.anniversary_on, year.due ]
    assert unknown.reload.outcome_unknown?

    year.update_columns(outcome: "unknown", due_amount: nil)

    record_pending

    assert year.reload.outcome_due?
    assert_equal usd(250), year.due
  end

  test "example X: an unknown year still holds back a start on its anniversary, or one not confirmed" do
    unknown = seed_example_x

    [ { hawl_start_on: Date.new(2023, 5, 22) }, { hawl_confirmed_at: nil } ].each do |start|
      @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 4, 19), hawl_confirmed_at: Time.current, **start)

      result = record_pending

      assert_equal [ :unknown, unknown ], [ result.stop.reason, result.stop.year ], start.to_s
      assert_equal [ unknown ], @user.zakah_years.to_a
      assert_equal :unknown, record_for_payment(Date.new(2027, 4, 9)).reason
    end
  end

  test "example C: the re-check makes a year nothing due when the row after it counts from a later start" do
    seed_example_c(Date.new(2027, 6, 11), Date.new(2026, 6, 20) => 1000)
    @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 6, 20))
    year = record_unknown_year
    later = ZakahYear.create!(user: @user, anniversary_on: Date.new(2027, 6, 10), start_on: Date.new(2026, 6, 20),
                              outcome: "due", due_amount: 25, currency: "USD")

    assert_no_changes -> { later.reload.attributes } do
      record_pending
    end
    assert year.reload.outcome_nothing_due?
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

  test "example Q: previewing a recalculation lists that year and each unpaid year after it, and changes no row" do
    savings = seed_example_q
    savings.update!(included: true)

    preview = nil
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :outcome, :due_amount, :record, :updated_at) } do
      preview = preview_recalculation
    end

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :due, usd(625), HAWL_START_ON ] ],
                   [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :due, usd(875), HAWL_ANNIVERSARY_ON ] ] ],
                 outline(preview)
    assert_equal [ Date.new(2027, 6, 6) ], preview_recalculation(Date.new(2027, 6, 6)).changes.map(&:anniversary_on)

    savings.update!(included: false)

    assert(preview_recalculation.changes.all? { |change| change.before == change.after })
  end

  test "a recalculation is previewed for no year it isn't offered on: no row, paid, or a paid year after it" do
    seed_example_a(today: Date.new(2027, 6, 7))
    travel_to_family_day(@user, HAWL_TODAY)

    assert_nil preview_recalculation

    travel_to_family_day(@user, Date.new(2027, 6, 7))
    first, second = record_pending.years
    first.mark_paid(on: HAWL_TODAY)

    assert_nil preview_recalculation

    first.undo_payment
    second.mark_paid(on: Date.new(2027, 6, 7))

    assert_nil preview_recalculation
    assert_nil apply_recalculation("any digest")
  end

  test "each year is previewed from its own row's start, not the cycle from a later stored start" do
    seed_example_a(today: Date.new(2027, 6, 7))
    travel_to_family_day(@user, HAWL_TODAY)
    record_pending
    travel_to_family_day(@user, Date.new(2027, 6, 7))
    @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 8, 1))
    ZakahAccountSetting.create!(user: @user, account: seed_new_savings, included: true)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :due, usd(625), HAWL_START_ON ] ] ],
                 outline(preview_recalculation)
  end

  test "a year whose hawl breaks, or that comes out with nothing due or unknown, removes the years after it" do
    seed_example_b
    seed_example_r_drop

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :removed, :hawl_broke, Date.new(2025, 10, 1) ] ],
                   [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :removed, :hawl_broke, Date.new(2025, 10, 1) ] ] ],
                 outline(preview_recalculation)
  end

  test "example S: a year that now has nothing due removes the year after it" do
    seed_example_s

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :nothing_due, nil, HAWL_START_ON ] ],
                   [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :removed, :nothing_due, HAWL_ANNIVERSARY_ON ] ] ],
                 outline(preview_recalculation)
  end

  test "example T: a year that now can't be worked out removes the year after it" do
    seed_example_t

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :unknown, nil, HAWL_START_ON ] ],
                   [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :removed, :unknown, HAWL_ANNIVERSARY_ON ] ] ],
                 outline(preview_recalculation)
  end

  test "example Q: applying a recalculation with its digest updates each row in place" do
    savings = seed_example_q
    savings.update!(included: true)
    before = ZakahYear.order(:anniversary_on).pluck(:id, :created_at)

    assert_equal true, apply_recalculation(preview_recalculation.digest)

    years = @user.zakah_years.order(:anniversary_on).to_a
    assert_equal before, years.map { |year| [ year.id, year.created_at ] }
    assert_equal [ usd(625), usd(875) ], years.map(&:due)
    assert_equal [ "25000.00", "35000.00" ], years.map { |year| year.record.dig("figures", "net") }
    years.each do |year|
      assert_includes year.record["accounts"].map { |line| line.values_at("name", "value") }, [ "New savings", "5000.00" ]
    end
  end

  test "applying removes the years a broken hawl removes" do
    seed_example_b
    seed_example_r_drop

    apply_recalculation(preview_recalculation.digest)

    assert_equal 0, ZakahYear.count
  end

  test "example S: applying makes the year nothing due and removes the year after it" do
    seed_example_s

    apply_recalculation(preview_recalculation.digest)

    year = @user.zakah_years.sole
    assert year.outcome_nothing_due?
    assert_nil year.due_amount
    assert_equal "400.00", year.record.dig("figures", "net")
  end

  test "example T: applying makes the year unknown, and the job records both again once the account is unticked" do
    late = seed_example_t

    apply_recalculation(preview_recalculation.digest)

    year = @user.zakah_years.sole
    assert year.outcome_unknown?
    assert_nil year.due_amount
    assert_equal [ { "reason" => "before_history", "account" => "Late savings", "metal" => nil, "on" => "2026-06-17" } ],
                 year.record["gaps"]

    late.update!(included: false)
    record_pending

    assert_equal [ [ HAWL_ANNIVERSARY_ON, "due", 500 ], [ Date.new(2027, 6, 6), "due", 750 ] ],
                 @user.zakah_years.order(:anniversary_on).pluck(:anniversary_on, :outcome, :due_amount)
  end

  test "a preview is applied only while a fresh one has the same digest" do
    savings = seed_example_q
    stale = preview_recalculation
    savings.update!(included: true)

    answer = nil
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      answer = apply_recalculation(stale.digest)
    end
    assert_equal [ usd(625), usd(875) ], answer.changes.map { |change| change.after.due }

    assert_equal true, apply_recalculation(answer.digest)

    again = nil
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      again = apply_recalculation(answer.digest)
    end
    assert(again.changes.all? { |change| change.before == change.after })
  end

  test "a preview taken before the family's currency changed saves nothing, and the new one is in that currency" do
    seed_example_a
    record_pending
    preview = preview_recalculation
    @user.family.update!(currency: "EUR")
    ExchangeRate.insert_all!((HAWL_START_ON - 10..HAWL_TODAY).flat_map do |date|
      [ { from_currency: "USD", to_currency: "EUR", date: date, rate: 1 },
        { from_currency: "XAU", to_currency: "EUR", date: date, rate: Zakah::MetalPrice::TROY_OUNCE_GRAMS * 100 },
        { from_currency: "XAG", to_currency: "EUR", date: date, rate: Zakah::MetalPrice::TROY_OUNCE_GRAMS } ]
    end)

    answer = nil
    assert_no_changes -> { ZakahYear.pluck(:due_amount, :currency, :updated_at) } do
      answer = apply_recalculation(preview.digest)
    end
    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :due, Money.new(500, "EUR"), HAWL_START_ON ] ] ],
                 outline(answer)
  end

  test "a recalculation waits for accounts never asked about, and applying it then saves nothing" do
    seed_example_a
    record_pending
    savings = seed_new_savings

    stop = preview_recalculation

    assert_equal :never_asked, stop.reason
    assert_equal [ savings ], stop.accounts
    assert_no_changes -> { ZakahYear.pluck(:id, :due_amount, :record, :updated_at) } do
      assert_equal :never_asked, apply_recalculation("any digest").reason
    end
  end

  test "example V: a recalculation waits for prices only while their import runs" do
    seed_example_a
    record_pending
    seed_euro_savings

    year_of_euros = ->(args) do
      args.second.any? do |request|
        request.values_at(:from, :to, :end_date) == [ "EUR", "USD", HAWL_ANNIVERSARY_ON ] && request[:start_date] <= HAWL_START_ON
      end
    end
    stop = nil
    assert_enqueued_with(job: Zakah::PriceHistoryImportJob, args: year_of_euros) { stop = preview_recalculation }
    assert_equal :prices_importing, stop.reason

    ExchangeRate.stubs(:import_provider_rates).returns(0)
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :unknown, nil, HAWL_START_ON ] ] ],
                 outline(preview_recalculation)

    ExchangeRate.insert_all!((HAWL_START_ON - 10..HAWL_TODAY).map do |date|
      { from_currency: "EUR", to_currency: "USD", date: date, rate: 1.2 }
    end)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :due, usd(530), HAWL_START_ON ] ] ],
                 outline(preview_recalculation)

    ExchangeRate.where(from_currency: "EUR").delete_all
    apply_recalculation(preview_recalculation.digest)

    assert_equal [ { "reason" => "missing_fx_rate", "account" => "Euro savings", "metal" => nil, "on" => "2026-06-16" } ],
                 @user.zakah_years.sole.record["gaps"]
  end

  test "example W: a year saved before the record is walked from the start before it, and left as it is if it doesn't end there" do
    seed_example_a
    year = ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 250, currency: "USD",
                             created_at: 1.day.ago)

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(250), nil ], [ :due, usd(500), HAWL_START_ON ] ] ],
                 outline(preview_recalculation)

    apply_recalculation(preview_recalculation.digest)

    year.reload
    assert_equal HAWL_START_ON, year.start_on
    assert_equal "20000.00", year.record.dig("figures", "net")
    assert_equal 1.day.ago, year.created_at

    year.update_columns(start_on: nil, record: {}, due_amount: 250)
    travel_to_family_day(@user, Date.new(2027, 6, 7))
    @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 8, 1))

    preview = preview_recalculation
    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(250), nil ], [ :due, usd(250), nil ] ] ], outline(preview)

    apply_recalculation(preview.digest)

    year.reload
    assert_nil year.start_on
    assert_equal({}, year.record)
  end

  test "example X: a year counted from a start confirmed later doesn't follow, and a row with no start does" do
    seed_example_g
    unknown = record_pending.stop.year
    @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 4, 19))
    later = ZakahYear.create!(user: @user, anniversary_on: Date.new(2027, 4, 9), start_on: Date.new(2026, 4, 19),
                              outcome: "due", due_amount: 250, currency: "USD")
    travel_to_family_day(@user, Date.new(2027, 4, 10))

    preview = preview_recalculation(unknown.anniversary_on)

    assert_equal [ [ unknown.anniversary_on, [ :unknown, nil, Date.new(2022, 6, 1) ], [ :unknown, nil, Date.new(2022, 6, 1) ] ] ],
                 outline(preview)
    assert_no_changes -> { later.reload.attributes } do
      apply_recalculation(preview.digest, unknown.anniversary_on)
    end
  end

  test "example Q: a later row saved with no start follows the year before it" do
    savings = seed_example_q
    savings.update!(included: true)
    @user.zakah_years.find_by!(anniversary_on: Date.new(2027, 6, 6)).update_columns(start_on: nil)

    assert_equal [ Date.new(2027, 6, 6), [ :due, usd(750), nil ], [ :due, usd(875), HAWL_ANNIVERSARY_ON ] ],
                 outline(preview_recalculation).second
  end

  test "a preview says no record differs when nothing was touched" do
    seed_example_b

    assert(preview_recalculation.changes.none?(&:record_differs))

    savings = ZakahAccountSetting.create!(user: @user, account: seed_new_savings, included: false)
    savings.update!(included: true)
    savings.update!(included: false)
    preview = preview_recalculation

    assert(preview.changes.all? { |change| change.before == change.after && !change.record_differs })
  end

  test "example G: an unknown year walked again with nothing touched is the same, record included" do
    seed_example_g
    record_pending

    change = preview_recalculation(Date.new(2023, 5, 22)).changes.sole

    assert_equal change.before, change.after
    assert_not change.record_differs
  end

  test "example Y: an account that adds nothing changes the records, not the results" do
    seed_example_b
    pot = seed_account("Empty pot", { Date.new(2026, 1, 10) => 0 })
    ZakahAccountSetting.create!(user: @user, account: pot, included: true)
    before = ZakahYear.order(:anniversary_on).pluck(:id, :due_amount, :created_at)

    preview = preview_recalculation

    assert(preview.changes.all? { |change| change.before == change.after && change.record_differs })

    apply_recalculation(preview.digest)

    years = @user.zakah_years.order(:anniversary_on).to_a
    assert_equal before, years.map { |year| [ year.id, year.due_amount, year.created_at ] }
    years.each do |year|
      assert_includes year.record["accounts"].map { |line| line.values_at("name", "value") }, [ "Empty pot", "0.00" ]
    end
    assert_equal({ "total" => 355, "unchecked" => 197 }, years.first.record["days"])
  end

  test "an account renamed in Sure changes the records, and a preview taken before a second rename saves nothing" do
    seed_example_b
    accounts(:depository).update!(name: "Main checking")

    preview = preview_recalculation

    assert(preview.changes.all?(&:record_differs))

    apply_recalculation(preview.digest)

    assert_equal [ [ "Main checking" ], [ "Main checking" ] ],
                 @user.zakah_years.order(:anniversary_on).map { |year| year.record["accounts"].map { |line| line["name"] } }

    stale = preview_recalculation
    accounts(:depository).update!(name: "Joint checking")

    answer = nil
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :record, :updated_at) } do
      answer = apply_recalculation(stale.digest)
    end
    assert(answer.changes.all?(&:record_differs))
  end

  test "already paid: the start becomes the date's latest anniversary, confirmed, and no row is written" do
    travel_to_family_day(@user, HAWL_TODAY)
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)

    assert_equal Date.new(2026, 4, 19), already_paid(Date.new(2022, 6, 1))

    setting = @user.zakah_setting.reload
    assert_equal Date.new(2026, 4, 19), setting.hawl_start_on
    assert_equal Time.current, setting.hawl_confirmed_at
    assert_equal 0, ZakahYear.count
  end

  test "already paid: a year that has ended under the date writes no row, and a date with no anniversary yet is stored" do
    seed_example_a

    already_paid(HAWL_START_ON)

    assert_equal HAWL_ANNIVERSARY_ON, @user.zakah_setting.reload.hawl_start_on
    assert_equal 0, ZakahYear.count

    already_paid(Date.new(2026, 6, 1))

    assert_equal Date.new(2026, 6, 1), @user.zakah_setting.reload.hawl_start_on
  end

  test "the latest anniversary is the start already paid would store, and saves nothing" do
    seed_example_g

    assert_no_changes -> { @user.zakah_setting.reload.attributes } do
      assert_equal Date.new(2026, 4, 19), Zakah::YearRecorder.new(@user).latest_anniversary(Date.new(2022, 6, 1))
    end
    assert_equal Date.new(2026, 6, 1), Zakah::YearRecorder.new(@user).latest_anniversary(Date.new(2026, 6, 1))
  end

  test "already paid: a start on or before the latest recorded anniversary is refused" do
    seed_example_a
    year = record_pending.years.sole

    [ Date.new(2025, 6, 1), HAWL_START_ON ].each do |date|
      stop = nil
      assert_no_changes -> { @user.zakah_setting.reload.attributes } do
        stop = already_paid(date)
      end
      assert_equal [ :start_before_recorded, year ], [ stop.reason, stop.year ], date.to_s
    end
  end

  test "already paid: example G recorded takes the date's latest anniversary, after the unknown year" do
    seed_example_g
    record_pending

    assert_equal Date.new(2026, 4, 19), already_paid(Date.new(2022, 6, 1))
    assert_equal Date.new(2026, 4, 19), @user.zakah_setting.reload.hawl_start_on
  end

  test "already paid: example D doesn't wait for the account never asked about" do
    seed_example_a
    seed_new_savings

    assert_equal HAWL_ANNIVERSARY_ON, already_paid(HAWL_START_ON)
    assert_equal HAWL_ANNIVERSARY_ON, @user.zakah_setting.reload.hawl_start_on
  end

  test "start a new hawl: example A records the year that ended under the old start, then saves the new one" do
    seed_example_a

    years = start_new_hawl(HAWL_TODAY)

    year = @user.zakah_years.sole
    assert_equal [ year ], years
    assert_equal [ HAWL_ANNIVERSARY_ON, :due, usd(500), HAWL_START_ON ], [ year.anniversary_on, year.outcome.to_sym, year.due, year.start_on ]
    assert_equal "20000.00", year.record.dig("figures", "net")
    setting = @user.zakah_setting.reload
    assert_equal [ HAWL_TODAY, Time.current ], [ setting.hawl_start_on, setting.hawl_confirmed_at ]
  end

  test "start a new hawl: example B records only the years that ended before the new date" do
    seed_example_a(today: Date.new(2027, 6, 7))

    start_new_hawl(Date.new(2027, 6, 7))

    assert_equal [ [ HAWL_ANNIVERSARY_ON, 500 ], [ Date.new(2027, 6, 6), 750 ] ],
                 @user.zakah_years.order(:anniversary_on).pluck(:anniversary_on, :due_amount)
    assert_equal Date.new(2027, 6, 7), @user.zakah_setting.reload.hawl_start_on

    ZakahYear.delete_all
    @user.zakah_setting.update!(hawl_start_on: HAWL_START_ON)

    start_new_hawl(Date.new(2026, 9, 1))

    assert_equal [ HAWL_ANNIVERSARY_ON ], @user.zakah_years.pluck(:anniversary_on)
    assert_equal Date.new(2026, 9, 1), @user.zakah_setting.reload.hawl_start_on
  end

  test "start a new hawl: a date on or before the year's anniversary records nothing for it" do
    seed_example_a

    [ Date.new(2026, 6, 10), HAWL_ANNIVERSARY_ON ].each do |date|
      assert_equal [], start_new_hawl(date)
      assert_equal 0, ZakahYear.count
      assert_equal date, @user.zakah_setting.reload.hawl_start_on
      @user.zakah_setting.update!(hawl_start_on: HAWL_START_ON)
    end
  end

  test "start a new hawl: a date on or before the latest recorded anniversary is refused" do
    seed_example_a
    year = record_pending.years.sole

    [ Date.new(2026, 3, 1), HAWL_ANNIVERSARY_ON ].each do |date|
      stop = nil
      assert_no_changes -> { [ @user.zakah_setting.reload.attributes, ZakahYear.pluck(:id, :updated_at) ] } do
        stop = start_new_hawl(date)
      end
      assert_equal [ :start_before_recorded, year ], [ stop.reason, stop.year ], date.to_s
    end

    assert_equal [], start_new_hawl(HAWL_TODAY)
    assert_equal HAWL_TODAY, @user.zakah_setting.reload.hawl_start_on
  end

  test "example U: preview a corrected start, then apply it with its digest" do
    seed_example_b
    new_start = Date.new(2025, 7, 10)

    preview = nil
    assert_no_changes -> { [ ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at), @user.zakah_setting.reload.attributes ] } do
      preview = preview_correction(new_start)
    end

    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :removed, :start_corrected, new_start ] ],
                   [ Date.new(2026, 6, 30), nil, [ :due, usd(750), new_start ] ],
                   [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :removed, :start_corrected, new_start ] ] ],
                 outline(preview)

    assert_equal true, apply_correction(new_start, preview.digest)

    year = @user.zakah_years.sole
    assert_equal [ Date.new(2026, 6, 30), :due, usd(750), new_start ], [ year.anniversary_on, year.outcome.to_sym, year.due, year.start_on ]
    assert_equal "30000.00", year.record.dig("figures", "net")
    setting = @user.zakah_setting.reload
    assert_equal [ new_start, Time.current ], [ setting.hawl_start_on, setting.hawl_confirmed_at ]
  end

  test "example U read on 2027-07-01: a corrected start adds each year that has ended, chained while due" do
    seed_example_b
    seed_metal_quotes(Date.new(2027, 6, 8), Date.new(2027, 7, 1))
    travel_to_family_day(@user, Date.new(2027, 7, 1))

    added = preview_correction(Date.new(2025, 7, 10)).changes.select { |change| change.before.nil? }

    assert_equal [ [ Date.new(2026, 6, 30), nil, [ :due, usd(750), Date.new(2025, 7, 10) ] ],
                   [ Date.new(2027, 6, 20), nil, [ :due, usd(750), Date.new(2026, 6, 30) ] ] ],
                 added.map { |change| [ change.anniversary_on, nil, change.after.deconstruct ] }
  end

  test "example G with no start: a corrected start adds the unknown year and nothing after it" do
    seed_example_g
    @user.zakah_setting.update!(hawl_start_on: nil, hawl_confirmed_at: nil)

    assert_equal [ [ Date.new(2023, 5, 22), nil, [ :unknown, nil, Date.new(2022, 6, 1) ] ] ],
                 outline(preview_correction(Date.new(2022, 6, 1)))
  end

  test "a paid year on or after the corrected start refuses it, and a paid year before it is untouched" do
    seed_example_b
    paid = @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON)
    paid.mark_paid(on: HAWL_TODAY)

    stop = preview_correction(Date.new(2025, 7, 10))
    assert_equal [ :paid_year_in_the_way, paid ], [ stop.reason, stop.year ]
    assert_no_changes -> { [ ZakahYear.order(:id).pluck(:id, :updated_at), @user.zakah_setting.reload.attributes ] } do
      assert_equal :paid_year_in_the_way, apply_correction(Date.new(2025, 7, 10), "any digest").reason
    end

    preview = preview_correction(Date.new(2026, 7, 1))
    assert_equal [ [ Date.new(2027, 6, 6), [ :due, usd(750), HAWL_ANNIVERSARY_ON ], [ :removed, :start_corrected, Date.new(2026, 7, 1) ] ] ],
                 outline(preview)

    assert_no_changes -> { paid.reload.attributes } do
      apply_correction(Date.new(2026, 7, 1), preview.digest)
    end
    assert_equal [ paid ], @user.zakah_years.to_a
    assert_equal Date.new(2026, 7, 1), @user.zakah_setting.reload.hawl_start_on
  end

  test "a corrected start replaces the rows with new ones, so the same digest applied again saves nothing" do
    seed_example_a(today: Date.new(2026, 7, 20))
    travel_to_family_day(@user, HAWL_TODAY)
    old = record_pending.years.sole
    travel_to_family_day(@user, Date.new(2026, 7, 20))

    preview = preview_correction(HAWL_START_ON)
    assert_equal [ [ HAWL_ANNIVERSARY_ON, [ :due, usd(500), HAWL_START_ON ], [ :due, usd(500), HAWL_START_ON ] ] ], outline(preview)

    apply_correction(HAWL_START_ON, preview.digest)

    year = @user.zakah_years.sole
    assert_not_equal old.id, year.id
    assert_equal [ usd(500), Time.current ], [ year.due, year.created_at ]

    answer = nil
    assert_no_changes -> { ZakahYear.pluck(:id, :created_at, :updated_at) } do
      answer = apply_correction(HAWL_START_ON, preview.digest)
    end
    assert_instance_of Zakah::YearRecorder::Preview, answer
    assert_equal year.id, answer.changes.sole.year_id
  end

  test "a corrected start's preview is applied only while a fresh one, for the same start, has its digest" do
    savings = seed_example_q
    stale = preview_correction(Date.new(2025, 7, 10))
    savings.update!(included: true)

    answer = nil
    assert_no_changes -> { [ ZakahYear.order(:id).pluck(:id, :updated_at), @user.zakah_setting.reload.attributes ] } do
      answer = apply_correction(Date.new(2025, 7, 10), stale.digest)
    end
    assert_equal answer.digest, preview_correction(Date.new(2025, 7, 10)).digest
    assert_not_equal stale.digest, answer.digest
  end

  test "a preview of a correction that changes no row is not applied to another start" do
    seed_example_a(today: Date.new(2026, 6, 25))
    record_pending

    preview = nil
    assert_no_changes -> { ZakahYear.pluck(:id, :updated_at) } do
      preview = preview_correction(Date.new(2026, 6, 17))
    end
    assert_equal [], preview.changes

    answer = nil
    assert_no_changes -> { [ ZakahYear.pluck(:id, :updated_at), @user.zakah_setting.reload.attributes ] } do
      answer = apply_correction(Date.new(2026, 6, 18), preview.digest)
    end
    assert_equal preview_correction(Date.new(2026, 6, 18)).digest, answer.digest

    assert_equal [], start_new_hawl(Date.new(2026, 6, 18))
    assert_no_changes -> { [ ZakahYear.pluck(:id, :updated_at), @user.zakah_setting.reload.attributes ] } do
      answer = apply_correction(Date.new(2026, 6, 17), preview.digest)
    end
    assert_instance_of Zakah::YearRecorder::Preview, answer
    assert_equal Date.new(2026, 6, 18), @user.zakah_setting.reload.hawl_start_on

    fresh = preview_correction(Date.new(2026, 6, 17))
    assert_equal true, apply_correction(Date.new(2026, 6, 17), fresh.digest)
    travel 1.hour
    assert_no_changes -> { @user.zakah_setting.reload.hawl_confirmed_at } do
      assert_instance_of Zakah::YearRecorder::Preview, apply_correction(Date.new(2026, 6, 17), fresh.digest)
    end
  end

  test "example C: a currency changed at the same values changes a year with no amount, for Recalculate and a correction" do
    seed_example_c(Date.new(2026, 6, 25))
    year = record_pending.years.sole
    assert year.outcome_nothing_due?
    recalculation = preview_recalculation
    correction = preview_correction(HAWL_START_ON)
    @user.family.update!(currency: "EUR")
    ExchangeRate.insert_all!((HAWL_START_ON - 10..Date.new(2026, 6, 25)).flat_map do |date|
      [ { from_currency: "USD", to_currency: "EUR", date: date, rate: 1 },
        { from_currency: "XAU", to_currency: "EUR", date: date, rate: Zakah::MetalPrice::TROY_OUNCE_GRAMS * 100 },
        { from_currency: "XAG", to_currency: "EUR", date: date, rate: Zakah::MetalPrice::TROY_OUNCE_GRAMS } ]
    end)

    answers = nil
    assert_no_changes -> { ZakahYear.pluck(:id, :currency, :record, :updated_at) } do
      answers = [ apply_recalculation(recalculation.digest), apply_correction(HAWL_START_ON, correction.digest) ]
    end
    assert_equal [ Zakah::YearRecorder::Preview ] * 2, answers.map(&:class)

    fresh = preview_recalculation
    assert fresh.changes.sole.record_differs
    assert_equal true, apply_recalculation(fresh.digest)
    assert_equal "EUR", year.reload.currency
  end

  test "example D: a new hawl or a correction that needs a year waits for the account never asked about" do
    seed_example_a(today: Date.new(2026, 7, 1))
    travel_to_family_day(@user, HAWL_TODAY)
    savings = seed_new_savings

    stop = nil
    assert_no_changes -> { [ ZakahYear.count, @user.zakah_setting.reload.attributes ] } do
      stop = start_new_hawl(HAWL_TODAY)
    end
    assert_equal [ :never_asked, [ savings ] ], [ stop.reason, stop.accounts ]

    assert_equal [], start_new_hawl(Date.new(2026, 6, 10))
    setting = @user.zakah_setting.reload
    assert_equal [ Date.new(2026, 6, 10), Time.current ], [ setting.hawl_start_on, setting.hawl_confirmed_at ]
    assert_equal 0, ZakahYear.count
    setting.update!(hawl_start_on: HAWL_START_ON)

    travel_to_family_day(@user, Date.new(2026, 7, 1))
    assert_equal :never_asked, preview_correction(Date.new(2025, 7, 10)).reason
    assert_equal :never_asked, apply_correction(Date.new(2025, 7, 10), "any digest").reason

    travel_to_family_day(@user, HAWL_TODAY)
    assert_equal true, apply_correction(Date.new(2025, 7, 10), preview_correction(Date.new(2025, 7, 10)).digest)
    assert_equal Date.new(2025, 7, 10), @user.zakah_setting.reload.hawl_start_on
  end

  test "example V: a new hawl waits while the year's prices import, and saves nothing" do
    seed_example_a
    seed_euro_savings

    stop = nil
    assert_no_changes -> { [ ZakahYear.count, @user.zakah_setting.reload.attributes ] } do
      stop = start_new_hawl(HAWL_TODAY)
    end
    assert_equal :prices_importing, stop.reason
  end

  test "example B with euros priced for the first year alone: the import a new hawl asks for outlives its rollback" do
    seed_example_a(today: Date.new(2027, 6, 7))
    seed_euro_savings
    ExchangeRate.insert_all!((Date.new(2025, 6, 10)..HAWL_ANNIVERSARY_ON).map do |date|
      { from_currency: "EUR", to_currency: "USD", date: date, rate: 1.2 }
    end)
    second_year_of_euros = ->(args) do
      args.second.any? do |request|
        request.values_at(:from, :to, :end_date) == [ "EUR", "USD", Date.new(2027, 6, 6) ] && request[:start_date] <= HAWL_ANNIVERSARY_ON
      end
    end

    stop = nil
    assert_enqueued_with(job: Zakah::PriceHistoryImportJob, args: second_year_of_euros) do
      stop = start_new_hawl(Date.new(2027, 6, 7))
    end

    assert_equal :prices_importing, stop.reason
    assert_equal 0, ZakahYear.count
    assert_equal HAWL_START_ON, @user.zakah_setting.reload.hawl_start_on
  end

  private
    def record_pending = Zakah::YearRecorder.new(@user).record_pending

    # Example V's account, ticked: in EUR, a recorded 0 from 2025-06-20 and
    # 1,000 from 2026-01-10.
    def seed_euro_savings
      euros = seed_account("Euro savings", { Date.new(2025, 6, 20) => 0, Date.new(2026, 1, 10) => 1000 }, currency: "EUR")
      ZakahAccountSetting.create!(user: @user, account: euros, included: true)
    end

    def preview_correction(start_on) = Zakah::YearRecorder.new(@user).preview_correction(start_on)

    def apply_correction(start_on, digest) = Zakah::YearRecorder.new(@user).apply_correction(start_on, digest)

    def start_new_hawl(start_on) = Zakah::YearRecorder.new(@user).start_new_hawl(start_on)

    def already_paid(date) = Zakah::YearRecorder.new(@user).already_paid(date)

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
    def seed_new_savings = seed_account("New savings", { Date.new(2026, 1, 10) => 5000 })

    def seed_account(name, balances, currency: "USD")
      account = Account.create!(family: @user.family, owner: @user, name: name, balance: balances.values.last,
                                currency: currency, accountable: Depository.new, status: "active")
      balances.each { |date, balance| create_balance(account: account, date: date, balance: balance) }
      account
    end

    def preview_recalculation(anniversary_on = HAWL_ANNIVERSARY_ON)
      Zakah::YearRecorder.new(@user).preview_recalculation(anniversary_on)
    end

    def apply_recalculation(digest, anniversary_on = HAWL_ANNIVERSARY_ON)
      Zakah::YearRecorder.new(@user).apply_recalculation(anniversary_on, digest)
    end

    def usd(amount) = Money.new(amount, "USD")

    # Each change as [anniversary, before, after], a side as [outcome, due,
    # start], an added year's before as nil, and a removed year as [:removed,
    # reason, on].
    def outline(preview)
      preview.changes.map do |change|
        after = change.after ? change.after.deconstruct : [ :removed, change.removal.reason, change.removal.on ]
        [ change.anniversary_on, change.before&.deconstruct, after ]
      end
    end

    # Example B, both years recorded on 2027-06-07, with the zakah settings
    # given.
    def seed_example_b(**setting)
      travel_to_family_day(@user, Date.new(2027, 6, 7))
      seed_anniversary_example(@user, through: Date.new(2027, 6, 7))
      confirm_start(**setting)
      record_pending
    end

    # Example Q: Example B recorded, with New savings answered and unticked.
    # Returns New savings' answer.
    def seed_example_q
      seed_example_b
      ZakahAccountSetting.create!(user: @user, account: seed_new_savings, included: false)
    end

    # Example R's drop, found later: Checking Account at 100 from 2025-10-01
    # to 2025-10-30.
    def seed_example_r_drop
      create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
      create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    end

    # Example S: Example B under Hanafi, recorded, then Checking Account's
    # balance on 2026-06-16 corrected to 400.
    def seed_example_s
      seed_example_b(madhab: "hanafi")
      accounts(:depository).balances.find_by!(date: HAWL_ANNIVERSARY_ON).update!(balance: 400, cash_balance: 400,
                                                                                 start_cash_balance: 400)
    end

    # Example T: Example B recorded, then Late savings ticked, with a history
    # that starts on 2026-06-17 with 5,000, not from a recorded zero.
    def seed_example_t
      seed_example_b
      late = seed_account("Late savings", { Date.new(2026, 6, 17) => 5000 })
      ZakahAccountSetting.create!(user: @user, account: late, included: true)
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

    # Example X: example G with 2023-05-22 recorded as unknown, then the
    # stored start moved to 2026-04-19, with every day of the year from it
    # priced. Read on 2027-04-10. Returns the unknown row.
    def seed_example_x
      seed_example_g
      unknown = record_pending.stop.year
      @user.zakah_setting.update!(hawl_start_on: Date.new(2026, 4, 19))
      seed_metal_quotes(Date.new(2026, 4, 13), Date.new(2027, 4, 10))
      travel_to_family_day(@user, Date.new(2027, 4, 10))
      unknown
    end

    # Imports the prices missing in range, and has the import find none, so
    # they wait to retry.
    def wait_to_retry(range)
      Zakah::PriceHistory.new(Zakah::NetWealth.new(@user), today: Date.current).import_range_if_missing(range)
      perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)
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
