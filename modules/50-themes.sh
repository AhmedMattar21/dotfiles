# shellcheck shell=bash
# GTK/shell themes, icons, cursor and wallpaper.
# They live in a release asset (themes-bundle.tar.zst), not in git: the icon theme
# was hand-customised and is ~100 MB, so it is snapshotted exactly by capture.sh.
BUNDLE_NAME=themes-bundle.tar.zst
REPO_SLUG=${DOTFILES_REPO:-AhmedMattar21/dotfiles}
bundle="$DOTFILES/.cache/$BUNDLE_NAME"

if [[ ! -f "$bundle" ]]; then
  have gh || run sudo apt-get install -y -q gh
  info "downloading $BUNDLE_NAME from $REPO_SLUG releases"
  mkdir -p "${bundle%/*}"
  run gh release download assets --repo "$REPO_SLUG" --pattern "$BUNDLE_NAME" --dir "${bundle%/*}" --clobber \
    || { fail "themes: could not download $BUNDLE_NAME (gh auth login?)"; return 0; }
fi
[[ "$DRY_RUN" == 1 ]] && { info "[dry-run] would extract $bundle into $HOME"; return 0; }

have zstd || sudo apt-get install -y -q zstd
# Bundle paths are relative to $HOME: .themes .icons .local/share/themes .local/share/gnome-shell/extensions .config/background
tar --zstd -xf "$bundle" -C "$HOME"
info "extracted themes, icons, cursor, wallpaper into $HOME"

# Flatpak/libadwaita apps read themes from ~/.local/share; mirror for apps that ignore ~/.themes
mkdir -p "$HOME/.local/share/themes" "$HOME/.local/share/icons"
for t in "$HOME"/.themes/*; do ln -sfn "$t" "$HOME/.local/share/themes/$(basename "$t")" 2>/dev/null || true; done
for i in "$HOME"/.icons/*; do ln -sfn "$i" "$HOME/.local/share/icons/$(basename "$i")" 2>/dev/null || true; done

for i in "$HOME"/.icons/*/; do
  [[ -f "$i/index.theme" ]] && gtk-update-icon-cache -f -q "$i" 2>/dev/null || true
done
