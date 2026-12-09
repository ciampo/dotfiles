#!/bin/bash
# Dock apps. Runs once per Mac, so later changes you make by hand are kept.
set -euo pipefail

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
