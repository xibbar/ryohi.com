# 旅費com の PostgreSQL バックアップ

Kamal で管理する PostgreSQL 18 コンテナに対し、VPS の systemd から pg_dump を実行する。毎日 03:00 JST、停止中に逃した分は起動後に一度実行する。保存先は /var/lib/ryohi-db-backup、DB 名ごとに成功した直近14世代。DB ロール、外部ファイル、Kamal の秘密情報は含まない。保存ファイルは非暗号化で所有者のみ読み書きできる。同じ VPS のディスク障害には別途外部保管が必要。

## 本番切り替え時のみ

1. 新 VPS に ops/db-backup ディレクトリと検証済みの Mitamae 2.0.0 を転送する。以下は新 VPS 上で、このディレクトリから実行する。Mitamae は定義とスクリプトを配置するだけでタイマーを有効化しない。
2. 本番用のコンテナと DB 名を確定し、下記の例を実際の名前に合わせて /etc/ryohi-db-backup.conf に保存する。検証用のコンテナや DB 名は指定しない。ubuntu ユーザーの Docker 利用権限と、コンテナ内のローカルソケットから ryohi ロールで接続可能なことが前提。

```ini
DB_CONTAINER=ryohi-production-db
DB_NAME=ryohi_production
```

3. ドライランと配置後、最初のバックアップを手動で実行する。

```sh
sudo ./mitamae local --dry-run default.rb
sudo ./mitamae local default.rb
sudo systemctl daemon-reload
sudo systemctl start ryohi-db-backup.service
sudo journalctl -u ryohi-db-backup.service -n 20
```

4. 書き込みを止めた状態で、下記の例の変数に実際のコンテナ名、DB名、ログに表示された保存パスを設定して確認する。信頼できるアーカイブに限る。復元先はネットワークなしの使い捨てコンテナで、同じ PostgreSQL イメージを使う。データ領域は 256 MiB の tmpfs。データ量が増えたら容量と空きメモリを確認する。public 内のテーブルの行数と行内容、シーケンスの値、無効インデックスの有無を照合する。取得後に元 DB が更新されると差異が生じる。

```sh
./check-restore "$DB_CONTAINER" "$DB_NAME" "$ARCHIVE"
```

5. 復元成功を確認してから定期実行を有効化する。

```sh
sudo systemctl enable --now ryohi-db-backup.timer
systemctl list-timers ryohi-db-backup.timer
```

失敗時は systemctl --failed と journalctl -u ryohi-db-backup.service を確認する。メール通知は未設定。停止には sudo systemctl disable --now ryohi-db-backup.timer を使う。
