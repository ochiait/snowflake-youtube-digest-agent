# ADR-0001: PR is created by GitHub Actions bot, main is protected

## Decision
- No direct push to `main`
- Work on `auto/*` branches
- `github-actions[bot]` opens PRs automatically on push to `auto/*`
- CI must pass before merge

## Rationale
- Portfolio should show production-like workflow: automation + CI + gated merges
- Reduces accidental secret leaks to `main`
