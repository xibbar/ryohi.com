# Download locked gems with modern TLS, independently of Ruby 2.3's OpenSSL.
FROM --platform=$BUILDPLATFORM curlimages/curl:8.12.1 AS gems
WORKDIR /tmp
COPY Gemfile.lock .
RUN mkdir cache && cd cache && \
    { echo bundler-1.17.3; awk '/^    [^ ]+ [(]/ {gsub(/[()]/,"",$2); print $1 "-" $2 ($1=="libv8" ? "-x86_64-linux" : "")}' ../Gemfile.lock; } \
    | xargs -P 8 -n 1 sh -ec 'curl -fsSL --retry 4 -O "https://rubygems.org/gems/$1.gem"' sh

FROM ruby:2.3.8
WORKDIR /app
COPY Gemfile Gemfile.lock ./
COPY --from=gems /tmp/cache vendor/cache
RUN gem install --local --no-document vendor/cache/bundler-1.17.3.gem && \
    bundle _1.17.3_ config build.nokogiri --use-system-libraries && \
    bundle _1.17.3_ install --local --jobs 4 --frozen
