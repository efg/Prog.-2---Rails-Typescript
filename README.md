# TS/RoR Dev Stack — React + Vite · Rails API · MySQL 8.4

A vanilla Docker Compose development stack:

| Service    | What it runs                                   | Host port* |
| ---------- | ---------------------------------------------- | ---------- |
| `db`       | MySQL 8.4 (`mysql:8.4`)                        | 3307       |
| `api`      | Rails 8.1 API on Ruby 3.4 (`ruby:3.4` base)    | 3000       |
| `frontend` | Vite 8 + React 19 dev server with HMR (node 24)| 5174       |

\* Default host ports in **this workspace**, where 3306/5173 are occupied by
unrelated local services. Override with `DB_HOST_PORT` / `FRONTEND_HOST_PORT`
(see "Configuration" below).

The Rails API seeds three sample messages into MySQL and serves them at
`GET /messages`; the React app fetches that endpoint and renders the list.

## Quickstart

```sh
docker compose up --build
```

That's the whole command. The stack:

1. starts `db` and waits for its `mysqladmin ping` healthcheck
   (`api` declares `depends_on: db: condition: service_healthy`),
2. boots the API, creating the database if missing (idempotent), running
   migrations and (re)seeding sample data — see
   `backend/bin/docker-entrypoint.sh`,
3. starts the Vite dev server with live HMR.

Then open:

- **App (frontend):** http://localhost:5174
- **API sample data:** http://localhost:3000/messages
- **API health:** http://localhost:3000/up

### Verify the full chain from the command line

```sh
# DB health
docker compose ps                      # db: Up (healthy)

# API -> MySQL round trip
docker compose exec api bundle exec rails runner \
  'puts ActiveRecord::Base.connection.select_value("SELECT 1")'   # => 1

# Sample data (JSON, seeded from MySQL)
curl -s http://localhost:3000/messages

# Frontend dev server (Vite) + transformed React module
curl -sI http://localhost:5174/ | head -3
curl -s http://localhost:5174/src/App.jsx | grep -o 'http://localhost:3000'
```

### Verify in a real browser (headless, in a container)

A dependency-free CDP script lives in `e2e/` — it drives headless Chromium,
loads the app from the dev server, and asserts React rendered the messages
fetched (cross-origin, via the API's CORS config) from MySQL:

```sh
# From this repo, with the stack running:
WS=$(pwd)
docker run -d --name tsror-e2e --network ts-ror-dev_default \
  -v "$WS/e2e":/e2e:ro mcr.microsoft.com/playwright:v1.50.0-jammy sleep infinity

# forward localhost:3000 -> api:3000 inside the browser container
docker exec -d tsror-e2e node /e2e/fwd3000.mjs

# launch headless chromium with CDP
docker exec -d tsror-e2e \
  /ms-playwright/chromium_headless_shell-1155/chrome-linux/headless_shell \
  --headless --no-sandbox --disable-gpu --remote-debugging-port=9222 \
  --user-data-dir=/tmp/chrome-e2e about:blank

# run the check (Node >= 21, no npm deps)
docker exec tsror-e2e node /e2e/browser-check.mjs
docker rm -f tsror-e2e
```

Expected final line:
`E2E OK: React rendered 3 sample messages fetched from the Rails API.`

## Development workflow (live reload on both sides)

Both apps run from **bind-mounted** source trees, so edits on the host are
picked up live — no rebuilds:

- **Frontend (HMR):** edit `frontend/src/*` → the browser hot-updates
  (Vite watches the mounted tree and invalidates changed modules).
### Seed data

`backend/db/seeds.rb` upserts the sample messages by a stable `key`, so
re-running it on every container start never duplicates rows. Add your own:

```ruby
{ key: "mine", title: "My message", body: "...", author: "me" }
```

then `docker compose restart api` (or `docker compose exec api bundle exec
rails db:seed`).

## Configuration (env vars, all with defaults)

| Variable                | Default             | Where            | Purpose                          |
| ----------------------- | ------------------- | ---------------- | -------------------------------- |
| `MYSQL_ROOT_PASSWORD`   | `rootpass`          | `db`             | MySQL root password              |
| `MYSQL_DATABASE`        | `app_development`   | `db`             | App database (created by MySQL)  |
| `MYSQL_USER` / `MYSQL_PASSWORD` | `devuser` / `devpass` | `db`       | App MySQL user                   |
| `DB_HOST_PORT`          | `3307`              | `db` ports       | Host port for MySQL              |
| `DB_HOST/PORT/USERNAME/PASSWORD/DATABASE` | (compose) | `api`  | Rails connection (see `backend/config/database.yml`) |
| `FRONTEND_HOST_PORT`    | `5174`              | `frontend` ports | Host port for the Vite dev server|
| `FRONTEND_ORIGIN`       | (unset)             | `api`            | Extra allowed CORS origin        |

Allowed CORS origins are set in `backend/config/initializers/cors.rb`:
the Vite dev origins (`http://localhost:5173|5174`, `127.0.0.1` variants,
the `frontend` compose service name) plus `FRONTEND_ORIGIN`.

## Sandboxed environments (daemon in a different filesystem namespace)

Some sandboxes run the Docker CLI and daemon in separate filesystem
namespaces, so relative bind paths don't resolve the same for both. If
`docker compose up` cannot find `./backend` / `./frontend` on the daemon
side, point the compose file at the daemon-visible copy:

```sh
BACKEND_SRC=/daemon-visible/path/to/backend \
FRONTEND_SRC=/daemon-visible/path/to/frontend \
docker compose up --build
```

(The build *context* is still resolved client-side — that's the
`BACKEND_BUILD_CONTEXT` variable, left at its `./backend` default.)

## Notes & gotchas

- **`rails db:prepare` / `db:create` are intentionally not used** at boot: in
  Rails 8 with `RAILS_ENV=development` they also create/prepare the *test*
  database, which the dev MySQL user cannot access ("Access denied ...
  app_test"). The entrypoint creates only the current environment's database
  (`backend/bin/docker-db-setup.rb`), then runs `db:migrate` + `db:seed`.
- **Rails host authorization & Vite host validation** are configured so the
  services are reachable by their compose names (`config.hosts << "api"` in
  `backend/config/environments/development.rb`,
  `server.allowedHosts` in `frontend/vite.config.js`).
- MySQL data persists in the named volume `db_data` across
  `docker compose down` / `up` (only `docker compose down -v` wipes it).
- Credentials are dev defaults for a local, non-public stack — don't reuse
  them anywhere that matters.

## Repo layout

```
docker-compose.yml      # the stack (db, api, frontend)
backend/                # Rails 8.1 API (Dockerfile, bin/, app/, config/, db/)
frontend/               # Vite 8 + React 19 app (src/, vite.config.js)
e2e/                    # dependency-free headless-browser check (browser-check.mjs, fwd3000.mjs)
```

