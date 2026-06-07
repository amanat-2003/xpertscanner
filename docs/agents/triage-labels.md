# Triage Labels

## Labels

| Label | Meaning | Next step |
|-------|---------|-----------|
| `needs-info` | Waiting on reporter for clarification | Reporter clarifies → move to `ready-for-agent` or `ready-for-human` |
| `ready-for-agent` | Fully specified, self-contained; AI agent can implement independently | Agent implements |
| `ready-for-human` | Needs human implementation | Human picks up |
| `wontfix` | Will not be actioned | Close the issue |
| `prd` | Parent PRD container — broken into child issues by `/extract-and-implement-issue-from-prd` | Run `/extract-and-implement-issue-from-prd` to create children |
| `deleted` | Issue is obsolete and must be ignored | **Agents must never read, reference, or act on issues with this label** |

## Conventions

- Only one of `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix` should be active at a time on a non-PRD issue.
- The `prd` label is **mutually exclusive** with all triage labels — agents never accidentally try to implement a PRD directly.
- Additional labels (e.g. `bug`, `feature`, `docs`) can coexist with any label.
- If an issue is labelled `wontfix`, close it to keep the backlog clean.
- Issues labelled `deleted` are permanently out of scope — skip them entirely when scanning the backlog.

## Syncing labels to GitHub

Use `gh label create` / `gh label edit` if available. Otherwise follow the REST API approach in `docs/agents/issue-tracker.md` (retrieve token via `git credential fill`, call the GitHub Labels API).

## Reading issues

- When working from a PRD, always read its comments — they may contain important updates, decisions, or scope changes that override the original body.
- When picking up an individual issue, read its comments too before starting work.
