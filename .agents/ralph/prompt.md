# ISSUES

**GitHub Issues** at https://github.com/amanat-2003/xpertscanner/issues is the only source of truth for AFK work. There are no local issue mirrors.

List the open AFK backlog:

```bash
gh issue list --state open --label "ready-for-agent" --json number,title,url --limit 100
```

If `gh` is not authenticated, hard-fail with a clear message.

You will work on the AFK issues only (label `ready-for-agent`). Do not work on issues with any other triage label (`ready-for-human`, `needs-info`, etc.). PRDs (label `prd`) are intentionally excluded — they are parent containers, not directly implementable; they're broken into children by `/to-issues`.

You've also been passed a file containing the last few commits. Review these to understand what work has been done.

If all AFK tasks are complete, output `<promise>NO MORE TASKS</promise>`.

# TASK SELECTION

Pick the next task. Prioritize tasks in this order:

1. Critical bugfixes
2. Development infrastructure

Getting development infrastructure like tests, types, and dev scripts ready is an important precursor to building features.

3. Tracer bullets for new features

Tracer bullets are small slices of functionality that go through all layers of the system, allowing you to test and validate your approach early. This helps in identifying potential issues and ensures that the overall architecture is sound before investing significant time in development.

TL;DR – build a tiny, end-to-end slice of the feature first, then expand it out.

4. Polish and quick wins
5. Refactors

Within the same priority tier, prefer the lower-numbered (older) issue. Skip any issue whose `## Blocked by` section references an issue that is still open.

# EXPLORATION

Fetch the chosen issue's full body from GitHub, then explore the repo:

```bash
gh issue view <N> --json number,title,body,url,labels
```

The fetched GitHub body is the spec.

# IMPLEMENTATION

Use `/tdd` to complete the task.

# FEEDBACK LOOPS

Before committing, run the feedback loops:

- Run flutter tests and type checks

# COMMIT

Make a git commit. The commit message must:

1. Include key decisions made
2. Include files changed
3. Include blockers or notes for the next iteration

# THE ISSUE

If the task is complete, close the GitHub issue with a summary comment:

```bash
gh issue close <N> --comment "> Closed by Ralph: implementation merged in <commit-sha>."
```

If the task is not complete, leave the GitHub issue open and post a progress comment describing what was done and what's left.

# SYNC GITHUB

After closing the issue, run `/sync-github` to close any parent PRD whose children are all done.

# FINAL RULES

ONLY WORK ON A SINGLE TASK.