# A global hotkey for Rex on macOS: ctrl+` (the ~ key) shows Rex from any app, or hides it
# when it's in front. Rex's own key bindings only work while Rex is in front,
# so a small helper (macos/rex-hotkey.swift) registers the key with macOS and
# runs from a LaunchAgent. It needs no Accessibility permission.
DESC="Global ctrl+\` hotkey (the ~ key): show or hide Rex from any app"
ONLY_ON="macos"
REQUIRES="rex"
HOTKEY="${REX_HOTKEY:-ctrl+grave}"   # ctrl and the ~/` key, no shift; several keys: space-separated
HINT="rex-hotkey: press ctrl+\` (the ~ key) anywhere to show or hide Rex. Another key: REX_HOTKEY=ctrl+shift+space make install rex-hotkey."

HK_SRC="$ROOT/macos/rex-hotkey.swift"
HK_BIN="$BIN_DIR/rex-hotkey"
HK_LABEL="com.dev-terminal-tools.rex-hotkey"
HK_PLIST="$HOME/Library/LaunchAgents/$HK_LABEL.plist"
HK_LOG="$HOME/Library/Logs/rex-hotkey.log"
# The source the installed binary was built from, to know when to rebuild.
HK_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dev-terminal-tools/rex-hotkey.swift"
HK_DOMAIN="gui/$(id -u)"

# Restarted only if it crashes: a key another app owns exits with an error
# (see the log) instead of retrying forever.
plist_text() {
  cat <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$HK_LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$HK_BIN</string>$(for k in $HOTKEY; do printf '<string>%s</string>' "$k"; done)</array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>Crashed</key><true/></dict>
  <key>StandardErrorPath</key><string>$HK_LOG</string>
</dict>
</plist>
PLIST
}

built_current() { [ -x "$HK_BIN" ] && same_file "$HK_SRC" "$HK_STATE"; }
plist_current() { [ -f "$HK_PLIST" ] && [ "$(plist_text)" = "$(cat "$HK_PLIST")" ]; }
running()       { launchctl print "$HK_DOMAIN/$HK_LABEL" 2>/dev/null | grep -q 'state = running'; }

tool_is_installed() { built_current && plist_current && running; }
tool_status() { [ -x "$HK_BIN" ] && echo "update pending"; return 0; }

tool_install() {
  if ! built_current; then
    xcrun --find swiftc >/dev/null 2>&1 || { warn "rex-hotkey needs the Swift compiler: xcode-select --install"; return 1; }
    run xcrun swiftc -O -swift-version 5 -o "$TMP_ROOT/rex-hotkey" "$HK_SRC" || return 1
    run mkdir -p "$BIN_DIR"
    run install -m 755 "$TMP_ROOT/rex-hotkey" "$HK_BIN.tmp" && run mv -f "$HK_BIN.tmp" "$HK_BIN" || return 1
    install_file "$HK_SRC" "$HK_STATE" || return 1
  fi
  if ! plist_current; then
    run mkdir -p "$(dirname "$HK_PLIST")" "$(dirname "$HK_LOG")"
    say "${DIM}+ write $HK_PLIST$RST"
    if [ "$DRY_RUN" != 1 ]; then plist_text > "$HK_PLIST.tmp" && mv -f "$HK_PLIST.tmp" "$HK_PLIST" || return 1; fi
  fi
  # (Re)start it, so a new binary or key takes effect.
  run launchctl bootout "$HK_DOMAIN/$HK_LABEL" 2>/dev/null || true
  run launchctl bootstrap "$HK_DOMAIN" "$HK_PLIST"
}

tool_verify() {
  [ "$DRY_RUN" = 1 ] && return 0
  sleep 1
  running || { warn "rex-hotkey isn't running; see $HK_LOG"; tail -n 3 "$HK_LOG" 2>/dev/null; return 1; }
}

tool_check() {
  local state=current
  { built_current && plist_current && running; } || state=outdated
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() { tool_install && tool_verify; }

tool_uninstall() {
  run launchctl bootout "$HK_DOMAIN/$HK_LABEL" 2>/dev/null || true
  run rm -f "$HK_PLIST" "$HK_BIN" "$HK_STATE"
  return 0
}
