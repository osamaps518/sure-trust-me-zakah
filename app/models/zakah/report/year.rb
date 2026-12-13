# A completed hawl year as the report lists it: a recorded row, or the oldest
# completed year with no row yet, worked out on the read (provisional). A
# provisional year has no record; a row saved before the record existed has
# an empty one (docs/design-zakah/completed-years.md).
#
# outcome is :due, :nothing_due or :unknown; due is Money, or nil unless due;
# record is the row's record Hash, nil when provisional; currency is the one
# the record's amounts are in.
Zakah::Report::Year = Data.define(:anniversary_on, :start_on, :outcome, :due, :paid_on, :record, :currency, :provisional) do
  def self.recorded(row)
    new(anniversary_on: row.anniversary_on, start_on: row.start_on, outcome: row.outcome.to_sym, due: row.due,
        paid_on: row.paid_on, record: row.record, currency: row.currency, provisional: false)
  end

  def provisional? = provisional

  def paid? = paid_on.present?

  # :paid, or the outcome, for the history's pill.
  def status = paid? ? :paid : outcome

  # An amount of the record, a decimal string, as Money; nil for nil.
  def money(amount) = (Money.new(amount.to_d, currency) if amount)

  # The days after the start, through the anniversary, that couldn't be
  # checked, and all of them; nil without a record.
  def unchecked_days = record&.dig("days", "unchecked")

  def total_days = record&.dig("days", "total")
end
