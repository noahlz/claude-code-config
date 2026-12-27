#!/bin/bash
# Blocks Agent calls that would run a subagent on Fable (exit 2). Claude retries with another model.
#
# Hook input names the calling model (Claude Code 2.1.345+), which an agent without its own model
# inherits. On older versions the field is missing, so only an explicit "fable" is blocked.

INPUT=$(cat)
MODEL=$(echo "$INPUT" | jq -r '.tool_input.model // empty')
AGENT=$(echo "$INPUT" | jq -r '.tool_input.subagent_type // "general-purpose"')
CALLER_MODEL=$(echo "$INPUT" | jq -r '.model // empty')

block() {
  echo "Blocked: subagents must not run on Fable. $1" >&2
  exit 2
}

if [[ "$MODEL" == *fable* ]]; then
  block "Retry with model opus, sonnet, or haiku."
fi

# A fork ignores the model parameter, so an explicit model doesn't make it safe.
if [ -n "$MODEL" ] && [ "$AGENT" != "fork" ]; then
  exit 0
fi

# These agents set their own model, or (Explore) switch to Opus when the session is on Fable.
case "$AGENT" in
  coder-haiku|coder-sonnet|coder-opus|judge-opus) exit 0 ;;
  Explore|web-fetch|claude-code-guide|statusline-setup) exit 0 ;;
  code-simplifier:*|dev-workflow:*) exit 0 ;;
esac

if [[ "$CALLER_MODEL" == *fable* ]]; then
  if [ "$AGENT" = "fork" ]; then
    block "A fork always uses the session model. Use another agent type with model opus, sonnet, or haiku."
  fi
  block "'$AGENT' would inherit it from this session. Retry with model opus, sonnet, or haiku."
fi

exit 0
