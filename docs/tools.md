# Tools

What each tool is and how it gets onto your machine.

## Tools

| Tool | What it is |
| --- | --- |
| claude-code | Claude Code (`claude`) from its official installer |
| yazi | Terminal file manager with file previews |
| yazi-config | yazi layout: no parent-folder column, file list 30%, preview 70%; `T` maximizes the preview (see [yazi](yazi.md)) |
| rex | Rex terminal: the macOS app, or the Linux server and CLI |
| rex-hotkey | macOS only: Ctrl+\` (the ~ key) shows Rex from any app, or hides it (see [Rex](rex.md)) |
| harlequin | SQL IDE for the terminal: table tree, query editor, results grid; SQLite, DuckDB, Postgres, MySQL and MariaDB (see [Databases](databases.md)) |
| db-shortcuts | Cmd+Shift+O in Rex and `db` to open saved connections; `dbeaver-to-harlequin` (see [Databases](databases.md)) |
| rex-review-agent-skill | Rex review tab for Claude Code: the `rex-review` command, a Stop hook and the global skill (see [Rex](rex.md)) |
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
| keys | `keys`: prints every shortcut set up here, read from your configs each time |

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
