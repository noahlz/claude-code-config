# Subagent Development Rules

## Dispatch Rules

During spec implementation, make small edits in the main chat, meaning work you could finish in a handful of tool calls. Dispatch a `coder-*` subagent for large independent tasks or bulk mechanical changes.

Include this block verbatim at the top of every subagent prompt:

> **Subagent constraints – follow these exactly:**
> - Read-only git (`status`, `diff`, `log`, `show`) is always fine. Inside a worktree you may `git add`/`git commit` to that worktree's branch as checkpoints, using plain `git commit` and not a commit skill; outside one, do not commit. Never `push`, `merge`, `rebase`, `reset --hard`, or `clean -fdx`, and never make the closing commit – the user does that.

For `coder-sonnet` and `coder-opus`, add this line to the block:

> - Write tests alongside implementation code, not separately.

### Task Sizing

Sizing is the dispatcher's job, not the subagent's.

- `coder-haiku`: exactly one directive – one action, with its sites and check spelled out. It may span many files ("rename `foo` to `bar` in these 12 files, then grep for `foo`"). Two different actions are two directives: dispatch them separately or send the work to Sonnet.
- `coder-sonnet` / `coder-opus`: give a coherent task and let the model plan it. Split only when parts are independent enough to run in parallel or the task won't fit one context.

### Dispatch Prompt

State the objective, the exact files or sites, the expected output, and the check to run.

### Pre-read before dispatch

Read files the task will touch. Include relevant excerpts (type signatures, function signatures, affected logic) in the subagent prompt. Don't make subagents re-discover context you already have.

### Testing

- When subagents modify existing test expectations, those changes MUST also be reviewed.
- Test-quality review covers both new tests and modified assertions.

## WORKTREE POLICY

Ask the user before creating worktrees. Use isolated worktrees for parallel subagents to prevent conflicts.

## REVIEW RULES

### Mechanical tasks – skip both spec review and code quality review

Tasks that only connect existing pieces without introducing new logic (e.g. find-replace renames, updating imports). Verify with `grep` instead.

### Logic changes – require spec review. Structural changes – require code quality review.

- Combine spec + quality review into one pass for small modules (under ~400 lines, 3 or fewer files).
- Make small review fixes in the main chat. If the fixes are large enough to dispatch, send them all to one subagent with every issue listed.
