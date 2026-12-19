# Cucumber (BDD) — how to use it in this project

This project tests its Rails API with [Cucumber](https://cucumber.io) and
[Gherkin](https://cucumber.io/docs/gherkin/): behaviour is described as
plain-English *scenarios* inside *feature* files, and each scenario is
executed against the real Rails app through Rack::Test.

Everything runs inside the Docker containers — you do not need Ruby,
Rails, or the gems installed on your machine.

## 1. Where things live

```
backend/
├── features/
│   ├── messages.feature           # one feature file = one API surface
│   ├── health_check.feature
│   ├── step_definitions/
│   │   └── api_steps.rb          # glue code: Gherkin steps <-> the Rails app
│   └── support/
│       └── env.rb                # boots the Rails environment for the scenarios
├── config/cucumber.yml           # profiles (which formatter / tags to run)
├── lib/tasks/cucumber.rake       # `rake cucumber` task definitions
└── Gemfile                     # cucumber-rails gem (test group)
```

- **Feature files** (`features/*.feature`) describe the behaviour in Gherkin
  (`Feature` / `Scenario` / `When` / `Then` ...).
- **Step definitions** (`features/step_definitions/*.rb`) bind the Gherkin
  steps to Ruby code. The helpers available there (`get`, `post`,
  `last_response`, `json_response`, ...) come from the cucumber-rails world,
  which boots the real app for every scenario.
- **Support code** (`features/support/env.rb`) loads the Rails environment
  and registers the helper modules.

## 2. Running the suite

All commands are run from the repo root, against the `api` container:

```sh
# Run all features
docker compose exec api bundle exec cucumber

# Run a single feature file
docker compose exec api bundle exec cucumber features/messages.feature

# Run by tag (e.g. only scenarios tagged @wip are skipped by default;
# see config/cucumber.yml)
docker compose exec api bundle exec cucumber --tags "@messages"

# Re-run only what failed last time
docker compose exec api bundle exec cucumber --profile rerun
```

> The `api` container runs with `RAILS_ENV=development` and the `db`
> container must be up (`docker compose up -d db`), otherwise the scenarios
> that hit the database will fail to connect.

If you prefer a watch-style loop, the `cucumber` gem also supports
`--drb` / `--watch` style runners; the defaults configured in
`config/cucumber.yml` use the `progress`/`pretty` formatters.

## 3. Writing a new scenario

1. Pick (or create) a feature file under `backend/features/`. Each file should
   map to one API surface (e.g. `messages.feature` for `GET /messages`).
2. Describe the behaviour in Gherkin:

   ```gherkin
   Feature: Messages API
     In order to see the seeded sample data in the React frontend
     As a visitor of the local dev stack
     I want the Rails API to serve the list of messages as JSON

   Scenario: Fetching the list of messages
     When I send a GET request to "/messages"
     Then the response status should be 200
     And the response should be JSON
   ```

3. If the scenario uses steps that don't exist yet, Cucumber will print
   *the exact step definition template it expects* — copy it into
   `features/step_definitions/api_steps.rb` (or a new step file) and fill in
   the Ruby:

   ```ruby
   When("I send a GET request to {string}") do |path|
     get path
   end

   Then("the response status should be {int}") do |expected_status|
     assert_equal expected_status, last_response.status
   end
   ```

4. Re-run the scenario. Cucumber will also write a `rerun.txt` file listing
   the failing scenarios — feed it back in with `--profile rerun` (see
   `config/cucumber.yml`) to re-run only what failed.

### Available step helpers

The cucumber-rails world exposes the standard Rack::Test interface to every
step (see `features/support/env.rb`):

| Helper | What it does |
| ------ | ------------ |
| `get path` / `post path` / `put path` / `delete path` | Issue a request against the Rails app |
| `last_response` | The Rack::Test response object (`last_response.status`, `last_response.body`, ...) |
| `json_response` | `JSON.parse(last_response.body)` (defined in `env.rb`) |
| `assert_equal`, `assert_includes`, `assert_match`, ... | Minitest assertions (via `rails/test_help`) |

## 4. Conventions / gotchas

- **No database cleaning is configured.** The scenarios in this project are
  read-only (HTTP GET requests only). If you add write scenarios (POST/PUT/
  DELETE), enable a cleaning strategy in `features/support/env.rb`
  (truncation is the simplest — see the commented note there).
- **Exceptions bubble up by default.** A scenario fails if the app raises
  (this is deliberate — it is how you notice broken scenarios). If you ever
  need to test an error page, tag the scenario with `@allow-rescue` or set
  `ActionController::Base.allow_rescue = true` in `env.rb` (not recommended —
  it masks errors).
- **The database is MySQL, shared with the dev server.** Scenarios talk to the
  same database the `api` container uses; they only read the seeded sample
  messages (`db/seeds.rb`), so they are stable. If you change the seed data,
  update the feature files that assert on it.
- **Tags** — the default profile skips `@wip` scenarios
  (`config/cucumber.yml`). Keep that convention: tag work-in-progress
  scenarios `@wip` so they are excluded from the default run.