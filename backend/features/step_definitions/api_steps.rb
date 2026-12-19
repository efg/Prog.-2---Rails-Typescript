# frozen_string_literal: true

# Generic HTTP + JSON steps for the API feature files.
#
# The request helpers (get, post, ...) and `last_response` come from the
# cucumber-rails world, which boots the real Rails app for every scenario
# (see features/support/env.rb); `json_response` is defined there too.

When("I send a GET request to {string}") do |path|
  get path
end

Then("the response status should be {int}") do |expected_status|
  assert_equal expected_status, last_response.status
end

Then("the response should be JSON") do
  assert_match %r{application/json}, last_response.content_type
  json_response # raises unless the body parses as JSON
end

Then("the JSON response should include a message with the title {string}") do |title|
  titles = json_response.map { |message| message["title"] }
  assert_includes titles, title
end

Then("the JSON response should be a list of message objects with the keys") do |table|
  expected_keys = table.raw.flatten
  json_response.each do |message|
    assert_equal expected_keys.sort, message.keys.sort
  end
end