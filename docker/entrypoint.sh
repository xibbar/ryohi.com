#!/bin/sh
set -eu

# Never use this entrypoint for production or a database outside Compose.
case "${RAILS_ENV:-}:${DATABASE_URL:-}" in
  development:postgresql://ryohi:local-only@db:5432/ryohiseisan_development) ;;
  test:postgresql://ryohi_test:local-test-only@test-db:5432/ryohiseisan_test) ;;
  *) echo "Refusing to run outside the isolated local database configuration." >&2; exit 1 ;;
esac

# Gemfile.lock currently lists only macOS. Resolve the Linux platform on first run.
bundle _2.3.18_ lock --add-platform x86_64-linux
bundle _2.3.18_ check || bundle _2.3.18_ install --jobs 4 --retry 3

case "${1:-web}" in
  web)
    [ "$RAILS_ENV" = development ] || exit 1
    npm ci --legacy-peer-deps --no-audit --no-fund
    npm run build-dev
    bundle exec rails db:prepare
    rm -f tmp/pids/server.pid
    exec bundle exec rails server -b 0.0.0.0 -p 3900
    ;;
  test)
    [ "$RAILS_ENV" = test ] || exit 1
    npm ci --legacy-peer-deps --no-audit --no-fund
    npm run build-dev
    bundle exec rails db:prepare
    exec bundle exec rake test
    ;;
  *) exec "$@" ;;
esac
