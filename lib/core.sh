# Helpers shared by install.sh and the tool files in tools/.
# Sourced, not run. Works with bash 3.2 (macOS) and later.

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
DRY_RUN="${DRY_RUN:-0}"
YES="${YES:-0}"
USE_BREW="${USE_BREW:-0}"

OS="$(uname -s)"
ARCH="$(uname -m)"
case "$ARCH" in arm64|aarch64) ARCH=aarch64 GOARCH=arm64 ;; x86_64|amd64) ARCH=x86_64 GOARCH=amd64 ;; *) GOARCH="$ARCH" ;; esac

# ---------------------------------------------------------------- output

if [ -t 1 ]; then
  B=$'\033[1m' DIM=$'\033[2m' RED=$'\033[31m' GRN=$'\033[32m' YEL=$'\033[33m' BLU=$'\033[34m' RST=$'\033[0m'
else
  B="" DIM="" RED="" GRN="" YEL="" BLU="" RST=""
fi
say()  { printf '%s\n' "$*"; }
info() { printf '%s==>%s %s%s%s\n' "$BLU" "$RST" "$B" "$*" "$RST"; }
warn() { printf '%swarning:%s %s\n' "$YEL" "$RST" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }

# run CMD...: print a command, then run it unless this is a dry run.
run() {
  printf '%s+ %s%s\n' "$DIM" "$*" "$RST"
  [ "$DRY_RUN" = 1 ] || "$@"
}

have() { command -v "$1" >/dev/null 2>&1; }
# On PATH, or already in BIN_DIR (which may not be on PATH yet).
have_bin() { have "$1" || [ -x "$BIN_DIR/$1" ]; }

# ---------------------------------------------------------------- questions

# Questions read the terminal, so `curl ... | bash` and pipes still work.
TTY=""
if [ -r /dev/tty ] && { : </dev/tty; } 2>/dev/null; then TTY=/dev/tty; fi

# confirm "question": 0 for yes. Defaults to yes, and to yes without a terminal.
confirm() {
  [ "$YES" = 1 ] && return 0
  [ -n "$TTY" ] || return 0
  local ans
  printf '%s [Y/n] ' "$1"
  read -r ans <"$TTY" || ans=""
  case "$ans" in n|N|no|No|NO) return 1 ;; *) return 0 ;; esac
}

# ---------------------------------------------------------------- temp files

# One temporary directory, removed on exit, even after Ctrl-C. EXIT_HOOKS
# holds extra cleanup, such as showing the cursor the menu hid.
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dev-terminal-tools.XXXXXX")"
EXIT_HOOKS=""
cleanup() { eval "$EXIT_HOOKS"; rm -rf "$TMP_ROOT"; }
trap cleanup EXIT
trap 'exit 130' INT TERM

# ---------------------------------------------------------------- package managers

PM="" SUDO=""

# Pick the package manager: Homebrew on macOS; apt, dnf or pacman on Linux,
# then Homebrew. --brew prefers Homebrew on Linux too.
detect_pm() {
  if [ "$OS" = Darwin ]; then PM=brew
  elif [ "$USE_BREW" = 1 ] && have brew; then PM=brew
  elif have apt-get; then PM=apt
  elif have dnf; then PM=dnf
  elif have pacman; then PM=pacman
  elif have brew; then PM=brew
  else die "no supported package manager found (apt, dnf, pacman or Homebrew)"
  fi
  if [ "$PM" != brew ] && [ "$(id -u)" != 0 ]; then
    have sudo || die "sudo is needed to install packages with $PM (or run as root)"
    SUDO=sudo
  fi
  [ "$PM" = brew ] && ensure_brew
  return 0
}

ensure_brew() {
  have brew && return 0
  local p
  for p in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    [ -x "$p" ] && { eval "$("$p" shellenv)"; return 0; }
  done
  warn "Homebrew is not installed."
  confirm "Install Homebrew from https://brew.sh now?" || die "Homebrew is required on macOS"
  run /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  [ "$DRY_RUN" = 1 ] && return 0
  for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$p" ] && { eval "$("$p" shellenv)"; return 0; }
  done
  die "Homebrew installed, but brew was not found"
}

# Refresh package lists once per run.
pm_refresh() {
  case "$PM" in
    apt) run $SUDO apt-get update -qq ;;
    pacman) # Fresh containers have no package database yet.
      if [ -z "$(ls -A /var/lib/pacman/sync 2>/dev/null)" ]; then run $SUDO pacman -Sy --noconfirm; fi ;;
  esac
  return 0
}

pkg_available() {
  case "$PM" in
    brew)   return 0 ;;
    # No grep -q: it exits at the first match, apt-cache then fails on the
    # closed pipe, and pipefail would report the package as missing.
    apt)    apt-cache show --no-all-versions "$1" 2>/dev/null | grep '^Package:' >/dev/null ;;
    dnf)    dnf -q info "$1" >/dev/null 2>&1 ;;
    pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
  esac
}

pkg_install() {
  case "$PM" in
    brew)   run brew install "$@" ;;
    apt)    run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@" ;;
    dnf)    run $SUDO dnf install -y -q "$@" ;;
    pacman) run $SUDO pacman -S --needed --noconfirm "$@" ;;
  esac
}

# ---------------------------------------------------------------- downloads and links

# latest_tag owner/repo: the latest release's tag, from GitHub's redirect.
latest_tag() {
  curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" | sed 's#.*/tag/##'
}

# install_release URL BINARY...: download a release archive (.tar.gz or .zip)
# and move the named binaries into BIN_DIR. Each binary is copied next to its
# target and renamed into place, so an interrupted run never leaves half a file.
install_release() {
  local url="$1"; shift
  run mkdir -p "$BIN_DIR"
  if [ "$DRY_RUN" = 1 ]; then say "${DIM}+ download $url and copy $* to $BIN_DIR$RST"; return 0; fi
  local tmp; tmp="$(mktemp -d "$TMP_ROOT/release.XXXXXX")"
  say "${DIM}+ curl -fsSL $url$RST"
  curl -fsSL "$url" -o "$tmp/archive" || return 1
  case "$url" in
    *.zip) have unzip || pkg_install unzip || return 1; (cd "$tmp" && unzip -q archive) || return 1 ;;
    *)     tar -xzf "$tmp/archive" -C "$tmp" || return 1 ;;
  esac
  local b f
  for b in "$@"; do
    f="$(find "$tmp" -type f -name "$b" -perm -u+x | head -n 1)"
    [ -n "$f" ] || { warn "$b not found in $url"; return 1; }
    install -m 755 "$f" "$BIN_DIR/.$b.tmp" && mv -f "$BIN_DIR/.$b.tmp" "$BIN_DIR/$b" || return 1
    say "  installed $BIN_DIR/$b"
  done
}

# safe_link TARGET NAME: link BIN_DIR/NAME to TARGET. A file that isn't a
# symlink is never replaced.
safe_link() {
  local dest="$BIN_DIR/$2"
  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    warn "$dest exists and is not a symlink; leaving it alone"; return 0
  fi
  [ -L "$dest" ] && [ "$(readlink "$dest")" = "$1" ] && return 0
  run mkdir -p "$BIN_DIR"
  run ln -sfn "$1" "$dest"
}

# install_file SRC DEST [MODE]: copy a file into place atomically.
install_file() {
  run mkdir -p "$(dirname "$2")"
  run install -m "${3:-644}" "$1" "$2.tmp"
  run mv -f "$2.tmp" "$2"
}
