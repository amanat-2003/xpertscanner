# Ralph — Autonomous AFK Agent

Ralph is a single-task autonomous agent. Each run picks one `ready-for-agent` issue from **GitHub Issues**, implements it, commits, closes the issue, and stops. You invoke it; it works while you're away.

---

## Prerequisites

Before the first run, confirm both CLIs are installed and authenticated:

```bash
claude --version    # or: cursor-agent --version
gh auth status      # GitHub CLI
```

If `claude` is not found, install Claude Code from https://claude.ai/code. If `cursor-agent` is not found, install Cursor from https://cursor.com.

---

## When to use Ralph

**Use Ralph when:**
- There are open issues on GitHub labelled `ready-for-agent`.
- You want one task completed hands-off — Ralph does exactly one task per run.
- Your working tree is clean (Ralph will make a commit; uncommitted changes will be in the same commit or cause conflicts).

**Do not use Ralph when:**
- All remaining issues are HITL or `prd` — Ralph will print "nothing to do" and exit without doing anything.
- You have uncommitted work you don't want mixed into Ralph's commit.
- The issue requires a human design decision that hasn't been resolved yet.

---

## How to run

### Single issue

Picks one `ready-for-agent` issue from GitHub, implements it, commits, closes the issue, and stops:

```bash
bash .agents/ralph/once.sh
```

### All issues (loop)

Keeps calling Ralph until every open AFK issue is closed on GitHub or Ralph signals there is nothing left to do. All commits land on a dedicated branch (`{current_branch}_afk_agent_all_issues`) so you can review everything before merging:

```bash
bash .agents/ralph/all_issues.sh
```

When finished, the script prints the exact commands to diff and merge:

```bash
git diff main...main_afk_agent_all_issues
git checkout main && git merge --no-ff main_afk_agent_all_issues
```

The loop stops automatically when:
- `gh issue list --state open --label "ready-for-agent"` returns zero — all AFK issues are closed.
- Ralph outputs `NO MORE TASKS` — remaining issues are HITL and need human input.
- A run completes without the AFK count dropping — safety guard against an infinite loop.

Or, after making the scripts executable once:

```bash
chmod +x .agents/ralph/once.sh .agents/ralph/all_issues.sh
.agents/ralph/once.sh          # single
.agents/ralph/all_issues.sh    # all
```

**macOS:** no special setup. Both scripts use `/bin/bash` (ships with macOS) and no GNU-only tools. They resolve all paths relative to their own location, so the working directory does not matter.

---

## What happens during a run

1. **Pre-check** — The script verifies `gh` is authenticated and there is at least one open `ready-for-agent` issue on GitHub. If not, it exits without invoking the AI.
2. **Context** — Ralph receives the last 5 git commits and the prompt instructions in `prompt.md`. Issues are **not** pre-injected — Ralph fetches them from GitHub itself.
3. **Task selection** — Ralph picks the highest-priority AFK issue using this order:
   1. Critical bugfixes
   2. Development infrastructure (tests, types, dev scripts)
   3. Tracer bullets for new features (thin end-to-end slices)
   4. Polish and quick wins
   5. Refactors
4. **Implementation** — Ralph uses `/tdd` (red-green-refactor) to complete the task.
5. **Feedback loops** — Runs `flutter test` and type checks before committing.
6. **Commit** — Makes a git commit with key decisions, files changed, and any blockers noted in the message.
7. **Close** — Closes the GitHub issue via `gh issue close <N>` with a summary comment. If incomplete, posts a progress comment and leaves the issue open.
8. **Sync** — Runs `/sync-github` to close any parent PRD whose children are all done.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `claude: command not found` | Claude Code CLI not installed | Install from https://claude.ai/code |
| `cursor-agent: command not found` | Cursor CLI not installed | Install from https://cursor.com |
| `'gh' CLI is not authenticated` | GitHub CLI not logged in | Run `gh auth login` |
| `No open 'ready-for-agent' issues` | AFK backlog is empty | Create issues via `/to-issues` from a PRD, or triage existing issues |
| `NO MORE TASKS` output | All remaining open issues are HITL (`ready-for-human`, `needs-info`) | Resolve HITL decisions, then re-run |
| Ralph commits unrelated files | Dirty working tree at start | Stash or commit your changes first |
| `all_issues.sh` stops early | Issue not closed on GitHub in a run | Check Ralph's output — the issue may be HITL or partially blocked |
