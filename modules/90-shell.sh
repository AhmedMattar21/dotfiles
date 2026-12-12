# shellcheck shell=bash
# zsh + oh-my-zsh + plugins + home dotfiles (home/ is copied into $HOME, existing files backed up)
have zsh || run sudo apt-get install -y -q zsh
have git || run sudo apt-get install -y -q git

if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  info "oh-my-zsh"
  run git clone -q --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi
custom="$HOME/.oh-my-zsh/custom/plugins"
for repo in zsh-users/zsh-autosuggestions zsh-users/zsh-syntax-highlighting; do
  d="$custom/${repo#*/}"
  [[ -d "$d" ]] || { info "plugin ${repo#*/}"; run git clone -q --depth 1 "https://github.com/$repo.git" "$d"; }
done

# Dotfiles (VS Code settings are handled by the vscode module)
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
while IFS= read -r -d '' f; do
  rel=${f#"$DOTFILES/home/"}
  [[ "$rel" == .config/Code/* ]] && continue
  target="$HOME/$rel"
  if [[ -e "$target" ]] && ! cmp -s <(render "$f") "$target"; then
    run mkdir -p "$backup/$(dirname "$rel")"; run cp -a "$target" "$backup/$rel"
  fi
  run mkdir -p "$(dirname "$target")"
  if [[ "$DRY_RUN" != 1 ]]; then
    render "$f" >"$target"            # fills @HOME@/@USER@ placeholders
    chmod --reference="$f" "$target"  # keep +x on scripts
  fi
  info "$rel"
done < <(find "$DOTFILES/home" -type f -print0)
[[ -d "$backup" ]] && info "previous versions backed up to $backup"

if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
  run sudo chsh -s "$(command -v zsh)" "$USER" && info "login shell → zsh"
fi
