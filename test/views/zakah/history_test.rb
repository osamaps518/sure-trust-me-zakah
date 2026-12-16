require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::HistoryViewTest < ActionView::TestCase
  include ZakahWalkTestHelper

  helper ZakahHelper

  setup do
    @user = users(:family_admin)
    travel_to_family_day(@user, HAWL_TODAY)
    Current.stubs(:family).returns(families(:dylan_family))
    families(:dylan_family).stubs(:date_format).returns("%d.%m.%Y")
  end

  test "each status has its pill, and only a due year its amount and Mark as paid" do
    render_history(recorded("due", due_amount: 500), recorded("nothing_due", on: Date.new(2025, 6, 26)),
                   recorded("unknown", on: Date.new(2024, 7, 7)))

    assert_select "[data-zakah-year=due]" do
      assert_select "p", text: "$500.00"
      assert_select "span", text: "Due"
      assert_select "a[href=?][data-turbo-frame=modal]", new_zakah_year_payment_path("2026-06-16"), text: "Mark as paid"
    end
    assert_select "[data-zakah-year=nothing_due]" do
      assert_select "span", text: "Nothing due"
      assert_select "p.tabular-nums", count: 0
      assert_select "a, button", count: 0
    end
    assert_select "[data-zakah-year=unknown]" do
      assert_select "span", text: "Not worked out yet"
      assert_select "a, button", count: 0
      assert_select "[data-zakah-year-reason]", count: 0
    end
    assert_select "span", text: "Not recorded yet", count: 0
  end

  test "a due year's amount is on the line of its date, after it" do
    render_history(recorded("due", due_amount: 500))

    assert_select "[data-zakah-year=due] div.flex.flex-wrap > p + p.font-medium.text-primary.tabular-nums.privacy-sensitive" do |amounts|
      assert_equal [ "$500.00" ], amounts.map(&:text)
      assert_equal "Due 16.06.2026 (1 Muharram 1448 AH) $500.00", amounts.first.parent.text.squish
    end
  end

  test "a provisional year says it is not recorded yet, with its button and no record line" do
    year = Zakah::Report::Year.new(anniversary_on: HAWL_ANNIVERSARY_ON, start_on: HAWL_START_ON, outcome: :due,
                                   due: Money.new(500, "USD"), paid_on: nil, record: nil, currency: "USD", provisional: true)

    render_history(year)

    assert_select "[data-zakah-year=due]" do
      assert_select "span", text: "Not recorded yet"
      assert_select "a", text: "Mark as paid"
      assert_select "a", text: "Recalculate", count: 0
      assert_select "[data-zakah-record], [data-zakah-no-record], [data-zakah-unchecked-days]", count: 0
    end
  end

  test "a recorded year shows what counted, and an account's line stays after it is deleted" do
    seed_anniversary_example(@user)
    @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
      ZakahAccountSetting.create!(user: @user, account: account, included: false)
    end
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
    Zakah::YearRecorder.new(@user).record_pending
    accounts(:depository).destroy!

    render_history(*Zakah::Report.new(@user).years)

    assert_select "details[data-zakah-record]" do
      assert_select "summary", text: "What counted"
      assert_select "div", text: /Madhab\s*Maliki/
      assert_select "div", text: /Nisab\s*\$595\.00/
      assert_select "div", text: /Net zakatable wealth\s*\$20,000\.00/
      assert_select "[data-zakah-record-account]", text: /Checking Account\s*\$20,000\.00/
    end
    assert_select "[data-zakah-unchecked-days], [data-zakah-no-record]", count: 0
  end

  test "what counted shows the whole record: the left out and unanswered accounts, the debts and the nisab's metal" do
    record = full_record.deep_merge("figures" => { "zakatable_total" => "26000.00", "debt_deducted" => "4000.00",
                                                   "surplus_used" => "2000.00" },
                                    "left_out" => [ "Coins", "Old wallet" ], "never_asked" => [ "New savings" ])

    render_history(recorded("due", due_amount: 500, record: record))

    assert_select "details[data-zakah-record] dl" do
      assert_select "[data-zakah-record-row]" do |rows|
        assert_equal [ "Madhab Maliki", "Nisab $595.00", "Nisab set by Silver, $1.25 per gram", "Total zakatable wealth $26,000.00",
                       "Debts deducted −$4,000.00", "Surplus set against debts $2,000.00", "Net zakatable wealth $20,000.00",
                       "Left out Coins and Old wallet", "Not answered yet New savings" ],
                     rows.map { |row| row.text.squish }
      end
      %w[nisab metal total debt_deducted surplus_used net].each do |row|
        assert_select "[data-zakah-record-row=#{row}] dd.tabular-nums.privacy-sensitive", count: 1
      end
    end
  end

  test "what counted has an id of its own in each year with a record, and a year without one has none" do
    render_history(recorded("due", due_amount: 500, record: full_record), recorded("due", on: Date.new(2025, 6, 26), due_amount: 250))

    assert_select "#zakah-year-2026-06-16 details#zakah-record-2026-06-16[data-zakah-record] summary", text: "What counted"
    assert_select "[id^=zakah-record-]", count: 1
  end

  test "what counted leaves out the debt lines when no debt was deducted, and empty account lists" do
    render_history(recorded("due", due_amount: 500, record: full_record))

    assert_select "details[data-zakah-record]" do
      assert_select "[data-zakah-record-row=total]", text: /\$20,000\.00/
      assert_select "[data-zakah-record-row=debt_deducted], [data-zakah-record-row=surplus_used]", count: 0
      assert_select "[data-zakah-record-row=left_out], [data-zakah-record-row=never_asked]", count: 0
    end
  end

  test "a record from before this round shows what it has and none of the lines it lacks" do
    team_record = { "rules" => { "madhab" => "maliki" }, "nisab" => { "threshold" => "595.00" },
                    "figures" => { "net" => "20000.00" }, "accounts" => [ { "name" => "Checking Account", "value" => "20000.00" } ] }

    render_history(recorded("due", due_amount: 500, record: team_record))

    assert_select "details[data-zakah-record]" do
      assert_select "[data-zakah-record-row]" do |rows|
        assert_equal [ "Madhab Maliki", "Nisab $595.00", "Net zakatable wealth $20,000.00" ], rows.map { |row| row.text.squish }
      end
      assert_select "[data-zakah-record-account]", count: 1
    end
  end

  test "a record without its metal's price keeps the nisab and leaves out the price line" do
    record = full_record.tap { |r| r["nisab"].delete("silver_per_gram") }

    render_history(recorded("due", due_amount: 500, record: record))

    assert_select "details[data-zakah-record]" do
      assert_select "[data-zakah-record-row=nisab]", text: /\$595\.00/
      assert_select "[data-zakah-record-row=metal]", count: 0
    end
  end

  test "an empty record says there is none, and unchecked days are counted" do
    late_history = { "days" => { "total" => 355, "unchecked" => 265 }, "rules" => { "madhab" => "maliki" },
                     "nisab" => { "threshold" => "595.00" }, "figures" => { "net" => "20000.00" }, "accounts" => [] }

    render_history(recorded("due", due_amount: 500, record: late_history),
                   recorded("due", on: Date.new(2025, 6, 26), due_amount: 250))

    assert_select "[data-zakah-anniversary='2026-06-16'] [data-zakah-unchecked-days]",
                  text: "265 of 355 days couldn't be checked."
    assert_select "[data-zakah-anniversary='2025-06-26'] [data-zakah-no-record]",
                  text: "No record of what counted for this year."
    assert_select "[data-zakah-unchecked-days]", count: 1
  end

  test "a paid year says when it was paid, and Undo asks first" do
    render_history(recorded("due", due_amount: 500, paid_on: Date.new(2026, 6, 17)))

    assert_select "[data-zakah-year=paid]" do
      assert_select "span", text: "Paid on 17.06.2026"
      assert_select "a", text: "Mark as paid", count: 0
      assert_select "form[action=?] button[data-turbo-confirm]", zakah_year_payment_path("2026-06-16"), text: "Undo" do |buttons|
        confirm = JSON.parse(buttons.first["data-turbo-confirm"])
        assert_equal [ "Undo this payment?", "The year due 16.06.2026 will show as unpaid again.", "Undo payment" ],
                     confirm.values_at("title", "body", "confirmText")
      end
    end
  end

  test "a year saved before this round shows its amount, the date paid and no record" do
    render_history(recorded("due", due_amount: 500, paid_on: Date.new(2026, 6, 16)))

    assert_select "[data-zakah-year=paid]" do
      assert_select "p", text: "$500.00"
      assert_select "span", text: "Paid on 16.06.2026"
      assert_select "[data-zakah-no-record]", text: "No record of what counted for this year."
    end
  end

  test "each year Recalculate is offered on has it, in the modal frame, and no other year has it" do
    @user.zakah_years.create!(anniversary_on: Date.new(2024, 7, 7), outcome: "due", due_amount: 250, currency: "USD",
                              paid_on: Date.new(2024, 7, 8))
    @user.zakah_years.create!(anniversary_on: Date.new(2025, 6, 26), outcome: "nothing_due", currency: "USD")
    @user.zakah_years.create!(anniversary_on: HAWL_ANNIVERSARY_ON, outcome: "due", due_amount: 500, currency: "USD")

    render_history(*Zakah::Report.new(@user).years)

    [ "2025-06-26", "2026-06-16" ].each do |anniversary|
      assert_select "[data-zakah-anniversary='#{anniversary}'] a[href=?][data-turbo-frame=modal]",
                    new_zakah_year_recalculation_path(anniversary), text: "Recalculate", count: 1
    end
    assert_select "[data-zakah-anniversary='2024-07-07'] a", text: "Recalculate", count: 0
  end

  test "example G: an unknown year's reason, then Fixed this? and Recalculate" do
    @user.zakah_years.create!(anniversary_on: Date.new(2023, 5, 22), start_on: Date.new(2022, 6, 1), outcome: "unknown",
                              currency: "USD", record: unknown_record)

    render_history(*Zakah::Report.new(@user).years)

    assert_select "[data-zakah-anniversary='2023-05-22']" do
      assert_select "[data-zakah-year-reason-line]" do |lines|
        assert_equal "Checking Account: its balance history starts on 19.03.2026, and not from a recorded zero, " \
                     "so the days before are unknown. Fixed this? Recalculate", lines.first.text.squish
      end
      assert_select "[data-zakah-year-reason-line] a[href=?][data-turbo-frame=modal]", new_zakah_year_recalculation_path("2023-05-22"),
                    text: "Recalculate"
      assert_select "a", text: "Recalculate", count: 1
    end
  end

  test "the unchecked days show on a year worked out with nothing due, and not on an unknown year" do
    days = { "days" => { "total" => 355, "unchecked" => 265 } }

    render_history(recorded("nothing_due", record: days), recorded("unknown", on: Date.new(2023, 5, 22), record: unknown_record.merge(days)))

    assert_select "[data-zakah-year=nothing_due] [data-zakah-unchecked-days]", text: "265 of 355 days couldn't be checked."
    assert_select "[data-zakah-year=unknown]" do
      assert_select "[data-zakah-year-reason]", count: 1
      assert_select "[data-zakah-unchecked-days]", count: 0
    end
  end

  test "a completed year that can't be worked out says so alone, not that it isn't recorded yet" do
    seed_anniversary_example(@user)
    @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
      ZakahAccountSetting.create!(user: @user, account: account, included: account.accountable_type == "Crypto")
    end
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
    year = Zakah::Report.new(@user).years.sole
    assert year.provisional?

    render_history(year)

    assert_select "[data-zakah-year=unknown] span", text: "Not worked out yet"
    assert_select "span", text: "Not recorded yet", count: 0
  end

  test "an unknown year with a paid year after it shows its reason alone, and one with no record neither" do
    travel_to_family_day(@user, Date.new(2027, 4, 10))
    @user.zakah_years.create!(anniversary_on: Date.new(2023, 5, 22), start_on: Date.new(2022, 6, 1), outcome: "unknown",
                              currency: "USD", record: unknown_record)
    @user.zakah_years.create!(anniversary_on: HAWL_START_ON, outcome: "unknown", currency: "USD")
    @user.zakah_years.create!(anniversary_on: Date.new(2027, 4, 9), start_on: Date.new(2026, 4, 19), outcome: "due",
                              due_amount: 250, currency: "USD", paid_on: Date.new(2027, 4, 10))

    render_history(*Zakah::Report.new(@user).years)

    assert_select "[data-zakah-anniversary='2023-05-22'] [data-zakah-year-reason-line]" do |lines|
      assert_equal "Checking Account: its balance history starts on 19.03.2026, and not from a recorded zero, " \
                   "so the days before are unknown.", lines.first.text.squish
    end
    assert_select "[data-zakah-anniversary='2025-06-26'] [data-zakah-year-reason]", count: 0
    assert_select "a", text: "Recalculate", count: 0
  end

  private
    def full_record
      { "rules" => { "madhab" => "maliki", "rate" => "0.025" },
        "nisab" => { "threshold" => "595.00", "metal" => "silver", "gold_per_gram" => "100.00", "silver_per_gram" => "1.25" },
        "figures" => { "zakatable_total" => "20000.00", "debt_deducted" => "0.00", "surplus_used" => "0.00", "net" => "20000.00" },
        "accounts" => [], "left_out" => [], "never_asked" => [] }
    end

    def unknown_record
      { "gaps" => [ { "reason" => "before_history", "account" => "Checking Account", "metal" => nil, "on" => "2026-03-19" } ] }
    end

    def recorded(outcome, on: HAWL_ANNIVERSARY_ON, due_amount: nil, record: {}, paid_on: nil)
      row = @user.zakah_years.create!(anniversary_on: on, outcome: outcome, due_amount: due_amount, currency: "USD", record: record,
                                      paid_on: paid_on)
      Zakah::Report::Year.recorded(row)
    end

    def render_history(*years)
      render partial: "zakah/history", locals: { years: years, calendar: Zakah::Calendar.for(:umm_al_qura) }
    end
end
