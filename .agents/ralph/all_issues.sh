#!/bin/bash
# Resolve paths relative to this script's location, not the caller's CWD.
# Safe to run from project root, .agents/, or anywhere else.
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
ISSUES_DIR="$SCRIPT_DIR/../issues"
DONE_DIR="$ISSUES_DIR/done"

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

# Count open issues (excludes the done/ subdirectory)
issue_count=$(ls "$ISSUES_DIR"/*.md 2>/dev/null | wc -l | tr -d ' ')

if [ "$issue_count" -eq 0 ]; then
  echo "No issues found in $ISSUES_DIR — nothing to do."
  git -C "$SCRIPT_DIR" checkout "$BASE_BRANCH"
  exit 0
fi

echo "Found $issue_count open issue(s). Starting loop..."
run=0

while true; do
  remaining=$(ls "$ISSUES_DIR"/*.md 2>/dev/null | wc -l | tr -d ' ')

  if [ "$remaining" -eq 0 ]; then
    echo "All issues complete after $run run(s)."
    break
  fi

  run=$((run + 1))
  echo ""
  echo "=== Run $run ($remaining issue(s) remaining) ==="

  issues=$(cat "$ISSUES_DIR"/*.md 2>/dev/null)
  commits=$(git -C "$SCRIPT_DIR" log -n 5 --format="%H%n%ad%n%B --- " --date=short 2>/dev/null || echo "No commits found")
  prompt=$(cat "$SCRIPT_DIR/prompt.md" 2>/dev/null || echo "No prompt instructions found")

  output=$("$AI_CLI" "${AI_ARGS[@]}" \
"Previous commits:
$commits

Issues:
$issues

Instructions:
$prompt" | tee /dev/tty)

  # If Ralph found nothing actionable, stop to avoid an infinite loop.
  if echo "$output" | grep -q "NO MORE TASKS"; then
    echo "Ralph reports NO MORE TASKS — remaining issues may require human input."
    break
  fi

  # Re-check whether the done/ dir gained a new file this iteration.
  new_remaining=$(ls "$ISSUES_DIR"/*.md 2>/dev/null | wc -l | tr -d ' ')
  if [ "$new_remaining" -eq "$remaining" ]; then
    echo "No issue was moved to done/ this run — stopping to avoid an infinite loop."
    break
  fi
done

echo ""
echo "All work is on branch: $WORK_BRANCH"
echo "Review the changes, then merge back when satisfied:"
echo ""
echo "  git diff $BASE_BRANCH...$WORK_BRANCH"
echo "  git checkout $BASE_BRANCH && git merge --no-ff $WORK_BRANCH"
