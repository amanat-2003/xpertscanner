---
name: complete-single-issue
description: Pick one ready-for-agent issue from .agents/issues/ and complete it end-to-end — explore, run /tdd, run feedback loops, commit, move the file to done/, and run /sync-github. Use when the user wants to autonomously complete a single AFK issue from the local backlog without having to invoke .agents/ralph/once.sh or choose between the claude/cursor CLI.
---

# Complete Single Issue

Autonomously complete **exactly one** AFK issue from `.agents/issues/`.

This is the skill-invoked equivalent of `.agents/ralph/once.sh`. Because the skill runs inside whichever agent the user already launched, no AI CLI is spawned and the user is never asked "claude or cursor?".

## Steps

### 1. Gather context

```bash
ls .agents/issues/*.md
git log -n 5 --format="%H%n%ad%n%B --- " --date=short
```

Read every open issue file under `.agents/issues/` (skip the `done/` subdirectory). Classify each as **AFK** (`ready-for-agent`) or **HITL** based on its triage label / body.

If there are zero AFK issues, output `NO MORE TASKS` and stop. Do not pick a HITL issue.

### 2. Follow the Ralph workflow

Read `.agents/ralph/prompt.md` and execute the workflow it describes, with these skill-specific notes:

- Issue files and commits are **not** pre-injected into your context — read them yourself in step 1.
- Work on **exactly one** task, then stop. Do not loop into another issue.
- Use the `/tdd` skill for the implementation phase.

### 3. Verify before finishing

- [ ] Flutter tests and type checks pass
- [ ] A git commit was made (message includes: key decisions, files changed, blockers/notes for next iteration)
- [ ] The completed issue file is moved to `.agents/issues/done/`
- [ ] The `/sync-github` skill was run to close the corresponding GitHub issue (and any parent PRD whose children are all done)

If the issue is **not** fully complete, append a progress note to the issue file describing what was done and what's left — do not move it to `done/`.
