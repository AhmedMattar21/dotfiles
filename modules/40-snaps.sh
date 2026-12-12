# shellcheck shell=bash
# Snap apps (packages/snaps.txt): "<name> [--classic] [--channel=<c>]"
have snap || { fail "snapd is not installed"; return 0; }
installed=$(snap list 2>/dev/null | awk 'NR>1{print $1}')

while read -r name flags; do
  if grep -qx "$name" <<<"$installed"; then info "$name already installed"; continue; fi
  info "snap $name $flags"
  # shellcheck disable=SC2086  # flags are intentionally word-split
  run sudo snap install "$name" $flags || fail "snap: failed to install $name"
done < <(read_list "$DOTFILES/packages/snaps.txt")
