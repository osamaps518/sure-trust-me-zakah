# Records the user's own confirmation that they paid a completed year's zakah,
# on the date they paid it. Payment status never changes the hawl dates.
# A year is named by its anniversary (docs/design-zakah/completed-years.md).
class Zakah::PaymentsController < ApplicationController
  include ZakahFeatureGuardable

  before_action :set_year

  def new
    raise ActiveRecord::RecordNotFound unless @year.outcome == :due
  end

  # Records the year first if it has no row (Zakah::YearRecorder), then marks
  # it paid on paid_on, only while its amount is still expected_due. The
  # row's outcome is read again under its lock, so a recalculation saved in
  # between is seen: a row now with nothing due, or removed, is not found,
  # and one now unknown can't be paid.
  def create
    paid_on, expected_due = payment
    year = Zakah::YearRecorder.new(Current.user).record_for_payment(@year.anniversary_on)
    raise ActiveRecord::RecordNotFound if year.nil?
    return redirect_to(zakah_path, alert: cant_be_worked_out(year)) if year.is_a?(Zakah::YearRecorder::Stop)

    @alert = year.with_lock do
      raise ActiveRecord::RecordNotFound if year.outcome_nothing_due?
      next unless year.outcome_due?

      if year.due_amount != expected_due
        t(".amount_changed", amount: helpers.format_money(year.due))
      elsif !year.mark_paid(on: paid_on)
        t(".future_date")
      end
    end
    return redirect_to(zakah_path, alert: cant_be_worked_out(year)) unless year.outcome_due?
    return redirect_to(zakah_path, notice: t(".marked")) unless @alert

    @year = year
    render :new, status: :unprocessable_entity
  end

  def destroy
    Current.user.zakah_years.find_by(anniversary_on: @year.anniversary_on)&.undo_payment
    redirect_to zakah_path, notice: t(".undone")
  end

  private
    # The report's completed year, a provisional one included, whose
    # anniversary is the ISO date in the path. Not found for any other date,
    # or a year with nothing due.
    def set_year
      @year = Zakah::Report.new(Current.user).years.find { |year| year.anniversary_on.iso8601 == params[:year_anniversary_on] }
      raise ActiveRecord::RecordNotFound if @year.nil? || @year.outcome == :nothing_due
    end

    # paid_on as a Date and expected_due as a BigDecimal, read before anything
    # is recorded. A missing, non-scalar or malformed field answers 400.
    def payment
      paid_on, expected_due = params.expect(:paid_on, :expected_due)
      [ Date.iso8601(paid_on), BigDecimal(expected_due) ]
    rescue ArgumentError, TypeError
      raise ActionController::BadRequest
    end

    # Why the year (a ZakahYear recorded as unknown, or the recorder's Stop)
    # can't be paid: the record's first gap, or the prices still importing.
    def cant_be_worked_out(year)
      reason = if year.is_a?(ZakahYear)
        helpers.zakah_record_reason(year.record)
      elsif year.reason == :prices_importing
        t(".prices_importing")
      end
      [ t(".unknown"), reason ].compact.join(" ")
    end
end
