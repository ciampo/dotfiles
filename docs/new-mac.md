# Setting up a new Mac

Every manual step, in order, around the one-command bootstrap.
Steps in section 2 can run in parallel while you still use the old Mac.

Contents:

1. [Setup Assistant](#1-setup-assistant)
2. [Before the bootstrap](#2-before-the-bootstrap)
3. [Run the bootstrap](#3-run-the-bootstrap)
4. [After the bootstrap](#4-after-the-bootstrap)
5. [Retire the old Mac](#5-retire-the-old-mac)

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
   - Turn on **Allow Apple Account to reset this password** if offered.
5. **FileVault:** turn it on. Save the **recovery key** in 1Password
   (for example a Secure Note "FileVault – <computer name>"). It is the one system
   secret you need if you are ever locked out.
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
   The Brewfile skips Xcode when it is already installed.
4. **iCloud Keychain:** System Settings → your name → iCloud → **Passwords**:
   "Sync this Mac" on. Wi-Fi networks and Safari/system passwords come from here.
5. **Bluetooth:** pair the mouse, keyboard and Stream Deck. Their apps install later.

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
   unnamed weaknesses in widely used cryptography, reportedly in elliptic curves.
   RSA 4096 is a hedge until GitHub and 1Password support a hybrid post-quantum
   key type (for example `ssh-mldsa44-ed25519`, OpenSSH 10.6+). Then replace the key.
3. Title: `GitHub`. Vault: **Private**. Save.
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

   What these settings do: the key exchange is the hybrid post-quantum
   `mlkem768x25519-sha256`, GitHub proves its identity with its RSA host key, and
   your key is RSA. No elliptic curve is relied on. The settings fail closed: if
   GitHub stops offering one of them, SSH errors instead of downgrading.

### 2.4 The 1Password "dotfiles" note

Create the Secure Note `dotfiles` in the Private vault, as described in
[1password-note.md](1password-note.md). The bootstrap waits until it can read it.

### 2.5 Other apps you can set up now

- **Google Drive:** install from <https://www.google.com/drive/download/> and sign
  in, so the migration backup folder is available. The bootstrap adopts it.
- **Work proxy / access app:** manual download, following the work setup process.
  Device registration can take a while, so start early.
- **Chrome:** only if you need it before the bootstrap. The bootstrap adopts it.

### 2.6 Do not do by hand

- Do not install Homebrew or apps from the Brewfile. Homebrew refuses to overwrite
  an app installed by hand. Exceptions, adopted by the bootstrap: 1Password,
  Google Chrome, Google Drive, and Xcode (App Store).
- Do not set up the shell, Node, Python, Git config or SSH config by hand (except
  the optional SSH step above). chezmoi manages them and would ask to overwrite.
- Do not activate licences that count devices (Ableton, Affinity, CrossOver,
  Adobe, Rogue Amoeba, Tower) until you deactivate them on the old Mac.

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
6. Runs `chezmoi init --apply ciampo`:
   - writes the dotfiles (zsh, Git, SSH, mise, starship, Zed, yt-dlp);
   - `brew bundle`: every core app, CLI tool, font and App Store app
     (some installers ask for your Mac password);
   - `mise install`: Node LTS, Python, pnpm, Yarn;
   - macOS settings: Dock, Finder, screenshots, trackpad;
   - Dock apps;
   - clones `~/Code/a8c/gutenberg`, `~/Code/a8c/wordpress-develop` (partial
     clones) and `~/Code/ai-instructions` (Touch ID per clone);
   - installs the AI agent instructions (Claude, Codex, Antigravity).
7. Signs in to the GitHub CLI (`gh auth login`, in the browser).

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
- **CLIs:** `claude`, `codex`, Docker (`docker login` if needed),
  and on-demand tools when you install them (`gcloud auth login`, `ngrok`).

### 4.2 Privacy permissions

macOS asks the first time each app needs them. Without device management, only you
can grant them (System Settings → Privacy & Security): Accessibility, Screen
Recording, Input Monitoring, Full Disk Access for Raycast, Logi Options+, Docker,
cmux, Audio Hijack, Loopback, Cap.

### 4.3 Settings that come from elsewhere

- **VS Code:** Accounts menu → sign in to **Settings Sync** (GitHub). Settings and
  extensions come back from there; they are not in this repo.
- **Raycast:** import the settings exported from the old Mac
  (Settings → Advanced → Import), unless cloud sync is on.
- **Stream Deck:** import the exported profiles. The "Start work" / "Stop work"
  buttons run `~/Code/scripts/focus-start-work.sh` and `focus-stop-work.sh`, which
  this repo installs at the same paths. They run the Shortcuts "Start work" and
  "Stop work": check they synced (Shortcuts app; iCloud sync on in its settings).
- **Chrome:** sign in to each profile. Passwords saved in a profile come back with
  sync. To move them to 1Password instead, in each profile:
  `chrome://password-manager/settings` → **Export passwords** →
  1Password: File → Import → Chrome → delete the CSV and empty the Trash →
  turn off "Offer to save passwords".
- **App sign-ins stored in the old Mac's login keychain** do not move. Sign in again.
- **yt-dlp:** the first run asks for Keychain access to Chrome's cookies: allow it.
- **IRC (on demand):** install Halloy (`brew install --cask halloy`). Keep the
  nickname password in 1Password.

### 4.4 Fonts

The Brewfile installs Atkinson Hyperlegible Next and Mono and Google Sans Code;
chezmoi downloads MesloLGS NF (Zed's terminal font). Zed's editor font is
Operator Mono, a commercial font that is not installed by this repo: if you have
the font files, install them by hand (double-click). Until then Zed uses its
fallback fonts.

### 4.5 Hosts file

Only one entry is needed (wp-calypso `docs/install.md`). Docker Desktop adds its
own line. Run:

```sh
printf '\n# wp-calypso docs/install.md\n127.0.0.1 calypso.localhost\n' | sudo tee -a /etc/hosts
```

For work sandboxes, prefer a separate browser profile that maps hosts with
Chrome's `--host-resolver-rules` over editing `/etc/hosts` (see the internal docs).

### 4.6 Last checks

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
3. VS Code: run **Settings Sync: Sync Now**.
4. Export settings that do not sync: Raycast (Settings → Advanced → Export),
   Stream Deck profiles.
5. Deactivate licences that count devices; deauthorize Apple Music/TV.
6. Revoke old credentials: the old GitHub SSH key (github.com/settings/keys),
   old package-registry tokens.
7. Sign out of iCloud, then System Settings → General → Transfer or Reset →
   **Erase All Content and Settings**.
