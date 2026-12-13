# Removing installed tools. Sourced by uninstall.sh, after lib/update.sh,
# whose update_method says how each tool was installed. Removal goes the same
# way: Homebrew, the system package manager, or deleting the downloaded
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

# Packages apt would autoremove now, one per line, sorted.
apt_unneeded() { apt-get -s autoremove 2>/dev/null | sed -n 's/^Remv \([^ ]*\) .*/\1/p' | sort; }

# apt-get remove PKGS, plus the dependencies that removal left unneeded (e.g.
# imagemagick-6.q16, which holds convert). Packages that were unneeded before
# are left alone, so this is not a system-wide autoremove.
apt_remove() {
  local before="$TMP_ROOT/apt-before" after="$TMP_ROOT/apt-after" extra
  apt_unneeded > "$before"
  run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq "$@" || return 1
  [ "$DRY_RUN" = 1 ] && return 0
  apt_unneeded > "$after"
  extra="$(comm -13 "$before" "$after" | tr '\n' ' ')"
  [ -z "$extra" ] || run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq $extra
}

pm_label() { if [ "$PM" = brew ]; then echo Homebrew; else echo "Homebrew, $PM"; fi; }

generic_uninstall() {
  local method name n pkgs="" bins="${BINS:-$ID}"
  method="$(update_method)"; name="${method#* }"
  case "$method" in
    cask\ *) run brew uninstall --cask "$name" || return 1 ;;
    brew\ *) run brew uninstall "$name" || return 1 ;;
    apt\ *|dnf\ *|pacman\ *)
      for n in $(pkg_names); do pkg_installed "$n" && pkgs="$pkgs $n"; done
      case "$PM" in
        apt)    apt_remove $pkgs ;;
        dnf)    run $SUDO dnf remove -y -q $pkgs ;;              # removes unneeded dependencies too
        pacman) run $SUDO pacman -Rs --noconfirm $pkgs ;;        # -s: and their unneeded dependencies
      esac || return 1 ;;
    *)
      if ! remove_bins; then
        say "  $ID at $(command -v "${bins%% *}" 2>/dev/null || echo '?') wasn't installed by $(pm_label) or this script; remove it by hand"
        return 2
      fi ;;
  esac
  remove_links
}

t_uninstall() { if defined tool_uninstall; then tool_uninstall; else generic_uninstall; fi; }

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
