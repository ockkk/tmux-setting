#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TMUX_CONF_SOURCE="$SCRIPT_DIR/.tmux.conf"
TMUX_CONF_TARGET="$HOME/.tmux.conf"

log() {
  printf '[bootstrap] %s\n' "$*"
}

fail() {
  printf '[bootstrap] ERROR: %s\n' "$*" >&2
  exit 1
}

require_macos() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    fail "이 스크립트는 macOS 기준으로 작성되었습니다."
  fi
}

ensure_tmux() {
  if command -v tmux >/dev/null 2>&1; then
    log "tmux already installed: $(tmux -V)"
    return
  fi

  if ! command -v brew >/dev/null 2>&1; then
    fail "tmux가 없고 Homebrew도 없습니다. 먼저 Homebrew를 설치하세요."
  fi

  log "Installing tmux via Homebrew..."
  brew install tmux
  log "Installed tmux: $(tmux -V)"
}

install_im_select() {
  local arch url bin_dir
  arch="$(uname -m)"

  if [[ "$arch" == "arm64" ]]; then
    url="https://raw.githubusercontent.com/daipeihust/im-select/master/macOS/out/apple/im-select"
    bin_dir="/opt/homebrew/bin"
  else
    url="https://raw.githubusercontent.com/daipeihust/im-select/master/macOS/out/intel/im-select"
    bin_dir="/usr/local/bin"
  fi

  mkdir -p "$bin_dir"
  curl -fsSL "$url" -o "$bin_dir/im-select"
  chmod 755 "$bin_dir/im-select"

  log "Installed im-select to $bin_dir/im-select"
}

install_tmux_plugins() {
  local base="$HOME/.config/tmux/plugins"
  mkdir -p "$base"

  clone_or_pull "https://github.com/catppuccin/tmux.git" "$base/catppuccin/tmux"
  clone_or_pull "https://github.com/tmux-plugins/tmux-cpu.git" "$base/tmux-plugins/tmux-cpu"
  clone_or_pull "https://github.com/tmux-plugins/tmux-battery.git" "$base/tmux-plugins/tmux-battery"
}

clone_or_pull() {
  local repo="$1"
  local dst="$2"

  if [[ -d "$dst/.git" ]]; then
    log "Updating plugin: $dst"
    git -C "$dst" pull --ff-only >/dev/null || log "Skipped update (non-fast-forward): $dst"
    return
  fi

  mkdir -p "$(dirname "$dst")"
  log "Cloning plugin: $repo -> $dst"
  git clone --depth 1 "$repo" "$dst" >/dev/null
}

backup_tmux_conf_if_needed() {
  if [[ -e "$TMUX_CONF_TARGET" || -L "$TMUX_CONF_TARGET" ]]; then
    local backup="${TMUX_CONF_TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
    if cp -p "$TMUX_CONF_TARGET" "$backup" 2>/dev/null; then
      log "Backed up existing ~/.tmux.conf -> $backup"
    else
      log "Could not create backup (continuing): ~/.tmux.conf"
    fi
    rm -f "$TMUX_CONF_TARGET"
  fi
}

write_embedded_tmux_conf() {
  cat > "$TMUX_CONF_TARGET" <<'TMUX_CONF'
set -g default-terminal "tmux-256color"
# Pass modified keys (e.g. Shift+Enter) through tmux in Ghostty.
set -g extended-keys always
set -gu terminal-features
set -as terminal-features ",xterm-ghostty:extkeys"
set -g mouse on
set -g history-limit 50000
set -g base-index 1
setw -g pane-base-index 1
set -g renumber-windows on

# --- input method auto switch (C-a) ---
set -g prefix None
set -gu prefix2
unbind C-b
unbind -T prefix M-a
bind C-a send-prefix
set -g @prefix_armed 0
bind-key -n C-a run-shell '(/opt/homebrew/bin/im-select com.apple.keylayout.ABC || /usr/local/bin/im-select com.apple.keylayout.ABC) >/dev/null 2>&1' \; set -g @prefix_armed 1 \; switch-client -T prefix
# prefix table is used once and then returns to root
set-hook -g after-bind-key 'if-shell -F "#{&&:#{==:#{client_key_table},prefix},#{==:#{@prefix_armed},0}}" "switch-client -T root" "set -g @prefix_armed 0"'
# --- end ---

set -g set-titles on
set -g set-titles-string "#S:#W"
set -g status on
set -g status-interval 5
set -g status-justify centre
set -g status-position bottom
set -g display-time 2000
set -g escape-time 10
set -g mode-keys vi

# Theme & appearance
set -g @catppuccin_flavor "mocha"
set -g @catppuccin_window_status_style "rounded"

# Plugin loads (run only when cloned)
if-shell "[ -f ~/.config/tmux/plugins/catppuccin/tmux/catppuccin.tmux ]" \
  "run ~/.config/tmux/plugins/catppuccin/tmux/catppuccin.tmux"

set -g status-right-length 100
set -g status-left-length 100
set -g status-left ""
set -g status-right "#{E:@catppuccin_status_application}"
set -agF status-right "#{E:@catppuccin_status_cpu}"
set -ag status-right "#{E:@catppuccin_status_session}"
set -ag status-right "#{E:@catppuccin_status_uptime}"
set -agF status-right "#{E:@catppuccin_status_battery}"

if-shell "[ -f ~/.config/tmux/plugins/tmux-plugins/tmux-cpu/cpu.tmux ]" \
  "run ~/.config/tmux/plugins/tmux-plugins/tmux-cpu/cpu.tmux"
if-shell "[ -f ~/.config/tmux/plugins/tmux-plugins/tmux-battery/battery.tmux ]" \
  "run ~/.config/tmux/plugins/tmux-plugins/tmux-battery/battery.tmux"

bind r source-file ~/.tmux.conf \; display-message "tmux config reloaded"
bind c new-window -c "#{pane_current_path}"
bind | split-window -h -c "#{pane_current_path}"
bind - split-window -v -c "#{pane_current_path}"

# Auto-balance panes when layout changes
set-hook -g after-split-window "select-layout -E"
set-hook -g after-kill-pane "select-layout -E"
bind = select-layout -E

bind -n M-h select-pane -L
bind -n M-j select-pane -D
bind -n M-k select-pane -U
bind -n M-l select-pane -R
bind -r H resize-pane -L 2
bind -r J resize-pane -D 2
bind -r K resize-pane -U 2
bind -r L resize-pane -R 2
bind -n C-p previous-window
bind -n C-n next-window
bind -T copy-mode-vi v send -X begin-selection
bind -T copy-mode-vi y send -X copy-pipe-and-cancel "pbcopy"
TMUX_CONF
}

install_tmux_conf() {
  local current_link
  current_link="$(readlink "$TMUX_CONF_TARGET" 2>/dev/null || true)"

  if [[ -f "$TMUX_CONF_SOURCE" ]]; then
    if [[ "$current_link" == "$TMUX_CONF_SOURCE" ]]; then
      log "~/.tmux.conf already linked to template"
      return
    fi

    backup_tmux_conf_if_needed
    ln -s "$TMUX_CONF_SOURCE" "$TMUX_CONF_TARGET"
    log "Linked ~/.tmux.conf -> $TMUX_CONF_SOURCE"
    return
  fi

  backup_tmux_conf_if_needed
  write_embedded_tmux_conf
  log "Wrote ~/.tmux.conf from embedded template"
}

configure_ghostty_keybinds() {
  local cfg="$HOME/Library/Application Support/com.mitchellh.ghostty/config"
  mkdir -p "$(dirname "$cfg")"
  touch "$cfg"

  if grep -Eq '^keybind[[:space:]]*=[[:space:]]*super\+a=' "$cfg"; then
    perl -0pi -e 's/^keybind\s*=\s*super\+a=.*$/keybind = super+a=text:\\x01/m' "$cfg"
  else
    printf '\n# tmux prefix: map Command+a to Ctrl+a\nkeybind = super+a=text:\x01\n' >> "$cfg"
  fi

  if grep -Eq '^keybind[[:space:]]*=[[:space:]]*shift\+enter=' "$cfg"; then
    perl -0pi -e 's/^keybind\s*=\s*shift\+enter=.*$/keybind = shift+enter=text:\\x0a/m' "$cfg"
  else
    printf '\n# send LF on Shift+Enter inside tmux\nkeybind = shift+enter=text:\x0a\n' >> "$cfg"
  fi

  log "Updated Ghostty keybinds in $cfg"
}

reload_tmux_if_running() {
  if tmux ls >/dev/null 2>&1; then
    tmux source-file "$TMUX_CONF_TARGET"
    log "Reloaded tmux config in running server"
  else
    log "No running tmux server. Config will apply on next tmux start."
  fi
}

main() {
  require_macos
  ensure_tmux
  install_im_select
  install_tmux_plugins
  install_tmux_conf
  configure_ghostty_keybinds
  reload_tmux_if_running

  log "Done."
  log "If Ghostty is open, press Cmd+Shift+, (reload config) or restart Ghostty."
}

main "$@"
