# shellcheck shell=bash
# Apps with no apt repo: downloaded .deb files (packages/debs.tsv)
#   columns: package <TAB> type (url|github|manual) <TAB> source <TAB> asset-regex (github only)
export DEBIAN_FRONTEND=noninteractive
tmpdir=$(mktemp -d); trap 'rm -rf "$tmpdir"' RETURN

while IFS=$'\t' read -r pkg type source regex; do
  [[ -z "$pkg" || "$pkg" == \#* ]] && continue
  if [[ "$(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null)" == "install ok installed" ]]; then
    info "$pkg already installed"; continue
  fi
  case $type in
    url)    url=$source ;;
    github) url=$(gh_latest_asset "$source" "$regex") || { fail "deb $pkg: no release asset matching /$regex/ in $source"; continue; } ;;
    manual) warn "$pkg: install manually — $source"; printf 'manual install needed: %s (%s)\n' "$pkg" "$source" >>"$FAILURES_FILE"; continue ;;
    *)      fail "deb $pkg: unknown type '$type'"; continue ;;
  esac
  info "$pkg ← $url"
  [[ "$DRY_RUN" == 1 ]] && continue
  deb="$tmpdir/$pkg.deb"
  if fetch "$url" "$deb"; then
    # apt-get install ./file.deb resolves dependencies (dpkg -i would not)
    sudo -E apt-get install -y -q "$deb" || fail "deb $pkg: install failed"
  else
    fail "deb $pkg: download failed ($url)"
  fi
done <"$DOTFILES/packages/debs.tsv"
