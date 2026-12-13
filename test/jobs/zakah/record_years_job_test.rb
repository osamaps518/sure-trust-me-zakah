require "test_helper"
require_relative "../../support/zakah_walk_test_helper"

class Zakah::RecordYearsJobTest < ActiveJob::TestCase
  include ZakahWalkTestHelper

  setup do
    @user = users(:family_admin)
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    travel_to_family_day(@user, HAWL_TODAY)
    seed_anniversary_example(@user)
    @user.accessible_accounts.visible.where.not(id: accounts(:depository).id).find_each do |account|
      ZakahAccountSetting.create!(user: @user, account: account, included: false)
    end
    ZakahSetting.create!(user: @user, hawl_start_on: HAWL_START_ON, hawl_confirmed_at: Time.current)
  end

  test "records example A's year on the low priority queue, with zakah turned off since it was queued" do
    @user.update!(preferences: (@user.preferences || {}).merge("zakah_enabled" => false))

    assert_equal "low_priority", Zakah::RecordYearsJob.new.queue_name

    Zakah::RecordYearsJob.perform_now(@user)

    year = @user.zakah_years.sole
    assert_equal HAWL_ANNIVERSARY_ON, year.anniversary_on
    assert_equal Money.new(500, "USD"), year.due
  end

  test "queues once per user until the job ends, however it ends" do
    ExchangeRate.where(from_currency: "XAG", date: ..Date.new(2025, 7, 21)).delete_all
    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) do
      2.times { Zakah::RecordYearsJob.queue_for(@user) }
    end
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)

    assert_equal 0, ZakahYear.count
    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { Zakah::RecordYearsJob.queue_for(@user) }
    seed_metal_quotes(HAWL_START_ON - 5, Date.new(2025, 7, 21), step: 1, metals: { "XAG" => 1 })
    perform_enqueued_jobs(only: Zakah::RecordYearsJob)

    assert_equal 1, ZakahYear.count
    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { Zakah::RecordYearsJob.queue_for(@user) }

    Zakah::YearRecorder.any_instance.stubs(:record_pending).raises(ActiveRecord::StatementInvalid, "failed")
    assert_raises(ActiveRecord::StatementInvalid) { perform_enqueued_jobs(only: Zakah::RecordYearsJob) }

    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { Zakah::RecordYearsJob.queue_for(@user) }
  end

  test "the claim lapses after 15 minutes if the job never ends" do
    Zakah::RecordYearsJob.queue_for(@user)

    travel 16.minutes

    assert_enqueued_jobs(1, only: Zakah::RecordYearsJob) { Zakah::RecordYearsJob.queue_for(@user) }
  end
end
