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
#   ai-config/            Claude Code memory, Codex memories and automations,
#                         ~/.local/share/pr-follow-ups (read by T3 scheduled tasks), T3 Code settings
#   stream-deck/          Stream Deck profiles and plugins
#   history/              T3 Code threads (a database copy without sign-ins,
#                         scheduled tasks switched off), attachments, scratch
#                         folders, and the Claude Code and Codex sessions that
#                         the threads continue. Full conversation text: keep
#                         the backup folder private.
#   git/<repo>.bundle     local-only branches and stashes of repos under ~/Code
#   home/                 anything you put here is copied into ~ on restore,
#                         at the same path; existing files are never replaced
#
# The backup stops while T3 Code runs or a thread is not settled.
# Restore never overwrites newer data: Git branches that exist are skipped,
# home/ and history/ files use --ignore-existing, replaced Stream Deck folders
# are kept aside, and the T3 database is restored only if T3 Code has not been
# used on the new Mac.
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
db="$t3/statev2.sqlite"
tmp=""
trap '[[ -n $tmp ]] && rm -rf "$tmp"' EXIT

# Tables in the T3 database that hold sign-ins, pairing codes, linked machines
# or webhook data. The backup empties them in its copy.
t3_clear_tables=(auth_sessions auth_pairing_links auth_connect_devices peer_environment_links
  scheduled_task_webhook_deliveries scheduled_task_webhook_pending
  scheduled_task_webhook_relay_deliveries scheduled_task_webhook_replay_keys
  workflow_waits workflow_hooks)
# Tables whose names match the credential check below, checked by hand: no credentials.
t3_reviewed_tables=(scheduled_tasks provider_session_runtime projection_thread_sessions
  orchestration_v2_projection_provider_sessions
  orchestration_v2_projection_provider_session_bindings issue_tracker_accounts)

say() { printf '\n==> %s\n' "$*"; }

ai_apps_running() {
  pgrep -x claude >/dev/null || pgrep -x codex >/dev/null ||
    pgrep -f '/Applications/(ChatGPT|Codex|T3 Code)[^/]*\.app/Contents/MacOS/' >/dev/null
}

t3_running() { # the app, or anything else that has the database open
  pgrep -f '/T3 Code[^/]*\.app/Contents/MacOS/' >/dev/null ||
    [[ -e $db && -n $(lsof -t -- "$db" 2>/dev/null) ]]
}

t3_unsettled() { # prints threads that are not settled and runs not finished
  sqlite3 "$db" "
    SELECT '  not settled: ' || coalesce(title, thread_id) FROM orchestration_v2_projection_threads
      WHERE deleted_at IS NULL AND json_extract(payload_json, '\$.settledAt') IS NULL;
    SELECT DISTINCT '  still running: ' || coalesce(t.title, r.thread_id) FROM orchestration_v2_projection_runs r
      JOIN orchestration_v2_projection_threads t USING (thread_id)
      WHERE r.status IN ('preparing', 'queued', 'starting', 'running', 'waiting');"
}

t3_unknown_credential_tables() { # tables a newer T3 may have added; $1 = database
  local known=" ${t3_clear_tables[*]} ${t3_reviewed_tables[*]} " t
  sqlite3 "$1" "
    SELECT name FROM sqlite_master WHERE type = 'table' AND (
      name LIKE 'auth%' OR name LIKE '%token%' OR name LIKE '%secret%' OR
      name LIKE '%webhook%' OR name LIKE '%peer%' OR name LIKE '%account%' OR
      name LIKE '%credential%' OR name LIKE '%key%' OR name LIKE '%session%')
    UNION
    SELECT m.name FROM sqlite_master m, pragma_table_info(m.name) p
      WHERE m.type = 'table' AND (p.name LIKE '%token%' OR p.name LIKE '%secret%' OR
      p.name LIKE '%password%' OR p.name LIKE '%credential%' OR p.name LIKE '%api_key%');" |
    while IFS= read -r t; do [[ $known == *" $t "* ]] || echo "  $t"; done
}

check_t3_ready() { # the backup copies T3 Code's threads only from a quiet, settled state
  [[ -f $db ]] || return 0
  local out
  out=$(t3_unsettled) || { echo "Could not read the T3 Code database: $db" >&2; exit 1; }
  if [[ -n $out ]]; then
    printf 'Settle every T3 Code thread first, then quit T3 Code and back up again:\n%s\n' "$out" >&2
    exit 1
  fi
  if t3_running; then
    echo "Quit T3 Code (and any 't3 serve'), then back up again." >&2
    exit 1
  fi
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
  for d in memories memories_v2 automations; do
    [[ -d "$HOME/.codex/$d" ]] && rsync -a --delete "$HOME/.codex/$d" "$dir/ai-config/codex/"
  done
  # Files the T3 Code scheduled tasks read.
  [[ -d "$HOME/.local/share/pr-follow-ups" ]] &&
    rsync -a --delete "$HOME/.local/share/pr-follow-ups" "$dir/ai-config/"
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

backup_history() {
  [[ -f $db ]] || return 0
  say "T3 Code threads, and the Claude Code and Codex sessions they continue"
  local h=$dir/history snap t unknown
  mkdir -p "$h/t3" "$h/codex"
  tmp=$(mktemp -d)
  snap=$tmp/snapshot.sqlite
  sqlite3 "$db" ".backup '$snap'"
  unknown=$(t3_unknown_credential_tables "$snap")
  if [[ -n $unknown ]]; then
    printf 'Stopped: T3 Code has tables that may hold credentials. Check them, then add each to\nt3_clear_tables or t3_reviewed_tables in this script:\n%s\n' "$unknown" >&2
    exit 1
  fi
  # Scheduled tasks are switched off in the copy; list the ones to switch on again.
  sqlite3 "$snap" "SELECT '- ' || title FROM scheduled_tasks WHERE enabled = 1" \
    >"$h/t3/scheduled-tasks-to-turn-on.txt"
  {
    for t in "${t3_clear_tables[@]}"; do
      [[ -n $(sqlite3 "$snap" "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = '$t'") ]] &&
        echo "DELETE FROM $t;"
    done
    echo "UPDATE scheduled_tasks SET enabled = 0, webhook_token = NULL, webhook_secret = NULL;"
  } | sqlite3 -bail "$snap"
  # VACUUM INTO writes a fresh file, without the pages that held the deleted rows.
  rm -f "$h/t3/statev2.sqlite.partial"
  sqlite3 "$snap" "VACUUM INTO '$tmp/clean.sqlite'"
  sqlite3 "$tmp/clean.sqlite" "PRAGMA journal_mode = WAL" >/dev/null # as T3 Code keeps it
  cp "$tmp/clean.sqlite" "$h/t3/statev2.sqlite.partial"
  mv "$h/t3/statev2.sqlite.partial" "$h/t3/statev2.sqlite"
  echo "T3 Code database: $(sqlite3 "$snap" "SELECT count(*) FROM orchestration_v2_projection_threads WHERE deleted_at IS NULL") threads, sign-ins removed"

  for t in attachments browser-artifacts; do
    [[ -d $t3/$t ]] && rsync -a --delete "$t3/$t" "$h/t3/"
  done
  [[ -d $HOME/.t3/scratch ]] && rsync -a --delete "$HOME/.t3/scratch" "$h/t3/"
  [[ -d $HOME/.claude/projects ]] &&
    rsync -a --delete --exclude='*/memory/' "$HOME/.claude/projects/" "$h/claude-projects/"
  [[ -d $HOME/.codex/sessions ]] && rsync -a --delete "$HOME/.codex/sessions" "$h/codex/"
  # Codex archives old sessions; copy only the archived ones that T3 threads use.
  if [[ -d $HOME/.codex/archived_sessions ]]; then
    sqlite3 "$snap" "
      SELECT json_extract(payload_json, '\$.nativeThreadRef.nativeId')
        FROM orchestration_v2_projection_provider_threads
        WHERE driver = 'codex' AND json_extract(payload_json, '\$.nativeThreadRef.nativeId') IS NOT NULL" \
      >"$tmp/codex-ids.txt"
    : >"$tmp/archived.txt"
    # Guard: grep -f with an empty pattern file matches every file name.
    if [[ -s $tmp/codex-ids.txt ]]; then
      (cd "$HOME/.codex/archived_sessions" && ls | grep -F -f "$tmp/codex-ids.txt" || true) >"$tmp/archived.txt"
    fi
    mkdir -p "$h/codex/archived_sessions"
    rsync -a --files-from="$tmp/archived.txt" "$HOME/.codex/archived_sessions/" "$h/codex/archived_sessions/"
    echo "Codex archived sessions used by T3 threads: $(wc -l <"$tmp/archived.txt" | tr -d ' ')"
  fi
  rm -rf "$tmp"
  tmp=""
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
  [[ -d $s/pr-follow-ups ]] && mkdir -p "$HOME/.local/share" && rsync -a "$s/pr-follow-ups" "$HOME/.local/share/"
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

restore_history() {
  local h=$dir/history marker=$t3/restored-from-backup
  [[ -f $h/t3/statev2.sqlite ]] || return 0
  say "T3 Code threads, and the Claude Code and Codex sessions they continue"
  if t3_running; then
    echo "Skipped: quit T3 Code, then run: $0 restore \"$dir\""
    return 0
  fi
  mkdir -p "$t3"
  # Replace only a database this script restored that T3 Code has not opened since.
  if [[ -e $db && ! (-e $marker && ! $db -nt $marker && ! -e $db-wal) ]]; then
    echo "Skipped the T3 Code database: T3 Code has been used on this Mac."
    echo "To replace its threads with the backup: quit T3 Code, move $db* away, and run the restore again."
  else
    rm -f "$db" "$db-wal" "$db-shm"
    cp "$h/t3/statev2.sqlite" "$db"
    touch "$marker"
    echo "Restored the T3 Code threads."
  fi
  local d
  for d in attachments browser-artifacts; do
    [[ -d $h/t3/$d ]] && rsync -a --ignore-existing "$h/t3/$d" "$t3/"
  done
  [[ -d $h/t3/scratch ]] && mkdir -p "$HOME/.t3" && rsync -a --ignore-existing "$h/t3/scratch" "$HOME/.t3/"
  [[ -d $h/claude-projects ]] && mkdir -p "$HOME/.claude/projects" &&
    rsync -a --ignore-existing "$h/claude-projects/" "$HOME/.claude/projects/"
  for d in sessions archived_sessions; do
    [[ -d $h/codex/$d ]] && mkdir -p "$HOME/.codex" && rsync -a --ignore-existing "$h/codex/$d" "$HOME/.codex/"
  done
  if [[ -s $h/t3/scheduled-tasks-to-turn-on.txt ]]; then
    echo "T3 Code scheduled tasks are off. After you sign in to T3 Code, turn these on again:"
    cat "$h/t3/scheduled-tasks-to-turn-on.txt"
  fi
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
  # .fcpcache: iMovie's cache link (.fcpcache -> .), which Google Drive serves as
  # an empty link; iMovie recreates it. Exit 23/24: some files were not copied;
  # rsync names them above, and a failed personal file must not stop the bootstrap.
  local rc=0
  rsync -a --ignore-existing --exclude .DS_Store --exclude .fcpcache "$dir/home/" "$HOME/" || rc=$?
  if ((rc == 23 || rc == 24)); then
    echo "Some files in home/ were not copied (see the errors above). Copy them by hand from: $dir/home"
  elif ((rc != 0)); then
    return "$rc"
  fi
}

if [[ $action == backup ]]; then
  check_t3_ready
  backup_ai
  backup_stream_deck
  backup_history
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
    echo "history/ is not scanned: it holds full conversation text. Keep the backup folder private."
  fi
else
  restore_ai
  restore_history
  restore_stream_deck
  restore_git
  restore_home
fi
say "Done: $action $dir"
