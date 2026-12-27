#!/bin/bash
# Blocks recursive forced rm commands hard (exit 2), however the flags are written.

# Resolve the symlink so the library is found even before install.sh links it.
source "$(dirname "$(readlink -f "$0")")/command-lib.sh"

COMMAND=$(read_command)

# Not limited to the start of a command, so `xargs rm -rf` and `bash -c "rm -rf x"` match too.
RM="(^|[[:space:];&|(/\"'\\\\])rm"
RECURSIVE='(-[a-z]*r[a-z]*|--recursive)'
FORCE='(-[a-z]*f[a-z]*|--force)'
COMBINED='-[a-z]*(r[a-z]*f|f[a-z]*r)[a-z]*'

if echo "$COMMAND" | grep -qiE -e "${RM}${ARGS}(${COMBINED}|${RECURSIVE}${ARGS}${FORCE}|${FORCE}${ARGS}${RECURSIVE})${END}"; then
  echo "Blocked: recursive forced 'rm' is restricted. I can't run this – you'll need to run it yourself in the terminal." >&2
  exit 2
fi

exit 0
