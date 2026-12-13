#!/usr/bin/env bash
# Uninstall tools that install.sh installs, on macOS and Linux.
#
# Each tool is removed the way it was installed: Homebrew, the system package
# manager, or deleting the binaries install.sh downloaded. A tool file can
# replace that with its own tool_uninstall. Run ./uninstall.sh --help.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$ROOT/lib/core.sh"
. "$ROOT/lib/pm.sh"
. "$ROOT/lib/tool.sh"
. "$ROOT/lib/table.sh"
. "$ROOT/lib/update.sh"
. "$ROOT/lib/remove.sh"
MENU_VERB=uninstall
. "$ROOT/lib/menu.sh"

usage() {
  cat <<USAGE
Usage: ./uninstall.sh [options] [TOOL...]

Removes tools from this machine, each the way it was installed. With no
tools named, a menu lists the installed ones; none start selected.

Options:
  -a, --all             uninstall every installed tool
  -y, --yes             don't ask before removing
  -n, --dry-run         print the commands without running them
      --list            list the tools and whether they're installed
  -h, --help            show this help

Settings and data are kept, e.g. ~/.claude and ~/.config.
USAGE
}

# Ask before removing anything. Defaults to no; without a terminal, --yes is needed.
confirm_removal() {
  [ "$YES" = 1 ] && return 0
  [ -n "$TTY" ] || die "no terminal to ask on; pass --yes to uninstall without asking"
  local ans
  printf '%s [y/N] ' "$1"
  read -r ans <"$TTY" || ans=""
  case "$ans" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

main() {
  local mode=menu names="" id i todo="" first="" last="" rc
  local removed="" left="" failed=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -a|--all)     mode=all ;;
      -y|--yes)     YES=1 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      --list)       mode=list ;;
      -h|--help)    usage; exit 0 ;;
      -*)           die "unknown option: $1 (see --help)" ;;
      *)            names="$names $1" ;;
    esac
    shift
  done

  load_tools
  [ "$mode" = list ] && { print_list; exit 0; }
  for id in $names; do
    index_of "$id" >/dev/null || die "unknown tool: $id (see --list)"
    is_present "$id" || say "  $id isn't installed"
  done
  keep_present
  if [ "${#IDS[@]}" -eq 0 ]; then say "Nothing to uninstall: none of the tools is installed."; exit 0; fi

  if [ -n "$names" ]; then
    for id in $names; do
      index_of "$id" >/dev/null && select_tool "$id"
    done
  elif [ "$mode" = all ]; then
    for id in "${IDS[@]}"; do select_tool "$id"; done
  elif [ -n "$TTY" ]; then
    menu
  else
    die "name the tools to uninstall, or pass --all (see --help)"
  fi

  # Tools that need others go first, so nothing is left without what it uses.
  for i in "${!IDS[@]}"; do
    is_selected "${IDS[i]}" || continue
    if [ -n "${REQS[i]}" ]; then first="$first ${IDS[i]}"; else last="$last ${IDS[i]}"; fi
  done
  todo="$first$last"
  [ -n "$todo" ] || { say "Nothing to uninstall."; exit 0; }

  # Warn when a tool that stays needs one that goes.
  for i in "${!IDS[@]}"; do
    is_selected "${IDS[i]}" && continue
    for id in ${REQS[i]}; do
      is_selected "$id" && warn "${IDS[i]} stays installed but needs $id"
    done
  done

  say "To uninstall:$todo"
  confirm_removal "Uninstall these tools?" || { say "Nothing uninstalled."; exit 0; }

  pm_setup
  pm_prepare
  for id in $todo; do
    # Removing an earlier tool can take this one with it.
    if [ "$DRY_RUN" != 1 ] && ! in_tool "$id" t_installed; then removed="$removed $id"; continue; fi
    info "Uninstalling $id"
    rc=0; in_tool "$id" t_uninstall || rc=$?
    case "$rc" in
      0) if in_tool "$id" t_gone; then removed="$removed $id"; else left="$left $id"; fi ;;
      2) left="$left $id" ;;
      *) failed="$failed $id"; warn "$id failed to uninstall" ;;
    esac
  done

  printf '\n'
  [ -n "$removed" ] && say "  ${GRN}uninstalled:$RST$removed"
  [ -n "$left" ]    && say "  left to you:$left"
  [ -n "$failed" ]  && say "  ${RED}failed:$RST$failed"
  [ -z "$failed" ]
}

main "$@"
