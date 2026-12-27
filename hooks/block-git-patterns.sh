#!/bin/bash
# Enforces rules/git-commits.md on Bash calls:
# - Destructive git commands are blocked (exit 2).
# - Merging, rebasing, and deleting branches prompt the user ("ask").
# - Plain pushes run without a prompt: a hook can't tell whether the user asked for one, so the
#   policy covers that.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')
COMMAND=${COMMAND//$'\\\n'/ } # join continued lines, since grep matches line by line

# `git` where a command can start, after any env vars or wrappers, plus global options such as
# `-C dir`. Anchoring here keeps commit messages that mention "git push" from matching.
PREFIX='([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|timeout[[:space:]]+[^[:space:]]+|command|env|sudo|time|then|do|else|!|\{)[[:space:]]+'
GIT="(^|[;&|(])[[:space:]]*($PREFIX)*git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|-[^[:space:]]+))*[[:space:]]+"
ARGS='[[:space:]]([^;&|]*[[:space:]])?' # anything up to a later argument of the same command
END='([[:space:];&|)]|$)'

BLOCKED_PATTERNS=(
  "push${ARGS}(--force[a-z-]*(=[^[:space:]]*)?|-[a-zA-Z]*f[a-zA-Z]*|\\+[^[:space:]]+)"
  "reset${ARGS}--hard"
  "checkout${ARGS}\\."
  "clean${ARGS}(--force|-[a-zA-Z]*f[a-zA-Z]*)"
  "branch${ARGS}-[a-zA-Z]*D[a-zA-Z]*"
)

ASK_PATTERN="(merge|rebase|branch${ARGS}(-d|--delete))"

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qE "${GIT}${pattern}${END}"; then
    echo "Blocked: 'git ${pattern%%\[*}' with these arguments is destructive. I can't run this – you'll need to run it yourself in the terminal." >&2
    exit 2
  fi
done

if echo "$COMMAND" | grep -qE "${GIT}${ASK_PATTERN}${END}"; then
  jq -n '{hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: "Git policy: merges, rebases, and branch deletion need your approval."
  }}'
fi

exit 0
