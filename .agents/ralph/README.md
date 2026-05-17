# Ralph — Autonomous AFK Agent

Ralph is a single-task autonomous agent. Each run picks one `ready-for-agent` issue, implements it, commits, and stops. You invoke it; it works while you're away.

---

## Prerequisites

Before the first run, confirm both CLIs are installed and authenticated:

```bash
claude --version    # Claude Code CLI
gh auth status      # GitHub CLI
```

If `claude` is not found, install Claude Code from https://claude.ai/code.

---

## When to use Ralph

**Use Ralph when:**
- There are open issues in `.agents/issues/` labelled `ready-for-agent`.
- You want one task completed hands-off — Ralph does exactly one task per run.
- Your working tree is clean (Ralph will make a commit; uncommitted changes will be in the same commit or cause conflicts).

**Do not use Ralph when:**
- All remaining issues are HITL — Ralph will print `NO MORE TASKS` and exit without doing anything.
- You have uncommitted work you don't want mixed into Ralph's commit.
- The issue requires a human design decision that hasn't been resolved yet.

---

## How to run

### Single issue

Picks one `ready-for-agent` issue, implements it, commits, and stops:

```bash
bash .agents/ralph/once.sh
```

### All issues (loop)

Keeps calling Ralph until every open issue is moved to `done/` or Ralph signals there is nothing left to do.
All commits land on a dedicated branch (`{current_branch}_afk_agent_all_issues`) so you can review everything before merging:

```bash
bash .agents/ralph/all_issues.sh
```

When finished, the script prints the exact commands to diff and merge:

```bash
git diff main...main_afk_agent_all_issues
git checkout main && git merge --no-ff main_afk_agent_all_issues
```

The loop stops automatically when:
- `.agents/issues/*.md` is empty — all issues are done.
- Ralph outputs `NO MORE TASKS` — remaining issues are HITL and need human input.
- A run completes without moving any issue to `done/` — safety guard against an infinite loop.

Or, after making the scripts executable once:

```bash
chmod +x .agents/ralph/once.sh .agents/ralph/all_issues.sh
.agents/ralph/once.sh          # single
.agents/ralph/all_issues.sh    # all
```

**macOS:** no special setup. Both scripts use `/bin/bash` (ships with macOS) and no GNU-only tools. They resolve all paths relative to their own location, so the working directory does not matter.

---

## What happens during a run

1. **Context assembly** — Ralph reads every file in `.agents/issues/*.md` (open issues) and the last 5 git commits.
2. **Task selection** — Ralph picks the highest-priority AFK issue using this order:
   1. Critical bugfixes
   2. Development infrastructure (tests, types, dev scripts)
   3. Tracer bullets for new features (thin end-to-end slices)
   4. Polish and quick wins
   5. Refactors
3. **Implementation** — Ralph uses `/tdd` (red-green-refactor) to complete the task.
4. **Feedback loops** — Runs `flutter test` and type checks before committing.
5. **Commit** — Makes a git commit with key decisions, files changed, and any blockers noted in the message.
6. **Issue housekeeping** — Moves the completed issue file from `.agents/issues/` to `.agents/issues/done/`. If incomplete, adds a progress note to the file.

---

## After a run

- Check the commit Ralph made: `git log -1`
- If the issue is fully done, close the corresponding GitHub issue manually:
  ```bash
  gh issue close <number>
  ```
- Run again to pick up the next task.

---

## Issue file lifecycle

```
.agents/issues/<number>-<slug>.md     ← open, Ralph will pick this up
.agents/issues/done/<number>-<slug>.md  ← Ralph moved it here on completion
```

New issues are created by `/to-issues` (writes here + publishes to GitHub). Completed issues stay in `done/` as a local record.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `claude: command not found` | Claude Code CLI not installed | Install from https://claude.ai/code |
| `No issues found` | `.agents/issues/` is empty or all done | Add issues via `/to-issues` |
| `NO MORE TASKS` output | All open issues are HITL | Resolve HITL decisions, then re-run |
| Ralph commits unrelated files | Dirty working tree at start | Stash or commit your changes first |
| `gh` auth error inside run | GitHub CLI not authenticated | Run `gh auth login` |
| `all_issues.sh` stops early | Issue not moved to `done/` in a run | Check Ralph's output — the issue may be HITL or partially blocked |
