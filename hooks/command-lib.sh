#!/bin/bash
# Shared helpers for the PreToolUse hooks that inspect Bash commands. Sourced, not run directly.

# Anything up to a later argument of the same command.
ARGS='[[:space:]]([^;&|]*[[:space:]])?'
END='([[:space:];&|)"'\'']|$)'

# Where a command can start, after any env vars or wrappers. Anchoring here keeps searches for
# "git push" from matching.
START='(^|[;&|(])[[:space:]]*(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|timeout[[:space:]]+[^[:space:]]+|command|env|sudo|time|then|do|else|!|\{)[[:space:]]+)*'
VALUE="(\"[^\"]*\"|'[^']*'|[^[:space:]]+)"
# `git` plus global options such as `-C dir`.
GIT="${START}([^[:space:];&|(]*/)?git([[:space:]]+(-[Cc][[:space:]]+$VALUE|-[^[:space:]]+))*[[:space:]]+"

# Prints the command from hook input on stdin, without text that only describes commands:
# heredoc bodies and quoted -m/--title/--body values. Heredocs on a line that runs a shell are
# kept, since the shell executes them. Without perl, the command is printed unstripped.
read_command() {
  local command
  command=$(jq -r '.tool_input.command // empty')
  command=${command//$'\\\n'/ } # join continued lines, since grep matches line by line

  printf '%s' "$command" | perl -0777 -pe '
    # $1 = text before the heredoc, $4 = rest of its opening line
    s{^([^\n]*)(?<!<)<<-?[ \t]*(["\x27]?)([\w.-]+)\2([^\n]*)\n(?:.*?\n)?[ \t]*\3[ \t]*$}
     { my ($all, $before, $after) = ($&, $1, $4);
       $before =~ /\b(?:ba|z|da|k|s)?sh\b/ ? $all : "$before $after" }gmsex;
    # The repeat covers escaped apostrophes, as in: -m \x27it\x27\\\x27\x27s\x27
    s{(^|\s)(-[a-zA-Z]*m|--message|--title|--body|--notes)(?:\s+|=)?(?:"(?:\\.|[^"\\])*"|\x27[^\x27]*\x27|\\.)+}
     {$1$2 TEXT}gsx;
  ' 2>/dev/null || printf '%s' "$command"
}
