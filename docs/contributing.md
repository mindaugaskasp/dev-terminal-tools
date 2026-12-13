# Adding tools and platforms

How the scripts are put together.

## Adding a tool

Each tool is one file in [`tools/`](../tools), named `NN-ID.sh`. `NN` sets the
menu order, and `ID` is the tool's name. Adding a file adds the tool to the
menu, to `make install <ID>`, `make update`, and `make uninstall`. Nothing else
needs editing.

Most tools need only a description. By default, the script installs the
package named `ID` and checks for the command `ID`:

```bash
# tools/76-lazygit.sh
DESC="Git TUI"
```

Fields cover the common differences: package names per manager, the command
to check for, a Linux release download, links such as `fd` → `fdfind`, tools
it requires, a next-step hint, and how to find its version and update it.
Hooks cover anything else, such as adding a
package repository or writing a config file.
[`tools/_TEMPLATE.sh`](../tools/_TEMPLATE.sh) documents every field and hook.

```bash
# tools/71-fd.sh
DESC="Fast file finder"
BINS="fd fdfind"
PKG_apt="fd-find" PKG_dnf="fd-find"
LINKS="fd=fdfind"
```

### Layout

| Path | What it holds |
| --- | --- |
| `install.sh` | installing, checking for updates and upgrading; nothing tool-specific |
| `uninstall.sh` | removing tools; nothing tool-specific |
| `lib/core.sh` | output, questions, downloads, safe links |
| `lib/pm.sh` | the platform layer: distro, package manager, per-platform fields and hooks |
| `lib/pm/*.sh` | one backend per package manager: apt, dnf, zypper, pacman, brew, cask |
| `lib/tool.sh` | loading tool files and the default install steps |
| `lib/table.sh` | the tool list and selection, shared by both scripts |
| `lib/menu.sh` | the arrow-key menu |
| `lib/update.sh` | finding how a tool was installed, its versions, and upgrading it |
| `lib/remove.sh` | the default uninstall steps |
| `lib/claude.sh` | Claude Code `settings.json` edits and skill paths |
| `tools/*.sh` | one file per tool |
| `bin/rex-review` | the review tab command |
| `bin/db`, `bin/dbeaver-to-harlequin` | the database commands `db-shortcuts` installs |
| `bin/keys` | the shortcut cheat sheet |
| `claude/skills/rex-review/SKILL.md` | the Claude Code skill |
| `config/yazi/` | the yazi settings `yazi-config` installs |
| `config/rex/harlequin.lua` | the Rex Cmd+Shift+O action `db-shortcuts` installs |
| `docs/` | this documentation |
| `macos/rex-hotkey.swift` | the global hotkey helper `rex-hotkey` builds |
| `macos/rex-hotkey-debug` | `make rex-hotkey-debug`: logs hotkey presses |
| `test/*.sh` | the Linux tests `make test-linux` and `make test-uninstall-linux` run in containers |

## Platforms

Everything that differs between systems goes through one layer,
[`lib/pm.sh`](../lib/pm.sh):

- **Package managers** are backends in [`lib/pm/`](../lib/pm), one file each:
  apt, dnf, zypper, pacman and brew (plus cask for macOS apps). Each defines
  the same few operations: detect, available, install, installed, remove, and
  optionally refresh, version, latest, upgrade and keep.
  [`lib/pm/_README.sh`](../lib/pm/_README.sh) lists them. Installing, updating
  and uninstalling only call these operations, so supporting another manager
  (apk, xbps, nix...) means adding one file. `PM_ORDER` sets which managers
  to look for, first found wins.
- **Distros** are read from `/etc/os-release`: `DISTRO` is its `ID`
  (ubuntu, fedora, opensuse-tumbleweed...) and `DISTRO_LIKE` its families
  (`ID_LIKE`: debian, rhel, suse...).
- **Platform-only tools** set `ONLY_ON` (e.g. `ONLY_ON="macos"`); elsewhere
  they're hidden from the menu and the targets.
- **Tool fields and hooks** can be set per platform with a suffix. The most
  specific wins: distro, then family, then package manager, then none.

```bash
PKG_apt="poppler-utils"   # Debian, Ubuntu...
PKG_zypper="poppler-tools"
PKG_suse="-"              # whole openSUSE family: use the release download
tool_pre_install_apt() { ...add an APT repository... }
```

Every script has a make target; add one when adding a script, and add the
script to `SH_SCRIPTS` (or `PY_SCRIPTS`) in the Makefile so `make check`
covers it.
