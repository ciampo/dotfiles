# Setting up a new Mac

Every manual step, in order, around the one-command bootstrap.
Steps in section 2 can run in parallel while you still use the old Mac.

Contents:

1. [Setup Assistant](#1-setup-assistant)
2. [Before the bootstrap](#2-before-the-bootstrap)
3. [Run the bootstrap](#3-run-the-bootstrap)
4. [After the bootstrap](#4-after-the-bootstrap)
5. [Retire the old Mac](#5-retire-the-old-mac)

## Manual steps at a glance

Everything else is automatic. Details are in the linked sections.

**Old Mac, close to the switch**

- [ ] Check Raycast Cloud Sync is on (2.7).
- [ ] Switch day: settle every T3 Code thread, quit the AI apps, run the
      migration backup, and fix what it reports (2.8).

**New Mac, before the bootstrap**

- [ ] Setup Assistant: account name, FileVault with a recovery key in 1Password (1).
- [ ] Software updates, App Store sign-in, Xcode download and licence, iCloud
      Keychain sync, Bluetooth devices, App Management for Terminal (2.1).
- [ ] 1Password: install, sign in, SSH agent, CLI integration (2.2).
- [ ] GitHub SSH key in 1Password, public key on GitHub twice (2.3).
- [ ] The 1Password `dotfiles` note (2.4).
- [ ] Google Drive signed in, so the bootstrap finds the backup (2.5).
- [ ] Work proxy app (2.5).
- [ ] Do not open T3 Code until the restore has run (2.6).

**New Mac, during the bootstrap**

- [ ] Press Enter after the Command Line Tools installer; type your Mac password
      when asked; approve Touch ID for 1Password; confirm the computer name;
      sign in to GitHub in the browser (3).

**New Mac, after the bootstrap**

- [ ] Sign in to apps and CLIs; activate licences after deactivating them on the
      old Mac (4.1).
- [ ] Install Affinity Designer 2 and Photo 2 from your Affinity account (4.1).
- [ ] Grant privacy permissions when apps ask (4.2).
- [ ] VS Code Settings Sync, Raycast Cloud Sync, Chrome profiles (4.3).
- [ ] Stream Deck: sign in to plugins that need an account (4.3).
- [ ] AI tools: sign in; install work-only plugins from the work docs (4.4).
- [ ] T3 Code: sign in, link this Mac in T3 Connect, turn the scheduled tasks
      back on (4.4).
- [ ] Check the restore output; run it by hand if it was skipped (4.5).
- [ ] Optional: copy what you need from the backup's `reference/` folder (4.5).
- [ ] Optional: Operator Mono font files, if you have them (4.6).
- [ ] Log out and back in; run the last checks (4.8).

---

## 1. Setup Assistant

1. **Language, region, accessibility, Wi-Fi:** as usual.
2. **Transfer information to this Mac:** choose **Not now**.
   Do not use Migration Assistant. It copies the whole old user account:
   SSH keys, tokens, caches and old settings. That defeats the clean setup and the
   rule that secrets are never copied between Macs.
3. **Apple Account:** sign in.
   If the screen does not appear, or you skip it, sign in later in
   System Settings (your name at the top of the sidebar).
4. **Create a Computer Account:** this is the local macOS user. It is separate from
   the Apple Account, so there is no "existing account" to log in to.
   - **Full name:** anything.
   - **Account name:** `marcociampini`, the same as on the old Mac, so every
     `/Users/marcociampini/...` path stays valid. It is hard to change later.
   - **Password:** your Mac login password.
   - If an option to reset this password with your Apple Account appears, ignore
     it: the FileVault choice in the next step decides how a forgotten password
     is reset.
5. **FileVault:** turn it on. macOS offers two recovery methods, and you pick one:
   - **Allow my iCloud account to unlock my disk:** reset a forgotten login
     password with your Apple Account.
   - **Create a recovery key and do not use my iCloud account:** reset it with a
     24-character recovery key. This guide uses this option.

   Save the recovery key in 1Password (for example a Secure Note
   "FileVault – <computer name>"). It is the one system secret you need if you
   are ever locked out. On macOS 26 and later the key may also appear in the
   Passwords app on your other devices. See Apple's
   [FileVault recovery options](https://support.apple.com/guide/mac-help/mh35881/mac).
6. **Touch ID:** add your fingerprints.
7. Finish the remaining screens as you like.

---

## 2. Before the bootstrap

These do not depend on the dotfiles. Do them in any order.

### 2.1 System

1. **Software Update** (System Settings → General): install everything, restart,
   repeat until nothing is left.
2. **Command Line Tools:** in Terminal run `xcode-select --install`. The bootstrap
   also does this, but it is faster to start it now.
3. **App Store:** sign in, then start the **Xcode** download (about 15 GB).
   The Brewfile skips Xcode when it is already installed. When the download
   finishes, open Xcode once and accept the licence, or run
   `sudo xcodebuild -license accept`. Homebrew stops until the licence is accepted.
4. **iCloud Keychain:** System Settings → your name → iCloud → **Passwords**:
   "Sync this Mac" on. Wi-Fi networks and Safari/system passwords come from here.
5. **Bluetooth:** pair the mouse, keyboard and Stream Deck. Their apps install later.
6. **Terminal can update apps:** System Settings → Privacy & Security →
   **App Management**: turn on **Terminal** (add it with **+** if it is not in the
   list), then quit and reopen Terminal. Without it, Homebrew cannot take over
   apps you installed by hand (1Password, Chrome, Google Drive): it fails with a
   long list of `chgrp: …: Operation not permitted` errors.

### 2.2 1Password

1. Download 1Password from <https://1password.com/downloads/mac> and install it.
   The bootstrap takes it over in Homebrew later.
2. Sign in with **Set up another device** (scan the QR code from 1Password on the
   old Mac or your phone), or with the Emergency Kit.
3. Settings → Security: turn on **Touch ID**.
4. Settings → Developer:
   - Turn on **Use the SSH agent**.
     When asked how to show keys, choose **Use Key Names**: approval prompts then
     show "GitHub" instead of a fingerprint. The trade-off is that SSH key item
     titles are stored unencrypted on disk, which is fine for generic titles.
   - If 1Password offers to **edit your SSH config automatically**, decline.
     It would add `Host *`, which sends every SSH connection (including work hosts
     that use another agent) to 1Password. This repo adds a `Host github.com`
     entry only.
   - Turn on **Integrate with 1Password CLI**.

### 2.3 GitHub SSH key (in 1Password)

The private key is created in 1Password and never exists as a file.

1. In 1Password: **+ New Item → SSH Key → Add Private Key → Generate a New Key**.
2. Key type: **RSA**, size **4096**.
   Why RSA and not Ed25519: in December 2026 OpenAI and Anthropic disclosed
   weaknesses in widely used cryptography without naming the affected algorithms;
   reports point at elliptic curves. Nothing published says RSA is safer, so RSA
   4096 is a hedge, not a proven fix. Replace the key when GitHub and 1Password
   support a hybrid post-quantum key type (for example `ssh-mldsa44-ed25519`,
   OpenSSH 10.6+).
3. Title: `GitHub`. Vault: **Private**. Save.
   No other item in the Private vault may have this title: the dotfiles read the
   key by title, and the 1Password CLI refuses when more than one item matches.
   Rename other items first, for example the GitHub login to `GitHub login`.
4. If the item shows **Configure Commit Signing**, skip it: the dotfiles write
   the Git signing configuration.
5. Copy the **public key** from the item. On <https://github.com/settings/keys>:
   - **New SSH key**, type **Authentication Key**, paste, save.
   - **New SSH key** again, type **Signing Key**, paste the same key, save.
6. Optional, to use GitHub over SSH before the bootstrap. Paste in Terminal:

   ```sh
   mkdir -p ~/.ssh && chmod 700 ~/.ssh
   ssh-keyscan -t rsa github.com > ~/.ssh/known_hosts_github
   ssh-keygen -lf ~/.ssh/known_hosts_github
   ```

   The last line must show
   `SHA256:uNiVztksCsDhcc0u9e8BujQXVUpKZIDTMczCvj3tD2s` (GitHub's published RSA
   host key, <https://api.github.com/meta>). If it shows anything else, stop.
   Then paste:

   ```sh
   cat > ~/.ssh/config <<'EOF'
   Host github.com
     IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
     KexAlgorithms mlkem768x25519-sha256
     HostKeyAlgorithms rsa-sha2-512,rsa-sha2-256
     PubkeyAcceptedAlgorithms rsa-sha2-512,rsa-sha2-256
     UserKnownHostsFile ~/.ssh/known_hosts_github
     StrictHostKeyChecking yes
   EOF
   chmod 600 ~/.ssh/config
   ssh -T git@github.com
   ```

   1Password asks for Touch ID, then GitHub answers
   "Hi ciampo! You've successfully authenticated…".
   The bootstrap later manages the same two files.

   What these settings do:
   - Key exchange (encrypts the session): `mlkem768x25519-sha256`, a hybrid of
     post-quantum ML-KEM and X25519. It stays secure while either part holds.
   - Authentication (proves who is who): GitHub's RSA host key and your RSA key.
     No elliptic-curve signature is used.
   - The settings fail closed: if GitHub stops offering one of them, SSH errors
     instead of downgrading.

### 2.4 The 1Password "dotfiles" note

Create the Secure Note `dotfiles` in the Private vault, as described in
[1password-note.md](1password-note.md). The bootstrap waits until it can read it.

### 2.5 Other apps you can set up now

- **Google Drive:** install from <https://www.google.com/drive/download/> and sign
  in, so the migration backup folder is available. The bootstrap adopts it, and
  restores the backup folder from it (section 4.5). Optional: right-click the
  backup folder in Finder → **Available offline**, so the restore does not wait
  for downloads.
- **Work proxy / access app:** manual download, following the work setup process.
  Device registration can take a while, so start early. It also writes the
  package-registry config (`~/.npmrc`); this repo never manages that file.
- **Chrome:** only if you need it before the bootstrap. The bootstrap adopts it.

### 2.6 Do not do by hand

- Do not install Homebrew or apps from the Brewfile. Homebrew refuses to overwrite
  an app installed by hand. Exceptions, adopted by the bootstrap: 1Password,
  Google Chrome, Google Drive, and Xcode (App Store).
- Do not set up the shell, Node, Python, Git config or SSH config by hand (except
  the optional SSH step above). chezmoi manages them and would ask to overwrite.
- Do not activate licences that count devices (Ableton, Affinity, CrossOver,
  Adobe, Rogue Amoeba, Tower) until you deactivate them on the old Mac.
- Do not open T3 Code until the restore has run (section 4.5), from the
  switch-day backup (section 2.8). The restore adds your threads only while
  T3 Code has not been used on this Mac.

### 2.7 On the old Mac

Do this close to the switch, so the copies are recent.

1. **Migration backup.** Pick a folder in Google Drive (any name), then run from
   this repo's clone:

   ```sh
   bash ~/.local/share/chezmoi/Code/scripts/executable_migration-backup.sh backup "<backup folder>"
   ```

   It copies:
   - Claude Code memory, Codex memories, T3 Code settings (`ai-config/`);
   - T3 Code threads and what they need to continue (`history/`, about 3.5 GB):
     a copy of the T3 Code database without sign-ins, pairing codes or linked
     machines, and with scheduled tasks switched off; attachments; T3 scratch
     folders; Claude Code sessions (`~/.claude/projects`); Codex sessions, plus
     the archived Codex sessions that T3 threads use;
   - Stream Deck profiles and plugins (`stream-deck/`);
   - unpushed branches and stashes of the repos under `~/Code`, including their
     worktrees, as Git bundles (`git/`);
   - a marker file, `dotfiles-restore.txt`, that the bootstrap looks for.

   It stops without copying anything while T3 Code runs or a T3 thread is not
   settled, and lists the threads. It also lists uncommitted changes it cannot
   back up. Commit or stash them (or copy the files into `home/`, below) and run
   it again. It ends with a gitleaks scan of `ai-config/` and `stream-deck/`;
   T3 keybinding entries (`"key": "mod+…"`) are false positives. `history/` is
   not scanned: it holds full conversation text, so keep the backup folder
   private. Sign-ins and per-project trust are not copied.

   It is safe to run again. Run it for real on switch day (section 2.8).
2. **Personal files:** put anything else you want back on the new Mac into the
   backup folder's `home/` subfolder, at its path relative to your home folder.
   For example `home/Downloads/…`, or untracked files of a repo at
   `home/Code/<repo path>/…`. The restore copies `home/` into `~` and never
   replaces an existing file.
3. **Raycast:** nothing to export. Cloud Sync (Settings → Cloud Sync) keeps the
   settings in your Raycast account. Check that it is on and has synced recently.

### 2.8 Switch day

After this, the new Mac is the daily driver and the old Mac stays as a backup.

On the old Mac:

1. Finish each T3 Code thread: push its branch or discard the work.
2. Settle every thread. Wait until no run is still in progress.
3. Quit T3 Code, Claude Code and Codex.
4. Run the migration backup (section 2.7) to the same Google Drive folder. If it
   lists threads that are not settled, open T3 Code, settle them, quit, and run
   it again. Wait until Google Drive has uploaded the folder.
5. Do not open T3 Code on the old Mac again. If you must, do not start runs:
   anything done there does not reach the new Mac.

On the new Mac:

1. Run the bootstrap (section 3). If it already ran before this backup, run the
   restore by hand instead (section 4.5).
2. Open T3 Code. Your threads are there (if each shows twice, see section 4.4).
   Worktree threads show their history; to continue that work, start a new
   thread on the pushed branch.
3. T3 Code setup (section 4.4).

---

## 3. Run the bootstrap

In Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/ciampo/dotfiles/main/bootstrap.sh | bash
```

It does, in order:

1. Installs the Command Line Tools if missing (wait for the installer, press Enter).
2. Installs Homebrew (asks for your Mac password).
3. Installs 1Password, the 1Password CLI and chezmoi.
4. Pauses until 1Password is ready: sections 2.2 to 2.4. Approve the Touch ID prompt
   for the 1Password CLI.
5. Asks for the computer name, default `marco-mbp14-<year>`
   (scheme `marco-<model><size>-<year>`), and sets it (asks for your Mac password).
   Adds `127.0.0.1 calypso.localhost` to `/etc/hosts` (wp-calypso
   `docs/install.md`). Turns on Touch ID for `sudo` (`/etc/pam.d/sudo_local`,
   kept across macOS updates).
6. Runs `chezmoi init --apply ciampo`:
   - writes the dotfiles (zsh, Git, SSH, mise, starship, Zed, yt-dlp, and the
     Husky files that let Git hooks find Node when Tower or Sublime Merge commits);
   - `brew bundle`: every core app, CLI tool, font and App Store app
     (some installers ask for your Mac password);
   - `mise install`: Node LTS, Python, pnpm, Yarn;
   - macOS settings: Dock, Finder, screenshots, trackpad;
   - Dock apps;
   - clones `~/Code/a8c/gutenberg`, `~/Code/a8c/wordpress-develop` (partial
     clones) and `~/Code/ai-instructions` (Touch ID per clone);
   - installs the AI agent instructions (Claude, Codex, Antigravity);
   - writes a starter `~/.codex/config.toml` (model, MCP servers, app settings)
     if none exists, and adds Claude Code's MCP servers;
   - restores the migration backup folder (section 4.5).
7. Sets up the dotfiles clone: push over SSH, commits as the GitHub noreply
   address, gitleaks pre-commit hook.
8. Signs in to the GitHub CLI (`gh auth login`, in the browser).

It is safe to run again if something fails halfway.

---

## 4. After the bootstrap

Open a new terminal window first.

### 4.1 Sign-ins and licences

- **Apps:** Slack, Linear, Todoist, Spotify, WhatsApp, Discord, Figma, Zoom,
  Docker, Raycast, Obsidian (open the iCloud vaults), Steam, CodexBar, ChatGPT, Claude,
  T3 Code, ProtonVPN, Logi Options+, Stream Deck.
- **Licences** (after deactivating them on the old Mac): CrossOver, Tower,
  Sublime Merge, Ableton, Rogue Amoeba apps.
- **Affinity Designer 2 and Affinity Photo 2:** not in the Brewfile (their Homebrew
  casks are disabled). Download the v2 installers from your Affinity account,
  install them, and sign in to activate the licence. Keep a copy of the installers
  in Google Drive in case the downloads disappear.
- **CLIs:** Docker (`docker login` if needed),
  and on-demand tools when you install them (`gcloud auth login`, `ngrok`).

### 4.2 Privacy permissions

macOS asks the first time each app needs them. Without device management, only you
can grant them (System Settings → Privacy & Security): Accessibility, Screen
Recording, Input Monitoring, Full Disk Access for Raycast, Logi Options+, Docker,
cmux, Audio Hijack, Loopback, Cap.

### 4.3 Settings that come from elsewhere

- **VS Code:** Accounts menu → sign in to **Settings Sync** (GitHub). Settings and
  extensions come back from there; they are not in this repo.
- **Raycast:** sign in to your Raycast account and turn on Cloud Sync. Settings,
  extensions, snippets and quicklinks come back from there.
- **Stream Deck:** the restore (section 4.5) brings back the profiles and plugins.
  Open Stream Deck and sign in to plugins that need an account (for example
  Spotify, Slack). If a plugin does not load, install it again from the Stream
  Deck store (the list is in `stream-deck/plugins.txt` in the backup). The
  "Start work" / "Stop work" buttons run `~/Code/scripts/focus-start-work.sh` and
  `focus-stop-work.sh`, which this repo installs at the same paths. They run the
  Shortcuts "Start work" and "Stop work": check they synced (Shortcuts app;
  iCloud sync on in its settings).
- **Chrome:** sign in to each profile. Passwords saved in a profile come back with
  sync. To move them to 1Password instead, in each profile:
  `chrome://password-manager/settings` → **Export passwords** →
  1Password: File → Import → Chrome → delete the CSV and empty the Trash →
  turn off "Offer to save passwords".
- **App sign-ins stored in the old Mac's login keychain** do not move. Sign in again.
- **yt-dlp:** the first run asks for Keychain access to Chrome's cookies: allow it.
- **IRC (on demand):** install Halloy (`brew install --cask halloy`). Keep the
  nickname password in 1Password.

### 4.4 AI tools

1. Memory, T3 Code settings and T3 Code threads come back with the restore
   (section 4.5).
2. Sign in: `claude`, `codex`, the ChatGPT and Claude apps, T3 Code.
   T3 Code then:
   - sign in to T3 Connect and link this Mac, if you use remote access. A login
     item from this repo (`local.t3-keep-awake`) keeps the Mac awake while
     T3 Code is open and the Mac is on power; keep the lid open;
   - turn the scheduled tasks back on. The restore output lists the ones that
     were on (also in `history/t3/scheduled-tasks-to-turn-on.txt` in the backup).
     They come back switched off, so they cannot run before the repos and
     sign-ins are ready.
   - if each thread shows twice, the old Mac is still a saved environment in
     T3 Code. The app shows its cached copy of every thread next to the
     restored one. Disconnecting the old Mac is not enough: remove its
     environment. The duplicates go; the threads on this Mac stay.
3. Work-only plugins and MCP servers: install them following the work docs. They
   are not in this public repo.
4. Codex asks again to trust each project the first time you open it.
5. Check: `claude mcp list` shows `wordpress-design-system`; in Codex, `/mcp`
   lists the servers from `~/.codex/config.toml`.

### 4.5 Migration backup restore

The bootstrap looks in `~/Library/CloudStorage` for the folder with
`dotfiles-restore.txt` (section 2.7) and restores it, after the repos are cloned:

| Backup | Restored to | Notes |
| --- | --- | --- |
| `ai-config/` | `~/.claude/projects/*/memory`, `~/.codex/memories*`, `~/.t3/userdata` | Skipped if an AI app is running. |
| `history/` | `~/.t3/userdata` (database, attachments), `~/.t3/scratch`, `~/.claude/projects`, `~/.codex/sessions`, `~/.codex/archived_sessions` | Skipped while T3 Code runs. The database is restored only if T3 Code has not been used on this Mac; otherwise the output says how to replace it. Other files: existing files are kept. |
| `stream-deck/` | `~/Library/Application Support/com.elgato.StreamDeck` | Existing folders are kept as `*.before-restore-<date>`. |
| `git/<repo>.bundle` | the repo with that name under `~/Code` | Adds missing branches and stashes; existing branches are kept. Repos that are not cloned are skipped. |
| `home/` | `~` | Never replaces an existing file. |
| `reference/` | — | Not restored. Copy by hand what you need. |

Read the bootstrap output for "Skipped" lines. If Google Drive was not signed in,
or something was skipped, run the restore by hand. It is safe to run again:

```sh
~/Code/scripts/migration-backup.sh restore "<backup folder>"
```

After cloning another repo that has a bundle, run the same command again.

### 4.6 Fonts

The Brewfile installs Atkinson Hyperlegible Next and Mono and Google Sans Code;
chezmoi downloads MesloLGS NF (Zed's terminal font). Zed's editor font is
Operator Mono, a commercial font that is not installed by this repo: if you have
the font files, install them by hand (double-click). Until then Zed uses its
fallback fonts.

### 4.7 Hosts file

The bootstrap adds the one entry needed (wp-calypso `docs/install.md`). Docker
Desktop adds its own line.

For work sandboxes, prefer a separate browser profile that maps hosts with
Chrome's `--host-resolver-rules` over editing `/etc/hosts` (see the internal docs).

### 4.8 Last checks

- Log out and back in once: trackpad settings need it.
- `ssh -T git@github.com` greets you; `git commit` in a repo asks for Touch ID
  (signing) and `git log --show-signature -1` shows "Good signature".
- `node -v`, `python3 -V`, `uv --version` work in a new terminal.
- Steam: download the games again (saves come from Steam Cloud).

---

## 5. Retire the old Mac

1. Keep it untouched for 2–3 weeks if you can. It is the only full copy until then.
   If you must erase it sooner: make one **encrypted** Time Machine backup to an
   external drive and delete it after a few weeks.
2. Check that nothing exists only on the old Mac:
   - Affinity v2 installers saved (Affinity account downloads or Google Drive).
   - iCloud Passwords & Keychain sync is on (Wi-Fi, Safari passwords).
   - Chrome profiles: no passwords "only on this device"
     (`chrome://password-manager/settings`; move them to the Google account or 1Password).
   - Keychain Access: any password you typed yourself (not an app sign-in) is in
     1Password.
   - iCloud Photos and Messages in iCloud are on, or their data is exported.
   - Personal files are in iCloud or Google Drive.
   - Git work: the last migration backup (section 2.7) reported no uncommitted
     changes. It covers repos up to two levels under `~/Code` and all their
     worktrees (including agent worktrees, for example under `~/.t3/worktrees`).
     Check repos elsewhere by hand (`git status`, `git stash list`,
     `git log --branches --not --remotes --oneline`).
   - The last migration backup ran after your last change on this Mac.
3. VS Code: run **Settings Sync: Sync Now**.
4. Deactivate licences that count devices; deauthorize Apple Music/TV.
5. Revoke old credentials, after the new Mac works:
   - T3 Connect: remove the old Mac from your linked machines;
   - the old GitHub SSH key (github.com/settings/keys);
   - package-registry tokens: the work proxy app on the new Mac writes a new
     `~/.npmrc`; then revoke the old Mac's token following the work docs;
   - other tokens created on the old Mac (`gh auth status`, cloud CLIs).
6. Sign out of iCloud, then System Settings → General → Transfer or Reset →
   **Erase All Content and Settings**.
