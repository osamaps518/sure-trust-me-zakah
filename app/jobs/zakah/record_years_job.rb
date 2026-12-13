# Records a user's pending completed years with Zakah::YearRecorder. The page
# queues it when the report needs recording (Zakah::Report#needs_recording?),
# at most once per user at a time (docs/design-zakah/completed-years.md).
class Zakah::RecordYearsJob < ApplicationJob
  queue_as :low_priority

  # How long a claim holds if the job never ends.
  CLAIM_TTL = 15.minutes

  # Queues the job for user unless a claim on the user's key is held: one is
  # queued or running, or one died less than CLAIM_TTL ago.
  def self.queue_for(user)
    perform_later(user) if Rails.cache.write(claim_key(user), true, expires_in: CLAIM_TTL, unless_exist: true)
  end

  def self.claim_key(user) = "zakah_record_years:#{user.id}"

  # Records even when the user turned zakah off after it was queued. Frees
  # the claim however it ends.
  def perform(user)
    Zakah::YearRecorder.new(user).record_pending
  ensure
    Rails.cache.delete(self.class.claim_key(user))
  end
end
