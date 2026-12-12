# Zakah's demo data, loaded only by `bin/rails demo_data:zakah`: the zakah
# scenario families, and Zakah set up on the default demo family when it exists.
# Sure's own demo generation (the demo_data tasks, the daily demo refresh and
# the family reset's sample data) never runs it.
#
# It writes flat, made-up gold, silver and currency rates into the shared
# exchange_rates table, so the demo works without a rates provider. Rate
# imports skip dates that already have a row, so real rates may never replace
# them, for any family. That is accepted because a developer runs this task by
# hand; no job runs it for everyone.
class Demo::ZakahGenerator < Demo::Generator
  CURRENCY = "USD"
  TIME_ZONE = "America/New_York"

  SCENARIOS = {
    "at-nisab" => "At nisab",
    "one-cent-below" => "One cent below",
    "debts-exceed-assets" => "Debts exceed assets",
    "debt-composition" => "Debt composition",
    "pending" => "Pending",
    "day-30" => "Day 30 and older start",
    "account-opened-later" => "Account opened later",
    "confirmed-start-resets" => "Confirmed start resets",
    "found-start" => "Found start"
  }.freeze

  # The answers the default demo family's admin gives on the Zakah page, by
  # account name. Retirement accounts (401k, IRA, HSA) and crypto stay out:
  # their rulings are still under review. The home and the cars are exempt, so
  # they are not counted, but their debt offset shows the surplus-first debt
  # rule: the second car is surplus.
  DEMO_FAMILY_ANSWERS = {
    "Chase Premier Checking" => { included: true },
    "Ally Online Checking" => { included: true },
    "Marcus High-Yield Savings" => { included: true },
    "Deutsche Bank EUR Account" => { included: true },
    "Charles Schwab Brokerage" => { included: true, asset_kind: "trading" },
    "Vanguard UK ISA" => { included: true, asset_kind: "mutual_fund" },
    "Primary Residence" => { included: true, asset_kind: "not_for_resale", debt_offset: "personal_need" },
    "2016 Honda Accord" => { included: true, debt_offset: "personal_need" },
    "2021 Tesla Model 3" => { included: true, debt_offset: "surplus" },
    "Car Loan" => { included: true }
  }.freeze

  # The default demo family's snapshot has only today's values for these
  # accounts. The hawl needs values from before its start too.
  DEMO_FAMILY_OPENING_BALANCES = {
    "Primary Residence" => 340_000,
    "2016 Honda Accord" => 19_000,
    "2021 Tesla Model 3" => 5_000
  }.freeze

  # Clears all data first unless skip_clear, then sets up the default demo
  # family and loads the scenario families.
  def generate!(skip_clear: true)
    clear_all_data! unless skip_clear
    set_up_demo_family!
    generate_scenarios!
  end

  # Turns Zakah on for the demo login (config/demo.yml) with a complete,
  # confirmed hawl and answered accounts, and gives three of its accounts a
  # year-old opening valuation. It stores the rates the page needs first, then
  # syncs every answered account the family has, so their balances are built
  # with those rates. Accounts the family doesn't have are skipped. Does
  # nothing when the demo login isn't the admin of a demo family. Safe to run
  # again: it keeps an existing setting, answers and opening valuations, never
  # replaces a stored rate, and syncs the accounts again. Raises Sync::Error
  # when an account's balance history can't be built.
  def set_up_demo_family!
    user = User.find_by(email: Rails.application.config_for(:demo).fetch(:email))
    return puts "  → No default demo family to set up" unless user&.admin? && user.family.subscription&.synthetic?

    family = user.family
    Time.use_zone(family.resolved_time_zone) do
      puts "🌙 Setting up Zakah for #{family.name}..."
      today = Date.current
      seed_metal_prices!(family.primary_currency_code, Zakah::PriceHistory.recent_start(today)..today)
      seed_food_pack_rates!(Zakah::PriceHistory.recent_start(today)..today)
      seed_demo_family_fx!(today)
      create_demo_family_settings!(user)
      seed_demo_family_history!(family, today)
      sync_accounts!(family.accounts.where(name: DEMO_FAMILY_ANSWERS.keys))
    end
  end

  # Creates each scenario family (login zakah-<slug>@example.com, partner
  # partner_zakah-<slug>@example.com) with its accounts and synced balances.
  # A scenario family that already exists is kept; each new one is created in
  # its own transaction and rolled back if its balances can't be built.
  # Raises when a scenario's email belongs to anyone else.
  def generate_scenarios!
    with_timing(__method__) do
      scenarios = SCENARIOS.reject do |slug, name|
        existing_scenario?("Zakah: #{name}", scenario_email(slug))
      end

      Time.use_zone(TIME_ZONE) do
        today = Date.current
        seed_metal_prices!(CURRENCY, Zakah::PriceHistory.recent_start(today)..today)
        seed_food_pack_rates!(Zakah::PriceHistory.recent_start(today)..today)
        scenarios.each do |slug, name|
          email = scenario_email(slug)
          Family.transaction(requires_new: true) do
            family = create_family_and_users!("Zakah: #{name}", email, onboarded: true, subscribed: true)
            user = family.users.find_by!(email: email)
            enable_zakah!(user)
            create_scenario!(user, slug, today)
            sync_accounts!(family.accounts)
          end
          puts "  → Zakah: #{name} (#{email})"
        end
      end
    end
  end

  private
    # Starts the hawl just past one Hijri year (about 354 days) ago, so the
    # demo hawl is complete.
    def create_demo_family_settings!(user)
      enable_zakah!(user)

      ZakahSetting.find_or_create_by!(user: user) do |setting|
        setting.madhab = "maliki"
        setting.hawl_start_on = Date.current - 360
        setting.hawl_confirmed_at = Time.current
      end

      user.accessible_accounts.where(name: DEMO_FAMILY_ANSWERS.keys).each do |account|
        ZakahAccountSetting.create_with(DEMO_FAMILY_ANSWERS.fetch(account.name)).find_or_create_by!(user: user, account: account)
      end
    end

    def seed_demo_family_history!(family, today)
      family.accounts.where(name: DEMO_FAMILY_OPENING_BALANCES.keys).each do |account|
        next if account.has_opening_anchor?

        create_valuation!(account, today - 1.year, DEMO_FAMILY_OPENING_BALANCES.fetch(account.name), :opening_anchor)
      end
    end

    # The ISA can use USD prices for the security its GBP trades share with
    # the US investments, so both GBP directions run from its first trades.
    def seed_demo_family_fx!(today)
      fx = {
        [ "EUR", "USD" ] => [ Zakah::PriceHistory.recent_start(today), BigDecimal("1.08") ],
        [ "GBP", "USD" ] => [ (today - 3.years).beginning_of_month, BigDecimal("1.25") ],
        [ "USD", "GBP" ] => [ (today - 3.years).beginning_of_month, BigDecimal("0.80") ]
      }
      rows = fx.flat_map do |(from, to), (start_on, rate)|
        dates = start_on..today
        dates.map { |date| { from_currency: from, to_currency: to, date: date, rate: rate } }
      end
      insert_rates!(rows)
    end

    # Per-gram prices that yield exact cents at the ruling's gram weights,
    # stored as their per-troy-ounce equivalents, as Zakah::MetalPrice expects.
    def seed_metal_prices!(currency, dates)
      prices_per_gram = { "XAU" => BigDecimal("115"), "XAG" => BigDecimal("1.10") }
      rows = prices_per_gram.flat_map do |from, price|
        rate = price * Zakah::MetalPrice::TROY_OUNCE_GRAMS
        dates.map { |date| { from_currency: from, to_currency: currency, date: date, rate: rate } }
      end
      insert_rates!(rows)
    end

    # The families estimate converts its AUD food pack with stored rates only,
    # on the valuation day. Demo families keep USD.
    def seed_food_pack_rates!(dates)
      rows = dates.map do |date|
        { from_currency: Zakah::FamilyFood::COST_CURRENCY, to_currency: CURRENCY, date: date, rate: BigDecimal("0.65") }
      end
      insert_rates!(rows)
    end

    def insert_rates!(rows)
      ExchangeRate.insert_all(rows, unique_by: :index_exchange_rates_on_base_converted_date_unique, returning: false)
    end

    def enable_zakah!(user)
      user.update!(preferences: user.preferences.to_h.merge("zakah_enabled" => true))
    end

    def scenario_email(slug) = "zakah-#{slug}@example.com"

    def existing_scenario?(name, email)
      admin, partner = User.where(email: [ email, "partner_#{email}" ]).index_by(&:email).values_at(email, "partner_#{email}")
      return false unless admin || partner

      if admin&.family&.name == name && admin.admin? && partner&.member? && partner.family_id == admin.family_id &&
         admin.family.subscription&.synthetic? && admin.zakah_setting &&
         ZakahAccountSetting.accessible_for(admin).counted.exists?
        puts "  → Keeping existing #{name} (#{email})"
        return true
      end

      raise "Cannot create #{name}: #{email} or partner_#{email} is already in use"
    end

    # "account-opened-later" gives its later account an opening valuation of a
    # recorded zero, so the days before it are known to be zero.
    def create_scenario!(user, slug, today)
      start_on = today - 360
      case slug
      when "at-nisab", "one-cent-below"
        create_nisab_scenario!(user, today, below: slug == "one-cent-below")
      when "debts-exceed-assets"
        start_on = today - 30
        user.create_zakah_setting!
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 500)
        create_scenario_account!(user, "Credit card", CreditCard.new, start_on, 1_500)
      when "debt-composition"
        confirm_hawl!(user, start_on)
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 20_000)
        create_scenario_account!(user, "Home", Property.new, start_on, 300_000, asset_kind: "not_for_resale", debt_offset: "personal_need")
        create_scenario_account!(user, "Surplus car", Vehicle.new, start_on, 8_000, debt_offset: "surplus")
        create_scenario_account!(user, "Car loan", Loan.new(subtype: "auto"), start_on, 10_000)
        create_scenario_account!(user, "Credit card", CreditCard.new, start_on, 1_500)
        create_scenario_account!(user, "Overdrawn checking", Depository.new(subtype: "checking"), start_on, -500)
      when "pending"
        start_on = today - 30
        confirm_hawl!(user, start_on)
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 20_000)
      when "day-30"
        start_on = Date.new(2024, 4, 9)
        confirm_hawl!(user, start_on)
        anniversary = Zakah::Hawl.new(user).saved_anniversary_on
        seed_metal_prices!(user.family.primary_currency_code, start_on..anniversary)
        seed_food_pack_rates!(anniversary..anniversary)
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 20_000, changes: { anniversary + 1 => 25_000 })
      when "account-opened-later"
        confirm_hawl!(user, start_on)
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 20_000)
        opened_on = today - 180
        create_scenario_account!(user, "Later checking", Depository.new(subtype: "checking"), opened_on, 0, changes: { opened_on + 1 => 2_000 })
      when "confirmed-start-resets"
        start_on = today - 180
        confirm_hawl!(user, start_on)
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, 20_000,
                                changes: { today - 60 => 0, today - 30 => 20_000 })
      when "found-start"
        start_on = today - 30
        user.create_zakah_setting!
        create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on - 1, 0, changes: { start_on => 20_000 })
      end
    end

    def create_nisab_scenario!(user, today, below:)
      start_on, anniversary, threshold = nisab_anniversary(user, today)
      confirm_hawl!(user, start_on)
      seed_metal_prices!(user.family.primary_currency_code, start_on..anniversary)
      seed_food_pack_rates!(anniversary..anniversary)
      amounts = Zakah::Nisab.new(user).between(start_on, anniversary - 1).values.map { |value| value.threshold.amount }
      opening_balance = [ amounts.max.ceil(2), threshold.amount ].max
      balance_on_anniversary = below ? threshold.amount - BigDecimal("0.01") : threshold.amount
      changes = { anniversary => balance_on_anniversary }
      changes[today] = 0 if below && anniversary < today
      create_scenario_account!(user, "Savings", Depository.new(subtype: "savings"), start_on, opening_balance, changes: changes)
    end

    # Returns the start, anniversary and nisab of the most recent hawl whose
    # anniversary nisab is a whole number of cents. A real quote can yield
    # fractional cents, so this walks back a year at a time, filling only
    # absent quotes, until one fits. Raises when no supported anniversary does.
    def nisab_anniversary(user, today)
      rules = user.zakah_setting_or_default.rules.hawl.value
      calendar = Zakah::Calendar.for(rules.fetch(:calendar))
      earliest_start = [ calendar.first_on, Entry.min_supported_date + 1 ].max
      earliest_anniversary = calendar.anniversary(earliest_start, missing_day: rules.fetch(:missing_day))
      through = today

      while through >= earliest_anniversary
        first = [ Zakah::PriceHistory.recent_start(through), earliest_anniversary ].max
        seed_metal_prices!(user.family.primary_currency_code, first..through) if through < today
        values = Zakah::Nisab.new(user).between(first, through)
        through.downto([ first - 1.year, earliest_start ].max) do |start_on|
          anniversary = calendar.anniversary(start_on, missing_day: rules.fetch(:missing_day))
          threshold = values[anniversary]&.threshold
          return [ start_on, anniversary, threshold ] if threshold && threshold.amount == threshold.amount.round(2)
        end
        through = first - 1
      end

      raise "No supported Zakah anniversary has a whole-cent nisab"
    end

    def confirm_hawl!(user, start_on)
      user.create_zakah_setting!(hawl_start_on: start_on, hawl_confirmed_at: Time.current)
    end

    def create_scenario_account!(user, name, accountable, start_on, opening_balance, changes: {}, **answers)
      account = user.family.accounts.create!(name: name, accountable: accountable, balance: 0, currency: user.family.primary_currency_code)
      ZakahAccountSetting.create!(user: user, account: account, included: true, **answers)
      create_valuation!(account, start_on, opening_balance, :opening_anchor)

      today = Date.current
      changes = changes.sort.to_h
      changes.except(today).each do |date, balance|
        create_valuation!(account, date, balance, :reconciliation)
      end
      create_valuation!(account, today, changes.values.last || opening_balance, :current_anchor)
    end

    def create_valuation!(account, date, amount, kind)
      account.entries.create!(
        entryable: Valuation.new(kind: kind), amount: amount, currency: account.currency, date: date,
        name: Valuation.public_send("build_#{kind}_name", account.accountable_type)
      )
    end

    # Syncs each account in turn. Raises Sync::Error when an account's
    # balance history can't be built.
    def sync_accounts!(accounts)
      accounts.each do |account|
        sync = Sync.create!(syncable: account)
        sync.perform
        raise Sync::Error, "Could not build demo balance history for #{account.name}: #{sync.error}" unless sync.reload.completed?
      end
    end
end
