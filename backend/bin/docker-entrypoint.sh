#!/bin/sh
# Development entrypoint for the Rails API container.
#
# 1. Wait for MySQL, ensuring the CURRENT environment's database exists
#    (bin/docker-db-setup.rb - idempotent, single-environment by design).
# 2. db:migrate - runs pending migrations for the current environment.
# 3. db:seed    - loads db/seeds.rb (seeds must be idempotent - they are
#    re-run on every container start).
# 4. Exec the command (default: rails server on 0.0.0.0:3000).
#
# Why not `rails db:prepare` / `rails db:create`? In Rails 8, with
# RAILS_ENV=development those tasks create/prepare ALL environments'
# databases (development AND test), and the dev MySQL user only has
# privileges on the development database, so they abort with
# "Access denied ... to database 'app_test'". See bin/docker-db-setup.rb.
#
# Compose already gates this container on the `db` healthcheck
# (depends_on: condition: service_healthy); the retry loop below is a
# second layer of defense for manual `docker run` starts and for MySQL
# finishing its post-"alive" initialization (privilege flush, etc.).
set -u

DB_HOST="${DB_HOST:-db}"
DB_PORT="${DB_PORT:-3306}"

echo "==> Waiting for MySQL at ${DB_HOST}:${DB_PORT} ..."
tries=0
until bundle exec ruby bin/docker-db-setup.rb; do
  tries=$((tries + 1))
  if [ "$tries" -ge 30 ]; then
    echo "ERROR: MySQL at ${DB_HOST}:${DB_PORT} not ready after ${tries} attempts" >&2
    exit 1
  fi
  echo "    db not ready (attempt ${tries}/30), retrying in 2s..."
  sleep 2
done

bundle exec rails db:migrate
bundle exec rails db:seed
echo "==> Database ready (create/migrate/seed complete)."

exec "$@"
