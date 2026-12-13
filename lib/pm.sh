# The platform layer: which system this is, which package manager to use,
# and how tool fields and hooks are chosen for it. Sourced after lib/core.sh.
#
#   DISTRO       macos, or the ID in /etc/os-release (ubuntu, fedora, arch...)
#   DISTRO_LIKE  its families, from ID_LIKE (debian, rhel fedora, ...)
#   PM           the package manager: a backend in lib/pm/ (apt, dnf, brew...)
#
# A tool field or hook can be set for one platform with a suffix, and the most
# specific one wins: distro, then family, then package manager, then none.
#   PKG_ubuntu  PKG_debian  PKG_apt  PKG
#   tool_pre_install_fedora  tool_pre_install_dnf  tool_pre_install
#
# PM_ORDER says which managers to look for on Linux, first found wins; set it
# in the environment to change it (e.g. PM_ORDER="dnf apt").

PM_DIR="$ROOT/lib/pm"
PM_ORDER="${PM_ORDER:-apt dnf zypper pacman brew}"
PM_CACHE="$TMP_ROOT/pm"
mkdir -p "$PM_CACHE"

# ---------------------------------------------------------------- the platform

key() { printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_' '_'; }

DISTRO=macos DISTRO_LIKE=""
if [ "$OS" = Linux ]; then
  DISTRO=linux
  if [ -r /etc/os-release ]; then
    DISTRO="$(key "$(. /etc/os-release && printf '%s' "${ID:-linux}")")"
    for _like in $(. /etc/os-release && printf '%s' "${ID_LIKE:-}"); do
      DISTRO_LIKE="$DISTRO_LIKE $(key "$_like")"
    done
    DISTRO_LIKE="${DISTRO_LIKE# }"
  fi
fi

# ---------------------------------------------------------------- backends

PMS=""
for _f in "$PM_DIR"/*.sh; do
  case "$(basename "$_f")" in _*) continue ;; esac
  . "$_f"
  PMS="$PMS $(basename "$_f" .sh)"
done
unset _f _like

is_pm() { case " $PMS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

# pm MANAGER OPERATION ARGS...: run one backend operation, or its default.
pm() {
  local m="$1" op="$2"; shift 2
  if declare -F "${m}_$op" >/dev/null; then "${m}_$op" "$@"; return; fi
  case "$op" in
    label)   echo "$m" ;;
    setup)   if [ "$(id -u)" != 0 ]; then
               have sudo || die "sudo is needed to install packages with $m (or run as root)"
               SUDO=sudo
             fi ;;
    refresh|prepare|prepare_update|keep) return 0 ;;
    version|latest) return 0 ;;
    upgrade) say "  upgrade it with $m"; return 2 ;;
    *)       die "package manager $m has no $op step" ;;
  esac
}

# The package manager for this system. Cheap and silent; pm_setup does the
# rest (sudo, installing Homebrew) before anything is installed.
pick_pm() {
  local m
  PM=""
  if [ "$OS" = Darwin ]; then PM=brew; return 0; fi
  if [ "$USE_BREW" = 1 ] && brew_detect; then PM=brew; return 0; fi
  for m in $PM_ORDER; do
    is_pm "$m" && pm "$m" detect && { PM="$m"; return 0; }
  done
  return 1
}

PM="" SUDO=""
pick_pm || true

pm_setup() {
  [ -n "$PM" ] || die "no supported package manager found (looked for: $PM_ORDER)"
  pm "$PM" setup
}

# Commands the scripts use, as command=package. Minimal images (containers)
# may lack some; ensure_base installs those. The package names are the same
# on apt, dnf, zypper and pacman; BASE_<pm> or BASE_<distro> can extend them.
BASE="curl=curl tar=tar gzip=gzip unzip=unzip find=findutils cmp=diffutils"
ensure_base() {
  local pair missing="" list
  list="$(field_for "$PM" BASE)"
  for pair in $list; do have "${pair%%=*}" || missing="$missing ${pair#*=}"; done
  [ -z "$missing" ] && return 0
  info "Installing basics:$missing"
  pm "$PM" install $missing
}

# The managers in play: the system's, plus Homebrew (and casks) when present.
active_pms() {
  local list="$PM"
  if have brew || [ "$PM" = brew ]; then
    case " $list " in *" brew "*) ;; *) list="$list brew" ;; esac
    list="$list cask"
  fi
  printf '%s\n' "$list"
}

# Cache what's installed (and with "update", what's upgradable) once per run.
pm_prepare() {
  local m
  for m in $(active_pms); do pm "$m" prepare || true; done
  if [ "${1:-}" = update ]; then
    for m in $(active_pms); do pm "$m" prepare_update || true; done
  fi
  return 0
}

pm_labels() { # "Homebrew or apt" style list of the managers in play
  local m out=""
  for m in $(active_pms); do [ "$m" = cask ] || out="${out:+$out, }$(pm "$m" label)"; done
  printf '%s\n' "$out"
}

# ---------------------------------------------------------------- overrides

# Suffixes to try for MANAGER, most specific first: distro and family only
# apply to the system's own manager.
suffixes() {
  local m="${1:-$PM}"
  if [ "$m" = "$PM" ]; then printf '%s\n' "$DISTRO $DISTRO_LIKE $m"
  else printf '%s\n' "$m"; fi
}

# field_for MANAGER NAME: the value of NAME for that manager, most specific
# first. Returns 1 when no variant is set.
field_for() {
  local s
  for s in $(suffixes "$1"); do
    eval "[ -n \"\${${2}_$s+x}\" ]" && { eval "printf '%s\n' \"\${${2}_$s}\""; return 0; }
  done
  eval "[ -n \"\${$2+x}\" ]" && { eval "printf '%s\n' \"\${$2}\""; return 0; }
  return 1
}

# Fields that may vary by platform, resolved once when a tool file loads.
# (PKG is resolved per manager by pkg_names, since Homebrew may be a fallback.)
PLATFORM_FIELDS="DESC BINS BREW_CASK RELEASE RELEASE_REPO RELEASE_BINS LINKS REQUIRES HINT VERSION_CMD LATEST_URL SELF_UPDATE"
apply_overrides() {
  local f v
  for f in $PLATFORM_FIELDS; do
    if v="$(field_for "$PM" "$f")"; then eval "$f=\$v"; fi
  done
}

# Package names for MANAGER (default: the system's): PKG_<suffix>, else PKG,
# else the ID. "-" means the tool isn't packaged there.
pkg_names() { field_for "${1:-$PM}" PKG || printf '%s\n' "$ID"; }

# For tool files: install or check a package with the system's manager.
pkg_install()   { pm "$PM" install "$@"; }
pkg_available() { pm "$PM" available "$1"; }

# hook NAME ARGS...: run the most specific tool_NAME_<suffix>, or tool_NAME.
# has_hook NAME: whether any variant is defined.
hook_name() {
  local s
  for s in $(suffixes); do defined "tool_${1}_$s" && { echo "tool_${1}_$s"; return 0; }; done
  defined "tool_$1" && { echo "tool_$1"; return 0; }
  return 1
}
has_hook() { hook_name "$1" >/dev/null; }
hook() { local h; h="$(hook_name "$1")" || return 0; shift; "$h" "$@"; }
