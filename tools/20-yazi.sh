DESC="Terminal file manager with file previews"
PKG_dnf="-"   # Fedora only has an unofficial COPR
RELEASE="https://github.com/sxyazi/yazi/releases/latest/download/yazi-{arch}-unknown-linux-gnu.zip"
RELEASE_BINS="yazi ya"
HINT="yazi: run 'yazi'. To cd into the folder you quit in, add the 'y' shell wrapper: https://yazi-rs.github.io/docs/quick-start#shell-wrapper"

# yazi needs `file` to detect file types.
tool_pre_install() {
  [ "$OS" = Linux ] || return 0
  have file || pkg_install file
}

# On apt, its official repository: https://yazi-rs.github.io/docs/installation
tool_pre_install_apt() {
  tool_pre_install || return 1
  if ! pkg_available yazi && [ ! -f /etc/apt/sources.list.d/yazi.list ]; then
    info "Adding the official yazi APT repository"
    run sh -c "curl -fsSL https://yazi-rs.github.io/builds/yazi-keyring.gpg | $SUDO tee /usr/share/keyrings/yazi-keyring.gpg >/dev/null" || return 1
    run sh -c "echo 'deb [signed-by=/usr/share/keyrings/yazi-keyring.gpg] https://yazi-rs.github.io/builds/ stable main' | $SUDO tee /etc/apt/sources.list.d/yazi.list >/dev/null" || return 1
    run $SUDO apt-get update -qq
  fi
}
