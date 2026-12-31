# ryohi.com の HTTPS

## 本番の自動更新

2026-12-31 に本番専用の ryohi-production-proxy で自動更新を有効化した。ops/production-https は既定で auto を使う。共有プロキシ向けの deploy/production-proxy.yml は読み込まない。TCP 80・443 と ryohi.com の名前解決を維持する。

初回の新規発行で ACME が Certificate not found を返したため、事前発行済みの有効な証明書と鍵を VPS 内で一度だけ ACME キャッシュに移した。ボリューム ryohi-production-proxy-config 内の certs は秘密鍵を含むため削除、上書き、ログ出力を避ける。再デプロイで手動証明書をコピーし直さない。更新の成否は下記の外部確認で有効期限の延長を確認する。初期証明書の期限は 2027-03-31 07:37 JST。

自動発行に失敗した場合は、事前取得分が有効な間に限り、稼働中のバージョンを確認して以下で復旧する。事前取得分は自動更新されない。復旧後も外部接続を確認する。

```sh
ssh -T -F deploy/ssh_config ubuntu@153.126.178.17 "bash -se -- ${version:?} manual" < ops/production-https
```

## 公開前の確認

- 既存の config/deploy.yml は検証専用。検証プロキシにはホスト名を限定しない経路があり、DBのコピーにつながる。ポートの付け替えや設定の継承は行わない。
- Kamal 2.13 は同じ Docker ホストで kamal-proxy を共有する。検証用はループバック限定とし、本番専用の ryohi-production-proxy を独立したネットワークとボリュームで運用する。新しいサービス名だけでは分離できない。再起動で検証経路が復活しないことも確認する。
- 本番プロキシには ryohi.com だけを登録する。初回の公開時は /up とログイン画面で疎通を確認する。DB、Rails の 8080 番および検証ポートは公開しない。
- 本番の Rails は RYOHI_REHEARSAL を設定せずに起動する。プロキシが X-Forwarded-Proto を設定する。/up には認証を要求しない。
- VPS のパケットフィルターと OS の両方で TCP 80、443 の到達性を確認する。DNS の A と AAAA、CAA を確認する。証明書の保存先を永続化し、再デプロイで消さない。

## 初回起動と公開

最終データ移行と照合の完了後、Mac のリポジトリ直下で実行する。初回のバージョンを示す。DNS 切り替え前に事前取得した証明書を使う場合だけ上記の manual を指定する。Web 起動だけでは専用プロキシの転送先は更新されない。公開後は DNS 変更前でもホスト名を指定した外部アクセスで書き込みが可能になる。

```sh
version=production-20261230234226
bin/production-kamal app boot --version "$version"
ssh -T -F deploy/ssh_config ubuntu@153.126.178.17 "bash -se -- $version" < ops/production-https
```

## 証明書と切り替え

本番切り替えの前に新 VPS で Certbot の DNS-01 認証を使い、ryohi.com の証明書を取得する。旧 JPRS の秘密鍵はコピーしない。認証用の TXT は発行成功後に今回の値だけ削除する。A、MX、SPF、DKIM は発行作業では変更しない。

Certbot の保存先は新 VPS の Docker ボリューム ryohi-letsencrypt。ボリューム内の live/ryohi.com/fullchain.pem と privkey.pem は archive 配下へのシンボリックリンク。秘密鍵をリポジトリやログに出さない。この手動認証の証明書は自動更新されない。切り替え前に有効期限を確認する。

初回の本番公開には事前取得した証明書と新しい秘密鍵をカスタム証明書として設定する。上記の ssl: true だけではこの証明書は使われない。事前発行が失敗した場合は旧本番を維持し、TXT の値と反映を確認する。

1. 旧 A レコードと TTL を控える。旧本番の書き込みを止め、最終データ移行と件数確認を完了する。新環境でも確認完了までは利用者の書き込みを許可しない。
2. 本番用の独立した設定でプロキシを起動する。検証用の経路がなく、外部から TCP 443 に到達できることを確認する。DNS 変更前に下記の --resolve を使って事前取得した証明書の有効性を検証する。
3. ryohi.com の A レコードを 153.126.213.56 から 153.126.178.17 に変更する。権威 DNS と外部のリゾルバーで切り替わりを確認する。古いキャッシュが残る間は旧環境のメンテナンス表示を維持する。
4. DNS の反映後は事前取得した証明書の期限前に Kamal Proxy の自動発行・更新へ移行する。自動発行に失敗したら有効な事前取得証明書の設定に戻す。

切り替え後は以下を実行し、HTTP の転送先、証明書のホスト名と信頼チェーン、有効期限、アプリの応答を確認する。別回線から通常の名前解決でも確認する。

```sh
dig +short ryohi.com A
dig +short ryohi.com AAAA
curl -sSI --resolve ryohi.com:80:153.126.178.17 http://ryohi.com/
curl -fsS --resolve ryohi.com:443:153.126.178.17 https://ryohi.com/up
openssl s_client -connect 153.126.178.17:443 -servername ryohi.com -verify_hostname ryohi.com -verify_return_error </dev/null | openssl x509 -noout -issuer -dates
```

正常時は HTTP が https://ryohi.com/ に転送され、証明書検証が成功し、/up が HTTP 200 と ok を返す。通常の名前解決でも新 VPS につながることを確認してから新環境の書き込みを許可する。

## 本番切り替え中に HTTPS 障害が起きた場合

書き込み停止を維持し、`docker logs --since 10m ryohi-production-proxy` でエラーを確認する。DNS の反映、誤った AAAA、CAA の発行制限、443 番への到達性を確認し、原因を解消するまで発行を繰り返さない。復旧を優先する場合は新環境で書き込みが発生していないことを確認し、A レコードを控えた旧 IP に戻して旧本番のみを再開する。新環境で書き込みがあった場合は両方の書き込みを停止し、データ差分を確認してから切り戻す。

参考にした資料は [Kamal Proxy](https://kamal-deploy.org/docs/configuration/proxy/) と [Let's Encrypt の認証方式](https://letsencrypt.org/docs/challenge-types/)。

## DNS変更前の検証経路

新VPSの検証用 Kamal Proxy にだけ、ryohi.com 用の ryohi-preview-tls を追加する。検証用の HTTP 経路は残る。秘密鍵は新VPS内の専用ボリューム間でコピーし、プロキシ実行ユーザーのみ読み取り可能にする。検証用Webコンテナを入れ替えた場合は転送先の再登録が必要。これは Kamal の通常の app boot では更新されない。

以下は旅費comのルートから実行する。ヘルパーには検証済みのローカルイメージIDを指定する。証明書を取り扱うので出所不明のイメージは使用しない。

```sh
ssh -F deploy/ssh_config -i ~/.ssh/id_ecdsa ubuntu@153.126.178.17 \
  'TLS_HELPER_IMAGE=sha256:10a3ddedb73beacd0309bdc1fa3c967bfebc2b06231f8ccd496513ce17f1bd19 bash -se' < ops/preview-https
ssh -F deploy/ssh_config -i ~/.ssh/id_ecdsa ubuntu@153.126.178.17 \
  'curl --noproxy "*" --connect-to ryohi.com:443:127.0.0.1:18443 -fsS https://ryohi.com/up'
```

検証環境は HTTP も併用するため、セッション Cookie の Secure 属性と HSTS は本番設定で別途確認する。検証用ポートを外部に公開しない。

検証環境の廃止時に次を実行し、検証用 HTTPS 経路と鍵のコピーを削除する。Certbot の原本は維持する。ワイルドカードの検証用 HTTP 経路も別途撤去し、本番と分離したことを必ず確認する。

```sh
ssh -F deploy/ssh_config -i ~/.ssh/id_ecdsa ubuntu@153.126.178.17 \
  'bash -se -- remove' < ops/preview-https
```
