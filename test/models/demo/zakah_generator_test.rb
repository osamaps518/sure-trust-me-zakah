require "test_helper"

class Demo::ZakahGeneratorTest < ActiveSupport::TestCase
  include EntriesTestHelper

  setup do
    @family = Family.create!(name: "Demo Family")
    @admin_user = create_user!(@family, "demo-admin@example.com")
  end

  test "sets up Zakah on the default demo family with a complete hawl and answered accounts" do
    travel_to Time.utc(2026, 12, 6, 2)
    family = generate_default_demo_family!

    generator = Demo::ZakahGenerator.new(seed: 42)
    generator.set_up_demo_family!
    admin = User.find_by!(email: "user@example.com")
    unticked = ZakahAccountSetting.accessible_for(admin).joins(:account).find_by!(accounts: { name: "Chase Premier Checking" })
    unticked.update!(included: false)
    generator.set_up_demo_family!

    assert admin.zakah_enabled?
    assert_not family.users.find_by!(role: "member").zakah_enabled?
    setting = admin.zakah_setting
    assert_equal "maliki", setting.madhab
    assert setting.hawl_confirmed_at
    assert_operator setting.hawl_start_on, :<, 354.days.ago.to_date, "the demo hawl must be complete"

    answers = ZakahAccountSetting.accessible_for(admin).includes(:account).index_by { |row| row.account.name }
    counted = answers.values.select(&:included).map { |row| row.account.name }
    assert_not_includes counted, "Chase Premier Checking", "a rerun keeps an answer changed on the page"
    assert_includes counted, "Ally Online Checking"
    assert_includes counted, "Deutsche Bank EUR Account"
    assert_includes counted, "Marcus High-Yield Savings"
    assert admin.accessible_accounts.exists?(name: "Nancy's Apple Cash")
    assert_not_includes counted, "Nancy's Apple Cash"
    assert_equal "trading", answers["Charles Schwab Brokerage"].asset_kind
    assert_equal "mutual_fund", answers["Vanguard UK ISA"].asset_kind
    assert answers["Primary Residence"].included
    assert_equal "not_for_resale", answers["Primary Residence"].asset_kind
    assert_equal "personal_need", answers["Primary Residence"].debt_offset
    assert answers["2016 Honda Accord"].included
    assert_equal "personal_need", answers["2016 Honda Accord"].debt_offset
    assert answers["2021 Tesla Model 3"].included
    assert_equal "surplus", answers["2021 Tesla Model 3"].debt_offset
    assert answers["Car Loan"].included
    [ "Vanguard 401(k)", "Fidelity Roth IRA", "Fidelity HSA Investment" ].each do |name|
      assert_nil answers[name], "#{name} should start unselected"
    end

    home = family.accounts.find_by!(name: "Primary Residence")
    assert_equal 1, home.valuations.opening_anchor.count
    assert_equal Time.find_zone(family.resolved_time_zone).today - 1.year, home.opening_anchor_date
    assert_equal 340_000, home.opening_anchor_balance

    food = Zakah::FamilyFood.for(Money.new(1_000, family.primary_currency_code), on: Zakah::Hawl.new(admin).saved_anniversary_on)
    assert_equal 15, food.families
  end

  test "values the ISA's USD-priced holding at the demo rate, not one to one" do
    travel_to Time.utc(2026, 12, 5, 17)
    ExchangeRate.stubs(:provider).returns(nil)
    Security.stubs(:provider).returns(nil)
    family = generate_default_demo_family!
    isa = family.accounts.find_by!(name: "Vanguard UK ISA")
    security = Security.create!(ticker: "ZKDEMO", name: "Zakah demo fund", country_code: "US")
    bought_on = Date.current - 10
    (bought_on..Date.current).each do |date|
      Security::Price.create!(security: security, date: date, price: 100, currency: "USD")
    end
    create_trade(security, account: isa, qty: 10, date: bought_on, price: 80, currency: "GBP")
    Sync.create!(syncable: isa).perform
    assert_equal 1_000, isa.holdings.find_by!(security: security, date: Date.current).amount

    Demo::ZakahGenerator.new(seed: 42).set_up_demo_family!

    assert_equal 800, isa.holdings.find_by!(security: security, date: Date.current).amount
    assert_equal 800, isa.balances.find_by!(date: Date.current).end_non_cash_balance
  end

  test "a failed opening history sync surfaces, and the next run builds it" do
    family = generate_default_demo_family!
    generator = Demo::ZakahGenerator.new(seed: 42)
    Account::Syncer.any_instance.stubs(:perform_sync).raises(StandardError, "materialize failed")

    assert_raises(Sync::Error) { generator.set_up_demo_family! }

    Account::Syncer.any_instance.unstub(:perform_sync)
    generator.set_up_demo_family!

    home = family.accounts.find_by!(name: "Primary Residence")
    assert_equal 1, home.valuations.opening_anchor.count
    assert_equal 340_000, home.balances.find_by!(date: home.opening_anchor_date).end_balance
  end

  test "leaves an ordinary user at the demo email alone" do
    user = User.find_by!(email: "user@example.com")
    preferences = user.preferences

    assert_no_difference [ "ExchangeRate.count", "ZakahSetting.count", "ZakahAccountSetting.count", "Entry.count" ] do
      Demo::ZakahGenerator.new.set_up_demo_family!
    end
    assert_equal preferences, user.reload.preferences
    assert_not user.zakah_enabled?
  end

  test "sets up nothing when the default demo family doesn't exist" do
    User.find_by!(email: "user@example.com").update!(email: "existing-user@example.com")

    assert_no_difference [ "ExchangeRate.count", "ZakahSetting.count", "Entry.count" ] do
      Demo::ZakahGenerator.new.set_up_demo_family!
    end
  end

  test "Zakah demo families materialize balances for all nine scenarios and preserve existing rows" do
    travel_to Time.utc(2026, 12, 5, 17)
    today = Date.current
    quote = ExchangeRate.create!(from_currency: "XAG", to_currency: "USD", date: today, rate: 34)
    generator = Demo::ZakahGenerator.new(seed: 42)
    generator.generate_scenarios!

    equality_user = zakah_demo_user("at-nisab")
    equality_hawl, equality_net, equality_result = zakah_estimate(equality_user, today)
    anniversary = equality_hawl.anniversary_on
    assert_operator anniversary, :<, today, "the existing fractional-cent quote requires an earlier anniversary"
    assert_equal :due, equality_result.status
    assert_equal BigDecimal("654.50"), equality_hawl.valuation_nisab.threshold.amount
    assert_equal equality_hawl.valuation_nisab.threshold, equality_net.net.amount
    assert_equal BigDecimal("16.36"), equality_result.due.amount
    assert_equal equality_net.net.amount.amount, equality_user.family.accounts.sole.balances.find_by!(date: anniversary).end_balance

    below_user = zakah_demo_user("one-cent-below")
    below_hawl, _, below_result = zakah_estimate(below_user, today)
    assert_equal :below_nisab, below_result.status
    assert_nil below_result.due
    assert_equal anniversary, below_hawl.reset.on
    assert_equal equality_net.net.amount.amount - BigDecimal("0.01"), below_hawl.reset.net.amount
    assert below_hawl.below_nisab_today

    _, debt_net, debt_result = zakah_estimate(zakah_demo_user("debts-exceed-assets"), today)
    assert_equal :below_nisab, debt_result.status
    assert_equal 1_500, debt_net.deductible.amount.amount
    assert debt_net.net.amount.zero?

    composition, composition_net, composition_result = zakah_estimate(zakah_demo_user("debt-composition"), today)
    breakdown = composition.valuation_breakdown
    assert_equal 20_000, breakdown.zakatable_total.amount
    assert_equal 12_000, breakdown.eligible_debt.amount
    assert_equal [ "Surplus car" ], breakdown.surplus_lines.map { |line| line.account.name }
    assert_equal [ 500 ], breakdown.owed_lines.select { |line| line.treatment == :overdrawn }.map { |line| line.value.amount }
    assert_equal 8_000, composition_net.surplus_applied.amount.amount
    assert_equal 4_000, composition_net.deductible.amount.amount
    assert_equal 16_000, composition_net.net.amount.amount
    assert_equal :due, composition_result.status
    assert_equal 400, composition_result.due.amount

    pending_hawl, _, pending_result = zakah_estimate(zakah_demo_user("pending"), today)
    assert_equal :hawl_pending, pending_result.status
    assert_equal today - 30, pending_hawl.confirmed_start_on
    assert_operator pending_result.anniversary_on, :>, today
    assert_nil pending_result.due

    older_user = zakah_demo_user("day-30")
    older_hawl, older_net, older_result = zakah_estimate(older_user, today)
    assert_equal :due, older_result.status
    assert_equal Date.new(2025, 3, 29), older_result.anniversary_on
    assert_equal 30, older_hawl.confirmed_start_hijri.day
    assert_equal 29, older_hawl.anniversary_hijri.day
    assert_equal 20_000, older_net.net.amount.amount
    assert_equal 25_000, older_user.family.accounts.sole.reload.balance
    assert_equal Date.new(2024, 4, 9), older_hawl.start_breakdown.lines.sole.history_starts_on
    assert_equal Date.new(2024, 4, 9), Zakah::Nisab.new(older_user).on(Date.new(2024, 4, 9)).silver_quote_on

    later_hawl, later_net, later_result = zakah_estimate(zakah_demo_user("account-opened-later"), today)
    later_history = Zakah::Hawl.history_check(later_hawl.start_breakdown, on: later_hawl.confirmed_start_on)
    assert_equal [ [ "Later checking", today - 180 ] ], later_history.accounts.map { |account, date| [ account.name, date ] }
    assert_empty later_history.gaps
    assert_equal :due, later_result.status
    assert_equal 22_000, later_net.net.amount.amount

    reset_hawl, _, reset_result = zakah_estimate(zakah_demo_user("confirmed-start-resets"), today)
    assert_equal :incomplete, reset_result.status
    assert_equal today - 60, reset_hawl.reset.on
    assert_equal today - 30, reset_hawl.found_start_on
    assert_nil reset_hawl.confirmed_start_on

    found_user = zakah_demo_user("found-start")
    found_hawl, _, found_result = zakah_estimate(found_user, today)
    assert_equal today - 30, found_hawl.found_start_on
    assert_equal :incomplete, found_result.status
    assert_equal [ :hawl_start_unconfirmed ], found_result.gaps.map(&:reason)
    assert found_user.zakah_setting.confirm_hawl_start(found_hawl.found_start_on)
    assert_equal :hawl_pending, zakah_estimate(found_user.reload, today).last.status

    [ equality_result, composition_result, older_result, later_result ].each do |result|
      assert Zakah::FamilyFood.for(result.due, on: result.anniversary_on), "a due scenario shows the families estimate"
    end

    assert equality_user.preview_features_enabled?
    assert equality_user.zakah_enabled?
    assert_not equality_user.family.users.find_by!(role: "member").zakah_enabled?
    assert_no_difference [ "User.count", "Family.count", "ExchangeRate.count" ] do
      generator.generate_scenarios!
    end
    assert_equal 34, quote.reload.rate
    assert User.exists?(@admin_user.id)
    assert_equal :hawl_pending, zakah_estimate(found_user.reload, today).last.status
  end

  test "Zakah scenario email conflicts leave existing users and rates alone" do
    conflict = create_user!(@family, "partner_zakah-found-start@example.com")
    assert_no_difference [ "Family.count", "User.count", "ExchangeRate.count" ] do
      error = assert_raises(RuntimeError) do
        Demo::ZakahGenerator.new.generate_scenarios!
      end
      assert_includes error.message, conflict.email
    end
  end

  test "Zakah scenario rolls back its family and logins when balance sync fails" do
    generator = Demo::ZakahGenerator.new(seed: 42)
    generator.expects(:sync_accounts!).raises(Sync::Error, "balance sync failed")

    assert_raises(Sync::Error) { generator.generate_scenarios! }
    assert_not Family.exists?(name: "Zakah: At nisab")
    assert_not User.exists?(email: "zakah-at-nisab@example.com")
    assert_not User.exists?(email: "partner_zakah-at-nisab@example.com")
  end

  private
    # Runs Sure's default demo generation without its transactions, budget,
    # rules, goals and API key, and returns the demo family.
    def generate_default_demo_family!
      User.find_by!(email: "user@example.com").update!(email: "existing-user@example.com")
      default_generator = Demo::Generator.new(seed: 42)
      %i[create_realistic_categories! create_realistic_transactions!
         generate_budget_auto_fill! create_sample_rules! generate_goals! create_monitoring_api_key!].each do |step|
        default_generator.stubs(step)
      end
      default_generator.generate_default_data!(skip_clear: true)
      User.find_by!(email: "user@example.com").family
    end

    def zakah_demo_user(slug)
      User.find_by!(email: "zakah-#{slug}@example.com")
    end

    def zakah_estimate(user, today)
      wealth = Zakah::NetWealth.new(user)
      hawl = Zakah::Hawl.new(user, net_wealth: wealth).status(today)
      net = Zakah::Calculator.net(hawl.valuation_breakdown, rules: wealth.rules)
      comparison = Zakah::Calculator.compare(net: net.net, nisab: hawl.valuation_nisab)
      result = Zakah::Calculator.result(hawl: hawl, comparison: comparison, net: net.net, rules: wealth.rules)
      [ hawl, net, result ]
    end

    def create_user!(family, email)
      family.users.create!(
        first_name: "Demo",
        last_name: "Admin",
        email: email,
        password: "password123",
        role: :admin,
        onboarded_at: Time.current,
        ai_enabled: true,
        show_sidebar: true,
        show_ai_sidebar: true,
        ui_layout: :dashboard
      )
    end
end
