# shellcheck shell=bash
# Third-party apt repositories (repos/*.sources|*.list) + their signing keys (keyrings/)
codename=$(ubuntu_codename)

run sudo install -d -m 0755 /etc/apt/keyrings

for src in "$DOTFILES"/repos/*.sources "$DOTFILES"/repos/*.list; do
  [[ -e "$src" ]] || continue
  name=$(basename "$src"); base=${name%.*}

  # Signed-By path from deb822 or one-line format
  keypath=$(grep -oP '(?<=^Signed-By: )\S+|(?<=signed-by=)[^] ]+' "$src" | head -1 || true)
  if [[ -n "$keypath" && ! -e "$keypath" ]]; then
    if [[ -f "$DOTFILES/keyrings/$(basename "$keypath")" ]]; then
      run sudo install -m 0644 "$DOTFILES/keyrings/$(basename "$keypath")" "$keypath"
    elif [[ -f "$DOTFILES/repos/$base.keyurl" ]]; then
      tmp=$(mktemp)
      if fetch "$(cat "$DOTFILES/repos/$base.keyurl")" "$tmp"; then
        run sudo gpg --dearmor --yes -o "$keypath" "$tmp"
        run sudo chmod 0644 "$keypath"
      else
        fail "repo $base: could not fetch signing key"; rm -f "$tmp"; continue
      fi
      rm -f "$tmp"
    else
      fail "repo $base: no key for $keypath"; continue
    fi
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
