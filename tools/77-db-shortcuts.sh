# Quick ways into saved harlequin connections (profiles in ~/.harlequin.toml):
#   db [NAME]             bin/db: open one, or pick with fzf
#   Cmd+Shift+O in Rex    config/rex/harlequin.lua: pick one in the command
#                         palette; it opens in a new tab
#   dbeaver-to-harlequin  bin/dbeaver-to-harlequin: copy DBeaver's connections
# Installing offers to run the DBeaver import when DBeaver's data is found.
DESC="Open saved DB connections (Cmd+Shift+O, db); DBeaver import"
REQUIRES="harlequin"
HINT="db-shortcuts: Cmd+Shift+O in Rex or 'db' in a terminal opens a saved connection; 'dbeaver-to-harlequin' imports DBeaver's."

DB_CMDS="db dbeaver-to-harlequin"
REX_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/rex"
REX_INIT="${REX_CONFIG:-$REX_DIR/init.lua}"
REX_MOD="$REX_DIR/dev-terminal-tools/harlequin.lua"
REX_LINE='require("dev-terminal-tools.harlequin").setup{}  -- added by dev-terminal-tools (db-shortcuts)'

rex_wanted()   { have rex; }
cmds_current() { local c; for c in $DB_CMDS; do same_file "$ROOT/bin/$c" "$BIN_DIR/$c" || return 1; done; }
rex_loaded()   { grep -qsF 'require("dev-terminal-tools.harlequin")' "$REX_INIT"; }
rex_current()  { ! rex_wanted || { same_file "$ROOT/config/rex/harlequin.lua" "$REX_MOD" && rex_loaded; }; }

tool_is_installed() { cmds_current && rex_current; }
tool_status() { [ -x "$BIN_DIR/db" ] && echo "update pending"; return 0; }
tool_verify() { [ "$DRY_RUN" = 1 ] || [ -x "$BIN_DIR/db" ]; }

rex_reload() { run rex config reload >/dev/null 2>&1 || warn "run 'rex config reload' (or restart Rex) for Cmd+Shift+O"; }

tool_install() {
  local c
  for c in $DB_CMDS; do install_file "$ROOT/bin/$c" "$BIN_DIR/$c" 755 || return 1; done
  if rex_wanted && ! rex_current; then
    install_file "$ROOT/config/rex/harlequin.lua" "$REX_MOD" || return 1
    if ! rex_loaded; then
      say "${DIM}+ add the Cmd+Shift+O action to $REX_INIT$RST"
      [ "$DRY_RUN" = 1 ] || { mkdir -p "$(dirname "$REX_INIT")" && printf '\n%s\n' "$REX_LINE" >> "$REX_INIT"; } || return 1
    fi
    rex_reload
  fi
  offer_dbeaver_import
}

# Offered once per install, when DBeaver has connections that aren't copied yet.
offer_dbeaver_import() {
  [ "$DRY_RUN" = 1 ] && return 0
  local preview
  preview="$("$BIN_DIR/dbeaver-to-harlequin" --dry-run 2>/dev/null)" || return 0
  printf '%s\n' "$preview" | grep -q '^  + ' || return 0
  say "  DBeaver connections found:"
  printf '%s\n' "$preview" | grep -E '^  [+-] ' | sed 's/^/  /'
  confirm "  Copy them into ~/.harlequin.toml (passwords stay out)?" || { say "  skipped; run dbeaver-to-harlequin any time"; return 0; }
  "$BIN_DIR/dbeaver-to-harlequin" | grep -vE '^  [+=-] ' | sed 's/^/  /'
}

tool_check() {
  local state=current
  tool_is_installed || state=outdated
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() {
  local c
  for c in $DB_CMDS; do cmds_current || install_file "$ROOT/bin/$c" "$BIN_DIR/$c" 755 || return 1; done
  if rex_wanted && ! rex_current; then
    install_file "$ROOT/config/rex/harlequin.lua" "$REX_MOD" || return 1
    rex_loaded || { [ "$DRY_RUN" = 1 ] || printf '\n%s\n' "$REX_LINE" >> "$REX_INIT"; }
    rex_reload
  fi
}

# Your ~/.harlequin.toml stays: it holds your connections.
tool_uninstall() {
  local c
  for c in $DB_CMDS; do run rm -f "$BIN_DIR/$c"; done
  if rex_loaded; then
    say "${DIM}+ remove the Cmd+Shift+O action from $REX_INIT$RST"
    if [ "$DRY_RUN" != 1 ]; then
      grep -vF 'require("dev-terminal-tools.harlequin")' "$REX_INIT" > "$REX_INIT.tmp" && mv -f "$REX_INIT.tmp" "$REX_INIT" || return 1
    fi
  fi
  if [ -f "$REX_MOD" ]; then
    run rm -f "$REX_MOD"
    run rmdir "$(dirname "$REX_MOD")" 2>/dev/null || true
    have rex && rex_reload
  fi
  return 0
}
