# Claude Code from its official installer. The rex-review skill for it is part
# of the rex-review-agent-skill tool.
DESC="Claude Code agent"
BINS="claude"
BREW_CASK="claude-code"     # only to recognise a Homebrew install when updating
SELF_UPDATE="claude update"
LATEST_URL="https://downloads.claude.ai/claude-code-releases/latest"
HINT="claude: run 'claude' in a project folder and sign in."

. "$ROOT/lib/claude.sh"

tool_is_installed() { have_claude; }
tool_verify() { have_claude; }

# Official installer (https://code.claude.com/docs): installs into ~/.local/bin
# for the current user and must not run under sudo.
tool_install() { run bash -c "curl -fsSL https://claude.ai/install.sh | bash"; }

# A Homebrew install goes through Homebrew. The official installer's copy is
# ~/.local/bin/claude, a link into ~/.local/share/claude. Settings and history
# in ~/.claude stay.
tool_uninstall() {
  local bin="$HOME/.local/bin/claude" data="$HOME/.local/share/claude"
  case "$(update_method)" in brew\ *|cask\ *) generic_uninstall; return ;; esac
  if [ -L "$bin" ] && case "$(readlink "$bin")" in "$data"/*) true ;; *) false ;; esac; then
    run rm -f "$bin"
    run rm -rf "$data"
    say "  kept your settings and history in $CLAUDE_DIR"
    return 0
  fi
  say "  Claude Code at $(command -v claude) wasn't installed by Homebrew or the official installer; remove it by hand"
  return 2
}

