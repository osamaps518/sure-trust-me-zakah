require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

# The examples are Batch 1's and Batch 3's (docs/specs-zakah/journey.md): A,
# one year due 500.00; B, two years; D, an account never asked about; G, a
# start older than the history; R, a drop found later; U, a corrected start.
class Zakah::HawlControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include ZakahWalkTestHelper

  setup do
    @user = users(:family_admin)
    sign_in @user
    ensure_tailwind_build
  end

  test "edit and update redirect users without preview access" do
    set_preferences("preview_features_enabled" => false, "zakah_enabled" => true)

    get edit_zakah_hawl_path
    assert_redirected_to root_path
    assert_equal I18n.t("preview.not_enabled"), flash[:alert]

    patch zakah_hawl_path
    assert_redirected_to root_path
    assert_equal I18n.t("preview.not_enabled"), flash[:alert]
  end

  test "edit and update redirect preview users who have not turned zakah on" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => false)

    get edit_zakah_hawl_path
    assert_redirected_to root_path
    assert_equal I18n.t("zakah.not_enabled"), flash[:alert]

    patch zakah_hawl_path
    assert_redirected_to root_path
    assert_equal I18n.t("zakah.not_enabled"), flash[:alert]
  end

  test "edit in a modal frame leaves the frame for users without preview access" do
    set_preferences("preview_features_enabled" => false, "zakah_enabled" => true)

    get edit_zakah_hawl_path, headers: { "Turbo-Frame" => "modal" }

    assert_leaves_frame I18n.t("preview.not_enabled")
  end

  test "edit in a modal frame leaves the frame for users who have not turned zakah on" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => false)

    get edit_zakah_hawl_path, headers: { "Turbo-Frame" => "modal" }

    assert_leaves_frame I18n.t("zakah.not_enabled")
  end

  test "edit opens the form in the modal" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    get edit_zakah_hawl_path, headers: { "Turbo-Frame" => "modal" }

    assert_response :success
    assert_select "turbo-frame#modal", count: 1
    assert_select "turbo-frame#modal dialog form[action=?][data-turbo-frame=_top]", zakah_hawl_path
    assert_select "turbo-frame#modal form input[name=_method][value=patch]"
    assert_select "turbo-frame#modal input[type=date][aria-describedby=zakah_setting_hawl_start_on_help_text]"
    assert_select "turbo-frame#modal p#zakah_setting_hawl_start_on_help_text", text: I18n.t("zakah.hawl.edit.hint")
  end

  test "a direct visit to edit has one modal frame" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    get edit_zakah_hawl_path

    assert_response :success
    assert_select "#modal", count: 1
    assert_select "dialog form[action=?]", zakah_hawl_path
  end

  test "edit shows the saved date in a date field" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    ZakahSetting.create!(user: @user, hawl_start_on: Date.new(2025, 6, 26), hawl_confirmed_at: 1.day.ago)

    get edit_zakah_hawl_path, headers: { "Turbo-Frame" => "modal" }

    assert_select "form input[type=date][name=?][value=?]", "zakah_setting[hawl_start_on]", "2025-06-26"
  end

  test "update saves the date and confirms it, creating the setting once" do
    travel_and_sign_in(Date.new(2026, 6, 1))
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    assert_difference("ZakahSetting.count", 1) do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" } }
    end

    assert_redirected_to zakah_path
    assert_equal I18n.t("zakah.hawl.update.saved"), flash[:notice]
    setting = @user.reload.zakah_setting
    assert_equal Date.new(2025, 6, 26), setting.hawl_start_on
    assert_in_delta Time.current, setting.hawl_confirmed_at, 1.minute

    assert_no_difference("ZakahSetting.count") do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-07-01" } }
    end
    assert_equal Date.new(2025, 7, 1), setting.reload.hawl_start_on
  end

  test "update changes only its own columns, on the current user's setting" do
    travel_and_sign_in(Date.new(2026, 6, 1))
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    setting = ZakahSetting.create!(user: @user)
    other = ZakahSetting.create!(user: users(:family_member), hawl_start_on: Date.new(2024, 1, 1))
    row = ZakahAccountSetting.create!(user: @user, account: accounts(:depository), included: false)

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26", madhab: "other",
                                                      user_id: users(:family_member).id },
                                     zakah_account_setting: { included: true } }

    assert_redirected_to zakah_path
    assert_equal Date.new(2025, 6, 26), setting.reload.hawl_start_on
    assert_equal "maliki", setting.madhab
    assert_equal @user, setting.user
    assert_equal Date.new(2024, 1, 1), other.reload.hawl_start_on
    assert_nil other.hawl_confirmed_at
    assert_equal false, row.reload.included
  end

  test "an empty date clears the date and its confirmation" do
    travel_and_sign_in(Date.new(2026, 6, 1))
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    setting = ZakahSetting.create!(user: @user, hawl_start_on: Date.new(2025, 6, 26), hawl_confirmed_at: 1.day.ago)

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "" } }

    assert_redirected_to zakah_path
    assert_equal "Hawl start date removed.", flash[:notice]
    setting.reload
    assert_nil setting.hawl_start_on
    assert_nil setting.hawl_confirmed_at
  end

  test "a malformed date re-renders the form and preserves the saved date and confirmation" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    start_on = Date.current - 1
    confirmed_at = 1.day.ago.change(usec: 0)
    setting = ZakahSetting.create!(user: @user, hawl_start_on: start_on, hawl_confirmed_at: confirmed_at)

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-13-45" } }

    assert_response :unprocessable_entity
    error = I18n.t("activerecord.errors.models.zakah_setting.attributes.hawl_start_on.invalid")
    assert_select "dialog form[action=?]", zakah_hawl_path do
      assert_select "p", text: /#{Regexp.escape(error)}/
    end
    assert_equal start_on, setting.reload.hawl_start_on
    assert_equal confirmed_at, setting.hawl_confirmed_at
  end

  test "omitting the date returns a bad request and preserves the saved date and confirmation" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
    start_on = Date.current - 1
    confirmed_at = 1.day.ago.change(usec: 0)
    setting = ZakahSetting.create!(user: @user, hawl_start_on: start_on, hawl_confirmed_at: confirmed_at)

    patch zakah_hawl_path, params: { zakah_setting: { madhab: "maliki" } }

    assert_response :bad_request
    assert_equal start_on, setting.reload.hawl_start_on
    assert_equal confirmed_at, setting.hawl_confirmed_at
  end

  test "a future date is refused and the form shows why" do
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: (Date.current + 1).iso8601 } }

    assert_response :unprocessable_entity
    assert_select "dialog form[action=?]", zakah_hawl_path
    assert_select "[role=alert], .text-destructive, dialog", text: /#{Regexp.escape(I18n.t("activerecord.errors.models.zakah_setting.attributes.hawl_start_on.in_future"))}/
    assert_nil @user.reload.zakah_setting&.hawl_start_on
  end

  test "the form asks what a date means when its year has ended, a year is recorded, or one has ended under the start" do
    seed_example_a(Date.new(2026, 6, 15), confirm: false)

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" } }

    assert_redirected_to zakah_path
    assert_equal "Hawl start date saved.", flash[:notice]
    assert_equal HAWL_START_ON, @user.zakah_setting.reload.hawl_start_on

    @user.zakah_setting.update!(hawl_start_on: nil, hawl_confirmed_at: nil)
    travel_and_sign_in(HAWL_ANNIVERSARY_ON)
    assert_asks "2025-06-26"

    @user.zakah_setting.update!(hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
    travel_and_sign_in(HAWL_TODAY)
    assert_asks "2026-06-17"

    Zakah::YearRecorder.new(@user).record_pending
    travel_and_sign_in(Date.new(2026, 6, 25))
    assert_asks "2026-06-20"
  end

  test "example G as a new user: a truthful old date, already paid, starts at its latest anniversary" do
    seed_example_g(confirm: false)
    ZakahSetting.where(user: @user).delete_all
    @user.reload

    assert_asks "2022-06-01"
    assert_not ZakahSetting.exists?(user: @user)
    assert_select "[data-zakah-meaning=already_paid]",
                  text: /Your zakah year starts on 2026-04-19, its latest anniversary\. Nothing earlier is recorded\./
    assert_select "[data-zakah-meaning=correct]", text: /See which years change before anything is saved\./
    assert_select "[data-zakah-meaning=new_hawl]", text: /Your recorded years stay as they are\./

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2022-06-01" }, meaning: "already_paid" }

    assert_redirected_to zakah_path
    assert_equal "Your zakah year starts on 2026-04-19.", flash[:notice]
    setting = @user.reload.zakah_setting
    assert_equal [ Date.new(2026, 4, 19), Time.current ], [ setting.hawl_start_on, setting.hawl_confirmed_at ]

    assert_no_enqueued_jobs(only: Zakah::RecordYearsJob) { get zakah_path }
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2027-04-09\s/
    assert_select "[data-zakah-history] [data-zakah-year]", count: 0
  end

  test "example G recorded: already paid gets off the unknown year, and the next year is recorded after it" do
    seed_example_g
    Zakah::YearRecorder.new(@user).record_pending
    get zakah_path
    reason_line = "[data-zakah-history] [data-zakah-year=unknown][data-zakah-anniversary='2023-05-22'] [data-zakah-year-reason-line]"
    assert_select reason_line, text: /Fixed this\?\s+Recalculate/

    get css_select("#{reason_line} a").sole["href"]
    assert_select "[data-zakah-recalculation-message]", text: "Nothing changes."
    assert_select "button[type=submit]", text: "Save these results", count: 0

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2022-06-01" }, meaning: "already_paid" }

    assert_equal Date.new(2026, 4, 19), @user.zakah_setting.reload.hawl_start_on
    get zakah_path
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2027-04-09\s/
    assert_equal [ %w[2023-05-22 unknown] ], listed_years

    seed_metal_quotes(HAWL_TODAY + 1, Date.new(2027, 4, 10))
    travel_and_sign_in(Date.new(2027, 4, 10))
    get zakah_path

    assert_equal [ %w[2027-04-09 due], %w[2023-05-22 unknown] ], listed_years
    assert_select "[data-zakah-year][data-zakah-anniversary='2027-04-09']", text: /\$250\.00.*Not recorded yet/m

    perform_enqueued_jobs(only: Zakah::RecordYearsJob)
    get zakah_path

    assert_select "[data-zakah-year][data-zakah-anniversary='2027-04-09']" do
      assert_select "p.tabular-nums", text: "$250.00"
      assert_select "*", text: "Not recorded yet", count: 0
      assert_select "a[href=?]", new_zakah_year_payment_path("2027-04-09"), text: "Mark as paid"
    end
  end

  test "example U: correcting the date shows its preview, saves with its digest, and a paid year in the way refuses it" do
    seed_example_b
    @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON).mark_paid(on: Date.current)

    assert_no_changes -> { saved_state } do
      correct("2025-07-10")
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert], dialog", text: /The year due 2026-06-16 is marked as paid\. Undo that payment before you correct the date\./

    @user.zakah_years.find_by!(anniversary_on: HAWL_ANNIVERSARY_ON).undo_payment
    assert_no_changes -> { saved_state } do
      correct("2025-07-10")
    end

    assert_response :unprocessable_entity
    assert_lines "2026-06-16 Recorded $500.00 Updated Removed because your zakah years now count from 2025-07-10",
                 "2026-06-30 Recorded No record Updated $750.00 Added",
                 "2027-06-06 Recorded $750.00 Updated Removed because your zakah years now count from 2025-07-10"
    assert_select "dialog h2", text: "Your hawl"
    assert_select "[data-zakah-paid-unchanged]", count: 0
    assert_select "input[type=radio][name=meaning][value=correct][checked]"
    assert_select "button[type=submit]", text: "Save these results"

    correct("2025-07-10", digest: shown_digest)

    assert_redirected_to zakah_path
    assert_equal "Hawl start date corrected.", flash[:notice]
    get zakah_path
    assert_equal [ %w[2026-06-30 due] ], listed_years
    assert_select "[data-zakah-year] p.tabular-nums", text: "$750.00"
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2027-06-20\s/
  end

  test "a correction whose preview is out of date saves nothing and shows the new one" do
    seed_example_a(recorded: true)

    correct("2025-07-10", digest: "out of date")

    assert_response :unprocessable_entity
    assert_select "[role=alert], dialog", text: /Something changed since you opened this\. Check the new results\./
    assert_lines "2026-06-16 Recorded $500.00 Updated Removed because your zakah years now count from 2025-07-10"
    assert_equal HAWL_START_ON, @user.zakah_setting.reload.hawl_start_on
    assert_equal [ HAWL_ANNIVERSARY_ON ], @user.zakah_years.pluck(:anniversary_on)
  end

  test "example A: a new hawl records the year that ended first; example D waits for the account never asked about" do
    seed_example_a
    savings = Account.create!(family: @user.family, owner: @user, name: "New savings", balance: 5000, currency: "USD",
                              accountable: Depository.new, status: "active")
    create_balance(account: savings, date: Date.new(2026, 1, 10), balance: 5000)

    assert_no_changes -> { saved_state } do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2026-06-17" }, meaning: "new_hawl" }
    end
    assert_response :unprocessable_entity
    assert_select "dialog [data-zakah-wait]", text: "Choose for these accounts first: New savings. Your date hasn't changed."
    assert_select "dialog a[href=?]", edit_zakah_accounts_path, text: "Review accounts"
    get zakah_path
    assert_select "[data-zakah-year][data-zakah-anniversary='2026-06-16']", text: /Not recorded yet/

    savings.update!(status: "disabled")
    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2026-06-17" }, meaning: "new_hawl" }

    assert_redirected_to zakah_path
    assert_equal "Hawl start date saved.", flash[:notice]
    get zakah_path
    assert_equal [ %w[2026-06-16 due] ], listed_years
    assert_select "[data-zakah-year][data-zakah-anniversary='2026-06-16']" do
      assert_select "p.tabular-nums", text: "$500.00"
      assert_select "*", text: "Not recorded yet", count: 0
      assert_select "[data-zakah-record]"
    end
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2027-06-07\s/
  end

  test "a date on or before the latest recorded anniversary is refused, not ignored" do
    seed_example_a(recorded: true)
    refusal = /Choose a date after 2026-06-16, your latest recorded anniversary, or choose "Correct my original date"\./

    [ %w[2026-03-01 new_hawl], %w[2025-06-01 already_paid] ].each do |date, meaning|
      assert_no_changes -> { saved_state } do
        patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: date }, meaning: meaning }
      end
      assert_response :unprocessable_entity
      assert_select "[role=alert], dialog", text: refusal
    end

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2026-06-17" }, meaning: "new_hawl" }

    assert_redirected_to zakah_path
    assert_equal HAWL_TODAY, @user.zakah_setting.reload.hawl_start_on
    get zakah_path
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2027-06-07\s/
  end

  test "already paid describes a date with no anniversary yet as the start itself" do
    seed_example_a

    assert_asks "2026-06-17"
    assert_select "[data-zakah-meaning=already_paid]", text: /Your zakah year starts on 2026-06-17\. Nothing earlier is recorded\./
  end

  test "while prices import nothing is saved and the form says so" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    seed_example_a
    euros = Account.create!(family: @user.family, owner: @user, name: "Euro savings", balance: 1000, currency: "EUR",
                            accountable: Depository.new, status: "active")
    { Date.new(2025, 6, 20) => 0, Date.new(2026, 1, 10) => 1000 }.each { |date, balance| create_balance(account: euros, date: date, balance: balance) }
    ZakahAccountSetting.create!(user: @user, account: euros, included: true)

    assert_no_changes -> { saved_state } do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2026-06-17" }, meaning: "new_hawl" }
    end

    assert_response :unprocessable_entity
    assert_select "dialog [data-zakah-wait]",
                  text: "Prices for these years are still coming in. Try again in a few minutes. Your date hasn't changed."
  end

  test "Confirm sends new hawl for the date found on a first visit, and saves it with no question" do
    seed_example_a(confirm: false)
    get zakah_path
    assert_select "[data-zakah-summary=start_found] form input[name=meaning][value=new_hawl]"

    patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" }, meaning: "new_hawl" }

    assert_redirected_to zakah_path
    assert_equal HAWL_START_ON, @user.zakah_setting.reload.hawl_start_on
    get zakah_path
    assert_select "[data-zakah-year][data-zakah-anniversary='2026-06-16']", text: /Not recorded yet/
  end

  test "Confirm corrects the date found before an unknown year's anniversary, after its preview" do
    seed_example_a
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 1), balance: 100)
    create_balance(account: accounts(:depository), date: Date.new(2025, 10, 31), balance: 10_000)
    ZakahYear.create!(user: @user, anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: "unknown")
    get zakah_path
    assert_select "[data-zakah-summary=reset] form input[name=meaning][value=correct]"

    assert_no_changes -> { saved_state } do
      correct("2025-10-31")
    end
    assert_lines "2026-06-16 Recorded Not worked out yet Updated Removed because your zakah years now count from 2025-10-31"
    assert_select "button[type=submit]", text: "Save these results"

    correct("2025-10-31", digest: shown_digest)

    assert_redirected_to zakah_path
    get zakah_path
    assert_equal [], listed_years
    assert_select "[data-zakah-step=hawl] [data-zakah-hawl=anniversary]", text: /\AHawl completes on\s+2026-10-20\s/
  end

  test "Confirm on a start cleared with a paid year on record is refused by the paid year" do
    seed_example_a(recorded: true)
    @user.zakah_years.sole.mark_paid(on: Date.current)
    @user.zakah_setting.update!(hawl_start_on: nil, hawl_confirmed_at: nil)
    get zakah_path
    assert_select "[data-zakah-summary] form input[name='zakah_setting[hawl_start_on]'][value='2025-06-26']"
    assert_select "[data-zakah-summary] form input[name=meaning][value=correct]"

    assert_no_changes -> { saved_state } do
      correct("2025-06-26")
    end
    assert_select "[role=alert], dialog", text: /The year due 2026-06-16 is marked as paid\. Undo that payment before you correct the date\./
  end

  test "an empty date once a zakah year has ended removes nothing, and the form has no hint" do
    seed_example_a
    hint = "Leave it empty to remove your date."
    cant = "A zakah year has already ended, so your start date can't be removed. Choose a date."

    [ false, true ].each do |recorded|
      Zakah::YearRecorder.new(@user).record_pending if recorded
      get edit_zakah_hawl_path
      assert_select "p", text: hint, count: 0

      assert_no_changes -> { saved_state } do
        patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "" } }
      end
      assert_response :unprocessable_entity
      assert_select "[role=alert], dialog", text: /#{Regexp.escape(cant)}/
      assert_select "p", text: hint, count: 0
    end
  end

  test "a date with no meaning, or an empty one, is checked again under the lock after another request ends a year" do
    seed_example_a(confirm: false)
    setting = @user.zakah_setting
    create_or_find = ZakahSetting.method(:create_or_find_by!)
    other_request = lambda do |*args, **attributes|
      ZakahSetting.find(setting.id).confirm_hawl_start(HAWL_START_ON) unless setting.reload.hawl_start_on
      create_or_find.call(*args, **attributes)
    end

    [ "2026-06-10", "" ].each do |date|
      setting.update!(hawl_start_on: nil, hawl_confirmed_at: nil)

      ZakahSetting.stub(:create_or_find_by!, other_request) do
        patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: date } }
      end

      assert_response :unprocessable_entity
      if date.present?
        assert_select "fieldset legend", text: "What does this date mean for the zakah years that have already ended?"
      else
        assert_select "[role=alert], dialog", text: /A zakah year has already ended, so your start date can't be removed\./
      end
      assert_equal HAWL_START_ON, setting.reload.hawl_start_on
      assert setting.hawl_confirmed_at
    end
  end

  test "Save these results saves only the correction shown: another answer, or an empty date, shows the form again" do
    seed_example_a
    correct("2025-06-26")
    assert_lines "2026-06-16 Recorded No record Updated $500.00 Added"
    assert_select "input[type=date][name='zakah_setting[hawl_start_on]'][value='2025-06-26'][readonly]"
    assert_select "input[type=radio][name=meaning][disabled]", count: 3
    assert_select "input[type=hidden][name=meaning][value=correct]"

    assert_no_changes -> { saved_state } do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "2025-06-26" }, meaning: "already_paid",
                                       preview_digest: shown_digest }
    end
    assert_response :unprocessable_entity
    assert_select "input[type=radio][name=meaning][value=already_paid][checked]"

    travel_and_sign_in(Date.new(2026, 6, 15))
    correct("2025-06-26")
    digest = shown_digest
    assert_no_changes -> { saved_state } do
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: "" }, meaning: "correct", preview_digest: digest }
    end
    assert_response :unprocessable_entity

    correct("2025-06-26", digest: digest)
    assert_redirected_to zakah_path
    assert_equal "Hawl start date corrected.", flash[:notice]
  end

  test "a correction lists each row it replaces, and says no row changes only when none does" do
    seed_example_a(Date.new(2026, 7, 20))
    travel_and_sign_in(HAWL_TODAY)
    Zakah::YearRecorder.new(@user).record_pending
    travel_and_sign_in(Date.new(2026, 7, 20))

    correct("2025-06-26")

    assert_lines "2026-06-16 Recorded $500.00 Updated $500.00"
    assert_select "[data-zakah-recalculation-message]", count: 0

    correct("2026-06-17")

    assert_lines
    assert_select "[data-zakah-recalculation-message]", text: "No recorded year changes. The start still does."
  end

  private
    # Patches date with no meaning: nothing is saved, and the form shows
    # again with the question, its three answers and the date.
    def assert_asks(date)
      assert_no_changes -> { [ ZakahSetting.where(user: @user).map(&:attributes), ZakahYear.pluck(:id, :updated_at) ] } do
        patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: date } }
      end

      assert_response :unprocessable_entity
      assert_select "dialog form[action=?]", zakah_hawl_path do
        assert_select "input[type=date][name='zakah_setting[hawl_start_on]'][value=?]", date
        assert_select "fieldset legend", text: "What does this date mean for the zakah years that have already ended?"
        assert_equal %w[already_paid correct new_hawl], css_select("input[type=radio][name=meaning]").map { |input| input["value"] }
      end
    end

    # Patches date with "Correct my original date", and the digest given.
    def correct(date, digest: nil)
      patch zakah_hawl_path, params: { zakah_setting: { hawl_start_on: date }, meaning: "correct", preview_digest: digest }.compact
    end

    def saved_state
      [ @user.zakah_setting.reload.attributes, ZakahYear.order(:id).pluck(:id, :updated_at, :paid_on) ]
    end

    def shown_digest = css_select("input[type=hidden][name=preview_digest]").sole["value"]

    def assert_lines(*lines)
      assert_equal lines, css_select("[data-zakah-recalculation-line]").map { |line| line.text.squish }
    end

    # Each listed year's anniversary and status, top to bottom.
    def listed_years
      css_select("[data-zakah-history] [data-zakah-year]").map { |year| [ year["data-zakah-anniversary"], year["data-zakah-year"] ] }
    end

    def travel_and_sign_in(day)
      travel_to_family_day(@user, day)
      sign_in @user
    end

    # Example A's balances, read on today, with its start confirmed if asked,
    # and every other visible account answered.
    def seed_example_a(today = HAWL_TODAY, confirm: true, recorded: false)
      set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
      @user.family.update!(date_format: "%Y-%m-%d")
      Balance.delete_all
      accounts(:crypto).update_columns(status: "disabled")
      @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
        ZakahAccountSetting.create!(user: @user, account: account, included: false)
      end
      travel_and_sign_in(today)
      seed_anniversary_example(@user, through: today)
      ZakahSetting.create!(user: @user, hawl_start_on: (HAWL_START_ON if confirm), hawl_confirmed_at: (Time.current if confirm))
      Zakah::YearRecorder.new(@user).record_pending if recorded
    end

    # Example B, both years recorded on 2027-06-07.
    def seed_example_b
      seed_example_a(Date.new(2027, 6, 7), recorded: true)
    end

    # Example G: Checking Account's history from 2026-03-19, every day of
    # 2022-06-01's year priced, the start 2022-06-01 confirmed if asked, read
    # on 2026-06-17.
    def seed_example_g(confirm: true)
      seed_example_a(confirm: false)
      Balance.delete_all
      create_balance(account: accounts(:depository), date: Date.new(2026, 3, 19), balance: 10_000)
      seed_metal_quotes(Date.new(2022, 5, 27), Date.new(2023, 5, 22))
      @user.zakah_setting.update!(hawl_start_on: Date.new(2022, 6, 1), hawl_confirmed_at: Time.current) if confirm
    end

    def assert_leaves_frame(alert)
      assert_response :success
      assert_select "turbo-frame#modal turbo-stream[action=redirect][target=?]", root_path
      assert_equal alert, flash[:alert]
    end

    def set_preferences(prefs)
      @user.update!(preferences: (@user.preferences || {}).merge(prefs))
    end
end
