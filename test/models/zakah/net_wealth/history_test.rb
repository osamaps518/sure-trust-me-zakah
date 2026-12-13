require "test_helper"

class Zakah::NetWealth::HistoryTest < ActiveSupport::TestCase
  include EntriesTestHelper

  setup do
    travel_to Date.new(2026, 6, 20)
    ExchangeRate.stubs(:provider).returns(nil)
    Security.stubs(:provider).returns(nil)
  end

  test "reads the rows in the account's currency, as the chart does" do
    account = depository(currency: "EUR")
    create_valuation(account: account, date: june(10), amount: 1000, currency: "EUR", kind: "opening_anchor")
    create_transaction(account: account, date: june(15), amount: 100, currency: "EUR")
    sync(account)
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: june(10), rate: 1.1)
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: june(15), rate: 1.2)
    account.update!(currency: "USD")
    eur_rows_only = history(account, from: june(16))
    assert_equal [ nil, nil ], [ eur_rows_only.row_on(account, june(16)), eur_rows_only.first_row(account) ],
                 "zakah's row for the 16th and first row, with only EUR rows"
    sync(account)

    assert_equal (10..15).flat_map { |day| [ [ june(day), "EUR" ], [ june(day), "USD" ] ] },
                 account.balances.order(:date, :currency).pluck(:date, :currency)

    days = june(10)..Date.current
    chart = Balance::ChartSeriesBuilder.new(account_ids: [ account.id ], currency: "USD", interval: "1 day",
                                            period: Period.custom(start_date: days.begin, end_date: days.end))
    sure = chart.balance_series.values.to_h { |value| [ value.date, value.value.amount ] }
    zakah = days.to_h { |day| [ day, history(account, from: days.begin).row_on(account, day)&.total ] }

    assert_equal sure, zakah, "the chart's totals, then zakah's"
    assert_equal days.to_h { |day| [ day, day < june(15) ? 1100 : 980 ] }, zakah
  end

  test "a manual account's first row has a start exactly when the calculator started from the opening anchor" do
    expense = ->(account, day) { create_transaction(account: account, date: june(day), amount: 50) }
    deposit = ->(account, day) { create_transaction(account: account, date: june(day), amount: -300) }
    reconciliation = ->(account, day) { create_valuation(account: account, date: june(day), amount: 800) }
    cases = {
      "an opening anchor, then an expense" => [ 1000, expense, 15, { date: june(10), start: 1000, zakah_start: 1000 } ],
      "an opening anchor of zero, then a deposit" => [ 0, deposit, 12, { date: june(10), start: 0, zakah_start: 0 } ],
      "an expense dated before the opening anchor" => [ 1000, expense, 5, { date: june(5), start: 0, zakah_start: nil } ],
      "a reconciliation dated before the opening anchor" => [ 1000, reconciliation, 5, { date: june(5), start: 0, zakah_start: nil } ],
      "no opening anchor" => [ nil, deposit, 12, { date: june(11), start: 0, zakah_start: nil } ]
    }

    cases.each do |name, (anchor_balance, entry, day, expected)|
      account = depository
      create_valuation(account: account, date: june(10), amount: anchor_balance, kind: "opening_anchor") if anchor_balance
      entry.call(account, day)
      sync(account)

      assert_same_start account, **expected, name: name
    end
  end

  test "a linked account's first row starts from the balance worked back from its anchor" do
    account = accounts(:connected)
    create_valuation(account: account, date: Date.current, amount: 500, kind: "current_anchor")
    create_transaction(account: account, date: june(15), amount: 100)
    sync(account)

    sure = account.balances.order(:date).first
    zakah = history(account).first_row(account)

    assert_equal [ june(14), 600, june(14), 600 ], [ sure.date, sure.start_balance, zakah.date, zakah.start_total ]
  end

  private
    def june(day) = Date.new(2026, 6, day)

    def depository(currency: "USD")
      families(:empty).accounts.create!(name: "Guarded", currency: currency, balance: 0, accountable: Depository.new)
    end

    def sync(account)
      Sync.create!(syncable: account).perform
      account.reload
    end

    def history(account, from: june(1))
      Zakah::NetWealth::History.new([ account ], from: from, to: Date.current, currency: "USD", cash_only_ids: Set.new)
    end

    # Rule 5's guard (ADR-0013): Sure's first row starts from the opening
    # anchor's balance exactly when zakah's first row has a start, and the
    # dates and starts are the ones given.
    def assert_same_start(account, date:, start:, zakah_start:, name:)
      sure = account.balances.order(:date).first
      zakah = history(account).first_row(account)
      from_anchor = account.has_opening_anchor? && sure.start_balance == account.opening_anchor_balance

      assert_equal from_anchor, !zakah.start_total.nil?, "Sure's first row starts at #{sure.start_balance}, zakah's at #{zakah.start_total.inspect}: #{name}"
      assert_equal [ date, start, date, zakah_start ], [ sure.date, sure.start_balance, zakah.date, zakah.start_total ], name
    end
end
