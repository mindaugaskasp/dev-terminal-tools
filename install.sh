#!/usr/bin/env bash
# Install terminal tools for development on macOS and Linux.
#
# Each tool is one file in tools/. This script only reads those files: it
# shows the menu, works out the order, and runs each tool's install steps.
# Run ./install.sh --help for the options, or see the Makefile.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$ROOT/lib/core.sh"
. "$ROOT/lib/tool.sh"

# ---------------------------------------------------------------- tool table

# Parallel arrays, loaded once: IDS, DESCS, REQS, STATUSES.
load_tools() {
  local id meta i=0
  IDS=() DESCS=() REQS=() STATUSES=()
  for id in $(tool_ids); do
    meta="$(in_tool "$id" t_meta)" || die "tools: failed to load $id"
    IDS[i]="$id"
    DESCS[i]="$(printf '%s' "$meta" | cut -f1)"
    REQS[i]="$(printf '%s' "$meta" | cut -f2)"
    STATUSES[i]="$(printf '%s' "$meta" | cut -f3)"
    i=$((i + 1))
  done
}

index_of() { local i; for i in "${!IDS[@]}"; do [ "${IDS[i]}" = "$1" ] && { echo "$i"; return 0; }; done; return 1; }
is_installed() { local i; i="$(index_of "$1")" && [ "${STATUSES[i]}" = installed ]; }

# ---------------------------------------------------------------- selection

SELECTED=" "
is_selected()   { case "$SELECTED" in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
select_tool()   { is_selected "$1" || SELECTED="$SELECTED$1 "; }
deselect_tool() { SELECTED="${SELECTED/ $1 / }"; }
toggle_tool()   { if is_selected "$1"; then deselect_tool "$1"; else select_tool "$1"; fi; }

select_missing() { local id; for id in "${IDS[@]}"; do is_installed "$id" || select_tool "$id"; done; }

# Selecting a tool selects the tools it REQUIRES, when they're missing.
add_requirements() {
  local i r
  for i in "${!IDS[@]}"; do
    is_selected "${IDS[i]}" || continue
    for r in ${REQS[i]}; do
      index_of "$r" >/dev/null || die "${IDS[i]} requires unknown tool $r"
      if ! is_selected "$r" && ! is_installed "$r"; then
        say "  ${IDS[i]} needs $r, adding it"
        select_tool "$r"
      fi
    done
  done
}

print_list() { # [menu]
  local i mark status
  for i in "${!IDS[@]}"; do
    case "${STATUSES[i]}" in
      installed) status="${GRN}installed$RST" ;;
      "")        status="" ;;
      *)         status="$YEL${STATUSES[i]}$RST" ;;
    esac
    if [ "${1:-}" = menu ]; then
      if is_selected "${IDS[i]}"; then mark="${GRN}[x]$RST"; else mark="[ ]"; fi
      printf ' %2d) %s %-12s %s%s%s %s\n' "$((i + 1))" "$mark" "${IDS[i]}" "$DIM" "${DESCS[i]}" "$RST" "$status"
    else
      printf '  %-12s %-58s %s\n' "${IDS[i]}" "${DESCS[i]}" "$status"
    fi
  done
}

menu() {
  local input word from to n
  while :; do
    printf '\n%sSelect tools to install%s %s(missing tools are selected)%s\n\n' "$B" "$RST" "$DIM" "$RST"
    print_list menu
    printf '\nNumbers toggle (e.g. "2 5" or "6-9"), a = all, n = none, Enter = install, q = quit\n> '
    read -r input <"$TTY" || input=""
    [ -z "$input" ] && return 0
    for word in $input; do
      case "$word" in
        q|Q) say "Nothing installed."; exit 0 ;;
        a|A) for n in "${IDS[@]}"; do select_tool "$n"; done ;;
        n|N) SELECTED=" " ;;
        *[!0-9-]*|-*|*-) warn "ignored: $word" ;;
        *-*)
          from="${word%-*}" to="${word#*-}"
          for ((n = from; n <= to; n++)); do [ -n "${IDS[n - 1]:-}" ] && toggle_tool "${IDS[n - 1]}"; done ;;
        *)
          if [ "$word" -ge 1 ] && [ -n "${IDS[word - 1]:-}" ]; then toggle_tool "${IDS[word - 1]}"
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
(apt, dnf, pacman, Homebrew, or release binaries in $BIN_DIR).
With no options, a menu lets you choose. Every missing tool starts selected.

Options:
  -a, --all             install every missing tool without the menu
  -o, --only LIST       install only these tools, comma separated (e.g. yazi,fd,jq)
  -y, --yes             answer yes to every question (implies --all without --only)
  -n, --dry-run         print the commands without running them
      --brew            on Linux, use Homebrew instead of the system package manager
      --list            list the tools and whether they're installed
      --ids             print the tool IDs, one per line
      --uninstall TOOL  run a tool's uninstall step (e.g. rex-review)
  -h, --help            show this help

Each tool is a file in tools/; see tools/_TEMPLATE.sh to add one.

Tools:
EOF
  print_list
}

main() {
  local mode=menu only="" target="" id i
  while [ $# -gt 0 ]; do
    case "$1" in
      -a|--all)     mode=all ;;
      -o|--only)    [ $# -ge 2 ] || die "--only needs a list"; only="$2"; mode=only; shift ;;
      --only=*)     only="${1#*=}"; mode=only ;;
      -y|--yes)     YES=1 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      --brew)       USE_BREW=1 ;;
      --ids)        tool_ids; exit 0 ;;
      --list)       mode=list ;;
      --uninstall)  [ $# -ge 2 ] || die "--uninstall needs a tool"; target="$2"; mode=uninstall; shift ;;
      -h|--help)    mode=help ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done
  case "$OS" in Darwin|Linux) ;; *) die "unsupported system: $OS" ;; esac

  if [ "$mode" = uninstall ]; then
    tool_file "$target" >/dev/null || die "unknown tool: $target (see --list)"
    info "Uninstalling $target"
    in_tool "$target" t_uninstall
    exit
  fi

  load_tools
  case "$mode" in
    help) usage; exit 0 ;;
    list) print_list; exit 0 ;;
  esac
  [ "$mode" = menu ] && { [ "$YES" = 1 ] || [ -z "$TTY" ]; } && mode=all

  case "$mode" in
    all)  select_missing ;;
    only) for id in $(printf '%s' "$only" | tr ',' ' '); do
            index_of "$id" >/dev/null || die "unknown tool: $id (see --list)"
            select_tool "$id"
          done ;;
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

  detect_pm
  info "Installing:$todo ${DIM}(with $PM)$RST"
  [ -n "$SUDO" ] && [ "$DRY_RUN" = 0 ] && sudo -v
  [ "$PM" != brew ] && pm_refresh

  local done_list="" skipped="" failed=""
  for id in $todo; do
    if in_tool "$id" t_installed; then skipped="$skipped $id"; continue; fi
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
