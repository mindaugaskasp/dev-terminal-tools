# dev-terminal-tools

Installs a set of terminal tools for development on macOS and Linux, and sets
up a Rex review tab for Claude Code changes.

```bash
git clone git@github.com:mindaugaskasp/dev-terminal-tools.git
cd dev-terminal-tools
make install        # or ./install.sh
```

A menu lists every tool, and every missing tool starts selected:

| Key | Does |
| --- | --- |
| ↑ ↓ (or `k` `j`) | move |
| Tab or Space | toggle the tool and move down (Shift-Tab: move up) |
| `a` / `n` | select all / none |
| Enter | install the selection |
| `q` or Esc | quit without changes |

## Make targets

| Target | What it does |
| --- | --- |
| `make help` (or `make`) | targets grouped by task, options, examples, and the tool list |
| `make help <tool>...` | what a tool is and how it would be installed on this machine |
| `make install` | choose tools from the menu |
| `make install <tool>...` | install these tools, e.g. `make install yazi k9s` |
| `make install-all` | install every missing tool |
| `make check-outdated [tool...]` | check installed tools for newer versions; changes nothing |
| `make update [tool...]` | upgrade installed tools that have a newer version |
| `make uninstall` | choose tools to remove from a menu of installed ones |
| `make uninstall <tool>...` | remove these tools |
| `make uninstall-<tool>` | remove one tool, e.g. `make uninstall-rex-review-agent-skill` |
| `make uninstall-all` | remove every installed tool |
| `make list` | list tools and whether they're installed |
| `make dry-run` | show what `make install-all` would run |
| `make check` | syntax-check every script (and shellcheck, if installed) |
| `make test-linux` | install, update and uninstall everything in Docker, on `DISTROS` |
| `make test-uninstall-linux` | uninstall tool by tool in Docker and check nothing else goes |

Options: `YES=1` answers yes to every question, `DRY=1` only prints commands,
and `BREW=1` uses Homebrew on Linux. For example: `make install-all YES=1`,
`make uninstall bat DRY=1`.

`./install.sh --help` and `./uninstall.sh --help` list the same options for
running the scripts directly.
`BIN_DIR` (default `~/.local/bin`) sets where release binaries and links go.

## Tools

| Tool | What it is |
| --- | --- |
| claude-code | Claude Code (`claude`) from its official installer |
| yazi | Terminal file manager with file previews |
| yazi-config | yazi layout: no parent-folder column, file list 30%, preview 70%; `T` maximizes the preview (see below) |
| rex | Rex terminal: the macOS app, or the Linux server and CLI |
| rex-hotkey | macOS only: Ctrl+\` (the ~ key) shows Rex from any app, or hides it (see below) |
| harlequin | SQL IDE for the terminal: table tree, query editor, results grid; SQLite, DuckDB, Postgres, MySQL and MariaDB (see below) |
| rex-review-agent-skill | Rex review tab for Claude Code: the `rex-review` command, a Stop hook and the global skill (see below) |
| tuicr | Code review TUI that turns your comments into agent prompts |
| git-spice | Stacked Git branches and PRs |
| bat | `cat` with syntax highlighting and git changes |
| eza | Modern `ls` with git status, icons and a tree view |
| btop | System monitor for CPU, memory, disks and processes |
| k9s | Terminal UI for Kubernetes clusters |
| ffmpeg | Video and audio tools (video thumbnails in yazi) |
| poppler | PDF tools (PDF previews in yazi) |
| imagemagick | Image conversion (more image formats in yazi) |
| sevenzip | 7-Zip (archive previews in yazi) |
| jq | JSON processor |
| fd | Fast file finder |
| ripgrep | Fast text search (`rg`) |
| fzf | Fuzzy finder |
| zoxide | `cd` that learns your folders (`z`) |
| resvg | SVG renderer (SVG previews in yazi) |

## Adding a tool

Each tool is one file in [`tools/`](tools), named `NN-ID.sh`. `NN` sets the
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
[`tools/_TEMPLATE.sh`](tools/_TEMPLATE.sh) documents every field and hook.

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
| `claude/skills/rex-review/SKILL.md` | the Claude Code skill |
| `config/yazi/` | the yazi settings `yazi-config` installs |
| `macos/rex-hotkey.swift` | the global hotkey helper `rex-hotkey` builds |
| `test/*.sh` | the Linux tests `make test-linux` and `make test-uninstall-linux` run in containers |

## Platforms

Everything that differs between systems goes through one layer,
[`lib/pm.sh`](lib/pm.sh):

- **Package managers** are backends in [`lib/pm/`](lib/pm), one file each:
  apt, dnf, zypper, pacman and brew (plus cask for macOS apps). Each defines
  the same few operations: detect, available, install, installed, remove, and
  optionally refresh, version, latest, upgrade and keep.
  [`lib/pm/_README.sh`](lib/pm/_README.sh) lists them. Installing, updating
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

## How tools are installed

- **macOS:** Homebrew. If Homebrew is missing, the script offers to install it.
- **Linux:** the system's package manager first (apt, dnf, zypper or pacman).
  A tool the distribution doesn't package comes from Homebrew if it's
  installed, otherwise from the project's official release download into
  `BIN_DIR`.
- **Exceptions**, each in its tool file:
  - yazi: uses its official APT repository on apt.
  - rex: the `rex-app` cask on macOS (macOS 15 or later), with the app's CLI
    linked into `BIN_DIR`. On Linux, its official installer.
  - claude-code: the official installer, on both systems.

## Updating

`make check-outdated` lists each installed tool, how it was installed, and its
installed and latest versions. `make update` upgrades the outdated ones the
same way they were installed:

| Installed with | Checked with | Upgraded with |
| --- | --- | --- |
| Homebrew | `brew outdated` | `brew upgrade` |
| apt, dnf, zypper | the package manager's upgrade list | upgrading that package |
| pacman | `pacman -Qu` | not upgraded: Arch upgrades the whole system with `sudo pacman -Syu` |
| a release download | `--version` against the latest GitHub release | downloading the new release |
| the tool's own updater | `--version` against the latest version | `claude update`, `tuicr update` |

Rex.app on macOS, when not installed with Homebrew, updates itself: `make
update` reports a new version and leaves it to Rex's Check for Updates.
`rex-review-agent-skill` counts as outdated when the command or the skill in
this repository has changed.

## Uninstalling

`./uninstall.sh` (or `make uninstall`) removes tools the way they were
installed: `brew uninstall`, the system package manager, or deleting the
binaries this script downloaded into `BIN_DIR`, plus the links it made. It asks
before removing anything (default no) and needs `--yes` when there's no
terminal to ask on. Settings and data stay, such as `~/.claude` and `~/.config`.

Some removals are left to you, and the summary lists them: a tool installed
some other way (e.g. with cargo), and Rex.app when not installed with
Homebrew. Removing Claude Code from its official installer deletes
`~/.local/bin/claude` and `~/.local/share/claude`.

## Running it again

The script is safe to run any number of times:

- Installed tools are skipped, including ones in `BIN_DIR` that aren't on your
  PATH yet.
- Release binaries and copied files move into place in one step, so an
  interrupted run never leaves a half-written file.
- Links are only created where nothing exists or a link already does. A real
  file is never replaced.
- The Claude Code hook is added only once. `settings.json` is edited in place,
  so a symlinked file (e.g. from a dotfiles repo) stays a symlink. Nothing is
  written unless the result is valid JSON, and the previous version is kept as
  `settings.json.bak-dev-terminal-tools`.
- After each install, the script checks that the tool is really there.
- When `bin/rex-review` or the skill changes in the repository, the next run
  updates the installed copy.

## yazi layout

`yazi-config` installs [`config/yazi/`](config/yazi) into `~/.config/yazi`
(or `$YAZI_CONFIG_HOME`):

- `yazi.toml` sets the column ratio to `[0, 3, 7]`: no parent-folder column,
  the file list at 30% and the preview at 70%. yazi redraws to fill its Rex
  pane, so resizing the pane resizes the columns too; to change the split,
  edit `ratio` there.
- `keymap.toml` binds `T` to maximize the preview, and `T` again to restore
  it, with the official [toggle-pane](https://github.com/yazi-rs/plugins/tree/main/toggle-pane.yazi)
  plugin, which it adds with `ya pkg add`.

Each file is yours once you edit it: updates and `make uninstall-yazi-config`
only touch it while it's exactly what was installed (copies are kept in
`~/.local/state/dev-terminal-tools`). A file you wrote is never touched; with
your own `keymap.toml`, the plugin isn't added either.

## Databases: harlequin

`harlequin` is a DBeaver-style SQL IDE in the terminal: a catalog of
databases, tables and columns, a query editor with autocomplete, and a
results grid. On macOS it comes from Homebrew; on Linux, where distributions
don't package it, it's installed with `uv` (if present) or `pipx`, along with
its Postgres and MySQL adapters.

```bash
harlequin -a sqlite app.db                                   # SQLite (DuckDB: harlequin file.duckdb)
harlequin -a postgres "postgresql://me@localhost:5432/shop"  # Postgres
harlequin -a mysql -h 127.0.0.1 -p 3306 -U me --database shop  # MySQL or MariaDB
```

Save connections as profiles in `~/.harlequin.toml` (or run `harlequin
--config` for a wizard), then open one with `harlequin -P NAME`. Keys are the
command-line options without dashes; `${VAR}` reads the environment, which
keeps passwords out of the file:

```toml
default_profile = "local"       # what plain `harlequin` opens

[profiles.local]
adapter = "sqlite"
conn_str = ["~/data/app.db"]

[profiles.shop-prod]            # harlequin -P shop-prod
adapter = "mysql"               # MySQL and MariaDB
host = "db.example.com"
port = "3306"
user = "me"
password = "${SHOP_DB_PASSWORD}"
database = "shop"
```

Ctrl+Enter (or Ctrl+J) runs the query, F1 lists the keys, Ctrl+Q quits.

## Rex hotkey (macOS)

Rex's own key bindings (`rex.bind` in `init.lua`) only work while Rex is in
front. `rex-hotkey` adds a global one: **Ctrl+\`** (Control and the ~ key,
without Shift) shows Rex from any app, or hides it when it's in front, and
starts it when it isn't running.

It builds [`macos/rex-hotkey.swift`](macos/rex-hotkey.swift), a small helper
that registers the key with macOS (no Accessibility permission needed), into
`~/.local/bin/rex-hotkey`, and runs it from the LaunchAgent
`~/Library/LaunchAgents/com.dev-terminal-tools.rex-hotkey.plist`, so it starts
at login. Building needs the Swift compiler (`xcode-select --install`).

For another key: `REX_HOTKEY=ctrl+shift+space make install rex-hotkey`
(modifiers `ctrl`, `shift`, `alt`, `cmd`; keys `grave`, `space`, `a`-`z`,
`f1`-`f12`...; several keys separated by spaces). `REX_HOTKEY_DEBUG=1
rex-hotkey` logs each press, and `rex-hotkey --toggle` shows or hides Rex once.
If another app already owns the key, the helper exits and says so in
`~/Library/Logs/rex-hotkey.log`.

## Rex review tab

`rex-review-agent-skill` installs the `rex-review` command and adds a Claude
Code Stop hook. When Claude Code is running inside a
Rex terminal and a turn ends with uncommitted changes, the hook opens a
**Review** tab next to it:

1. The tab runs tuicr on the working tree, with a side-by-side diff and the
   file tree on the left. Add comments, then press `y` (or `:clip`) to copy the
   review as a prompt for the agent.
2. Press `e` on a file to open it in **yazi**, with that file highlighted.
   Quit yazi with `q` to return to the review.
3. Quit tuicr with `:q`. The tab then waits, and you can press `r` to review
   again or `q` to close it.
4. Once the changes are committed (the working tree is clean), the tab closes
   itself, even while tuicr is open.

Only one review tab opens per repository. The hook never blocks Claude Code
and does nothing outside Rex.

The tab gives tuicr its own copy of your tuicr config, with the layout above
put first, so plain `tuicr` runs elsewhere keep your own settings. tuicr hides
the file tree when only one file changed. In the tab, `:diff` switches the diff
layout and `<leader>e` shows or hides the tree.

| Setting | Effect |
| --- | --- |
| `REX_REVIEW=0` | turn the hook off in this shell |
| `REX_REVIEW_FOCUS=1` | switch to the review tab when it opens |
| `REX_REVIEW_EDITOR=nvim` | what `e` opens files with (default: yazi) |
| `REX_REVIEW_DIFF_VIEW=unified` | use the unified diff instead of side-by-side |
| `git config rex-review.enabled false` | turn the hook off for one repo |

An `editor` set in your tuicr `config.toml` takes precedence over
`REX_REVIEW_EDITOR`.

Run `rex-review open` to open a review tab by hand (`--no-focus` keeps your
current tab in front).

### Claude Code skill

When Claude Code is installed, `rex-review-agent-skill` also asks whether to
install the **rex-review skill** globally, into `~/.claude/skills/rex-review`
(or `$CLAUDE_CONFIG_DIR/skills`). Selected together, Claude Code installs
first.

The Stop hook opens the tab whenever a turn ends with changes. The skill
instead has Claude open it when a piece of work is finished: done, with its
checks passing. Claude then tells you the tab is open, and works through a
tuicr review you paste back. Both share one tab per repository, so they never
open two tabs for the same repo. The skill's source is
[`claude/skills/rex-review/SKILL.md`](claude/skills/rex-review/SKILL.md).

If you decline the skill, `make list` shows `skill missing`, and the next run
asks again. A `rex-review` skill that this script didn't install
is never overwritten.

`make uninstall-rex-review-agent-skill` removes the hook, the command and the
skill.
