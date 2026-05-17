# Issue Tracker

Issues for this project are tracked **exclusively on GitHub Issues** at https://github.com/amanat-2003/xpertscanner/issues. There are no local issue files.

## How Skills Interact

Agent skills (`/to-prd`, `/to-issues`, `/triage`, `/sync-github`, `/complete-single-issue`, `/complete-all-issues`) read and write issues using the GitHub CLI (`gh`).

You must have the `gh` CLI installed and authenticated:

```bash
gh auth login
gh auth status   # should report logged in
```

If `gh` is not authenticated, the skills hard-fail with a clear message — there is no fallback.

### Creating PRDs

```bash
gh issue create --title "PRD: ..." --body "..." --label "prd"
```

A PRD is a parent container. It is **never** labelled `ready-for-agent`. It gets broken into children by `/to-issues`.

### Creating child issues

```bash
gh issue create --title "..." --body "..." --label "ready-for-agent"
```

Each child's body has a `## Parent` section referencing the parent PRD by `#<number>` or full URL. Both forms create a GitHub cross-reference on the parent's timeline, which is how `/sync-github` walks parent → children relationships.

### Reading issues

```bash
gh issue list --state open --label "ready-for-agent"   # the AFK backlog
gh issue list --state open --label "prd"               # active PRDs
gh issue view <number>
```

## Workflow

1. **Draft a PRD** — `/to-prd` synthesises the conversation into a PRD and publishes it with the `prd` label.
2. **Break the PRD into children** — `/to-issues` proposes vertical-slice child issues. Each is published with `ready-for-agent` (AFK) or `ready-for-human` (HITL) and references the PRD URL in `## Parent`.
3. **Triage incoming bugs/requests** — `/triage` applies labels (`needs-info`, `ready-for-agent`, etc.) per the state machine in `docs/agents/triage-labels.md`.
4. **Complete AFK work** — `/complete-single-issue` or `/complete-all-issues` (or `.agents/ralph/once.sh` / `all_issues.sh`) fetch the AFK backlog from GitHub, implement, commit, and close the GitHub issue.
5. **Close parent PRDs** — `/sync-github` walks each open PRD; if every child is closed, it closes the PRD with a summary comment.

## Labels

See `docs/agents/triage-labels.md` for the canonical label vocabulary.

## Tips

- Use GitHub's UI for assignees, milestones, and project tracking.
- The `prd` label is mutually exclusive with all triage labels.
- The relationship parent ↔ child is discovered via GitHub's native cross-reference timeline (any `#N` or URL mention works). `/sync-github` additionally verifies a `## Parent` section in the child body to filter out casual mentions.
