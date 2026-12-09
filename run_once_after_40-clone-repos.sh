#!/bin/bash
# Clones the repos used every day. Runs once per Mac; existing folders are skipped.
# Needs GitHub SSH (1Password agent): each clone may ask for Touch ID.
set -euo pipefail

clone() {
  local url=$1 dir=$2
  shift 2
  if [[ -d "$dir/.git" ]]; then
    echo "Skip $dir (already cloned)"
    return
  fi
  mkdir -p "$(dirname "$dir")"
  echo "Cloning $url into $dir"
  git clone "$@" "$url" "$dir"
}

# Partial clones (--filter=blob:none): full history, file contents on demand.
clone git@github.com:WordPress/gutenberg.git "$HOME/Code/a8c/gutenberg" --filter=blob:none
clone git@github.com:WordPress/wordpress-develop.git "$HOME/Code/a8c/wordpress-develop" --filter=blob:none
if ! git -C "$HOME/Code/a8c/wordpress-develop" remote get-url fork >/dev/null 2>&1; then
  git -C "$HOME/Code/a8c/wordpress-develop" remote add fork git@github.com:ciampo/wordpress-develop.git
fi

clone git@github.com:ciampo/ai-instructions.git "$HOME/Code/ai-instructions"
