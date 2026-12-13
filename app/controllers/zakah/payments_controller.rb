# Records the user's own confirmation that they paid a completed year's zakah.
# Payment status never changes the hawl dates.
class Zakah::PaymentsController < ApplicationController
  include ZakahFeatureGuardable

  def create
    if zakah_year.mark_paid(on: Current.family.resolved_time_zone.today)
      redirect_to zakah_path, notice: t(".marked")
    else
      redirect_to zakah_path, alert: t(".unknown_amount")
    end
  end

  def destroy
    zakah_year.undo_payment
    redirect_to zakah_path, notice: t(".undone")
  end

  private
    # The row named by its anniversary, scoped to the signed-in user, so a
    # shared account never reaches another user's years. A year with no row
    # is not found.
    def zakah_year = @zakah_year ||= Current.user.zakah_years.find_by!(anniversary_on: params[:year_anniversary_on])
end
