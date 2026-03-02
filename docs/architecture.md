# アーキテクチャ概要（Snowflake YouTube Digest Agent）

## 目的
- 指定YouTubeチャンネルの新着を定期チェックし、要約＋リンクをTeamsへ通知する
- 重複通知を防ぐ（`PROCESSED_VIDEOS`）
- Snowflake中心で「運用・セキュリティ・コスト」を含めた実装例として残す

## フェーズ1：準備（インフラ/セキュリティ）
- External Access Integration（YouTube / Gemini / Teams の宛先を許可）
- Secrets（YouTube API key / Gemini API key / Teams webhook URL）
- 管理テーブル
  - `CHANNEL_CONFIG`：監視対象（`IS_ACTIVE = TRUE` のものを処理）
  - `PROCESSED_VIDEOS`：処理済み動画の履歴（冪等性）
- Task実行（Warehouse task or Serverless task）

## フェーズ2：実装（Procedure）
- `CHECK_AND_NOTIFY_GEMINI` ストアドプロシージャ（Python）
  - `CHANNEL_CONFIG` の設定順に新着を取得
  - `PROCESSED_VIDEOS` で重複排除
  - Geminiで要約
  - Teamsへ送信
  - 結果を `PROCESSED_VIDEOS` に記録（`teams_sent` を含む）

> ※プロシージャ定義は `snowflake/10_CHECK_AND_NOTIFY_GEMINI.sql` をソース・オブ・トゥルースとして管理する。

## フェーズ3：運用（自動化/コスト/監視）
- Taskを1日1回（JST）で実行
- 監視ポイント
  - Task history（成功/失敗）
  - `PROCESSED_VIDEOS`（処理件数・送信件数・エラー）
- コストポイント
  - Snowflake：Task実行時のcompute（warehouse/serverless）
  - 外部：Geminiのトークン/リクエスト、YouTube APIクォータ
  - Teams：Workflows webhook推奨

## 失敗モードと対策（例）
- YouTube API 429：待機＋リトライ、取得期間/件数を絞る
- Gemini API失敗：リトライ、最悪は「要約なし」でリンクだけ通知
- Teams送信失敗：失敗フラグを履歴に残し、次回再送余地を残す

## 将来拡張（マルチクラウド）
- AWS：EventBridge/Lambda + Snowflake 連携（イベント駆動化）
- Azure：Functions + Teams/Logic Apps + Snowflake
- GCP：Cloud Scheduler/Run + YouTube/Gemini 周辺との親和性
