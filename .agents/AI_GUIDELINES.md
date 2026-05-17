## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

Here is the condensed, token-optimized version of your rules. It retains every single technical constraint and instruction but strips out the conversational filler to keep the context window highly focused.

## 5. Project-Specific Guidelines

**1. Core Rules & Setup**
* **State & Routing:** Strictly use `provider` and `go_router`.
* **Safe File Paths:** Generate UUIDs for physical folder names (e.g., `.../file_system/[folder]/{uuid}/`) to prevent invalid character crashes. Map this UUID to the user's custom name in Supabase.
* **User Schema:** Create a `users` table linked to Supabase Auth (`user_id` referencing `auth.users`, plus basic profile fields). Omit premium/subscription columns for now.
* **Permissions:** Use `permission_handler` to manage and gracefully handle camera/storage permissions, including permanent denials.
* **Global Errors:** Implement global error-handling (e.g., Snackbars) for network, auth, and file system failures.
* **Cancellable Isolates (Crucial):** Heavy tasks (e.g., PDF generation) MUST run in background isolates. Because these must be cancellable via UI, **do NOT use `compute` or `Isolate.run`**. Explicitly use `Isolate.spawn` with a `ReceivePort` so you can call `isolate.kill()` if the user cancels.

**2. Architecture & Structure**
* **Feature-First:** Organize by feature (`lib/features/auth`, `scanner`, etc.), containing dedicated models, repositories, providers, views, and utils.
* **Core Foundation:** Use `lib/core/` strictly for global config, constants, themes, and global utils.
* **Root Separation:** Use `main.dart` *exclusively* for entry point and initializations (Supabase). Use `app.dart` for `MaterialApp` and Auth-Guard routing.
* **Modularization:** Strictly separate logic into minimal, single-purpose files.
* **Cross-Feature Placement:** Anything (widget, screen, provider, model, util, repository, dialog, helper) imported by **more than one feature** MUST live under `lib/core/` in the appropriate sub-folder (`widgets/`, `providers/`, `utils/`, `constants/`, `theme/`, etc.) — never inside any single `features/<x>/` directory. Before creating a file under `features/`, ask: "Will this be reused outside this feature?" If yes, place it in core from the start. When refactoring, search for any feature-folder file imported across feature boundaries and relocate it to core.

**3. Performance & State**
* **Separation of Concerns:** Completely isolate business logic and DB operations in Provider/Repository layers. The UI layer must remain blind to them.
* **Granular Rebuilds:** Target specific widget rebuilds (e.g., via `Consumer`). Avoid refreshing entire screens.
* **Memory Management:** Aggressively use `const` constructors. Always override `dispose()` to clear controllers, streams, and timers to prevent memory leaks.

**4. UI & Clean Code**
* **Modern UI & Layout:** Keep it edge-to-edge, clean, and beautiful. Use relative sizing (`Expanded`, `LayoutBuilder`) over hardcoded pixels. Apply glassmorphism (`BackdropFilter`), dynamic theming for accents, and oversized, bold typography.
* **Premium Animations:** Replace static flows with fluid UX using Shimmer loaders, Hero animations between screens, parallax scrolling, interactive assets (Rive/Lottie), and bouncy tap micro-interactions (`Transform.scale`).
* **Smart Components:** Use Draggable Bottom Sheets instead of full-screen pop-ups. Implement custom pull-to-refresh indicators, sticky headers (`SliverPersistentHeader`), contextual FABs (hide on scroll), and gesture-driven navigation (swipe-to-dismiss).
* **Sensory Feedback:** Integrate tactile Haptic Feedback (`HapticFeedback.lightImpact()`) on toggles, successful actions, and button presses.
* **Widget Extraction:** Extract UI components into `StatelessWidget` classes rather than helper methods.
* **Pure Build Methods:** Keep `build()` functions strictly pure (return UI only; zero API calls or state mutations).
* **Documentation & Linting:** Enable `flutter_lints`. Write minimal code with meaningful comments explaining the *why* (flow/logic), not just the *what*.

## 6. Git & GitHub Operations

**One identity. No AI co-authors.**

### Pinned identity

All terminal-driven git / GitHub work in this repo MUST run as:

- **`gh` CLI account:** `amanat-2003`
- **Git author:** `Amanat Singh <amanatsinghnain@gmail.com>`

Before any `gh` command, `git push` / `pull` / `fetch` against a GitHub remote, `git commit`, or remote change, verify with `gh auth status` and `git config user.email`. On mismatch — different active `gh` account, different git identity, or no auth — **STOP and ask**. Never silently run `gh auth login`, `gh auth switch`, or rewrite `git config` to "fix" it.

### No AI co-author trailers

Commits authored on the user's behalf must show only the user as author and contain **no `Co-authored-by:` / `Co-Authored-By:` trailer** attributing Cursor, Claude, Copilot, or any other AI / agent. Human co-author trailers (real people) are fine — only AI / agent ones are forbidden.

**Background — Cursor agent runtime caveat.** When `CURSOR_AGENT=1` is set, both `git commit` and `git commit --amend` are intercepted at the app layer and a `Co-authored-by: Cursor <cursoragent@cursor.com>` trailer is appended **after** the message reaches git — HEREDOC `-m`, `-F file`, and `--cleanup=verbatim` do not prevent it. There is no local-config or hook fix; the only way to produce a trailer-free commit is to rewrite it via plumbing before pushing. `git commit-tree` is not intercepted, so its output is byte-exact.

**Required workflow when committing as an agent (works in all environments):**

1. Stage and commit normally with a HEREDOC `-m` message you authored.

2. Scan `HEAD` with an **anchored** regex — body prose is allowed to mention the trailer name; only standalone trailer lines count:
   ```bash
   git log -1 --pretty=format:"%B" \
     | grep -E '^Co-[Aa]uthored-[Bb]y:.*<(cursoragent@cursor\.com|noreply@anthropic\.com)>$'
   ```

3. If any line matches, rewrite the commit via plumbing **before pushing**:
   ```bash
   PARENT=$(git rev-parse HEAD^)
   TREE=$(git rev-parse HEAD^{tree})
   CLEAN=$(git log -1 --pretty=format:"%B" \
     | sed -E '/^Co-[Aa]uthored-[Bb]y:.*<(cursoragent@cursor\.com|noreply@anthropic\.com)>$/d')
   NEW=$(printf '%s\n' "$CLEAN" | git commit-tree "$TREE" -p "$PARENT")
   git update-ref HEAD "$NEW"
   ```

4. Re-run the anchored scan from step 2 — `HEAD` must be clean.

5. `git push`.

Never push a commit whose `HEAD` message still contains an AI co-author trailer. Dirty commits left in the reflog from a corrected attempt are harmless (unreachable, ~90-day expiry); only run `git reflog expire ... && git gc` if explicitly asked.

## Agent skills

### Issue tracker

Issues are tracked in GitHub Issues. Skills use the `gh` CLI to read and write. See `docs/agents/issue-tracker.md`.

### Triage labels

Labels follow the canonical five-role vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout: `.agents/CONTEXT.md` documents the domain model. Architectural decisions live in `docs/adr/`. See `docs/agents/domain.md`.
