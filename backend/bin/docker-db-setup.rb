# Creates the CURRENT environment's database if it does not exist (idempotent).
#
# Deliberately bypasses the Rails db tasks: in Rails 8, `db:create` (and
# `db:prepare`) operate across ALL environments when RAILS_ENV is development
# (they create development AND test), and the dev MySQL user only has
# privileges on the development database - those tasks abort with
# "Access denied for user 'devuser'@'%' to database 'app_test'".
#
# Environment: DB_HOST, DB_PORT, DB_USERNAME, DB_PASSWORD, DB_DATABASE
# (exported by the compose `api` service).
require "mysql2"

db = ENV.fetch("DB_DATABASE")
client = Mysql2::Client.new(
  host: ENV.fetch("DB_HOST"),
  port: ENV.fetch("DB_PORT", "3306").to_i,
  username: ENV.fetch("DB_USERNAME"),
  password: ENV.fetch("DB_PASSWORD")
)
client.query(%(CREATE DATABASE IF NOT EXISTS `#{db}` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci))
puts "database '#{db}' ready"
client.close
