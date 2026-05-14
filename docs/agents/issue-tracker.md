# Issue Tracker

Issues for this project are tracked in **GitHub Issues** at https://github.com/amanat-2003/xpertscanner/issues.

## How Skills Interact

Agent skills (`to-issues`, `triage`, `to-prd`) read and write issues using the GitHub CLI (`gh`).

### Creating issues

When a skill creates issues (e.g., from a plan or PRD), it calls:

```
gh issue create --title "..." --body "..." --label "..." --assignee "..."
```

You must have the `gh` CLI installed and authenticated:

```bash
gh auth login
```

### Reading issues

When a skill queries or triages existing issues, it calls:

```
gh issue list
gh issue view <number>
```

## Workflow

1. **Create issues** — Use the `to-issues` skill to break a plan into GitHub Issues
2. **Triage incoming** — Use the `triage` skill to apply labels and assess
3. **Draft PRDs** — Use the `to-prd` skill to propose work as a PRD in an issue

## Labels

See `docs/agents/triage-labels.md` for the canonical label vocabulary.

## Tips

- Issues are authored by you; the skill populates title, body, and labels
- Use GitHub's UI to manage assignees, milestones, and project tracking
- If `gh` is not authenticated, the skill will fail with a clear error
