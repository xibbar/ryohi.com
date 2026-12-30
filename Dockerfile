FROM node:22-bookworm-slim AS node
FROM ruby:3.4.13-bookworm

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
 && node --version \
 && gem install bundler -v 4.1.0 --no-document

WORKDIR /app
ENV BUNDLE_FROZEN=true
ENV TZ=Asia/Tokyo
COPY docker/entrypoint.sh /usr/local/bin/ryohi-entrypoint
RUN chmod +x /usr/local/bin/ryohi-entrypoint
ENTRYPOINT ["/usr/local/bin/ryohi-entrypoint"]
CMD ["web"]
