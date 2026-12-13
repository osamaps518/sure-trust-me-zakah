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
  # it paid on paid_on, only while its amount is still expected_due.
  def create
    year = Zakah::YearRecorder.new(Current.user).record_for_payment(@year.anniversary_on)
    raise ActiveRecord::RecordNotFound if year.nil? || (year.is_a?(ZakahYear) && year.outcome_nothing_due?)
    return redirect_to(zakah_path, alert: cant_be_worked_out(year)) unless year.is_a?(ZakahYear) && year.outcome_due?

    @alert = year.with_lock do
      if year.due_amount != expected_due
        t(".amount_changed", amount: helpers.format_money(year.due))
      elsif !year.mark_paid(on: paid_on)
        t(".future_date")
      end
    end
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

    def paid_on
      Date.iso8601(params.require(:paid_on))
    rescue Date::Error
      raise ActionController::BadRequest
    end

    def expected_due = params.require(:expected_due).to_d

    # Why the year (a ZakahYear recorded as unknown, or the recorder's Stop)
    # can't be paid: the record's first gap, or the prices still importing.
    def cant_be_worked_out(year)
      reason = if year.is_a?(ZakahYear)
        gap_message(year.record.dig("gaps", 0))
      elsif year.reason == :prices_importing
        t(".prices_importing")
      end
      [ t(".unknown"), reason ].compact.join(" ")
    end

    def gap_message(gap)
      return unless gap

      on = gap["on"] && helpers.format_date(Date.iso8601(gap["on"]))
      metal = gap["metal"] && t("zakah.metals.#{gap["metal"]}")
      t("zakah.gaps.#{gap["reason"]}", account: gap["account"], metal: metal, date: on)
    end
end
