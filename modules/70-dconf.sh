# shellcheck shell=bash
# GNOME settings: theme names, fonts, cursor, wallpaper, dock/favourites, extension
# settings, keybindings, Tilix and Ptyxis profiles. Each dconf/<name>.ini maps to the
# dconf path written on its first line ("# path: /org/...").
have dconf || { fail "dconf not found"; return 0; }

for ini in "$DOTFILES"/dconf/*.ini; do
  path=$(sed -n '1s/^# path: //p' "$ini")
  [[ -n "$path" ]] || { fail "dconf: $ini has no '# path:' header"; continue; }
  info "dconf load $path  ($(basename "$ini"))"
  if [[ "$DRY_RUN" != 1 ]]; then
    render "$ini" | sed '1d' | dconf load "$path" || fail "dconf: failed to load $path"
  fi
done
