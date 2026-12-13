# keys (bin/keys): prints the shortcuts and commands set up here. It reads the
# live config files (Rex's init.lua and hotkey, yazi's keymap.toml, your
# harlequin connections) each time, so a changed key shows up at once.
DESC="keys: cheat sheet of every shortcut, read from your configs"
HINT="keys: run 'keys' to see your shortcuts, or 'keys rex', 'keys yazi', 'keys db'..."

tool_is_installed() { same_file "$ROOT/bin/keys" "$BIN_DIR/keys"; }
tool_status() { [ -x "$BIN_DIR/keys" ] && echo "update pending"; return 0; }
tool_install() { install_file "$ROOT/bin/keys" "$BIN_DIR/keys" 755; }
tool_verify() { [ "$DRY_RUN" = 1 ] || [ -x "$BIN_DIR/keys" ]; }
tool_check() {
  local state=current
  tool_is_installed || state=outdated
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() { tool_install; }
tool_uninstall() { run rm -f "$BIN_DIR/keys"; }
