require "test_helper"
require_relative "../../../support/zakah_walk_test_helper"

class Assistant::Function::GetZakahTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ZakahWalkTestHelper

  setup do
    @user = users(:family_admin)
    @user.update!(preferences: @user.preferences.to_h.merge("preview_features_enabled" => true, "zakah_enabled" => true))
    travel_to_family_day(@user, HAWL_TODAY)
    @function = Assistant::Function::GetZakah.new(@user)
  end

  test "reports the amount due, dates and nisab from the completed anniversary" do
    checking = seed_anniversary_example(@user)
    assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)

    result = @function.call

    assert_equal :year_due, result[:state]
    assert_equal "$20,000.00", result[:net_zakatable_wealth]
    assert_equal "$0.00", result[:deductible_debt]
    assert_equal "$595.00", result[:nisab_threshold]
    assert_equal :silver, result[:nisab_basis]
    assert_equal "Maliki", result[:madhab]
    assert_equal "2026-06-16", result[:valued_on]
    assert_equal({ start_on: "2025-06-26", confirmed: true, anniversary_on: "2026-06-16",
                   anniversary_hijri: "1 Muharram 1448 AH" }, result[:hawl])
    assert_includes result[:accounts], { name: checking.name, ruling: :depository, treatment: "Counted in full" }
    assert_empty result[:gaps]
    source = result[:sources].find { |item| item[:topics].include?(:rate) }
    assert_equal "en/470932", source[:title]
    assert_equal "https://www.islamweb.net/en/fatwa/470932/", source[:url]
  end

  test "explains an unsettled pension ruling and missing quotes without importing prices" do
    pension = accounts(:investment)
    pension.accountable.update!(subtype: "401k")
    ZakahAccountSetting.create!(user: @user, account: pension, included: true)

    ExchangeRate.expects(:find_or_fetch_rate).never
    result = nil
    assert_no_enqueued_jobs do
      result = @function.call("account_name" => pension.name)
    end

    assert_equal :incomplete, result[:state]
    assert_nil result[:nisab_threshold]
    assert_not result[:hawl][:confirmed]
    line = result[:accounts].sole
    assert_equal :pension, line[:ruling]
    assert_equal "Needs review", line[:treatment]
    reason = I18n.t("zakah.gaps.needs_review", account: pension.name)
    assert_includes line[:gaps], reason
    assert_includes result[:gaps], reason
    assert_includes result[:gaps], "Silver price unavailable for this date."
    assert result[:sources].any? { |source| source[:topics].include?(:pension) && source[:title] == "en/381421" }
  end

  test "uses only the caller's selections and visible accounts for exclusions" do
    member = users(:family_member)
    member.update!(preferences: @user.preferences)
    checking = seed_anniversary_example(@user)
    private_account = accounts(:investment)
    function = Assistant::Function::GetZakah.new(member)

    result = function.call
    assert_equal :setup, result[:state]
    assert_includes result[:gaps], I18n.t("zakah.gaps.no_accounts_chosen")
    assert_empty result[:accounts]
    assert_includes result[:never_asked], checking.name
    assert_not_includes result[:never_asked], private_account.name
    assert_empty function.call("account_name" => private_account.name)[:accounts]
  end

  test "example A while the hawl runs: the card's state, its days left and the amount so far" do
    seed_example_a(today: Date.new(2026, 6, 6))

    result = @function.call

    assert_equal [ :hawl_running, 10, "$250.00", 1 ], result.values_at(:state, :days_left, :amount_so_far, :counted_accounts)
    assert_empty result.keys & %i[status due net_minus_nisab]
  end

  test "example A: the due year, with its own record and currency once it is recorded" do
    seed_example_a(today: Date.new(2026, 6, 25))
    travel_to_family_day(@user, HAWL_TODAY)

    provisional = @function.call
    assert_equal :year_due, provisional[:state]
    assert_equal({ anniversary_on: "2026-06-16", due: "$500.00", currency: "USD" }, provisional[:due_year])

    Zakah::YearRecorder.new(@user).record_pending
    travel_to_family_day(@user, Date.new(2026, 6, 25))

    recorded = @function.call
    assert_equal @user.zakah_years.sole.record, recorded[:due_year][:record]
    assert_equal "20000.00", recorded[:due_year][:record].dig("figures", "net")
    assert_equal "$30,000.00", recorded[:net_zakatable_wealth]

    @user.family.update!(currency: "EUR")

    converted = @function.call
    assert_equal "EUR", converted[:currency]
    assert_equal "USD", converted[:due_year][:currency]
    assert_equal "USD", converted[:years].sole[:currency]
  end

  test "example B after the job: the years, newest first" do
    seed_example_a(today: Date.new(2027, 6, 7))
    Zakah::YearRecorder.new(@user).record_pending

    result = @function.call

    assert_equal [ { anniversary_on: "2027-06-06", due: "$750.00", currency: "USD", outcome: :due, provisional: false },
                   { anniversary_on: "2026-06-16", due: "$500.00", currency: "USD", outcome: :due, provisional: false } ],
                 result[:years]
    assert_equal false, result[:more_years]
  end

  test "example A: the year is provisional until recorded, then paid on its date" do
    seed_example_a

    assert_equal [ [ "2026-06-16", true ] ], @function.call[:years].map { |year| year.values_at(:anniversary_on, :provisional) }

    Zakah::YearRecorder.new(@user).record_pending
    travel_to_family_day(@user, Date.new(2026, 6, 20))
    assert @user.zakah_years.sole.mark_paid(on: Date.new(2026, 6, 18))

    assert_equal "2026-06-18", @function.call[:years].sole[:paid_on]
  end

  test "example C: a year with nothing due has no amount" do
    today = Date.new(2026, 6, 25)
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400)
    seed_metal_quotes(HAWL_START_ON - 7, today)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    Zakah::YearRecorder.new(@user).record_pending

    year = @function.call[:years].sole

    assert_equal :nothing_due, year[:outcome]
    assert_not year.key?(:due)
  end

  test "lists the newest eight years, and says more follow" do
    seed_example_a
    anniversaries = (0..8).map { |years_back| HAWL_ANNIVERSARY_ON - years_back.years }
    anniversaries.each do |anniversary_on|
      @user.zakah_years.create!(anniversary_on: anniversary_on, outcome: "due", due_amount: 500, currency: "USD")
    end

    result = @function.call

    assert_equal anniversaries.first(8).map(&:iso8601), result[:years].map { |year| year[:anniversary_on] }
    assert_equal true, result[:more_years]
  end

  test "example D: counted, never asked about and left out, each in its own list" do
    seed_example_a
    Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                    accountable: Depository.new, status: "active")

    result = @function.call

    assert_equal [ "New savings" ], result[:never_asked]
    assert_equal [ "Bitcoin" ], result[:left_out]
    assert_equal [ "Checking Account" ], result[:accounts].map { |account| account[:name] }
    assert_not_includes result.values_at(:never_asked, :left_out).flatten, "Plaid Depository Account"
  end

  test "own rules are named as the user named them" do
    seed_example_a(today: Date.new(2026, 6, 6))
    @user.zakah_setting.update!(madhab: "custom", custom_madhab_name: "Family rules")

    assert_equal "Family rules", @function.call[:madhab]
  end

  test "the description tells the assistant to quote the worked-out fields and explain a due year from its record" do
    description = Assistant::Function::GetZakah.description

    [
      "`days_left`, `amount_to_nisab` and `amount_so_far` are worked out already: quote them.",
      "When `more_accounts` is false and no `account_name` was given, an account in none of `accounts`, `never_asked` " \
      "or `left_out` isn't counted: the user left it unticked, or Sure no longer shows it to them (disabled, or no longer shared).",
      "In `year_due`, explain the due year from `due_year.record`: the other figures describe the running cycle."
    ].each { |sentence| assert_includes description, sentence }
  end

  test "example G with its history fixed: incomplete, and the gaps lead with the unknown year" do
    seed_checking_balances(@user, Date.new(2026, 3, 19) => 10_000)
    seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: Date.new(2022, 6, 1), hawl_confirmed_at: Time.current)
    Zakah::YearRecorder.new(@user).record_pending
    create_balance(account: accounts(:depository), date: Date.new(2022, 5, 31), balance: 400)
    create_balance(account: accounts(:depository), date: Date.new(2022, 6, 1), balance: 10_000)

    result = @function.call

    assert_equal :incomplete, result[:state]
    assert_equal "The year due 2023-05-22 isn't worked out yet, so later years wait for it.", result[:gaps].first
  end

  test "example I: below nisab, with the amount still needed to reach it" do
    seed_checking_balances(@user, Date.new(2024, 1, 1) => 400)
    seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
    answer_other_accounts

    result = @function.call

    assert_equal [ :below_nisab, "$195.00" ], result.values_at(:state, :amount_to_nisab)
    assert_not result.key?(:days_left)
  end

  test "example K: a dip the Hanafi rule passes over runs on with no amount so far" do
    today = Date.new(2026, 3, 10)
    travel_to_family_day(@user, today)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, Date.new(2026, 3, 1) => 400)
    seed_metal_quotes(HAWL_START_ON - 7.months, today)
    answer_other_accounts
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")

    result = @function.call

    assert_equal [ :hawl_running, 98 ], result.values_at(:state, :days_left)
    assert_not result.key?(:amount_so_far)
  end

  test "a call after an anniversary, or with no zakah rows at all, writes no zakah row" do
    assert_no_changes -> { zakah_rows } do
      @function.call
    end

    seed_anniversary_example(@user)
    assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)

    assert_no_changes -> { zakah_rows } do
      assert_equal :year_due, @function.call[:state]
    end
  end

  test "rejects direct calls when either feature toggle is off" do
    Zakah::Report.expects(:new).never
    @user.update!(preferences: @user.preferences.merge("zakah_enabled" => false))
    assert_equal({ error: I18n.t("zakah.not_enabled") }, @function.call)

    @user.update!(preferences: @user.preferences.merge("preview_features_enabled" => false, "zakah_enabled" => true))
    assert_equal({ error: I18n.t("preview.not_enabled") }, @function.call)
  end

  private
    def zakah_rows
      [ ZakahYear, ZakahSetting, ZakahAccountSetting ].map { |model| model.order(:id).map(&:attributes) }
    end

    # Every visible account but Checking Account answered, unticked, in the
    # accounts form.
    def answer_other_accounts
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: false)
      end
    end

    # Example A, read on today, with every other account answered.
    def seed_example_a(today: HAWL_TODAY, confirm: true)
      travel_to_family_day(@user, today)
      seed_anniversary_example(@user, through: today)
      answer_other_accounts
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current) if confirm
    end
end
