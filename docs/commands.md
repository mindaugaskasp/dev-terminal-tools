# Commands

Everything `make` does, and what to expect from running it.

## The menu

`make install` and `make uninstall` open a menu of tools. Every missing tool
starts selected when installing; nothing is selected when uninstalling.

| Key | Does |
| --- | --- |
| ↑ ↓ (or `k` `j`) | move |
| Tab or Space | toggle the tool and move down (Shift-Tab: move up) |
| `a` / `n` | select all / none |
| Enter | go ahead with the selection |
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
| `make keys [topic]` | print every shortcut and command (`rex`, `yazi`, `review`, `db`) |
| `make db [name]` | open a saved database connection; `make db list` lists them |
| `make review [dir]` | open a review tab (tuicr) for this repo or `dir`; run it inside Rex. `FOCUS=0` keeps your tab in front |
| `make rex-toggle` | show or hide Rex once, like Ctrl+\` (macOS) |
| `make rex-hotkey-debug` | log each hotkey press, to see which key combination works; Ctrl+C stops (macOS) |
| `make dbeaver-to-harlequin` | copy DBeaver's connections into harlequin (`DRY=1` previews, `PASSWORDS=1` copies passwords) |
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
