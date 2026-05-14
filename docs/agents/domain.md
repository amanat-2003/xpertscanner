# Domain Docs

This project uses a **single-context** layout: one `CONTEXT.md` at the repo root + a `docs/adr/` directory for architectural decisions.

## CONTEXT.md

`CONTEXT.md` at the repo root documents the **domain model** and **project landscape**:

- **What problem are we solving?** — business context, user personas, key workflows
- **How is the system organized?** — major components, layers, key abstractions
- **What is the vocabulary?** — domain terms, key concepts, mental models
- **What are the constraints?** — performance requirements, compliance, integrations

### When Skills Read It

Skills like `grill-with-docs`, `diagnose`, and `tdd` read `CONTEXT.md` to:

- Understand domain language so they use correct terminology
- Learn the mental model so suggestions align with your architecture
- Understand constraints that affect implementation decisions

### How to Write It

- **Be specific.** Don't document the codebase structure (that's in README); document the *domain*.
- **Use your vocabulary.** If you call something a "scan," "folder," or "project," use those exact terms consistently.
- **Include the *why*.** If Flutter was chosen for a reason, say so. If a pattern exists, explain the constraint that drove it.
- **Keep it current.** When you make architectural decisions, update CONTEXT.md.

**Example outline:**

```markdown
# Context

## Overview
[1-2 paragraphs: what the app does, who uses it, key workflows]

## Architecture
[Components, layers, major abstractions]

## Domain Model
[Key entities: Scan, Folder, User, etc. Their relationships. Core invariants.]

## Constraints & Decisions
[Why Flutter? Why Supabase? Why this auth flow? Non-obvious requirements?]
```

## docs/adr/ — Architectural Decision Records

`docs/adr/` contains **Architectural Decision Records (ADRs)** — decisions that matter and their rationale.

### Format

One file per decision: `NNNN-decision-title.md`

```markdown
# NNNN. [Title]

**Status:** Accepted (or Proposed, Deprecated)

**Context:**
[What prompted this decision? What problem were we solving?]

**Decision:**
[What did we decide?]

**Rationale:**
[Why this decision? What tradeoffs did we accept?]

**Consequences:**
[What changes as a result? What are the implications?]

**Alternatives considered:**
[What else did we rule out? Why?]
```

### When Skills Read Them

`grill-with-docs` and similar skills read ADRs to understand:

- Prior decisions so they don't repeat old debates
- Tradeoffs that were intentional (not oversights)
- Constraints that shaped past work

### Common ADRs for Flutter Apps

Example decisions worth recording:

- "Use Riverpod/Provider for state management and why"
- "Supabase for backend and auth"
- "Feature-first folder structure"
- "How we handle offline sync"
- "Authentication flow and session management"
- "PDF generation in background isolates"
- "File path safety with UUIDs"

## Tips

- **Write CONTEXT.md first.** It's your north star. Skills use it to stay aligned.
- **Write ADRs as you make decisions.** Don't retroactively document; capture the thinking while fresh.
- **Link them.** In CONTEXT.md, reference relevant ADRs. In ADRs, reference CONTEXT.md.
- **Update them.** If a decision changes, mark the old ADR as deprecated and write a new one.

## Layout

```
repo-root/
├── CONTEXT.md                 ← Domain model and architecture overview
└── docs/adr/
    ├── 0001-state-management.md
    ├── 0002-auth-flow.md
    └── 0003-file-paths-uuid.md
```
