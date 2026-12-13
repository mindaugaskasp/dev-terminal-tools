# dev-terminal-tools

Installs a set of terminal tools for development on macOS and Linux, and sets
up a Rex review tab for Claude Code changes.

```bash
git clone <this repo> dev-terminal-tools
cd dev-terminal-tools
make install        # or ./install.sh
```

A menu lists every tool, and every missing tool starts selected. Type numbers
to toggle (`2 5`, `6-9`), `a` for all, `n` for none, then press Enter.

## Make targets

| Target | What it does |
| --- | --- |
| `make install` | choose tools from the menu |
| `make all` | install every missing tool |
| `make <tool>` | install one tool, e.g. `make yazi`, `make k9s` |
| `make uninstall-<tool>` | run a tool's uninstall step, e.g. `make uninstall-rex-review` |
| `make list` | list tools and whether they're installed |
| `make dry-run` | show what `make all` would run |
| `make check` | syntax-check every script (and shellcheck, if installed) |
| `make test-linux` | install everything twice in Docker, on `DISTROS` |

Options: `YES=1` answers yes to every question, `DRY=1` only prints commands,
and `BREW=1` uses Homebrew on Linux. For example: `make all YES=1`,
`make rex-review DRY=1`.

`./install.sh --help` lists the same options for running it directly.
`BIN_DIR` (default `~/.local/bin`) sets where release binaries and links go.

## Tools

| Tool | What it is |
| --- | --- |
| claude-code | Claude Code (`claude`) from its official installer, plus the global rex-review skill |
| yazi | Terminal file manager with file previews |
| rex | Rex terminal: the macOS app, or the Linux server and CLI |
| rex-review | Rex review tab for Claude Code changes (see below) |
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
menu, to `--only`, and to `make <ID>`. Nothing else needs editing.

Most tools need only a description. By default, the script installs the
package named `ID` and checks for the command `ID`:

```bash
# tools/76-lazygit.sh
DESC="Git TUI"
```

Fields cover the common differences: package names per manager, the command
to check for, a Linux release download, links such as `fd` → `fdfind`, tools
it requires, and a next-step hint. Hooks cover anything else, such as adding a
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
| `install.sh` | the menu, options and install order; nothing tool-specific |
| `lib/core.sh` | output, questions, package managers, downloads, safe links |
| `lib/tool.sh` | loading tool files and the default install steps |
| `lib/claude.sh` | Claude Code `settings.json` edits and skill paths |
| `tools/*.sh` | one file per tool |
| `bin/rex-review` | the review tab command |
| `claude/skills/rex-review/SKILL.md` | the Claude Code skill |

## How tools are installed

- **macOS:** Homebrew. If Homebrew is missing, the script offers to install it.
- **Linux:** apt, dnf or pacman first. A tool the distribution doesn't package
  comes from Homebrew if it's installed, otherwise from the project's official
  release download into `BIN_DIR`.
- **Exceptions**, each in its tool file:
  - yazi: uses its official APT repository on apt.
  - rex: the `rex-app` cask on macOS (macOS 15 or later), with the app's CLI
    linked into `BIN_DIR`. On Linux, its official installer.
  - claude-code: the official installer, on both systems.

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

## Rex review tab

`rex-review` adds a Claude Code Stop hook. When Claude Code is running inside a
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

Installing `claude-code` also asks whether to install the **rex-review skill**
globally, into `~/.claude/skills/rex-review` (or `$CLAUDE_CONFIG_DIR/skills`).
If Claude Code is already installed, the script only asks about the skill.

The Stop hook opens the tab whenever a turn ends with changes. The skill
instead has Claude open it when a piece of work is finished: done, with its
checks passing. Claude then tells you the tab is open, and works through a
tuicr review you paste back. Both share one tab per repository, so they never
open two tabs for the same repo. The skill's source is
[`claude/skills/rex-review/SKILL.md`](claude/skills/rex-review/SKILL.md).

If you decline the skill, `make list` shows `installed, skill missing`, and
the next run asks again. A `rex-review` skill that this script didn't install
is never overwritten.

`make uninstall-rex-review` removes the hook, the command and the skill.
