---
name: sync-github
description: Sync local .agents/issues and .agents/prd status to GitHub Issues. Closes GitHub issues whose files have moved to done/, verifies open issues are still open, and closes parent PRD issues when all their children are done. Use after completing issues or anytime you want GitHub to reflect local agent state.
---

# Sync GitHub Issues

Keep GitHub Issues in sync with the local `.agents/issues/` and `.agents/prd/` state.

## Steps

### 1. Collect local state

Run these commands to list both open and done issue files:

```bash
ls .agents/issues/*.md 2>/dev/null
ls .agents/issues/done/*.md 2>/dev/null
```

For each file, extract:
- **Issue number** from the filename (e.g., `7-foo.md` → `7`)
- **GitHub URL** from the `**GitHub:**` field in the file body

### 2. Close completed issues

For each file in `.agents/issues/done/`:

Check current state on GitHub:
```bash
gh issue view <number> --json state --jq '.state'
```

If `OPEN`, close it with a comment:
```bash
gh issue close <number> --comment "> *Closed by sync-github: implementation complete — issue file moved to \`.agents/issues/done/\`.*"
```

If already `CLOSED`, skip silently.

### 3. Verify open issues

For each file in `.agents/issues/` (not in `done/`):

Check current state on GitHub:
```bash
gh issue view <number> --json state --jq '.state'
```

If `CLOSED` unexpectedly, **do not reopen automatically**. Report the discrepancy and ask the user whether to reopen.

### 4. Close parent PRD issues when all children are done

Collect all unique parent issue URLs from `## Parent` sections across all issue files (both open and done).

For each parent URL:
1. Find all child issue files that reference this parent.
2. Check whether **all** of those children are in `.agents/issues/done/`.
3. If all children are done, check whether the parent GitHub issue is still open:
   ```bash
   gh issue view <parent-number> --json state --jq '.state'
   ```
4. If `OPEN`, close it with a summary comment listing the child issues:
   ```bash
   gh issue close <parent-number> --comment "> *Closed by sync-github: all child issues (#N, #N, ...) are complete.*"
   ```

### 5. Report

Print a concise summary:

```
Sync complete.

Closed:          #7, #6, #5, #4
Already closed:  (none)
Verified open:   (none)
Parents closed:  #3

Discrepancies:   (none)
```

If there are discrepancies (GitHub closed but local file not in done/, or vice versa), list them clearly so the user can decide what to do.
