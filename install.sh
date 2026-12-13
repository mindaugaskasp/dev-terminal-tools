#!/usr/bin/env bash
# Install terminal tools for development on macOS and Linux.
#
# Each tool is one file in tools/. This script only reads those files: it
# shows the menu, works out the order, and runs each tool's install steps.
# Run ./install.sh --help for the options, or see the Makefile.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$ROOT/lib/core.sh"
. "$ROOT/lib/pm.sh"
. "$ROOT/lib/tool.sh"
. "$ROOT/lib/update.sh"
. "$ROOT/lib/table.sh"
. "$ROOT/lib/menu.sh"

# ---------------------------------------------------------------- updates

# run_updates outdated|update [LIST]: check installed tools (or LIST) for
# newer versions, and with "update", upgrade the outdated ones.
run_updates() {
  local mode="$1" id i line method installed latest state rc
  local upgraded="" current="" left="" failed="" unknown=""
  if [ -n "$2" ]; then select_only "$2"
  else for i in "${!IDS[@]}"; do [ -n "${STATUSES[i]}" ] && select_tool "${IDS[i]}"; done; fi

  pm_setup
  pm_prepare update
  printf '\n%s%-22s %-8s %-16s %-16s %s%s\n' "$B" TOOL METHOD INSTALLED LATEST STATE "$RST"
  for i in "${!IDS[@]}"; do
    id="${IDS[i]}"
    is_selected "$id" || continue
    if [ -z "${STATUSES[i]}" ]; then printf '%-22s %s\n' "$id" "${DIM}not installed$RST"; continue; fi
    line="$(in_tool "$id" t_check)" || line=$'unknown\t-\t-\tunknown'
    IFS=$'\t' read -r method installed latest state <<EOF2
$line
EOF2
    case "$state" in
      current)  current="$current $id"; state="${GRN}current$RST" ;;
      outdated*) state="${YEL}$state$RST" ;;
      *)        unknown="$unknown $id"; state="${DIM}unknown$RST" ;;
    esac
    printf '%-22s %-8s %-16s %-16s %s\n' "$id" "$method" "$installed" "$latest" "$state"
    case "$line" in *outdated*) ;; *) continue ;; esac
    if [ "$mode" = outdated ]; then left="$left $id"; continue; fi
    info "Upgrading $id"
    rc=0; in_tool "$id" t_update || rc=$?
    case "$rc" in
      0) upgraded="$upgraded $id" ;;
      2) left="$left $id" ;;
      *) failed="$failed $id"; warn "$id failed to upgrade" ;;
    esac
  done

  printf '\n'
  if [ "$mode" = outdated ]; then
    if [ -n "$left" ]; then say "${YEL}Updates available:$RST$left"; say "Run 'make update' to upgrade them."
    else say "${GRN}Everything is up to date.$RST"; fi
  else
    [ -n "$upgraded" ] && say "  ${GRN}upgraded:$RST$upgraded"
    [ -n "$left" ]     && say "  left to you:$left"
    [ -n "$failed" ]   && say "  ${RED}failed:$RST$failed"
    [ -z "$upgraded$left$failed" ] && say "${GRN}Everything is up to date.$RST"
  fi
  [ -n "$unknown" ] && say "  ${DIM}no version information:$unknown$RST"
  [ -z "$failed" ]
}

# ---------------------------------------------------------------- main

usage() {
  cat <<EOF
Usage: ./install.sh [options]

Installs terminal tools for development on macOS (Homebrew) and Linux
(apt, dnf, pacman, Homebrew, or release binaries in $BIN_DIR).
With no options, a menu lets you choose (arrow keys, Tab or Space, Enter);
every missing tool starts selected.

Options:
  -a, --all             install every missing tool without the menu
  -o, --only LIST       only these tools, comma separated (e.g. yazi,fd,jq)
      --outdated        check installed tools for newer versions; changes nothing
      --update          upgrade installed tools that have a newer version
  -y, --yes             answer yes to every question (implies --all without --only)
  -n, --dry-run         print the commands without running them
      --brew            on Linux, use Homebrew instead of the system package manager
      --list            list the tools and whether they're installed
      --ids             print the tool IDs, one per line
      --info TOOL       show what a tool is and how it would be installed here
  -h, --help            show this help

Each tool is a file in tools/; see tools/_TEMPLATE.sh to add one.
To remove tools, run ./uninstall.sh.

Tools:
EOF
  print_list
}

main() {
  local mode=menu only="" id i
  while [ $# -gt 0 ]; do
    case "$1" in
      -a|--all)     mode=all ;;
      -o|--only)    [ $# -ge 2 ] || die "--only needs a list"; only="$2"; shift ;;
      --only=*)     only="${1#*=}" ;;
      -y|--yes)     YES=1 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      --brew)       USE_BREW=1 ;;
      --ids)        for id in $(tool_ids); do [ "$(in_tool "$id" t_meta)" = SKIP ] || echo "$id"; done; exit 0 ;;
      --list)       mode=list ;;
      --info)       [ $# -ge 2 ] || die "--info needs a tool"
                    tool_file "$2" >/dev/null || die "unknown tool: $2 (see --list)"
                    in_tool "$2" t_info; exit ;;
      --outdated)   mode=outdated ;;
      --update)     mode=update ;;
      -h|--help)    mode=help ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done
  case "$OS" in Darwin|Linux) ;; *) die "unsupported system: $OS" ;; esac


  load_tools
  case "$mode" in
    help) usage; exit 0 ;;
    list) print_list; exit 0 ;;
    outdated|update) run_updates "$mode" "$only"; exit ;;
  esac
  [ -n "$only" ] && mode=only
  [ "$mode" = menu ] && { [ "$YES" = 1 ] || [ -z "$TTY" ]; } && mode=all

  case "$mode" in
    all)  select_missing ;;
    only) select_only "$only" ;;
    menu) select_missing; menu ;;
  esac
  add_requirements

  # Tools that need other tools go last, after what they need.
  local todo="" later=""
  for i in "${!IDS[@]}"; do
    is_selected "${IDS[i]}" || continue
    if [ -n "${REQS[i]}" ]; then later="$later ${IDS[i]}"; else todo="$todo ${IDS[i]}"; fi
  done
  todo="$todo$later"
  [ -n "$todo" ] || { say "Nothing to install: every tool is already installed."; exit 0; }

  pm_setup
  info "Installing:$todo ${DIM}(with $PM)$RST"
  [ -n "$SUDO" ] && [ "$DRY_RUN" = 0 ] && sudo -v
  pm "$PM" refresh
  [ "$OS" = Linux ] && { ensure_base || warn "couldn't install every basic command"; }

  local done_list="" skipped="" failed=""
  for id in $todo; do
    if in_tool "$id" t_installed; then skipped="$skipped $id"; in_tool "$id" t_keep; continue; fi
    info "$id"
    if in_tool "$id" t_install && in_tool "$id" t_verify; then
      done_list="$done_list $id"
    else
      failed="$failed $id"; warn "$id failed"
    fi
  done

  printf '\n%sDone.%s\n' "$B" "$RST"
  [ -n "$done_list" ] && say "  ${GRN}installed:$RST$done_list"
  [ -n "$skipped" ]   && say "  already installed:$skipped"
  [ -n "$failed" ]    && say "  ${RED}failed:$RST$failed"

  local hints=""
  case ":$PATH:" in *":$BIN_DIR:"*) ;; *)
    [ -d "$BIN_DIR" ] && hints="  Add $BIN_DIR to your PATH:  export PATH=\"$BIN_DIR:\$PATH\"" ;;
  esac
  for id in $done_list; do hints="$hints"$'\n'"$(in_tool "$id" t_hint)"; done
  hints="$(printf '%s\n' "$hints" | sed '/^[[:space:]]*$/d')"
  [ -n "$hints" ] && printf '\n%sNext steps%s\n%s\n' "$B" "$RST" "$hints"
  [ -z "$failed" ]
}

main "$@"
