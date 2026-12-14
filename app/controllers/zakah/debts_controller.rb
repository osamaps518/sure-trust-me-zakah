class Zakah::DebtsController < ApplicationController
  include ZakahFeatureGuardable
  include ZakahAccountForm

  before_action :set_settings

  def edit
  end

  # Saves whether each exempt asset is a personal need or surplus, through its
  # validations, all or none, holding the lock the year recorder takes on the
  # user's setting row (Journey, Contracts, needs_recording?). Any other
  # account is rejected. A refused or empty submission leaves no setting row
  # behind.
  def update
    choices = account_answers(:debt_offset)
    return redirect_to(zakah_path, notice: t(".saved")) if choices.empty?

    settings = @settings.index_by(&:account_id)
    raise ActiveRecord::RecordNotFound if (choices.keys - settings.keys).any?

    ZakahSetting.transaction do
      zakah_setting!.with_lock do
        choices.each { |account_id, answers| settings.fetch(account_id).update!(answers) }
      end
    end

    redirect_to zakah_path, notice: t(".saved")
  rescue ActiveRecord::RecordInvalid => error
    render_invalid_setting(error) { set_settings }
  end

  private
    # Only debt set against surplus first asks the question, and only about
    # ticked assets the madhab exempts.
    def set_settings
      @rules = zakah_setting.rules
      @surplus_first = @rules.debts.value.fetch(:method) == :surplus_first
      @settings = @surplus_first ? exempt_settings : []
    end

    def exempt_settings
      ZakahAccountSetting.accessible_for(Current.user).visible.counted.merge(Account.alphabetically)
        .preload(account: :accountable).select do |setting|
          Zakah::Classification.treatment(setting.account, setting.asset_kind, @rules) == :exempt
        end
    end
end
