require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::ReportTest < ActiveSupport::TestCase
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

    assert_equal [ year ], report.years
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

  private
    def save_due_year(user, anniversary_on, amount)
      user.zakah_years.create!(anniversary_on: anniversary_on, outcome: "due", due_amount: amount, currency: "USD")
    end
end
