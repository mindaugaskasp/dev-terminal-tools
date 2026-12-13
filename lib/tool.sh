# Loading tool files and the generic install steps. Sourced after lib/pm.sh.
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
    apply_overrides
    "$@"
  )
}

# ---------------------------------------------------------------- generic steps (run via in_tool)

bins_present() {
  local b
  for b in ${BINS:-$ID}; do have_bin "$b" && return 0; done
  return 1
}

t_installed() { if has_hook is_installed; then hook is_installed; else bins_present; fi; }

# One line of metadata: description, requirements and status, tab separated.
# ONLY_ON="macos": the tool exists only on these platforms. Words: macos,
# linux, or a distro, family or package manager (ubuntu, debian, apt...).
t_applies() {
  [ -n "${ONLY_ON:-}" ] || return 0
  local w
  for w in $ONLY_ON; do
    case "$w" in
      macos) [ "$OS" = Darwin ] && return 0 ;;
      linux) [ "$OS" = Linux ] && return 0 ;;
      *)     case " $DISTRO $DISTRO_LIKE $PM " in *" $w "*) return 0 ;; esac ;;
    esac
  done
  return 1
}

t_meta() {
  t_applies || { printf 'SKIP\n'; return 0; }
  local status=""
  if t_installed; then status=installed
  elif has_hook status; then status="$(hook status || true)"
  fi
  printf '%s\t%s\t%s\n' "${DESC:-}" "${REQUIRES:-}" "$status"
}

t_hint() { [ -n "${HINT:-}" ] && printf '  %s\n' "$HINT"; return 0; }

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

# The default install: a cask on macOS when BREW_CASK is set; else a package
# from the system's manager; on Linux, then Homebrew if it's installed, then
# the RELEASE archive.
generic_install() {
  local names name
  if [ "$OS" = Darwin ] && [ -n "${BREW_CASK:-}" ]; then pm cask install "$BREW_CASK"; return; fi
  names="$(pkg_names)"
  if [ "$names" != "-" ]; then
    for name in $names; do
      if pm "$PM" available "$name"; then pm "$PM" install "$name"; return; fi
    done
  fi
  [ "$OS" = Linux ] || { warn "$ID: no package for $PM"; return 1; }
  names="$(pkg_names brew)"
  if [ "$PM" != brew ] && have brew && [ "$names" != "-" ]; then
    pm brew install "${names%% *}"; return
  fi
  if [ -n "${RELEASE:-}" ]; then
    local url bins="${BINS:-$ID}"
    url="$(release_url)" || return 1
    install_release "$url" ${RELEASE_BINS:-${bins%% *}}; return
  fi
  warn "$ID: no $(pm "$PM" label) package, no Homebrew, and no release download"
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

# What a tool is and how it would be installed here (make help TOOL).
t_info() {
  local status names route bins="${BINS:-$ID}"
  status="$(t_meta | cut -f3)"
  if has_hook install; then route="its own install step, in tools/$(basename "$(tool_file "$ID")")"
  elif [ "$OS" = Darwin ] && [ -n "${BREW_CASK:-}" ]; then route="Homebrew cask $BREW_CASK"
  else
    names="$(pkg_names)"
    if [ "$names" != - ]; then route="$(pm "$PM" label) package: $(printf '%s' "$names" | sed 's/ / or /g')"; fi
    if [ "$OS" = Linux ]; then
      names="$(pkg_names brew)"
      [ "$names" != - ] && route="${route:+$route; else }Homebrew ${names%% *}, if Homebrew is installed"
      [ -n "${RELEASE:-}" ] && route="${route:+$route; else }the release download into $BIN_DIR"
    fi
  fi
  printf '%s%s%s  %s\n' "$B" "$ID" "$RST" "${DESC:-}"
  printf '  %-12s %s\n' status "${status:-not installed}" \
    platform "$DISTRO${DISTRO_LIKE:+ ($DISTRO_LIKE)}, ${PM:-no package manager}"
  # Tools with their own installed check may provide no command at all.
  if [ -n "${BINS:-}" ] || ! has_hook is_installed; then printf '  %-12s %s\n' commands "$bins"; fi
  printf '  %-12s %s\n' installs "${route:-nothing for this platform}"
  [ -n "${REQUIRES:-}" ] && printf '  %-12s %s\n' requires "$REQUIRES"
  [ -n "${LINKS:-}" ]    && printf '  %-12s %s\n' links "$LINKS"
  [ -n "${HINT:-}" ]     && printf '  %-12s %s\n' "next step" "${HINT#*: }"
  printf '  %-12s %s\n' file "tools/$(basename "$(tool_file "$ID")")"
}

t_install() {
  hook pre_install || return 1
  if has_hook install; then hook install || return 1; else generic_install || return 1; fi
  make_links
  hook post_install || return 1
  return 0
}

# After an install, check the tool is really there.
t_verify() {
  [ "$DRY_RUN" = 1 ] && return 0
  hash -r 2>/dev/null || true
  if has_hook verify; then hook verify; else bins_present; fi \
    || { warn "$ID: install reported success, but it isn't found"; return 1; }
}
