# Runbook: 運用・トラブルシュート

## 日次確認
- SnowsightでTaskの実行履歴を確認（成功/失敗、エラー）
- `PROCESSED_VIDEOS` で「処理件数・送信件数」を確認

## よくある障害と対処
### 1) External Access / ネットワーク拒否
- EAIに宛先（YouTube/Gemini/Teams）が許可されているか
- Network rule / integration の参照関係を確認

### 2) Secret参照エラー
- Secretsが存在するか（名前一致）
- Procedureの `SECRETS = (...)` の定義名が一致しているか

### 3) YouTube API 429/403
- クォータ超過 or 制限
- 対象期間/件数を絞る
- リトライ間隔を長く

### 4) Gemini APIエラー
- API key有効性
- レート制限
- 一時障害：リトライ

### 5) Teams送信失敗
- webhook URLが有効か（Workflows推奨）
- 送信失敗を `PROCESSED_VIDEOS` に残し、再送戦略を検討

## 安全な再実行（冪等性）
- すでに処理済みの `video_id` は `PROCESSED_VIDEOS` で弾く
- 失敗分のみ再送したい場合は `teams_sent = FALSE` を条件に再送するなど拡張可能
