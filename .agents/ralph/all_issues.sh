#!/bin/bash
# Resolve paths relative to this script's location, not the caller's CWD.
# Safe to run from project root, .agents/, or anywhere else.
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Prompt once for which AI CLI to drive every iteration. Defaults to claude.
echo "Which AI agent should run this task?"
echo "  1) claude"
echo "  2) cursor"
read -r -p "Choice [1]: " choice
choice="${choice:-1}"

case "$choice" in
  1|claude)
    AI_CLI="claude"
    AI_ARGS=(--permission-mode auto)
    ;;
  2|cursor)
    AI_CLI="cursor-agent"
    AI_ARGS=(-p --force)
    ;;
  *)
    echo "Invalid choice: '$choice'. Expected 1, 2, claude, or cursor." >&2
    exit 1
    ;;
esac

if ! command -v "$AI_CLI" >/dev/null 2>&1; then
  echo "Error: '$AI_CLI' is not installed or not on PATH." >&2
  exit 1
fi

# GitHub Issues is the source of truth. Fail fast if gh isn't authenticated.
if ! command -v gh >/dev/null 2>&1; then
  echo "Error: 'gh' CLI is not installed. Install from https://cli.github.com/." >&2
  exit 1
fi
if ! gh auth status >/dev/null 2>&1; then
  echo "Error: 'gh' CLI is not authenticated. Run 'gh auth login' first." >&2
  exit 1
fi

# Helper: count open AFK issues on GitHub.
afk_count() {
  gh issue list --state open --label "ready-for-agent" --json number --jq 'length' 2>/dev/null || echo "0"
}

# Record the branch we started on and create a safety branch for all work.
BASE_BRANCH=$(git -C "$SCRIPT_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null)
if [ -z "$BASE_BRANCH" ] || [ "$BASE_BRANCH" = "HEAD" ]; then
  echo "Could not determine current branch — aborting."
  exit 1
fi
WORK_BRANCH="${BASE_BRANCH}_afk_agent_all_issues"

if git -C "$SCRIPT_DIR" show-ref --verify --quiet "refs/heads/$WORK_BRANCH"; then
  echo "Branch '$WORK_BRANCH' already exists — switching to it and resuming."
  git -C "$SCRIPT_DIR" checkout "$WORK_BRANCH"
else
  echo "Creating branch '$WORK_BRANCH' off '$BASE_BRANCH'..."
  git -C "$SCRIPT_DIR" checkout -b "$WORK_BRANCH"
fi

initial=$(afk_count)
if [ "$initial" = "0" ]; then
  echo "No open 'ready-for-agent' issues on GitHub — nothing to do."
  git -C "$SCRIPT_DIR" checkout "$BASE_BRANCH"
  exit 0
fi

echo "Found $initial open AFK issue(s) on GitHub. Starting loop..."
run=0

while true; do
  remaining=$(afk_count)

  if [ "$remaining" = "0" ]; then
    echo "All issues complete after $run run(s)."
    break
  fi

  run=$((run + 1))
  echo ""
  echo "=== Run $run ($remaining AFK issue(s) remaining) ==="

  commits=$(git -C "$SCRIPT_DIR" log -n 5 --format="%H%n%ad%n%B --- " --date=short 2>/dev/null || echo "No commits found")
  prompt=$(cat "$SCRIPT_DIR/prompt.md" 2>/dev/null || echo "No prompt instructions found")

  # Issues are NOT pre-injected — the AI fetches them from GitHub per prompt.md.
  output=$("$AI_CLI" "${AI_ARGS[@]}" \
"Previous commits:
$commits

Instructions:
$prompt" | tee /dev/tty)

  # If the agent found nothing actionable, stop to avoid an infinite loop.
  if echo "$output" | grep -q "NO MORE TASKS"; then
    echo "Agent reports NO MORE TASKS — remaining issues may require human input."
    break
  fi

  # Re-check whether the AFK count actually dropped this iteration.
  new_remaining=$(afk_count)
  if [ "$new_remaining" = "$remaining" ]; then
    echo "AFK count did not drop this run — stopping to avoid an infinite loop."
    break
  fi
done

echo ""
echo "All work is on branch: $WORK_BRANCH"
echo "Review the changes, then merge back when satisfied:"
echo ""
echo "  git diff $BASE_BRANCH...$WORK_BRANCH"
echo "  git checkout $BASE_BRANCH && git merge --no-ff $WORK_BRANCH"
