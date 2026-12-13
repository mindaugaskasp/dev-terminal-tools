# apt: Debian, Ubuntu and their derivatives.
apt_detect()    { have apt-get; }
apt_refresh()   { run $SUDO apt-get update -qq; }
# No grep -q: it exits at the first match, apt-cache then fails on the closed
# pipe, and pipefail would report the package as missing.
apt_available() { apt-cache show --no-all-versions "$1" 2>/dev/null | grep '^Package:' >/dev/null; }
apt_install()   { run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@"; }
apt_installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep 'install ok installed' >/dev/null; }
apt_version()   { dpkg-query -W -f='${Version}' "$1" 2>/dev/null; }

apt_prepare_update() {
  run $SUDO apt-get update -qq || true
  apt list --upgradable 2>/dev/null | sed -n 's#^\([^/]*\)/[^ ]* \([^ ]*\) .*#\1 \2#p' > "$PM_CACHE/apt-upgradable"
}
apt_latest() {
  local line; line="$(grep "^$1 " "$PM_CACHE/apt-upgradable" 2>/dev/null || true)"
  if [ -n "$line" ]; then printf '%s\n' "${line##* }"; else apt_version "$1"; fi
}
apt_upgrade() { run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install --only-upgrade -y -qq "$1"; }

# Packages apt would autoremove now, one per line, sorted.
apt_unneeded() { apt-get -s autoremove 2>/dev/null | sed -n 's/^Remv \([^ ]*\) .*/\1/p' | sort; }

# Remove PKGs, plus the dependencies that removal left unneeded (e.g.
# imagemagick-6.q16, which holds convert). Packages that were unneeded before
# are left alone, so this is not a system-wide autoremove.
apt_remove() {
  local before="$PM_CACHE/apt-before" after="$PM_CACHE/apt-after" extra
  apt_unneeded > "$before"
  run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq "$@" || return 1
  [ "$DRY_RUN" = 1 ] && return 0
  apt_unneeded > "$after"
  extra="$(comm -13 "$before" "$after" | tr '\n' ' ')"
  [ -z "$extra" ] || run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq $extra
}

# yazi's package pulls in jq, fd, ripgrep...: mark them as wanted so removing
# yazi later keeps them.
apt_keep() {
  if apt-mark showauto "$1" 2>/dev/null | grep -x "$1" >/dev/null; then
    run $SUDO apt-mark manual "$1" >/dev/null
  fi
}
