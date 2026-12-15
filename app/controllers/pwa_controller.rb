# Serves the web app manifest and the service worker script. Neither response
# sends the session cookie back (ADR-0012).
class PwaController < ApplicationController
  skip_authentication
  skip_forgery_protection

  before_action { request.session_options[:skip] = true }

  def manifest
    # Force JSON format to avoid MissingTemplate errors when browsers request /manifest
    # with HTML Accept headers (Safari Mobile does this for PWA manifest discovery)
    render "pwa/manifest", formats: [ :json ], content_type: "application/manifest+json"
  end

  def service_worker
    # Explicitly render JS template to avoid format negotiation issues
    render "pwa/service-worker", formats: [ :js ], content_type: "application/javascript"
  end
  # Renders app/views/pwa/service-worker.js with content type application/javascript
end
