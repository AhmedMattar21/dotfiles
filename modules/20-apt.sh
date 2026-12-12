# shellcheck shell=bash
# apt packages from packages/apt.txt (Ubuntu archive + the vendor repos added by the repos module)
export DEBIAN_FRONTEND=noninteractive
APT_OPTS=(-y -q -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

mapfile -t wanted < <(cat <(read_list "$DOTFILES/packages/apt.txt") <(read_list "$DOTFILES/packages/apt-extra.txt") | sort -u)
available=() missing=()
for p in "${wanted[@]}"; do
  cand=$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2}')
  if [[ -n "$cand" && "$cand" != "(none)" ]]; then available+=("$p"); else missing+=("$p"); fi
done
info "${#available[@]} installable, ${#missing[@]} not found in any repo"
for p in "${missing[@]}"; do fail "apt: '$p' has no install candidate"; done

if ((${#available[@]})); then
  # One transaction first (fast); if anything breaks it, fall back to one-by-one
  if ! run sudo -E apt-get install "${APT_OPTS[@]}" "${available[@]}"; then
    warn "batch install failed, retrying packages one by one"
    for p in "${available[@]}"; do
      run sudo -E apt-get install "${APT_OPTS[@]}" "$p" || fail "apt: failed to install $p"
    done
  fi
fi

# Post-install bits
if have docker && ! grep -qw docker <<<"$(id -nG "$USER")"; then
  run sudo usermod -aG docker "$USER" && info "added $USER to docker group (re-login to apply)"
fi
