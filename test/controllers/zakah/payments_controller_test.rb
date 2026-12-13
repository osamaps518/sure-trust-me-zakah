require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::PaymentsControllerTest < ActionDispatch::IntegrationTest
  include ZakahWalkTestHelper

  setup do
    Balance.delete_all
    @user = users(:family_admin)
    @user.update!(preferences: (@user.preferences || {}).merge("preview_features_enabled" => true, "zakah_enabled" => true))
    travel_to_family_day(@user, HAWL_TODAY)
    sign_in @user
    ensure_tailwind_build
  end

  test "marking a saved year paid on the family's today, then undoing, keeps the hawl dates" do
    @user.family.update!(date_format: "%d.%m.%Y")
    seed_anniversary_example(@user)
    setting = @user.create_zakah_setting!
    assert setting.confirm_hawl_start(HAWL_START_ON)
    confirmed_at = setting.reload.hawl_confirmed_at
    Zakah::PriceHistory.any_instance.stubs(:import_if_missing).returns(Zakah::PriceHistory::Status.new)
    year = @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD")

    get zakah_path

    assert_response :success
    assert_select "[data-zakah-anniversary='2026-06-16'][data-zakah-year=due]", text: /\$500\.00/
    assert_select "[data-zakah-anniversary='2026-06-16'] span", text: I18n.t("zakah.history.status.due")

    post zakah_year_payment_path("2026-06-16")
    assert_redirected_to zakah_path
    assert_equal HAWL_TODAY, year.reload.paid_on

    get zakah_path
    assert_select "[data-zakah-anniversary='2026-06-16'][data-zakah-year=paid] span", text: "Paid on 17.06.2026"

    delete zakah_year_payment_path("2026-06-16")
    assert_redirected_to zakah_path
    assert_not year.reload.paid?
    assert_equal HAWL_START_ON, setting.reload.hawl_start_on
    assert_equal confirmed_at, setting.hawl_confirmed_at
    assert_equal HAWL_ANNIVERSARY_ON, Zakah::Hawl.new(@user).saved_start_on
  end

  test "a year with no known amount can't be marked paid" do
    year = @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "unknown")

    post zakah_year_payment_path(HAWL_ANNIVERSARY_ON.iso8601)

    assert_redirected_to zakah_path
    assert_equal I18n.t("zakah.payments.create.unknown_amount"), flash[:alert]
    assert_not year.reload.paid?
  end

  test "another user's year is not found" do
    year = users(:family_member).zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD")

    post zakah_year_payment_path(HAWL_ANNIVERSARY_ON.iso8601)
    assert_response :not_found

    delete zakah_year_payment_path(HAWL_ANNIVERSARY_ON.iso8601)
    assert_response :not_found
    assert_not year.reload.paid?
  end

  test "a year is named by its anniversary, and one with no row is not found yet" do
    year = @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD")

    post zakah_year_payment_path(year.id)
    assert_response :not_found

    post zakah_year_payment_path(Date.new(2027, 6, 6).iso8601)
    assert_response :not_found
    assert_not year.reload.paid?
  end
end
