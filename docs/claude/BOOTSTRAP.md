# Claude Code Bootstrap Instructions (Repo: ochiait/snowflake-youtube-digest-agent)

## Goal
Push this workspace to GitHub **without pushing to main**.
Work on `auto/*` branches only. GitHub Actions will open a PR.

## Preconditions
- This folder contains the scaffold files (README/docs/.github/snowflake)
- Git is available
- You can authenticate to GitHub (HTTPS or SSH)

## Steps (DO NOT PUSH TO main)
1. Verify files exist:
   - README.md
   - docs/spec.md, docs/architecture.md, docs/runbook.md, docs/adr/0001-pr-flow.md
   - .github/workflows/auto-pr.yml, .github/workflows/ci.yml
   - snowflake/00_setup.sql
   - snowflake/10_CHECK_AND_NOTIFY_GEMINI.sql

2. Initialize git (if needed):
   - `git init`

3. Set remote (if missing):
   - `git remote add origin https://github.com/ochiait/snowflake-youtube-digest-agent.git`

4. Create branch:
   - `git checkout -b auto/init`

5. Commit:
   - `git add .`
   - `git commit -m "Initial scaffold (Snowflake YouTube Digest Agent)"`

6. Push:
   - `git push -u origin auto/init`

7. Confirm GitHub Actions created a PR:
   - Check Actions tab
   - Confirm PR exists from `auto/init` -> `main`
   - Report PR URL

## Notes
- Never commit secrets (API keys/webhook URLs).
- If push fails due to auth, try SSH remote or authenticate via GitHub CLI.
