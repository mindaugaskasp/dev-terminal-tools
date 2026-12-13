# Homebrew casks (macOS apps), for tools that set BREW_CASK. Never the
# system's package manager; installs go through it only on macOS.
cask_label()     { echo "Homebrew cask"; }
cask_detect()    { return 1; }
cask_setup()     { brew_setup; }
cask_available() { return 0; }
cask_install()   { run brew install --cask "$@"; }
cask_installed() { brew_list_has cask "$1"; }
cask_version()   { brew_list_version cask "$1"; }
cask_latest()    { brew_list_latest cask "$1"; }
cask_upgrade()   { run brew upgrade --cask --greedy "$1"; }
cask_remove()    { run brew uninstall --cask "$@"; }
