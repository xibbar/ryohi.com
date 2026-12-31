# 旅費com の本番メール

送信元は support@ryohi.com。さくらの ryohi.sakura.ne.jp の 587 番に STARTTLS で接続し、証明書を検証してから support@ryohi.sakura.ne.jp で認証する。外部の SMTP サーバーを使うので、新 VPS にメール受信用のポートは開けない。

## 本番用 Kamal 設定への組み込み

本番専用の設定ファイルで以下を指定する。検証用の config/deploy.yml と bin/preview-kamal は使用しない。deploy/production.secrets は環境変数の参照のみを保存する。MAIL_PASSWD はデプロイ元の Mac の ~/.config/ryohi/production-mail-password から Kamal が読み込む。保存先のディレクトリは 0700、ファイルは 0600 で管理する。他の値はリポジトリ外で管理し、本番デプロイプロセスに渡す。検証用の認証情報や DB は流用しない。

```yaml
secrets_path: deploy/production.secrets
env:
  secret:
    - SECRET_KEY_BASE
    - DATABASE_URL
    - ADMIN_USER
    - ADMIN_PASS
    - MAIL_PASSWD
```

上記は destination を指定しない本番専用の設定を想定する。DB 用の POSTGRES_PASSWORD と RYOHI_DB_PASSWORD は同じ secrets_path から DB コンテナだけに渡す。
本番では RYOHI_REHEARSAL を設定しない。MAIL_PASSWD が未設定または空の場合は起動時に失敗する。
検証用コンテナでは RYOHI_REHEARSAL=1 を維持し、MAIL_PASSWD を渡さない。アセット生成もこのモードで行う。

## 確認

1. 送信を伴わない認証確認には本番用コンテナで以下を実行する。設定値やデバッグログを出力しない。

```sh
bundle exec rails runner '
  require "net/smtp"
  abort unless Mailer.delivery_method == :smtp && Mailer.perform_deliveries
  s = Mailer.smtp_settings
  smtp = Net::SMTP.new(s.fetch(:address), s.fetch(:port))
  smtp.open_timeout = s.fetch(:open_timeout)
  smtp.read_timeout = s.fetch(:read_timeout)
  smtp.enable_starttls
  smtp.start(s.fetch(:domain), s.fetch(:user_name), s.fetch(:password), s.fetch(:authentication)) { puts "SMTP AUTH OK" }
'
```

2. 実送信は宛先と許可を確認してからテスト専用アドレスに限定する。差出人、文字化け、HTTPS リンク、受信ヘッダーの SPF・DKIM・DMARC 判定を確認する。
3. MX と SendGrid の DNS は維持する。SPF は実際の送信経路を確認したうえで見直す。
