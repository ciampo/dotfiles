#!/bin/bash
# Installs the shared AI agent instructions for Claude, Codex and Antigravity.
# Runs once per Mac. To refresh later: cd ~/Code/ai-instructions && ./setup.sh update --agent '*'
set -euo pipefail

eval "$(/opt/homebrew/bin/brew shellenv)"
repo="$HOME/Code/ai-instructions"
if [[ ! -x "$repo/setup.sh" ]]; then
  echo "ai-instructions not cloned; skipped."
  exit 0
fi

cd "$repo"
mise exec node@lts -- ./setup.sh --agent claude --agent codex --agent antigravity --yes
