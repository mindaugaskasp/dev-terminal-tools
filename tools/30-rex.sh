# Rex: the macOS app (with its rex CLI linked into BIN_DIR), or on Linux the
# server and CLI from the official installer.
DESC="Rex terminal (macOS app, or Linux server and CLI)"
BINS="rex"
BREW_CASK="rex-app"   # recognises a Homebrew install when updating; tool_install below does the install

REX_APP="/Applications/Rex.app"
REX_APP_CLI="$REX_APP/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"

tool_install() {
  if [ "$OS" = Darwin ]; then
    if [ ! -d "$REX_APP" ]; then
      [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ] || { warn "Rex needs macOS 15 or later"; return 1; }
      run brew install --cask rex-app || return 1
    fi
    have rex || safe_link "$REX_APP_CLI" rex
  else
    # https://www.superlogical.com/rex/docs/linux/installation: adds the Rex
    # package repository. Without sudo, --user installs only the binary.
    local opt=""
    [ "$(id -u)" != 0 ] && ! have sudo && opt="-s -- --user"
    run sh -c "curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh $opt"
  fi
}

# On macOS, an app not installed with Homebrew updates itself; Homebrew still
# knows the latest version. On Linux the rex package updates like any other.
app_unmanaged() { [ "$OS" = Darwin ] && ! grep "^rex-app " "$UPD_CACHE/cask" >/dev/null 2>&1; }

tool_check() {
  app_unmanaged || { generic_check; return; }
  local installed latest
  installed="$(defaults read "$REX_APP/Contents/Info" CFBundleShortVersionString 2>/dev/null)"
  latest="$(brew info --cask --json=v2 rex-app 2>/dev/null | jq -r '.casks[0].version' 2>/dev/null | cut -d, -f1)"
  printf 'app\t%s\t%s\t%s\n' "${installed:--}" "${latest:--}" "$(version_state "$installed" "$latest")"
}

tool_update() {
  app_unmanaged || { generic_update; return; }
  say "  Rex.app updates itself: in Rex, choose Check for Updates"
  return 2
}

# On macOS, an app not installed with Homebrew is left for the user to move to
# the Trash; the CLI link this script made goes either way.
tool_uninstall() {
  if [ "$OS" = Darwin ] && [ -L "$BIN_DIR/rex" ] && [ "$(readlink "$BIN_DIR/rex")" = "$REX_APP_CLI" ]; then
    run rm -f "$BIN_DIR/rex"
  fi
  app_unmanaged || { generic_uninstall; return; }
  [ -d "$REX_APP" ] || return 0
  say "  $REX_APP wasn't installed by Homebrew; quit Rex and move it to the Trash yourself"
  return 2
}

tool_verify() { have_bin rex || [ -x /usr/bin/rex ] || [ -x /usr/local/bin/rex ]; }
