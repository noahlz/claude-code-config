# Git Commit Policy

**The user owns what gets merged.** The final commit and the push are theirs to make or to ask for.

## What agents may do

- **Read-only git is unrestricted** – `status`, `diff`, `log`, `show`, `rev-parse`, `merge-base` – in the main conversation and in subagents.
- **Autonomous coding subagents may make checkpoint commits in a long-running worktree** – work in progress, committed to that worktree's own branch at the points the dispatch prompt names. Use plain `git commit`, not a commit skill. Record drift evidence, before/after counts, and deliberate corrections in the message.
- **Sessions started by another session may make checkpoint commits on the same terms**, if each has its own worktree and branch. This holds even though the user can open them and talk to them.
- **Any session or subagent may test-merge branches in a throwaway worktree with a detached HEAD**, including the merge commits. Create it with `git worktree add --detach <dir> <ref> && git -C <dir> merge …`, since the hook recognizes `git -C <dir>` and runs it without a prompt. Merging the result into a branch still needs the user.
- **Any other interactive session commits only when the user asks**, on any branch or worktree. Otherwise stop and report that the work is ready.

## What agents never do

- `git push`, unless the user asks for it. Never force-push.
- `merge`, `rebase`, branch deletion, or anything else that rewrites shared history, unless the user asks for it by name. Test merges on a detached HEAD are exempt.
- `reset --hard` or `clean -fdx`. A hook blocks these, so ask the user to run them.

## Cost tracking

The user prefers to track what the work cost, in a `Claude-Cost-Metrics` commit trailer added with the `dev-workflow:commit-with-costs` skill.

- One trailer is enough for everything before the first push, since it covers all cost since the last one. Put it on the last commit before the first push, because amending a pushed commit needs a force push. After the first push, add a trailer to later commits too.
- When the user asks for a commit, push, or PR without mentioning costs and you are in doubt, ask whether to include them.
- Checkpoint commits by subagents and started sessions don't carry the trailer.

## In subagent prompts and session briefs

Say whether the subagent or started session commits, and at which points. If the prompt or brief doesn't say, it does not commit.
