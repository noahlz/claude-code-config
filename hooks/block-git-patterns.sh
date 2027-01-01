#!/bin/bash
# Enforces rules/git-commits.md on Bash calls:
# - Destructive git commands are blocked (exit 2).
# - Merging, rebasing, and deleting branches (local or remote) prompt the user ("ask"). Merges that
#   only stage (--no-ff --no-commit) and `merge --abort` don't, since neither creates a commit.
#   Nor do `git -C <dir> merge` calls in a worktree with a detached HEAD, since they move no branch.
#   Nor do merges and rebases during a commit-with-costs workflow, which asks the user itself.
# - Plain pushes run without a prompt: a hook can't tell whether the user asked for one, so the
#   policy covers that.

# Resolve the symlink so the library is found even before install.sh links it.
source "$(dirname "$(readlink -f "$0")")/command-lib.sh"

INPUT=$(cat)
COMMAND=$(printf '%s' "$INPUT" | read_command)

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

MERGE_PATTERN='(merge|rebase)'
DELETE_PATTERN="(branch${ARGS}${DELETE}|push${ARGS}(${DELETE}|:[^[:space:]]+))"

# Succeeds if the commit-with-costs skill was invoked, by the user or by Claude, since the last
# message from the user or another session. Subagents don't count: they share the main session's
# transcript, but the workflow isn't theirs. If the transcript can't be read, the answer is no.
in_cost_workflow() {
  local transcript
  transcript=$(printf '%s' "$INPUT" | jq -r 'select(.agent_id == null) | .transcript_path // empty')
  [ -f "$transcript" ] || return 1

  # Parse line by line, because the last line may still be being written.
  jq -nR '
    # Messages sent while Claude is working are stored as attachments.
    def sender:
      if .type == "attachment" then .attachment.origin.kind
      elif .type != "user" then null
      elif .origin.kind then .origin.kind
      elif .isMeta or (.message.content | type == "array" and any(.[]; .type == "tool_result")) then null
      else "unknown" end;
    def typed_skill:
      .message.content
      | type == "string" and test("^<command-message>([^<:]+:)?commit-with-costs</command-message>");
    def called_skill:
      .type == "assistant" and (.isSidechain | not) and
      any(.message.content[]?; .type == "tool_use" and .name == "Skill"
        and (.input.skill | strings | test("(^|:)commit-with-costs$")));

    reduce (inputs | fromjson? | objects) as $row (false;
      ($row | sender) as $sender
      | if $sender == "human" then ($row | typed_skill)
        elif $sender != null and $sender != "task-notification" then false
        else . or ($row | called_skill) end)
    | if . then empty else halt_error(1) end
  ' "$transcript" >/dev/null 2>&1
}

# Succeeds if the directory, written as in the command, is a worktree with a detached HEAD, or if the
# command creates it as one. A rebase also detaches HEAD, but its result moves a branch.
is_detached() {
  local dir=${1//[\"\']/} git_dir segment
  if [[ $dir == /* && -e $dir ]]; then
    git_dir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) || return 1
    [ ! -d "$git_dir/rebase-merge" ] && [ ! -d "$git_dir/rebase-apply" ] &&
      ! git -C "$dir" symbolic-ref -q HEAD >/dev/null
    return
  fi

  # Compare as text, since the directory can be a shell variable. The `&&` skips the merge if the
  # worktree couldn't be created.
  while IFS= read -r segment; do
    segment=" ${segment//[\"\']/} "
    [[ $segment =~ [[:space:]](--detach|-d)[[:space:]] && $segment == *" $dir "* ]] && return 0
  done < <(echo "$COMMAND" | grep -oE "${GIT}worktree[[:space:]]+add[[:space:]][^;&|]*&&")
  return 1
}

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qE "${GIT}${pattern}${END}"; then
    echo "Blocked: 'git ${pattern%%[^a-z]*}' with these arguments is destructive. I can't run this – you'll need to run it yourself in the terminal." >&2
    exit 2
  fi
done

# Rename the exempt merges so that MERGE_PATTERN misses them but still sees the rest of the command.
# --no-commit needs --no-ff, because a fast-forward moves the branch anyway.
ASK_COMMAND=$(echo "$COMMAND" | sed -E \
  -e "s/merge${ARGS}--no-ff${ARGS}--no-commit${END}/merge-staged\\3/g" \
  -e "s/merge${ARGS}--no-commit${ARGS}--no-ff${END}/merge-staged\\3/g" \
  -e "s/merge[[:space:]]+--abort${END}/merge-abort\\1/g")

# Do the same for merges on a detached HEAD, unless the command could attach it or use another repo.
if ! echo "$COMMAND" | grep -qE "${GIT}(checkout|switch|symbolic-ref)${END}|GIT_(DIR|WORK_TREE)="; then
  while IFS= read -r merge; do
    dir=${merge#git -C }
    dir=${dir% merge }
    if is_detached "$dir"; then
      ASK_COMMAND=${ASK_COMMAND//"$merge"/git merge-detached }
    fi
  done < <(echo "$ASK_COMMAND" | grep -oE "git -C ${VALUE} merge " | sort -u)
fi

asks_for() {
  echo "$ASK_COMMAND" | grep -qE "${GIT}$1${END}"
}

if asks_for "$DELETE_PATTERN" || { asks_for "$MERGE_PATTERN" && ! in_cost_workflow; }; then
  jq -n '{hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: "Git policy: merges, rebases, and branch deletion need your approval."
  }}'
fi

exit 0
