---
name: git-commit-helper
description: Guidelines for generating structured, informative Git commit messages, including AI chat context and agent-specific execution rules.
---

# Git Commit Helper

Follow these instructions when asked to generate or execute a Git commit.

## 1. Commit Message Structure
A good commit message must have a clear separation between a short summary and a detailed explanation.

- **Subject Line:** Max 50 characters. Use imperative mood (e.g., "Add feature", not "Added feature"). Capitalize the first letter. Do not end with a period.
- **Blank Line:** A mandatory blank line separating the subject and the body.
- **Body:** Wrap text at 72 characters. Explain the *what* and the *why*, not the *how* (the code explains how).
- **Footer (Optional):** Issue tracker IDs (e.g., `Fixes #123`), breaking changes.

## 2. Documenting AI Context (The "Why")
When code is generated or influenced by an AI chat, you MUST summarize the context of the conversation in the commit body. 
Include a "Design Decisions" or "AI Context" section that explains:
- **Why this approach:** The reasoning behind the chosen solution based on the chat.
- **Alternatives considered:** Why other approaches discussed in the chat were discarded.

This ensures the thought process and trade-offs are permanently recorded in the Git history.

## 3. Execution Rules (CRITICAL)
Check your own identity and capabilities before creating a commit.

- **If you are Antigravity (Google's AI coding assistant):** You are authorized to execute the `git commit` and `git push` commands directly.
- **If you are Claude, Cursor, GitHub Copilot, or ANY OTHER AI agent:** You MUST NOT execute the commit or push commands yourself. You must output the final commit message in a standard, copy-pasteable code block so the user can manually commit it. Do NOT add any co-author headers.
- **Never commit temporary files:** If you create a temporary file (e.g., `commit_message.txt`) to format the commit message, do NOT stage it. Avoid using `git add -A` or `git add .` indiscriminately if untracked temporary files are present. Ensure temporary files are deleted and never enter the git history.
