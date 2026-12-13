# Homebrew formulae: macOS, and on Linux when asked (--brew) or as a fallback.
brew_label()  { echo Homebrew; }
brew_detect() { have brew; }
brew_setup() {
  have brew && return 0
  local p
  for p in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    [ -x "$p" ] && { eval "$("$p" shellenv)"; return 0; }
  done
  warn "Homebrew is not installed."
  confirm "Install Homebrew from https://brew.sh now?" || die "Homebrew is required here"
  run /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  [ "$DRY_RUN" = 1 ] && return 0
  for p in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    [ -x "$p" ] && { eval "$("$p" shellenv)"; return 0; }
  done
  die "Homebrew installed, but brew was not found"
}
brew_available() { return 0; }   # brew install reports a missing formula itself
brew_install()   { run brew install "$@"; }

# What's installed and outdated, cached once per run (formulae and casks).
brew_prepare() {
  have brew || return 0
  brew list --formula --versions > "$PM_CACHE/brew-formula" 2>/dev/null || true
  brew list --cask --versions > "$PM_CACHE/brew-cask" 2>/dev/null || true
}
brew_prepare_update() {
  have brew || return 0
  say "${DIM}+ brew update$RST"
  brew update --quiet >/dev/null 2>&1 || warn "brew update failed; using the package lists it already has"
  brew outdated --formula --verbose > "$PM_CACHE/brew-outdated-formula" 2>/dev/null || true
  # --greedy includes casks that update themselves, such as claude-code.
  brew outdated --cask --greedy --verbose > "$PM_CACHE/brew-outdated-cask" 2>/dev/null || true
}
brew_list_has() { # KIND NAME
  [ -f "$PM_CACHE/brew-$1" ] || brew_prepare
  grep "^$2 " "$PM_CACHE/brew-$1" >/dev/null 2>&1
}
brew_list_version() { grep "^$2 " "$PM_CACHE/brew-$1" 2>/dev/null | awk '{print $NF}'; }
brew_list_latest() { # KIND NAME: from "name (old) < new" or "name (old) != new"
  local line; line="$(grep "^$2 " "$PM_CACHE/brew-outdated-$1" 2>/dev/null || true)"
  if [ -n "$line" ]; then printf '%s\n' "${line##* }"; else brew_list_version "$1" "$2"; fi
}

brew_installed() { brew_list_has formula "$1"; }
brew_version()   { brew_list_version formula "$1"; }
brew_latest()    { brew_list_latest formula "$1"; }
brew_upgrade()   { run brew upgrade "$1"; }
brew_remove()    { run brew uninstall "$@"; }
