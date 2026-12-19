Feature: Messages API
  In order to see the seeded sample data in the React frontend
  As a visitor of the local dev stack
  I want the Rails API to serve the list of messages as JSON

  Scenario: Fetching the list of messages
    When I send a GET request to "/messages"
    Then the response status should be 200
    And the response should be JSON

  Scenario: The message list contains the seeded sample messages
    When I send a GET request to "/messages"
    Then the response status should be 200
    And the JSON response should include a message with the title "Welcome to the sample API"

  Scenario: Messages are returned with the expected shape
    When I send a GET request to "/messages"
    Then the response status should be 200
    And the JSON response should be a list of message objects with the keys
      | id         |
      | key        |
      | title      |
      | body       |
      | author     |
      | created_at |
      | updated_at |