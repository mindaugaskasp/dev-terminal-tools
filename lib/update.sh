# How a tool was installed, its versions, and upgrading it. Sourced by both
# scripts, after lib/pm.sh. Each tool is handled by the way it was installed:
#
#   a package manager   its version and latest version   its upgrade (lib/pm/*.sh)
#   self                --version vs. the latest version the tool's own updater (SELF_UPDATE)
#   release             --version vs. the latest release download it again into BIN_DIR
#
# A tool file can replace the check with tool_check and the upgrade with tool_update.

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
  if has_hook latest_version; then hook latest_version | version_in; return; fi
  if [ -n "${LATEST_URL:-}" ]; then curl -fsSL "$LATEST_URL" 2>/dev/null | version_in; return; fi
  local repo; repo="$(upstream_repo)" || return 0
  latest_tag "$repo" 2>/dev/null | version_in
}

# The installed packages among NAMES for MANAGER.
installed_of() { # MANAGER NAMES...
  local m="$1" n out=""; shift
  [ "$*" = - ] && return 0
  for n in "$@"; do pm "$m" installed "$n" && out="$out $n"; done
  printf '%s\n' "${out# }"
}

# For a chosen tool that's already there: mark its packages as the user's, so
# removing the package that pulled it in (yazi pulls in jq, fd...) keeps it,
# and make its links (Debian's fdfind as fd).
t_keep() {
  local n
  for n in $(installed_of "$PM" $(pkg_names)); do pm "$PM" keep "$n" || true; done
  make_links
}

# How this tool was installed: "MANAGER PACKAGE" (cask, brew, apt...), "self",
# "release", or "unknown".
update_method() {
  local m n
  if [ -n "${BREW_CASK:-}" ] && have brew && cask_installed "$BREW_CASK"; then echo "cask $BREW_CASK"; return; fi
  for m in $(active_pms); do
    [ "$m" = cask ] && continue
    n="$(installed_of "$m" $(pkg_names "$m"))"
    [ -n "$n" ] && { echo "$m ${n%% *}"; return; }
  done
  [ -n "${SELF_UPDATE:-}" ] && { echo self; return; }
  local bins="${BINS:-$ID}"
  [ -n "${RELEASE:-}" ] && [ "$OS" = Linux ] && [ -x "$BIN_DIR/${bins%% *}" ] && { echo release; return; }
  echo unknown
}

# t_check: one line, tab separated: method, installed version, latest
# version, and state (current, outdated or unknown).
generic_check() {
  local method m name installed="" latest=""
  method="$(update_method)"; m="${method%% *}" name="${method#* }"
  if is_pm "$m"; then
    installed="$(pm "$m" version "$name")"
    latest="$(pm "$m" latest "$name")"
  else
    installed="$(installed_version)"
    latest="$(latest_version)"
  fi
  printf '%s\t%s\t%s\t%s\n' "$m" "${installed:--}" "${latest:--}" "$(version_state "$installed" "$latest")"
}

version_state() {
  if [ -z "$1" ] || [ -z "$2" ]; then echo unknown
  elif [ "$1" = "$2" ]; then echo current
  else echo outdated
  fi
}

t_check() { if has_hook check; then hook check; else generic_check; fi; }

# Upgrade by the same method. Returns 0 when upgraded, 1 on failure, and
# 2 when the upgrade is left to the user.
generic_update() {
  local method m name
  method="$(update_method)"; m="${method%% *}" name="${method#* }"
  if is_pm "$m"; then pm "$m" upgrade "$name"; return; fi
  case "$m" in
    self)    run sh -c "$SELF_UPDATE" ;;
    release)
      local url bins="${BINS:-$ID}"
      url="$(release_url)" || return 1
      install_release "$url" ${RELEASE_BINS:-${bins%% *}} ;;
    *) say "  don't know how $ID was installed, so it can't be upgraded here"; return 2 ;;
  esac
}

t_update() { if has_hook update; then hook update; else generic_update; fi; }
