# dotfiles

My changes to an [Omarchy](https://omarchy.org) machine (Arch + Hyprland): shell plugins,
Omarchy and Hyprland settings, and small tools that go with them.

```
bootstrap.sh   set up a fresh install (or update this one) in one go
bin/dotfiles   link | unlink | diff | pull | push | install | packages | machine
packages.txt   packages I add on top of Omarchy
linked/        Stow packages, symlinked into ~
  omarchy-plugins/   ~/.config/omarchy/plugins/bumstaerk.*   bar widgets (hot-reload on save)
  ha-logbar/         ~/code/ha-logbar                        Home Assistant log feed for the bar
  hypr/              ~/.config/hypr/personal                 my Hyprland settings, plus one file per machine
synced/        Files Omarchy rewrites itself, copied instead of linked
  paths.txt          which paths under ~ are tracked
  excludes.txt       what is never copied (backups, wallpapers)
  omarchy-theme      the theme to use: pull records it, push sets it
  omarchy-migration  the newest Omarchy migration at the last pull
```

## Linked vs synced

**linked/** holds things only I edit: plugins and tools. They're symlinked, so editing the
repo is editing the live config.

**synced/** holds files Omarchy writes itself. `shell.json` is saved through a temp file
and a rename (for example by `omarchy bar put`), and `omarchy refresh` copies defaults over your files. Each of those
replaces a symlink with a plain file, so these files are copied instead:

```sh
bin/dotfiles diff   # what changed in ~ since the last pull
bin/dotfiles pull   # ~ -> repo, then git diff and commit
bin/dotfiles push   # repo -> ~ (new machine); overwritten files get .bak.<time>
```

`push` warns when Omarchy has newer migrations for these files than the repo's copies. A new
install won't run them for you, so update the older machine, `pull` there and commit first.

## Hyprland, desktop and laptop

Omarchy's own files in `~/.config/hypr` are not tracked, so its updates keep them current. My
settings are in `linked/hypr/.config/hypr/personal/`:

- `main.lua` is shared by every machine.
- `machines/laptop.lua` and `machines/desktop.lua` hold what differs, such as monitors.

`bin/dotfiles link` adds one line to `~/.config/hypr/hyprland.lua` that loads `main.lua`, and picks
laptop or desktop the first time. `bin/dotfiles machine desktop` changes it. After
`omarchy refresh hyprland`, run `link` again to put the line back.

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
4. copies `synced/` into place and sets the Omarchy theme from `synced/omarchy-theme` (`bin/dotfiles push`);
   replaced files are kept as `.bak.<time>`
5. puts the HA widget on the bar and creates `~/.config/ha-logbar/config.json` from the example (mode 600)
6. lists what's left for you: `gh auth login`, the HA URL and token, signing in to 1Password,
   and the GPU packages marked `!` on an NVIDIA machine

It's safe to re-run, so it also brings an existing machine up to date. Run it in a terminal,
because package installs ask for your password.

## Not in here

- **Secrets:** any `config.json`, including ha-logbar's token (see `.gitignore`).
- **Shell history:** atuin's database lives in `~/.atuin/data` and stays on the machine (sync is off).
  Per-project `.envrc` files belong to each project, not here.
- **Third-party plugins** such as `io.voxtype.settings`; reinstall them through `omarchy plugin`.
- **Omarchy's own files:** `*.sample` and installed `*.hook` files, and theme wallpapers. Without its wallpapers
  a theme gets a background drawn from its colours; add your own to `~/.config/omarchy/backgrounds/<theme>/`.
- **The Home Assistant server side** (`system_log: fire_event: true`), which lives in the private `server` repo.
