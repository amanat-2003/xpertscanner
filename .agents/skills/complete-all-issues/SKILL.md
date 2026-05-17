---
name: complete-all-issues
description: Loop through every ready-for-agent issue from GitHub Issues on an isolated safety branch, completing each one with proper tests, commits, and GitHub close. Use when the user wants to clear the entire AFK backlog autonomously in one session without invoking .agents/ralph/all_issues.sh or choosing between the claude/cursor CLI.
---

# Complete All Issues

Autonomously complete **every** AFK issue from the **GitHub Issues** backlog (label `ready-for-agent`), looping until none remain (or only HITL tasks remain).

GitHub is the only source of truth. There are no local issue mirrors.

This is the skill-invoked equivalent of `.agents/ralph/all_issues.sh`. Because the skill runs inside the user's current agent session, no AI CLI is spawned and the user is never asked "claude or cursor?".

## Steps

### 1. Set up a safety branch

Record the current branch and switch to a work branch named `<current-branch>_afk_agent_all_issues`. Resume the branch if it already exists.

```bash
BASE_BRANCH=$(git rev-parse --abbrev-ref HEAD)
WORK_BRANCH="${BASE_BRANCH}_afk_agent_all_issues"

if git show-ref --verify --quiet "refs/heads/$WORK_BRANCH"; then
  git checkout "$WORK_BRANCH"
else
  git checkout -b "$WORK_BRANCH"
fi
```

If `BASE_BRANCH` is empty or equals `HEAD`, abort — the repo is in a detached state.

### 2. Loop until the backlog is clear

Repeat the following until a stop condition fires:

1. Count remaining AFK issues on GitHub:
   ```bash
   gh issue list --state open --label "ready-for-agent" --json number --jq 'length'
   ```
   If `gh` is not authenticated, hard-fail. If the count is zero, **stop (success)**.
2. Snapshot the count.
3. Apply the `complete-single-issue` skill to complete one task.
4. Re-count:
   - If the count did **not** drop by one, **stop** — the GitHub issue was not closed, which would loop forever.
   - If the agent emitted `NO MORE TASKS`, **stop**.

Do not refactor the loop or batch multiple issues per iteration — one issue per cycle preserves the per-issue commit and verification discipline from `complete-single-issue`.

### 3. Report

Once the loop exits, print:

- Final state: number of runs completed, number of open AFK issues remaining on GitHub.
- Why it stopped (success, NO MORE TASKS, or no-progress guard).
- The work branch name and suggested next commands:

```bash
git diff <BASE_BRANCH>...<WORK_BRANCH>
git checkout <BASE_BRANCH> && git merge --no-ff <WORK_BRANCH>
```
