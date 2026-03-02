# Claude Code Update Flow

## Goal
Update docs/code per `docs/spec.md`, then push to `auto/*` branch (never main).
Actions will open/update the PR.

## Steps
1. Read `docs/spec.md` and implement changes in repo files.
2. Create a new branch: `auto/<short-topic>`
3. Run basic checks if available (optional).
4. Commit with a clear message.
5. Push branch.
6. Confirm PR exists (created by github-actions[bot]).
