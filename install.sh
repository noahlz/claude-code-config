#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"

if [ "$(whoami)" != "noahlz" ]; then
  echo ""
  echo "  ERROR: This install script is for noahlz only."
  echo ""
  echo "  This is a personal configuration repo. Do not run it as-is."
  echo "  Fork the repo, customize it for your setup, then update this"
  echo "  username check before running."
  echo ""
  echo "  See README.md for instructions."
  echo ""
  exit 1
fi

cleanup_stale_links() {
  local dir="$1"
  local dir_name="$2"

  if [ ! -d "$dir" ]; then
    return
  fi

  while IFS= read -r -d '' link; do
    if [ -L "$link" ] && ! [ -e "$link" ]; then
      echo "  clean   $(basename "$link") (stale symlink)"
      rm "$link"
    fi
  done < <(find "$dir" -maxdepth 1 -type l -print0 2>/dev/null)
}

link() {
  local src="$REPO_DIR/$1"
  local dst="$CLAUDE_DIR/${2:-$1}"
  local dst_dir
  dst_dir="$(dirname "$dst")"

  mkdir -p "$dst_dir"

  if [ -L "$dst" ]; then
    if [ "$(readlink "$dst")" = "$src" ]; then
      echo "  skip    ${2:-$1} (already linked)"
    else
      echo "  relink  ${2:-$1} (was pointing elsewhere)"
      ln -sf "$src" "$dst"
    fi
  elif [ -e "$dst" ]; then
    echo "  backup  ${2:-$1} -> ${2:-$1}.bak"
    mv "$dst" "$dst.bak"
    ln -s "$src" "$dst"
  else
    echo "  link    $1 -> ${2:-$1}"
    ln -s "$src" "$dst"
  fi
}

echo "Installing claude-code-config to $CLAUDE_DIR"
echo ""

cleanup_stale_links "$CLAUDE_DIR/rules" "rules"
cleanup_stale_links "$CLAUDE_DIR/references" "references"
cleanup_stale_links "$CLAUDE_DIR/agents" "agents"
cleanup_stale_links "$CLAUDE_DIR/hooks" "hooks"
cleanup_stale_links "$CLAUDE_DIR/output-styles" "output-styles"
cleanup_stale_links "$CLAUDE_DIR/skills" "skills"

link CLAUDE-user.md CLAUDE.md

for f in "$REPO_DIR"/hooks/*.sh; do
  link "hooks/$(basename "$f")"
done

for f in "$REPO_DIR"/rules/*.md; do
  link "rules/$(basename "$f")"
done

for f in "$REPO_DIR"/references/*.md; do
  link "references/$(basename "$f")"
done

for f in "$REPO_DIR"/output-styles/*.md; do
  link "output-styles/$(basename "$f")"
done

for f in "$REPO_DIR"/agents/*.md; do
  link "agents/$(basename "$f")"
done

for skill_dir in "$REPO_DIR"/skills/*/; do
  skill_name="$(basename "$skill_dir")"
  link "skills/$skill_name"
done

node "$REPO_DIR/install-settings.js"

# Optional dependency check: terminal-notifier improves permission-prompt notifications
# (custom app identity, reliable sound, grouped alerts). The hook still works without it
# via osascript + afplay fallback.
if ! command -v terminal-notifier &>/dev/null; then
  echo ""
  if command -v brew &>/dev/null; then
    echo "  ℹ Optional: brew install terminal-notifier"
    echo "    Enables Claude icon + grouped permission notifications."
  else
    echo "  ℹ Optional: install terminal-notifier for improved permission notifications."
    echo "    (Homebrew not detected; see README for details.)"
  fi
fi

echo ""
echo "Done."
