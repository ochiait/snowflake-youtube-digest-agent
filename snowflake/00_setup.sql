-- =========================================================
-- Snowflake setup for CHECK_AND_NOTIFY_GEMINI
-- Repo: ochiait/snowflake-youtube-digest-agent
--
-- This file creates the minimum required tables and a Task skeleton.
-- Network Rules / External Access Integration / Secrets are left as placeholders
-- because their exact DDL depends on your Snowflake account policy.
-- =========================================================

CREATE DATABASE IF NOT EXISTS YOUTUBE_AGENT_DB;
CREATE SCHEMA IF NOT EXISTS YOUTUBE_AGENT_DB.AGENT_SCHEMA;

USE DATABASE YOUTUBE_AGENT_DB;
USE SCHEMA AGENT_SCHEMA;

-- ---------------------------------------------------------
-- 1) CHANNEL_CONFIG (required by procedure)
-- Procedure runs:
--   SELECT CHANNEL_ID, CHANNEL_NAME, PRIORITY, FORCE_VIDEO_ANALYSIS
--   FROM CHANNEL_CONFIG
--   WHERE IS_ACTIVE = TRUE
--   ORDER BY PRIORITY
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS CHANNEL_CONFIG (
  CHANNEL_ID           STRING        NOT NULL,
  CHANNEL_NAME         STRING,
  PRIORITY             NUMBER(10,0)   NOT NULL DEFAULT 100,
  FORCE_VIDEO_ANALYSIS BOOLEAN       NOT NULL DEFAULT FALSE,
  IS_ACTIVE            BOOLEAN       NOT NULL DEFAULT TRUE,
  CREATED_AT           TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
  UPDATED_AT           TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
  CONSTRAINT PK_CHANNEL_CONFIG PRIMARY KEY (CHANNEL_ID)
);

-- ---------------------------------------------------------
-- 2) PROCESSED_VIDEOS (required by procedure)
-- Procedure reads:
--   SELECT VIDEO_ID FROM PROCESSED_VIDEOS
-- Procedure inserts exactly:
--   (video_id, channel_id, title, published_at, summary, teams_sent, processed_at)
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS PROCESSED_VIDEOS (
  VIDEO_ID      STRING        NOT NULL,
  CHANNEL_ID    STRING,
  TITLE         STRING,
  PUBLISHED_AT  TIMESTAMP_NTZ,
  SUMMARY       STRING,
  TEAMS_SENT    BOOLEAN       NOT NULL DEFAULT FALSE,
  PROCESSED_AT  TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
  CONSTRAINT PK_PROCESSED_VIDEOS PRIMARY KEY (VIDEO_ID)
);

-- ---------------------------------------------------------
-- 3) External Access Integration / Network Rules (placeholders)
-- Procedure expects:
--   EXTERNAL_ACCESS_INTEGRATIONS = (YOUTUBE_GEMINI_TEAMS_ACCESS)
--
-- Allow outbound access to:
-- - www.googleapis.com:443 (YouTube Data API)
-- - generativelanguage.googleapis.com:443 (Gemini)
-- - Teams Workflows webhook host (varies)
--
-- Example outline (adapt to your policy):
-- CREATE OR REPLACE NETWORK RULE YOUTUBE_GEMINI_TEAMS_NR
--   MODE = EGRESS
--   TYPE = HOST_PORT
--   VALUE_LIST = (
--     'www.googleapis.com:443',
--     'generativelanguage.googleapis.com:443',
--     '<your-teams-webhook-host>:443'
--   );
--
-- CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION YOUTUBE_GEMINI_TEAMS_ACCESS
--   ALLOWED_NETWORK_RULES = (YOUTUBE_GEMINI_TEAMS_NR)
--   ENABLED = TRUE;
-- ---------------------------------------------------------

-- ---------------------------------------------------------
-- 4) Secrets (placeholders)
-- Procedure expects Secret objects:
--   YOUTUBE_AGENT_DB.AGENT_SCHEMA.YOUTUBE_API_KEY
--   YOUTUBE_AGENT_DB.AGENT_SCHEMA.GEMINI_API_KEY
--   YOUTUBE_AGENT_DB.AGENT_SCHEMA.TEAMS_WEBHOOK_URL
-- ---------------------------------------------------------

-- ---------------------------------------------------------
-- 5) Procedure is defined in snowflake/10_CHECK_AND_NOTIFY_GEMINI.sql
-- Apply that file after network integration + secrets are ready.
-- ---------------------------------------------------------

-- ---------------------------------------------------------
-- 6) Task (daily schedule, JST)
-- Choose warehouse-based or serverless depending on your account.
-- ---------------------------------------------------------

-- (A) Warehouse-based task example:
-- CREATE OR REPLACE TASK TASK_YOUTUBE_DAILY
--   WAREHOUSE = <YOUR_WAREHOUSE>
--   SCHEDULE = 'USING CRON 0 9 * * * Asia/Tokyo'
-- AS
--   CALL CHECK_AND_NOTIFY_GEMINI();
--
-- ALTER TASK TASK_YOUTUBE_DAILY RESUME;

-- (B) Serverless task example (if enabled):
-- CREATE OR REPLACE TASK TASK_YOUTUBE_DAILY
--   SCHEDULE = 'USING CRON 0 9 * * * Asia/Tokyo'
-- AS
--   CALL CHECK_AND_NOTIFY_GEMINI();
--
-- ALTER TASK TASK_YOUTUBE_DAILY RESUME;
