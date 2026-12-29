# Git Commit Policy

**The user owns what gets merged.** The final commit and the push are theirs to make or to ask for.

## What agents may do

- **Read-only git is unrestricted** – `status`, `diff`, `log`, `show`, `rev-parse`, `merge-base` – in the main conversation and in subagents.
- **Autonomous coding subagents may make checkpoint commits in a long-running worktree** – work in progress, committed to that worktree's own branch at the points the dispatch prompt names. Use plain `git commit`, not a commit skill. Record drift evidence, before/after counts, and deliberate corrections in the message.
- **The main interactive session commits only when the user asks**, on any branch or worktree. Otherwise stop and report that the work is ready.

## What agents never do

- `git push`, unless the user asks for it. Never force-push.
- `merge`, `rebase`, branch deletion, or anything else that rewrites shared history, unless the user asks for it by name.
- `reset --hard` or `clean -fdx`. A hook blocks these, so ask the user to run them.

## In subagent prompts

Say whether the subagent commits, and at which points. If the prompt doesn't say, the subagent does not commit.
