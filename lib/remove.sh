# Removing installed tools. Sourced by uninstall.sh, after lib/update.sh,
# whose update_method says how each tool was installed. Removal goes the same
# way: that package manager's remove (lib/pm/*.sh), or deleting the downloaded
# binaries from BIN_DIR. A tool file can replace it with tool_uninstall.
#
# Steps return 0 when the tool was removed, 1 on failure, and 2 when the
# removal is left to the user.

# The binaries a release download put in BIN_DIR. Links aren't touched.
remove_bins() {
  local b bins="${BINS:-$ID}" n=0
  for b in ${RELEASE_BINS:-${bins%% *}}; do
    if [ -f "$BIN_DIR/$b" ] && [ ! -L "$BIN_DIR/$b" ]; then run rm -f "$BIN_DIR/$b"; n=$((n + 1)); fi
  done
  [ "$n" -gt 0 ]
}

# Links from LINKS="bat=batcat" left pointing at nothing.
remove_links() {
  local pair link
  for pair in ${LINKS:-}; do
    link="$BIN_DIR/${pair%%=*}"
    [ "$DRY_RUN" = 1 ] && [ -L "$link" ] && { run rm -f "$link"; continue; }
    if [ -L "$link" ] && [ ! -e "$link" ]; then run rm -f "$link"; fi
  done
  return 0
}

generic_uninstall() {
  local method m bins="${BINS:-$ID}" pkgs
  method="$(update_method)"; m="${method%% *}"
  if is_pm "$m"; then
    # Every installed name for that manager, e.g. both 7zip and p7zip-full.
    if [ "$m" = cask ]; then pkgs="$BREW_CASK"; else pkgs="$(installed_of "$m" $(pkg_names "$m"))"; fi
    pm "$m" remove $pkgs || return 1
  elif ! remove_bins; then
    say "  $ID at $(command -v "${bins%% *}" 2>/dev/null || echo '?') wasn't installed by $(pm_labels) or this script; remove it by hand"
    return 2
  fi
  remove_links
}

t_uninstall() { if has_hook uninstall; then hook uninstall; else generic_uninstall; fi; }

# After removal, say if the command is still found, e.g. a second copy.
t_gone() {
  [ "$DRY_RUN" = 1 ] && return 0
  hash -r 2>/dev/null || true
  local b
  for b in ${BINS:-$ID}; do
    have "$b" && { warn "$ID: $(command -v "$b") is still there"; return 1; }
  done
  return 0
}
