# Template for a tool file. Copy it to tools/NN-ID.sh, where NN orders the
# menu and ID is the tool's name (e.g. tools/55-lazygit.sh). Files starting
# with _ are ignored.
#
# A tool file is sourced in its own subshell. These variables are available:
#   ID        the tool's ID          ROOT     the repository
#   OS        Darwin or Linux        PM       the package manager: apt, dnf, zypper,
#   ARCH      x86_64 or aarch64                 pacman or brew (a backend in lib/pm/)
#   GOARCH    amd64 or arm64         DISTRO   macos, or os-release ID: ubuntu, fedora...
#   DISTRO_LIKE  its families (os-release ID_LIKE): debian, rhel fedora, suse...
#   BIN_DIR   where release binaries and links go (default ~/.local/bin)
# and the helpers: say, warn, run, have, have_bin, confirm, install_release,
# safe_link, install_file (lib/core.sh); pkg_available, pkg_install, and
# pm MANAGER OPERATION ARGS... for any backend (lib/pm.sh).
#
# Platform variants: any field or hook below can be set for one platform by
# adding a suffix, and the most specific one wins:
#   distro (PKG_ubuntu) > family (PKG_debian) > package manager (PKG_apt) > none (PKG)
# e.g. PKG_suse="-", or tool_pre_install_apt() { ... } to add an APT repository.
#
# Every field is optional except DESC. Most tools need only DESC, and the
# rest is worked out: install package ID with the package manager, and call
# the tool installed when the command ID exists.

DESC="One line for the menu"

# Commands that show the tool is installed; any one is enough. Default: ID.
#BINS="tool tool-alt"

# Package names. PKG applies everywhere; a suffixed PKG overrides it (see
# above). Several names are tried in order (first available wins). "-" means
# the tool isn't packaged there. Default: ID.
#PKG="tool"
#PKG_apt="tool-utils"
#PKG_ubuntu="tool-ubuntu"   # beats PKG_apt on Ubuntu (and on distros like it)
#PKG_dnf="-"
#PKG_brew="tool"            # Homebrew, on macOS and as the Linux fallback
#BREW_CASK="tool-app"       # macOS: install this cask instead of a formula

# Linux fallback when no package exists and Homebrew isn't installed: a
# release archive (.tar.gz or .zip). Placeholders: {arch} (x86_64/aarch64),
# {goarch} (amd64/arm64), {tag} and {version} (latest release of RELEASE_REPO,
# with and without the leading v).
#RELEASE="https://github.com/OWNER/REPO/releases/latest/download/tool-{arch}-unknown-linux-gnu.tar.gz"
#RELEASE_REPO="OWNER/REPO"
#RELEASE_BINS="tool"        # binaries to copy into BIN_DIR. Default: first of BINS

# LINKS="name=target": when command name is missing and target exists,
# link BIN_DIR/name to target (e.g. Debian's fdfind as fd).
#LINKS="tool=tool-alt"

# Updating (make update). How a tool was installed is detected: a package
# manager, SELF_UPDATE, or a RELEASE download. These refine it:
#VERSION_CMD="tool version"   # prints the installed version. Default: "<first BIN> --version"
#LATEST_URL="https://..."     # page holding the latest version. Default: latest GitHub
#                             # release of RELEASE_REPO, or of the repository in RELEASE
#SELF_UPDATE="tool update"    # the tool's own updater, used when no package manager owns it

# Platforms the tool exists on; elsewhere it's hidden. Words: macos, linux,
# or a distro, family or package manager. Default: everywhere.
#ONLY_ON="macos"

# Tools this one needs. They're selected with it and installed first.
#REQUIRES="jq"

# A next step shown after it installs.
#HINT="tool: run 'tool --init' once"

# Hooks, for anything the fields can't express. Each returns non-zero on failure.
#tool_is_installed() { ... }  # replaces the BINS check
#tool_status()       { ... }  # menu text when not fully installed, e.g. "skill missing"
#tool_pre_install()  { ... }  # runs before the install, e.g. add a package repository
#tool_install()      { ... }  # replaces the package/release install
#tool_post_install() { ... }  # runs after it, e.g. write a config file
#tool_verify()       { ... }  # replaces the BINS check after installing
#tool_uninstall()    { ... }  # replaces the default uninstall (by how it was installed);
#                             # return 2 to leave it to the user (generic_uninstall stays callable)
#tool_check()        { ... }  # replaces the update check; prints
#                             # "method<TAB>installed<TAB>latest<TAB>current|outdated|unknown"
#tool_update()       { ... }  # replaces the upgrade; return 2 to leave it to the user
#                             # (generic_check and generic_update stay callable)
