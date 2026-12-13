# Claude Code helpers for tool files: settings.json edits and the rex-review
# skill. Sourced by the tool files that need them.

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CLAUDE_SETTINGS="${CLAUDE_SETTINGS:-$CLAUDE_DIR/settings.json}"
SKILL_SRC="$ROOT/claude/skills/rex-review/SKILL.md"
SKILL_DEST="$CLAUDE_DIR/skills/rex-review/SKILL.md"
SKILL_MARK="Installed by dev-terminal-tools"

have_claude() { have_bin claude || [ -x "$HOME/.local/bin/claude" ]; }

# The skill is current when the installed copy matches the repository's.
skill_current() { [ ! -f "$SKILL_SRC" ] || same_file "$SKILL_SRC" "$SKILL_DEST"; }
skill_ours() { [ -f "$SKILL_DEST" ] && grep -q "$SKILL_MARK" "$SKILL_DEST"; }

# stop_hook_registered PATTERN: a Stop hook whose command contains PATTERN exists.
stop_hook_registered() {
  [ -f "$CLAUDE_SETTINGS" ] || return 1
  if have jq; then
    jq -e --arg p "$1" '[.hooks.Stop[]?.hooks[]?.command // "" | select(contains($p))] | length > 0' \
      "$CLAUDE_SETTINGS" >/dev/null 2>&1
  else
    grep -q "$1" "$CLAUDE_SETTINGS"
  fi
}

# edit_settings JQ_ARGS...: apply a jq filter to the Claude Code settings.
# Writes only when the result is valid JSON and differs, keeps the previous
# version as settings.json.bak-dev-terminal-tools, and rewrites the file in
# place so a symlink (e.g. from a dotfiles repo) and its mode survive.
edit_settings() {
  have jq || { warn "jq is needed to edit $CLAUDE_SETTINGS"; return 1; }
  if [ "$DRY_RUN" = 1 ]; then say "${DIM}+ edit $CLAUDE_SETTINGS with jq$RST"; return 0; fi
  mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [ -s "$CLAUDE_SETTINGS" ] || echo '{}' > "$CLAUDE_SETTINGS"
  local tmp="$TMP_ROOT/settings.json"
  jq "$@" "$CLAUDE_SETTINGS" > "$tmp" 2>/dev/null && jq -e . "$tmp" >/dev/null 2>&1 \
    || { warn "$CLAUDE_SETTINGS is not valid JSON, or the edit failed; left unchanged"; return 1; }
  same_file "$tmp" "$CLAUDE_SETTINGS" && return 0
  cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak-dev-terminal-tools"
  cat "$tmp" > "$CLAUDE_SETTINGS"
  say "  updated $CLAUDE_SETTINGS (previous version: $CLAUDE_SETTINGS.bak-dev-terminal-tools)"
}

add_stop_hook() { # COMMAND
  edit_settings --arg cmd "$1" '
    .hooks = (.hooks // {}) |
    .hooks.Stop = ((.hooks.Stop // []) + [{"hooks": [{"type": "command", "command": $cmd, "timeout": 10}]}])'
}

remove_stop_hooks() { # PATTERN
  edit_settings --arg p "$1" '
    if .hooks.Stop then
      .hooks.Stop |= (map(.hooks |= map(select((.command // "") | contains($p) | not)))
                      | map(select((.hooks | length) > 0)))
      | if (.hooks.Stop | length) == 0 then del(.hooks.Stop) else . end
      | if (.hooks | length) == 0 then del(.hooks) else . end
    else . end'
}
