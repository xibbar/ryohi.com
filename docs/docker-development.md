# 旅費comのRails 7開発環境

PR #60の先頭（`rails_upgrade` の `104c412`）とDocker設定（`652e133`）を基にした検証用環境です。
Ruby 3.0.0、Rails 7.0.5、PostgreSQL 15を使います。既存のRails 4.2環境と並行して利用できます。
本番データや本番の認証情報は使わず、外部には公開しないでください。

## 起動

Docker Composeを用意します。Colimaを使う場合は必要に応じて `colima start` を実行します。
この作業ツリーで以下を実行してください。

```sh
docker compose up -d --build web
docker compose logs -f web
```

初回はネイティブGemをコンパイルします。Pumaの起動後に http://127.0.0.1:3900/ を開きます。
開発メールは `tmp/mails/` に保存します。サーバー再起動時にセッション鍵が変わるため、再ログインしてください。
開発DBは専用ボリュームに保存します。停止には `docker compose --profile test down` を使います。

## テストとカバレッジ

```sh
docker compose --profile test run --rm --build test
```

テストDBは専用コンテナの一時領域に置きます。テスト結果はターミナル、行カバレッジは `coverage/index.html` で確認できます。

## PR #60の開発方針

1. 旅費計算、月別印刷の表示内容、弥生CSV、従業員更新の回帰テストを追加します。
2. 旧V8、LESS、Ruby Sass、Bootstrap 3用の日時選択などの依存を整理します。Nokogiriはコンテナ内でビルドします。
3. CoffeeScriptの処理をJavaScriptとJS ERBに移し、既存の画面で使うjQueryとUJSは維持します。
4. Bootstrap 5の配布CSSとesbuildでまとめたJavaScriptを使います。メニュー、カルーセル、管理画面の操作はブラウザでも確認します。

JavaScriptを変更したら `docker compose exec web npm run build-dev` で再ビルドします。
依存関係はロックファイルで固定しています。Gemやnpmパッケージの変更時はロックファイルも更新します。
