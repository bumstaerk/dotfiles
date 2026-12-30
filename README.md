# dotfiles

My changes to an [Omarchy](https://omarchy.org) machine (Arch + Hyprland): Omarchy and
Hyprland settings, and config for the tools that go with them.

```
bootstrap.sh   set up a fresh install (or update this one) in one go
bin/dotfiles   link | unlink | diff | pull | push | install | packages
packages.txt   packages I add on top of Omarchy
linked/        Stow packages, symlinked into ~
  asdf/, atuin/, herdr/, ssh/   config for those tools
synced/        Files Omarchy rewrites itself, copied instead of linked
  paths.txt          which paths under ~ are tracked
  excludes.txt       what is never copied (backups, wallpapers)
  omarchy-theme      the theme to use: pull records it, push sets it
```

## Linked vs synced

**linked/** holds things only I edit: plugins and tools. They're symlinked, so editing the
repo is editing the live config.

**synced/** holds files Omarchy writes itself. `shell.json` is saved through a temp file
and a rename (for example by `omarchy bar put`), `omarchy hyprland …` rewrites
`monitors.lua`, and `omarchy refresh` copies defaults over your files. Each of those
replaces a symlink with a plain file, so these files are copied instead:

```sh
bin/dotfiles diff   # what changed in ~ since the last pull
bin/dotfiles pull   # ~ -> repo, then git diff and commit
bin/dotfiles push   # repo -> ~ (new machine); overwritten files get .bak.<time>
```

## Adding things

To keep a new tool on every machine, record three things:

1. **The package:** add it to `packages.txt` (`aur:name` for AUR packages), then run `bin/dotfiles install`.
   `bin/dotfiles packages` lists anything installed but not recorded yet.
2. **Its config:** if only you edit the file, make it a Stow package that mirrors its place under `~`
   (`linked/<tool>/.config/<tool>/…`) and run `bin/dotfiles link`. If the tool or Omarchy rewrites
   the file, add its path to `synced/paths.txt` and run `bin/dotfiles pull`.
3. **Shell setup** (PATH, `eval "$(tool activate bash)"`, aliases): put it in `~/.bashrc`, which is synced,
   and run `bin/dotfiles pull`.

Then commit. Examples:

- **asdf languages:** `aur:asdf-vm` is in `packages.txt`, `~/.tool-versions` is linked from
  `linked/asdf/`, and asdf's PATH setup lives in `~/.bashrc`. Node stays with mise, which comes
  first on PATH. To add a language, run `asdf plugin add <tool>`, then `asdf install <tool> latest`,
  then `asdf set --home <tool> latest`, then commit. `bin/dotfiles install` re-adds the plugins
  and installs those versions on a new machine.
- **A new plugin:** create it under `linked/omarchy-plugins/.config/omarchy/plugins/bumstaerk.<name>/`,
  run `bin/dotfiles link`, then put it on the bar with `omarchy bar put bumstaerk.<name>`.
- **A new tool:** add a Stow package `linked/<tool>/` that mirrors where it lives under `~`, then run `bin/dotfiles link`.
- **Herdr:** the terminal `herdr` has its `config.toml` linked from `linked/herdr/`. The desktop app rewrites its
  files, so `~/.config/herdr-app` is synced: `keys.json`, `settings.json`, and the layouts, themes and mods added on
  top of what Herdr ships (the Omarchy layout from [shafiqimtiaz/herdr-omarchy](https://github.com/shafiqimtiaz/herdr-omarchy),
  `jira`, `spaces-agents` and `prompt-pane` from [enchang1017/herdr-mod](https://github.com/enchang1017/herdr-mod)).
  [herdr-nvim](https://github.com/ChmaraX/herdr-nvim) is not copied: its mods hold a downloaded program, so `bootstrap.sh`
  runs its installer after the synced config is in place.
  After adding a mod, add its `mods/<name>/` to `synced/paths.txt` (globs work) and run `bin/dotfiles pull`.
  On a new machine pick the layout with `ctrl-shift-l`; the `jira` mod needs Atlassian's `acli` signed in.
- **SSH and 1Password:** `~/.ssh/config` is linked from `linked/ssh/`. It hands key requests to the 1Password SSH
  agent when its socket (`~/.1password/agent.sock`) exists, which is after you turn on *Settings → Developer → Use the
  SSH Agent* in 1Password. Until then ssh uses gcr-ssh-agent and the key files in `~/.ssh` as before. Keys are never in
  this repo.
- **Syncthing:** `syncthing` is in `packages.txt` and `bootstrap.sh` enables it as a user service. Its config
  (`~/.local/state/syncthing`) holds this machine's identity and is not tracked: pair devices and folders in the web UI
  at <http://127.0.0.1:8384>.
- **Git:** `~/.config/git/config` and `ignore` are synced, since `omarchy setup git` writes the name and email there.
  The credential helper lines only point at `gh`; the token itself is not in the file.
- **Neovim:** `~/.config/nvim` is synced whole, since Omarchy's updates and lazy.nvim (`lazy-lock.json`) write there too.
  Plugins themselves are downloaded again by lazy.nvim on first start.
- **Another Omarchy-managed file:** add its path to `synced/paths.txt`, then run `bin/dotfiles pull`.

## New machine

After installing Omarchy, open a terminal and run:

```sh
curl -fsSL https://raw.githubusercontent.com/bumstaerk/dotfiles/main/bootstrap.sh | bash
```

Or clone first and run `~/dotfiles/bootstrap.sh`. Either way it:

1. installs git, stow and rsync, then clones the repo to `~/dotfiles` (or pulls it, if it's already there and clean)
2. links `linked/` (`bin/dotfiles link`)
3. installs `packages.txt` and the asdf tools (`bin/dotfiles install`)
4. enables Syncthing as a user service
5. installs the [Herdr](https://herdr.dev) desktop app with its own installer (the `herdr` package is only the terminal one)
6. copies `synced/` into place and sets the Omarchy theme from `synced/omarchy-theme` (`bin/dotfiles push`);
   replaced files are kept as `.bak.<time>`
7. installs herdr-nvim into the Herdr app with its own installer
8. installs the Home Assistant bar plugin ([konradk/hass](https://github.com/konradk/hass)) and puts it on the bar
9. lists what's left for you: `gh auth login`, the HA URL and token (`omarchy-shell hass settings`), signing in to 1Password
   and turning on its SSH agent (see below), joining Tailscale, pairing Syncthing, and the GPU packages marked `!` on an
   NVIDIA machine

It's safe to re-run, so it also brings an existing machine up to date. Run it in a terminal,
because package installs ask for your password.

## SSH keys from 1Password

`~/.ssh/config` (linked from `linked/ssh/`) sends key requests to 1Password when its agent socket exists, so the
private keys stay in the vault and each use is approved in 1Password. On a new machine:

1. In 1Password open **Settings → Developer** and turn on **Use the SSH Agent**. That creates `~/.1password/agent.sock`.
2. Keep the keys as **SSH Key** items in the Personal (Private) vault, the only one the agent offers keys from unless
   `~/.config/1Password/ssh/agent.toml` names others. 1Password takes Ed25519 and RSA keys, not ECDSA. Create a key
   there, or import an existing one with *New Item → SSH Key → Add Private Key → Import*.
3. Check it: `SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -l` lists the keys, and `ssh -T work-az` asks for
   approval in 1Password.

**Pinning a host to one key.** With several keys in 1Password, ssh offers them one after another, and each may bring
up an approval prompt. To make a host ask for one key only, save that key's public half next to the config and point
the host at it. The private key never leaves 1Password; the `.pub` file only tells ssh which one to ask for.

```sh
# list the keys the agent offers, then save the one you want by its title
SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -L
SSH_AUTH_SOCK=~/.1password/agent.sock ssh-add -L | grep ' <title>$' > ~/.ssh/<name>.pub
```

```
Host <host>
    IdentityFile ~/.ssh/<name>.pub
    IdentitiesOnly yes
```

`work-az` in the tracked config is pinned this way, so a new machine needs `~/.ssh/work-az.pub` saved as above before
Azure DevOps works. Hosts on a private network are pinned the same way in `~/.ssh/config.local`, which is not tracked:
on a new machine, write that file and its `.pub` files again, or skip it and pick the right key in the 1Password prompt.

`SSH_AUTH_SOCK` itself still points at Omarchy's gcr-ssh-agent (`~/.config/environment.d/90-gcr-ssh-agent.conf`), so
`ssh`, `git` and `scp` use 1Password through the config file, while a plain `ssh-add` talks to gcr.

## Not in here

- **Secrets:** any `config.json` (see `.gitignore`). The Home Assistant token lives in the system keyring.
- **SSH keys:** private keys live in 1Password (or `~/.ssh`), never here. Only `~/.ssh/config` is tracked, and this repo
  is public, so hosts with internal names, IPs or usernames go in `~/.ssh/config.local`, which the tracked config
  includes and which stays on the machine. `known_hosts` and `authorized_keys` are not tracked either.
- **Syncthing and Tailscale identity:** Syncthing's devices and folders (`~/.local/state/syncthing`) and the Tailscale
  login belong to each machine. On a new one run `sudo systemctl enable --now tailscaled` and `sudo tailscale up`, and
  pair Syncthing in its web UI. The firewall (`ufw`) is not opened for Syncthing, so allow 22000 (TCP and UDP) and
  21027/udp if devices on the LAN should connect directly instead of through relays.
- **GitHub CLI config:** `~/.config/gh/hosts.yml` can hold the login token on a machine without a keyring, so `gh` is
  set up again with `gh auth login`.
- **Shell history:** atuin's database lives in `~/.atuin/data` and stays on the machine (sync is off).
  Per-project `.envrc` files belong to each project, not here.
- **Third-party plugins** such as `io.voxtype.settings`; reinstall them through `omarchy plugin`.
  The exception is `hass`, which `bootstrap.sh` installs.
- **Herdr's state and wallpapers:** open spaces and tabs, mod caches (`data/`, including the Jira board choice)
  and `backgrounds/`. On Omarchy the layout follows the desktop wallpaper anyway.
- **Omarchy's own files:** `*.sample` and installed `*.hook` files, and theme wallpapers. Without its wallpapers
  a theme gets a background drawn from its colours; add your own to `~/.config/omarchy/backgrounds/<theme>/`.
