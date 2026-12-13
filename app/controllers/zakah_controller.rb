class ZakahController < ApplicationController
  include ZakahFeatureGuardable

  # Queues the recording of completed years when the report needs it, on a
  # Turbo prefetch too (journey.md D2).
  def show
    @report = Zakah::Report.new(Current.user, import_prices: true)
    Zakah::RecordYearsJob.queue_for(Current.user) if @report.needs_recording?
  end
end
