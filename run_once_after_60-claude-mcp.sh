#!/bin/bash
# MCP servers for Claude Code, in user scope (~/.claude.json). Runs once per Mac;
# servers that already exist are skipped. Work-only servers are not listed here
# (see docs/new-mac.md, "AI tools").
set -euo pipefail

eval "$(/opt/homebrew/bin/brew shellenv)"
if ! command -v claude >/dev/null 2>&1; then
  echo "Claude Code not installed; MCP servers skipped."
  exit 0
fi

add() {
  local name=$1
  shift
  if claude mcp get "$name" >/dev/null 2>&1; then
    echo "Claude MCP: $name already set up"
  else
    claude mcp add --scope user "$name" -- "$@"
  fi
}

add wordpress-design-system npx -y --ignore-scripts --min-release-age=2 @wordpress/design-system-mcp@latest
