# Agent Infrastructure

This directory contains the autonomous agent infrastructure for xpertscanner.

## Directory layout

```
.agents/
├── AI_GUIDELINES.md      # Source of truth for all AI coding guidelines
├── CONTEXT.md            # Domain glossary (Scan, Page, PDF Quality, etc.)
├── AGENTS.md             # This file
├── issues/               # Local mirrors of GitHub issues (ready-for-agent)
│   └── done/             # Completed issues moved here after finishing
├── prd/                  # Product Requirements Documents
├── ralph/                # Ralph: the autonomous AFK agent
│   ├── once.sh           # Entry point — run this to invoke Ralph
│   └── prompt.md         # Ralph's system instructions
└── skills/               # Local copies of installed agent skills
```

---

## ralph/once.sh

### What it does

Invokes Claude Code with:
- All open issue files from `.agents/issues/*.md`
- The last 5 git commits (for context on recent work)
- Ralph's prompt instructions from `ralph/prompt.md`

Ralph picks the highest-priority **AFK** issue, works on it using `/tdd`, runs feedback loops, commits, and moves the issue file to `.agents/issues/done/`. It does exactly one task per run.

### When to run

Run `once.sh` when:
- There are `ready-for-agent` issues in `.agents/issues/` you want autonomously implemented.
- You want a single task completed hands-off while you do something else.
- You have a clean working tree (Ralph will commit — start from a clean state).

Do **not** run it when:
- There are uncommitted changes you care about (Ralph commits at the end).
- All open issues are HITL — Ralph will output `NO MORE TASKS` and exit.

### Prerequisites

1. **Claude Code CLI** installed and authenticated:
   ```bash
   claude --version   # should print a version
   ```
2. **`gh` CLI** installed and authenticated (used by agent skills):
   ```bash
   gh auth status
   ```
3. Clean or committed working tree.

### How to run

From **anywhere in the project** (path-independent since the 2025-05-17 fix):

```bash
bash .agents/ralph/once.sh
```

Or make it executable once and run directly:

```bash
chmod +x .agents/ralph/once.sh
.agents/ralph/once.sh
```

macOS note: no separate file needed. The script uses `/bin/bash` which ships with macOS. It does not use any GNU-only tools.

---

## AI_GUIDELINES.md — single source of truth

Edit `.agents/AI_GUIDELINES.md` to update coding guidelines for all AI tools at once. The following are symlinks that resolve to it automatically:

| Symlink | Tool |
|---------|------|
| `CLAUDE.md` | Claude Code |
| `.cursor/rules/ai_guidelines.mdc` | Cursor |
| `.github/copilot-instructions.md` | GitHub Copilot |

No sync script needed — symlinks are transparent.

> `docs/scripts/sync_ai_guidelines.sh` is now obsolete (it copied files; symlinks replaced it).

---

## CONTEXT.md — domain glossary

`.agents/CONTEXT.md` is the canonical domain glossary. Updated by the `/grill-with-docs` skill as terms are resolved. Do not add implementation details here — glossary only.

---

## Issue lifecycle

```
.agents/issues/<number>-<slug>.md   ← open, ready for Ralph
.agents/issues/done/<number>-<slug>.md   ← completed by Ralph
```

Issues are created by the `/to-issues` skill (writes locally + publishes to GitHub Issues). When Ralph completes a task it moves the local file to `done/` — close the corresponding GitHub issue manually.
