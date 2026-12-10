#!/bin/bash
# Moves AI agent memory and T3 Code settings between Macs through a backup folder
# (for example in Google Drive). They are private notes, so they never go in the
# dotfiles repo.
#
#   ai-config.sh backup  <folder>   # old Mac
#   ai-config.sh restore <folder>   # new Mac, after the bootstrap
#
# Copies Claude Code memory (~/.claude/projects/*/memory), Codex memories
# (~/.codex/memories, memories_v2, memories_v2_1.sqlite), and T3 Code settings,
# keybindings and themes. Claude memory folders are named after project paths,
# so they apply only where the paths are the same on both Macs.
set -euo pipefail

[[ $# -eq 2 && ( $1 == backup || $1 == restore ) ]] || {
  echo "Usage: $(basename "$0") backup|restore <folder>" >&2
  exit 2
}
action=$1 dir=$2

read -r -p "Quit Claude Code, Codex, ChatGPT and T3 Code first. Press Enter to continue. " _ </dev/tty

if [[ $action == backup ]]; then
  mkdir -p "$dir/claude-projects" "$dir/codex" "$dir/t3"
  rsync -a --prune-empty-dirs --include='*/' --include='*/memory/**' --exclude='*' \
    "$HOME/.claude/projects/" "$dir/claude-projects/"
  for d in memories memories_v2; do
    [[ -d "$HOME/.codex/$d" ]] && rsync -a "$HOME/.codex/$d" "$dir/codex/"
  done
  db="$HOME/.codex/memories_v2_1.sqlite"
  [[ -f "$db" ]] && sqlite3 "$db" ".backup '$dir/codex/memories_v2_1.sqlite'"
  for f in settings.json client-settings.json keybindings.json themes; do
    [[ -e "$HOME/.t3/userdata/$f" ]] && rsync -a "$HOME/.t3/userdata/$f" "$dir/t3/"
  done
  if command -v gitleaks >/dev/null 2>&1; then
    gitleaks dir "$dir" --redact --no-banner || echo "Check the gitleaks findings above."
  fi
else
  [[ -d "$dir/claude-projects" ]] && mkdir -p "$HOME/.claude/projects" &&
    rsync -a "$dir/claude-projects/" "$HOME/.claude/projects/"
  [[ -d "$dir/codex" ]] && mkdir -p "$HOME/.codex" && rsync -a "$dir/codex/" "$HOME/.codex/"
  [[ -d "$dir/t3" ]] && mkdir -p "$HOME/.t3/userdata" && rsync -a "$dir/t3/" "$HOME/.t3/userdata/"
fi
echo "Done: $action $dir"
