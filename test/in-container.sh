#!/usr/bin/env bash
# Runs inside a fresh Linux container (make test-linux): install everything,
# install again (must do nothing), check for updates, upgrade, then uninstall
# everything and check nothing is left.
set -u
. /repo/test/setup.sh

step "install everything"
./install.sh --yes >/tmp/install.log 2>&1 || fail=1
grep -E "installed:|failed:" /tmp/install.log

step "install again"
second="$(./install.sh --yes 2>&1 | tail -1)"; echo "$second"
[ "$second" = "Nothing to install: every tool is already installed." ] || fail=1

step "outdated"
./install.sh --outdated 2>&1 | tail -n +2 || fail=1

step "update"
./install.sh --update --yes >/tmp/update.log 2>&1 || { fail=1; cat /tmp/update.log; }
tail -4 /tmp/update.log

step "uninstall yazi only: the tools it pulled in stay"
./uninstall.sh --yes yazi 2>&1 | tail -1
gone="$(./install.sh --list | grep -v installed | awk '{print $1}' | tr '\n' ' ')"
echo "not installed now: $gone"
[ "$gone" = "yazi " ] || fail=1
./install.sh --yes --only yazi >/dev/null 2>&1 || fail=1

step "uninstall everything"
./uninstall.sh --all --yes >/tmp/uninstall.log 2>&1 || { fail=1; cat /tmp/uninstall.log; }
grep -E "uninstalled:|left to you:|failed:|warning" /tmp/uninstall.log
left="$(./install.sh --list | grep -c 'installed\|pending\|missing' || true)"
echo "still present: $left"; ./install.sh --list | grep 'installed\|pending\|missing'
[ "$left" = 0 ] || fail=1

step "uninstall again"
./uninstall.sh --all --yes 2>&1 | tail -1

exit $fail
