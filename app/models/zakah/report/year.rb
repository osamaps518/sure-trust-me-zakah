# A completed hawl year as the report lists it: a recorded row, or the oldest
# completed year with no row yet, worked out on the read (provisional). A
# provisional year has no record; a row saved before the record existed has
# an empty one (docs/design-zakah/completed-years.md).
#
# outcome is :due, :nothing_due or :unknown; due is Money, or nil unless due;
# record is the row's record Hash, nil when provisional; currency is the one
# the record's amounts are in; created_at is when the row was written, nil
# when provisional; headline is whether the year is in its headline time;
# recalculable is whether Recalculate is offered on it.
Zakah::Report::Year = Data.define(:anniversary_on, :start_on, :outcome, :due, :paid_on, :record, :currency, :provisional,
                                  :created_at, :headline, :recalculable) do
  def initialize(created_at: nil, headline: false, recalculable: false, **) = super

  # headline: whether the row is in its headline time; recalculable: whether
  # Recalculate is offered on it. The reader works both out (Zakah::Report).
  def self.recorded(row, headline: false, recalculable: false)
    new(anniversary_on: row.anniversary_on, start_on: row.start_on, outcome: row.outcome.to_sym, due: row.due,
        paid_on: row.paid_on, record: row.record, currency: row.currency, provisional: false,
        created_at: row.created_at, headline: headline, recalculable: recalculable)
  end

  def provisional? = provisional

  # In its headline time: provisional, or written less than 28 days ago
  # (Zakah::Report::HEADLINE_DAYS). Whether it leads also needs it due and unpaid
  # (Zakah::Report#headline_year).
  def headline? = headline

  def paid? = paid_on.present?

  # Whether Recalculate is offered on it: a recorded year, unpaid, with no
  # paid year after it (docs/design-zakah/completed-years.md).
  def recalculable? = recalculable

  # The madhab's name, the number of accounts counted and the names of the
  # accounts left out, as its record holds them; nil without a record.
  def madhab_name
    rules = record&.dig("rules") or return

    Zakah::Report.madhab_name(rules["madhab"], rules["name"])
  end

  def counted_accounts_count = record&.dig("accounts")&.size

  def left_out_accounts = record&.dig("left_out")

  # :paid, or the outcome, for the history's pill.
  def status = paid? ? :paid : outcome

  # An amount of the record, a decimal string, as Money; nil for nil.
  def money(amount) = (Money.new(amount.to_d, currency) if amount)

  # The days after the start, through the anniversary, that couldn't be
  # checked, and all of them; nil without a record.
  def unchecked_days = record&.dig("days", "unchecked")

  def total_days = record&.dig("days", "total")
end
