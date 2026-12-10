#!/bin/bash
# Dock apps. Runs once per Mac, so later changes you make by hand are kept.
# chezmoi runs a run_once script again when its contents change, so a marker
# file also guards it. To set the Dock again: delete the marker, run chezmoi apply.
set -euo pipefail

marker="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/dock-done"
if [[ -e "$marker" ]]; then
  echo "Dock: already set up ($marker); skipped."
  exit 0
fi

eval "$(/opt/homebrew/bin/brew shellenv)"

apps=(
  "/Applications/Google Chrome.app"
  "/Applications/cmux.app"
  "/Applications/Linear.app"
  "/Applications/Sublime Merge.app"
  "/Applications/Slack.app"
  "/Applications/Spotify.app"
  "/Applications/Zen.app"
  "/Applications/WhatsApp.app"
)

dockutil --remove all --no-restart
for app in "${apps[@]}"; do
  if [[ -d "$app" ]]; then
    dockutil --add "$app" --no-restart
  else
    echo "Dock: skipped missing $app"
  fi
done
killall Dock
mkdir -p "$(dirname "$marker")" && touch "$marker"
