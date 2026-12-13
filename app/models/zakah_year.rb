# A completed hawl year of one user: its outcome, the amount due, the start it
# was counted from, the record of what counted, and the date it was paid
# (docs/adr-zakah/ADR-0008, docs/design-zakah/completed-years.md).
# Paying and undoing are the model's only writes. A row saved before the
# record existed has no start and an empty record.
class ZakahYear < ApplicationRecord
  belongs_to :user

  enum :outcome, { due: "due", nothing_due: "nothing_due", unknown: "unknown" }, prefix: true, validate: true

  validates :anniversary_on, presence: true
  validates :currency, presence: true, if: :due_amount

  # The amount due as Money in the currency it was recorded in, or nil.
  def due = (Money.new(due_amount, currency) if due_amount)

  def paid? = paid_on.present?

  # :paid, :due, :nothing_due or :unknown, for the history's pill.
  def status = paid? ? :paid : outcome.to_sym

  # Marks a due year paid on the given date. Returns false, and marks nothing,
  # for a year that isn't due or a date after today in the family's time zone.
  # A paid year keeps its first date.
  def mark_paid(on:)
    return false unless outcome_due?
    return false if on > user.family.resolved_time_zone.today

    paid? || update(paid_on: on)
  end

  def undo_payment = update(paid_on: nil)
end
