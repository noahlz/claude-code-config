#!/bin/bash
# Blocks commands that would walk the whole disk or home folder (exit 2): recursive searches
# rooted there, and tools given it as their root. Splits the command into words, because a regex
# can't tell the pattern in `rg / src` from the path in `rg "a|b" /`.

# Resolve the symlink so the library is found even before install.sh links it.
source "$(dirname "$(readlink -f "$0")")/command-lib.sh"

# `read` returns non-zero at the end of a heredoc.
read -r -d '' SCAN <<'PERL'
use strict;
use warnings;

# Options that take a separate value, so the value isn't mistaken for a pattern or path.
my %VALUE_OPTS = (
  grep => qr/^(-[a-zA-Z]*[efmABCdD]|--(regexp|file|include|exclude|exclude-dir|max-count|context))$/,
  rg   => qr/^(-[a-zA-Z]*[efgtTmABCdjrME]|--(regexp|file|glob|iglob|type|type-not|max-count|max-depth|context|replace|sort))$/,
  fd   => qr/^(-[a-zA-Z]*[etdEcjS]|--(extension|type|max-depth|exclude|color|threads|size))$/,
  du   => qr/^(-[dIBt]|--(max-depth|exclude))$/,
  tree => qr/^-[LPIo]$/,
);
my %ALIAS = (egrep => 'grep', fgrep => 'grep', ggrep => 'grep', gfind => 'find', fdfind => 'fd',
             ag => 'rg', ack => 'rg', gdu => 'du', gls => 'ls');
my $SEARCH = qr/^(find|grep|rg|fd|du|tree|ls)$/;
my $RUNNER = qr/^(vitest|jest|mocha|pytest)$/;
my $WRAPPER = qr/^(sudo|env|command|exec|time|timeout|gtimeout|nice|nohup|xargs|caffeinate|npx|bunx|pnpm|yarn)$/;
my $KEYWORD = qr/^(then|do|else|elif|if|while|until|!|\{)$/;

sub name { my $n = shift; $n =~ s{.*/}{}; $ALIAS{$n} // $n }

# True for /, the home folder, and the folders that hold them, also written as `/*` or `~/.`.
sub broad {
  my $p = shift;
  return 0 unless $p =~ m{^[/~\$]};
  $p =~ s{(?:/+(?:\.{1,2}|\*+)?)+$}{};
  return 1 if $p eq '' || $p eq ($ENV{HOME} // '');
  return $p =~ m{^(?:~[\w.-]*|\$HOME|\$\{HOME\}|/(?:Users|home)(?:/[^/]+)?|/System/Volumes(?:/Data)?|/Volumes)$};
}

sub deny { print $_[0]; exit 2 }

sub check {
  my ($words, $quoted, $in_broad, $piped) = @_;
  my @w = @$words;

  for my $i (0 .. $#w) {
    deny($w[$i]) if !$quoted->[$i] && $w[$i] =~ m{^(.*?)/\*\*} && broad("$1/");
    next unless $w[$i] =~ /^--(?:roots?|root-?dir|dir|cwd|search-path|base-directory)(?:=(.*))?$/is;
    my $value = $1 // $w[$i + 1] // '';
    deny("$w[0] $w[$i]") if broad($value);
  }

  shift @w while @w && ($w[0] =~ $KEYWORD || $w[0] =~ /^\w+=/);
  return unless @w;
  if (name($w[0]) =~ $WRAPPER) {
    shift @w while @w && name($w[0]) !~ /$SEARCH|$RUNNER|^(ba|z|da)?sh$/;
    return unless @w;
  }
  my $cmd = name(shift @w);

  if ($cmd =~ /^(ba|z|da)?sh$/) {
    for my $i (0 .. $#w - 1) {
      return scan($w[$i + 1], $in_broad) if $w[$i] =~ /^-[a-z]*c$/;
    }
    return;
  }
  if ($cmd =~ $RUNNER) {
    for my $i (0 .. $#w - 1) {
      deny("$cmd -r") if $cmd eq 'vitest' && $w[$i] eq '-r' && broad($w[$i + 1]);
    }
    deny($cmd) if $in_broad;
    return;
  }
  return unless $cmd =~ $SEARCH;

  my $line = join ' ', @w;
  my @paths;
  if ($cmd eq 'find') {
    return if $line =~ /(?:^| )-maxdepth [0-2](?: |$)/;
    shift @w while @w && $w[0] =~ /^(-[HLPEXxsdf]+|--)$/;
    while (@w && $w[0] !~ /^[-(!]/) { push @paths, shift @w }
  } else {
    return if $cmd eq 'grep' && $line !~ /(?:^| )(?:-[a-zA-Z]*[rR]|--(?:dereference-)?recursive|(?:-d ?|--directories[= ])recurse)/;
    return if $cmd eq 'ls' && $line !~ /(?:^| )(?:-[a-zA-Z0-9]*R|--recursive)/;
    return if $cmd =~ /^(rg|fd)$/ && $line =~ /(?:^| )(?:-d ?|--max-depth[= ])[0-2](?: |$)/;
    return if $cmd eq 'tree' && $line =~ /(?:^| )-L ?[0-2](?: |$)/;

    my $needs_pattern = $cmd =~ /^(grep|rg|fd)$/;
    $needs_pattern = 0 if $cmd eq 'rg' && $line =~ /(?:^| )--files(?: |$)/;
    my $opts_done = 0;
    while (@w) {
      my $arg = shift @w;
      if (!$opts_done && $arg =~ /^-./) {
        $opts_done = 1 if $arg eq '--';
        $needs_pattern = 0 if $cmd =~ /^(grep|rg)$/ && $arg =~ /^(-[a-zA-Z]*[ef]$|--(regexp|file)\b)/;
        shift @w if $VALUE_OPTS{$cmd} && $arg =~ $VALUE_OPTS{$cmd};
      } elsif ($needs_pattern) {
        $needs_pattern = 0;
      } else {
        push @paths, $arg;
      }
    }
  }

  for (@paths) { deny("$cmd $_") if broad($_) || ($in_broad && m{^(\.{1,2}/?|\*)$}) }
  # Without a path these search the current folder, except in a pipe, where they read stdin.
  deny($cmd) if $in_broad && !@paths && !($piped && $cmd =~ /^(grep|rg)$/);
}

# Splits shell text into simple commands and checks each one. Follows `cd`, so that
# `cd / && grep -r x .` is caught.
sub scan {
  my ($text, $in_broad) = @_;
  my (@words, @quoted, @outer);
  my $piped = 0;
  my $flush = sub {
    if (@words) {
      my ($w, $q) = ([@words], [@quoted]);
      (@words, @quoted) = ();
      check($w, $q, $in_broad, $piped);
      shift @$w while @$w && $w->[0] =~ $KEYWORD;
      if (@$w && $w->[0] =~ /^(cd|pushd)$/) {
        my ($dir) = grep { !/^-/ } @$w[1 .. $#$w];
        $in_broad = broad($dir // '~') unless defined $dir && $dir =~ m{^\.?/?$} && $dir ne '/';
      }
    }
  };

  for ($text) {
    pos($_) = 0;
    while (pos($_) < length) {
      next if /\G(?:[ \t\r]|\\\n)+/gc;
      next if /\G#[^\n]*/gc;
      next if /\G(?:\d*|&)(?:>>?|<(?!\())[&|]?[ \t]*(?:"[^"]*"|\x27[^\x27]*\x27|[^\s;&|()<>]+)/gc;
      if (/\G(\$\(|[<>]?\(|\)|`|\|\||\|&?|&&?|;+|\n|[<>])/gc) {
        my $op = $1;
        $flush->();
        push @outer, $in_broad if $op =~ /\($/;
        $in_broad = pop @outer if $op eq ')' && @outer;
        $piped = $op =~ /^\|&?$/;
        next;
      }
      my ($word, $q) = ('', 0);
      while (1) {
        if (/\G"((?:\\.|[^"\\])*)"/gcs) {
          my $s = $1;
          $q = 1;
          # Substitutions inside double quotes still run.
          while ($s =~ /\$(\((?:[^()]|(?1))*\))/g) { scan(substr($1, 1, -1), $in_broad) }
          $s =~ s/\\(["\\\$`])/$1/g;
          $word .= $s;
        }
        elsif (/\G\x27([^\x27]*)\x27/gc) { $word .= $1; $q = 1 }
        elsif (/\G\\(.)/gcs) { $word .= $1 }
        elsif (/\G(\$(?!\()|[^\s;&|()<>"\x27\\`\$]+)/gc) { $word .= $1 }
        else { last }
      }
      # An unmatched quote or trailing backslash: step over it.
      if ($word eq '' && !$q) { /\G./gcs; next }
      push @words, $word;
      push @quoted, $q;
    }
  }
  $flush->();
}

local $/;
scan(<STDIN> // '', 0);
PERL

FOUND=$(read_command | perl -e "$SCAN")
STATUS=$?
[ "$STATUS" -eq 0 ] && exit 0

if [ "$STATUS" -eq 2 ]; then
  echo "Blocked: '$FOUND' would read the whole disk or home folder. Use the narrowest folder that could hold the answer (the project, ~/.claude, one app's folder), or list one level with 'ls' or 'find <dir> -maxdepth 1'. To try out a scratch test, run it with plain 'node' or put it in the project's tmp/ folder. If a full scan is really needed, ask the user to run it." >&2
else
  echo "Blocked: block-root-scans.sh couldn't check this command (perl exited with $STATUS)." >&2
fi
exit 2
