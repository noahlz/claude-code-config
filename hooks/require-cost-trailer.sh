#!/bin/bash
# Blocks `git push` and `gh pr create` (exit 2) when no commit on the branch has a cost trailer.
# Claude then asks the user, and either adds one or reruns with SKIP_COST_CHECK=1.
#
# Applies only to repos whose default branch already uses the trailer. Anything it can't determine
# is allowed, since a missing trailer does no damage.

# Resolve the symlink so the library is found even before install.sh links it.
source "$(dirname "$(readlink -f "$0")")/command-lib.sh"

TRAILER='Claude-Cost-Metrics'

INPUT=$(cat)
COMMAND=$(printf '%s' "$INPUT" | read_command)

echo "$COMMAND" | grep -qE "(${GIT}push|${START}gh[[:space:]]+pr[[:space:]]+create)${END}" || exit 0

# The last two mean the same command adds the trailer before it pushes.
echo "$COMMAND" | grep -qE "SKIP_COST_CHECK=1|${TRAILER}|cost-trailer\.js" && exit 0

# Run where the command will: the session's directory, then a leading `cd`, then `git -C`.
enter() {
  local dir="$1"
  dir=${dir#[\"\']}
  dir=${dir%[\"\']}
  cd "${dir/#\~/$HOME}" 2>/dev/null || exit 0
}
CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty')
[ -n "$CWD" ] && enter "$CWD"
[[ "$COMMAND" =~ ^[[:space:]]*cd[[:space:]]+$VALUE[[:space:]]*(\&\&|\;) ]] && enter "${BASH_REMATCH[1]}"
[[ "$COMMAND" =~ git[[:space:]]+-C[[:space:]]+$VALUE[[:space:]]+push ]] && enter "${BASH_REMATCH[1]}"

BASE=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
if [ -z "$BASE" ]; then
  for ref in origin/main origin/master; do
    git rev-parse --verify --quiet "$ref" >/dev/null 2>&1 && BASE=$ref && break
  done
fi
[ -n "$BASE" ] || exit 0

has_trailer() {
  git log "$@" --format="%(trailers:key=$TRAILER,valueonly)" 2>/dev/null | grep -q .
}

has_trailer -200 "$BASE" || exit 0
COUNT=$(git rev-list --count "$BASE..HEAD" 2>/dev/null) || exit 0
[ "$COUNT" -gt 0 ] || exit 0
has_trailer "$BASE..HEAD" && exit 0

cat >&2 <<EOF
Blocked: this repo tracks costs, but no commit in $BASE..HEAD has a $TRAILER trailer.
Ask the user whether to add one with the dev-workflow:commit-with-costs skill:
- If the last commit isn't pushed yet, amend it with the trailer.
- If it is pushed, put the trailer on a new commit, since amending needs a force push.
If the user declines, rerun the command with SKIP_COST_CHECK=1 in front of it.
EOF
exit 2
