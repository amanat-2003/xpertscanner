# Issue Tracker

This project uses a **hybrid approach**:

- **Primary tracker:** Local markdown files under `issues/`
- **Optional sync:** GitHub Issues at https://github.com/amanat-2003/xpertscanner/issues

## Primary: Local Markdown (`issues/`)

Issues live as individual markdown files in the `issues/` directory:

```
issues/
  feature-scanner-ui/
    001-add-document-preview.md
    002-implement-export-pdf.md
  bugfix-auth/
    003-fix-login-session-timeout.md
```

### File Format

Each issue is a markdown file with frontmatter:

```markdown
---
number: 001
title: Add document preview
status: ready-for-agent
labels: [feature, ui]
---

## Description

[Issue body]

## Acceptance Criteria

- [ ] Preview works for PDFs
- [ ] Preview works for images
```

## How Skills Interact

Agent skills (`to-issues`, `triage`, `to-prd`) read and write to `issues/`:

- **Creating issues** — skills create new `.md` files under `issues/<feature>/`
- **Triaging** — skills update `status:` field and manage `labels:`
- **Reading** — skills parse the directory to list, filter, and view issues

### Optional GitHub Sync

If you want to push issues to GitHub Issues for visibility:

```bash
gh issue create --title "..." --body "..." --label "..."
```

Requires `gh` CLI installed and authenticated:

```bash
gh auth login
```

## Workflow

1. **Create issues locally** — Use `to-issues` skill to create `.md` files under `issues/`
2. **Triage locally** — Use `triage` skill to update `status:` and `labels:`
3. **Optional: sync to GitHub** — Manually push to GitHub or use a sync script
4. **Draft PRDs** — Use `to-prd` skill to create issue files

## Labels

See `docs/agents/triage-labels.md` for the canonical label vocabulary used in the `labels:` field.

## Tips

- Keep each feature group in its own subdirectory (e.g., `issues/feature-name/`)
- Number issues sequentially within each directory for readability
- The `status:` field is canonical (used by `triage`); consider it a required frontmatter field
- GitHub sync is optional—work locally first, sync when ready to share
