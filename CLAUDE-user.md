# Required Reading

Before an action in this table, read the linked file unless it is already in context.

| Before you... | Read |
|---------------|---------------|
| Write or edit code | [`./references/coding.md`](./references/coding.md) |
| Write, fix or run tests | [`./references/testing.md`](./references/testing.md) |
| Dispatch a subagent | [`./references/subagent-development.md`](./references/subagent-development.md) |
| Run `npm install`/`npm build` or debug Node failures | [`./references/npm.md`](./references/npm.md) |

# Rules for Model Usage
- Running as Fable: don't write code beyond small edits. Use Fable for orchestrating other agents or planning multi-step work, not implementation.
- Coding subagents: use a `coder-*` agent, which sets its own model. Use `coder-haiku` for a single action when the prompt can spell out every decision, `coder-sonnet` when the work needs some reading of surrounding code, and `coder-opus` when it needs judgment.
- Other subagents without their own model (`general-purpose`, `claude`, `Plan`): always pass `model`, or they inherit the session's.
  - `haiku`: lookups, extraction, and other mechanical work.
  - `sonnet`: web research, summarizing findings, and other simple tasks. Don't use Opus for these.
  - `opus`: complex analysis or design where a wrong call is expensive.
- Never run subagents on Fable.
