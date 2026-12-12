# shellcheck shell=bash
# GNOME Shell extensions (packages/gnome-extensions.txt).
# Fresh copy from extensions.gnome.org for the running shell version; if EGO fails,
# the snapshot extracted by the themes module (~/.local/share/gnome-shell/extensions) is kept.
have gnome-shell || { fail "gnome-shell not found"; return 0; }
shell_ver=$(gnome-shell --version | grep -oP '\d+' | head -1)
tmpdir=$(mktemp -d); trap 'rm -rf "$tmpdir"' RETURN
ext_dir="$HOME/.local/share/gnome-shell/extensions"

while read -r uuid; do
  info_json="$tmpdir/info.json"
  if fetch "https://extensions.gnome.org/extension-info/?uuid=${uuid}&shell_version=${shell_ver}" "$info_json" \
     && dl=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["download_url"])' "$info_json" 2>/dev/null); then
    info "$uuid (extensions.gnome.org, shell $shell_ver)"
    [[ "$DRY_RUN" == 1 ]] && continue
    zip="$tmpdir/${uuid}.zip"
    if fetch "https://extensions.gnome.org${dl}" "$zip" && gnome-extensions install --force "$zip" >/dev/null 2>&1; then
      continue
    fi
  fi
  if [[ -d "$ext_dir/$uuid" ]]; then
    warn "$uuid: using snapshot copy from the themes bundle"
  else
    fail "extension $uuid: not on extensions.gnome.org for shell $shell_ver and no snapshot"
  fi
done < <(read_list "$DOTFILES/packages/gnome-extensions.txt")

# Compile schemas of extensions that ship them (needed for gsettings/dconf to work)
for s in "$ext_dir"/*/schemas; do
  [[ -d "$s" ]] && run glib-compile-schemas "$s" 2>/dev/null || true
done
# enabled/disabled lists themselves come from dconf/shell.ini (dconf module)
