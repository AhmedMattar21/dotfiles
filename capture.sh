#!/usr/bin/env bash
# Snapshot THIS machine into the repo, so install.sh reproduces it.
#
#   ./capture.sh            # regenerate package lists, dconf, dotfiles, theme bundle
#   ./capture.sh --upload   # ...and upload the theme bundle to the 'assets' GitHub release
#
# Review `git diff` afterwards, then commit.
set -Eeuo pipefail
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES
# shellcheck source=lib/common.sh
source "$DOTFILES/lib/common.sh"
export LC_ALL=C   # stable sort order for comm/diff

UPLOAD=0; [[ "${1:-}" == --upload ]] && UPLOAD=1
P="$DOTFILES/packages"

# ---------- apt ----------
section "apt packages"
base="$P/ubuntu-base.manifest"
if [[ ! -s "$base" ]]; then
  . /etc/os-release
  info "fetching Ubuntu $VERSION_ID desktop manifest (packages a fresh install already has)"
  fetch "https://releases.ubuntu.com/$VERSION_ID/ubuntu-$VERSION_ID-desktop-amd64.manifest" /dev/stdout \
    | cut -f1 | sed 's/:amd64$//' | sort -u >"$base"
fi
# Packages handled elsewhere (debs.tsv) or never wanted on a fresh box (apt-exclude.txt)
excl=$(mktemp)
{ cut -f1 "$P/debs.tsv" | grep -v '^#'; read_list "$P/apt-exclude.txt"; } | sort -u >"$excl"
apt-mark showmanual | sort -u \
  | comm -23 - "$base" \
  | comm -23 - "$excl" \
  | grep -vE '^(linux-(image|headers|modules|generic|hwe)|grub|shim|gir1\.2-|language-pack|hyphen-|mythes-)' \
  >"$P/apt.txt.new"
mv "$P/apt.txt.new" "$P/apt.txt"; rm -f "$excl"
info "$(wc -l <"$P/apt.txt") packages → packages/apt.txt"

# Warn about packages with no repo that aren't listed in debs.tsv (need a decision)
while read -r p; do
  if [[ -z "$(apt-cache madison "$p" 2>/dev/null)" ]] \
     && ! grep -qw -- "$p" < <(grep -hE '^# Packages:' "$DOTFILES"/repos/*); then
    warn "$p: no repo provides it — add it to debs.tsv, a repos/ file ('# Packages:' line) or apt-exclude.txt"
  fi
done <"$P/apt.txt"

# ---------- snaps ----------
section "snaps"
# skip runtimes/bases/preinstalled snaps; keep classic confinement + non-stable channels
snap list | awk 'NR>1{print $1, $4, $6}' \
  | grep -vE '^(bare|core[0-9]*|snapd|snapd-desktop-integration|gtk-common-themes|gnome-[0-9-]+|gnome-core[0-9]+|mesa-[0-9]+|gaming-graphics-core[0-9]+|firmware-updater|snap-store|firefox|thunderbird|cups) ' \
  | while read -r name tracking notes; do
      flags=""
      [[ "$notes" == *classic* ]] && flags+=" --classic"
      ch=${tracking%%/…*}
      [[ "$ch" != latest/stable* ]] && flags+=" --channel=$ch"
      echo "$name$flags"
    done | sort >"$P/snaps.txt"
info "$(wc -l <"$P/snaps.txt") snaps → packages/snaps.txt"

# ---------- VS Code ----------
section "VS Code"
if have code; then
  code --list-extensions | sort -f >"$P/vscode-extensions.txt"
  info "$(wc -l <"$P/vscode-extensions.txt") extensions"
  mkdir -p "$DOTFILES/home/.config/Code/User"
  for f in settings.json keybindings.json; do
    [[ -f "$HOME/.config/Code/User/$f" ]] && cp "$HOME/.config/Code/User/$f" "$DOTFILES/home/.config/Code/User/"
  done
  if [[ -d "$HOME/.config/Code/User/snippets" ]] && [[ -n "$(ls -A "$HOME/.config/Code/User/snippets")" ]]; then
    cp -R "$HOME/.config/Code/User/snippets" "$DOTFILES/home/.config/Code/User/"
  fi
fi

# ---------- GNOME extensions ----------
section "GNOME extensions"
find "$HOME/.local/share/gnome-shell/extensions" -mindepth 1 -maxdepth 1 -printf "%f\n" | sort >"$P/gnome-extensions.txt"
info "$(wc -l <"$P/gnome-extensions.txt") user extensions"

# ---------- dconf ----------
section "dconf (theme + UI settings only)"
# name|path  — paths are the visual/UX settings; history-ish keys are stripped below
DCONF_PATHS=(
  "interface|/org/gnome/desktop/interface/"
  "wm|/org/gnome/desktop/wm/"
  "background|/org/gnome/desktop/background/"
  "screensaver|/org/gnome/desktop/screensaver/"
  "peripherals|/org/gnome/desktop/peripherals/"
  "mutter|/org/gnome/mutter/"
  "shell|/org/gnome/shell/"
  "media-keys|/org/gnome/settings-daemon/plugins/media-keys/"
  "night-light|/org/gnome/settings-daemon/plugins/color/"
  "tilix|/com/gexperts/Tilix/"
  "ptyxis|/org/gnome/Ptyxis/"
  "nautilus|/org/gnome/nautilus/"
  "text-editor|/org/gnome/TextEditor/"
)
rm -f "$DOTFILES"/dconf/*.ini
for entry in "${DCONF_PATHS[@]}"; do
  name=${entry%%|*}; path=${entry#*|}
  out="$DOTFILES/dconf/$name.ini"
  dump=$(dconf dump "$path" \
    | grep -vE '^(command-history|last-[a-z-]*|recent[a-z-]*|[a-z-]*-history|window-(size|position|maximized|width|height|state)|[a-z-]*geometry|welcome-dialog-last-shown-version|session-[a-z-]*|initial-[a-z-]*|search-filter-time-type|selected-[a-z-]*|[a-z-]*-uri-list)=' \
    | sed "s|$HOME|@HOME@|g")
  [[ -z "$dump" ]] && continue
  { echo "# path: $path"; echo "$dump"; } >"$out"
  info "$name.ini"
done

# ---------- home dotfiles ----------
section "home dotfiles"
H="$DOTFILES/home"
for f in .zshrc .gitconfig .config/neofetch/config.conf .local/bin/gnome-theme-switcher; do
  [[ -f "$HOME/$f" ]] && { mkdir -p "$H/$(dirname "$f")"; cp "$HOME/$f" "$H/$f"; info "$f"; }
done
# Small personal scripts living in /usr/local/bin
for f in nextwall givemename; do
  [[ -f "/usr/local/bin/$f" ]] && { mkdir -p "$H/.local/bin"; cp "/usr/local/bin/$f" "$H/.local/bin/$f"; info "/usr/local/bin/$f → ~/.local/bin"; }
done
# Launcher overrides (not browser web-apps or Steam games: those need their app profiles)
mkdir -p "$H/.local/share/applications"
find "$HOME/.local/share/applications" -maxdepth 1 -name '*.desktop' \
  ! -name 'brave-*' ! -name 'chrome-*' -print0 \
  | while IFS= read -r -d '' d; do
      grep -q 'steam://' "$d" && continue
      sed "s|$HOME|@HOME@|g" "$d" >"$H/.local/share/applications/$(basename "$d")"
    done

# ---------- theme bundle ----------
section "theme bundle"
BUNDLE="$DOTFILES/.cache/themes-bundle.tar.zst"
mkdir -p "${BUNDLE%/*}"
( cd "$HOME" && tar --zstd -cf "$BUNDLE" \
    --exclude='.icons/icon-backup-*' \
    .themes .icons .local/share/themes .local/share/gnome-shell/extensions .config/background )
info "$(du -h "$BUNDLE" | cut -f1) → .cache/themes-bundle.tar.zst"

if [[ "$UPLOAD" == 1 ]]; then
  gh release view assets >/dev/null 2>&1 \
    || gh release create assets --title "Theme assets" --notes "Themes, icons, cursor, wallpaper and extension snapshot used by install.sh. Regenerate with ./capture.sh --upload."
  gh release upload assets "$BUNDLE" --clobber
  info "uploaded to release 'assets'"
fi

section "Done — review with: git -C $DOTFILES diff --stat"
