---
name: complete-single-issue
description: Pick one ready-for-agent issue from GitHub Issues and complete it end-to-end — explore, run /tdd, run feedback loops, commit, close the GitHub issue. Use when the user wants to autonomously complete a single AFK issue from the GitHub backlog without invoking .agents/ralph/once.sh or choosing between the claude/cursor CLI.
---

# Complete Single Issue

Autonomously complete **exactly one** AFK issue from the **GitHub Issues** backlog (label `ready-for-agent`).

GitHub is the only source of truth. There are no local issue mirrors.

This is the skill-invoked equivalent of `.agents/ralph/once.sh`. Because the skill runs inside whichever agent the user already launched, no AI CLI is spawned and the user is never asked "claude or cursor?".

## Steps

### 1. List AFK candidates from GitHub

```bash
gh issue list --state open --label "ready-for-agent" --json number,title,url --limit 100
git log -n 5 --format="%H%n%ad%n%B --- " --date=short
```

If `gh` is not authenticated, hard-fail with a clear message.

If the list is empty, output `NO MORE TASKS` and stop. Do not pick an issue with any other triage label (`needs-info`, `ready-for-human`, etc.). PRDs (label `prd`) are intentionally excluded because they are parent containers, not directly implementable.

### 2. Pick the highest-priority issue

Apply the priority order from `.agents/ralph/prompt.md`:

1. Critical bugfixes
2. Development infrastructure
3. Tracer bullets for new features
4. Polish and quick wins
5. Refactors

Within the same tier, prefer the lower-numbered (older) issue. Fetch the chosen issue's full body:

```bash
gh issue view <N> --json number,title,body,url,labels
```

If its `## Blocked by` section references an issue that is still open, skip it and pick the next candidate.

### 3. Follow the Ralph workflow

Read `.agents/ralph/prompt.md` and execute the workflow it describes, with these skill-specific notes:

- The fetched **GitHub body** is the spec.
- Work on **exactly one** task, then stop. Do not loop into another issue.
- Use the `/tdd` skill for the implementation phase.

### 4. Close the GitHub issue

After the commit lands, close the GitHub issue with a summary comment:

```bash
gh issue close <N> --comment "> Closed by complete-single-issue: implementation merged in <commit-sha>."
```

Then run `/sync-github`. It's idempotent for the issue you just closed and will additionally close any parent PRD whose children are all done.

### 5. Verify before finishing

- [ ] Flutter tests and type checks pass
- [ ] A git commit was made (message includes: key decisions, files changed, blockers/notes for next iteration)
- [ ] The GitHub issue is closed

If the issue is **not** fully complete, leave the GitHub issue open and post a progress comment describing what was done and what's left.
