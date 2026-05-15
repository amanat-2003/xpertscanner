# Issues

This directory contains the project's issue tracker in markdown format.

## Structure

```
issues/
  feature-name/
    001-issue-title.md
    002-another-issue.md
  bugfix-name/
    003-bug-title.md
```

## Issue Format

Each issue is a markdown file with frontmatter:

```markdown
---
number: 001
title: Brief issue title
status: needs-triage
labels: [feature, ui]
---

## Description

[Issue description]

## Acceptance Criteria

- [ ] Criterion 1
- [ ] Criterion 2
```

## Status Values

- `needs-triage` — awaiting evaluation
- `needs-info` — waiting on reporter
- `ready-for-agent` — AI-ready, fully specified
- `ready-for-human` — needs human implementation
- `wontfix` — will not be actioned

See `docs/agents/triage-labels.md` for the full label vocabulary.

## Tips

- Use feature subdirectories to organize related issues
- Number sequentially within each feature group
- Keep the `status:` field in frontmatter for triage workflow
- Optionally sync to GitHub Issues via `gh` CLI
