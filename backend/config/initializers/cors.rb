# Cross-Origin Resource Sharing for the Vite/React dev frontend.
#
# The browser loads the app from the frontend dev server (http://localhost:5173
# by default; 5174 in this workspace where 5173 is taken) and fetches the API
# at http://localhost:3000 - a cross-origin request, so the API must answer
# the CORS preflight and echo the allowed origin.
#
# FRONTEND_ORIGIN (set in docker-compose.yml) is honored too, so the allowed
# set can be extended per machine without code changes.
allowed_origins = %w[
  http://localhost:5173
  http://localhost:5174
  http://127.0.0.1:5173
  http://127.0.0.1:5174
  # The compose service name, for browsers/clients that reach the dev
  # server via the compose network (e.g. headless-browser E2E in a
  # container, or a colleague's machine mapped to the service host).
  http://frontend:5173
  http://frontend:5174
]
allowed_origins << ENV["FRONTEND_ORIGIN"] if ENV["FRONTEND_ORIGIN"].present?

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins allowed_origins.uniq
    resource "*",
      headers: :any,
      expose: %w[content-type],
      methods: %i[get post put patch delete head options]
  end
end
