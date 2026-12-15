require "test_helper"

class Zakah::MadhabsControllerTest < ActionDispatch::IntegrationTest
  MALIKI = { "worn_jewelry" => "exempt", "debt_method" => "surplus_first", "hawl_break" => "any_day" }.freeze
  HANAFI = { "worn_jewelry" => "counted", "debt_method" => "full", "hawl_break" => "at_ends" }.freeze

  setup do
    @user = users(:family_admin)
    sign_in @user
    ensure_tailwind_build
    set_preferences("preview_features_enabled" => true, "zakah_enabled" => true)
  end

  test "edit opens one dialog with the four presets and Maliki's choices for a user who never saved" do
    get edit_zakah_madhab_path, headers: { "Turbo-Frame" => "modal" }

    assert_response :success
    assert_select "turbo-frame#modal dialog" do
      assert_select "h2", text: "Your madhab"
      assert_select "form[action=?]", zakah_madhab_path
      assert_equal [ "Hanafi", "Hanbali", "Maliki", "Shafi'i" ], css_select("[role=option]").map { |option| option.text.strip }.sort
    end
    assert_equal MALIKI, checked_choices
  end

  test "the dialog asks for the madhab first, then the three rules, and the name below them" do
    get edit_zakah_madhab_path, headers: { "Turbo-Frame" => "modal" }

    parts = css_select("dialog form").first.css("#start_from_trigger, [data-zakah-custom-rule], #zakah_setting_custom_madhab_name, " \
                                                "a[href*='dar-alifta'], button[type=submit]")
    assert_equal [ "start_from_trigger", "worn_jewelry", "debt_method", "hawl_break", "zakah_setting_custom_madhab_name", "a", "button" ],
                 parts.map { |part| part["data-zakah-custom-rule"] || part["id"] || part.name }
  end

  test "the old dialog's path is gone" do
    get "/zakah/custom_madhab/edit"

    assert_response :not_found
  end

  test "three choices equal to a madhab's store that madhab, and any others store the user's own rules" do
    {
      HANAFI => "hanafi",
      { "worn_jewelry" => "exempt", "debt_method" => "full", "hawl_break" => "any_day" } => "hanbali",
      MALIKI => "maliki",
      { "worn_jewelry" => "exempt", "debt_method" => "none", "hawl_break" => "any_day" } => "shafii",
      { "worn_jewelry" => "counted", "debt_method" => "none", "hawl_break" => "any_day" } => "custom"
    }.each do |choices, stored|
      patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "", custom_rules: choices } }

      assert_redirected_to zakah_path
      assert_equal stored, @user.reload.zakah_setting.madhab, choices.inspect
    end
    assert_equal({ "worn_jewelry" => "counted", "debt_method" => "none", "hawl_break" => "any_day" }, @user.zakah_setting.custom_rules)
  end

  test "from the user's own rules, Hanafi's three store Hanafi and its rules" do
    ZakahSetting.create!(user: @user, madhab: "custom", custom_rules: { "worn_jewelry" => "counted", "debt_method" => "none" })

    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "", custom_rules: HANAFI } }

    setting = @user.reload.zakah_setting
    assert_equal "hanafi", setting.madhab
    assert_instance_of Zakah::Madhabs::Hanafi, setting.rules
  end

  test "a stored madhab is named in the notice, and opening the dialog again starts from it" do
    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "", custom_rules: HANAFI } }

    assert_equal "Madhab saved.", flash[:notice]

    get edit_zakah_madhab_path, headers: { "Turbo-Frame" => "modal" }

    assert_select "#start_from_trigger", text: "Hanafi"
    assert_equal HANAFI, checked_choices
  end

  test "the user's own rules keep their name, or are called My rules without one, and start from no preset" do
    own = { "worn_jewelry" => "counted", "debt_method" => "none", "hawl_break" => "any_day" }

    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "Family rules", custom_rules: own } }

    assert_equal "Your rules are saved.", flash[:notice]
    assert_equal "Family rules", @user.reload.zakah_setting.custom_madhab_name

    patch zakah_madhab_path, params: { zakah_setting: { custom_madhab_name: "", custom_rules: own } }

    setting = @user.reload.zakah_setting
    assert_equal "custom", setting.madhab
    assert_nil setting.custom_madhab_name
    assert_equal "My rules", Zakah::Report.madhab_name(setting.madhab, setting.custom_madhab_name)

    get edit_zakah_madhab_path, headers: { "Turbo-Frame" => "modal" }

    assert_select "#start_from_trigger", text: "Choose a madhab"
    assert_equal own, checked_choices
  end

  test "an option no madhab holds is refused, and nothing is saved" do
    ZakahSetting.create!(user: @user)

    patch zakah_madhab_path, params: { zakah_setting: { custom_rules: MALIKI.merge("hawl_break" => "sometimes") } }

    assert_response :unprocessable_entity
    assert_select "dialog h2", text: "Your madhab"
    assert_select "dialog form", text: /Your rules include a choice that isn't offered/
    setting = @user.reload.zakah_setting
    assert_equal "maliki", setting.madhab
    assert_equal({}, setting.custom_rules)

    setting.destroy!
    patch zakah_madhab_path, params: { zakah_setting: { custom_rules: MALIKI.merge("hawl_break" => "sometimes") } }

    assert_response :unprocessable_entity
    assert_select "dialog form", text: /Your rules include a choice that isn't offered/
    assert_nil @user.reload.zakah_setting
  end

  test "a madhab param decides nothing" do
    patch zakah_madhab_path, params: { zakah_setting: { madhab: "islamweb", custom_rules: HANAFI } }
    assert_equal "hanafi", @user.reload.zakah_setting.madhab

    patch zakah_madhab_path, params: { zakah_setting: { madhab: "shafii", custom_rules: HANAFI } }
    assert_equal "hanafi", @user.reload.zakah_setting.madhab
  end

  test "edit and update are gated when zakah is off" do
    set_preferences("zakah_enabled" => false)

    get edit_zakah_madhab_path
    assert_redirected_to root_path

    patch zakah_madhab_path, params: { zakah_setting: { custom_rules: HANAFI } }
    assert_redirected_to root_path
    assert_nil @user.reload.zakah_setting
  end

  private
    def set_preferences(prefs)
      @user.update!(preferences: (@user.preferences || {}).merge(prefs))
    end

    def checked_choices
      css_select("input[type=radio][checked]").to_h do |radio|
        [ radio["name"][/\[custom_rules\]\[(\w+)\]/, 1], radio["value"] ]
      end
    end
end
