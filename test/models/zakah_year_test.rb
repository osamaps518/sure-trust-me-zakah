require "test_helper"

class ZakahYearTest < ActiveSupport::TestCase
  setup do
    @user = users(:family_admin)
    @user.family.update!(timezone: "America/New_York")
  end

  test "the database refuses an outcome or amount that disagree" do
    due = year(outcome: "due", due_amount: 500, currency: "USD")
    unknown = year(outcome: "unknown", anniversary_on: Date.new(2027, 6, 6))
    nothing_due = year(outcome: "nothing_due", anniversary_on: Date.new(2028, 5, 25))

    assert_refused { due.update_columns(outcome: "paid") }
    assert_refused { due.update_columns(due_amount: nil) }
    assert_refused { unknown.update_columns(due_amount: 100, currency: "USD") }
    assert_refused { nothing_due.update_columns(paid_on: Date.new(2028, 5, 26)) }
  end

  test "a due year is paid on a date no later than the family's today, once" do
    travel_to Time.utc(2026, 6, 18, 2)
    year = year(outcome: "due", due_amount: 500, currency: "USD")

    assert_not year.mark_paid(on: Date.new(2026, 6, 18))
    assert_nil year.reload.paid_on
    assert_equal :due, year.status

    assert year.mark_paid(on: Date.new(2026, 6, 17))
    year.mark_paid(on: Date.new(2026, 6, 10))
    assert_equal Date.new(2026, 6, 17), year.reload.paid_on
    assert year.paid?
    assert_equal :paid, year.status
  end

  test "a year with no amount due can't be paid" do
    unknown = year(outcome: "unknown")
    nothing_due = year(outcome: "nothing_due", anniversary_on: Date.new(2027, 6, 6))

    [ unknown, nothing_due ].each do |year|
      assert_not year.mark_paid(on: Date.new(2026, 6, 16))
      assert_nil year.reload.paid_on
    end
    assert_equal :unknown, unknown.status
    assert_equal :nothing_due, nothing_due.status
  end

  test "undoing a payment clears the date paid and nothing else" do
    year = year(outcome: "due", due_amount: 500, currency: "USD", start_on: Date.new(2025, 6, 26),
                paid_on: Date.new(2026, 6, 17), record: { "gaps" => [] })

    year.undo_payment

    year.reload
    assert_nil year.paid_on
    assert_not year.paid?
    assert_equal [ "due", Money.new(500, "USD"), Date.new(2025, 6, 26), { "gaps" => [] } ],
                 [ year.outcome, year.due, year.start_on, year.record ]
  end

  test "the amount due keeps its currency when the family's changes" do
    year = year(outcome: "due", due_amount: 500, currency: "USD")

    @user.family.update!(currency: "EUR")

    assert_equal Money.new(500, "USD"), year.reload.due
  end

  private
    def year(outcome:, anniversary_on: Date.new(2026, 6, 16), **attributes)
      @user.zakah_years.create!(anniversary_on: anniversary_on, outcome: outcome, **attributes)
    end

    def assert_refused(&block)
      assert_raises(ActiveRecord::StatementInvalid) { ZakahYear.transaction(requires_new: true, &block) }
    end
end
