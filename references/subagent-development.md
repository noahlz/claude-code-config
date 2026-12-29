# Subagent Development Rules

## Dispatch Rules

In the main chat, make small edits yourself, meaning work you could finish in a handful of tool calls. Dispatch a `coder-*` subagent for large independent tasks or bulk mechanical changes.

For `coder-sonnet` and `coder-opus`, add this line to the prompt:

> - Write tests alongside implementation code, not separately.

### Task Sizing

Sizing is the dispatcher's job, not the subagent's.

- `coder-haiku`: exactly one directive – one action, with its sites and check spelled out. It may span many files ("rename `foo` to `bar` in these 12 files, then grep for `foo`"). Two different actions are two directives: dispatch them separately or send the work to Sonnet.
- `coder-sonnet` / `coder-opus`: give a coherent task and let the model plan it. Split only when parts are independent enough to run in parallel or the task won't fit one context.

### Dispatch Prompt

State the objective, the exact files or sites, the expected output, and the check to run.

- `coder-haiku`: read the files first and include the relevant excerpts (type signatures, function signatures, affected logic).
- `coder-sonnet` / `coder-opus`: give paths plus anything you already know that they would otherwise have to rediscover.

### Testing

Review new tests and any changes subagents make to existing test expectations.

## WORKTREE POLICY

Ask the user before creating worktrees. Use isolated worktrees for parallel subagents to prevent conflicts.

When a subagent works in an existing worktree, put that worktree's path in its prompt, and no other worktree's. Cost tracking uses the path to assign the subagent's usage.

## REVIEW RULES

- Review logic and structural changes. Check mechanical ones (renames, import updates) with `grep`.
- Make small review fixes in the main chat. If the fixes are large enough to dispatch, send them all to one subagent with every issue listed.
