# dnf: Fedora, RHEL and their derivatives.
dnf_detect()    { have dnf; }
dnf_available() { dnf -q info "$1" >/dev/null 2>&1; }
dnf_install()   { run $SUDO dnf install -y -q "$@"; }
dnf_installed() { rpm -q "$1" >/dev/null 2>&1; }
dnf_version()   { rpm -q --qf '%{VERSION}-%{RELEASE}' "$1" 2>/dev/null; }
dnf_latest() {
  local v
  v="$(dnf -q check-upgrade "$1" 2>/dev/null | awk -v n="$1" 'index($1, n".") == 1 {print $2; exit}')"
  printf '%s\n' "${v:-$(dnf_version "$1")}"
}
dnf_upgrade()   { run $SUDO dnf upgrade -y -q "$1"; }
# dnf also removes the dependencies only these packages needed.
dnf_remove()    { run $SUDO dnf remove -y -q "$@"; }
# Installed as another package's dependency: mark as the user's (dnf5, then dnf4).
dnf_keep() {
  [ "$(dnf -q repoquery --installed --qf '%{reason}' "$1" 2>/dev/null | head -n 1)" = Dependency ] || return 0
  run $SUDO dnf -q mark user "$1" >/dev/null 2>&1 || run $SUDO dnf -q mark install "$1" >/dev/null
}
