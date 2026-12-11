#!/bin/bash
# Sets up a new Mac from this repo. Run it in Terminal after the steps in
# docs/new-mac.md, sections 1 and 2:
#
#   curl -fsSL https://raw.githubusercontent.com/ciampo/dotfiles/main/bootstrap.sh | bash
#
# Safe to run again: every step checks what is already done.
#
# Everything runs inside main(), so bash reads the whole script before it starts.
# Otherwise a program that reads its input (Homebrew runs some during installs)
# swallows the rest of the script from the curl pipe and the script stops early.
set -euo pipefail

main() {

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
wait_for_enter() { read -r -p "$1 Press Enter to continue. " _ </dev/tty; }

[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "This script is for Apple silicon Macs."; exit 1; }

# ------------------------------------------------------------------ 1. Command Line Tools
if ! xcode-select -p >/dev/null 2>&1; then
  say "Installing the Command Line Tools"
  xcode-select --install || true
  wait_for_enter "Finish the Command Line Tools installer."
fi

# ------------------------------------------------------------------ 2. Homebrew
if [[ ! -x /opt/homebrew/bin/brew ]]; then
  say "Installing Homebrew (it asks for your Mac password)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

# ------------------------------------------------------------------ 3. 1Password and chezmoi
say "Installing 1Password, the 1Password CLI and chezmoi"
if [[ -d /Applications/1Password.app ]]; then
  brew list --cask 1password >/dev/null 2>&1 || brew install --cask --adopt 1password
else
  brew install --cask 1password
fi
brew install --cask 1password-cli
brew install chezmoi

say "1Password"
cat <<'EOF'
Before continuing, in the 1Password app (see docs/new-mac.md, section 2):
  - You are signed in.
  - Settings → Developer: "Use the SSH agent" and "Integrate with 1Password CLI" are on.
  - The SSH key item "GitHub" (RSA 4096, Private vault) exists and its public key
    is on GitHub as an authentication key and a signing key.
  - The Secure Note "dotfiles" (Private vault) exists (docs/1password-note.md).
EOF
wait_for_enter "When all of this is done,"
until op read "op://Private/dotfiles/notesPlain" >/dev/null 2>&1; do
  wait_for_enter "The 1Password CLI cannot read the \"dotfiles\" note yet (approve the Touch ID prompt, check the note name)."
done
until chezmoi execute-template '{{ if not (get (output "op" "read" "op://Private/dotfiles/notesPlain" | fromToml) "email") }}{{ fail "no email" }}{{ end }}' >/dev/null 2>&1; do
  wait_for_enter "The \"dotfiles\" note is not valid TOML or has no email (see docs/1password-note.md). Fix it,"
done

# ------------------------------------------------------------------ 4. Computer name
default_name="marco-mbp14-$(date +%Y)"
read -r -p "Computer name [$default_name]: " computer_name </dev/tty
computer_name=${computer_name:-$default_name}
for key in ComputerName HostName LocalHostName; do
  if [[ "$(scutil --get "$key" 2>/dev/null)" != "$computer_name" ]]; then
    say "Setting $key to $computer_name (asks for your Mac password)"
    sudo scutil --set "$key" "$computer_name"
  fi
done

# ------------------------------------------------------------------ 5. Hosts file
# wp-calypso docs/install.md. Docker Desktop adds its own entries later.
if ! grep -q 'calypso\.localhost' /etc/hosts; then
  say "Adding calypso.localhost to /etc/hosts (asks for your Mac password)"
  printf '\n# wp-calypso docs/install.md\n127.0.0.1 calypso.localhost\n' | sudo tee -a /etc/hosts >/dev/null
fi

# Touch ID for sudo. sudo_local survives macOS updates; the template ships with
# the pam_tid line commented out.
if ! grep -qs '^auth.*pam_tid\.so' /etc/pam.d/sudo_local; then
  say "Turning on Touch ID for sudo (asks for your Mac password)"
  sed 's/^#auth/auth/' /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local >/dev/null
fi

# ------------------------------------------------------------------ 6. Dotfiles, apps, runtimes, repos
say "Applying the dotfiles (this installs every app: it takes a while)"
chezmoi init --apply ciampo

# The dotfiles clone: pull over HTTPS (no prompt), push over SSH (1Password),
# commit as the GitHub noreply address, and scan commits with gitleaks.
src="$(chezmoi source-path)"
git -C "$src" remote set-url --push origin git@github.com:ciampo/dotfiles.git
git -C "$src" config user.email 1083581+ciampo@users.noreply.github.com
git -C "$src" config core.hooksPath .githooks

# ------------------------------------------------------------------ 7. GitHub CLI
if ! gh auth status >/dev/null 2>&1; then
  say "Signing in to the GitHub CLI"
  gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key </dev/tty
fi
gh alias set co 'pr checkout' --clobber >/dev/null

say "Done"
cat <<'EOF'
Next: the manual steps in docs/new-mac.md, section 4
  https://github.com/ciampo/dotfiles/blob/main/docs/new-mac.md
Open a new terminal window to load the new shell setup.
EOF
}

main "$@"
