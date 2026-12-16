require "test_helper"

class Zakah::NetWealth::MissingRatesTest < ActiveSupport::TestCase
  include LedgerTestingHelper
  include EntriesTestHelper

  TICKER = "ZKGUARD"
  PRICE = 200

  setup do
    travel_to Date.new(2026, 6, 20)
    ExchangeRate.stubs(:provider).returns(nil)
    Security.stubs(:provider).returns(nil)
  end

  test "no date when sync drops none of the entries it reads" do
    cases = {
      "a USD entry" => [ true, ->(account) { entry(account, 3, currency: "USD") } ],
      "a EUR entry within the lookback" => [ true, ->(account) { entry(account, 3) } ],
      "a EUR entry five days after the rate" => [ true, ->(account) { entry(account, 6) } ],
      "a EUR entry with its own rate" => [ true, ->(account) { entry(account, 14, entryable: Transaction.new(exchange_rate: 1.1)) } ],
      "a EUR entry with a tiny rate of its own" => [ true, ->(account) { entry(account, 14, entryable: Transaction.new(exchange_rate: 0.00006)) } ],
      "a pending EUR entry" => [ false, ->(account) { entry(account, 14, entryable: Transaction.new(extra: { "simplefin" => { "pending" => true } })) } ],
      "a future EUR entry" => [ false, ->(account) { entry(account, 25) } ]
    }

    cases.each do |name, (read, build)|
      account = depository
      created = build.call(account)
      cache = Balance::SyncCache.new(account)

      assert_equal (read ? [ created.id ] : []), cache.entries.map(&:id), "the entries Sure reads: #{name}"
      assert_same_drops account, dropped: 0, date: nil, name: name, cache: cache
    end
  end

  test "no date when a split entry's parts convert though its own rate is zero" do
    account = depository
    parent = entry(account, 3)
    parent.entryable.update_column(:extra, { "exchange_rate" => 0 })
    parent.split!([ { name: "Part 1", amount: 60 }, { name: "Part 2", amount: 40 } ])

    assert_equal [ 44, 66 ], Balance::SyncCache.new(account).entries.map(&:amount).sort
    assert_same_drops account, dropped: 0, date: nil, name: "split parts"
  end

  test "the earliest entry sync drops gives the date" do
    late = depository
    entry(late, 7)
    assert_same_drops late, dropped: 1, date: Date.new(2026, 6, 7), name: "six days after the rate"

    zero_rate = depository
    entry(zero_rate, 3).entryable.update_column(:extra, { "exchange_rate" => 0 })
    assert_same_drops zero_rate, dropped: 1, date: Date.new(2026, 6, 3), name: "its own rate is zero"

    mixed = depository
    entry(mixed, 10, entryable: Transaction.new(extra: { "simplefin" => { "pending" => true } }))
    entry(mixed, 14)
    entry(mixed, 16)
    entry(mixed, 12, currency: "USD")
    assert_same_drops mixed, dropped: 2, date: Date.new(2026, 6, 14), name: "pending, EUR and USD"
  end

  test "a trade's price in another currency gives a date exactly when sync can't convert it" do
    unconverted = brokerage(trade_currency: "EUR", trade_rate: 1.1)
    assert_equal 0, Balance::SyncCache.new(unconverted).unconvertible_entry_count
    assert_same_price unconverted, on: Date.new(2026, 6, 10), price: 200, date: Date.new(2026, 6, 10)

    converted = brokerage(trade_currency: "EUR", trade_rate: 1.1, rate_on: Date.new(2026, 6, 8))
    assert_same_price converted, on: Date.new(2026, 6, 10), price: 220, date: nil
  end

  test "a security's price in another currency gives a date exactly when sync can't convert it" do
    unconverted = brokerage(price_on: Date.new(2026, 6, 12))
    assert_same_price unconverted, on: Date.new(2026, 6, 12), price: 200, date: Date.new(2026, 6, 12)

    converted = brokerage(price_on: Date.new(2026, 6, 12), rate_on: Date.new(2026, 6, 11))
    assert_same_price converted, on: Date.new(2026, 6, 12), price: 220, date: nil

    before_history = brokerage(price_on: Date.new(2026, 5, 20))
    assert_equal Date.new(2026, 6, 1), before_history.balances.minimum(:date), "the sync wrote the account's history"
    assert_same_price before_history, on: Date.new(2026, 5, 20), price: nil, date: nil
  end

  test "units at no price take an earlier price in another currency, and no rate on their day gives that day" do
    account = brokerage(trade_price: 0, price_on: Date.new(2026, 5, 20))
    assert_same_price account, on: Date.new(2026, 6, 10), price: 200, date: Date.new(2026, 6, 10)
  end

  test "units at no price take a later price in another currency, and no rate on their day gives that day" do
    account = brokerage(trade_price: 0, price_on: Date.new(2026, 6, 12))
    assert_same_price account, on: Date.new(2026, 6, 10), price: 200, date: Date.new(2026, 6, 10)
  end

  test "units at no price give no date when a rate is stored for their day" do
    account = brokerage(trade_price: 0, price_on: Date.new(2026, 5, 20), rate_on: [ Date.new(2026, 6, 5), Date.new(2026, 6, 10) ])
    assert_same_price account, on: Date.new(2026, 6, 10), price: 220, date: nil
  end

  test "a price stored for a trade's day outranks the trade's own, which then gives no date" do
    foreign = brokerage(trade_currency: "EUR", trade_rate: 1.1, price_on: Date.new(2026, 6, 10), price_currency: "USD")
    assert_equal [ PRICE, nil ], sure_and_zakah(foreign, on: Date.new(2026, 6, 10))

    no_price = brokerage(trade_price: 0, price_on: Date.new(2026, 5, 20))
    Security::Price.create!(security: Security.find_by!(ticker: TICKER), date: Date.new(2026, 6, 10), price: 210, currency: "USD")
    assert_same_price no_price, on: Date.new(2026, 6, 10), price: 210, date: nil

    foreign_price = brokerage(trade_currency: "EUR", trade_rate: 1.1, price_on: Date.new(2026, 6, 10))
    assert_same_price foreign_price, on: Date.new(2026, 6, 10), price: 200, date: Date.new(2026, 6, 10)
  end

  private
    # A USD depository with a EUR rate of 1.1 stored on 1 June alone, for
    # rule 1's guard (ADR-0013).
    def depository
      create_account_with_ledger(
        account: { type: Depository, currency: "USD" },
        exchange_rates: [ { date: Date.new(2026, 6, 1), from: "EUR", to: "USD", rate: 1.1 } ]
      )
    end

    def entry(account, day, currency: "EUR", **attributes)
      create_transaction(account: account, date: Date.new(2026, 6, day), currency: currency, amount: 100, **attributes)
    end

    # A synced USD investment account with an opening anchor of 10,000 on
    # 1 June and a purchase of 3 units at 200 on the 10th. price_on stores a
    # price of 200 for the security, in EUR by default, and rate_on a EUR rate
    # of 1.1 on each of its dates. For rule 2's guard (ADR-0013).
    def brokerage(trade_currency: "USD", trade_price: PRICE, trade_rate: nil, price_on: nil, price_currency: "EUR", rate_on: [])
      account = create_account_with_ledger(
        account: { type: Investment, currency: "USD" },
        entries: [ { type: "opening_anchor", date: Date.new(2026, 6, 1), balance: 10_000 } ],
        exchange_rates: Array(rate_on).map { |date| { date: date, from: "EUR", to: "USD", rate: 1.1 } }
      )
      security = Security.find_or_create_by!(ticker: TICKER) { |new_security| new_security.name = "Zakah guard fund" }
      Security::Price.create!(security: security, date: price_on, price: PRICE, currency: price_currency) if price_on
      trade = create_trade(security, account: account, qty: 3, date: Date.new(2026, 6, 10), price: trade_price, currency: trade_currency)
      trade.entryable.update!(exchange_rate: trade_rate) if trade_rate
      Sync.create!(syncable: account).perform
      account
    end

    # Rule 2's guard (ADR-0013): Sure's price for the day is the stored
    # number unconverted exactly when zakah gives a date, and both are the
    # ones given.
    def assert_same_price(account, on:, price:, date:)
      sure, zakah = sure_and_zakah(account, on: on)

      assert_equal sure == PRICE, zakah.present?, "Sure's price is #{sure.inspect}, zakah's date is #{zakah.inspect}"
      assert_equal [ price, date ], [ sure, zakah ]
    end

    # Sure's price for the day, and the date zakah gives.
    def sure_and_zakah(account, on:)
      security = Security.find_by!(ticker: TICKER)
      [ Holding::PortfolioCache.new(account).get_price(security.id, on)&.price,
        Zakah::NetWealth::MissingRates.since([ account ], through: Date.current)[account.id] ]
    end

    # Rule 1's guard (ADR-0013): zakah gives a date exactly when Sure's
    # cache dropped an entry, and the count and the date are the ones given.
    # cache: the account's Balance::SyncCache, when the test reads it too.
    def assert_same_drops(account, dropped:, date:, name: nil, cache: Balance::SyncCache.new(account))
      sure = cache.unconvertible_entry_count
      zakah = Zakah::NetWealth::MissingRates.since([ account ], through: Date.current)[account.id]

      assert_equal sure.positive?, zakah.present?, "Sure dropped #{sure}, zakah's date is #{zakah.inspect}: #{name}"
      assert_equal [ dropped, date ], [ sure, zakah ], name
    end
end
