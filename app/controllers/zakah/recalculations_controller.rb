# Recalculate: the preview of a recorded year and each unpaid year that
# follows from it, worked out again with the user's answers as they are now,
# and saving it. The preview and the save are Zakah::YearRecorder's; this
# controller only shows them (docs/design-zakah/completed-years.md).
class Zakah::RecalculationsController < ApplicationController
  include ZakahFeatureGuardable

  before_action :set_year

  def new
    @preview = recorder.preview_recalculation(@year.anniversary_on)
    raise ActiveRecord::RecordNotFound if @preview.nil?
  end

  # Saves the preview whose digest is preview_digest and goes back to the
  # page; else shows the dialog again with the recorder's answer: the new
  # preview, saying something changed, or why it waits.
  def create
    answer = recorder.apply_recalculation(@year.anniversary_on, params[:preview_digest].to_s)
    raise ActiveRecord::RecordNotFound if answer.nil?
    return redirect_to(zakah_path, notice: t(".saved")) if answer == true

    @preview = answer
    @alert = t(".changed") if answer.is_a?(Zakah::YearRecorder::Preview)
    render :new, status: :unprocessable_entity
  end

  private
    # The report's year whose anniversary is the ISO date in the path, while
    # Recalculate is offered on it, and whether any of the report's years is
    # paid. Not found for any other date.
    def set_year
      years = Zakah::Report.new(Current.user).years
      @year = years.find { |year| year.anniversary_on.iso8601 == params[:year_anniversary_on] }
      raise ActiveRecord::RecordNotFound unless @year&.recalculable?

      @any_paid = years.any? { |year| year.status == :paid }
    end

    def recorder = Zakah::YearRecorder.new(Current.user)
end
