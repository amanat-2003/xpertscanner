# Issue Tracker

Issues for this project are tracked **exclusively on GitHub Issues** at https://github.com/amanat-2003/xpertscanner/issues. Local files under `.agents/prd/` and `.agents/issues/` are temporary drafts only; after they are pushed, they should be deleted.

## Tooling

The GitHub CLI (`gh`) is the preferred way to interact with issues from the terminal. If `gh` is not available, use the GitHub REST API — the token is already stored by git and can be retrieved via `git credential fill` without a separate login step. Use that token as a Bearer token in REST API calls.

## Labels

See `docs/agents/triage-labels.md` for the canonical label vocabulary.

- The `prd` label is **mutually exclusive** with all triage labels. A PRD is never labelled `ready-for-agent` — agents never accidentally try to implement a PRD directly.
- GitHub is the source of truth. Local PRD and issue files are drafts only.

## Workflow

### 1. Draft a PRD

`/to-prd-custom` synthesises the conversation into a PRD and publishes it with the `prd` label.

### 2. Pick and implement issues

`/extract-and-implement-issue-from-prd` — picks the next vertical slice from the PRD, confirms scope with the user, implements it end-to-end, and closes the issue. Follow the steps defined in that skill.

### Recovering local drafts (if needed)

`/push-prd-and-issues-to-github` publishes any existing `.agents/prd/` files as `prd` issues and `.agents/issues/` files as `ready-for-agent` or `ready-for-human`, then deletes the successfully pushed local drafts.
