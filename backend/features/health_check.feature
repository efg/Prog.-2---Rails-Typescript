Feature: Health check
  In order to know the API is up without waiting for a full response
  As an operator (or a load balancer)
  I want a lightweight endpoint that reports the API is alive

  Scenario: The API reports that it is up
    When I send a GET request to "/up"
    Then the response status should be 200