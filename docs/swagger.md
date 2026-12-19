# Swagger / OpenAPI — how to use it in this project

The API publishes its contract as an **OpenAPI 3.0** document, and a
**Swagger UI** page is served by the Rails app itself so you can browse and
try out the endpoints without leaving the browser.

Everything runs inside the Docker containers — you do not need any extra
tooling on your machine.

## 1. Where things live

```
backend/
├── config/
│   └── openapi.yml               # the OpenAPI specification (source of truth)
├── app/controllers/
│   └── api_docs_controller.rb   # serves the spec + the Swagger UI page
└── config/routes.rb              # routes for /docs and /docs/openapi.yml
```

- **`backend/config/openapi.yml`** is the single source of truth for the API
  contract. Edit it by hand whenever you add/change an endpoint.
- **`ApiDocsController`** does two things:
  - `GET /docs` — renders a Swagger UI page that loads the spec.
  - `GET /docs/openapi.yml` — serves the raw OpenAPI document (YAML).

The spec is **not** generated from code — it is hand-written YAML that
describes what the API *should* be. Keep it in sync with the controllers
(`MessagesController`, `ApplicationController`) as you change them.

## 2. Browsing the docs

With the stack running (`docker compose up`), open:

- **Swagger UI:** http://localhost:3000/docs
- **Raw spec (YAML):** http://localhost:3000/docs/openapi.yml

The Swagger UI page is generated on the fly by `ApiDocsController` and loads
the Swagger UI assets from a CDN (unpkg), so it needs an internet connection
the first time it renders.

## 3. Editing the spec

The spec follows the OpenAPI 3.0 YAML format. The current shape:

```yaml
openapi: "3.0.3"
info:
  title: "TS/RoR Dev Stack API"
  version: "1.0.0"
servers:
  - url: /
paths:
  /messages:
    get:
      tags: [messages]
      summary: List all messages
      ...
components:
  schemas:
    Message:
      type: object
      ...
```

To add a new endpoint:

1. Add the route in `backend/config/routes.rb`.
2. Add the path + method under `paths:` in `config/openapi.yml`, including
   a description, the request/response schemas, and example values.
3. Reference any shared data types under `components/schemas` (e.g. `Message`,
   `Error`) so the docs stay DRY.
4. Reload http://localhost:3000/docs — Swagger UI renders the updated spec
   immediately (no restart needed; the YAML is read per request).

### Tips

- **Validate the YAML** before committing: any YAML linter or an online
  OpenAPI validator (e.g. the Swagger Editor at
  <https://editor.swagger.io>) will catch syntax errors. A broken spec makes
  the `/docs` page render an error.
- **Keep examples realistic.** The `Message` schema mirrors the columns of the
  `messages` table (see `backend/db/schema.rb`) — `id`, `key`, `title`,
  `body`, `author`, `created_at`, `updated_at`.
- **Descriptions matter.** The `description` fields show up in the Swagger UI
  dropdown; write them as if you were onboarding a new teammate.

## 4. How it fits together

```
                       +------------------------+
   GET /docs      ----> | ApiDocsController#index |----> Swagger UI (CDN)
                       +------------------------+        renders:
                       |                        |
   GET /docs/openapi.yml -> ApiDocsController#spec  ->  config/openapi.yml
```

- The controller is a plain `ActionController::Base` (the app is API-only,
  so there are no views): it sends the YAML file for `/docs/openapi.yml` and
  an HTML page for `/docs`.
- Swagger UI (loaded from the CDN) fetches the YAML and renders the "Try it
  out" console, letting you fire real requests against the live API.