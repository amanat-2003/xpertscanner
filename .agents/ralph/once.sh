#!/bin/bash
# Resolve paths relative to this script's location, not the caller's CWD.
# Safe to run from project root, .agents/, or anywhere else.
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Prompt for which AI CLI to drive this run. Defaults to claude on empty input.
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

# Cheap pre-check: if the AFK backlog is empty, don't burn an AI call.
afk_count=$(gh issue list --state open --label "ready-for-agent" --json number --jq 'length' 2>/dev/null || echo "0")
if [ "$afk_count" = "0" ]; then
  echo "No open 'ready-for-agent' issues on GitHub — nothing to do."
  exit 0
fi

# Fetch the last 5 git commits with specific formatting (recent-work context).
commits=$(git -C "$SCRIPT_DIR" log -n 5 --format="%H%n%ad%n%B --- " --date=short 2>/dev/null || echo "No commits found")

# Read the base prompt instructions (it tells the AI to fetch issues itself via gh).
prompt=$(cat "$SCRIPT_DIR/prompt.md" 2>/dev/null || echo "No prompt instructions found")

# Send the consolidated data to the chosen CLI. Issues are NOT pre-injected —
# the AI fetches them from GitHub per prompt.md.
"$AI_CLI" "${AI_ARGS[@]}" \
"Previous commits:
$commits

Instructions:
$prompt"
