# Git Commit Policy

**The user owns what gets merged.** The final commit and the push are theirs to make or to ask for.

## What agents may do

- **Read-only git is unrestricted** – `status`, `diff`, `log`, `show`, `rev-parse`, `merge-base` – in the main conversation and in subagents.
- **Autonomous coding subagents may make checkpoint commits in a long-running worktree** – work in progress, committed to that worktree's own branch at the checkpoints the spec or plan marks. Use plain `git commit`, not a commit skill. Record drift evidence, before/after counts, and deliberate corrections in the message.
- **The main interactive session commits only when the user asks**, on any branch or worktree. A commit point marked in a spec or plan is not a request: stop and report that the work is ready.

## What agents never do

- `git push`, unless the user asks for it. Never force-push.
- The final commit that closes a session's work, unless the user asks for it. Otherwise stop when the branch is ready and hand it to the user.
- `merge`, `rebase`, branch deletion, or anything else that rewrites shared history, unless the user asks for it by name.
- `reset --hard` or `clean -fdx`. A hook blocks these, so ask the user to run them.

## In specs, plans, and prompts

Mark commit points explicitly for worktree subagents. Unmarked steps do not commit. In subagent prompts, say whether the subagent commits.
