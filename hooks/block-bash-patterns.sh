#!/bin/bash
# Blocks pipe-to-tee and destructive SQL commands hard (exit 2). Claude must ask user first.
# Git and rm patterns are handled by dedicated scripts. Those have no `if` filter in
# settings.hooks.json, because `Bash(rm *)` skips full paths such as /bin/rm.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

BLOCKED_PATTERNS=(
  '\|\s*tee\b'
  'drop table'
  'drop database'
)

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qiE "$pattern"; then
    echo "Blocked: '$pattern' is a restricted pattern. I can't run this — you'll need to run it yourself in the terminal." >&2
    exit 2
  fi
done

exit 0