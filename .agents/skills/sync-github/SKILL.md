---
name: sync-github
description: Walk GitHub Issues for parent PRDs whose children are all closed, and close those parents with a summary comment. Use after completing AFK issues to keep PRD parents in sync.
---

# Sync GitHub Issues

Auto-close parent PRD issues whose children are all complete.

GitHub is the only source of truth — this skill reads no local files. Parent ↔ child relationships are discovered via **GitHub's native cross-reference timeline events**. When any issue body or comment mentions another issue (either as `#N` or as a full URL), GitHub records a `cross-referenced` event on the mentioned issue's timeline. This skill walks those events to find each PRD's children.

## Steps

### 1. List open PRDs

```bash
gh issue list --state open --label "prd" --json number,title,url --limit 100
```

If none, print "No open PRDs — nothing to sync." and stop.

### 2. For each PRD, find candidate children via timeline

```bash
gh api "repos/<owner>/<repo>/issues/<prd-number>/timeline" --paginate \
  --jq '[.[] | select(.event=="cross-referenced") | .source.issue | {number, state, url}] | unique_by(.number)'
```

This returns every issue that has ever cross-referenced the PRD (in its body or in any comment). Exclude the PRD itself if it appears.

### 3. Verify each candidate is actually a declared child

A cross-reference can come from a casual mention ("see also #9") rather than a declared parent. To avoid false positives, fetch each candidate's body and confirm it has a `## Parent` section that references the PRD by number (`#<prd-number>`) or URL:

```bash
gh issue view <candidate-number> --json body --jq '.body'
```

Match against a `## Parent` heading followed (on the next non-blank line) by `#<prd-number>` or the PRD URL. Skip candidates that don't match — they referenced the PRD casually, not as a parent.

If after filtering no candidates remain, skip this PRD — it has no declared children yet.

### 4. Close PRDs whose children are all done

For each PRD with at least one declared child:

If **every** declared child has `state == "CLOSED"`, close the PRD with a summary comment listing the child issue numbers:

```bash
gh issue close <prd-number> --comment "> *Closed by sync-github: all child issues (#<N>, #<N>, ...) are complete.*"
```

Otherwise, skip — wait for the remaining children to finish.

### 5. Report

Print a concise summary, for example:

```
Sync complete.

PRDs closed:     #9
PRDs deferred:   #15 (3 of 5 children still open)
PRDs no kids:    (none)
```
