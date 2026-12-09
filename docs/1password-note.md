# The 1Password "dotfiles" note

Private values (not secrets, but not for a public repo) live in one 1Password
Secure Note. `chezmoi init` reads it once and caches the values in
`~/.config/chezmoi/chezmoi.toml` on that Mac.

- **Vault:** Private
- **Title:** `dotfiles`
- **Notes field:** TOML, in this shape:

```toml
email = "you@example.com"

# Optional. Added to the end of ~/.gitconfig.
work_gitconfig = '''
[url "git@git.example.com:"]
	insteadOf = https://git.example.com/
'''

# Optional. Added to the end of ~/.ssh/config.
work_sshconfig = '''
Host git.example.com
  User git
'''
```

The Git signing key is read from a second item: the SSH Key item `GitHub`
in the Private vault (`op://Private/GitHub/public key`).

After changing the note, run on each Mac:

```sh
chezmoi init      # reads the note again
chezmoi apply
```
