# The rex-review command, a Claude Code Stop hook and the global rex-review
# skill: when a turn leaves uncommitted changes, a Rex tab opens with tuicr on
# them and closes once they're committed.
DESC="Rex review tab for Claude Code (tuicr, Stop hook, skill)"
REQUIRES="rex tuicr jq"
HINT="rex-review-agent-skill: run Claude Code inside a Rex terminal. When a turn leaves uncommitted changes, a Review tab opens with tuicr and closes once they're committed. Open one by hand with 'rex-review open'; turn off with REX_REVIEW=0."

. "$ROOT/lib/claude.sh"

HOOK_CMD="$BIN_DIR/rex-review hook"

cmd_current() { same_file "$ROOT/bin/rex-review" "$BIN_DIR/rex-review"; }
# The skill is wanted when Claude Code is installed and the skill folder isn't
# someone else's.
skill_ok() { ! have_claude || skill_current || { [ -f "$SKILL_DEST" ] && ! skill_ours; }; }

tool_is_installed() { cmd_current && stop_hook_registered "rex-review hook" && skill_ok; }
tool_status() {
  [ -x "$BIN_DIR/rex-review" ] || return 0
  if ! cmd_current; then echo "update pending"
  elif ! stop_hook_registered "rex-review hook"; then echo "hook missing"
  elif skill_ours; then echo "skill update pending"
  else echo "skill missing"; fi
}
tool_verify() { [ -x "$BIN_DIR/rex-review" ]; }

tool_install() {
  install_file "$ROOT/bin/rex-review" "$BIN_DIR/rex-review" 755 || return 1
  install_hook
  install_skill
}

install_hook() {
  if stop_hook_registered "rex-review hook"; then say "  Claude Code Stop hook already registered"; return 0; fi
  say "This adds a Stop hook to $CLAUDE_SETTINGS. After each Claude Code turn"
  say "that leaves uncommitted changes, it opens a Rex tab with tuicr on them."
  confirm "Register the hook?" || { warn "hook not registered; run 'rex-review open' by hand instead"; return 0; }
  add_stop_hook "$HOOK_CMD"
}

# The skill tells Claude to open a tuicr Review tab in Rex when work is ready.
# Only with Claude Code installed; a skill this script didn't write stays.
install_skill() {
  have_claude || { say "  Claude Code isn't installed; skipped the skill"; return 0; }
  if skill_current; then say "  rex-review skill already installed"; return 0; fi
  if [ -f "$SKILL_DEST" ] && ! skill_ours; then
    warn "$SKILL_DEST exists and wasn't installed by this script; leaving it alone"
    return 0
  fi
  if skill_ours; then
    say "  updating the rex-review skill to this repository's version"
  else
    say "The rex-review skill tells Claude Code to open a tuicr Review tab in Rex"
    say "when a piece of work is ready for you to review. It is installed for every"
    say "project, in $CLAUDE_DIR/skills/rex-review."
    confirm "Install the rex-review skill for Claude Code?" || { say "  skipped the skill"; return 0; }
  fi
  install_file "$SKILL_SRC" "$SKILL_DEST"
}

# Updating copies this repository's versions of the command and the skill.
tool_check() {
  local state=current
  cmd_current || state=outdated
  if skill_ours && ! skill_current; then state="outdated (skill)"; fi
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() {
  cmd_current || install_file "$ROOT/bin/rex-review" "$BIN_DIR/rex-review" 755 || return 1
  if skill_ours && ! skill_current; then install_file "$SKILL_SRC" "$SKILL_DEST"; fi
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
  return 0
}
