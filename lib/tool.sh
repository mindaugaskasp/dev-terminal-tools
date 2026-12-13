# Loading tool files and the generic install steps. Sourced by install.sh.
#
# A tool is one file, tools/NN-ID.sh: NN orders the menu, ID names the tool.
# The fields and hooks a tool file can set are documented in tools/_TEMPLATE.sh.

TOOLS_DIR="$ROOT/tools"

# tool_ids: every tool ID, in menu order. Files starting with _ are skipped.
file_id() {
  local id; id="$(basename "$1" .sh)"
  case "$id" in [0-9]*-*) id="${id#*-}" ;; esac   # drop the NN- ordering prefix
  printf '%s\n' "$id"
}

tool_ids() {
  local f
  for f in "$TOOLS_DIR"/*.sh; do
    case "$(basename "$f")" in _*) continue ;; esac
    file_id "$f"
  done
}

tool_file() {
  local f
  for f in "$TOOLS_DIR"/*.sh; do
    case "$(basename "$f")" in _*) continue ;; esac
    [ "$(file_id "$f")" = "$1" ] && { printf '%s\n' "$f"; return 0; }
  done
  return 1
}

# in_tool ID CMD...: load a tool file in a subshell and run CMD there, so one
# tool's fields and hooks never leak into another's.
in_tool() {
  local id="$1"; shift
  (
    ID="$id"
    # shellcheck disable=SC1090
    . "$(tool_file "$id")" || exit 1
    "$@"
  )
}

defined() { declare -F "$1" >/dev/null; }

# ---------------------------------------------------------------- generic steps (run via in_tool)

bins_present() {
  local b
  for b in ${BINS:-$ID}; do have_bin "$b" && return 0; done
  return 1
}

t_installed() { if defined tool_is_installed; then tool_is_installed; else bins_present; fi; }

# One line of metadata: description, requirements and status, tab separated.
t_meta() {
  local status=""
  if t_installed; then status=installed
  elif defined tool_status; then status="$(tool_status || true)"
  fi
  printf '%s\t%s\t%s\n' "${DESC:-}" "${REQUIRES:-}" "$status"
}

t_hint() { [ -n "${HINT:-}" ] && printf '  %s\n' "$HINT"; return 0; }

# Package names for this package manager: PKG_<pm>, else PKG, else the ID.
# "-" means the tool isn't packaged there.
pkg_names() {
  local var="PKG_$PM"
  eval "printf '%s\n' \"\${$var-\${PKG-\$ID}}\""
}

# Expand {arch}, {goarch}, {tag} and {version} in RELEASE.
release_url() {
  local url="$RELEASE" tag=""
  case "$url" in *"{tag}"*|*"{version}"*)
    [ -n "${RELEASE_REPO:-}" ] || { warn "$ID: RELEASE uses {tag} but RELEASE_REPO is not set"; return 1; }
    tag="$(latest_tag "$RELEASE_REPO")" || return 1 ;;
  esac
  printf '%s\n' "$url" | sed -e "s#{arch}#$ARCH#g" -e "s#{goarch}#$GOARCH#g" \
                              -e "s#{tag}#$tag#g" -e "s#{version}#${tag#v}#g"
}

# The default install: a package from PM; on Linux, then Homebrew if it is
# installed, then the RELEASE archive.
generic_install() {
  local names name
  if [ "$PM" = brew ] && [ "$OS" = Darwin ] && [ -n "${BREW_CASK:-}" ]; then
    run brew install --cask "$BREW_CASK"; return
  fi
  names="$(pkg_names)"
  if [ "$names" != "-" ]; then
    for name in $names; do
      if pkg_available "$name"; then pkg_install "$name"; return; fi
    done
  fi
  [ "$OS" = Linux ] || { warn "$ID: no package for $PM"; return 1; }
  if [ "$PM" != brew ] && have brew && [ "${PKG_brew-x}" != "-" ]; then
    run brew install "${PKG_brew:-${PKG:-$ID}}"; return
  fi
  if [ -n "${RELEASE:-}" ]; then
    local url bins="${BINS:-$ID}"
    url="$(release_url)" || return 1
    install_release "$url" ${RELEASE_BINS:-${bins%% *}}; return
  fi
  warn "$ID: no $PM package, no Homebrew, and no release download"
  return 1
}

# LINKS="bat=batcat": when bat is missing and batcat exists, link bat to it.
make_links() {
  local pair name target
  for pair in ${LINKS:-}; do
    name="${pair%%=*}" target="${pair#*=}"
    if ! have_bin "$name" && have "$target"; then safe_link "$(command -v "$target")" "$name"; fi
  done
  return 0
}

t_install() {
  if defined tool_pre_install; then tool_pre_install || return 1; fi
  if defined tool_install; then tool_install || return 1; else generic_install || return 1; fi
  make_links
  if defined tool_post_install; then tool_post_install || return 1; fi
  return 0
}

# After an install, check the tool is really there.
t_verify() {
  [ "$DRY_RUN" = 1 ] && return 0
  hash -r 2>/dev/null || true
  if defined tool_verify; then tool_verify; else bins_present; fi \
    || { warn "$ID: install reported success, but it isn't found"; return 1; }
}

t_uninstall() {
  defined tool_uninstall || die "$ID has no uninstall step; remove it with your package manager"
  tool_uninstall
}
