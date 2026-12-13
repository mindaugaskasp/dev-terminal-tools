# harlequin: a terminal SQL IDE (table tree, query editor, results grid).
# Homebrew packages it; Linux distributions don't, so there it's installed as
# a Python app with uv (when present) or pipx, with the Postgres and MySQL
# adapters (the MySQL one also connects to MariaDB). SQLite and DuckDB are
# built in.
DESC="SQL IDE for the terminal: browse tables, run queries (SQLite, DuckDB, Postgres, MySQL/MariaDB)"
PKG="-"                  # no distribution packages...
PKG_brew="harlequin"     # ...but Homebrew has it, on macOS and as a Linux fallback
HINT="harlequin: 'harlequin -a sqlite file.db', 'harlequin -a postgres \"postgresql://user@host/db\"', or for MySQL/MariaDB 'harlequin -a mysql -h host -U user --database db'; 'harlequin --config' saves connections. Ctrl+Q quits, F1 shows the keys."

PY_SPEC="harlequin[postgres,mysql]"
PIPX_PKG="pipx"; PIPX_PKG_zypper="python3-pipx"; PIPX_PKG_pacman="python-pipx"

# How it's installed here: brew, uv, pipx, or nothing.
py_method() {
  if have uv && uv tool list 2>/dev/null | grep -q '^harlequin '; then echo uv
  elif have pipx && pipx list --short 2>/dev/null | grep -q '^harlequin '; then echo pipx
  fi
}

tool_install() {
  if [ "$OS" = Darwin ] || have brew; then generic_install; return; fi
  if have uv; then
    run env UV_TOOL_BIN_DIR="$BIN_DIR" uv tool install "$PY_SPEC"; return
  fi
  if ! have pipx; then
    pkg_install "$(field_for "$PM" PIPX_PKG)" || return 1
  fi
  run env PIPX_BIN_DIR="$BIN_DIR" pipx install "$PY_SPEC"
}

# Python installs: compare with the latest release on PyPI.
tool_latest_version() {
  curl -fsSL https://pypi.org/pypi/harlequin/json 2>/dev/null \
    | grep -o '"version": *"[^"]*"' | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/'
}

tool_check() {
  local m; m="$(py_method)"
  [ -n "$m" ] || { generic_check; return; }
  local installed latest
  installed="$(installed_version)" latest="$(latest_version)"
  printf '%s\t%s\t%s\t%s\n' "$m" "${installed:--}" "${latest:--}" "$(version_state "$installed" "$latest")"
}

tool_update() {
  case "$(py_method)" in
    uv)   run env UV_TOOL_BIN_DIR="$BIN_DIR" uv tool upgrade harlequin ;;
    pipx) run env PIPX_BIN_DIR="$BIN_DIR" pipx upgrade harlequin ;;
    *)    generic_update ;;
  esac
}

tool_uninstall() {
  case "$(py_method)" in
    uv)   run env UV_TOOL_BIN_DIR="$BIN_DIR" uv tool uninstall harlequin ;;
    pipx) run env PIPX_BIN_DIR="$BIN_DIR" pipx uninstall harlequin ;;
    *)    generic_uninstall ;;
  esac
}
