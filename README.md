# claude-code-config

My [Claude Code](https://claude.ai/code) configuration, shared publicly for reference. Includes install script and tests suite.

[![Unit Tests](https://github.com/noahlz/claude-code-config/actions/workflows/test.yml/badge.svg)](https://github.com/noahlz/claude-code-config/actions/workflows/test.yml)

## Philosophy

**Keep `CLAUDE.md` minimal** - a set of focused [rules](./rules) [beats a sprawling prompt](https://arxiv.org/abs/2602.11988).

**Write down preferences, not process.** Rules cover what the model can't infer: my preferences, permissions, and facts about my machine. How to approach the work is decided in the session. Microsoft's [Freehand](https://microsoft.github.io/FreeHand/) paper makes the case for this: it reports that fixed harness presets help weaker models but hold back frontier ones.

**Use hooks, not prompt instructions.** Hard rules belong in hooks, not "reminders" to the LLM. Hooks are enforced mechanically. Instructions are mere suggestions that waste context (and tokens!).

**Cross-platform notifications for long tasks.** Get alerted when Claude finishes long-running work. Configurable and customizable – see [Notifications](#notifications).

**Terse output style** Use flat language, avoid sycophantic filler phrases ("Great idea!", "You're absolutely right!"). Summarize edits concisely. Less noise, direct feedback.

## Layout

- [`CLAUDE-user.md`](./CLAUDE-user.md) – installed as `~/.claude/CLAUDE.md`. Says which reference to read when, and which models to use for subagents.
- [`rules/`](./rules) – loaded in every session: git commits, feedback, file searches, punctuation.
- [`references/`](./references) – read only when needed: coding, testing, subagents, npm.
- [`agents/`](./agents) – subagents that set their own model. `coder-haiku`, `coder-sonnet`, and `coder-opus` take coding work that needs increasing judgment, and `judge-opus` makes decisions that nothing later would catch.
- [`hooks/`](./hooks), [`skills/`](./skills), and [`output-styles/`](./output-styles)

## Skills

### `brainstorming` (adapted from Superpowers)

[`skills/brainstorming`](./skills/brainstorming) is adapted from the `brainstorming` skill in [Superpowers](https://github.com/obra/superpowers) v6.4.1 by Jesse Vincent, used under the [MIT License](./skills/brainstorming/LICENSE).

**Why:** I used Superpowers for its brainstorm → spec flow, but with current models the process around the conversation is overhead. Whether to write a spec or a plan is decided in the session. So I dropped the plugin and kept only the interactive brainstorming.

**Changes from upstream:**

- Runs only when I type `/brainstorming` (`disable-model-invocation: true`).
- Reduced to the conversation: clarify intent, ask one question at a time, compare approaches, and summarize the decisions.
- Request classification, approval gates, checklists, specs, and implementation steps removed.

### `set-voice`

[`skills/set-voice`](./skills/set-voice) lists, picks, or randomizes the macOS voice used for [audio notifications](#voice-customization-macos).

## Hooks

Behaviors enforced by hooks:

- Hard block destructive commands such as `rm -rf` and `drop table users`
- Block recursive searches and test runs that start from `/` or the home folder
- Block force pushes and other destructive git commands, and ask before rebases, branch deletions (local or remote), and merges that aren't just staged (test merges in a throwaway worktree and the `commit-with-costs` skill's own merges and rebases don't prompt)
- Block pushing a branch or opening a PR without a cost trailer, in repos that already use one. The trailer comes from the `commit-with-costs` skill in my separate `dev-workflow` plugin. Put `SKIP_COST_CHECK=1` in front of the command to skip the check
- Block subagents from running on Fable, whether requested or inherited from the session
- Send notifications for long-running turns, failed turns, and plans ready for review
- Fire OS notifications for permission prompts (macOS)

## Notifications

All notifications are off inside Claude Desktop.

### Stop-notification (long-running turns)

When Claude finishes a turn, a notification fires if it took longer than `CLAUDE_NOTIFICATION_THRESHOLD` (default 120s). Set via `CLAUDE_NOTIFICATION_METHOD`:

- **macOS**: `say` (audio, default) – reads completion message aloud. Set to `notification` for visual popup via `osascript`.
- **Windows**: `BurntToast` PowerShell popup (if available); silently skipped otherwise.
- **Linux**: Silently skipped.

Failed turns and plans ready for review use the same method but always notify, whatever the threshold.

### Permission-prompt notifications (macOS)

The `notify-on-permission.sh` hook fires an immediate notification whenever Claude Code needs tool-use permission, naming the specific request (e.g., `Bash: /bin/rm /tmp/foo`). Audio is the `Blow.aiff` chime via `afplay`, bypassing per-app sound gating.

Install `terminal-notifier` (`brew install terminal-notifier`) for grouped alerts and click-to-focus the originating terminal; otherwise uses `osascript`. Override target app via `CLAUDE_PERMISSION_TERMINAL_BUNDLE` env var or `~/.claude/permission-terminal-bundle` file (set to `none` to disable; defaults to `$TERM_PROGRAM`). Click-to-focus is best-effort on macOS 11+ due to Apple's restrictions.

### Voice customization (macOS)

By default, stop-notifications use the system voice set in System Settings. To override, create `~/.claude/say-voice` with a voice name (e.g., `Fred`, `Victoria`), or use the `set-voice` skill to list available voices, pick randomly, or set a specific voice.

## Installation 

### ⚠️ WARNING⚠️  Do not clone and install this directly! 

**The install script halts if you are not me.** 

If you want to use it:

1. [Fork](https://github.com/noahlz/claude-code-config/fork) this repo
2. Review and customize `settings.hooks.json`, `CLAUDE-user.md`, and the hook scripts for your own setup
3. Edit `install.sh` to check for your own username instead of `noahlz`
4. Run `./install.sh` from your fork

*Running someone else's Claude Code config without reviewing it first is a bad idea – hooks run automatically and can have broad system access.*

### Prerequisites

- Node.js >= 20.11 (installation and test suite)
- `jq` and `perl` (hooks)
- macOS, Windows, or Linux (notifications are cross-platform)

### Installation Instructions

```bash
git clone https://github.com/noahlz/claude-code-config.git
cd claude-code-config
./install.sh
```

The script creates symlinks into your `~/.claude/` (Claude user home) into files in the repo. If a file already exists at a target path, it is backed up as `<filename>.bak` before being replaced. Running it again on already-linked files is safe – those are skipped.

It also changes `~/.claude/settings.json`: it **replaces the whole `hooks` block** with `settings.hooks.json` and sets `outputStyle` to `terse`. The previous file is saved as `settings.json.bak`, which each run overwrites.

## Testing

This project has executable code...so we need unit tests!

- `npm test` - Test hook scripts
- `npm run test:integration` - Test hooks via `claude -p --model haiku`
- `npm run test:all`

**NOTE:** Integration tests require an Anthropic API key and use real tokens!

## Inspiration

I (with Claude) completely re-wrote my user-level `CLAUDE.md` after watching these two videos by [Matt Pocock](https://github.com/mattpocock):

"Never Run claude /init"  
[![Never Run claude /init](https://img.youtube.com/vi/9tmsq-Gvx6g/0.jpg)](https://www.youtube.com/watch?v=9tmsq-Gvx6g)

"How to actually force Claude Code to use the right CLI (don't use CLAUDE.md)"  
[![How to actually force Claude Code to use the right CLI (don't use CLAUDE.md)](https://img.youtube.com/vi/3CSi8QAoN-s/0.jpg)](https://www.youtube.com/watch?v=3CSi8QAoN-s&t=6s)

Check them out!

## License

[MIT License](./LICENSE)

