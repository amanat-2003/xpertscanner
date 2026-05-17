#!/bin/bash
# Resolve paths relative to this script's location, not the caller's CWD.
# Safe to run from project root, .agents/, or anywhere else.
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Fetch issues from .agents/issues/
issues=$(cat "$SCRIPT_DIR/../issues/"*.md 2>/dev/null || echo "No issues found")

# Fetch the last 5 git commits with specific formatting
commits=$(git -C "$SCRIPT_DIR" log -n 5 --format="%H%n%ad%n%B --- " --date=short 2>/dev/null || echo "No commits found")

# Read the base prompt instructions
prompt=$(cat "$SCRIPT_DIR/prompt.md" 2>/dev/null || echo "No prompt instructions found")

# Send the consolidated data to the Claude CLI
claude --permission-mode acceptEdits \
"Previous commits:
$commits

Issues:
$issues

Instructions:
$prompt"
