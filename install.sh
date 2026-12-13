#!/usr/bin/env bash
# Install terminal tools for development on macOS and Linux.
#
# Run it with no options to pick tools from a menu (every missing tool is
# selected by default). Run ./install.sh --help for the options.
#
# macOS uses Homebrew. Linux uses apt, dnf or pacman, then Homebrew if it is
# installed, then official release binaries in ~/.local/bin.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CLAUDE_SETTINGS="${CLAUDE_SETTINGS:-$CLAUDE_DIR/settings.json}"
SKILL_SRC="$SCRIPT_DIR/claude/skills/rex-review/SKILL.md"
SKILL_DEST="$CLAUDE_DIR/skills/rex-review/SKILL.md"
SKILL_MARK="Installed by dev-terminal-tools"
REX_APP="/Applications/Rex.app"
REX_APP_CLI="$REX_APP/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"

TOOLS="claude-code yazi rex rex-review tuicr git-spice bat eza btop k9s ffmpeg poppler imagemagick sevenzip jq fd ripgrep fzf zoxide resvg"

describe() {
  case "$1" in
    claude-code) echo "Claude Code agent, plus the global rex-review skill" ;;
    yazi)        echo "Terminal file manager with file previews" ;;
    rex)         echo "Rex terminal (macOS app, or Linux server and CLI)" ;;
    rex-review)  echo "Rex review tab for Claude Code changes (tuicr + Stop hook)" ;;
    tuicr)       echo "Code review TUI that turns comments into agent prompts" ;;
    git-spice)   echo "Stacked Git branches and PRs" ;;
    bat)         echo "cat with syntax highlighting and git changes" ;;
    eza)         echo "Modern ls with git status, icons and a tree view" ;;
    btop)        echo "System monitor for CPU, memory, disks and processes" ;;
    k9s)         echo "Terminal UI for Kubernetes clusters" ;;
    ffmpeg)      echo "Video and audio tools (video thumbnails in yazi)" ;;
    poppler)     echo "PDF tools (PDF previews in yazi)" ;;
    imagemagick) echo "Image conversion (more image formats in yazi)" ;;
    sevenzip)    echo "7-Zip archiver (archive previews in yazi)" ;;
    jq)          echo "JSON processor" ;;
    fd)          echo "Fast file finder" ;;
    ripgrep)     echo "Fast text search (rg)" ;;
    fzf)         echo "Fuzzy finder" ;;
    zoxide)      echo "Smarter cd that learns your folders (z)" ;;
    resvg)       echo "SVG renderer (SVG previews in yazi)" ;;
  esac
}

# Tools a tool needs; selecting it selects these too.
requires() {
  case "$1" in
    rex-review) echo "rex tuicr jq" ;;
  esac
}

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

DRY_RUN=0
run() {
  printf '%s+ %s%s\n' "$DIM" "$*" "$RST"
  [ "$DRY_RUN" = 1 ] || "$@"
}

have() { command -v "$1" >/dev/null 2>&1; }
# A tool counts as present if it is on PATH or already in BIN_DIR (which may not be on PATH yet).
have_bin() { have "$1" || [ -x "$BIN_DIR/$1" ]; }

# Temporary files live under one directory that is removed on exit, even after Ctrl-C.
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dev-terminal-tools.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT
trap 'exit 130' INT TERM

# Interactive input comes from the terminal, so `curl ... | bash` still works.
TTY=""
if [ -r /dev/tty ] && { : </dev/tty; } 2>/dev/null; then TTY=/dev/tty; fi

YES=0
confirm() { # confirm "question" -> 0 for yes. Default yes.
  [ "$YES" = 1 ] && return 0
  [ -n "$TTY" ] || return 0
  local ans
  printf '%s [Y/n] ' "$1"
  read -r ans <"$TTY" || ans=""
  case "$ans" in n|N|no|No|NO) return 1 ;; *) return 0 ;; esac
}

# ---------------------------------------------------------------- platform

OS="$(uname -s)"
ARCH="$(uname -m)"
case "$ARCH" in arm64|aarch64) ARCH=aarch64 ;; x86_64|amd64) ARCH=x86_64 ;; esac

PM=""
USE_BREW=0
SUDO=""

detect_pm() {
  if [ "$OS" = Darwin ]; then
    PM=brew
  elif [ "$USE_BREW" = 1 ] && have brew; then
    PM=brew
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
}

ensure_brew() {
  have brew && return 0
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

PM_UPDATED=0
pm_refresh() {
  [ "$PM_UPDATED" = 1 ] && return 0
  PM_UPDATED=1
  case "$PM" in
    apt) run $SUDO apt-get update -qq ;;
    pacman) # Fresh containers have no package database yet.
      if [ -z "$(ls -A /var/lib/pacman/sync 2>/dev/null)" ]; then run $SUDO pacman -Sy --noconfirm; fi ;;
  esac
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

# Package names to try, first one available wins. Empty: not packaged here.
pkg_names() {
  local t="$1"
  case "$PM:$t" in
    brew:*)            echo "$t" ;;
    apt:poppler)       echo "poppler-utils" ;;
    dnf:poppler)       echo "poppler-utils" ;;
    pacman:poppler)    echo "poppler" ;;
    dnf:imagemagick)   echo "ImageMagick" ;;
    apt:sevenzip)      echo "7zip p7zip-full" ;;
    dnf:sevenzip)      echo "p7zip-plugins 7zip" ;;   # Fedora's 7zip package has no 7z command
    pacman:sevenzip)   echo "7zip p7zip" ;;
    apt:fd|dnf:fd)     echo "fd-find" ;;
    dnf:ffmpeg)        echo "ffmpeg ffmpeg-free" ;;
    pacman:yazi)       echo "yazi" ;;
    apt:k9s|dnf:k9s)   echo "" ;;
    *:yazi|*:git-spice|*:tuicr) echo "" ;;
    *)                 echo "$t" ;;
  esac
}

# ---------------------------------------------------------------- status

is_installed() {
  case "$1" in
    claude-code) have_claude && skill_current ;;
    yazi)        have_bin yazi ;;
    rex)         have_bin rex || [ -d "$REX_APP" ] ;;
    rex-review)  [ -x "$BIN_DIR/rex-review" ] && hook_registered ;;
    tuicr)       have_bin tuicr ;;
    git-spice)   have_bin git-spice ;;
    bat)         have_bin bat || have batcat ;;
    eza)         have_bin eza ;;
    btop)        have_bin btop ;;
    k9s)         have_bin k9s ;;
    ffmpeg)      have ffmpeg ;;
    poppler)     have pdftoppm ;;
    imagemagick) have magick || have convert ;;
    sevenzip)    have 7zz || have 7z || have 7za ;;
    jq)          have jq ;;
    fd)          have_bin fd || have fdfind ;;
    ripgrep)     have rg ;;
    fzf)         have fzf ;;
    zoxide)      have zoxide ;;
    resvg)       have_bin resvg ;;
  esac
}

have_claude() { have_bin claude || [ -x "$HOME/.local/bin/claude" ]; }

# The skill is current when the installed copy matches the repository's.
# Without the repository (e.g. curl | bash) there is no skill to install.
skill_current() { [ ! -f "$SKILL_SRC" ] || cmp -s "$SKILL_SRC" "$SKILL_DEST"; }

# ---------------------------------------------------------------- installers

# Download a release archive and copy the named binaries into BIN_DIR.
install_release() { # url binary...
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
    # Copy next to the target, then rename: an interrupted run never leaves a half-written binary.
    install -m 755 "$f" "$BIN_DIR/.$b.tmp" && mv -f "$BIN_DIR/.$b.tmp" "$BIN_DIR/$b" || return 1
    say "  installed $BIN_DIR/$b"
  done
}

latest_tag() { # owner/repo -> tag of the latest release, from the redirect
  curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" | sed 's#.*/tag/##'
}

# Linux fallback when the distribution has no package: Homebrew, then a release binary.
install_fallback() {
  local t="$1"
  if [ "$PM" != brew ] && have brew; then run brew install "$t"; return; fi
  case "$t" in
    yazi)
      install_release "https://github.com/sxyazi/yazi/releases/latest/download/yazi-$ARCH-unknown-linux-gnu.zip" yazi ya ;;
    git-spice)
      install_release "https://github.com/abhinav/git-spice/releases/latest/download/git-spice.Linux-$ARCH.tar.gz" git-spice ;;
    resvg)
      install_release "https://github.com/linebender/resvg/releases/latest/download/resvg-linux-$ARCH.tar.gz" resvg ;;
    eza)
      install_release "https://github.com/eza-community/eza/releases/latest/download/eza_$ARCH-unknown-linux-gnu.tar.gz" eza ;;
    btop)
      install_release "https://github.com/aristocratos/btop/releases/latest/download/btop-$ARCH-unknown-linux-musl.tar.gz" btop ;;
    k9s)
      local k9s_arch=amd64; [ "$ARCH" = aarch64 ] && k9s_arch=arm64
      install_release "https://github.com/derailed/k9s/releases/latest/download/k9s_Linux_$k9s_arch.tar.gz" k9s ;;
    bat)
      local bat_tag; bat_tag="$(latest_tag sharkdp/bat)" || return 1
      install_release "https://github.com/sharkdp/bat/releases/download/$bat_tag/bat-$bat_tag-$ARCH-unknown-linux-gnu.tar.gz" bat ;;
    tuicr)
      local tag; tag="$(latest_tag agavra/tuicr)" || return 1
      install_release "https://github.com/agavra/tuicr/releases/download/$tag/tuicr-${tag#v}-$ARCH-unknown-linux-gnu.tar.gz" tuicr ;;
    *) warn "no package for $t with $PM, and Homebrew is not installed"; return 1 ;;
  esac
}

install_yazi() {
  if [ "$PM" = apt ] && ! pkg_available yazi && [ ! -f /etc/apt/sources.list.d/yazi.list ]; then
    # Official yazi APT repository: https://yazi-rs.github.io/docs/installation
    info "Adding the official yazi APT repository"
    run sh -c "curl -fsSL https://yazi-rs.github.io/builds/yazi-keyring.gpg | $SUDO tee /usr/share/keyrings/yazi-keyring.gpg >/dev/null"
    run sh -c "echo 'deb [signed-by=/usr/share/keyrings/yazi-keyring.gpg] https://yazi-rs.github.io/builds/ stable main' | $SUDO tee /etc/apt/sources.list.d/yazi.list >/dev/null"
    run $SUDO apt-get update -qq
  fi
  if [ "$OS" = Linux ] && ! have file; then pkg_install file || return 1; fi
  install_generic yazi
}

# Link BIN_DIR/NAME to TARGET, but never replace a file that isn't a symlink.
safe_link() { # target name
  local dest="$BIN_DIR/$2"
  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    warn "$dest exists and is not a symlink; leaving it alone"; return 0
  fi
  [ -L "$dest" ] && [ "$(readlink "$dest")" = "$1" ] && return 0
  run mkdir -p "$BIN_DIR"
  run ln -sfn "$1" "$dest"
}

link_rex_cli() {
  have_bin rex && return 0
  [ -x "$REX_APP_CLI" ] || return 0
  safe_link "$REX_APP_CLI" rex
}

install_rex() {
  if [ "$OS" = Darwin ]; then
    if [ ! -d "$REX_APP" ]; then
      local major; major="$(sw_vers -productVersion | cut -d. -f1)"
      [ "$major" -ge 15 ] || { warn "Rex needs macOS 15 or later"; return 1; }
      run brew install --cask rex-app
    fi
    link_rex_cli
  else
    # Official installer: https://www.superlogical.com/rex/docs/linux/installation
    # It adds the Rex package repository and installs with apt, dnf or pacman.
    # Without sudo, --user installs only the binary into ~/.local/bin.
    local opt=""
    [ "$(id -u)" != 0 ] && ! have sudo && opt="-s -- --user"
    run sh -c "curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh $opt"
  fi
}

install_generic() {
  local t="$1" names name
  names="$(pkg_names "$t")"
  for name in $names; do
    if pkg_available "$name"; then pkg_install "$name"; return; fi
  done
  [ "$OS" = Linux ] || { warn "no Homebrew formula for $t"; return 1; }
  install_fallback "$t"
}

install_fd() {
  install_generic fd || return 1
  # Debian and Ubuntu call the binary fdfind.
  if ! have_bin fd && have fdfind; then safe_link "$(command -v fdfind)" fd; fi
  return 0
}

install_bat() {
  install_generic bat || return 1
  # Debian and Ubuntu call the binary batcat.
  if ! have_bin bat && have batcat; then safe_link "$(command -v batcat)" bat; fi
  return 0
}

install_claude_code() {
  if have_claude; then
    say "  Claude Code is already installed"
  else
    # Official native installer: https://code.claude.com/docs
    # It installs into ~/.local/bin for the current user and must not run under sudo.
    run bash -c "curl -fsSL https://claude.ai/install.sh | bash" || return 1
  fi
  install_claude_skill
}

# Install the rex-review skill into the global Claude Code skills folder, so
# Claude opens a tuicr Review tab in Rex when a piece of work is ready.
install_claude_skill() {
  [ -f "$SKILL_SRC" ] || { warn "claude/skills/rex-review/SKILL.md not found: run ./install.sh from the repository to install the skill"; return 0; }
  if skill_current; then say "  rex-review skill already installed"; return 0; fi
  if [ -f "$SKILL_DEST" ] && ! grep -q "$SKILL_MARK" "$SKILL_DEST"; then
    warn "$SKILL_DEST exists and wasn't installed by this script; leaving it alone"
    return 0
  fi
  if [ -f "$SKILL_DEST" ]; then
    say "  updating the rex-review skill to this repository's version"
  else
    say "The rex-review skill tells Claude Code to open a tuicr Review tab in Rex"
    say "when a piece of work is ready for you to review. It is installed for every"
    say "project, in $CLAUDE_DIR/skills/rex-review."
    confirm "Install the rex-review skill for Claude Code?" || { say "  skipped the skill"; return 0; }
  fi
  run mkdir -p "$(dirname "$SKILL_DEST")"
  run cp "$SKILL_SRC" "$SKILL_DEST.tmp"
  run mv -f "$SKILL_DEST.tmp" "$SKILL_DEST"
  [ "$DRY_RUN" = 1 ] || say "  installed $SKILL_DEST"
  have_bin rex-review || is_selected rex-review \
    || say "  the skill works best with rex-review: ./install.sh --only rex-review"
}

install_rex_review() {
  local src="$SCRIPT_DIR/bin/rex-review"
  [ -f "$src" ] || { warn "bin/rex-review not found: clone the repository and run ./install.sh from it"; return 1; }
  run mkdir -p "$BIN_DIR"
  run install -m 755 "$src" "$BIN_DIR/rex-review"
  [ "$OS" = Darwin ] && link_rex_cli

  local cmd="$BIN_DIR/rex-review hook"
  if hook_registered; then
    say "  Claude Code Stop hook already registered in $CLAUDE_SETTINGS"
    return 0
  fi
  say "This adds a Stop hook to $CLAUDE_SETTINGS. After each Claude Code turn"
  say "that leaves uncommitted changes, it opens a Rex tab with tuicr on them."
  confirm "Register the hook?" || { warn "hook not registered; run 'rex-review open' by hand instead"; return 0; }
  [ "$DRY_RUN" = 1 ] && { say "${DIM}+ add Stop hook '$cmd' to $CLAUDE_SETTINGS$RST"; return 0; }
  have jq || { warn "jq is needed to edit $CLAUDE_SETTINGS"; return 1; }

  mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [ -s "$CLAUDE_SETTINGS" ] || echo '{}' > "$CLAUDE_SETTINGS"
  edit_settings --arg cmd "$cmd" '
    .hooks = (.hooks // {}) |
    .hooks.Stop = ((.hooks.Stop // []) + [{"hooks": [{"type": "command", "command": $cmd, "timeout": 10}]}])
  ' || return 1
  say "  registered the Stop hook"
}

# True when a Stop hook that runs rex-review is in the Claude Code settings.
hook_registered() {
  [ -f "$CLAUDE_SETTINGS" ] || return 1
  if have jq; then
    jq -e '[.hooks.Stop[]?.hooks[]?.command // "" | select(contains("rex-review"))] | length > 0' \
      "$CLAUDE_SETTINGS" >/dev/null 2>&1
  else
    grep -q 'rex-review hook' "$CLAUDE_SETTINGS"
  fi
}

# edit_settings JQ_ARGS...: apply a jq filter to the Claude Code settings.
# Writes only if the result is valid JSON, keeps one backup, and rewrites the
# file in place so a symlink (e.g. from a dotfiles repo) and its mode survive.
edit_settings() {
  local tmp="$TMP_ROOT/settings.json"
  jq "$@" "$CLAUDE_SETTINGS" > "$tmp" 2>/dev/null && jq -e . "$tmp" >/dev/null 2>&1 \
    || { warn "$CLAUDE_SETTINGS is not valid JSON, or the edit failed; left unchanged"; return 1; }
  cmp -s "$tmp" "$CLAUDE_SETTINGS" && return 0
  cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.bak-rex-review"
  cat "$tmp" > "$CLAUDE_SETTINGS"
  say "  updated $CLAUDE_SETTINGS (previous version: $CLAUDE_SETTINGS.bak-rex-review)"
}

uninstall_review() {
  info "Removing the Rex review tab, its Claude Code hook and skill"
  have jq || die "jq is needed to edit $CLAUDE_SETTINGS"
  if hook_registered; then
    if [ "$DRY_RUN" = 1 ]; then
      say "${DIM}+ remove the rex-review Stop hook from $CLAUDE_SETTINGS$RST"
    else
      edit_settings '
        .hooks.Stop |= (map(.hooks |= map(select((.command // "") | contains("rex-review") | not)))
                        | map(select((.hooks | length) > 0)))
        | if (.hooks.Stop | length) == 0 then del(.hooks.Stop) else . end
        | if (.hooks | length) == 0 then del(.hooks) else . end
      ' || exit 1
      say "  removed the Stop hook"
    fi
  fi
  run rm -f "$BIN_DIR/rex-review"
  run rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/rex-review"
  if [ -f "$SKILL_DEST" ] && grep -q "$SKILL_MARK" "$SKILL_DEST"; then
    run rm -f "$SKILL_DEST"
    run rmdir "$(dirname "$SKILL_DEST")" 2>/dev/null || true
  fi
}

install_tool() {
  case "$1" in
    yazi)       install_yazi ;;
    rex)        install_rex ;;
    rex-review) install_rex_review ;;
    fd)         install_fd ;;
    bat)        install_bat ;;
    claude-code) install_claude_code ;;
    *)          install_generic "$1" ;;
  esac
}

# ---------------------------------------------------------------- selection

SELECTED=" "
is_selected() { case "$SELECTED" in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
select_tool() { is_selected "$1" || SELECTED="$SELECTED$1 "; }
deselect_tool() { SELECTED="${SELECTED/ $1 / }"; }

select_missing() { local t; for t in $TOOLS; do is_installed "$t" || select_tool "$t"; done; }

add_requirements() {
  local t r
  for t in $TOOLS; do
    is_selected "$t" || continue
    for r in $(requires "$t"); do
      if ! is_selected "$r" && ! is_installed "$r"; then
        say "  $t needs $r, adding it"
        select_tool "$r"
      fi
    done
  done
}

print_list() { # print_list [menu]
  local i=0 t mark status
  for t in $TOOLS; do
    i=$((i + 1))
    if is_installed "$t"; then status="${GRN}installed$RST"
    elif [ "$t" = claude-code ] && have_claude; then status="${YEL}installed, skill missing$RST"
    else status=""; fi
    if [ "${1:-}" = menu ]; then
      if is_selected "$t"; then mark="${GRN}[x]$RST"; else mark="[ ]"; fi
      printf ' %2d) %s %-12s %s%s%s %s\n' "$i" "$mark" "$t" "$DIM" "$(describe "$t")" "$RST" "$status"
    else
      printf '  %-12s %-62s %s\n' "$t" "$(describe "$t")" "$status"
    fi
  done
}

tool_at() { local i=0 t; for t in $TOOLS; do i=$((i + 1)); [ "$i" = "$1" ] && { echo "$t"; return 0; }; done; return 1; }

menu() {
  local input word t from to n
  while :; do
    printf '\n%sSelect tools to install%s %s(missing tools are selected)%s\n\n' "$B" "$RST" "$DIM" "$RST"
    print_list menu
    printf '\nNumbers toggle (e.g. "2 5" or "6-9"), a = all, n = none, Enter = install, q = quit\n> '
    read -r input <"$TTY" || input=""
    [ -z "$input" ] && return 0
    for word in $input; do
      case "$word" in
        q|Q) say "Nothing installed."; exit 0 ;;
        a|A) for t in $TOOLS; do select_tool "$t"; done ;;
        n|N) SELECTED=" " ;;
        *-*)
          from="${word%-*}" to="${word#*-}"
          case "$from$to" in *[!0-9]*) warn "ignored: $word"; continue ;; esac
          n="$from"
          while [ "$n" -le "$to" ]; do
            t="$(tool_at "$n")" && { if is_selected "$t"; then deselect_tool "$t"; else select_tool "$t"; fi; }
            n=$((n + 1))
          done ;;
        *[!0-9]*) warn "ignored: $word" ;;
        *)
          if t="$(tool_at "$word")"; then
            if is_selected "$t"; then deselect_tool "$t"; else select_tool "$t"; fi
          else warn "no tool number $word"; fi ;;
      esac
    done
  done
}

# ---------------------------------------------------------------- main

usage() {
  cat <<EOF
Usage: ./install.sh [options]

Installs terminal tools for development on macOS (Homebrew) and Linux
(apt, dnf, pacman, Homebrew, or release binaries in ~/.local/bin).

With no options, a menu lets you choose. Every missing tool starts selected.

Options:
  -a, --all             install every missing tool without the menu
  -o, --only LIST       install only these tools, comma separated (e.g. yazi,fd,jq)
  -y, --yes             answer yes to every question (implies --all without --only)
  -n, --dry-run         print the commands without running them
      --brew            on Linux, use Homebrew instead of the system package manager
      --list            list the tools and whether they are installed
      --uninstall-review  remove rex-review, its Claude Code hook and skill
  -h, --help            show this help

Tools:
EOF
  print_list
}

main() {
  local mode=menu only="" t
  while [ $# -gt 0 ]; do
    case "$1" in
      -a|--all) mode=all ;;
      -o|--only) [ $# -ge 2 ] || die "--only needs a list"; only="$2"; mode=only; shift ;;
      --only=*) only="${1#*=}"; mode=only ;;
      -y|--yes) YES=1 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      --brew) USE_BREW=1 ;;
      --list) print_list; exit 0 ;;
      --uninstall-review) mode=uninstall ;;
      -h|--help) usage; exit 0 ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done

  case "$OS" in Darwin|Linux) ;; *) die "unsupported system: $OS" ;; esac
  [ "$mode" = uninstall ] && { uninstall_review; exit 0; }
  [ "$mode" = menu ] && { [ "$YES" = 1 ] || [ -z "$TTY" ]; } && mode=all

  case "$mode" in
    all)  select_missing ;;
    only) for t in $(echo "$only" | tr ',' ' '); do
            [ -n "$(describe "$t")" ] || die "unknown tool: $t (see --list)"
            select_tool "$t"
          done ;;
    menu) select_missing; menu ;;
  esac
  add_requirements

  # Tools that need other tools (rex-review needs jq) go last.
  local todo="" later=""
  for t in $TOOLS; do
    is_selected "$t" || continue
    if [ -n "$(requires "$t")" ]; then later="$later $t"; else todo="$todo $t"; fi
  done
  todo="$todo$later"
  [ -n "$todo" ] || { say "Nothing to install: every tool is already installed."; exit 0; }

  detect_pm
  [ "$PM" = brew ] && ensure_brew
  info "Installing:$todo ${DIM}(with $PM)$RST"
  [ -n "$SUDO" ] && [ "$DRY_RUN" = 0 ] && sudo -v
  [ "$PM" != brew ] && pm_refresh

  local done_list="" skipped="" failed=""
  for t in $todo; do
    if is_installed "$t" && [ "$t" != rex-review ]; then
      skipped="$skipped $t"
      [ "$t" = rex ] && [ "$OS" = Darwin ] && link_rex_cli
      continue
    fi
    info "$t"
    if (install_tool "$t") && { [ "$DRY_RUN" = 1 ] || verify_tool "$t"; }; then
      done_list="$done_list $t"
    else
      failed="$failed $t"; warn "$t failed"
    fi
  done

  printf '\n%sDone.%s\n' "$B" "$RST"
  [ -n "$done_list" ] && say "  ${GRN}installed:$RST$done_list"
  [ -n "$skipped" ]   && say "  already installed:$skipped"
  [ -n "$failed" ]    && say "  ${RED}failed:$RST$failed"

  next_steps "$done_list"
  [ -z "$failed" ]
}

# After an install, check the tool is really there. Rex on Linux and Homebrew
# may install into directories this shell's PATH doesn't have yet.
verify_tool() {
  hash -r 2>/dev/null || true
  case "$1" in
    rex-review) [ -x "$BIN_DIR/rex-review" ] ;;      # the hook itself is optional
    claude-code) have_claude ;;                       # the skill itself is optional
    rex) is_installed rex || [ -x /usr/bin/rex ] || [ -x /usr/local/bin/rex ] ;;
    *) is_installed "$1" ;;
  esac || { warn "$1: install reported success, but it isn't found"; return 1; }
}

next_steps() {
  local list=" $1 "
  local tips=""
  case ":$PATH:" in *":$BIN_DIR:"*) ;; *)
    [ -d "$BIN_DIR" ] && tips="$tips\n  Add $BIN_DIR to your PATH:  export PATH=\"$BIN_DIR:\$PATH\"" ;;
  esac
  case "$list" in *" zoxide "*)
    tips="$tips\n  zoxide: add to your shell rc:  eval \"\$(zoxide init zsh)\"   (or bash)" ;; esac
  case "$list" in *" yazi "*)
    tips="$tips\n  yazi: run 'yazi'. To cd into the folder you quit in, add the 'y' wrapper:\n        https://yazi-rs.github.io/docs/quick-start#shell-wrapper" ;; esac
  case "$list" in *" claude-code "*)
    tips="$tips\n  claude: run 'claude' in a project folder and sign in. With the rex-review skill,\n        Claude opens a Review tab in Rex when a piece of work is ready." ;; esac
  case "$list" in *" bat "*|*" eza "*)
    tips="$tips\n  bat/eza: optional aliases for your shell rc:  alias cat=bat  ls=eza  ll='eza -l --git'" ;; esac
  case "$list" in *" git-spice "*)
    tips="$tips\n  git-spice: run 'git-spice repo init' in a repo; alias gs=git-spice is common" ;; esac
  case "$list" in *" rex-review "*)
    tips="$tips\n  rex-review: run Claude Code inside a Rex terminal. When a turn leaves uncommitted\n        changes, a 'Review' tab opens with tuicr; it closes once they are committed.\n        Open one by hand with 'rex-review open'. Turn off with REX_REVIEW=0." ;; esac
  [ -n "$tips" ] && printf '\n%sNext steps%s%b\n' "$B" "$RST" "$tips"
  return 0
}

main "$@"
