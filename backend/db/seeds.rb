# Seed sample data for GET /messages.
#
# This file is re-run on EVERY api container start (bin/docker-entrypoint.sh
# runs `rails db:seed` after migrations), so it must be idempotent: each
# sample is keyed by a stable `key` and upserted, never duplicated.
SAMPLE_MESSAGES = [
  {
    key: "welcome",
    title: "Welcome to the sample API",
    body: "This message was seeded into MySQL by Rails and is served as JSON by GET /messages.",
    author: "seed"
  },
  {
    key: "stack",
    title: "The stack behind this page",
    body: "React + Vite (frontend) -> Rails 8.1 API (backend) -> MySQL 8.4 (db), all running in Docker Compose.",
    author: "seed"
  },
  {
    key: "hello",
    title: "Hello from the container",
    body: "Edit db/seeds.rb on the host, restart the api service (docker compose restart api), and this list updates.",
    author: "seed"
  }
].freeze

SAMPLE_MESSAGES.each do |attrs|
  message = Message.find_or_initialize_by(key: attrs[:key])
  message.assign_attributes(attrs)
  message.save!
  puts "seeded message ##{message.id} (#{attrs[:key]})"
end
