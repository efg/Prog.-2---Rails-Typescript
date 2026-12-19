# frozen_string_literal: true

# Rack::Test (which the scenarios below use) sends requests with
# "Host: example.org" by default. In the development environment Rails'
# HostAuthorization middleware only allows .localhost/.test hostnames (and
# any IP address), so it would reject every scenario request with 403.
# RAILS_DEVELOPMENT_HOSTS is Rails' documented mechanism for adding hosts
# to the development allowlist, and it is read while the app boots —
# setting it here (before cucumber-rails boots the environment) makes every
# scenario request pass the host check.
ENV["RAILS_DEVELOPMENT_HOSTS"] = "example.org"

require "cucumber/rails"
# ^ boots the Rails environment and exposes the Rack::Test request helpers
# (get, post, ...) and `last_response` to the scenario world, so the steps
# below can talk to the API exactly like a real client.

# By default, any exception raised inside the application under test bubbles
# up to Cucumber, so the scenario fails. This is different from how your
# application behaves in the production environment, where an error page will
# be rendered instead.
#
# Sometimes we want to override this default behaviour and allow Rails to
# rescue exceptions and display an error page (just like when the app is
# running in production). Typical scenarios where you want to do this is when
# you test your error pages.
#
# There are two ways to allow Rails to rescue exceptions:
#
# 1) Tag your scenario (or feature) with @allow-rescue
#
# 2) Set the value below to true. Beware that doing this globally is not
#    recommended, as it will mask a lot of errors!
ActionController::Base.allow_rescue = false

# The scenarios in this project are read-only (HTTP GET requests only), so no
# database cleaning is needed between scenarios. If write scenarios are added
# later, enable the truncation strategy (or a transaction strategy) here:
#
#   require "database_cleaner"
#   DatabaseCleaner.strategy = :truncation
#
# See https://github.com/database-cleaner/database_cleaner for details.

# --- helpers available to every step definition --------------------------

module JsonApiHelpers
  # The body of the last response, parsed as JSON.
  def json_response
    JSON.parse(last_response.body)
  end
end

World(JsonApiHelpers)