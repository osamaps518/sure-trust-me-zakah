require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

# The examples are Batch 1's and Batch 3's (docs/specs-zakah/journey.md): A,
# one year due 500.00; B, two years; C, nothing due; Q, a forgotten account;
# R, a drop found later; S, nothing due after all; T, a late history; V, a EUR
# account; Y, an account that adds nothing.
class Zakah::RecalculationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include ZakahWalkTestHelper

  SECOND_ANNIVERSARY_ON = Date.new(2027, 6, 6)

  setup do
    Balance.delete_all
    @user = users(:family_admin)
    @user.update!(preferences: (@user.preferences || {}).merge("preview_features_enabled" => true, "zakah_enabled" => true))
    @user.family.update!(date_format: "%Y-%m-%d")
    accounts(:crypto).update_columns(status: "disabled")
    @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
      ZakahAccountSetting.create!(user: @user, account: account, included: false)
    end
    ensure_tailwind_build
  end

  test "example Q: a forgotten account ticked, previewed, then saved" do
    savings = seed_example_q

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_response :success
    assert_dialog "Recalculate with your answers today"
    assert_dialog_says "Nothing changes."
    assert_select "dialog[data-ds--dialog-reload-on-close-value=true]", count: 1

    patch zakah_accounts_path, params: { accounts: { savings.account_id => { included: "1" } } }
    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated $625.00", "2027-06-06 Recorded $750.00 Updated $875.00"
    assert_select "dialog[data-ds--dialog-reload-on-close-value=true]", count: 0
    assert_dialog "Review changes", says: "Your current answers would change 2 unpaid years.", submit: "Save changes"
    assert_select "dialog table thead th[scope=col]" do |headers|
      assert_equal %w[Year Recorded Updated], headers.map { |header| header.text.squish }
    end
    assert_select "[data-zakah-recalculation-line] th[scope=row]", text: "2026-06-16"
    assert_equal %w[$500.00 $625.00 $750.00 $875.00],
                 css_select("[data-zakah-recalculation-line] .privacy-sensitive").map { |amount| amount.text.strip }
    assert_select "[data-zakah-paid-unchanged]", count: 0
    digest = shown_digest
    get new_zakah_year_recalculation_path("2027-06-06")
    assert_lines "2027-06-06 Recorded $750.00 Updated $875.00"
    assert_dialog "Review changes", says: "Your current answers would change 1 unpaid year.", submit: "Save changes"
    assert_equal [ "$750.00", "$500.00" ], history_amounts

    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }

    assert_redirected_to zakah_path
    assert_equal "Recalculated years saved.", flash[:notice]
    get zakah_path
    assert_equal [ "$875.00", "$625.00" ], history_amounts
    assert_select "[data-zakah-history] [data-zakah-year=due]", count: 2
    assert_select "[data-zakah-anniversary='2026-06-16']" do
      assert_select "[data-zakah-record-account]", text: /Checking Account\s*\$20,000\.00/
      assert_select "[data-zakah-record-account]", text: /New savings\s*\$5,000\.00/
      assert_select "[data-zakah-unchecked-days]", text: "197 of 355 days couldn't be checked."
    end
  end

  test "example R: a drop found later removes the year once saved, and the page shows the reset" do
    seed_example_a(recorded: true)
    seed_example_r_drop

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated Removed because the hawl broke on 2025-10-01"
    digest = shown_digest
    get zakah_path
    assert_equal [ "$500.00" ], history_amounts
    assert_select "[data-zakah-year=due]", count: 1

    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }

    assert_redirected_to zakah_path
    assert_equal 0, ZakahYear.count
    get zakah_path
    assert_select "[data-zakah-history] [data-zakah-year]", count: 0
    assert_select "[data-zakah-summary=reset] [data-zakah-reset-facts]", text: /Fell below nisab\s+2025-10-01.*Reached nisab again\s+2025-10-31/m
  end

  test "a paid year is never touched, and Recalculate isn't offered on it or before it" do
    savings = seed_example_q
    savings.update!(included: true)
    first, second = @user.zakah_years.order(:anniversary_on).to_a
    post zakah_year_payment_path("2027-06-06"), params: { paid_on: "2027-06-07", expected_due: "750.00" }
    assert_equal Date.new(2027, 6, 7), second.reload.paid_on

    assert_equal [], recalculate_links
    %w[2026-06-16 2027-06-06].each do |anniversary|
      get new_zakah_year_recalculation_path(anniversary)
      assert_response :not_found
    end

    delete zakah_year_payment_path("2027-06-06")
    assert_not second.reload.paid?

    assert_equal %w[2027-06-06 2026-06-16].map { |anniversary| new_zakah_year_recalculation_path(anniversary) }, recalculate_links
    %w[2026-06-16 2027-06-06].each do |anniversary|
      get new_zakah_year_recalculation_path(anniversary)
      assert_response :success
    end

    first.mark_paid(on: HAWL_TODAY)
    kept = first.reload.attributes

    get new_zakah_year_recalculation_path("2027-06-06")

    assert_lines "2027-06-06 Recorded $750.00 Updated $875.00"
    assert_select "[data-zakah-paid-unchanged]", text: "Paid years will stay unchanged."

    post zakah_year_recalculation_path("2027-06-06"), params: { preview_digest: shown_digest }

    assert_equal Money.new(875, "USD"), second.reload.due
    assert_equal kept, first.reload.attributes
  end

  test "a change while the dialog was open saves nothing and shows the new results" do
    savings = seed_example_q
    patch zakah_accounts_path, params: { accounts: { savings.account_id => { included: "1" } } }
    get new_zakah_year_recalculation_path("2026-06-16")
    assert_lines "2026-06-16 Recorded $500.00 Updated $625.00", "2027-06-06 Recorded $750.00 Updated $875.00"
    digest = shown_digest
    patch zakah_accounts_path, params: { accounts: { savings.account_id => { included: "0" } } }

    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }

    assert_response :unprocessable_entity
    assert_select "[role=alert], p", text: /Something changed since you opened this\. Check the new results\./
    assert_dialog_says "Nothing changes."
    get zakah_path
    assert_equal [ "$750.00", "$500.00" ], history_amounts
  end

  test "an account never asked about: the dialog asks for it first and has no Save" do
    seed_example_a(recorded: true)
    savings = seed_account("New savings", { Date.new(2026, 1, 10) => 5000 })

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_never_asked
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: "any" }
    end
    assert_response :unprocessable_entity
    assert_never_asked

    patch zakah_accounts_path, params: { accounts: { savings.id => { included: "1" } } }
    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated $625.00"
  end

  test "example V: while prices import the dialog says so and has no Save" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_a(recorded: true)
    euros = seed_account("Euro savings", { Date.new(2025, 6, 20) => 0, Date.new(2026, 1, 10) => 1000 }, currency: "EUR")
    ZakahAccountSetting.create!(user: @user, account: euros, included: true)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_dialog_says "Prices for these years are still coming in. Try again in a few minutes."

    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: "any" }
    end
    assert_response :unprocessable_entity
    assert_dialog_says "Prices for these years are still coming in. Try again in a few minutes."
  end

  test "example Y: the results stay the same, and saving updates what counted" do
    seed_example_b
    pot = seed_account("Empty pot", { Date.new(2026, 1, 10) => 0 })
    ZakahAccountSetting.create!(user: @user, account: pot, included: true)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_dialog_says "The results stay the same, but what counted for them has changed."
    assert_dialog "Recalculate with your answers today", submit: "Save these results"
    digest = shown_digest

    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }

    assert_redirected_to zakah_path
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert], p", text: /Something changed since you opened this\. Check the new results\./
    assert_dialog_says "Nothing changes."

    get zakah_path
    assert_equal [ "$750.00", "$500.00" ], history_amounts
    assert_select "[data-zakah-anniversary='2026-06-16']" do
      assert_select "[data-zakah-unchecked-days]", text: "197 of 355 days couldn't be checked."
      assert_select "[data-zakah-record-account]", text: /Empty pot\s*\$0\.00/
    end
  end

  test "the lines of a year that breaks, comes out with nothing due, or can't be worked out" do
    seed_example_b
    seed_example_r_drop

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated Removed because the hawl broke on 2025-10-01",
                 "2027-06-06 Recorded $750.00 Updated Removed because the hawl broke on 2025-10-01"
  end

  test "example S: a year that now has nothing due, and the year after it removed" do
    seed_example_b(madhab: "hanafi")
    accounts(:depository).balances.find_by!(date: HAWL_ANNIVERSARY_ON).update!(balance: 400, cash_balance: 400,
                                                                               start_cash_balance: 400)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated Nothing due",
                 "2027-06-06 Recorded $750.00 Updated Removed because nothing was due on 2026-06-16"
    assert_dialog "Review changes", says: "Your current answers would change 2 unpaid years.", submit: "Save changes"
  end

  test "example T: a year that now can't be worked out, and the year after it removed" do
    seed_example_b
    late = seed_account("Late savings", { Date.new(2026, 6, 17) => 5000 })
    ZakahAccountSetting.create!(user: @user, account: late, included: true)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated Not worked out yet",
                 "2027-06-06 Recorded $750.00 Updated Removed because 2026-06-16 can't be worked out yet"
  end

  test "a year that stays the same keeps its line beside one that changes, and isn't counted" do
    seed_example_b
    savings = seed_account("New savings", { Date.new(2025, 6, 1) => 0, Date.new(2026, 7, 1) => 5000 })
    ZakahAccountSetting.create!(user: @user, account: savings, included: true)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded $500.00 Updated $500.00", "2027-06-06 Recorded $750.00 Updated $875.00"
    assert_dialog "Review changes", says: "Your current answers would change 1 unpaid year.", submit: "Save changes"
  end

  test "a year Recalculate isn't offered on, or a date that isn't one, is not found" do
    seed_example_a
    users(:family_member).zakah_years.create!(anniversary_on: Date.new(2025, 6, 26), outcome: "due", due_amount: 500,
                                              currency: "USD")

    [ "2026-06-16", "2026-06-15", "abc", "2025-06-26" ].each do |anniversary|
      get new_zakah_year_recalculation_path(anniversary)
      assert_response :not_found
      post zakah_year_recalculation_path(anniversary), params: { preview_digest: "any" }
      assert_response :not_found
    end
    assert_equal 1, ZakahYear.count
  end

  test "a year paid, or with a paid year after it, is not found, and nothing is saved" do
    savings = seed_example_q
    savings.update!(included: true)
    get new_zakah_year_recalculation_path("2026-06-16")
    digest = shown_digest
    @user.zakah_years.find_by!(anniversary_on: SECOND_ANNIVERSARY_ON).mark_paid(on: Date.new(2027, 6, 7))

    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :due_amount, :record, :updated_at) } do
      post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }
      assert_response :not_found
      post zakah_year_recalculation_path("2027-06-06"), params: { preview_digest: digest }
      assert_response :not_found
    end
  end

  test "example R saved from one tab: the second tab's save is not found" do
    seed_example_a(recorded: true)
    seed_example_r_drop
    get new_zakah_year_recalculation_path("2026-06-16")
    digest = shown_digest

    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }
    assert_redirected_to zakah_path
    post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: digest }
    assert_response :not_found
  end

  test "with zakah turned off the recalculation routes go to the dashboard" do
    seed_example_a(recorded: true)
    @user.update!(preferences: @user.preferences.merge("zakah_enabled" => false))

    get new_zakah_year_recalculation_path("2026-06-16")
    assert_redirected_to root_path
    assert_no_changes -> { ZakahYear.order(:id).pluck(:id, :updated_at) } do
      post zakah_year_recalculation_path("2026-06-16"), params: { preview_digest: "any" }
    end
    assert_redirected_to root_path
  end

  test "example C on its anniversary, wealth back at nisab that day: the year comes out due" do
    travel_and_sign_in(HAWL_ANNIVERSARY_ON)
    seed_checking_balances(@user, HAWL_START_ON - 1 => 400, HAWL_START_ON => 1000, HAWL_START_ON + 3 => 1200,
                                  HAWL_ANNIVERSARY_ON => 400)
    seed_metal_quotes(HAWL_START_ON - 1, HAWL_ANNIVERSARY_ON)
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, madhab: "hanafi")
    Zakah::YearRecorder.new(@user).record_pending
    accounts(:depository).balances.find_by!(date: HAWL_ANNIVERSARY_ON).update!(balance: 1000, cash_balance: 1000,
                                                                               start_cash_balance: 1000)

    get new_zakah_year_recalculation_path("2026-06-16")

    assert_lines "2026-06-16 Recorded Nothing due Updated $25.00"
  end

  private
    # Signs in on that day, so the session hasn't expired by then.
    def travel_and_sign_in(day)
      travel_to_family_day(@user, day)
      sign_in @user
    end

    # Example A with its start confirmed, read on today, recorded if asked.
    def seed_example_a(today = HAWL_TODAY, recorded: false)
      travel_and_sign_in(today)
      seed_anniversary_example(@user, through: today)
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
      Zakah::YearRecorder.new(@user).record_pending if recorded
    end

    # Example B, both years recorded on 2027-06-07, with the zakah settings
    # given.
    def seed_example_b(**setting)
      travel_and_sign_in(Date.new(2027, 6, 7))
      seed_anniversary_example(@user, through: Date.new(2027, 6, 7))
      ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current, **setting)
      Zakah::YearRecorder.new(@user).record_pending
    end

    # Example Q: Example B recorded, with New savings answered and unticked.
    # Returns New savings' answer.
    def seed_example_q
      seed_example_b
      savings = seed_account("New savings", { Date.new(2026, 1, 10) => 5000 })
      ZakahAccountSetting.create!(user: @user, account: savings, included: false)
    end

    # Example R's drop, found later: Checking Account at 100 from 2025-10-01
    # to 2025-10-30.
    def seed_example_r_drop
      create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
      create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    end

    def seed_account(name, balances, currency: "USD")
      account = Account.create!(family: @user.family, owner: @user, name: name, balance: balances.values.last,
                                currency: currency, accountable: Depository.new, status: "active")
      balances.each { |date, balance| create_balance(account: account, date: date, balance: balance) }
      account
    end

    # The digest the dialog carries to Save.
    def shown_digest = css_select("input[type=hidden][name=preview_digest]").sole["value"]

    # The amounts the history lists, newest first.
    def history_amounts
      get zakah_path unless css_select("[data-zakah-history]").any?
      css_select("[data-zakah-history] [data-zakah-year] p.tabular-nums").map { |amount| amount.text.strip }
    end

    # The hrefs of the history's Recalculate links, newest year first.
    def recalculate_links
      get zakah_path
      css_select("[data-zakah-history] a").select { |link| link.text.strip == "Recalculate" }.map { |link| link["href"] }
    end

    def assert_lines(*lines)
      assert_equal lines, css_select("[data-zakah-recalculation-line]").map { |line| line.text.squish }
    end

    # The dialog's title, the sentence under it, and its Save button's words.
    def assert_dialog(title, says: nil, submit: nil)
      assert_select "dialog[id^=zakah-recalculation] header h2", text: title
      assert_equal [ says ].compact, css_select("dialog[id^=zakah-recalculation] header p").map { |sentence| sentence.text.squish }
      assert_equal [ submit ].compact, css_select("dialog form[action*=recalculation] button[type=submit]").map { |button| button.text.squish }
    end

    # The dialog's one message, in place of the lines and with no Save.
    def assert_dialog_says(message)
      assert_select "[data-zakah-recalculation-message]", text: message
      assert_select "[data-zakah-recalculation-line]", count: 0
      assert_select "[data-zakah-paid-unchanged]", count: 0
      assert_select "dialog form[action*=recalculation] button[type=submit]", count: 0 unless message.start_with?("The results stay the same")
    end

    def assert_never_asked
      assert_dialog_says "Choose for these accounts first: New savings."
      assert_select "a[href=?]", edit_zakah_accounts_path, text: "Review accounts"
    end
end
