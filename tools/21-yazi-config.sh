# A yazi layout with no parent-folder column and a wide preview: the
# ratio in config/yazi/yazi.toml, copied to yazi's config folder.
DESC="yazi layout: no parent column, 70% preview"
REQUIRES="yazi"
HINT="yazi-config: the layout is in $(printf '%s' "${YAZI_CONFIG_HOME:-$HOME/.config/yazi}")/yazi.toml; change ratio there to taste."

CFG_SRC="$ROOT/config/yazi/yazi.toml"
CFG_DEST="${YAZI_CONFIG_HOME:-$HOME/.config/yazi}/yazi.toml"
# A copy of what was installed, to tell this script's file from your edits.
CFG_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dev-terminal-tools/yazi.toml"

cfg_ours()    { [ -f "$CFG_DEST" ] && same_file "$CFG_DEST" "$CFG_STATE"; }   # installed here, unedited
cfg_current() { cfg_ours && same_file "$CFG_SRC" "$CFG_DEST"; }

# A yazi.toml you wrote or edited is yours: it counts as installed and is
# never changed or removed.
tool_is_installed() { cfg_current || { [ -f "$CFG_DEST" ] && ! cfg_ours; }; }
tool_status()       { cfg_ours && echo "update pending"; return 0; }
tool_verify()       { [ -f "$CFG_DEST" ]; }

put_cfg() {
  install_file "$CFG_SRC" "$CFG_DEST" || return 1
  install_file "$CFG_SRC" "$CFG_STATE"
}

tool_install() {
  if [ -f "$CFG_DEST" ] && ! cfg_ours; then
    warn "$CFG_DEST is yours; leaving it alone. For this layout, set:  [mgr] ratio = [0, 3, 7]"
    return 0
  fi
  put_cfg
}

tool_check() {
  local state=current
  cfg_ours && ! cfg_current && state=outdated
  printf 'repo\t-\t-\t%s\n' "$state"
}
tool_update() { put_cfg; }

tool_uninstall() {
  if ! cfg_ours; then say "  $CFG_DEST is yours (written or edited by you); leaving it"; return 2; fi
  run rm -f "$CFG_DEST" "$CFG_STATE"
  run rmdir "$(dirname "$CFG_DEST")" 2>/dev/null || true
  return 0
}
