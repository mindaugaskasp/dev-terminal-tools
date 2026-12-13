# Checking installed tools for newer versions, and upgrading them.
# Sourced by install.sh. Each tool is checked by the way it was installed:
#
#   brew / cask   Homebrew's outdated list         brew upgrade
#   apt, dnf      the package manager's upgrades   upgrade that package
#   pacman        pacman -Qu                       reported only: Arch upgrades
#                                                  the whole system (pacman -Syu)
#   self          --version vs. the latest version the tool's own updater (SELF_UPDATE)
#   release       --version vs. the latest release download it again into BIN_DIR
#
# A tool file can replace the check with tool_check and the upgrade with tool_update.

UPD_CACHE="$TMP_ROOT/update"

# What Homebrew has installed, cached once per run so update_method is quick.
prepare_lists() {
  mkdir -p "$UPD_CACHE"
  : > "$UPD_CACHE/formula"; : > "$UPD_CACHE/cask"
  if have brew; then
    brew list --formula --versions > "$UPD_CACHE/formula" 2>/dev/null || true
    brew list --cask --versions > "$UPD_CACHE/cask" 2>/dev/null || true
  fi
  return 0
}

# Fill the caches once per run, in the parent shell, so each tool's check is quick.
prepare_update() {
  mkdir -p "$UPD_CACHE"
  : > "$UPD_CACHE/outdated-formula"; : > "$UPD_CACHE/outdated-cask"; : > "$UPD_CACHE/upgradable"
  if have brew; then
    say "${DIM}+ brew update$RST"
    brew update --quiet >/dev/null 2>&1 || warn "brew update failed; using the package lists it already has"
    brew outdated --formula --verbose > "$UPD_CACHE/outdated-formula" 2>/dev/null || true
    # --greedy includes casks that update themselves, such as claude-code.
    brew outdated --cask --greedy --verbose > "$UPD_CACHE/outdated-cask" 2>/dev/null || true
  fi
  prepare_lists
  case "$PM" in
    apt)
      run $SUDO apt-get update -qq || true
      apt list --upgradable 2>/dev/null | sed -n 's#^\([^/]*\)/[^ ]* \([^ ]*\) .*#\1 \2#p' > "$UPD_CACHE/upgradable" ;;
    pacman)
      if have checkupdates; then checkupdates > "$UPD_CACHE/upgradable" 2>/dev/null || true
      else pacman -Qu > "$UPD_CACHE/upgradable" 2>/dev/null || true; fi ;;
  esac
  return 0
}

# ---------------------------------------------------------------- versions (run via in_tool)

# First version-looking number in a text: 1.2 or 1.2.3...
version_in() { grep -Eo '[0-9]+(\.[0-9]+)+' | head -n 1; }

# The installed version, from VERSION_CMD or "<first BIN> --version".
installed_version() {
  local bins="${BINS:-$ID}" cmd
  cmd="${VERSION_CMD:-${bins%% *} --version}"
  eval "$cmd" 2>&1 | version_in
}

# GitHub repository for the latest version: RELEASE_REPO, or the one in RELEASE.
upstream_repo() {
  if [ -n "${RELEASE_REPO:-}" ]; then printf '%s\n' "$RELEASE_REPO"; return; fi
  case "${RELEASE:-}" in https://github.com/*)
    printf '%s\n' "$RELEASE" | sed -E 's#https://github.com/([^/]+/[^/]+)/.*#\1#'; return ;;
  esac
  return 1
}

# The latest version: tool_latest_version, else LATEST_URL (a page holding the
# version), else the latest GitHub release.
latest_version() {
  if defined tool_latest_version; then tool_latest_version | version_in; return; fi
  if [ -n "${LATEST_URL:-}" ]; then curl -fsSL "$LATEST_URL" 2>/dev/null | version_in; return; fi
  local repo; repo="$(upstream_repo)" || return 0
  latest_tag "$repo" 2>/dev/null | version_in
}

brew_formula() { local n="${PKG_brew-${PKG-$ID}}"; printf '%s\n' "${n%% *}"; }

pkg_installed() {
  case "$PM" in
    apt)    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep 'install ok installed' >/dev/null ;;
    dnf)    rpm -q "$1" >/dev/null 2>&1 ;;
    pacman) pacman -Q "$1" >/dev/null 2>&1 ;;
    *)      return 1 ;;
  esac
}

# A chosen tool that apt installed only as another package's dependency (yazi
# pulls in jq, fd, ripgrep...) is marked as wanted, so removing that package
# later doesn't take it away too.
t_keep() {
  [ "$PM" = apt ] && [ "$(pkg_names)" != - ] || return 0
  local n
  for n in $(pkg_names); do
    if apt-mark showauto "$n" 2>/dev/null | grep -x "$n" >/dev/null; then
      run $SUDO apt-mark manual "$n" >/dev/null || true
    fi
  done
  return 0
}

# How this tool was installed: "brew NAME", "cask NAME", "apt NAME", "dnf NAME",
# "pacman NAME", "self", "release", or "unknown".
update_method() {
  local n
  if [ -n "${BREW_CASK:-}" ] && grep "^$BREW_CASK " "$UPD_CACHE/cask" >/dev/null 2>&1; then
    echo "cask $BREW_CASK"; return
  fi
  n="$(brew_formula)"
  if [ "$n" != - ] && grep "^$n " "$UPD_CACHE/formula" >/dev/null 2>&1; then echo "brew $n"; return; fi
  if [ "$PM" != brew ] && [ "$(pkg_names)" != - ]; then
    for n in $(pkg_names); do pkg_installed "$n" && { echo "$PM $n"; return; }; done
  fi
  [ -n "${SELF_UPDATE:-}" ] && { echo self; return; }
  local bins="${BINS:-$ID}"
  [ -n "${RELEASE:-}" ] && [ "$OS" = Linux ] && [ -x "$BIN_DIR/${bins%% *}" ] && { echo release; return; }
  echo unknown
}

# t_check: one line, tab separated: method, installed version, latest
# version, and state (current, outdated or unknown).
generic_check() {
  local method name installed="" latest="" line
  method="$(update_method)"; name="${method#* }"
  case "$method" in
    brew\ *|cask\ *)
      local list=formula outdated=outdated-formula
      case "$method" in cask\ *) list=cask outdated=outdated-cask ;; esac
      installed="$(grep "^$name " "$UPD_CACHE/$list" | awk '{print $NF}')"
      line="$(grep "^$name " "$UPD_CACHE/$outdated" || true)"
      if [ -n "$line" ]; then latest="${line##* }"; else latest="$installed"; fi ;;
    apt\ *)
      installed="$(dpkg-query -W -f='${Version}' "$name" 2>/dev/null)"
      line="$(grep "^$name " "$UPD_CACHE/upgradable" || true)"
      if [ -n "$line" ]; then latest="${line##* }"; else latest="$installed"; fi ;;
    dnf\ *)
      installed="$(rpm -q --qf '%{VERSION}-%{RELEASE}' "$name" 2>/dev/null)"
      line="$(dnf -q check-upgrade "$name" 2>/dev/null | awk -v n="$name" 'index($1, n".") == 1 {print $2; exit}')"
      latest="${line:-$installed}" ;;
    pacman\ *)
      installed="$(pacman -Q "$name" 2>/dev/null | awk '{print $2}')"
      line="$(grep "^$name " "$UPD_CACHE/upgradable" || true)"
      if [ -n "$line" ]; then latest="${line##* }"; else latest="$installed"; fi ;;
    *)
      installed="$(installed_version)"
      latest="$(latest_version)" ;;
  esac
  printf '%s\t%s\t%s\t%s\n' "${method%% *}" "${installed:--}" "${latest:--}" "$(version_state "$installed" "$latest")"
}

version_state() {
  if [ -z "$1" ] || [ -z "$2" ]; then echo unknown
  elif [ "$1" = "$2" ]; then echo current
  else echo outdated
  fi
}

t_check() { if defined tool_check; then tool_check; else generic_check; fi; }

# Upgrade by the same method. Returns 0 when upgraded, 1 on failure, and
# 2 when the upgrade is left to the user.
generic_update() {
  local method name
  method="$(update_method)"; name="${method#* }"
  case "$method" in
    brew\ *)   run brew upgrade "$name" ;;
    cask\ *)   run brew upgrade --cask --greedy "$name" ;;
    apt\ *)    run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install --only-upgrade -y -qq "$name" ;;
    dnf\ *)    run $SUDO dnf upgrade -y -q "$name" ;;
    pacman\ *) say "  Arch upgrades the whole system at once: sudo pacman -Syu"; return 2 ;;
    self)      run sh -c "$SELF_UPDATE" ;;
    release)
      local url bins="${BINS:-$ID}"
      url="$(release_url)" || return 1
      install_release "$url" ${RELEASE_BINS:-${bins%% *}} ;;
    *) say "  don't know how $ID was installed, so it can't be upgraded here"; return 2 ;;
  esac
}

t_update() { if defined tool_update; then tool_update; else generic_update; fi; }
