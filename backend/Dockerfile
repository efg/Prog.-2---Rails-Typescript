# Rails 8.1 API on Ruby 3.4.
#
# The full (non-slim) ruby image ships the build toolchain and
# libmysqlclient needed to compile the native `mysql2` extension.
#
FROM ruby:3.4

# No system packages needed: ruby:3.4 already includes build-essential,
# libmysqlclient-dev and the MySQL client tools (mysql, mysqladmin).
ENV BUNDLE_PATH=/usr/local/bundle \
    RAILS_ENV=development \
    RAILS_LOG_TO_STDOUT=1 \
    RAILS_SERVE_STATIC_FILES=1

WORKDIR /app

# Install gems first so this layer stays cached while app code changes.
# Gems live in BUNDLE_PATH (outside /app), so the dev-time bind mount of
# /app does not shadow them.
COPY Gemfile Gemfile.lock ./
RUN bundle install

# Ship the app in the image too, so it runs even without the bind mount.
COPY . .

EXPOSE 3000

# bin/docker-entrypoint.sh waits for a ready database (db:prepare),
# then execs the command (default: rails server on 0.0.0.0:3000).
ENTRYPOINT ["bin/docker-entrypoint.sh"]
CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0", "-p", "3000"]
