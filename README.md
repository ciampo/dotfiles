# dotfiles

My Mac setup: [chezmoi](https://www.chezmoi.io/) dotfiles, one Brewfile, and
[mise](https://mise.jdx.dev/) for runtimes. Secrets and private values stay in
1Password; this repo holds no secrets.

## New Mac

Follow [docs/new-mac.md](docs/new-mac.md). The short version: finish Setup
Assistant, set up 1Password (SSH agent, CLI, the `GitHub` SSH key and the
[`dotfiles` note](docs/1password-note.md)), then run:

```sh
curl -fsSL https://raw.githubusercontent.com/ciampo/dotfiles/main/bootstrap.sh | bash
```

## What is here

| Path | Becomes | Notes |
| --- | --- | --- |
| `Brewfile` | — | Apps, CLI tools, fonts, App Store apps. On-demand apps are commented out. |
| `dot_zshrc`, `dot_zprofile`, `dot_zsh_plugins.txt` | `~/.zshrc`, `~/.zprofile`, `~/.zsh_plugins.txt` | zsh with antidote (oh-my-zsh git, dotenv and command-not-found plugins, autosuggestions, syntax highlighting), starship, fzf, mise. |
| `dot_gitconfig.tmpl` | `~/.gitconfig` | Commit signing with the 1Password SSH key; email and work settings from the 1Password note. |
| `private_dot_ssh/` | `~/.ssh/config`, `~/.ssh/known_hosts_github` | GitHub via the 1Password agent, ML-KEM hybrid key exchange, pinned RSA host key. Machine-specific entries go in `~/.ssh/config.local`. |
| `dot_config/mise/config.toml` | `~/.config/mise/config.toml` | Node LTS, Python, pnpm, Yarn; reads `.nvmrc` and `.python-version`, not `package.json` `devEngines`. |
| `dot_config/husky/init.sh`, `dot_huskyrc` | `~/.config/husky/init.sh`, `~/.huskyrc` | Git hook PATH for GUI Git apps (Tower, Sublime Merge): adds Homebrew and mise's shims, so hooks use the repo's Node version. Husky 9 reads `init.sh`; Husky 4–8 (Gutenberg, Calypso, WooPayments) read only `~/.huskyrc`, a one-line loader for `init.sh`. Husky 9 repos print a deprecation warning while `~/.huskyrc` exists; it is harmless. |
| `dot_config/starship.toml` | `~/.config/starship.toml` | Prompt, plain-text symbols. |
| `dot_config/zed/private_settings.json` | `~/.config/zed/settings.json` | Zed (mode 600, as Zed writes it). |
| `dot_config/gutenberg/vscode-settings.json` | `~/.config/gutenberg/vscode-settings.json` | Copied into Gutenberg checkouts by `gut-restore`. |
| `yt-dlp.conf` | `~/yt-dlp.conf` | Reads cookies from Chrome. |
| `private_dot_codex/create_private_config.toml` | `~/.codex/config.toml` | Starter Codex settings and MCP servers. Written only if the file does not exist; Codex owns it afterwards. |
| `Code/scripts/` | `~/Code/scripts/` | `flush-dns-script.sh` (alias `flushdns`), `focus-start-work.sh`, `focus-stop-work.sh` (Stream Deck buttons), `migration-backup.sh` (moves AI memory, T3 Code settings and threads (without sign-ins), Claude Code and Codex sessions, Stream Deck settings, local-only Git work and personal files through a private backup folder). |
| `private_Library/private_LaunchAgents/local.t3-keep-awake.plist` | `~/Library/LaunchAgents/local.t3-keep-awake.plist` | Keeps the Mac awake while T3 Code is open and the Mac is on power, so remote sessions from the phone can connect. The display still sleeps. Keep the lid open. Off: `launchctl bootout gui/$(id -u)/local.t3-keep-awake` (until the next login). |
| `.chezmoiexternal.toml.tmpl` | `~/Library/Fonts/MesloLGS NF *.ttf` | Downloaded at apply time. |
| `run_*` scripts | — | brew bundle, mise install, macOS settings, login item for T3 Code keep-awake, Dock, repo clones, AI instructions, migration backup restore, Claude Code MCP servers. |
| `bootstrap.sh` | — | The one command for a new Mac. |

## Everyday use

```sh
chezmoi edit ~/.zshrc        # edit a managed file (then chezmoi apply)
chezmoi re-add               # after editing a managed file in place
chezmoi diff                 # what apply would change
chezmoi apply                # apply
chezmoi update               # pull this repo and apply
chezmoi cd                   # open a shell in this repo
antidote update              # update zsh plugins
brew bundle cleanup --file="$(chezmoi source-path)/Brewfile"   # list apps not in the Brewfile
```

Install an on-demand app: uncomment it in the `Brewfile` and run `chezmoi apply`,
or install it once with `brew install --cask <name>`.

## Guards against leaking secrets

- Templates read private values from 1Password at `chezmoi init`; nothing secret is committed.
- `.chezmoiignore` lists files that must never be managed (`~/.npmrc`, SSH keys).
- A gitleaks pre-commit hook. The bootstrap enables it; for another clone:
  `git -C "$(chezmoi source-path)" config core.hooksPath .githooks`
- GitHub secret scanning with push protection is on for this repo.

Without 1Password (CI, a test machine): `DOTFILES_NO_1PASSWORD=1 chezmoi init`
uses placeholders. Without that variable, a missing 1Password CLI stops `chezmoi init`.
