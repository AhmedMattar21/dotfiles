# shellcheck shell=bash
# Shared helpers for install.sh, capture.sh and modules/*.sh

DOTFILES="${DOTFILES:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DRY_RUN="${DRY_RUN:-0}"
FAILURES_FILE="${FAILURES_FILE:-$(mktemp -t dotfiles-failures.XXXXXX)}"
export DOTFILES DRY_RUN FAILURES_FILE

if [[ -t 1 ]]; then
  C_RESET=$'\e[0m'; C_BLUE=$'\e[1;34m'; C_GREEN=$'\e[1;32m'; C_YELLOW=$'\e[1;33m'; C_RED=$'\e[1;31m'
else
  C_RESET=; C_BLUE=; C_GREEN=; C_YELLOW=; C_RED=
fi

section() { printf '\n%s==> %s%s\n' "$C_BLUE" "$*" "$C_RESET"; }
info()    { printf '  %s•%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()    { printf '  %s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err()     { printf '  %s✗%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

# Record a non-fatal failure; summarised at the end of install.sh
fail() { err "$*"; printf '%s\n' "$*" >>"$FAILURES_FILE"; }

# Run a command, or just print it in dry-run mode
run() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '    [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

have() { command -v "$1" >/dev/null 2>&1; }

# Read a list file: strips comments and blank lines
read_list() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"; }

# Replace @HOME@ / @USER@ placeholders with the current user's values
render() { sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$1"; }

# Download URL to a file (curl preferred, wget fallback: a fresh desktop only has wget)
fetch() {
  local url=$1 out=$2
  if have curl; then curl -fsSL --retry 3 -o "$out" "$url"
  else wget -q --tries=3 -O "$out" "$url"; fi
}

# Print the download URL of the newest GitHub release asset matching a regex
gh_latest_asset() {
  local regex=$2 api="https://api.github.com/repos/$1/releases/latest"
  local json; json=$(mktemp)
  fetch "$api" "$json" || { rm -f "$json"; return 1; }
  python3 - "$json" "$regex" <<'PY'
import json, re, sys
data = json.load(open(sys.argv[1]))
for a in data.get("assets", []):
    if re.search(sys.argv[2], a["name"]):
        print(a["browser_download_url"]); break
else:
    sys.exit(1)
PY
  local rc=$?; rm -f "$json"; return $rc
}

ubuntu_codename() { . /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}"; }
