# Spec: Snowflake YouTube Digest Agent (Gemini + Teams)

## Goal
Maintain a production-like portfolio repo that shows:
- Snowflake-native scheduling (Task)
- External API access (YouTube + Gemini + Teams)
- Security (Secrets, External Access Integration)
- Ops (idempotency, monitoring)
- CI/PR workflow (auto PR by GitHub Actions, no direct push to main)

## Source of truth
- The Snowflake stored procedure definition is stored in:
  - `snowflake/10_CHECK_AND_NOTIFY_GEMINI.sql`
- Keep this file verbatim as provided by the author.

## GitHub flow (MUST)
- Never push to `main` directly
- Work on `auto/*` branches only
- On push to `auto/*`, GitHub Actions opens a PR targeting `main` as `github-actions[bot]`
- CI must run on PR and be required by branch protection

## Snowflake objects (MUST)
- Use External Access Integration and Secrets
- Create idempotency/history tables:
  - `CHANNEL_CONFIG`
  - `PROCESSED_VIDEOS`
- Task scheduled daily (timezone JST). Use warehouse-based task or serverless task (document which)

## Documentation requirements
`docs/architecture.md` must include:
- 3 phases: Setup / Implementation / Ops
- Failure modes: rate limits, Teams errors
- Cost points: Snowflake compute + external LLM + API usage
- Multi-cloud extension note (AWS/Azure/GCP options)

`docs/runbook.md` must include:
- How to validate Task runs
- How to troubleshoot common failures (HTTP, secrets, EAI, 429)
- How to re-run safely (idempotency)

## Claude Code execution steps
1. Ensure current branch name starts with `auto/`
2. Modify or create the files according to this spec
3. Commit with message like: `Update docs and Snowflake artifacts`
4. Push to origin `auto/...` branch
5. Confirm Actions will open PR automatically
