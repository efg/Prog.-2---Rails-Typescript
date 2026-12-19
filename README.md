# TS/RoR Dev Stack — React + Vite · Rails API · MySQL 8.4

A ready-to-run development stack you can spin up with a single command. It
gives you:

- a **React + Vite** frontend (dev server with live hot-reload),
- a **Rails 8.1** backend API (running on Ruby 3.4),
- a **MySQL 8.4** database,
- **phpMyAdmin** — a browser GUI for looking at the database.

Everything runs inside Docker containers. **You do not need to install Ruby,
Node, or MySQL on your machine** — they all live inside the containers.

| Service      | What it runs                                  | Address on your machine        |
| ------------ | --------------------------------------------- | ------------------------------ |
| `frontend`   | Vite 8 + React 19 dev server (node 24)        | http://localhost:5174          |
| `api`        | Rails 8.1 API on Ruby 3.4                     | http://localhost:3000          |
| `db`         | MySQL 8.4 (no port on your machine — see note)| — (internal only)              |
| `phpmyadmin` | Browser GUI for the database                  | http://localhost:8080          |

> **Why is there no address for `db`?** The MySQL database is *intentionally
> not published to your machine*. It is only reachable from inside the Docker
> network (by the Rails API and by phpMyAdmin). This keeps it safe from your
> public network. The phpMyAdmin GUI at http://localhost:8080 is how you
> browse and query the database.

The Rails API seeds three sample messages into MySQL and serves them at
`GET /messages`; the React app fetches that endpoint and renders the list.

The backend also ships two developer-facing systems, both documented in the
[`docs/`](docs/README.md) folder:

- **Cucumber (BDD)** — a Gherkin feature suite that tests the API through the
  real Rails app: see [docs/cucumber.md](docs/cucumber.md).
- **Swagger / OpenAPI** — the API contract (`backend/config/openapi.yml`)
  plus a Swagger UI page served at `GET /docs`: see
  [docs/swagger.md](docs/swagger.md).

## 1. Prerequisites

Before you start, make sure you have these installed on your computer:

1. **Git** — used to clone the repository.
   - Verify with: `git --version`
   - Install from <https://git-scm.com/downloads> (or via your package manager).
2. **Docker Desktop** (or Docker Engine + the Compose plugin) — used to run the
   whole stack.
   - Verify Docker is installed: `docker --version`
   - Verify the Compose plugin is available: `docker compose version`
   - On macOS/Windows, **start Docker Desktop** and confirm it says
     *"Docker Desktop is running"* (the whale icon in the menu bar / tray).
   - Install from <https://docs.docker.com/get-docker/>.
3. **(Optional, for the verification steps)** a web browser and `curl`.

> **You do NOT need** Ruby, Rails, Node.js, npm, or MySQL installed locally.
> Those all run inside the Docker containers.

## 2. Clone the repository

```sh
# Replace <repo-url> with the actual URL of this repository.
git clone <repo-url>
cd <repo-directory>
```

You should now be inside the project folder. You'll see at least:

```
docker-compose.yml     # describes the whole stack (db, api, frontend, phpmyadmin)
.env.example            # template for the required .env file
backend/                # the Rails API (if present in your checkout)
frontend/               # the React/Vite app (if present in your checkout)
```

## 3. Create your `.env` file (required before first start)

The stack needs a small configuration file. `DB_USERNAME` and `DB_PASSWORD`
are **required** — if they're missing, `docker compose up` will stop with a
clear error. So create `.env` from the provided template first:

```sh
cp .env.example .env
```

That's it for configuration. The template already contains sensible
development defaults (the MySQL app user `devuser` / `devpass`). You can open
`.env` in a text editor to change values later, but the defaults work as-is.

> `.env` is git-ignored (see `.gitignore`) — it is meant to stay local and
> must never be committed to the repository.

## 4. Start the application

From the project folder, run:

```sh
docker compose up --build
```

> The first run builds the Rails image, so it can take a couple of minutes.
> Subsequent starts are much faster because Docker caches the build.

You should see Docker pull images and start four services. The `db` service
has a healthcheck, and `api` + `phpmyadmin` wait for it to become
`healthy` before starting. Leave this command running in the foreground to
watch the logs, or add `-d` to run it in the background:

```sh
docker compose up --build -d
```

### Check that everything is up

```sh
docker compose ps
```

You expect `db` to read `Up (healthy)`, and `api`, `frontend`, and
`phpmyadmin` to read `Up`.

### Open the app in your browser

- **Frontend (React app):** http://localhost:5174
- **API sample data (JSON):** http://localhost:3000/messages
- **API health check:** http://localhost:3000/up
- **API docs (Swagger UI):** http://localhost:3000/docs
- **Database GUI (phpMyAdmin):** http://localhost:8080 — log in with
  `devuser` / `devpass`

If the frontend loads and shows the three sample messages, you're all set.

### (Optional) Verify the full chain from the command line

```sh
# DB health
docker compose ps                      # db: Up (healthy)

# API -> MySQL round trip
docker compose exec api bundle exec rails runner \
  'puts ActiveRecord::Base.connection.select_value("SELECT 1")'   # => 1

# Sample data (JSON, seeded from MySQL)
curl -s http://localhost:3000/messages
```

### (Optional) Verify in a real browser (headless, in a container)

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

(Chromium's binary path depends on the Playwright image version — run
`ls /ms-playwright` inside the container to find yours. In a sandbox where
the daemon cannot see `$WS`, tar the `e2e/` directory into the container
instead of bind-mounting it — see the sandboxed-environments note in
troubleshooting below.)

## 5. Working with the database (setup, migrations, resets) — inside Docker

Good news: **you don't need to do anything to set up the database the first
time.** When the `api` container starts, its entrypoint
(`backend/bin/docker-entrypoint.sh`) automatically:

1. waits for MySQL to be ready and **creates the database if it doesn't exist**
   (idempotent — safe to run repeatedly),
2. runs **migrations** (`rails db:migrate`),
3. **seeds** sample data (`rails db:seed`).

So after a successful `docker compose up`, the database is created, migrated,
and seeded for you.

You can also run these steps manually, **from your host machine, inside the
running container**, using `docker compose exec`:

```sh
# Run any pending migrations
docker compose exec api bundle exec rails db:migrate

# (Re)load seed data
docker compose exec api bundle exec rails db:seed

# Just create the database (if missing) — idempotent
docker compose exec api bundle exec ruby bin/docker-db-setup.rb
```

### Resetting / wiping the database

All database data lives in a named Docker volume called `db_data`.

- **`docker compose down`** — stops and removes the containers but **keeps**
  the data (the `db_data` volume survives).
- **`docker compose down -v`** — stops the containers **and deletes the
  `db_data` volume**, wiping all data.

To start from a completely clean database:

```sh
# Stop everything AND delete the database data
docker compose down -v

# Start again — the database is recreated, migrated, and seeded from scratch
docker compose up --build
```

> ⚠️ `docker compose down -v` **permanently deletes all data** in the
> database. Make sure that's what you want before running it.

### Adding your own seed data

Sample messages are defined in `backend/db/seeds.rb`. Each entry is keyed by
a stable `key` and upserted, so re-running the seed never creates duplicates.
Add your own entry to the `SAMPLE_MESSAGES` list, then re-seed:

```sh
docker compose exec api bundle exec rails db:seed
```

> **Why not `rails db:prepare` / `rails db:create`?** In Rails 8 with
> `RAILS_ENV=development`, those tasks also try to create the *test* database
> (`app_test`), which the development MySQL user isn't allowed to access — so
> they fail with "Access denied ... to database 'app_test'". That's why the
> entrypoint uses the targeted `docker-db-setup.rb` script instead. If you ever
> see that error, this is why, and it's expected.

## 6. Stopping the environment

```sh
# Stop and remove the containers (database data is KEPT in db_data)
docker compose down

# Stop and remove the containers AND delete the database data
docker compose down -v
```

To view logs while it's running (useful for debugging):

```sh
docker compose logs -f api       # follow the Rails API logs
docker compose logs -f db        # follow the MySQL logs
```

To restart a single service after editing code (the source is bind-mounted, so
edits are usually picked up live — no restart needed):

```sh
docker compose restart api
```

## 7. Troubleshooting — common issues

**`docker compose up` fails immediately with an error mentioning
`DB_USERNAME` or `DB_PASSWORD` (e.g. "required variable is not set").**
You're missing the required `.env` file. Fix:

```sh
cp .env.example .env
docker compose up --build
```

**`db` never becomes `healthy`, and `api` keeps restarting.**
Give it a moment (the first start can be slow while MySQL finishes
initialising). Then inspect the logs:

```sh
docker compose logs db
docker compose logs api
```

Look for MySQL startup errors or connection problems. The `api` entrypoint
retries connecting to MySQL up to 30 times (2 s apart), so a slow first boot
usually resolves on its own.

**I see "Access denied for user 'devuser'@'%' to database 'app_test'".**
This is expected if you ran `rails db:prepare` or `rails db:create` — see
Section 5 for why the stack avoids those. Use `docker compose down -v` and
`docker compose up --build` to rebuild cleanly.

**A port is already in use (e.g. "Bind for 0.0.0.0:5174 failed" or
"port is already allocated").**
Something else on your machine is using that port. Stop the other program, or
override the host port in `.env`:

```
FRONTEND_HOST_PORT=5199   # Vite dev server
PMA_HTTP_PORT=8090        # phpMyAdmin GUI
API_HOST_PORT=3100        # Rails API
```

then run `docker compose up` again. If you change `API_HOST_PORT`, also
update `API_BASE` in `frontend/src/App.jsx` — the browser fetches that URL.

**`api` / `frontend` crash on boot (or the app shows nothing) in a sandbox.**
Some sandboxed environments ("Docker outside of Docker") run the Docker CLI
and the daemon in different filesystem namespaces, so the daemon cannot see
`./backend` / `./frontend` — the bind mounts come up as *empty* directories.
Point compose at daemon-visible copies of the trees (in `.env`):

```sh
BACKEND_SRC=/daemon-visible/path/to/backend
FRONTEND_SRC=/daemon-visible/path/to/frontend
```

The daemon-side copy does not exist yet, so create it over the socket (tar on
stdin — no shared mounts needed):

```sh
docker run --rm -v /opt/ts-ror-dev-src:/d alpine \
  sh -c 'mkdir -p /d/backend /d/frontend'
tar -cf - -C backend .   | docker run -i --rm -v /opt/ts-ror-dev-src:/d alpine sh -c 'tar -xf - -C /d/backend'
tar -cf - -C frontend .  | docker run -i --rm -v /opt/ts-ror-dev-src:/d alpine sh -c 'tar -xf - -C /d/frontend'
```

Run `npm ci` in `frontend/` first: the copy must contain a real
`node_modules`, which the container assumes is pre-installed. (A named volume
does **not** work as `BACKEND_SRC` — recent Compose rejects service-level
named volumes unless they are declared in the top-level `volumes:` section of
`docker-compose.yml`.)

Two gotchas if your `frontend/node_modules` is a symlink (some workspaces
share one `node_modules` across checkouts that way):

- Do **not** work around the symlink with `tar --dereference`: that flag also
  flattens the relative symlinks *inside* `node_modules/.bin/`, and the Vite
  CLI then crashes on boot with
  `Cannot find module '/app/node_modules/dist/node/cli.js'`. `npm ci` is the
  fix — it replaces the symlink with a real tree whose internal symlinks
  survive a plain `tar`.
- `npm ci` will also **empty the directory the symlink points to** (npm's
  `node_modules` cleanup follows links), so any other checkout sharing that
  `node_modules` will need its own `npm ci` afterwards.

**Re-shipping the daemon-side copies while the stack is running.**
If you re-run the tar commands above over an existing `/opt/ts-ror-dev-src`
copy, do **not** `rm -rf` those directories while `api` / `frontend` are
running: they are the *bind-mount sources* of the live containers, so
deleting them unlinks the files under the containers' `/app` (every route
then 404s, and `docker exec` can fail with "possible container breakout
detected"). Stop the stack, re-ship, then start again:

```sh
docker compose down
docker run --rm -v /opt/ts-ror-dev-src:/d alpine \
  sh -c 'rm -rf /d/backend /d/frontend && mkdir -p /d/backend /d/frontend'
# re-run the two `tar ... | docker run -i ...` lines from above, then:
docker compose up -d --build
```

**I can't connect to MySQL from my machine (no host port).**
That's by design — `db` publishes no host port (see the note under the
service table). Use the phpMyAdmin GUI at http://localhost:8080 (login
`devuser` / `devpass`) to browse or query the database.

**The frontend loads but shows no messages / a CORS error in the console.**
The Rails API allows the Vite dev origins by default (see
`backend/config/initializers/cors.rb`). Make sure you're loading the frontend
from the port shown in the service table (default http://localhost:5174) and
that both `api` and `frontend` are `Up` in `docker compose ps`.

**Nothing works at all.**
Start with these checks, in order:

```sh
docker --version                # Docker installed?
docker compose version          # Compose plugin available?
docker info                     # Docker daemon running?
docker compose ps               # which services are up / restarting?
docker compose logs --tail 50   # recent logs from all services
```

## 8. Configuration reference (environment variables)

`DB_USERNAME` / `DB_PASSWORD` are **required** (no defaults) — that's why you
copy `.env.example` to `.env` first. Everything else has a default and is
optional.

| Variable                     | Default             | Used by      | Purpose                             |
| ---------------------------- | ------------------- | ------------ | ----------------------------------- |
| `MYSQL_ROOT_PASSWORD`        | `rootpass`          | `db`         | MySQL root password                 |
| `MYSQL_DATABASE`             | `app_development`   | `db`, `api`  | App database name                   |
| `MYSQL_USER` / `MYSQL_PASSWORD` | `devuser` / `devpass` | `db`       | App MySQL user                      |
| `DB_USERNAME` / `DB_PASSWORD`| *(required — no default)* | `phpmyadmin` | phpMyAdmin login (the MySQL app user) |
| `PMA_HOST` / `PMA_PORT`      | `db` / `3306`       | `phpmyadmin` | MySQL server the GUI connects to    |
| `PMA_HTTP_PORT`              | `8080`              | `phpmyadmin` | Host port for the phpMyAdmin GUI    |
| `FRONTEND_HOST_PORT`         | `5174`              | `frontend`   | Host port for the Vite dev server   |
| `API_HOST_PORT`              | `3000`              | `api`        | Host port for the Rails API         |
| `FRONTEND_ORIGIN`            | *(unset)*           | `api`        | Extra allowed CORS origin            |

Notes:

- There is no `DB_HOST_PORT` on purpose — `db` publishes no host port.
- Allowed CORS origins are set in `backend/config/initializers/cors.rb` (the
  Vite dev origins plus the `frontend` compose service name).
- All credentials here are local development defaults for a non-public stack —
  don't reuse them anywhere that matters.

## 9. Repository layout

```
docker-compose.yml      # the stack (db, phpmyadmin, api, frontend)
.env.example             # template for the required .env (DB_USERNAME/DB_PASSWORD)
backend/                # Rails 8.1 API (Dockerfile, bin/, app/, config/, db/, features/)
frontend/               # Vite 8 + React 19 app (src/, vite.config.js)
e2e/                    # optional headless-browser end-to-end check
docs/                   # Cucumber + Swagger guides (see below)
```

## 10. Testing the API with Cucumber (BDD)

The backend has a Cucumber feature suite that exercises the live Rails API
through Rack::Test: Gherkin scenarios live in `backend/features/`, the step
definitions in `backend/features/step_definitions/`, and the environment
bootstrap in `backend/features/support/env.rb`.

Run the suite (from the repo root, with the stack up):

```sh
# Run all features
docker compose exec api bundle exec cucumber

# Run a single feature file
docker compose exec api bundle exec cucumber features/messages.feature

# Re-run only what failed last time
docker compose exec api bundle exec cucumber --profile rerun
```

The full guide — how to write new scenarios, the available step helpers, and
gotchas (database cleaning, `@allow-rescue`, tags) — lives in
[docs/cucumber.md](docs/cucumber.md).

## 11. API documentation (OpenAPI / Swagger)

The API publishes its contract as an OpenAPI 3.0 document
(`backend/config/openapi.yml`), served by the app itself:

- **Swagger UI:** http://localhost:3000/docs — browse the endpoints and fire
  real requests at the live API.
- **Raw spec:** http://localhost:3000/docs/openapi.yml

The spec is hand-written YAML (the source of truth) and is read per request,
so edits show up immediately after a reload. The full guide — how to extend
the spec, conventions, and validation tips — lives in
[docs/swagger.md](docs/swagger.md).