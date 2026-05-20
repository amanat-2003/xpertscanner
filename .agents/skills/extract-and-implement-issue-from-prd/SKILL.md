---
name: extract-and-implement-issue-from-prd
description: Extract the next actionable issue from a PRD, confirm scope with the user, implement it end-to-end, and close the issue. Use when the user wants to pick and complete the next slice from an existing PRD.
---

The issue tracker and triage label vocabulary should have been provided to you — run `/setup-matt-pocock-skills` if not.

This skill can be invoked at any part/step in conversation history, so 1st check what steps are actually covered and what are remaining.

## Process

### 1. Gather context

Work from whatever is already in the conversation context. If the user passes a PRD issue reference (issue number, URL, or path) as an argument, fetch it from the issue tracker and read its full body and comments. Check previous commits to understand current situation or scenario.

### 2. Explore the codebase (optional)

If you have not already explored the codebase, do so to understand the current state of the code. Issue titles and descriptions should use the project's domain glossary vocabulary, and respect ADRs in the area you're touching.

### 3. Pick the immediate next issue that can be created and then completed(from PRD). Confirm your pick from user. 

### 4. After confirming the issue, reason and think through root causes of the problem if it is a bug or if it is a new feature - think what is actually wanted and why? - After thinking through it, tell and confirm it from the user.

### 5. Reason and think through required additions or changes on high level architecture. After reasoning through it, tell and confirm it from the user.

### 6. Tell and confirm - Summary of code changes that you are going to do. Once user gives feedback - 
Do 2 Things:
1. Create and push actual issue to github with label `ready-for-agent`
2. Make actual code changes.

### 7. After making all code changes - update user about all the changes made (answering - what? where? how? why?). Ask the user for any further feedback before following final steps:
Do 2 things now:
a. Give a good commit message(A good commit message is a short, imperative summary that clearly explains what changed and why, serving as a clear roadmap for future developers.) - NOTE: DONOT Commit yourself, just give commit message.
b. Close the issue.(NOT the prd)

Taking feedback,getting confirmation from user in each step is prompted in order to keep the user updated about all new code and architecture changes, because in the end - he is the one responsible for code and its quality.
