# Shared start for the container tests: base packages, PATH and helpers.
cd /repo
if command -v apt-get >/dev/null; then apt-get update -qq && apt-get install -y -qq curl ca-certificates git make >/dev/null 2>&1
elif command -v dnf >/dev/null; then dnf install -y -q git make >/dev/null 2>&1
elif command -v zypper >/dev/null; then zypper -n -q install git make curl tar gzip >/dev/null 2>&1
elif command -v pacman >/dev/null; then sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf; fi
export PATH="$HOME/.local/bin:$PATH"
fail=0
step() { printf '\n--- %s\n' "$*"; }
ok()   { printf '  ok   %s\n' "$*"; }
bad()  { printf '  FAIL %s\n' "$*"; fail=1; }
check() { local what="$1"; shift; if "$@"; then ok "$what"; else bad "$what"; fi; }
# Tools the list shows with any status, and every tool ID.
present() { ./install.sh --list | awk 'NF > 0 && $NF != "" && $0 ~ /(installed|pending|missing)$/ {print $1}' | sort; }
all_ids() { ./install.sh --ids | sort; }
