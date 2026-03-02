# Snowflake YouTube Digest Agent (Scheduled)

日本語（設計メモ）: [docs/architecture.md](docs/architecture.md)

This repository contains a **scheduled YouTube digest agent** implemented as a **Snowflake Python stored procedure + Task**.

- Checks target YouTube channels for new videos
- Summarizes with **Gemini** (external API)
- Sends a link + summary to **Microsoft Teams**
- Stores processed history in Snowflake to avoid duplicates

## Why this repo is a portfolio
This repo focuses on **architecture decisions, security, ops, and cost**, not just code.
Implementation is AI-assisted, but **architecture, security decisions, and final reviews are owned by @ochiait**.

## Repo structure
- `snowflake/` : DDL / procedure / task definitions
- `docs/`      : architecture, runbook, ADRs
- `.github/`   : automation (auto PR + CI)

## Workflow (automation)
- Work happens on `auto/*` branches
- `github-actions[bot]` opens PRs automatically
- `main` is protected: **no direct push**, PR + CI required
- @ochiait reviews and merges

## Security notes
- Never commit secrets (API keys, webhook URLs).
- Use Snowflake **Secrets** + **External Access Integration**.
- In this repo, secrets are referenced by name only (placeholders).

## How to deploy (high level)
1. Run `snowflake/00_setup.sql` (adjust DB/Schema names if needed)
2. Create network rules + External Access Integration + Secrets in Snowflake
3. Apply procedure `snowflake/10_CHECK_AND_NOTIFY_GEMINI.sql`
4. Create & enable Task (in setup SQL)
5. Verify Task history & log tables

See:
- Architecture: `docs/architecture.md`
- Ops Runbook: `docs/runbook.md`

