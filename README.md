# 旅費精算書作成システム

https://ryohi.com/ で公開してる旅費精算書作成システムです。

## Dockerでのローカル開発

Docker Composeとlinux/amd64の実行環境が必要です。Apple Siliconでは
Colimaのx86エミュレーションを利用できます。Colimaが停止中なら
`colima start` を実行してください。

```sh
docker compose up -d --build
docker compose logs -f web
```

起動時に開発DBのマイグレーションが実行されます。
起動後に http://localhost:3030/ を開いてください。
初回はGemのコンパイルとアセットの生成に時間がかかります。

- ソースはホストの作業ディレクトリと共有します。Gemfileやロックファイルを変更したら再ビルドしてください。
- 開発用のメールは外部へ送信せず、`tmp/mails/` に保存します。新規登録時の確認リンクもここで確認できます。
- `docker compose exec web bundle exec rails console` でコンソールを開きます。
- `docker compose down` で停止します。PostgreSQLのデータは名前付きボリュームに残ります。再起動は `docker compose up -d` です。

Ruby 2.3とRails 4.2を使用する旧バージョンの動作確認用です。
外部公開や本番データの利用は避けてください。

Docker開発環境では起動ごとにセッション鍵を生成するため、サーバー再起動後は再ログインしてください。

### テスト

開発DBとは別の `ryohiseisan_test` を使います。

```sh
docker compose exec -e RAILS_ENV=test web bundle exec rake db:create db:migrate test
```
