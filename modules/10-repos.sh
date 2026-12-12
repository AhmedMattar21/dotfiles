# shellcheck shell=bash
# Third-party apt repositories (repos/*.sources|*.list) + their signing keys (keyrings/)
codename=$(ubuntu_codename)

run sudo install -d -m 0755 /etc/apt/keyrings

for src in "$DOTFILES"/repos/*.sources "$DOTFILES"/repos/*.list; do
  [[ -e "$src" ]] || continue
  name=$(basename "$src"); base=${name%.*}

  # Signed-By path from deb822 or one-line format
  keypath=$(grep -oP '(?<=^Signed-By: )\S+|(?<=signed-by=)[^] ]+' "$src" | head -1 || true)
  # Key: the vendor's official key URL first (survives key rotation), the vendored copy as fallback
  if [[ -n "$keypath" ]]; then
    vendored="$DOTFILES/keyrings/$(basename "$keypath")"
    keyurl_file="$DOTFILES/repos/$base.keyurl"
    tmp=$(mktemp)
    if [[ -f "$keyurl_file" ]] && fetch "$(cat "$keyurl_file")" "$tmp" && gpg --show-keys "$tmp" >/dev/null 2>&1; then
      # .asc paths take armored keys as-is; .gpg paths need binary (dearmor only if armored)
      if [[ "$keypath" == *.asc ]] || ! grep -q -- '-----BEGIN PGP' "$tmp"; then
        run sudo install -m 0644 "$tmp" "$keypath"
      else
        run sudo gpg --dearmor --yes -o "$keypath" "$tmp"; run sudo chmod 0644 "$keypath"
      fi
    elif [[ -f "$vendored" ]]; then
      [[ -f "$keyurl_file" ]] && warn "repo $base: key URL unreachable, using vendored key"
      run sudo install -m 0644 "$vendored" "$keypath"
    else
      fail "repo $base: no signing key available for $keypath"; rm -f "$tmp"; continue
    fi
    rm -f "$tmp"
  fi

  if [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] /etc/apt/sources.list.d/$name"
  else
    sed "s/@CODENAME@/$codename/g" "$src" | sudo tee "/etc/apt/sources.list.d/$name" >/dev/null
  fi
  info "repo $base"
done

# Accept the MS core fonts EULA (pulled in by ubuntu-restricted-addons) non-interactively
echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" | run sudo debconf-set-selections

run sudo apt-get update -q || fail "apt-get update reported errors (a vendor repo may be down)"
