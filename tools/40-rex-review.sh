# bin/rex-review plus a Claude Code Stop hook: when a turn leaves uncommitted
# changes, a Rex tab opens with tuicr on them and closes once they're committed.
DESC="Rex review tab for Claude Code changes (tuicr + Stop hook)"
REQUIRES="rex tuicr jq"
HINT="rex-review: run Claude Code inside a Rex terminal. When a turn leaves uncommitted changes, a Review tab opens with tuicr and closes once they're committed. Open one by hand with 'rex-review open'; turn off with REX_REVIEW=0."

. "$ROOT/lib/claude.sh"

HOOK_CMD="$BIN_DIR/rex-review hook"

tool_is_installed() { [ -x "$BIN_DIR/rex-review" ] && cmp -s "$ROOT/bin/rex-review" "$BIN_DIR/rex-review" && stop_hook_registered "rex-review hook"; }
tool_status() { [ -x "$BIN_DIR/rex-review" ] && echo "update or hook pending"; }
tool_verify() { [ -x "$BIN_DIR/rex-review" ]; }

tool_install() {
  install_file "$ROOT/bin/rex-review" "$BIN_DIR/rex-review" 755 || return 1
  if stop_hook_registered "rex-review hook"; then
    say "  Claude Code Stop hook already registered"
    return 0
  fi
  say "This adds a Stop hook to $CLAUDE_SETTINGS. After each Claude Code turn"
  say "that leaves uncommitted changes, it opens a Rex tab with tuicr on them."
  confirm "Register the hook?" || { warn "hook not registered; run 'rex-review open' by hand instead"; return 0; }
  add_stop_hook "$HOOK_CMD"
}

# Removes the hook, the command, its cache and the rex-review skill.
tool_uninstall() {
  if stop_hook_registered "rex-review hook"; then remove_stop_hooks "rex-review hook" || return 1; fi
  run rm -f "$BIN_DIR/rex-review"
  run rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/rex-review"
  if skill_ours; then
    run rm -f "$SKILL_DEST"
    run rmdir "$(dirname "$SKILL_DEST")" 2>/dev/null || true
  fi
}
