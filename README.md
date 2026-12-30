# 旅費精算書作成システム

https://ryohi.com/ で公開してる旅費精算書作成システムです。

## 開発環境

Ruby 3.4.13、Rails 8.1.4.1、PostgreSQL 15を使用します。
`docker compose up -d --build web` で起動し、http://127.0.0.1:3900/ を開きます。
全テストは `docker compose --profile test run --rm --build test` で実行します。

Rails 4.2版とは別のComposeプロジェクトとDBを使用します。旧環境のデータは自動移行されません。

[Dockerでの開発・テスト手順](docs/docker-development.md)
