class Zakah::MadhabsController < ApplicationController
  include ZakahFeatureGuardable

  def edit
    @setting = zakah_setting
  end

  # Saves the dialog's three choices, holding the lock the year recorder takes
  # on the setting's row. Choices equal to a madhab's store that madhab; any
  # others store the user's own rules, with their name. A refused save leaves
  # no setting behind, a first one included. See ADR-0016.
  def update
    saved = ZakahSetting.transaction do
      @setting = zakah_setting!
      raise ActiveRecord::Rollback unless @setting.with_lock { @setting.update(madhab_params) }

      true
    end

    if saved
      redirect_to zakah_path, notice: @setting.rules.custom? ? t(".rules_saved") : t(".saved")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def madhab_params
      permitted = params.require(:zakah_setting).permit(:custom_madhab_name, custom_rules: Zakah::Madhabs::Custom::OPTIONS.keys)
      choices = permitted.fetch(:custom_rules, {}).to_h
      madhab = Zakah::Madhab.keys.find { |key| Zakah::Madhabs::Custom.choices_of(key) == choices }
      return { madhab: madhab, custom_rules: {} } if madhab

      { madhab: Zakah::Madhab::CUSTOM, custom_madhab_name: permitted[:custom_madhab_name], custom_rules: choices }
    end
end
