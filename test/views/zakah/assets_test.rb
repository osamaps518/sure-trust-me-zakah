require "test_helper"

class Zakah::AssetsViewTest < ActionView::TestCase
  helper ZakahHelper, ChatsHelper

  setup do
    @user = users(:family_admin)
    Current.stubs(:family).returns(@user.family)
    Current.stubs(:user).returns(@user)
  end

  test "the accounts left out are listed with their rulings, in a table of their own" do
    answer accounts(:crypto), included: false
    answer accounts(:other_asset), included: false, asset_kind: "savings_gold"
    answer accounts(:connected), included: false

    render_assets

    assert_select "details#zakah-step-assets [data-zakah-left-out]" do
      assert_select "thead th", count: 2
      assert_equal [ [ "Bitcoin", "Needs review" ], [ "Collectable Account", "By pure gold weight" ] ],
                   css_select("[data-zakah-left-out] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
    end
  end

  test "no table when nothing is left out" do
    answer accounts(:depository), included: true
    answer accounts(:crypto), included: true

    render_assets

    assert_select "[data-zakah-left-out]", count: 0
    assert_select "h3", text: "Left out", count: 0
  end

  test "the step ends with its sources, closed, listing only the rulings of the counted lines' kinds" do
    answer accounts(:depository), included: true
    answer accounts(:crypto), included: true
    answer accounts(:vehicle), included: false

    render_assets

    assert_select "details#zakah-step-assets > div > details[data-zakah-sources=assets]:last-child:not([open])" do
      assert_select "summary", text: "Sources (4)"
      assert_equal [ "Bank balances and cash count in full.",
                     "Crypto needs review: Islamweb gives no ruling and cites a fiqh council calling for more study.",
                     "Interest you earn isn't zakah: give all of it away." ],
                   css_select("[data-zakah-source-ruling] p").map { |text| text.text.squish }
    end
  end

  private
    def answer(account, **answers) = ZakahAccountSetting.create!(user: @user, account: account, **answers)

    def render_assets
      report = Zakah::Report.new(@user)
      groups = ZakahHelper::STEP_ORDER.index_with { { owned: [], blocking: [], inherited: [] } }
      render partial: "zakah/assets", locals: { breakdown: report.breakdown, rules: report.rules,
                                                left_out: report.left_out_treatments, gap_groups: groups }
    end
end
