# dotfiles

My changes to an [Omarchy](https://omarchy.org) machine (Arch + Hyprland): shell plugins,
Omarchy and Hyprland settings, and small tools that go with them.

```
bin/dotfiles   link | unlink | diff | pull | push
linked/        Stow packages, symlinked into ~
  omarchy-plugins/   ~/.config/omarchy/plugins/bumstaerk.*   bar widgets (hot-reload on save)
  ha-logbar/         ~/code/ha-logbar                        Home Assistant log feed for the bar
synced/        Files Omarchy rewrites itself, copied instead of linked
  paths.txt          which paths under ~ are tracked
  excludes.txt       what is never copied (backups, wallpapers)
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

- **A new plugin:** create it under `linked/omarchy-plugins/.config/omarchy/plugins/bumstaerk.<name>/`,
  run `bin/dotfiles link`, then put it on the bar with `omarchy bar put bumstaerk.<name>`.
- **A new tool:** add a Stow package `linked/<tool>/` that mirrors where it lives under `~`, then run `bin/dotfiles link`.
- **Another Omarchy-managed file:** add its path to `synced/paths.txt`, then run `bin/dotfiles pull`.

## New machine

```sh
sudo pacman -S --needed stow rsync
gh repo clone bumstaerk/dotfiles ~/dotfiles && cd ~/dotfiles
bin/dotfiles link
bin/dotfiles push
omarchy bar put bumstaerk.ha-logs --after omarchy.tray
mkdir -p ~/.config/ha-logbar
install -m 600 linked/ha-logbar/code/ha-logbar/config.example.json ~/.config/ha-logbar/config.json
```

Then put the real Home Assistant URL and a long-lived access token (Profile → Security)
into `~/.config/ha-logbar/config.json`.

## Not in here

- **Secrets:** any `config.json`, including ha-logbar's token (see `.gitignore`).
- **Third-party plugins** such as `io.voxtype.settings`; reinstall them through `omarchy plugin`.
- **Omarchy's own files:** `*.sample` and installed `*.hook` files, and theme wallpapers.
- **The Home Assistant server side** (`system_log: fire_event: true`), which lives in the private `server` repo.
