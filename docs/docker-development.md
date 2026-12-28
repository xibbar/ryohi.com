# Dockerで旅費comを開発する

本番・既存ローカルDBを変更せず、rails_upgrade（Ruby 3.0.0 / Rails 7.0.5）を起動・検証する構成です。

## 初回の準備

MacのDocker Desktopを起動し、Docker Compose v2を利用します。既存作業ディレクトリを変更せず試す場合:

```sh
git clone -b docker-development https://github.com/xibbar/ryohi.com.git ryohi-docker
cd ryohi-docker
docker compose build web
docker compose up web
```

ブラウザで http://localhost:3900 を開いてください。DBはCompose内部にのみ公開されます。開発中のメールは実送信されません。

初回はGemfile.lockにx86_64-linuxを追加するため、Gitの差分が発生します。Gemの解決結果は確認してからコミットしてください。
Ruby 3.0.0と旧libv8/therubyracerを維持するため、Railsコンテナはlinux/amd64で実行します。Apple Siliconではエミュレーションが必要になり、初回ビルドが遅くなることがあります。

## テストとカバレッジ

```sh
docker compose --profile test run --rm test
```

Rakeの既存テストを実行します。SimpleCovが既に有効なので、実行後に coverage/index.html を確認します（テスト初期化以前に失敗した場合は生成されません）。test-dbは開発DBとは別のコンテナ・ネットワークで、停止時にはDBが消去されます。
初回は開発側とテスト側を同時に起動せず、Gemfile.lockへの書き込み競合を避けてください。

個別コマンド:

```sh
docker compose run --rm web bundle exec rails console
docker compose --profile test run --rm test bundle exec rake test TEST=test/models/schedule_test.rb
docker compose --profile test down
```

通常の停止では開発DBの名前付きボリュームは保持されます。実データや本番の資格情報は持ち込まないでください。

## 注意

Ruby 3.0.0、Rails 7.0.5、旧Debianベースは現状再現のためだけに使用します。公開運用向けではありません。Dockerでの初回ビルド、依存関係のLinux互換性、テスト成否は実行環境で確認後に調整します。
