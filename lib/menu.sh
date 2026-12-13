# Keyboard menu for choosing tools. Sourced by install.sh. Plain bash 3.2,
# so it works before any other tool is installed.
#
#   ↑/↓ or j/k     move               a     select all
#   Tab / Space    toggle, move down  n     select none
#   Shift-Tab      toggle, move up    Enter install the selection
#   q / Esc        quit
#
# It reads the tool table (lib/table.sh): IDS, DESCS and STATUSES, and
# changes the selection. MENU_VERB says what Enter does: install or uninstall.

MENU_VERB="${MENU_VERB:-install}"

ESC=$'\033'

menu_rows() { # usable list rows for this terminal
  local rows; rows="$(stty size <"$TTY" 2>/dev/null | cut -d' ' -f1)"
  rows=$(( ${rows:-24} - 6 ))
  [ "$rows" -lt 5 ] && rows=5
  [ "$rows" -gt "${#IDS[@]}" ] && rows="${#IDS[@]}"
  echo "$rows"
}

menu_draw() { # cursor offset rows
  local cur="$1" off="$2" rows="$3" i mark status line n=0 w=0
  for i in "${!DESCS[@]}"; do [ "${#DESCS[i]}" -gt "$w" ] && w="${#DESCS[i]}"; done
  printf '%s[2K%sSelect tools to %s%s %s(%d of %d selected)%s\n' "$ESC" "$B" "$MENU_VERB" "$RST" "$DIM" \
    "$(count_selected)" "${#IDS[@]}" "$RST" >"$TTY"
  for ((i = off; i < off + rows; i++)); do
    if is_selected "${IDS[i]}"; then mark="${GRN}[x]$RST"; else mark="[ ]"; fi
    case "${STATUSES[i]}" in
      installed) status="${GRN}installed$RST" ;;
      "")        status="" ;;
      *)         status="$YEL${STATUSES[i]}$RST" ;;
    esac
    line="$(printf '%s %-22s %s%-*s%s  %s' "$mark" "${IDS[i]}" "$DIM" "$w" "${DESCS[i]}" "$RST" "$status")"
    if [ "$i" = "$cur" ]; then printf '%s[2K%s>%s %s\n' "$ESC" "$BLU$B" "$RST" "$line" >"$TTY"
    else printf '%s[2K  %s\n' "$ESC" "$line" >"$TTY"; fi
    n=$((n + 1))
  done
  local more=""
  [ "$off" -gt 0 ] && more="↑ more  "
  [ $((off + rows)) -lt "${#IDS[@]}" ] && more="${more}↓ more"
  printf '%s[2K%s%s%s\n' "$ESC" "$DIM" "$more" "$RST" >"$TTY"
  printf '%s[2K%s↑↓ move · Tab/Space toggle · a all · n none · Enter %s · q quit%s\n' \
    "$ESC" "$DIM" "$MENU_VERB" "$RST" >"$TTY"
  # Back to the top, ready for the next draw.
  printf '%s[%dA' "$ESC" $((rows + 3)) >"$TTY"
}

count_selected() { local id n=0; for id in "${IDS[@]}"; do is_selected "$id" && n=$((n + 1)); done; echo "$n"; }

# menu: returns 0 to install the selection; exits on quit.
menu() {
  local cur=0 off=0 rows key rest last=$(( ${#IDS[@]} - 1 )) id
  rows="$(menu_rows)"
  EXIT_HOOKS="printf '%s[?25h' '$ESC' >'$TTY'"   # show the cursor again, even after Ctrl-C
  printf '%s[?25l' "$ESC" >"$TTY"
  while :; do
    [ "$cur" -lt "$off" ] && off="$cur"
    [ "$cur" -ge $((off + rows)) ] && off=$((cur - rows + 1))
    menu_draw "$cur" "$off" "$rows"
    IFS= read -rsn1 key <"$TTY" || key=q
    if [ "$key" = "$ESC" ]; then
      rest=""; IFS= read -rsn2 -t 1 rest <"$TTY" || true
      case "$rest" in
        "[A") key=up ;; "[B") key=down ;; "[Z") key=backtab ;;
        "")   key=q ;;
        *)    key="" ;;
      esac
    fi
    case "$key" in
      up|k)         [ "$cur" -gt 0 ] && cur=$((cur - 1)) ;;
      down|j)       [ "$cur" -lt "$last" ] && cur=$((cur + 1)) ;;
      $'\t'|" ")    toggle_tool "${IDS[cur]}"; [ "$cur" -lt "$last" ] && cur=$((cur + 1)) ;;
      backtab)      toggle_tool "${IDS[cur]}"; [ "$cur" -gt 0 ] && cur=$((cur - 1)) ;;
      a|A)          for id in "${IDS[@]}"; do select_tool "$id"; done ;;
      n|N)          SELECTED=" " ;;
      "")           break ;;                                   # Enter
      q|Q)          printf '%s[%dB\n' "$ESC" $((rows + 3)) >"$TTY"; say "Nothing ${MENU_VERB}ed."; exit 0 ;;
    esac
  done
  printf '%s[%dB' "$ESC" $((rows + 3)) >"$TTY"
  printf '%s[?25h' "$ESC" >"$TTY"
  EXIT_HOOKS=""
}
