# 新VPSでの非公開デプロイ検証

この作業ツリーの config/deploy.yml は試験専用。旧本番、DNS、実データは使わない。
Ubuntu・Docker は Mitamae 側で準備済みとする。アプリは現時点の Ruby 3.4.13 / Rails 8.1.4.1 を使う。
サポート中のバージョンへの更新、バックアップと復元、TLS、メール、DB移行を済ませてから公開を判断する。

## Macでの初回準備

Ruby 3.4 と Bundler、SSHエージェントが必要。
SSH 転送でソースを渡して VPS 上でイメージをビルドする。localhost:5555 はイメージ名の接頭辞としてのみ使い、レジストリには接続しない。
接続先のホスト鍵を照合し、known_hosts に登録しておく。

```sh
# Macの初回設定。以後は新VPSへの接続時に自動で読み込む。
ssh-add --apple-use-keychain ~/.ssh/id_ecdsa
# 初回のみ。既存のDBを使う場合は元の preview.env を復元する。
bin/init-preview 192.0.2.1  # 新VPSのIPv4に置き換える
bin/preview-kamal accessory boot db
bin/preview-kamal proxy boot
```

認証情報は ~/.config/ryohi/preview.env に保存する。既存ファイルへの上書きは拒否する。
PostgreSQL 18 の永続ボリュームは ryohi-preview-pg18。初回に deploy/init.sql で
権限を限定した ryohi ロールを作成する。ホスト側へDBポートを公開しない。
Kamal の設定表示や詳細ログに秘密情報が含まれ得るので共有しない。

## デプロイ

```sh
bin/deploy-preview
bin/preview-kamal details
```

bin/deploy-preview は git ls-files で指定したアプリの追跡済みファイルを作業ツリーから転送する。
未コミットの編集も反映される。新規ファイルは git add してから実行する。
ビルド後に Kamal の app boot でこのバージョンを起動し、bin/check-preview で疎通を確認する。
通常の kamal deploy は Mac でビルドするので、この手順では使わない。
過去のイメージは VPS に残るため、定期的に容量を確認する。
初回はDBの起動完了後に実行。Webは1台で、起動時に db:prepare を実行する。
アプリを戻してもDB変更は戻らない。既存のプロキシがある場合はバインド先を必ず確認する。

## ブラウザで確認

```sh
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:3902:127.0.0.1:18080 ubuntu@192.0.2.1  # 新VPSのIPv4に置き換える
```

http://127.0.0.1:3902/ を開く。終了は Ctrl-C。試験モードでメール送信と
HTTPSリダイレクトを停止しているため、HTTPポートは外部に公開しない。
試験専用の架空データだけを使う。
