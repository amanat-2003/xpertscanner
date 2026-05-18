# Agent Infrastructure

This directory contains the autonomous agent infrastructure for xpertscanner.

## Directory layout

```
.agents/
├── AI_GUIDELINES.md      # Source of truth for all AI coding guidelines
├── CONTEXT.md            # Domain glossary (Scan, Page, PDF Quality, etc.)
├── AGENTS.md             # This file
├── ralph/                # Ralph: the autonomous AFK agent
│   ├── once.sh           # Entry point — run this to invoke Ralph
│   ├── all_issues.sh     # Loop variant — clears the whole AFK backlog
│   └── prompt.md         # Ralph's system instructions
└── skills/               # Canonical home of every agent skill (mirrored into .claude/skills/ via symlinks)
```

Issues and PRDs live on **GitHub Issues**, not locally. Local drafts under `.agents/prd/` or `.agents/issues/` are temporary and should be pushed with `/push-prd-and-issues-to-github`, which deletes successfully pushed drafts. See `docs/agents/issue-tracker.md`.

---

## ralph/once.sh

### What it does

Invokes the chosen AI CLI (`claude` or `cursor-agent`) with:
- The last 5 git commits (for context on recent work)
- Ralph's prompt instructions from `ralph/prompt.md`

Ralph fetches the open AFK backlog from GitHub itself (`gh issue list --label "ready-for-agent"`), picks the highest-priority issue, works on it using `/tdd`, runs feedback loops, commits, and closes the GitHub issue. It does exactly one task per run.

`ralph/all_issues.sh` is the loop variant — it sets up a safety branch and runs the same flow until the AFK backlog is empty (or only HITL tasks remain).

### When to run

Run `once.sh` when:
- There are `ready-for-agent` issues on GitHub you want autonomously implemented.
- You want a single task completed hands-off while you do something else.
- You have a clean working tree (Ralph will commit — start from a clean state).

Do **not** run it when:
- There are uncommitted changes you care about (Ralph commits at the end).
- All open issues are HITL or `prd` — Ralph will print "nothing to do" and exit.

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

## skills/ — symlinked into .claude/skills/

Every agent skill lives canonically under `.agents/skills/<name>/SKILL.md`. The corresponding entry under `.claude/skills/<name>` is a symlink pointing back at it. Edit the file under `.agents/skills/`; Claude Code, Cursor, and any other tool reading from `.claude/skills/` sees the change immediately.

To add a new skill that should be available to both tools:

```bash
mkdir -p .agents/skills/<name>
# author .agents/skills/<name>/SKILL.md ...
ln -s ../../.agents/skills/<name> .claude/skills/<name>
```

Invariants (verified with `comm -3 <(ls .agents/skills | sort) <(ls .claude/skills | sort)` — output should be empty):

- Every directory in `.agents/skills/` has a matching symlink in `.claude/skills/`.
- Every entry in `.claude/skills/` is a symlink (no real duplicate dirs).

---

## Issue lifecycle

All issues live on **GitHub Issues**. Local files are temporary drafts only and should be removed after they are pushed.

```
PRD (label: prd)
    └─ broken into ──► child issues (label: ready-for-agent or ready-for-human)
                            └─ Ralph picks ──► implements ──► closes via gh issue close
```

- **PRDs** are created by `/to-prd` with the `prd` label. They are parent containers, not directly implementable, so they are excluded from the AFK backlog.
- **Child issues** are created by `/to-issues` from a PRD, with the `ready-for-agent` label (AFK) or `ready-for-human` label (HITL). Each child references its parent PRD by full GitHub URL in a `## Parent` section.
- **Completion**: the agent closes the GitHub issue directly via `gh issue close`.
- **Local draft recovery**: if PRDs or issues were created locally first, `/push-prd-and-issues-to-github` publishes them to GitHub with the correct labels and deletes the pushed local files.

See `docs/agents/issue-tracker.md` and `docs/agents/triage-labels.md`.
