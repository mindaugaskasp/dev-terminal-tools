# yazi settings from config/yazi/: a layout with no parent-folder column and
# a wide preview (yazi.toml), and T to maximize the preview (keymap.toml,
# with the official toggle-pane plugin).
DESC="yazi layout: no parent column, 70% preview; T maximizes the preview"
REQUIRES="yazi"
HINT="yazi-config: settings are in ${YAZI_CONFIG_HOME:-~/.config/yazi}; in yazi, T maximizes or restores the preview."

CFG_FILES="yazi.toml keymap.toml"
CFG_SRC="$ROOT/config/yazi"
CFG_DIR="${YAZI_CONFIG_HOME:-$HOME/.config/yazi}"
# Copies of what was installed, to tell this script's files from your edits.
# (Same folder the first version used, so its yazi.toml is still recognised.)
CFG_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dev-terminal-tools"
PLUGIN="yazi-rs/plugins:toggle-pane"

# Per file: ours (installed here, unedited), current (ours and up to date),
# or yours (written or edited by you: never changed or removed).
ours()    { [ -f "$CFG_DIR/$1" ] && same_file "$CFG_DIR/$1" "$CFG_STATE/$1"; }
current() { ours "$1" && same_file "$CFG_SRC/$1" "$CFG_DIR/$1"; }
yours()   { [ -f "$CFG_DIR/$1" ] && ! ours "$1"; }
plugin_present() { [ -d "$CFG_DIR/plugins/toggle-pane.yazi" ]; }

all_done() {
  local f
  for f in $CFG_FILES; do current "$f" || yours "$f" || return 1; done
  plugin_present || yours keymap.toml
}

tool_is_installed() { all_done; }
tool_status() {
  local f
  for f in $CFG_FILES; do ours "$f" && { echo "update pending"; return 0; }; done
  return 0
}
tool_verify() { [ "$DRY_RUN" = 1 ] || [ -f "$CFG_DIR/yazi.toml" ]; }

put() {
  install_file "$CFG_SRC/$1" "$CFG_DIR/$1" || return 1
  install_file "$CFG_SRC/$1" "$CFG_STATE/$1"
}

tool_install() {
  local f
  # The plugin first: the keymap's T needs it.
  if ! plugin_present && ! yours keymap.toml; then
    if have ya; then
      if run env YAZI_CONFIG_HOME="$CFG_DIR" ya pkg add "$PLUGIN"; then
        [ "$DRY_RUN" = 1 ] || { mkdir -p "$CFG_STATE" && : > "$CFG_STATE/yazi-plugin-added"; }
      else
        warn "couldn't add the toggle-pane plugin"
      fi
    else
      warn "ya (yazi's package manager) not found; skipped the toggle-pane plugin"
    fi
  fi
  for f in $CFG_FILES; do
    if yours "$f"; then
      say "  $CFG_DIR/$f is yours; leaving it (this repository's version: config/yazi/$f)"
    elif [ "$f" = keymap.toml ] && ! plugin_present && [ "$DRY_RUN" != 1 ]; then
      warn "skipped keymap.toml: its T needs the toggle-pane plugin"
    elif ! current "$f"; then
      put "$f" || return 1
    fi
  done
}

tool_check() {
  local state=current
  all_done || state=outdated
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() { tool_install; }

# Removes only this script's unedited files, and the plugin it added.
tool_uninstall() {
  local f kept=""
  for f in $CFG_FILES; do
    if ours "$f"; then run rm -f "$CFG_DIR/$f" "$CFG_STATE/$f"
    elif [ -f "$CFG_DIR/$f" ]; then kept="$kept $f"; fi
  done
  if [ -f "$CFG_STATE/yazi-plugin-added" ] && have ya; then
    run env YAZI_CONFIG_HOME="$CFG_DIR" ya pkg delete "$PLUGIN" && run rm -f "$CFG_STATE/yazi-plugin-added"
    # ya keeps package.toml with empty lists; drop it when no package is left.
    if [ -f "$CFG_DIR/package.toml" ] && ! grep -q 'use *=' "$CFG_DIR/package.toml"; then run rm -f "$CFG_DIR/package.toml"; fi
  fi
  run rmdir "$CFG_DIR/plugins" 2>/dev/null || true
  run rmdir "$CFG_DIR" 2>/dev/null || true
  [ -z "$kept" ] || { say "  kept your own:$kept"; return 2; }
  return 0
}
