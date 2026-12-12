# dotfiles: Ubuntu 26.04 desktop, rebuilt with one command

Rebuilds this machine on a fresh **Ubuntu 26.04 (GNOME 50, Wayland)** install: every app, the full desktop look, and the per-app themes.

## Fresh install: the one command

Open a terminal **inside the GNOME session** (not over SSH, not as root) and paste:

```bash
sudo apt update && sudo apt install -y gh git && gh auth login -h github.com -p https -w && gh repo clone AhmedMattar21/dotfiles ~/dotfiles && ~/dotfiles/install.sh
```

The repo is private, so the only interactive step is `gh auth login`, a browser device code. A fresh Ubuntu desktop has neither `curl` nor `git`, so the command installs `gh` and `git` from the Ubuntu archive first. When it finishes, **log out and back in** so GNOME loads the extensions, shell theme and cursor.

## What gets applied

| Module | Source of truth | What it does |
|---|---|---|
| `repos` | `repos/`, `keyrings/` | Vendor apt repos (Docker, HashiCorp, Chrome, Brave, Cursor, Claude, NetBird, Fortinet, TeamViewer, ngrok, Freelens, AnyDesk, Antigravity) with pinned signing keys |
| `apt` | `packages/apt.txt`, `apt-extra.txt` | All apt packages installed by hand (Ubuntu archive + vendor repos) |
| `debs` | `packages/debs.tsv` | Apps with no repo: latest `.deb` from GitHub releases or vendor URLs (Obsidian, Bruno, Hyper, LocalSend, Mailspring, Compass, Zoom, GitKraken, minikube…) |
| `cli` | `modules/35-cli.sh` | kubectl, helm, argocd, kind, cilium, hubble, istioctl, AWS CLI v2, Go, krew (+ns, node-shell), Claude Code, wscat |
| `snaps` | `packages/snaps.txt` | Snap apps (VS Code, Discord, Telegram, Postman, DBeaver, Steam, Bitwarden…) |
| `themes` | release asset `themes-bundle.tar.zst` | GTK theme **Sweet-Dark**, shell theme **Marble-blue-dark**, icons **Reversal-blue** (hand-customised), cursor **Bibata-Modern-Ice**, wallpaper |
| `extensions` | `packages/gnome-extensions.txt` | GNOME extensions from extensions.gnome.org for the running shell version (falls back to the snapshot copy) |
| `dconf` | `dconf/*.ini` | GNOME look & behaviour: fonts, accent colour, dark mode, dock/favourites, extension settings, keybindings, **Tilix** and **Ptyxis** profiles |
| `vscode` | `packages/vscode-extensions.txt`, `home/.config/Code/User/` | Extensions (Tokyo Night, Catppuccin, Night Owl, Material Icons…) + settings |
| `shell` | `home/` | zsh, oh-my-zsh + autosuggestions/syntax-highlighting, `.zshrc`, `.gitconfig`, personal scripts, launcher overrides |

### Why the themes are a release asset, not cloned from upstream

The Reversal icon theme was edited by hand (custom dock/app icons), and an exact snapshot is the only way to reproduce it. The themes, icons and cursor come to about 130 MB uncompressed (29 MB as `.tar.zst`). Keeping them in a GitHub Release keeps the git history small.

## Usage

```bash
./install.sh                         # everything
./install.sh --dry-run               # show what would happen
./install.sh --only themes,dconf     # just the look
./install.sh --skip snaps,debs       # everything except these
./install.sh --list                  # module names
```

* **Safe to re-run:** installed packages are skipped, and existing dotfiles are backed up to `~/.dotfiles-backup/<timestamp>/` before being replaced.
* **One failure doesn't stop the run:** each module runs on its own, and failures are listed at the end and in `~/.cache/dotfiles-install-*.log`.

## Keeping it in sync with this machine

After installing or theming something new:

```bash
./capture.sh --upload    # regenerate lists + dconf + dotfiles, re-upload theme bundle
git diff                 # review
git commit -am "Update snapshot" && git push
```

`capture.sh` works as follows:

* **apt:** keeps only packages you installed by hand that a fresh 26.04 desktop doesn't already ship (`packages/ubuntu-base.manifest`). Anything matching `packages/apt-exclude.txt` is dropped.
* **dconf:** captures only theme and UI paths, and strips history keys (recent folders and so on). Your home path is stored as `@HOME@`, so a different username still works.
* **Warnings:** you get one for any `.deb` installed from a file with no known source, so you can add it to `debs.tsv`.

## Manual leftovers

These items can't be automated and are printed as reminders at the end of a run:

* **Vendor-only installers:** NetExtender (SonicWall), RDWebServices, GlobalProtect, GDM Settings (Flatpak/AppImage).
* **Browser web-apps** (Chrome/Brave "Install app" shortcuts): restored by signing in to browser sync.
* **App logins and data** (VS Code Settings Sync, Bitwarden, Telegram…).
