require "test_helper"

class PwaControllerTest < ActionDispatch::IntegrationTest
  test "manifest responds successfully for html accept headers" do
    get "/manifest", headers: { "Accept" => "text/html" }

    assert_response :success
    assert_equal "application/manifest+json", response.media_type
    assert_includes response.body, '"start_url": "/"'
    assert_includes response.body, '"display": "standalone"'
    refute_includes response.body, "display_override"
  end

  test "service worker responds successfully without origin or referer headers" do
    get "/service-worker", headers: {
      "Accept" => "*/*",
      "DNT" => "1",
      "Sec-GPC" => "1"
    }

    assert_response :success
    assert_equal "application/javascript", response.media_type
  end

  test "the service worker and the manifest leave a signed-in user's session cookie alone" do
    sign_in users(:family_admin)
    assert cookies[Sure::SESSION_COOKIE_KEY].present?

    %w[/service-worker /manifest].each do |path|
      get path

      assert_response :success
      assert_not_includes response.cookies.keys, Sure::SESSION_COOKIE_KEY, path
    end
  end
end
