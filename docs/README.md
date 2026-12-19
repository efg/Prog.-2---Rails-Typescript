# Project docs

This folder holds the user-facing guides for the two testing/documentation
systems wired into this stack:

| Guide | What it covers |
| ----- | -------------- |
| [cucumber.md](cucumber.md) | Writing and running the Gherkin feature suite (BDD) with cucumber-rails |
| [swagger.md](swagger.md) | Editing the OpenAPI spec and browsing/trying out the API with Swagger UI |

Both systems run entirely inside the Docker containers — you do not need
Ruby installed on your machine.

Quick start (from the repo root, with the stack running):

```sh
# Run the Cucumber feature suite
docker compose exec api bundle exec cucumber

# Browse the API docs
# -> http://localhost:3000/docs
```