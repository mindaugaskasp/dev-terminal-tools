# zypper: openSUSE and SUSE.
zypper_label()     { echo zypper; }
zypper_detect()    { have zypper; }
zypper_refresh()   { run $SUDO zypper -n -q refresh; }
zypper_available() { zypper -n -q search -x -t package "$1" >/dev/null 2>&1; }
zypper_install()   { run $SUDO zypper -n -q install "$@"; }
zypper_installed() { rpm -q "$1" >/dev/null 2>&1; }
zypper_version()   { rpm -q --qf '%{VERSION}-%{RELEASE}' "$1" 2>/dev/null; }
zypper_prepare_update() {
  zypper -n -q list-updates 2>/dev/null | awk -F'|' 'NF >= 5 {gsub(/ /, "", $3); gsub(/ /, "", $5); print $3, $5}' \
    > "$PM_CACHE/zypper-upgradable"
}
zypper_latest() {
  local line; line="$(grep "^$1 " "$PM_CACHE/zypper-upgradable" 2>/dev/null || true)"
  if [ -n "$line" ]; then printf '%s\n' "${line##* }"; else zypper_version "$1"; fi
}
zypper_upgrade() { run $SUDO zypper -n -q update "$1"; }
# Without --clean-deps: zypper can't mark a package as wanted, so cleaning
# dependencies could take another chosen tool with it.
zypper_remove()  { run $SUDO zypper -n -q remove "$@"; }
