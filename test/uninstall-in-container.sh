#!/usr/bin/env bash
# Runs inside a fresh Linux container (make test-uninstall-linux): checks
# uninstall.sh tool by tool, its safety checks, the menu, and what it leaves.
set -u
. /repo/test/setup.sh

# A package that's already unneeded before we start must survive: removal
# only cleans up after the tools it removes.
step "setup: an unrelated, already-unneeded package"
if command -v apt-get >/dev/null; then
  apt-get install -y -qq hello >/dev/null 2>&1 && apt-mark auto hello >/dev/null
elif command -v dnf >/dev/null; then
  dnf install -y -q hello >/dev/null 2>&1 && { dnf mark dependency hello >/dev/null 2>&1 || dnf mark remove hello >/dev/null 2>&1; }
elif command -v zypper >/dev/null; then
  zypper -n -q install hello >/dev/null 2>&1   # zypper can't mark it; removal never cleans dependencies there
fi
check "hello installed and marked as a dependency" command -v hello

step "install everything"
./install.sh --yes >/tmp/install.log 2>&1 || { bad "install"; tail -20 /tmp/install.log; }
check "every tool installed" [ "$(present)" = "$(all_ids)" ]
check "rex-review hook registered" grep -q 'rex-review hook' "$HOME/.claude/settings.json"
check "rex-review skill installed" [ -f "$HOME/.claude/skills/rex-review/SKILL.md" ]
if command -v batcat >/dev/null; then check "bat works (Debian calls it batcat)" command -v bat; fi
if command -v fdfind >/dev/null; then check "fd works (Debian calls it fdfind)" command -v fd; fi

step "refusals: unknown tool, no terminal, dry run"
./uninstall.sh --yes nosuchtool >/tmp/out 2>&1; check "unknown tool is an error" [ $? = 1 ]
./uninstall.sh jq </dev/null >/tmp/out 2>&1; rc=$?
check "no terminal and no --yes: refuses (exit $rc)" [ $rc = 1 ]
check "  ...and says why" grep -q 'pass --yes' /tmp/out
check "  ...and jq is still there" command -v jq
./uninstall.sh --all --yes --dry-run >/tmp/out 2>&1
check "dry run removes nothing" [ "$(present)" = "$(all_ids)" ]

step "menu: Tab on the first tool, Enter, then answer no; then yes"
printf '\t\rn\n' | script -qec ./uninstall.sh /dev/null >/tmp/menu.log 2>&1
check "answering no keeps everything" grep -q 'Nothing uninstalled' /tmp/menu.log
check "  ...and every tool is still there" [ "$(present)" = "$(all_ids)" ]
printf 'q' | script -qec ./uninstall.sh /dev/null >/tmp/menu.log 2>&1
check "q quits without removing" [ "$(present)" = "$(all_ids)" ]

step "each tool on its own, with make uninstall-<tool>"
for id in $(./install.sh --ids); do
  before="$(present)"
  make -s uninstall-"$id" YES=1 >/tmp/one.log 2>&1 || { bad "$id: make uninstall-$id failed"; tail -5 /tmp/one.log; continue; }
  after="$(present)"
  expected="$(printf '%s\n' "$before" | grep -vx "$id")"
  if [ "$after" = "$expected" ]; then ok "$id removed, nothing else"
  else
    bad "$id: expected only $id to go"
    echo "      gone too: $(comm -23 <(echo "$expected") <(echo "$after") | tr '\n' ' ')"
    echo "      still there: $(echo "$after" | grep -x "$id")"
    grep -E 'left to you|failed|warning' /tmp/one.log | sed 's/^/      /'
  fi
done

step "what's left behind"
check "nothing listed as installed" [ -z "$(present)" ]
for b in claude yazi ya rex rex-review tuicr git-spice gs bat batcat eza btop k9s ffmpeg pdftoppm magick convert 7z 7zz jq fd fdfind rg fzf zoxide resvg; do
  hash -r; command -v "$b" >/dev/null && bad "$b still on PATH: $(command -v "$b")"
done
ok "checked commands on PATH"
check "no dangling links in ~/.local/bin" [ -z "$(find "$HOME/.local/bin" -xtype l 2>/dev/null)" ]
check "~/.local/bin holds nothing of ours" [ -z "$(ls -A "$HOME/.local/bin" 2>/dev/null)" ]
check "hook removed from settings.json" sh -c "! grep -q 'rex-review hook' '$HOME/.claude/settings.json'"
check "skill removed" [ ! -e "$HOME/.claude/skills/rex-review" ]
check "~/.claude kept" [ -d "$HOME/.claude" ]
check "Claude Code files removed" [ ! -e "$HOME/.local/share/claude" ]
check "the unrelated unneeded package survived" command -v hello
check "uninstalling again: nothing to do" sh -c "./uninstall.sh --all --yes 2>&1 | grep -q 'Nothing to uninstall'"
./uninstall.sh --yes jq >/tmp/out 2>&1
check "naming a tool that isn't installed says so" grep -q "jq isn't installed" /tmp/out

step "reinstall everything after uninstalling"
./install.sh --yes >/tmp/install2.log 2>&1 || { bad "reinstall"; tail -20 /tmp/install2.log; }
check "every tool installed again" [ "$(present)" = "$(all_ids)" ]
check "hook registered once" [ "$(grep -c 'rex-review hook' "$HOME/.claude/settings.json")" = 1 ]

step "make uninstall-all"
make -s uninstall-all YES=1 >/tmp/all.log 2>&1 || bad "make uninstall-all failed"
grep -E 'uninstalled:|left to you|failed' /tmp/all.log
check "nothing listed as installed" [ -z "$(present)" ]

exit $fail
