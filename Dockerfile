# Local development/test only: preserve rails_upgrade's Ruby version.
# The old libv8/therubyracer gems require amd64; see compose.yml.
FROM node:22-bullseye-slim AS node
FROM ruby:3.0.0-buster

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
 && node --version \
 && gem install bundler -v 2.3.18 --no-document

WORKDIR /app
ENV TZ=Asia/Tokyo
COPY docker/entrypoint.sh /usr/local/bin/ryohi-entrypoint
RUN chmod +x /usr/local/bin/ryohi-entrypoint
ENTRYPOINT ["/usr/local/bin/ryohi-entrypoint"]
CMD ["web"]
