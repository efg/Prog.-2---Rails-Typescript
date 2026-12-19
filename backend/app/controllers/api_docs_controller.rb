# frozen_string_literal: true

# Serves the OpenAPI specification and a small Swagger UI page so the API
# contract can be browsed and tried out straight from the running stack:
#
#   GET /docs             -> Swagger UI (renders config/openapi.yml)
#   GET /docs/openapi.yml -> the raw OpenAPI document
#
# See docs/swagger.md for the user-facing instructions.
class ApiDocsController < ActionController::Base
  SPEC_PATH = Rails.root.join("config", "openapi.yml").freeze

  UI_PAGE = <<~HTML
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8">
        <title>API Docs — TS/RoR Dev Stack</title>
        <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css">
      </head>
      <body>
        <div id="swagger-ui"></div>
        <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js" crossorigin></script>
        <script>
          window.addEventListener("load", () => {
            window.ui = SwaggerUIBundle({
              url: "/docs/openapi.yml",
              dom_id: "#swagger-ui",
              deepLinking: true,
            });
          });
        </script>
      </body>
    </html>
  HTML

  # GET /docs — the Swagger UI page.
  def index
    send_data UI_PAGE, type: "text/html", disposition: :inline
  end

  # GET /docs/openapi.yml — the raw OpenAPI document.
  def spec
    send_file SPEC_PATH, disposition: :inline, type: "application/yaml"
  end
end