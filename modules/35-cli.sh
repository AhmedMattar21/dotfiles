# shellcheck shell=bash
# DevOps CLI tools that live in /usr/local/bin (not packaged for apt/snap). Latest upstream versions.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' RETURN
BIN=/usr/local/bin

# install_bin <name> <url> [path-inside-tar.gz]
install_bin() {
  local name=$1 url=$2 member=${3:-}
  if have "$name"; then info "$name already installed"; return 0; fi
  info "$name ← $url"
  [[ "$DRY_RUN" == 1 ]] && return 0
  local f="$tmp/$name.dl"
  fetch "$url" "$f" || { fail "cli $name: download failed"; return 0; }
  if [[ -n "$member" ]]; then
    tar -xzf "$f" -C "$tmp" "$member" || { fail "cli $name: '$member' not in archive"; return 0; }
    f="$tmp/$member"
  fi
  sudo install -m 0755 "$f" "$BIN/$name"
}

gh_tag() { fetch "https://api.github.com/repos/$1/releases/latest" "$tmp/tag.json" && python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["tag_name"])' "$tmp/tag.json"; }
asset()  { gh_latest_asset "$1" "$2" || { fail "cli: no asset /$2/ in $1"; echo "about:blank"; }; }

install_bin kubectl "https://dl.k8s.io/release/$(wget -qO- https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
install_bin kind    "$(asset kubernetes-sigs/kind '^kind-linux-amd64$')"
install_bin argocd  "$(asset argoproj/argo-cd '^argocd-linux-amd64$')"
install_bin cilium  "$(asset cilium/cilium-cli '^cilium-linux-amd64\.tar\.gz$')" cilium
install_bin hubble  "$(asset cilium/hubble '^hubble-linux-amd64\.tar\.gz$')" hubble
if ! have helm; then
  v=$(gh_tag helm/helm) && install_bin helm "https://get.helm.sh/helm-$v-linux-amd64.tar.gz" linux-amd64/helm
fi
if ! have istioctl; then
  v=$(gh_tag istio/istio) && install_bin istioctl "https://github.com/istio/istio/releases/download/$v/istioctl-$v-linux-amd64.tar.gz" istioctl
fi

# Go → /usr/local/go (PATH is set in .zshrc)
if [[ ! -x /usr/local/go/bin/go ]]; then
  gov=$(wget -qO- 'https://go.dev/VERSION?m=text' | head -1)
  info "go $gov"
  if [[ "$DRY_RUN" != 1 ]]; then
    if fetch "https://go.dev/dl/$gov.linux-amd64.tar.gz" "$tmp/go.tgz"; then
      sudo rm -rf /usr/local/go && sudo tar -C /usr/local -xzf "$tmp/go.tgz"
    else
      fail "cli: go download failed"
    fi
  fi
fi

# AWS CLI v2
if ! have aws; then
  info "aws-cli v2"
  if [[ "$DRY_RUN" != 1 ]]; then
    fetch https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip "$tmp/aws.zip" \
      && unzip -q "$tmp/aws.zip" -d "$tmp" && sudo "$tmp/aws/install" || fail "cli: aws-cli install failed"
  fi
fi

# krew + kubectl plugins
if [[ ! -x "$HOME/.krew/bin/kubectl-krew" ]]; then
  info "krew + plugins (ns, node-shell)"
  if [[ "$DRY_RUN" != 1 ]]; then
    url=$(asset kubernetes-sigs/krew '^krew-linux_amd64\.tar\.gz$')
    if fetch "$url" "$tmp/krew.tgz" && tar -xzf "$tmp/krew.tgz" -C "$tmp" ./krew-linux_amd64; then
      "$tmp/krew-linux_amd64" install krew >/dev/null 2>&1 || fail "cli: krew install failed"
      PATH="$HOME/.krew/bin:$PATH" kubectl krew install ns node-shell >/dev/null 2>&1 || fail "cli: krew plugins failed"
    else
      fail "cli: krew download failed"
    fi
  fi
fi

# Claude Code (native installer → ~/.local/bin/claude)
if ! have claude && [[ ! -x "$HOME/.local/bin/claude" ]]; then
  info "claude code"
  if [[ "$DRY_RUN" != 1 ]]; then
    fetch https://claude.ai/install.sh "$tmp/claude-install.sh" && bash "$tmp/claude-install.sh" >/dev/null || fail "cli: claude code install failed"
  fi
fi

# global npm tools
if have npm && ! have wscat; then
  info "npm -g wscat"; run sudo npm install -g --silent wscat || fail "cli: npm wscat failed"
fi
