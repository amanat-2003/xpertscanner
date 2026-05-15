#!/bin/bash

# Fetch issues from the markdown files, or fallback if none exist
issues=$(cat issues/*.md 2>/dev/null || echo "No issues found")

# Fetch the last 5 git commits with specific formatting
commits=$(git log -n 5 --format="%H%n%ad%n%B --- " --date=short 2>/dev/null || echo "No commits found")

# Read the base prompt instructions
prompt=$(cat ralph/prompt.md 2>/dev/null || echo "No prompt instructions found")

# Send the consolidated data to the Claude CLI
claude --permission-mode acceptEdits \
"Previous commits: 
$commits 

Issues: 
$issues 

Instructions:
$prompt"