# Rex: the macOS app (with its rex CLI linked into BIN_DIR), or on Linux the
# server and CLI from the official installer.
DESC="Rex terminal (macOS app, or Linux server and CLI)"
BINS="rex"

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

tool_verify() { have_bin rex || [ -x /usr/bin/rex ] || [ -x /usr/local/bin/rex ]; }
