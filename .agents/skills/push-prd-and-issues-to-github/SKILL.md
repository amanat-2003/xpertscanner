---
name: push-prd-and-issues-to-github
description: Publish locally drafted PRDs and issues from `.agents/prd` and `.agents/issues` to GitHub Issues, then delete the local drafts that were pushed. Use when PRDs or implementation issues were created locally and need to be moved to GitHub while keeping GitHub as the source of truth.
---

# Push PRD And Issues To GitHub

GitHub Issues remains the source of truth. This skill is only a recovery bridge for local drafts that already exist under `.agents/prd/` or `.agents/issues/`.

## Workflow

### 1. Verify inputs

Use `gh auth status` first. If GitHub auth fails, stop.

List local drafts:

```bash
for dir in .agents/prd .agents/issues; do
  [ -d "$dir" ] && ls "$dir"
done
```

If both directories are missing or empty, print "No local PRDs or issues to push." and stop.

### 2. Push local PRDs

For each markdown file in `.agents/prd/`:

1. Use the first `# Heading` as the GitHub issue title. If no heading exists, use the filename without extension.
2. Use the full file contents as the issue body.
3. Create the GitHub issue with the `prd` label:

```bash
gh issue create --title "<title>" --body-file "<prd-file>" --label "prd"
```

Record the returned GitHub issue URL for the final report and for any child issue body that references this local PRD file.

### 3. Push local issues

For each markdown file in `.agents/issues/`:

1. Use the first `# Heading` as the GitHub issue title. If no heading exists, use the filename without extension.
2. Determine whether the issue is AFK or HITL from an explicit marker in the file, such as `Type: AFK`, `**Type**: HITL`, or frontmatter `type: afk`. If the type is missing or ambiguous, do not guess; skip that file and report it.
3. Apply exactly one triage label:
   - AFK -> `ready-for-agent`
   - HITL -> `ready-for-human`
4. If the body references a local PRD filename that was pushed in step 2, replace that local reference with the created GitHub issue URL in a temporary body file before creating the issue.
5. Create the GitHub issue:

```bash
gh issue create --title "<title>" --body-file "<body-file>" --label "ready-for-agent"
gh issue create --title "<title>" --body-file "<body-file>" --label "ready-for-human"
```

Use only the command matching the issue type.

### 4. Delete successful local drafts

After each GitHub issue is created successfully and its URL is recorded, delete only that local draft file:

```bash
rm "<local-file>"
```

Do not delete files that failed to publish or were skipped due to missing AFK/HITL metadata.

### 5. Report

Print a concise summary:

```text
Push complete.

PRDs pushed:      <title> -> <url>
Issues pushed:    <title> -> <url> [ready-for-agent]
Skipped:          <file> (missing AFK/HITL type)
Deleted locally:  <file>
```

Do not close PRDs, inspect child completion state, or modify existing GitHub issues. This skill only moves local draft files into GitHub Issues and removes the pushed local copies.
