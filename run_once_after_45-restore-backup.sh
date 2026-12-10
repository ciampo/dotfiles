#!/bin/bash
# Restores the migration backup folder (AI memory, Stream Deck, local-only Git
# work, home/ files) if a cloud drive has one: the folder that contains
# dotfiles-restore.txt, written by migration-backup.sh backup.
# Runs once per Mac, after the repo clones. To run it again by hand:
#   ~/Code/scripts/migration-backup.sh restore "<folder>"
set -euo pipefail
shopt -s nullglob

markers=("$HOME"/Library/CloudStorage/*/*/dotfiles-restore.txt "$HOME"/Library/CloudStorage/*/*/*/dotfiles-restore.txt)
case ${#markers[@]} in
  0)
    echo "No migration backup found in ~/Library/CloudStorage (is Google Drive signed in?)."
    echo "To restore later: ~/Code/scripts/migration-backup.sh restore \"<folder>\""
    ;;
  1)
    "$HOME/Code/scripts/migration-backup.sh" restore "$(dirname "${markers[0]}")"
    ;;
  *)
    echo "More than one migration backup found; restore the one you want by hand:"
    printf '  ~/Code/scripts/migration-backup.sh restore "%s"\n' "${markers[@]%/dotfiles-restore.txt}"
    ;;
esac
