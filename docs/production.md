# 旅費com 本番環境の準備

Kamal 2.13 の本番専用ファイルは `config/deploy-production.yml`。Mac から `bin/production-kamal` で使う。引数なしの kamal コマンドは検証用の config/deploy.yml を読むので混用しない。

| 項目 | 本番 | 検証 |
| --- | --- | --- |
| サービス | ryohi-production | ryohi-preview |
| PostgreSQL | ryohi-production-db | ryohi-preview-db |
| DB | ryohi_production | ryohi_preview またはリハーサル用DB |
| 永続ボリューム | ryohi-production-pg18 | ryohi-preview-pg18 |
| DBネットワーク | ryohi-production-private（internal） | kamal |

## 起動済みの環境での確認

```sh
bin/production-kamal check
bin/production-kamal accessory details db
```

本番DBのポートは公開しない。WebはKamalの標準ネットワークと本番専用ネットワークの両方を使う。DBに直接接続するのは本番用アプリだけ。PostgreSQL 18 のイメージは検証済みのダイジェストに固定した。更新時は復元テストを行いダイジェストを更新する。

## 新規構築時の手順

1. Mac に Ruby 3.4、Bundler、SSH鍵と確認済みのVPSホスト鍵を用意する。SMTPの設定は [メール手順](production-mail.md) を参照する。
2. 初回だけ `bin/init-production` を実行する。生成先は Mac の ~/.config/ryohi/production.env（0600）。DB管理用、アプリのDB接続用、Railsのセッション署名、管理画面用の値は別々に生成する。秘密情報は安全な保管先にもバックアップする。既存環境では必ず当初のファイルを復元する。ファイルを作り直しても既存DBのパスワードは変更されない。
3. `bin/production-kamal check` を実行する。秘密の値が出る可能性があるため、kamal config の出力は共有しない。
4. 新VPSで初回のみ `docker network create --internal ryohi-production-private` と `docker volume create ryohi-production-pg18` を実行する。既存の同名リソースは所有者と用途を確認する。
5. Macで `bin/production-kamal accessory boot db` を実行する。初回に deploy/init-production.sql で専用ロールを作成する。DBの初期化時だけ実行される。
6. `bin/build-production` は現在の作業ツリーから git 管理下の対象ファイルを新VPSに送りイメージを作る。未コミットの変更も反映される。稼働中のコンテナやDNSは変更しない。

## 切り替え前の注意

- Web起動後に [HTTPS手順](production-https.md) で専用プロキシの転送先を登録する。共有プロキシの再起動や kamal setup は行わない。
- 旧本番の最終ダンプを取り込むまでは本番DBを空に保つ。db:prepare や db:schema:load は実行しない。旧版のダンプは public スキーマ作成を含むため、既存の空スキーマとの重複に注意する。復元先の確認、書き込み停止、バックアップ、復元、件数照合、マイグレーションを順に行う。Web起動時には未適用のマイグレーションを検出して停止する。
- 本番イメージでの起動前に管理画面の認証情報、メールとSSLの運用を確認する。新しいセッション鍵のため切り替え後は再ログインが必要。
- 本番移行時に [バックアップ手順](db-backup.md) のコンテナ名とDB名を上記に合わせ、復元確認後にタイマーを有効にする。

## iPhoneアプリの連携

本番のWebコンテナは RYOHI_MOBILE_API=1 でOAuthとAPIを有効にする。停止時はこの設定を外して再デプロイする。関連付けは /.well-known/apple-app-site-association で配信し、アプリの署名と一致することを確認する。

公開クライアントの登録には対象Webコンテナ内で次を実行する。同じ戻り先なら同じ公開IDを返す。アプリに秘密鍵を埋め込まない。

```sh
MOBILE_REDIRECT_URI=https://ryohi.com/ios/callback MOBILE_WRITE=1 bundle exec rake mobile:register
```

VPSのubuntuユーザーで ops/purge-mobile-submissions を ~/.local/bin/ryohi-purge-mobile-submissions に配置し、crontab で毎時17分に実行する。24時間を過ぎた再送用の記録だけが削除対象となる。稼働中の本番Webコンテナが1つに特定できない場合は実行せず、次の定期実行を待つ。
