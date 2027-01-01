# 旅費comのiPhone連携とAPI v1

調査基準は master の ff7a885（PR #68）。Phase 3まで実装。OAuthと参照・登録APIは初期状態ではテスト環境のみ有効。[OpenAPI草案](openapi.yaml) は業務APIの契約を記述する。例は架空のデータ。

## 最初に実現すること

外出先で社員を選び、出張と交通費を一度に登録する。通信が途中で切れても同じ操作を再送でき、帰社後には既存Webの月報で同じ金額を確認できる。RailsとPostgreSQLを引き続き使用し、WebとAPIで計算、所属確認、集計を共有する。最初はオンライン限定。会社・社員・単価の管理、印刷、弥生出力、アカウント管理はWebに残す。

## Phase 3の登録手順

既定ではアプリを読み取り専用で登録する。登録を許可するクライアントだけ、管理者が次のコマンドを実行する。同じ戻り先のクライアントがあれば権限の上限を拡張する。既存のトークンや更新トークンに登録権限は追加されない。

```sh
docker compose run --rm -e MOBILE_REDIRECT_URI=https://app.example.test/callback -e MOBILE_WRITE=1 web bundle exec rake mobile:register
```

アプリは `scope=travel%3Aread%20travel%3Awrite` で再認可を求める。閲覧のみなら `travel:read` を使う。登録専用の `travel:write` でも登録先の出張詳細が返る。GETの呼び出しには `travel:read` が必要。

両POSTとも Authorization ヘッダー、Content-Type に application/json、Idempotency-Key に操作ごとのUUIDを指定し、クエリなしで送信する。以下は架空のIDを使った入力例。

```http
POST /api/v1/schedules HTTP/1.1
Authorization: Bearer <access_token>
Content-Type: application/json
Idempotency-Key: 523f6459-146d-44c2-8318-560044512487

{"employee_id":3,"date":"2026-12-16","days":1,"destination":"仙台","business":"商談","daily_allowance_id":4,"trip_expenses":[{"section":"東京〜仙台","way":"新幹線","round":true,"price":22400}]}
```

成功時は201の data.id を次の出張IDに使う。明細の追加には別のキーを発行する。いずれのレスポンスも出張詳細GETと同じ項目を持つ。再送時には最初の成功時の内容が返るので、最新の状態はGETで確認する。

```http
POST /api/v1/schedules/21/trip_expenses HTTP/1.1
Authorization: Bearer <access_token>
Content-Type: application/json
Idempotency-Key: 607dd43f-b754-4cd1-a60c-6c3ce7f29d05

{"section":"仙台駅〜訪問先","way":"バス","round":false,"price":250}
```

[登録テスト](../../test/controllers/mobile_write_test.rb) と [同時送信テスト](../../test/controllers/mobile_concurrent_write_test.rb) で確認する。公開前に新規テーブル mobile_submissions のマイグレーションと、期限切れデータの定期削除を準備する。

## Phase 2の使い方

Doorkeeper 6を使い、認可コード、更新、失効と6つのGETを実装した。テスト環境は常に有効。その他の環境では起動時に `RYOHI_MOBILE_API=1` がある場合だけルートを追加する。新しいテーブルはユーザーのパスワード変更・無効化でも参照するため、フラグにかかわらず新しいコードの起動前にマイグレーションを適用する。

### ローカル検証

開発用DBにのみ適用し、コールバックにはアプリで管理するHTTPS URLを指定する。以下の example.test は説明用。登録タスクが表示する公開用の client_id を使う。同一URLで再実行すると同じIDを返す。

```sh
docker compose up -d db
docker compose run --rm web bundle exec rails db:migrate
docker compose run --rm -e MOBILE_REDIRECT_URI=https://app.example.test/callback web bundle exec rake mobile:register
docker compose run --rm --service-ports -e RYOHI_MOBILE_API=1 web
```

通常のwebサービスが起動中なら同じポートを使うので先に停止する。自動検証は `docker compose --profile test run --rm test`。テストは架空の利用者とクライアントを作るため事前登録は不要。

### クライアントの手順

1. 認可要求ごとにランダムな state と verifier を作る。GET /oauth/authorize に client_id、登録時と完全一致する redirect_uri、response_type=code、scope=travel:read、state、code_challenge_method=S256、code_challenge を送る。challenge は verifier のSHA-256をパディングなしのBase64URLで表す。verifier は43〜128文字の英数字と記号 - . _ ~ に限定する。
2. 既存ログイン後、本人が閲覧を許可または拒否する。アプリは戻り先と state を照合する。拒否時は error=access_denied。認可コードは5分以内に一度だけ交換できる。
3. POST /oauth/token に grant_type=authorization_code、client_id、redirect_uri、code、code_verifier を送る。OAuthのトークン取得・更新・失効では application/x-www-form-urlencoded の本文を使う。クエリやクライアント秘密鍵は使わない。
4. GET /api/v1/me などのリクエストに `Authorization: Bearer <access_token>` を付ける。期限切れの契約では /me のみ利用可能。ほかの業務APIは403となる。WebのCookieだけでは401。
5. 更新は POST /oauth/token に grant_type=refresh_token、client_id、refresh_token を送る。成功時に新しいペアを保存し、旧ペアを破棄する。更新トークンの有効期間は発行から30日。更新の同時実行や旧トークンでの再試行は同じ系列の失効につながる。結果不明時は再認可する。
6. 解除は POST /oauth/revoke に client_id と token（最新の更新トークン）を送る。端末からもペアを消去する。各認可が独立した系列になる。

### 公開前の確認

- iOS側のUniversal Links、関連ドメイン、正規の戻り先URLを確定し、テストアカウントで実機確認する。プロキシと監視基盤のログに認証情報が残らないことも確認する。
- レート制限はRailsのキャッシュを使い、IPごとに認可とトークン処理は各60回/分、参照APIは180回/分。複数プロセス化の際は共有ストアを検討する。
- 公開前に旧データの欠損と範囲外の値を点検し、トークン履歴の保存期間と削除運用を決める。使用済み更新トークンは再利用の検知に使う。
- [OAuth統合テスト](../../test/controllers/mobile_oauth_test.rb) と [参照API統合テスト](../../test/controllers/mobile_api_test.rb) を参照。登録手順はPhase 3を参照。

## Phase 1での変更（PR #69）

- Webの出張作成・更新は [Schedule#save_for](../../app/models/schedule.rb) を共有する。更新対象は呼び出し元で必ず本人の schedules から取得し、許可した入力項目だけを渡す。変更後の社員は本人の有効社員、日当と宿泊費はその社員の会社に限定する。
- 宿泊費の所属は親の会社で固定。交通費のテンプレートは出張の会社に限定し、登録はPOSTのみ。交通費にも出張詳細と同じ期限確認を適用する。Webの出張一覧の閲覧条件は維持する。
- 日数または単価IDが変わった場合に再計算し、用件や行先だけの更新では保存済みの金額を保つ。月報画面と弥生出力は [MonthlyReport](../../app/models/monthly_report.rb) を共有する。
- [アクセス制御の回帰テスト](../../test/controllers/travel_access_test.rb) と [集計の回帰テスト](../../test/models/monthly_report_test.rb) を追加。既存の本番データ点検は別工程。

## 調査時点の状態と設計への影響

| 調査箇所 | 現状 | 対応 |
|---|---|---|
| [ルート](../../config/routes.rb)、[セッション](../../app/controllers/session_controller.rb)、[共通処理](../../app/controllers/application_controller.rb) | Sorceryによるブラウザログインとリダイレクトが中心。管理画面は別認証。バージョン付きAPIやOAuth発行ルートはない | WebのログインとCSRF保護を維持。管理者機能は公開対象外 |
| [交通費](../../app/controllers/trip_expenses_controller.rb)、[日当JSON](../../app/views/daily_allowances/index.json.jbuilder) | テンプレートの入力補助JSONがある。日当のJbuilderには旧社員単位の参照が残る | 専用の出力項目を定義。既存のGETによるテンプレート登録は引き継がない |
| [ユーザー](../../app/models/user.rb)、[会社](../../app/models/company.rb)、[社員](../../app/models/employee.rb) | User → Company → Employee → Schedule → TripExpense。社員は論理削除。Company#schedules は古い target_months 経由 | 本人の有効な社員経由で出張を検索。日当・宿泊費・テンプレートは会社経由。旧 employee_id や会社間の bridge を権限根拠にしない |
| [出張](../../app/controllers/schedules_controller.rb)、[宿泊費](../../app/controllers/accommodation_charges_controller.rb) | 出張作成時の社員チェックと更新時の処理に差がある。単価の所属確認が一律でなく、宿泊費や交通費テンプレートには全体検索がある | Webも含め、親から子を取得する処理を共通化。実装前に回帰テストを追加 |
| [出張モデル](../../app/models/schedule.rb)、[入力画面](../../app/views/schedules/_form.html.erb) | 保存前の検証時に金額を再計算。画面の日数は1〜30。日帰りでも宿泊単価未設定時に画面で登録できない場合がある | APIは日帰りに宿泊単価を要求しない。既存画面の挙動変更は別途判断 |
| [月報](../../app/controllers/monthly_reports_controller.rb)、[DB定義](../../db/schema.rb) | 出発日で対象月を判定。古い列にはNULLを許すものがあり、楽観ロック用の列はない | 公開前に必須項目の欠損、負額、日数範囲、所属不整合を件数で点検。実データの適合性は未確認。既存値を勝手に0に置換しない |

## アプリの操作とHTTP

すべて /api/v1 配下。リクエスト本文はJSONオブジェクトを直接送る。成功は data、一覧のページ情報は meta に入れる。日付は日本時間の暦日、金額は円の整数。Swiftでは合計にInt64を使う。

| 操作 | メソッドと相対パス | 結果 |
|---|---|---|
| 起動 | GET /me | 本人IDと expired。メール等は返さない |
| 会社選択 | GET /companies | 所有会社。1社なら自動選択 |
| 入力準備 | GET /companies/{company_id}/options | 有効社員、日当、宿泊費、交通費テンプレート。未設定は空配列 |
| 一覧 | GET /schedules?month=2026-12&page=1 | 全所有会社が対象。employee_id で絞り込み可能。出発日とIDの降順で20件ずつ |
| 詳細 | GET /schedules/{schedule_id} | 保存済み金額と交通費明細 |
| 出張登録 | POST /schedules | 交通費0〜50件を含めて一括保存。1件でも失敗したら全体を取り消す |
| 後から交通費追加 | POST /schedules/{schedule_id}/trip_expenses | 出張本体の単価を再計算せず、明細と合計を含む出張詳細を返す |
| 月報 | GET /employees/{employee_id}/monthly_report?month=2026-12 | 全ページ分の件数と金額内訳。該当なしはすべて0 |

月は必須。月初以上、翌月初未満の出発日を対象にし、月をまたぐ出張は全額を出発月に含める。一覧は対象ページの出張IDで交通費を一括集計する。月報は明細を出張単位で集計してから結合し、明細0件の出張も残す。日当・宿泊費が明細数倍にならないことをテストする。

### 金額の決め方

- 社員の所属会社から登録時の単価を取得する。アプリから計算済み金額や user_id は受け取らない。単価変更後も過去の参照は保存値を使う。
- 日帰りは one_day_allowance と宿泊費0円。宿泊単価IDは省略またはnull。2〜30日は宿泊単価IDが必須。日当は accommodation_day_allowance × 泊数 ＋ return_day_allowance、宿泊費は amount × 泊数。泊数は日数から1を引く。
- [交通費](../../app/models/trip_expense.rb)の price は往復時も支払総額。[テンプレート](../../app/models/expense_template.rb)は編集可能な初期値。既存の税率変更警告を needs_review で返す。
- 例として仙台日帰りの日当2,500円と新幹線往復22,400円で合計24,900円。OpenAPIのPOST例に収録。3日間で宿泊日当3,000円、帰着日2,000円、宿泊単価9,000円なら交通費を除き26,000円。

## 認証とアクセス制御

1. iPhoneは公開クライアントとし、[ASWebAuthenticationSession](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession) から /oauth/authorize を開く。[RFC 8252](https://www.rfc-editor.org/rfc/rfc8252.html) に沿って認可コードとPKCE S256を使う。登録済みのアプリ専用HTTPSリダイレクトURIを厳密に照合し、state を検証する。アプリに共通秘密鍵や利用者パスワードを保存しない。
2. 既存のWebログイン後、Railsの暗号化セッションに5分間保持した認可要求に戻す。任意URLへの転送は許さない。承認後、使い切りコードと verifier を /oauth/token で交換。アプリの関連ドメイン設定と実機検証は別工程。
3. [RFC 9700](https://www.rfc-editor.org/rfc/rfc9700.html) を踏まえ、短命の不透明なアクセストークン（15分）と端末別の更新トークン（30日）を採用。更新時はローテーションし、再利用検知時は同じ端末の系列を失効。端末側は更新を直列化し、更新トークンを[Keychain](https://developer.apple.com/documentation/security/keychain-services)に保存。ログアウトは /oauth/revoke と端末内の削除。パスワード変更や無効化時は全端末失効。
4. Api::V1::BaseController は ActionController::API を使い、HTTPSの Authorization ヘッダーでのみBearerを受理。Cookie単独は401。GETは travel:read、POSTは travel:write。毎回ユーザーの active? と expired? を確認。Webの出張一覧は期限チェック対象外。交通費には期限チェックを適用。APIは期限当日まで通常利用、翌日から /me のみ許可。期限未設定なら expired は false。
5. 本人の companies / employees / schedules の範囲で検索し、明細は対象出張経由に限定。同じ本人の別会社の単価も不可。論理削除済み社員や所有範囲外のIDは存在しない場合と同じ404。管理者認証を流用しない。
6. Rails、プロキシ、障害通知で認可ヘッダー、コード、verifier、トークン、出張内容を記録しない。認可・更新と業務APIに個別の頻度制限を設ける。応答は Cache-Control: no-store。ログにはリクエストID、ルート名、ステータス、所要時間のみを基本とする。

### 再送とエラー

両POSTに Idempotency-Key（UUID）を必須とする。iPhoneは保存操作ごとにキーを生成し、タイムアウト時に同じ本文とキーで再送する。再送前にも認証、権限、対象の所属を再確認する。

- PostgreSQLでユーザー、HTTPメソッド、具体的パス、キーの組に一意制約を置く。ユーザー行をロックして、登録と正規化JSONのダイジェスト・201応答の保存を一つのトランザクションで行う。JSONのオブジェクトのキー順は無視し、配列の順序は維持する。競合時は先行処理の終了を待ち、同じ内容なら元の201を返す。異なる内容なら409。失敗時はキーもロールバックする。
- 保存済み応答の再利用は24時間以内に限定する。期限切れの記録は本人の次の登録成功時にも削除する。利用のないアカウントも含めて削除するため、API公開前に `bundle exec rake mobile:purge_submissions` を定期実行する。期限後の自動再送は禁止し、一覧と詳細で照合する。二重タップは送信中のボタン無効化も併用する。
- 400は不正なJSON・月・ページ・キー、401は無効な認証、403は利用期限・スコープ、404は対象外、415は媒体形式、422は項目エラー、429は頻度超過。500では内部情報を返さない。アプリは code で分岐し、field は該当なしならnull。

```json
{"errors":[{"code":"required","field":"trip_expenses[0].section","message":"必須項目です"}]}
```

## 実装順と完了条件

1. **既存Webの回帰テストと共通処理**。2ユーザー、同一ユーザーの2社、削除済み社員を用意。所属外の社員・単価・テンプレートでは変更が起きないことを確認。既存の[計算テスト](../../test/models/schedule_test.rb)に単価変更後の参照、月またぎ、往復、複数明細を追加。計算と集計をWebからも呼べる形に整理。ここではAPIを公開しない。
2. **認証と読み取り**。認可、更新、失効と /me から開始。期限境界、Cookieのみ、別端末、権限不足を検証。続いて会社、入力候補、一覧、詳細、月報を追加。旧データ点検を済ませ、Web月報との一致と一覧のSQL発行数を確認。
3. **登録**。POSTの同時再送、キーの使い回し、明細途中の失敗、日帰りと宿泊、会社違い、未知項目、金額範囲をリクエストテストに含める。CIでOpenAPIと実応答の適合、既存Railsテスト、Playwrightを確認。
4. **実機試験**。検証環境の専用アカウントでログインから月報照合まで確認。機能フラグで段階公開し、問題時はAPI経由の新規書き込みを止める。確定したWeb共有データは保持する。

編集・削除はWeb側を含む lock_version と競合時の再読込方針を決めてから追加する。オフライン同期には削除履歴も必要。開始前の判断事項は期限切れ時の閲覧範囲、単価が入力中に変わった場合の再確認要否、既存データに対する日数・金額制限の妥当性。
