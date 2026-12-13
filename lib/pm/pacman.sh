# pacman: Arch and its derivatives.
pacman_detect()    { have pacman; }
# Fresh containers have no package database yet.
pacman_refresh() {
  if [ -z "$(ls -A /var/lib/pacman/sync 2>/dev/null)" ]; then run $SUDO pacman -Sy --noconfirm; fi
  return 0
}
pacman_available() { pacman -Si "$1" >/dev/null 2>&1; }
pacman_install()   { run $SUDO pacman -S --needed --noconfirm "$@"; }
pacman_installed() { pacman -Q "$1" >/dev/null 2>&1; }
pacman_version()   { pacman -Q "$1" 2>/dev/null | awk '{print $2}'; }
pacman_prepare_update() {
  if have checkupdates; then checkupdates > "$PM_CACHE/pacman-upgradable" 2>/dev/null || true
  else pacman -Qu > "$PM_CACHE/pacman-upgradable" 2>/dev/null || true; fi
}
pacman_latest() {
  local line; line="$(grep "^$1 " "$PM_CACHE/pacman-upgradable" 2>/dev/null || true)"
  if [ -n "$line" ]; then printf '%s\n' "${line##* }"; else pacman_version "$1"; fi
}
# Arch doesn't support upgrading single packages (partial upgrades).
pacman_upgrade() { say "  Arch upgrades the whole system at once: sudo pacman -Syu"; return 2; }
# -s: and the dependencies only these packages needed.
pacman_remove()  { run $SUDO pacman -Rs --noconfirm "$@"; }
pacman_keep() {
  if pacman -Qdq "$1" >/dev/null 2>&1; then run $SUDO pacman -D --asexplicit "$1" >/dev/null; fi
}
