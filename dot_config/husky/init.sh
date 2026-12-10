# Husky 9 runs this file before every Git hook. GUI Git apps such as Tower and
# Sublime Merge start hooks without your shell's PATH, so hooks that call npm
# fail there. Add Homebrew and mise's shims; the shims choose the Node version
# from the repo's .nvmrc. Husky 4 to 8 read ~/.huskyrc, which sources this file.
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate bash --shims)"
fi
