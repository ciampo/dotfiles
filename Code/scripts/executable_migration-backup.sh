#!/bin/bash
# Moves what the dotfiles cannot rebuild from one Mac to the next, through a
# private backup folder (for example in Google Drive). Nothing here goes in the
# dotfiles repo.
#
#   migration-backup.sh backup  <folder>   # old Mac
#   migration-backup.sh restore <folder>   # new Mac (the bootstrap does this)
#
# Folder layout:
#   dotfiles-restore.txt  marker: the bootstrap restores the folder that has it
#   ai-config/            Claude Code memory, Codex memories, T3 Code settings
#   stream-deck/          Stream Deck profiles and plugins
#   git/<repo>.bundle     local-only branches and stashes of repos under ~/Code
#   home/                 anything you put here is copied into ~ on restore,
#                         at the same path; existing files are never replaced
#
# Restore never overwrites newer data: Git branches that exist are skipped,
# home/ uses --ignore-existing, replaced Stream Deck folders are kept aside.
set -euo pipefail

[[ $# -eq 2 && ( $1 == backup || $1 == restore ) ]] || {
  echo "Usage: $(basename "$0") backup|restore <folder>" >&2
  exit 2
}
action=$1 dir=$2
[[ $action == backup ]] && mkdir -p -- "$dir"
# Git runs inside each repo, so the folder path must be absolute.
dir=$(cd -- "$dir" && pwd) || { echo "No such folder: $2" >&2; exit 2; }

sd="$HOME/Library/Application Support/com.elgato.StreamDeck"
t3="$HOME/.t3/userdata"
t3_files=(settings.json client-settings.json keybindings.json themes)

say() { printf '\n==> %s\n' "$*"; }

ai_apps_running() {
  pgrep -x claude >/dev/null || pgrep -x codex >/dev/null ||
    pgrep -f '/Applications/(ChatGPT|Codex|T3 Code)[^/]*\.app/Contents/MacOS/' >/dev/null
}

repos() { # Git repos under ~/Code, two levels deep
  local g
  for g in "$HOME"/Code/*/.git "$HOME"/Code/*/*/.git; do
    [[ -d $g ]] && printf '%s\n' "${g%/.git}"
  done
}

# ------------------------------------------------------------------ backup
backup_ai() {
  say "AI memory and T3 Code settings"
  ai_apps_running && echo "Note: AI apps are running; files written during the copy may be incomplete."
  mkdir -p "$dir/ai-config/claude-projects" "$dir/ai-config/codex" "$dir/ai-config/t3"
  [[ -d "$HOME/.claude/projects" ]] &&
    rsync -a --delete --prune-empty-dirs --include='*/' --include='*/memory/**' --exclude='*' \
      "$HOME/.claude/projects/" "$dir/ai-config/claude-projects/"
  local d f
  for d in memories memories_v2; do
    [[ -d "$HOME/.codex/$d" ]] && rsync -a --delete "$HOME/.codex/$d" "$dir/ai-config/codex/"
  done
  [[ -f "$HOME/.codex/memories_v2_1.sqlite" ]] &&
    sqlite3 "$HOME/.codex/memories_v2_1.sqlite" ".backup '$dir/ai-config/codex/memories_v2_1.sqlite'"
  for f in "${t3_files[@]}"; do
    [[ -e "$t3/$f" ]] && rsync -a --delete "$t3/$f" "$dir/ai-config/t3/"
  done
  return 0
}

backup_stream_deck() {
  [[ -d "$sd/ProfilesV3" ]] || return 0
  say "Stream Deck profiles and plugins"
  mkdir -p "$dir/stream-deck"
  rsync -a --delete "$sd/ProfilesV3" "$sd/Plugins" "$dir/stream-deck/"
  ls "$sd/Plugins" >"$dir/stream-deck/plugins.txt"
}

backup_git() {
  say "Local-only Git work (unpushed branches, stashes)"
  mkdir -p "$dir/git"
  local r name refs sha b i wt
  while IFS= read -r r; do
    name=$(basename "$r") refs=() i=0
    while IFS= read -r sha; do
      git -C "$r" update-ref "refs/migration-backup/stash-$i" "$sha"
      refs+=("refs/migration-backup/stash-$i")
      i=$((i + 1))
    done < <(git -C "$r" stash list --format=%H)
    while IFS= read -r b; do
      [[ -n $(git -C "$r" rev-list -n1 "refs/heads/$b" --not --remotes) ]] && refs+=("refs/heads/$b")
    done < <(git -C "$r" for-each-ref --format='%(refname:short)' refs/heads)
    rm -f "$dir/git/$name.bundle"
    if ((${#refs[@]})); then
      git -C "$r" bundle create -q "$dir/git/$name.bundle" "${refs[@]}" --not --remotes
      echo "$name: ${#refs[@]} refs (${i} stashes) -> git/$name.bundle"
    fi
    git -C "$r" for-each-ref --format='%(refname)' refs/migration-backup |
      while IFS= read -r b; do git -C "$r" update-ref -d "$b"; done
    # Uncommitted changes are not in the bundle: list them.
    while IFS= read -r wt; do
      [[ -d $wt && -n $(git -C "$wt" status --porcelain 2>/dev/null) ]] &&
        echo "  NOT BACKED UP: uncommitted changes in $wt (commit or stash them, then back up again)"
    done < <(git -C "$r" worktree list --porcelain | sed -n 's/^worktree //p')
  done < <(repos)
  return 0
}

# ------------------------------------------------------------------ restore
restore_ai() {
  [[ -d "$dir/ai-config" ]] || return 0
  say "AI memory and T3 Code settings"
  if ai_apps_running; then
    echo "Skipped: quit Claude Code, Codex, ChatGPT and T3 Code, then run: $0 restore \"$dir\""
    return 0
  fi
  local s=$dir/ai-config
  [[ -d $s/claude-projects ]] && mkdir -p "$HOME/.claude/projects" && rsync -a "$s/claude-projects/" "$HOME/.claude/projects/"
  [[ -d $s/codex ]] && mkdir -p "$HOME/.codex" && rsync -a "$s/codex/" "$HOME/.codex/"
  [[ -d $s/t3 ]] && mkdir -p "$t3" && rsync -a "$s/t3/" "$t3/"
  return 0
}

restore_stream_deck() {
  [[ -d "$dir/stream-deck/ProfilesV3" ]] || return 0
  say "Stream Deck profiles and plugins"
  local was_running="" stamp d
  if pgrep -f 'Elgato Stream Deck.app/Contents/MacOS/Stream Deck' >/dev/null; then
    was_running=1
    osascript -e 'quit app id "com.elgato.StreamDeck"' || true
    sleep 3
  fi
  stamp=$(date +%Y%m%d-%H%M%S)
  mkdir -p "$sd"
  for d in ProfilesV3 Plugins; do
    [[ -d "$dir/stream-deck/$d" ]] || continue
    [[ -d "$sd/$d" ]] && mv "$sd/$d" "$sd/$d.before-restore-$stamp"
    rsync -a "$dir/stream-deck/$d" "$sd/"
  done
  [[ -n $was_running ]] && open -b com.elgato.StreamDeck
  return 0
}

restore_git() {
  [[ -d "$dir/git" ]] || return 0
  say "Local-only Git work"
  local bundle name r ref b sha
  for bundle in "$dir"/git/*.bundle; do
    [[ -f $bundle ]] || continue
    name=$(basename "$bundle" .bundle) r=""
    while IFS= read -r cand; do [[ $(basename "$cand") == "$name" ]] && r=$cand && break; done < <(repos)
    if [[ -z $r ]]; then
      echo "$name: not cloned under ~/Code; skipped. Clone it, then run the restore again."
      continue
    fi
    git -C "$r" fetch -q "$bundle" \
      'refs/heads/*:refs/migration-restore/heads/*' \
      'refs/migration-backup/*:refs/migration-restore/stash/*'
    while IFS= read -r ref; do
      b=${ref#refs/migration-restore/heads/}
      if git -C "$r" show-ref --verify -q "refs/heads/$b"; then
        echo "$name: branch $b exists; kept as is"
      else
        git -C "$r" branch -q --no-track "$b" "$ref" && echo "$name: restored branch $b"
      fi
    done < <(git -C "$r" for-each-ref --format='%(refname)' refs/migration-restore/heads)
    # Oldest first, so the newest ends up as stash@{0}, as on the old Mac.
    while IFS= read -r ref; do
      sha=$(git -C "$r" rev-parse "$ref")
      if grep -qx "$sha" <<<"$(git -C "$r" stash list --format=%H)"; then
        echo "$name: stash $(git -C "$r" log -1 --format=%s "$sha") already present"
      else
        git -C "$r" stash store -m "$(git -C "$r" log -1 --format=%s "$sha")" "$sha" &&
          echo "$name: restored stash: $(git -C "$r" log -1 --format=%s "$sha")"
      fi
    done < <(git -C "$r" for-each-ref --format='%(refname)' refs/migration-restore/stash | sort -t- -k3 -nr)
    git -C "$r" for-each-ref --format='%(refname)' refs/migration-restore |
      while IFS= read -r ref; do git -C "$r" update-ref -d "$ref"; done
  done
  return 0
}

restore_home() {
  [[ -d "$dir/home" ]] || return 0
  say "Files from home/ (existing files are kept)"
  rsync -a --ignore-existing --exclude .DS_Store "$dir/home/" "$HOME/"
}

if [[ $action == backup ]]; then
  mkdir -p "$dir"
  backup_ai
  backup_stream_deck
  backup_git
  cat >"$dir/dotfiles-restore.txt" <<TXT
The dotfiles bootstrap restores this folder on a new Mac (migration-backup.sh).
Last backup: $(date '+%Y-%m-%d %H:%M') from $(scutil --get ComputerName 2>/dev/null || hostname).
TXT
  if command -v gitleaks >/dev/null 2>&1; then
    say "Secret scan of what this script copied (not home/ or plugin code)"
    for d in "$dir/ai-config" "$dir/stream-deck/ProfilesV3"; do
      [[ -d $d ]] || continue
      gitleaks dir "$d" --redact --no-banner 2>&1 | grep -E "Finding|File:|leaks found|no leaks" || true
    done
    echo "T3 keybinding entries (\"key\": \"mod+...\") are false positives."
  fi
else
  restore_ai
  restore_stream_deck
  restore_git
  restore_home
fi
say "Done: $action $dir"
