# The tool table and the selection, shared by install.sh and uninstall.sh.
# Sourced after lib/tool.sh.

# ---------------------------------------------------------------- tool table

# Parallel arrays, loaded once: IDS, DESCS, REQS, STATUSES.
load_tools() {
  local id meta i=0
  IDS=() DESCS=() REQS=() STATUSES=()
  for id in $(tool_ids); do
    meta="$(in_tool "$id" t_meta)" || die "tools: failed to load $id"
    [ "$meta" = SKIP ] && continue   # not for this platform (ONLY_ON)
    IDS[i]="$id"
    DESCS[i]="$(printf '%s' "$meta" | cut -f1)"
    REQS[i]="$(printf '%s' "$meta" | cut -f2)"
    STATUSES[i]="$(printf '%s' "$meta" | cut -f3)"
    i=$((i + 1))
  done
}

index_of() { local i; for i in "${!IDS[@]}"; do [ "${IDS[i]}" = "$1" ] && { echo "$i"; return 0; }; done; return 1; }
is_installed() { local i; i="$(index_of "$1")" && [ "${STATUSES[i]}" = installed ]; }
# Present at all: installed, or partly (e.g. "skill missing", "update pending").
is_present()   { local i; i="$(index_of "$1")" && [ -n "${STATUSES[i]}" ]; }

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

print_list() {
  local i status w=0
  # Size the description column to the longest one, so statuses line up.
  for i in "${!DESCS[@]}"; do [ "${#DESCS[i]}" -gt "$w" ] && w="${#DESCS[i]}"; done
  for i in "${!IDS[@]}"; do
    case "${STATUSES[i]}" in
      installed) status="${GRN}installed$RST" ;;
      "")        status="" ;;
      *)         status="$YEL${STATUSES[i]}$RST" ;;
    esac
    printf '  %-22s %-*s  %s\n' "${IDS[i]}" "$w" "${DESCS[i]}" "$status"
  done
}

# Keep only the tools that are present, for uninstalling.
keep_present() {
  local i n=0 ids=() descs=() reqs=() statuses=()
  for i in "${!IDS[@]}"; do
    [ -n "${STATUSES[i]}" ] || continue
    ids[n]="${IDS[i]}" descs[n]="${DESCS[i]}" reqs[n]="${REQS[i]}" statuses[n]="${STATUSES[i]}"
    n=$((n + 1))
  done
  IDS=(${ids[@]+"${ids[@]}"}) DESCS=(${descs[@]+"${descs[@]}"})
  REQS=(${reqs[@]+"${reqs[@]}"}) STATUSES=(${statuses[@]+"${statuses[@]}"})
}

select_only() { # comma-separated IDs
  local id
  for id in $(printf '%s' "$1" | tr ',' ' '); do
    index_of "$id" >/dev/null || die "unknown tool: $id (see --list)"
    select_tool "$id"
  done
}

