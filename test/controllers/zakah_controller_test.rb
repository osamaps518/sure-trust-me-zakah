require "test_helper"
require_relative "../support/zakah_walk_test_helper"

class ZakahControllerTest < ActionDispatch::IntegrationTest
  include ZakahWalkTestHelper

  setup do
    # Fixture balance rows set only `balance`; their end_balance reads 0.
    Balance.delete_all
    @user = users(:family_admin)
    sign_in @user
    ensure_tailwind_build
    # The page reads stored rates only; Zakah::PriceHistoryImportJob downloads what is missing.
    ExchangeRate.expects(:find_or_fetch_rate).never
  end

  test "redirects users without preview access, even with zakah on" do
    set_preferences("preview_features_enabled" => false, "zakah_enabled" => true)

    get zakah_path

    assert_redirected_to root_path
    assert_equal I18n.t("preview.not_enabled"), flash[:alert]
  end

  test "the preview gate runs before the zakah gate" do
    set_preferences("preview_features_enabled" => false, "zakah_enabled" => false)

    get zakah_path

    assert_redirected_to root_path
    assert_equal I18n.t("preview.not_enabled"), flash[:alert]
  end

  test "redirects preview users who have not turned zakah on" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => false)

    get zakah_path

    assert_redirected_to root_path
    assert_equal I18n.t("zakah.not_enabled"), flash[:alert]
  end

  test "renders the summary and five ordered disclosures, each ending with its closed sources" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)

    get zakah_path

    assert_response :success
    assert_select "h1", text: I18n.t("zakah.show.title")
    assert_select "header span[title=?]", I18n.t("shared.preview")
    assert_select "header + section[data-zakah-summary=setup] + ol > li > details[data-zakah-step]", count: 5
    assert_equal %w[assets total debts nisab hawl], css_select("details[data-zakah-step]").map { |step| step["data-zakah-step"] }
    assert_equal %w[assets nisab], css_select("details[data-zakah-step][open]").map { |step| step["data-zakah-step"] }
    assert_select "[data-zakah-step=assets] li p", text: I18n.t("zakah.gaps.no_accounts_chosen")
    assert_select "[data-zakah-step=assets] [data-zakah-gaps] a", count: 0
    assert_select "[data-zakah-step=assets] a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path,
                  text: I18n.t("zakah.assets.open_form"), count: 1
    assert_debt_selection_link
    assert_select "[data-zakah-step=debts] dt", count: 0
    assert_select "[data-zakah-step=debts] p", text: I18n.t("zakah.debts.interest_owed_note"), count: 0
    assert_select "[data-zakah-step=hawl] [data-zakah-gaps]", count: 0
    assert_select "[data-zakah-step=nisab] li p", text: "Silver price unavailable for this date."
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl]", count: 0
    assert_select ".translation_missing", count: 0
    [ edit_zakah_accounts_path, edit_zakah_hawl_path ].each do |path|
      assert_select "a[href=?][data-turbo-frame=modal]", path
    end
    assert_equal %w[assets total debts nisab hawl], css_select("details[data-zakah-step] details[data-zakah-sources]:not([open])").map { |sources| sources["data-zakah-sources"] }
    %w[assets total debts nisab hawl].each do |step|
      assert_select "details[data-zakah-step=#{step}] > div > details[data-zakah-sources=#{step}]:last-child:not([open]) a[target=_blank]",
                    minimum: 1
    end
    assert_equal css_select("[data-zakah-sources] a[href*='islamweb.net'][href*='/fatwa/']").size, css_select("a[href*='islamweb.net'][href*='/fatwa/']").size
  end

  test "the summary can start a chat about its state and the nisab" do
    enable_zakah_for_walk(Date.new(2026, 6, 6))
    seed_confirmed_year(Date.new(2026, 6, 6))
    answer_other_accounts

    get zakah_path

    forms = css_select("[data-zakah-summary=hawl_running] form")
    questions = forms.map { |form| form.at_css("input[name='chat[content]']")["value"] }
    assert_equal [ I18n.t("zakah.ask.hawl_running"), I18n.t("zakah.ask.nisab") ], questions
    forms.zip(questions).each do |form, question|
      label = I18n.t("zakah.ask.label", question: question)
      assert_equal chats_path, form["action"]
      assert_equal "post", form["method"]
      assert_select form, "button[data-turbo-frame=sidebar_chat][data-action='app-layout#openRightSidebar'][aria-label=?]", label
      assert_select form, "button[data-turbo-frame=_top][aria-label=?]", label
    end

    assert_difference -> { @user.chats.count }, 1 do
      post forms.first["action"], params: { chat: { content: questions.first } }
    end
    chat = @user.reload.last_viewed_chat
    assert_redirected_to chat_path(chat, thinking: true)
    assert_equal questions.first, chat.messages.find_by!(type: "UserMessage").content
  end

  test "hides every ask button when the user has disabled AI chat" do
    @user.update!(ai_enabled: false)
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)

    get zakah_path

    assert_select "[data-zakah-summary=setup]"
    assert_select "main form[action=?]", chats_path, count: 0
  end

  test "the header opens the custom rules dialog from a single madhab button" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)

    get zakah_path

    assert_response :success
    assert_select "[data-controller=zakah-disclosures] > header" do
      assert_select "a", count: 1
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change my madhab"
      assert_select "form", count: 0
    end
    assert_select "[data-zakah-rule-note]", count: 0
  end

  test "step 4 lists each metal's price per gram and its quote date, or that it is missing" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    currency = @user.family.primary_currency_code
    quoted_on = Date.current - 2
    ExchangeRate.create!(from_currency: "XAU", to_currency: currency, date: quoted_on, rate: 3110.34768)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=nisab]", text: /#{Regexp.escape(I18n.t("zakah.nisab.explanation"))}/
    assert_select "[data-zakah-metal=gold]", text: /#{Regexp.escape(Money.new(100, currency).format)} per gram/
    date_format = @user.family.date_format
    shown_on = date_format.present? ? quoted_on.strftime(date_format) : I18n.l(quoted_on)
    assert_select "[data-zakah-metal=gold]", text: /#{Regexp.escape(shown_on)}/
    assert_select "[data-zakah-nisab-value=silver]", text: I18n.t("zakah.unknown_amount")
    assert_select "[data-zakah-metal=silver]", text: /595 g\s*\z/
    assert_select "[data-zakah-metal]", text: /Used/, count: 0
  end

  test "step 4 shows both cached nisab values and the lower threshold without reloading quotes" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)
    currency = @user.family.primary_currency_code
    { "XAU" => 100, "XAG" => 1 }.each do |code, per_gram|
      ExchangeRate.create!(from_currency: code, to_currency: currency, date: Date.current,
                           rate: Zakah::MetalPrice::TROY_OUNCE_GRAMS * per_gram)
    end

    get zakah_path
    assert_response :success
    Zakah::MetalPrice.any_instance.expects(:all_between).never

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-metal=gold] [data-zakah-stat] p", text: I18n.t("zakah.metals.gold")
    assert_select "[data-zakah-nisab-value=gold]", text: Money.new(8_500, currency).format
    assert_select "[data-zakah-nisab-value=silver]", text: Money.new(595, currency).format
    assert_select "[data-zakah-metal=gold]", text: /85 g × #{Regexp.escape(Money.new(100, currency).format)} per gram/
    assert_select "[data-zakah-metal=silver]", text: /595 g × #{Regexp.escape(Money.new(1, currency).format)} per gram/
    assert_select "[data-zakah-metal=gold] .privacy-sensitive" do |amounts|
      assert_equal [ 8_500, 100 ].map { |amount| Money.new(amount, currency).format }, amounts.map(&:text)
    end
    assert_select "[data-zakah-nisab-value=silver].privacy-sensitive"
    assert_select "[data-zakah-metal]", text: /Used/, count: 1
    assert_select "[data-zakah-metal=silver]", text: /Used/
    assert_select "[data-zakah-nisab=threshold]",
                  text: I18n.t("zakah.nisab.threshold.lower", amount: Money.new(595, currency).format, metal: "silver")
  end

  test "a page with missing price history queues its import without waiting" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    assert_enqueued_with(job: Zakah::PriceHistoryImportJob) { get zakah_path }

    assert_response :success
  end

  test "while price history downloads, step 4 says so instead of listing missing prices" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new(importing: true))

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-nisab=preparing]", text: /#{Regexp.escape(I18n.t("zakah.nisab.preparing.title"))}/
    assert_select "[data-zakah-nisab=preparing] a[href=?]", zakah_path
    %i[gold silver].each do |metal|
      message = I18n.t("zakah.gaps.missing_metal_quote", metal: I18n.t("zakah.metals.#{metal}"))
      assert_select "[data-zakah-gaps] li p", text: message, count: 0
    end
  end

  test "a failed import shows its retry deadline in the family's time zone until prices arrive" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    @user.family.update!(timezone: "Asia/Jerusalem")
    @user.update!(locale: "en")
    now = Time.utc(2026, 6, 17, 17)
    travel_to now
    sign_in @user
    today = now.in_time_zone(@user.family.resolved_time_zone).to_date
    seed_checking_balances(@user, today - 1 => 1_000)
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    ExchangeRate.stubs(:import_provider_rates).raises(Faraday::TimeoutError, "private provider detail")

    assert_enqueued_jobs(1, only: Zakah::PriceHistoryImportJob) { get zakah_path }

    assert_response :success
    assert_select "[data-zakah-nisab=preparing]"
    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob)
    assert_equal %w[AUD/USD XAG/USD XAU/USD],
                 DebugLogEntry.where(family: @user.family, source: "zakah_price_history").map { |entry| entry.metadata["pair"] }.sort

    2.times do
      travel 1.hour
      assert_no_enqueued_jobs(only: Zakah::PriceHistoryImportJob) { get zakah_path }

      assert_response :success
      assert_select "[data-zakah-nisab=preparing]", count: 0
      assert_select "[data-zakah-step=nisab] [data-zakah-nisab=retry]",
                    text: /Prices couldn't be downloaded\. The page will try again after June 18, 2026 02:00\./, count: 1
      assert_select "[data-zakah-step=nisab] li p", text: "Silver price unavailable for this date."
      assert_not_includes response.body, "private provider detail"
    end

    seed_metal_quotes(today - 1.year, today)
    assert_no_enqueued_jobs(only: Zakah::PriceHistoryImportJob) { get zakah_path }

    assert_response :success
    assert_select "[data-zakah-nisab=preparing], [data-zakah-nisab=retry]", count: 0
    assert_select "[data-zakah-nisab=threshold]", text: /\$595\.00/
  end

  test "a throttled historical FX window shows its retry notice with metal prices available" do
    enable_zakah_for_walk
    account = seed_anniversary_example(@user)
    account.update!(currency: "EUR")
    account.balances.update_all(currency: "EUR")
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: HAWL_TODAY, rate: 2)
    assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    ExchangeRate.stubs(:import_provider_rates).with(has_entry(from: "AUD")).returns(0)
    ExchangeRate.expects(:import_provider_rates).with(has_entry(from: "EUR")).once.returns(0)

    perform_enqueued_jobs(only: Zakah::PriceHistoryImportJob) { get zakah_path }
    assert_no_enqueued_jobs(only: Zakah::PriceHistoryImportJob) { get zakah_path }

    assert_response :success
    assert_select "[data-zakah-nisab=threshold]", text: /\$595\.00/
    assert_select "[data-zakah-nisab=retry]", count: 1
    assert_select "[data-zakah-step=assets] li p",
                  text: I18n.t("zakah.gaps.missing_fx_rate", account: account.name, date: "16.06.2026")
  end

  test "preparing prices alone do not create a summary review action" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new(importing: true))
    seed_checking_balances(@user, Date.current - 1 => 1_000)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-summary=incomplete] span", text: I18n.t("zakah.nisab.preparing.title")
    assert_select "[data-zakah-summary] a[href^='#zakah-step-']", count: 0
    assert_select "[data-zakah-step][open]", count: 0
  end

  test "steps 1 and 2 show the ticked accounts and their total" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:depository), included: true)
    create_balance(account: accounts(:depository), date: Date.current, balance: 5000)

    get zakah_path

    assert_select "[data-zakah-step=assets]", text: /Checking Account/
    assert_select "[data-zakah-step=assets]", text: /\$5,000\.00/
    assert_select "[data-zakah-step=assets] tbody tr span", text: I18n.t("zakah.lines.type_ruling"), count: 0
    assert_select "[data-zakah-step=total]", text: /\$5,000\.00/
    assert_select "[data-zakah-step=total] [data-zakah-total-section=depository]" do
      assert_select "h3", text: I18n.t("zakah.total.sections.depository")
      assert_select "tbody th", text: /Checking Account/
      assert_select "tbody td.privacy-sensitive", text: "$5,000.00"
    end
    assert_select "[data-zakah-step=assets]", text: /#{Regexp.escape(I18n.t("zakah.assets.interest_note"))}/
  end

  test "step 1 asks for missing kinds" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:investment), included: true)
    create_balance(account: accounts(:investment), date: Date.current, balance: 10000, cash_balance: 5000)

    get zakah_path

    message = I18n.t("zakah.gaps.missing_asset_kind", account: accounts(:investment).name)
    assert_select "[data-zakah-gaps] li p", text: message, count: 1
    assert_select "[data-zakah-step=assets][open] [data-zakah-gaps]" do
      assert_select "p", text: message
      assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: I18n.t("zakah.gap_actions.choose_kind")
    end
    assert_select "[data-zakah-inherited-gaps=total] a[href='#zakah-step-assets']"
    assert_select "[data-zakah-step=assets] tbody tr span", text: I18n.t("zakah.lines.pension_hint")
  end

  test "assets explain the incomplete estimate for a pension and savings gold" do
    enable_zakah_for_walk
    pension = accounts(:investment)
    gold = accounts(:other_asset)
    pension.accountable.update!(subtype: "401k")
    ZakahAccountSetting.create!(user: @user, account: pension, included: true)
    ZakahAccountSetting.create!(user: @user, account: gold, included: true, asset_kind: "savings_gold")
    [ pension, gold ].each { |account| create_balance(account: account, date: HAWL_TODAY - 1, balance: 2_000) }
    seed_metal_quotes(HAWL_TODAY - 1.year, HAWL_TODAY)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=assets] [data-zakah-gaps]" do
      assert_select "li p", text: "#{pension.name} has no settled ruling in this madhab yet.", count: 1
      assert_select "li p", text: "#{gold.name} is valued by its pure gold weight, which you can't enter yet.", count: 1
      assert_select "li p", text: /untick/i, count: 0
      [ pension, gold ].each do |account|
        assert_select "form[action=?] input[type=hidden][name=?][value='0']", zakah_accounts_path, "accounts[#{account.id}][included]"
      end
      assert_select "form[action=?] button", zakah_accounts_path, text: "Leave it out", count: 2
      assert_select "a", text: I18n.t("zakah.gap_actions.view_account"), count: 0
    end
    assert_select "[data-zakah-step=assets] tbody tr", text: /#{Regexp.escape(pension.name)}/ do
      assert_select "span", text: I18n.t("zakah.treatments.review")
      assert_select "span", text: I18n.t("zakah.lines.type_ruling")
    end
    assert_select "[data-zakah-step=assets] tbody tr", text: /#{Regexp.escape(gold.name)}/ do
      assert_select "span", text: I18n.t("zakah.treatments.pure_gold_weight")
      assert_select "span", text: I18n.t("zakah.lines.type_ruling"), count: 0
    end
  end

  test "an investment with a kind and no subtype retains its kind-based treatment" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    investment = accounts(:investment)
    ZakahAccountSetting.create!(user: @user, account: investment, included: true, asset_kind: "trading")
    create_balance(account: investment, date: Date.current, balance: 5_000)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=assets] tbody tr", text: /#{Regexp.escape(investment.name)}/ do
      assert_select "span", text: I18n.t("zakah.treatments.market_value")
      assert_select "span", text: I18n.t("zakah.lines.pension_hint")
      assert_select "span", text: I18n.t("zakah.lines.type_ruling"), count: 0
    end
  end

  test "step 3 shows the debts, the surplus set against them and the amount deducted" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:depository), included: true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:credit_card), included: true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:vehicle), included: true, debt_offset: "surplus")
    create_balance(account: accounts(:depository), date: Date.current, balance: 20_000)
    create_balance(account: accounts(:credit_card), date: Date.current, balance: 15_000)
    create_balance(account: accounts(:vehicle), date: Date.current, balance: 10_000)

    get zakah_path

    step = "[data-zakah-step=debts]"
    assert_select step, text: /#{Regexp.escape(accounts(:credit_card).name)}/
    assert_select step, text: /#{Regexp.escape(accounts(:vehicle).name)}/
    assert_select step, text: /\$15,000\.00/
    assert_select step, text: /\$10,000\.00/
    assert_select step, text: /\$5,000\.00/
    assert_select step, text: /#{Regexp.escape(ERB::Util.html_escape(I18n.t("zakah.debts.interest_owed_note")))}|#{Regexp.escape(I18n.t("zakah.debts.interest_owed_note"))}/
    assert_select "#{step} dt", text: I18n.t("zakah.debts.deducted"), count: 1
  end

  test "the debts step asks for personal need or surplus when there is debt" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:vehicle), included: true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:credit_card), included: true)
    create_balance(account: accounts(:vehicle), date: Date.current, balance: 18_000)
    create_balance(account: accounts(:credit_card), date: Date.current, balance: 1000)

    get zakah_path

    message = I18n.t("zakah.gaps.missing_debt_offset", account: accounts(:vehicle).name)
    assert_select "[data-zakah-gaps] li p", text: message, count: 1
    assert_select "[data-zakah-step=debts][open] [data-zakah-gaps]" do
      assert_select "p", text: message
      assert_select "a", count: 1
      assert_select "p + a[href=?][data-turbo-frame=modal]", edit_zakah_debts_path, text: "Review your debts"
    end
    assert_select "[data-zakah-step=debts] a[href=?][data-turbo-frame=modal]", edit_zakah_debts_path,
                  text: I18n.t("zakah.debts.open_form"), count: 2
  end

  test "the debts step links to its form only while a ticked asset isn't zakatable and debts are set against surplus first" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    @user.create_zakah_setting!(madhab: "maliki")
    ZakahAccountSetting.create!(user: @user, account: accounts(:depository), included: true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:credit_card), included: true)
    vehicle = ZakahAccountSetting.create!(user: @user, account: accounts(:vehicle), included: false)
    create_balance(account: accounts(:depository), date: Date.current, balance: 20_000)
    create_balance(account: accounts(:credit_card), date: Date.current, balance: 1000)
    create_balance(account: accounts(:vehicle), date: Date.current, balance: 18_000)
    assert_debts_form_links 0

    vehicle.update!(included: true, debt_offset: "personal_need")
    assert_debts_form_links 1

    @user.zakah_setting.update!(madhab: "hanafi")
    assert_debts_form_links 0
  end

  test "step 3 lists an overdraft as money owed" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahAccountSetting.create!(user: @user, account: accounts(:depository), included: true)
    create_balance(account: accounts(:depository), date: Date.current, balance: -200)

    get zakah_path

    step = "[data-zakah-step=debts]"
    assert_select "#{step} tbody tr", text: /#{Regexp.escape(accounts(:depository).name)}/, count: 1 do
      assert_select "span", text: I18n.t("zakah.treatments.overdrawn")
      assert_select "span", text: I18n.t("zakah.lines.type_ruling"), count: 0
      assert_select "td", text: "$200.00"
    end
    assert_debt_selection_link
  end

  test "a ticked zero-balance liability already counts as a debt selection" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    loan = accounts(:loan)
    ZakahAccountSetting.create!(user: @user, account: loan, included: true)
    create_balance(account: loan, date: Date.current, balance: 0)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=debts] tbody tr", text: /#{Regexp.escape(loan.name)}/ do
      assert_select "td", text: "$0.00"
    end
    assert_select "[data-zakah-step=debts] p", text: /Tick your debts in your accounts/, count: 0
  end

  test "with no accounts chosen the total and the hawl stay closed and link to the assets step" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    get zakah_path

    assert_select "[data-zakah-step=total]:not([open])"
    assert_select "[data-zakah-inherited-gaps=total] a[href='#zakah-step-assets']"
    assert_select "[data-zakah-step=hawl]:not([open])"
    assert_select "[data-zakah-inherited-gaps=hawl] a[href='#zakah-step-assets']", text: "See step 1"
  end

  test "an unconfirmed crossing shows today's figures until the user confirms it" do
    enable_zakah_for_walk
    seed_anniversary_example(@user)

    assert_no_difference("ZakahSetting.count") { get zakah_path }

    assert_response :success
    assert_select "[data-zakah-step=total]", text: /\$30,000\.00/
    assert_select "[data-zakah-step=hawl]" do
      assert_select "[data-zakah-hawl=found] p", text: "26.06.2025"
      assert_select "[data-zakah-hawl=anniversary]", text: /\AHawl would complete on\s+16\.06\.2026\s+1 Muharram 1448 AH\z/
      assert_select "form[action=?]", zakah_hawl_path, count: 0
    end
    assert_select "[data-zakah-summary=start_found]" do
      assert_select "form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "form[action=?] input[name='zakah_setting[hawl_start_on]'][value='2025-06-26']", zakah_hawl_path
      assert_select "[data-zakah-summary-net]", text: "$30,000.00"
      assert_select "[data-zakah-valued-on]", text: "Valued on 17.06.2026"
    end

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" }, meaning: "new_hawl" }
    follow_redirect!

    # The confirmed hawl is already complete. The page saves no year, so the
    # hawl still starts on the confirmed date and the year is not recorded yet.
    assert_equal HAWL_START_ON, @user.reload.zakah_setting.hawl_start_on
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=start] p", text: "26.06.2025"
    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_select "[data-zakah-history] [data-zakah-year=due]", text: /#{I18n.t("zakah.history.not_recorded")}/, count: 1
  end

  test "the first visit: three steps, then the start found with Confirm, then the year due with Mark as paid" do
    enable_zakah_for_walk
    @user.family.update!(date_format: "%Y-%m-%d")
    seed_anniversary_example(@user)
    ZakahAccountSetting.where(user: @user).delete_all

    get zakah_path

    assert_select "[data-zakah-summary=setup]" do
      assert_select "span", text: "Getting started"
      assert_select "[data-zakah-headline]", text: "Three steps to your first estimate"
      assert_select "[data-zakah-setup-steps] li", count: 3
      assert_select "[data-zakah-setup-steps] li:first-child", text: /\AYour numbers follow Maliki\./ do
        assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path
      end
      assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: "Choose accounts"
      assert_select "[data-zakah-summary-net], [data-zakah-summary-nisab], [data-zakah-valued-on]", count: 0
    end

    answers = @user.accessible_accounts.visible.to_h do |account|
      [ account.id, { included: account == accounts(:depository) ? "1" : "0" } ]
    end
    patch zakah_accounts_path, params: { accounts: answers }
    follow_redirect!

    assert_select "[data-zakah-summary=start_found]" do
      assert_select "span", text: "Nisab reached"
      assert_select "[data-zakah-headline]", text: "You reached nisab on 2025-06-26 (1 Muharram 1447 AH)"
      assert_select "[data-zakah-text]", text: "With this start date, your hawl anniversary is 2026-06-16 (1 Muharram 1448 AH)."
      assert_select "[data-zakah-actions] form[action=?] button", zakah_hawl_path, text: "Confirm this date"
      assert_select "[data-zakah-actions] a[href=?]", edit_zakah_hawl_path, text: "Use another date"
    end
    assert_select "[data-zakah-step=hawl] form[action=?]", zakah_hawl_path, count: 0

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" }, meaning: "new_hawl" }
    follow_redirect!

    assert_select "[data-zakah-summary=year_due]" do
      assert_select "span", text: "Zakah due"
      assert_select "[data-zakah-headline]", text: "$500.00"
      assert_select "[data-zakah-text]", text: "Due since 2026-06-16 (1 Muharram 1448 AH). 2.5% of the net zakatable wealth held that day."
      assert_select "[data-zakah-answers] + [data-zakah-actions] a[href=?]", new_zakah_year_payment_path("2026-06-16"), text: "Mark as paid"
    end
  end

  test "below nisab: how far from nisab, with no action" do
    enable_zakah_for_walk
    seed_checking_balances(@user, Date.new(2024, 1, 1) => 400)
    seed_metal_quotes(HAWL_TODAY - 1.year - 7, HAWL_TODAY)
    answer_other_accounts

    get zakah_path

    assert_select "[data-zakah-summary=below_nisab]" do
      assert_select "span", text: "Below nisab"
      assert_select "[data-zakah-headline]", text: "$195.00 below nisab"
      assert_select "[data-zakah-text]", text: "Your hawl starts the day your net zakatable wealth reaches $595.00."
      assert_select "[data-zakah-actions]", count: 0
    end
  end

  test "while the hawl runs: the days left, the estimate, the madhab and the count, then the year due on the anniversary" do
    enable_example_a(Date.new(2026, 6, 6), through: HAWL_ANNIVERSARY_ON)

    get zakah_path

    assert_select "[data-zakah-summary=hawl_running]" do
      assert_select "span", text: "Hawl running"
      assert_select "[data-zakah-headline]", text: "10 days left"
      assert_select "[data-zakah-text]", text: "Your hawl ends on 2026-06-16 (1 Muharram 1448 AH)."
      assert_select "[data-zakah-summary-estimate]", text: "$250.00"
      assert_select "[data-zakah-answer=madhab]", text: /\AYour numbers follow Maliki\.\s+Change\z/ do
        assert_select "a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change"
      end
      assert_select "[data-zakah-answer=counted]", text: "Counting 1 of 10 accounts"
    end

    visit_on(Date.new(2026, 6, 15))
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "1 day left"

    visit_on(HAWL_ANNIVERSARY_ON)
    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
  end

  test "a due year leads for 28 days, then is a line linking to its row in the history until it is paid" do
    enable_example_a(HAWL_TODAY, through: Date.new(2026, 7, 15))
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)

    visit_on(Date.new(2026, 7, 14))
    assert_select "[data-zakah-summary=year_due]" do
      assert_select "[data-zakah-headline]", text: "$500.00"
      assert_select "[data-zakah-actions] a[href=?]", new_zakah_year_payment_path("2026-06-16"), text: "Mark as paid"
      assert_select "a[href=?]", edit_zakah_madhab_path, count: 0
    end
    assert_select "header a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change my madhab"
    links = css_select("[data-zakah-answers] a")
    assert_equal [ "View this year's record" ], links.map { |link| link.text.squish }
    assert_select "details[data-zakah-record]#{links.first["href"]}", count: 1
    assert_equal [], other_years
    get new_zakah_year_payment_path("2026-06-16")
    assert_select "form[action=?]", zakah_year_payment_path("2026-06-16")

    visit_on(Date.new(2026, 7, 15))
    assert_select "[data-zakah-summary=hawl_running]" do
      assert_select "[data-zakah-headline]", text: "326 days left"
      assert_select "[data-zakah-summary-estimate]", text: "$750.00"
    end
    assert_equal [ "2026-06-16" ], other_years
    assert_select "[data-zakah-other-year='2026-06-16']", text: /\A\$500\.00 due since 2026-06-16 \(1 Muharram 1448 AH\)\.\s+See in zakah history\z/
    assert_history_rows_for_other_years

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-07-15", expected_due: "500.00" }
    get zakah_path

    assert_select "[data-zakah-summary=hawl_running]"
    assert_equal [], other_years
  end

  test "undoing a payment brings a year back to the headline only inside its 28 days" do
    enable_example_a(HAWL_TODAY, through: Date.new(2026, 7, 20))
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    travel_to_family_day(@user, Date.new(2026, 6, 20))
    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-20", expected_due: "500.00" }

    visit_on(Date.new(2026, 6, 25))
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "346 days left"

    delete zakah_year_payment_path("2026-06-16")
    get zakah_path
    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2026-06-25", expected_due: "500.00" }
    travel_to_family_day(@user, Date.new(2026, 7, 20))
    sign_in @user
    delete zakah_year_payment_path("2026-06-16")
    get zakah_path

    assert_select "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "321 days left"
    assert_equal [ "2026-06-16" ], other_years
  end

  test "two unpaid years: the newer leads, the older is a line, and either can be paid first" do
    enable_example_a(Date.new(2027, 6, 7))
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    get zakah_path

    assert_select "[data-zakah-summary=year_due]" do
      assert_select "[data-zakah-headline]", text: "$750.00"
      assert_select "[data-zakah-text]", text: /\ADue since 2027-06-06 \(1 Muharram 1449 AH\)\./
      assert_select "[data-zakah-actions] a[href=?]", new_zakah_year_payment_path("2027-06-06"), text: "Mark as paid"
    end
    assert_equal [ "2026-06-16" ], other_years
    assert_select "[data-zakah-other-year='2026-06-16']", text: /\A\$500\.00 due since 2026-06-16 \(1 Muharram 1448 AH\)\./
    assert_history_rows_for_other_years

    post zakah_year_payment_path("2026-06-16"), params: { paid_on: "2027-06-07", expected_due: "500.00" }
    get zakah_path

    assert_equal Date.new(2027, 6, 7), @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON).paid_on
    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$750.00"
    assert_equal [], other_years
  end

  test "the card and the assistant's tool name the same state, one saved year with the next hawl pending" do
    enable_example_a(HAWL_TODAY, through: Date.new(2026, 7, 20))
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    tool = Assistant::Function::GetZakah.new(@user)

    visit_on(Date.new(2026, 6, 25))
    result = tool.call

    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_equal :year_due, result[:state]
    assert_equal [ "2026-06-16", "$500.00" ], result[:due_year].values_at(:anniversary_on, :due)

    visit_on(Date.new(2026, 7, 20))
    result = tool.call

    assert_select "[data-zakah-summary=hawl_running]" do
      assert_select "[data-zakah-headline]", text: "321 days left"
      assert_select "[data-zakah-summary-estimate]", text: "$750.00"
    end
    assert_equal [ :hawl_running, 321, "$750.00" ], result.values_at(:state, :days_left, :amount_so_far)
    year = result[:years].find { |listed| listed[:anniversary_on] == "2026-06-16" }
    assert_equal [ :due, "$500.00", nil ], year.values_at(:outcome, :due, :paid_on)
  end

  test "an account ticked with no settled ruling on the anniversary of a year with nothing due leaves the card and the tool incomplete" do
    enable_zakah_for_walk(HAWL_ANNIVERSARY_ON)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400)
    seed_metal_quotes(HAWL_START_ON - 7, HAWL_ANNIVERSARY_ON)
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    answer_other_accounts
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    assert_equal [ HAWL_ANNIVERSARY_ON, "nothing_due" ], ZakahYear.sole.values_at(:anniversary_on, :outcome)

    bitcoin = accounts(:crypto)
    create_balance(account: bitcoin, date: Date.new(2024, 1, 1), balance: 2000)
    ZakahAccountSetting.find_by!(user: @user, account: bitcoin).update!(included: true)
    get zakah_path
    result = Assistant::Function::GetZakah.new(@user).call

    assert_response :success
    message = I18n.t("zakah.gaps.needs_review", account: bitcoin.name)
    assert_select "[data-zakah-summary=incomplete]" do
      assert_select "[data-zakah-headline]", text: message
      assert_select "[data-zakah-actions] form[action=?] button", zakah_accounts_path, text: "Leave it out"
    end
    assert_equal :incomplete, result[:state]
    assert_equal message, result[:gaps].first
    assert_not result.key?(:amount_to_nisab)
  end

  test "nisab reached on the anniversary of a year with nothing due: the card and the tool say a start can be found tomorrow" do
    enable_zakah_for_walk(HAWL_ANNIVERSARY_ON)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400)
    seed_metal_quotes(HAWL_START_ON - 7, HAWL_ANNIVERSARY_ON + 1)
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    answer_other_accounts
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    assert_equal [ HAWL_ANNIVERSARY_ON, "nothing_due" ], ZakahYear.sole.values_at(:anniversary_on, :outcome)

    get zakah_path

    assert_select "[data-zakah-summary=below_nisab] [data-zakah-headline]", text: "$195.00 below nisab"

    accounts(:depository).balances.find_by!(date: HAWL_ANNIVERSARY_ON).update!(balance: 1000, cash_balance: 1000,
                                                                               start_cash_balance: 1000)
    get zakah_path
    result = Assistant::Function::GetZakah.new(@user).call
    report = Zakah::Report.new(@user)

    assert_equal [ [ :nisab_on_lost_anniversary, HAWL_ANNIVERSARY_ON + 1 ] ], report.blockers.map { |gap| [ gap.reason, gap.on ] }
    assert_nil report.amount_to_nisab
    assert_select "[data-zakah-summary=incomplete]" do
      assert_select "[data-zakah-headline]",
                    text: "Your last hawl year ended today with nothing due. A new start can be found from 17.06.2026."
      assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", new_zakah_year_recalculation_path("2026-06-16"),
                    text: "Recalculate"
    end
    assert_equal :incomplete, result[:state]
    assert_equal I18n.t("zakah.gaps.nisab_on_lost_anniversary", date: "2026-06-17"), result[:gaps].first
    assert_not result.key?(:amount_to_nisab)

    travel_to_family_day(@user, HAWL_ANNIVERSARY_ON + 1)
    sign_in @user
    get zakah_path

    assert_select "[data-zakah-summary=start_found] [data-zakah-headline]", text: /\AYou reached nisab on 17\.06\.2026/
  end

  test "a reset says what happened and confirms the date found; a drop into a new account waits for its answer" do
    enable_example_j
    get zakah_path

    assert_select "[data-zakah-summary=reset]" do
      assert_select "span", text: "Hawl reset"
      assert_select "[data-zakah-headline]", text: "Your hawl started again"
      assert_select "[data-zakah-text]", text: "Your wealth fell below nisab, so that year no longer counts."
      assert_select "[data-zakah-reset-facts] [data-zakah-stat]" do |facts|
        assert_equal [ "Fell below nisab 2025-10-01 9 Rabi al-Thani 1447 AH $200.00, nisab $595.00",
                       "Year that no longer counts 2025-06-26 Began on 1 Muharram 1447 AH",
                       "Reached nisab again 2025-10-31 9 Jumada al-Ula 1447 AH" ], facts.map { |fact| fact.text.squish }
      end
      assert_select "[data-zakah-actions] form[action=?] button", zakah_hawl_path, text: "Confirm this date"
    end

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-10-31" }, meaning: "new_hawl" }
    follow_redirect!

    assert_select "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "323 days left"
  end

  test "a drop that is money moved into an account never asked about: named first, with no Confirm, and gone once it is ticked" do
    enable_example_j(return_to_nisab: false)
    savings = add_new_savings(Date.new(2025, 10, 1) => 9_800)
    get zakah_path

    assert_select "[data-zakah-summary=reset]" do
      assert_select "[data-zakah-answer=never_asked] + [data-zakah-reset-facts]",
                    text: /A new hawl starts when your wealth reaches nisab again\.\s*\z/
      assert_select "[data-zakah-answer=never_asked] p",
                    text: "New savings was added since you chose your accounts. If money moved into it, the drop may not be real. " \
                          "Choose for it first."
      assert_select "[data-zakah-answer=never_asked] a[href=?]", edit_zakah_accounts_path, text: "Review accounts"
      assert_select "form[action=?]", zakah_hawl_path, count: 0
    end

    patch zakah_accounts_path, params: { accounts: { savings.id => { included: "1" } } }
    get zakah_path

    assert_select "[data-zakah-summary=reset]", count: 0
    assert_select "[data-zakah-summary=hawl_running]" do
      assert_select "[data-zakah-headline]", text: "197 days left"
      assert_select "[data-zakah-summary-estimate]", text: "$250.00"
    end
  end

  test "a reset offers Confirm once the account never asked about is answered, even unticked" do
    enable_example_j
    savings = add_new_savings
    get zakah_path

    assert_select "[data-zakah-summary=reset] [data-zakah-answer=never_asked]"
    assert_select "form[action=?]", zakah_hawl_path, count: 0

    patch zakah_accounts_path, params: { accounts: { savings.id => { included: "0" } } }
    get zakah_path

    assert_select "[data-zakah-summary=reset]" do
      assert_select "[data-zakah-answer=never_asked]", count: 0
      assert_select "[data-zakah-actions] form[action=?] button", zakah_hawl_path, text: "Confirm this date"
    end
  end

  test "choosing a madhab: the header and the card's Change open one dialog, and the card and the tool name what was stored" do
    enable_example_a(Date.new(2026, 6, 6))
    tool = Assistant::Function::GetZakah.new(@user)
    get zakah_path

    assert_select "header a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change my madhab"
    assert_select "[data-zakah-answer=madhab] a[href=?][data-turbo-frame=modal]", edit_zakah_madhab_path, text: "Change"
    get edit_zakah_madhab_path
    assert_response :success

    hanafi = { "worn_jewelry" => "counted", "debt_method" => "full", "hawl_break" => "at_ends" }
    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "", custom_rules: hanafi } }
    get zakah_path

    assert_equal "hanafi", @user.reload.zakah_setting.madhab
    assert_select "[data-zakah-answer=madhab]", text: /\AYour numbers follow Hanafi\./
    assert_equal "Hanafi", tool.call[:madhab]

    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "Family rules",
                                                        custom_rules: hanafi.merge("debt_method" => "none") } }
    get zakah_path

    assert_equal "custom", @user.reload.zakah_setting.madhab
    assert_select "[data-zakah-answer=madhab]", text: /\AYour numbers follow Family rules\./

    maliki = { "worn_jewelry" => "exempt", "debt_method" => "surplus_first", "hawl_break" => "any_day" }
    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "Family rules", custom_rules: maliki } }

    assert_equal "maliki", @user.reload.zakah_setting.madhab
  end

  test "the first visit after an anniversary lists the year and queues its recording, which the next visit shows" do
    enable_zakah_for_walk
    seed_confirmed_year(HAWL_TODAY)
    answer_other_accounts

    assert_no_changes -> { zakah_rows } do
      assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { get zakah_path }
    end

    assert_select "[data-zakah-history] [data-zakah-year]", count: 1
    assert_select "[data-zakah-year=due][data-zakah-anniversary='2026-06-16']" do
      assert_select "p", text: "$500.00"
      assert_select "span", text: I18n.t("zakah.history.status.due")
      assert_select "span", text: I18n.t("zakah.history.not_recorded")
      assert_select "a[href=?]", new_zakah_year_payment_path("2026-06-16"), text: I18n.t("zakah.history.mark_paid")
      assert_select "[data-zakah-record]", count: 0
    end

    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) { get zakah_path }

    assert_equal 1, ZakahYear.count
    assert_select "[data-zakah-year=due][data-zakah-anniversary='2026-06-16']" do
      assert_select "span", text: I18n.t("zakah.history.not_recorded"), count: 0
      assert_select "details[data-zakah-record]" do
        assert_select "dd", text: "Maliki"
        assert_select "dd", text: "$595.00"
        assert_select "[data-zakah-record-account]", text: /Checking Account\s*\$20,000\.00/
      end
    end
  end

  test "coming back after two anniversaries lists the older year, then both once the job has run" do
    today = Date.new(2027, 6, 7)
    enable_zakah_for_walk(today)
    seed_confirmed_year(today)
    answer_other_accounts

    get zakah_path

    assert_equal [ %w[2026-06-16 due] ], listed_years
    assert_select "[data-zakah-year]", text: /#{I18n.t("zakah.history.not_recorded")}/

    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) { get zakah_path }

    assert_equal [ %w[2027-06-06 due], %w[2026-06-16 due] ], listed_years
    assert_equal [ "$750.00", "$500.00" ], css_select("[data-zakah-year] p.tabular-nums").map { |amount| amount.text.strip }
    assert_select "[data-zakah-year] a", text: I18n.t("zakah.history.mark_paid"), count: 2
    assert_select "[data-zakah-year]", text: /#{I18n.t("zakah.history.not_recorded")}/, count: 0
  end

  test "a drop in an old year is found once its prices are in, and no year is recorded" do
    enable_zakah_for_walk(Date.new(2027, 12, 1))
    seed_checking_balances(@user, HAWL_START_ON - 1 => 10_000, Date.new(2025, 10, 1) => 100, Date.new(2025, 10, 31) => 10_000)
    seed_metal_quotes(Date.new(2026, 12, 1), Date.new(2027, 12, 1))
    seed_metal_quotes(HAWL_ANNIVERSARY_ON - 5, HAWL_ANNIVERSARY_ON, step: 1)
    assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    answer_other_accounts
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)

    get zakah_path
    year_import =->(args) do
      args.second.map { |request| request.values_at(:from, :start_date, :end_date, :clear_cache) }.sort ==
        %w[XAG XAU].map { |metal| [ metal, HAWL_START_ON - Zakah::Rates::LOOKBACK_DAYS, HAWL_ANNIVERSARY_ON, true ] }
    end
    assert_enqueued_with(job: Zakah::PriceHistoryImportJob, args: year_import) do
      perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    end
    assert_equal 0, ZakahYear.count

    seed_metal_quotes(HAWL_START_ON - 5, HAWL_ANNIVERSARY_ON - 6)
    ExchangeRate.where(date: ..(HAWL_ANNIVERSARY_ON - 6)).update_all(updated_at: Time.current)
    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)

    assert_equal 0, ZakahYear.count
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset] p", text: /On 01\.10\.2025, your net wealth was \$100\.00/
    assert_select "[data-zakah-history]", count: 0
  end

  test "an account never asked about holds the year back until the accounts form is saved" do
    enable_zakah_for_walk
    seed_confirmed_year(HAWL_TODAY)
    answer_other_accounts
    savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                              accountable: Depository.new, status: "active")
    create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)

    assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) { get zakah_path }

    assert_select "[data-zakah-year=due]", text: /#{I18n.t("zakah.history.not_recorded")}/
    assert_select "[data-zakah-year=due] p", text: "$500.00"

    patch zakah_accounts_path, params: { accounts: { savings.id => { included: "1" } } }
    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { get zakah_path }
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    get zakah_path

    assert_equal Money.new(625, "USD"), ZakahYear.sole.due
    assert_select "[data-zakah-year=due] p", text: "$625.00"
    assert_select "[data-zakah-record-account]", text: /Checking Account\s*\$20,000\.00/
    assert_select "[data-zakah-record-account]", text: /New savings\s*\$5,000\.00/
  end

  test "a year with nothing due is listed without an amount, and no later year is recorded" do
    enable_zakah_for_walk(Date.new(2026, 6, 25))
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400, Date.new(2026, 6, 20) => 1000)
    seed_metal_quotes(HAWL_START_ON - 1, Date.new(2026, 6, 25))
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    answer_other_accounts

    get zakah_path
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    get zakah_path

    assert_equal [ %w[2026-06-16 nothing_due] ], listed_years
    assert_select "[data-zakah-year=nothing_due]" do
      assert_select "span", text: I18n.t("zakah.history.status.nothing_due")
      assert_select "p.tabular-nums", count: 0
      assert_select "button", count: 0
    end
    assert_select "[data-zakah-summary=start_found] form[action=?] input[name='zakah_setting[hawl_start_on]'][value='2026-06-20']",
                  zakah_hawl_path

    2.times do
      assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) { get zakah_path }
    end
    assert_equal 1, ZakahYear.count
  end

  test "a visit queues the recording once while it is queued, and a prefetch queues it too" do
    enable_zakah_for_walk
    seed_confirmed_year(HAWL_TODAY)
    answer_other_accounts
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)

    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) do
      get zakah_path, headers: { "X-Sec-Purpose" => "prefetch" }
    end
    assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) do
      get zakah_path
    end
  end

  test "a price gap shows a lower bound and no proposal" do
    enable_zakah_for_walk
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)
    seed_checking_balances(@user, HAWL_TODAY - 10 => 400, HAWL_TODAY - 9 => 1000)
    seed_metal_quotes(HAWL_TODAY - 10, HAWL_TODAY, step: 1, metals: { "XAU" => 100 })
    [ HAWL_TODAY - 9, HAWL_TODAY - 2 ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl]" do
      assert_select "[data-zakah-hawl=since_at_least]", text: "Above nisab since at least 15.06.2026."
      assert_select "li p", text: "Your wealth could not be compared with nisab on 14.06.2026."
      assert_select "[data-zakah-hawl=found], [data-zakah-hawl=anniversary]", count: 0
      assert_select "form[action=?]", zakah_hawl_path, count: 0
    end
    assert_select "[data-zakah-step=nisab] li p", text: "Silver price unavailable for this date."
    assert_select "[data-zakah-summary=incomplete]" do
      assert_select "[data-zakah-headline]", text: "Your wealth could not be compared with nisab on 14.06.2026."
      assert_select "[data-zakah-more]", text: "1 more to review"
    end
  end

  test "reaching the recent window edge shows the history limit" do
    enable_zakah_for_walk
    first = HAWL_TODAY - 1.year
    seed_checking_balances(@user, first - 1 => 1000)
    seed_metal_quotes(first, HAWL_TODAY)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl]" do
      assert_select "[data-zakah-hawl=since_at_least]", text: "Above nisab since at least 17.06.2025."
      assert_select "li p", text: "The history checked starts on 17.06.2025."
      assert_select "[data-zakah-hawl=found], [data-zakah-hawl=anniversary]", count: 0
      assert_select "form[action=?]", zakah_hawl_path, count: 0
    end
    assert_select "[data-zakah-summary=incomplete] [data-zakah-headline]", text: "The history checked starts on 17.06.2025."
  end

  test "a valued low today describes the current hawl without an amount" do
    enable_zakah_for_walk
    seed_checking_balances(@user, HAWL_TODAY - 2 => 1000, HAWL_TODAY => 594)
    seed_metal_quotes(HAWL_TODAY - 2, HAWL_TODAY)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=below_today]",
                  text: "Your wealth is below nisab today. There is no current hawl start date."
    assert_select "[data-zakah-step=hawl] form[action=?]", zakah_hawl_path, count: 0
    assert_select "[data-zakah-summary=below_nisab] [data-zakah-headline]", text: "$1.00 below nisab"
    assert_select "[data-zakah-summary=below_nisab] [data-zakah-text]", text: "Your hawl starts the day your net zakatable wealth reaches $595.00."
    assert_select "[data-zakah-summary] [data-zakah-valued-on]", count: 0
  end

  test "a saved start keeps resetting until the user confirms the proven restart" do
    start = HAWL_START_ON
    today = start + 5
    enable_zakah_for_walk(today)
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today)
    answer_other_accounts
    setting = @user.create_zakah_setting!
    assert setting.confirm_hawl_start(start)
    saved = setting.attributes.slice("hawl_start_on", "hawl_confirmed_at", "updated_at")

    2.times do
      get zakah_path

      assert_response :success
      assert_reset_and_restart
      assert_equal saved, setting.reload.attributes.slice("hawl_start_on", "hawl_confirmed_at", "updated_at")
    end

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: start.iso8601 } }
    follow_redirect!

    assert_reset_and_restart

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: (start + 3).iso8601 } }
    follow_redirect!

    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset]", count: 0
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=start] p", text: "29.06.2025"
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-text]", text: /\AYour hawl ends on 19\.06\.2026 /
  end

  test "a reset still shows a lower bound when the restart crosses a quote gap" do
    start = HAWL_START_ON
    today = start + 9
    enable_zakah_for_walk(today)
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)
    seed_checking_balances(@user, start - 1 => 400, start => 1000, start + 2 => 400, start + 3 => 1200)
    seed_metal_quotes(start - 1, today, step: 1, metals: { "XAU" => 100 })
    [ start - 1, start, start + 7 ].each { |date| seed_metal_quotes(date, metals: { "XAG" => 1 }) }
    answer_other_accounts
    assert @user.create_zakah_setting!.confirm_hawl_start(start)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset] p", text: /On 28\.06\.2025, your net wealth was/
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=since_at_least]", text: "Above nisab since at least 03.07.2025."
    assert_select "[data-zakah-step=hawl] form[action=?]", zakah_hawl_path, count: 0
    assert_select "[data-zakah-step=nisab] li p", text: "Silver price unavailable for this date."
    assert_select "[data-zakah-summary=reset]" do
      assert_select "[data-zakah-reset-facts]", text: /The day it reached nisab again can't be found\. Above nisab since at least 03\.07\.2025\.\s*\z/
      assert_select "[data-zakah-actions] a[href=?][data-turbo-frame=modal]", edit_zakah_hawl_path, text: "Confirm your hawl start date"
      assert_select "[data-zakah-actions] form", count: 0
    end
  end

  test "a reset with a valued low today gives the current-hawl below result" do
    start = HAWL_START_ON
    today = start + 2
    enable_zakah_for_walk(today)
    seed_checking_balances(@user, start - 1 => 400, start => 1000, today => 400)
    seed_metal_quotes(start - 1, today)
    answer_other_accounts
    assert @user.create_zakah_setting!.confirm_hawl_start(start)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset] p", text: /\$400\.00, below the nisab of \$595\.00/
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=below_today]",
                  text: "Your wealth is below nisab today. There is no current hawl start date."
    assert_select "[data-zakah-summary=reset] [data-zakah-reset-facts]",
                  text: /28\.06\.2025.*\$400\.00, nisab \$595\.00.*A new hawl starts when your wealth reaches nisab again\.\s*\z/m
    assert_select "[data-zakah-summary=reset] [data-zakah-actions]", count: 0
  end

  test "a saved year is listed with its pay button while the next hawl starts at its anniversary" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    today = Date.new(2026, 6, 17)
    travel_to @user.family.resolved_time_zone.local(2026, 6, 17, 12)
    seed_confirmed_year(today)
    @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD")
    ExchangeRate.create!(from_currency: "AUD", to_currency: "USD", date: HAWL_ANNIVERSARY_ON, rate: 0.66)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset]", count: 0
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=start] p", text: "06-16-2026"
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-text]", text: /\AYour hawl ends on 06-06-2027 /
    assert_select "[data-zakah-history]" do
      assert_select "[data-zakah-year=due]", count: 1
      assert_select "[data-zakah-year=due] p", text: "Due 06-16-2026 (1 Muharram 1448 AH)"
      assert_select "[data-zakah-year=due] p", text: "$500.00"
      assert_select "[data-zakah-year=due] a", text: I18n.t("zakah.history.mark_paid")
    end
  end

  test "a pending hawl values today and says when the hawl completes" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    today = Date.new(2026, 6, 15)
    travel_to @user.family.resolved_time_zone.local(2026, 6, 15, 12)
    seed_confirmed_year(today)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=reset]", count: 0
    assert_select "[data-zakah-step=total]", text: /\$10,000\.00/
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-headline]", text: "1 day left"
    assert_select "[data-zakah-summary=hawl_running] [data-zakah-text]", text: /\AYour hawl ends on 06-16-2026 /
    assert_select "[data-zakah-valued-on]", text: "Valued on 06-15-2026", count: 1
  end

  test "a completed hawl before the recent window still uses historical valuation" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    travel_to @user.family.resolved_time_zone.local(2028, 6, 17, 12)
    sign_in @user
    seed_confirmed_year(Date.new(2026, 6, 17))

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-summary=year_due] [data-zakah-headline]", text: "$500.00"
    assert_select "[data-zakah-text]", text: /\ADue since 06-16-2026 \(1 Muharram 1448 AH\)\./
    assert_select "[data-zakah-summary-net]", text: "$20,000.00"
    assert_select "[data-zakah-summary=year_due] p", text: I18n.t("zakah.summary.first_year_only"), count: 1
  end

  test "step 5 links to the asset gap when the start date is before an account's history" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    start_on = Date.current - 100
    @user.create_zakah_setting!.confirm_hawl_start(start_on)
    account = accounts(:depository)
    ZakahAccountSetting.create!(user: @user, account: account, included: true)
    create_balance(account: account, date: start_on + 30, balance: 1000)

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-hawl=history] li", text: /#{Regexp.escape(account.name)}/
    assert_select "[data-zakah-step=assets] li p", text: /#{Regexp.escape(account.name)}: its balance history starts on/
    assert_select "[data-zakah-inherited-gaps=hawl] a[href='#zakah-step-assets']"
    assert_select "[data-zakah-hawl=enter_yourself]"
  end

  test "step 5 links to the asset gap for an account with no balance rows" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    @user.create_zakah_setting!.confirm_hawl_start(Date.current - 1)
    account = accounts(:depository)
    ZakahAccountSetting.create!(user: @user, account: account, included: true)

    carry_forward_queries = 0
    count_carry_forward = ->(*, payload) do
      carry_forward_queries += 1 if payload[:sql].match?(/JOIN LATERAL .*ORDER BY "balances"\."date" DESC/m)
    end
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(count_carry_forward, "sql.active_record") { get zakah_path }
    end

    assert_response :success
    assert_equal 1, carry_forward_queries
    assert_select "[data-zakah-hawl=history]", count: 0
    assert_select "[data-zakah-step=assets] li p", text: I18n.t("zakah.gaps.no_balance_history", account: account.name)
    assert_select "[data-zakah-inherited-gaps=hawl] a[href='#zakah-step-assets']"
    assert_select "[data-zakah-hawl=enter_yourself]", text: I18n.t("zakah.hawl.history.enter_yourself")
  end

  test "starting the hawl on the valuation date only calculates net wealth once" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    today = Date.current
    @user.create_zakah_setting!.confirm_hawl_start(today)
    Zakah::NetWealth.any_instance.expects(:on).never
    Zakah::Nisab.any_instance.expects(:on).never

    get zakah_path

    assert_response :success
  end

  test "reading the page creates no zakah setting" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    assert_no_difference("ZakahSetting.count") { get zakah_path }

    assert_response :success
  end

  test "opening the page after an anniversary writes no zakah row" do
    enable_zakah_for_walk
    seed_confirmed_year(HAWL_TODAY)

    assert_no_changes -> { zakah_rows } do
      get zakah_path
    end

    assert_response :success
  end

  test "opening the page with no zakah rows at all writes none" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    assert_no_changes -> { zakah_rows } do
      get zakah_path
    end

    assert_response :success
  end

  test "the nav has no Zakah entry without preview access" do
    set_preferences("preview_features_enabled" => false, "zakah_enabled" => true)

    get root_path

    assert_response :success
    assert_select "a[href=?]", zakah_path, count: 0
  end

  test "the nav has no Zakah entry until zakah is turned on" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => false)

    get root_path

    assert_response :success
    assert_select "a[href=?]", zakah_path, count: 0
  end

  test "the nav shows Zakah under Portfolio, and after Plan in the phone's bottom bar, with the preview dot" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    get root_path

    assert_response :success
    desktop = css_select("nav > ul > li > a").map { |link| link["href"] }
    assert_includes desktop.each_cons(2).to_a, [ portfolio_path, zakah_path ]
    assert_select "nav > ul > li > a[href=?]", zakah_path do
      assert_select "p", text: I18n.t("layouts.application.nav.zakah")
      assert_select "span[role=img][title=?]", I18n.t("shared.preview")
    end
    mobile = css_select("nav[data-viewport-target=bottomNav] a").map { |link| link["href"] }
    assert_includes mobile.each_cons(2).to_a, [ plan_path, zakah_path ]
  end

  private
    def assert_debts_form_links(count)
      get zakah_path

      assert_select "[data-zakah-step=debts]", count: 1
      assert_select "[data-zakah-step=debts] a[href=?]", edit_zakah_debts_path, count: count
    end

    def assert_debt_selection_link
      assert_select "[data-zakah-step=debts] p", text: "Tick your debts in your accounts to include them in the estimate." do
        assert_select "a.text-link[href=?][data-turbo-frame=modal]", edit_zakah_accounts_path, text: "your accounts"
      end
    end

    def set_preferences(prefs)
      @user.update!(preferences: (@user.preferences || {}).merge(prefs))
    end

    def assert_reset_and_restart
      assert_select "[data-zakah-step=hawl]" do
        assert_select "[data-zakah-hawl=reset] p", text: /Your start date of 26\.06\.2025 no longer counts/
        assert_select "[data-zakah-hawl=found] p", text: "29.06.2025"
        assert_select "form[action=?]", zakah_hawl_path, count: 0
        assert_select "[data-zakah-hawl=start]", count: 0
      end
      assert_select "[data-zakah-summary=reset]" do
        assert_select "[data-zakah-reset-facts] [data-zakah-stat]", text: /\AReached nisab again\s+29\.06\.2025\s+.+ AH\z/
        assert_select "form[action=?] input[name='zakah_setting[hawl_start_on]'][value='2025-06-29']", zakah_hawl_path
      end
    end

    def enable_zakah_for_walk(today = HAWL_TODAY)
      set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
      @user.family.update!(date_format: "%d.%m.%Y")
      travel_to_family_day(@user, today)
      sign_in @user
    end

    def zakah_rows
      [ ZakahYear, ZakahSetting, ZakahAccountSetting ].map { |model| model.order(:id).map(&:attributes) }
    end

    # Every visible account but Checking Account answered in the accounts form.
    def answer_other_accounts
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: false)
      end
    end

    # Each listed year's anniversary and status, top to bottom.
    def listed_years
      css_select("[data-zakah-history] [data-zakah-year]").map { |year| [ year["data-zakah-anniversary"], year["data-zakah-year"] ] }
    end

    def seed_confirmed_year(through)
      seed_anniversary_example(@user, through: through)
      assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    end

    # Example A read on today, with prices through the given day, dates shown as the spec writes them.
    def enable_example_a(today, through: today)
      enable_zakah_for_walk(today)
      @user.family.update!(date_format: "%Y-%m-%d")
      seed_confirmed_year(through)
      answer_other_accounts
    end

    # Example J: 10,000 from the confirmed start, 200 from 2025-10-01, and
    # 10,000 again from 2025-10-31 unless it stays at 200, read on 2025-12-01.
    def enable_example_j(return_to_nisab: true)
      today = Date.new(2025, 12, 1)
      enable_zakah_for_walk(today)
      @user.family.update!(date_format: "%Y-%m-%d")
      balances = { HAWL_START_ON - 1 => 400, HAWL_START_ON => 10_000, Date.new(2025, 10, 1) => 200 }
      balances[Date.new(2025, 10, 31)] = 10_000 if return_to_nisab
      seed_checking_balances(@user, balances)
      seed_metal_quotes(HAWL_START_ON - 7.months, today)
      answer_other_accounts
      assert @user.create_zakah_setting!.confirm_hawl_start(HAWL_START_ON)
    end

    # "New savings", never asked about: nothing before the start, then the given balances.
    def add_new_savings(balances = {})
      savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 0, currency: "USD",
                                accountable: Depository.new, status: "active")
      { HAWL_START_ON - 1 => 0, **balances }.each { |date, balance| create_balance(account: savings, date: date, balance: balance) }
      savings
    end

    # Opens the page on the given day of the family's time zone.
    def visit_on(day)
      travel_to_family_day(@user, day)
      sign_in @user
      get zakah_path
    end

    # The anniversaries of the unpaid years listed under the card, top to bottom.
    def other_years = css_select("[data-zakah-other-year]").map { |line| line["data-zakah-other-year"] }

    # Each line under the card links to the id of its own year's row, which has Mark as paid.
    def assert_history_rows_for_other_years
      css_select("[data-zakah-other-year]").each do |line|
        day = line["data-zakah-other-year"]
        assert_select "[data-zakah-history] li#{line.at_css("a")["href"]}[data-zakah-anniversary='#{day}']", count: 1 do
          assert_select "a[href=?][data-turbo-frame=modal]", new_zakah_year_payment_path(day), text: "Mark as paid"
        end
      end
    end
end
