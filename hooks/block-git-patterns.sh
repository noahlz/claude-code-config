#!/bin/bash
# Enforces rules/git-commits.md on Bash calls:
# - Destructive git commands are blocked (exit 2).
# - Merging, rebasing, and deleting branches (local or remote) prompt the user ("ask"). Merges that
#   only stage (--no-ff --no-commit) and `merge --abort` don't, since neither creates a commit.
# - Plain pushes run without a prompt: a hook can't tell whether the user asked for one, so the
#   policy covers that.

# Resolve the symlink so the library is found even before install.sh links it.
source "$(dirname "$(readlink -f "$0")")/command-lib.sh"

COMMAND=$(read_command)

FORCE='(--force|-[a-zA-Z]*f[a-zA-Z]*)'
DELETE='(--delete|-[a-zA-Z]*d[a-zA-Z]*)'
WHOLE_TREE='(\./?|:/)'

BLOCKED_PATTERNS=(
  "push${ARGS}(--force[a-z-]*(=[^[:space:]]*)?|-[a-zA-Z]*f[a-zA-Z]*|--mirror|\\+[^[:space:]]+)"
  "reset${ARGS}--hard"
  "checkout${ARGS}(${WHOLE_TREE}|${FORCE})"
  "switch${ARGS}(${FORCE}|--discard-changes)"
  # `restore --staged .` only unstages, so it stays allowed unless --worktree is also given.
  "restore([[:space:]]+(-W|--worktree|-q|--quiet|-s[[:space:]]*[^[:space:]]+|--source[=[:space:]][^[:space:]]+|--))*[[:space:]]+${WHOLE_TREE}"
  "restore${ARGS}(--worktree|-[a-zA-Z]*W[a-zA-Z]*)${ARGS}${WHOLE_TREE}"
  "clean${ARGS}${FORCE}"
  "stash[[:space:]]+clear"
  "branch${ARGS}(-[a-zA-Z]*D[a-zA-Z]*|-[a-zA-Z]*(df|fd)[a-zA-Z]*|${DELETE}${ARGS}${FORCE}|${FORCE}${ARGS}${DELETE})"
)

ASK_PATTERN="(merge|rebase|branch${ARGS}${DELETE}|push${ARGS}(${DELETE}|:[^[:space:]]+))"

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qE "${GIT}${pattern}${END}"; then
    echo "Blocked: 'git ${pattern%%[^a-z]*}' with these arguments is destructive. I can't run this – you'll need to run it yourself in the terminal." >&2
    exit 2
  fi
done

# Rename the exempt merges so that ASK_PATTERN misses them but still sees the rest of the command.
# --no-commit needs --no-ff, because a fast-forward moves the branch anyway.
ASK_COMMAND=$(echo "$COMMAND" | sed -E \
  -e "s/merge${ARGS}--no-ff${ARGS}--no-commit${END}/merge-staged\\3/g" \
  -e "s/merge${ARGS}--no-commit${ARGS}--no-ff${END}/merge-staged\\3/g" \
  -e "s/merge[[:space:]]+--abort${END}/merge-abort\\1/g")

if echo "$ASK_COMMAND" | grep -qE "${GIT}${ASK_PATTERN}${END}"; then
  jq -n '{hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: "Git policy: merges, rebases, and branch deletion need your approval."
  }}'
fi

exit 0
