# Triage Labels

The `triage` skill applies labels to move issues through a state machine. This page documents the canonical label vocabulary for this repo.

## Label Mapping

| Label | Meaning | Who applies | Next step |
|-------|---------|-------------|-----------|
| `needs-triage` | Needs maintainer evaluation | Automated on new issues | Maintainer reviews and moves to `needs-info` or `ready-for-agent` |
| `needs-info` | Waiting on reporter | Maintainer | Reporter clarifies; maintainer moves to `ready-for-agent` or `ready-for-human` |
| `ready-for-agent` | Fully specified, self-contained; AI agent can pick up independently | Maintainer | Agent implements or human implements |
| `ready-for-human` | Needs human implementation | Maintainer or agent | Human picks up and implements |
| `wontfix` | Will not be actioned | Maintainer | Issue closed |
| `prd` | Parent PRD container — broken into child issues by `/extract-and-implement-issue-from-prd`; not directly implementable | `/to-prd-custom`skill | Maintainer or agent runs `/extract-and-implement-issue-from-prd` to create children |

## State Machine

```
new issue
    ↓
needs-triage (automated)
    ↓
[maintainer reviews]
    ↓
├─ needs-info (waiting on reporter) ─→ [reporter clarifies] ─→ ready-for-agent/ready-for-human
├─ ready-for-agent (AI can handle) ─→ [AI implements or human picks up]
├─ ready-for-human (human needed) ─→ [human implements]
└─ wontfix (reject) ─→ [close issue]
```

## Applying Labels

Use GitHub's UI to apply labels, or let the `triage` skill apply them via CLI:

```bash
gh issue edit <number> --add-label "needs-triage"
gh issue edit <number> --remove-label "needs-triage" --add-label "ready-for-agent"
```

## Conventions

- **Only one of** `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix` should be active at a time on a non-PRD issue.
- The `prd` label is **mutually exclusive** with all triage labels above. A PRD has only the `prd` label (plus optional kind labels like `enhancement`, `bug`). This keeps the AFK backlog (`gh issue list --label "ready-for-agent"`) clean — agents never accidentally try to implement a PRD.
- Additional labels (e.g., `bug`, `feature`, `docs`) can coexist with any triage label or with `prd`.
- If an issue is labeled `wontfix`, close it to keep the backlog clean.
