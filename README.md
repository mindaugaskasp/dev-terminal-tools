# dev-terminal-tools

One script that installs a set of terminal tools for development on macOS and
Linux. It also sets up a Rex review tab for Claude Code changes.

```bash
git clone <this repo> dev-terminal-tools
cd dev-terminal-tools
./install.sh
```

A menu lists every tool, and every missing tool starts selected. Type numbers
to toggle (`2 5`, `6-9`), `a` for all, `n` for none, then press Enter.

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

## Options

```text
-a, --all               install every missing tool without the menu
-o, --only LIST         install only these tools, e.g. --only yazi,fd,jq
-y, --yes               answer yes to every question (implies --all)
-n, --dry-run           print the commands without running them
    --brew              on Linux, use Homebrew instead of apt/dnf/pacman
    --list              list the tools and whether they're installed
    --uninstall-review  remove rex-review, its Claude Code hook and skill
```

`BIN_DIR` (default `~/.local/bin`) sets where release binaries and links go.

## How tools are installed

- **macOS:** Homebrew. If Homebrew is missing, the script offers to install it.
  Rex comes from the `rex-app` cask (macOS 15 or later), and the script links
  the app's `rex` CLI into `BIN_DIR` when it isn't on your PATH.
- **Linux:** apt, dnf or pacman first. Tools a distribution doesn't package
  come from Homebrew if it's installed, otherwise from the project's official
  release binaries in `BIN_DIR`. On apt, yazi comes from its official APT
  repository. Rex uses its official installer, which adds the Rex package
  repository.

## Running it again

The script is safe to run any number of times:

- Tools that are already installed are skipped, including ones in `BIN_DIR`
  that aren't on your PATH yet.
- Release binaries download to a temporary folder and move into place in one
  step, so an interrupted run never leaves a half-written binary.
- Links (`rex`, `fd` → `fdfind`, `bat` → `batcat`) are only created where nothing exists or a
  link already does. A real file is never replaced.
- The Claude Code hook is added only once. `settings.json` is edited in place,
  so a symlinked file (e.g. from a dotfiles repo) stays a symlink. Nothing is
  written unless the result is valid JSON, and the previous version is kept as
  `settings.json.bak-rex-review`.
- After each install, the script checks the tool is really there, and reports
  it as failed if it isn't.

## Rex review tab

`rex-review` adds a Claude Code Stop hook. When Claude Code is running inside a
Rex terminal and a turn ends with uncommitted changes, the hook opens a
**Review** tab next to it:

1. The tab runs `tuicr -w` on the working tree. Add comments, then press `y`
   (or `:clip`) to copy the review as a prompt for the agent.
2. Press `e` on a file to open it in **yazi**, with that file highlighted.
   Quit yazi with `q` to return to the review.
3. Quit tuicr with `:q`. The tab then waits, and you can press `r` to review
   again or `q` to close it.
4. Once the changes are committed (the working tree is clean), the tab closes
   itself, even while tuicr is open.

Only one review tab opens per repository. The hook never blocks Claude Code
and does nothing outside Rex.

| Setting | Effect |
| --- | --- |
| `REX_REVIEW=0` | turn the hook off in this shell |
| `REX_REVIEW_FOCUS=1` | switch to the review tab when it opens |
| `REX_REVIEW_EDITOR=nvim` | what `e` opens files with (default: yazi) |
| `git config rex-review.enabled false` | turn the hook off for one repo |

Run `rex-review open` to open a review tab by hand (`--no-focus` keeps your
current tab in front).

### Claude Code skill

Installing `claude-code` also asks whether to install the **rex-review skill**
globally, into `~/.claude/skills/rex-review` (or `$CLAUDE_CONFIG_DIR/skills`).
If Claude Code is already installed, the script only asks about the skill.

The Stop hook opens the tab whenever a turn ends with changes. The skill
instead has Claude open it when a piece of work is finished: done, with its
checks passing. Claude then tells you the tab is open, and works through a
tuicr review you paste back. Both use one tab per repository, so they never
open two tabs for the same repo. The skill's source is
[`claude/skills/rex-review/SKILL.md`](claude/skills/rex-review/SKILL.md).

If you decline, `--list` shows `installed, skill missing`, and the next run
asks again. A `rex-review` skill that this script didn't install is never
overwritten. An updated skill in the repository replaces the installed copy on
the next run.

`./install.sh --uninstall-review` removes the hook, the command and the skill.

An `editor` set in tuicr's own `config.toml` takes precedence over
`REX_REVIEW_EDITOR`.
