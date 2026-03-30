#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZSH_DIR="${ZSH:-$HOME/.oh-my-zsh}"
CUSTOM="$ZSH_DIR/custom"

log() { printf '%s\n' "$*"; }

ensure_oh_my_zsh() {
  if [[ -f "$ZSH_DIR/oh-my-zsh.sh" ]]; then
    log "Oh My Zsh already present at $ZSH_DIR"
    return 0
  fi
  log "Installing Oh My Zsh..."
  export RUNZSH=no CHSH=no KEEP_ZSHRC=yes
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
}

link_theme() {
  mkdir -p "$CUSTOM/themes"
  local src="$DOTFILES/oh-my-zsh/custom/themes/amuse.zsh-theme"
  local dest="$CUSTOM/themes/amuse.zsh-theme"
  ln -sf "$src" "$dest"
  log "Linked theme: $dest -> $src"
}

install_extra_plugins() {
  mkdir -p "$CUSTOM/plugins"
  local autosug highlight
  autosug="https://github.com/zsh-users/zsh-autosuggestions"
  highlight="https://github.com/zsh-users/zsh-syntax-highlighting"
  if [[ ! -d "$CUSTOM/plugins/zsh-autosuggestions/.git" ]]; then
    log "Cloning zsh-autosuggestions..."
    git clone --depth=1 "$autosug" "$CUSTOM/plugins/zsh-autosuggestions"
  fi
  if [[ ! -d "$CUSTOM/plugins/zsh-syntax-highlighting/.git" ]]; then
    log "Cloning zsh-syntax-highlighting..."
    git clone --depth=1 "$highlight" "$CUSTOM/plugins/zsh-syntax-highlighting"
  fi
}

merge_home_zshrc() {
  local dest="$HOME/.zshrc"
  local zsh_settings="$DOTFILES/zsh/settings.zsh"
  local work final sb line
  work=$(mktemp)
  final=$(mktemp)
  trap 'rm -f "$work" "$final"' RETURN

  sb=$(printf 'source %q' "$zsh_settings")

  if [[ ! -f "$dest" ]]; then
    umask 077
    printf '%s\n' \
      'export ZSH="$HOME/.oh-my-zsh"' \
      "$sb" \
      'source $ZSH/oh-my-zsh.sh' \
      >"$dest"
    log "Created $dest (sources dotfiles zsh/settings.zsh)"
    return 0
  fi

  grep -Ev '[[:space:]]*source[[:space:]].*(/zsh/settings\.zsh|/zsh/before-omz\.zsh|/zsh/after-omz\.zsh)' \
    "$dest" | grep -Ev '^[[:space:]]*#' >"$work" || true

  local omz_done=0
  if ! grep -qE '[[:space:]]*source[[:space:]].*oh-my-zsh\.sh' "$work"; then
    {
      if ! grep -qE '^[[:space:]]*export[[:space:]]+ZSH=' "$work"; then
        printf '%s\n' 'export ZSH="$HOME/.oh-my-zsh"'
      fi
      printf '%s\n' "$sb" 'source $ZSH/oh-my-zsh.sh' ''
      cat "$work"
    } >"$final"
  else
    while IFS= read -r line || [[ -n "$line" ]]; do
      if [[ $omz_done -eq 0 && "$line" =~ source[[:space:]].*oh-my-zsh\.sh ]]; then
        printf '%s\n' "$sb" "$line"
        omz_done=1
        continue
      fi
      printf '%s\n' "$line"
    done <"$work" >"$final"
  fi

  umask 077
  cat "$final" >"$dest"
  log "Merged dotfiles into $dest (zsh/settings.zsh)"
}

bootstrap_zsh() {
  ensure_oh_my_zsh
  link_theme
  install_extra_plugins
  merge_home_zshrc
}

bootstrap_zsh

log "Done. zsh: open a new terminal or: source ~/.zshrc"
