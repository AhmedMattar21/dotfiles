# shellcheck shell=bash
# VS Code: extensions (themes included) + user settings/keybindings/snippets
have code || { fail "VS Code ('code') not installed — run the snaps module first"; return 0; }

installed=$(code --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]')
while read -r ext; do
  if grep -qx "${ext,,}" <<<"$installed"; then continue; fi
  info "extension $ext"
  run code --install-extension "$ext" --force >/dev/null || fail "vscode: failed to install $ext"
done < <(read_list "$DOTFILES/packages/vscode-extensions.txt")

# VS Code (snap or deb) reads ~/.config/Code/User
src="$DOTFILES/home/.config/Code/User"
dst="$HOME/.config/Code/User"
run mkdir -p "$dst"
for f in settings.json keybindings.json; do
  if [[ -f "$src/$f" ]]; then run cp -f "$src/$f" "$dst/$f"; info "$f"; fi
done
if [[ -d "$src/snippets" ]]; then run cp -Rf "$src/snippets" "$dst/"; info "snippets"; fi
