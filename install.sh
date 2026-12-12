#!/usr/bin/env bash
# Rebuild this Ubuntu desktop (apps + themes + app themes) on a fresh Ubuntu 26.04 install.
#
#   ./install.sh                 # everything
#   ./install.sh --only themes   # one or more modules (comma separated)
#   ./install.sh --skip snaps,debs
#   ./install.sh --dry-run       # print what would happen
#   ./install.sh --list          # list modules
#
# Run it as your normal user from a terminal inside the GNOME session (not with sudo).
set -Eeuo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES
# shellcheck source=lib/common.sh
source "$DOTFILES/lib/common.sh"

ONLY="" SKIP=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --only) ONLY=$2; shift 2 ;;
    --skip) SKIP=$2; shift 2 ;;
    --dry-run) DRY_RUN=1; export DRY_RUN; shift ;;
    --list) for m in "$DOTFILES"/modules/*.sh; do b=${m##*/}; b=${b%.sh}; echo "${b#*-}"; done; exit 0 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) err "Unknown option: $1"; exit 1 ;;
  esac
done

in_csv() { [[ ",$2," == *",$1,"* ]]; }

# ---------- preflight ----------
section "Preflight"
[[ $EUID -ne 0 ]] || { err "Run as your normal user, not root/sudo."; exit 1; }
. /etc/os-release
[[ "$ID" == ubuntu ]] || { err "This repo targets Ubuntu (found: $ID)."; exit 1; }
[[ "${VERSION_ID%%.*}" -ge 26 ]] || warn "Built for Ubuntu 26.04+, found $VERSION_ID — continuing anyway."
[[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || warn "No desktop session bus: theme/dconf steps need a GNOME session terminal."
info "Ubuntu $VERSION_ID ($VERSION_CODENAME), user $USER, repo $DOTFILES"

if [[ "$DRY_RUN" != 1 ]]; then
  sudo -v
  # keep sudo alive for the whole run
  ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
  SUDO_KEEPALIVE=$!
  trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null || true' EXIT
fi

LOG="$HOME/.cache/dotfiles-install-$(date +%Y%m%d-%H%M%S).log"
mkdir -p "${LOG%/*}"
exec > >(tee -a "$LOG") 2>&1
info "Log: $LOG"

# ---------- modules ----------
for module in "$DOTFILES"/modules/*.sh; do
  name=${module##*/}; name=${name%.sh}; name=${name#*-}
  if [[ -n "$ONLY" ]] && ! in_csv "$name" "$ONLY"; then continue; fi
  if [[ -n "$SKIP" ]] && in_csv "$name" "$SKIP"; then continue; fi
  section "Module: $name"
  # Each module runs in a subshell so one failing module doesn't stop the rest
  # shellcheck disable=SC1090
  if ! ( set -Eeuo pipefail; source "$module" ); then
    fail "module '$name' exited with an error"
  fi
done

# ---------- summary ----------
section "Done"
if [[ -s "$FAILURES_FILE" ]]; then
  warn "Finished with $(wc -l <"$FAILURES_FILE") issue(s):"
  sed 's/^/    - /' "$FAILURES_FILE"
else
  info "Everything applied cleanly."
fi
info "Log out and back in (Wayland) so GNOME loads the new extensions, shell theme and cursor."
