# Claude Code from its official installer, then the global rex-review skill.
DESC="Claude Code agent, plus the global rex-review skill"
BINS="claude"
HINT="claude: run 'claude' in a project folder and sign in. With the rex-review skill, Claude opens a Review tab in Rex when work is ready."

. "$ROOT/lib/claude.sh"

tool_is_installed() { have_claude && skill_current; }
tool_status() {
  have_claude || return 0
  if [ -f "$SKILL_DEST" ]; then echo "installed, skill update pending"; else echo "installed, skill missing"; fi
}
tool_verify() { have_claude; }

tool_install() {
  if have_claude; then
    say "  Claude Code is already installed"
  else
    # Official installer (https://code.claude.com/docs): installs into
    # ~/.local/bin for the current user and must not run under sudo.
    run bash -c "curl -fsSL https://claude.ai/install.sh | bash" || return 1
  fi
  install_skill
}

# The skill tells Claude to open a tuicr Review tab in Rex when work is ready.
install_skill() {
  [ -f "$SKILL_SRC" ] || return 0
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
