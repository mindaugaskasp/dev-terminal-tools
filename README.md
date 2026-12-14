# dev-terminal-tools

One command sets up a terminal for development on macOS and Linux: Rex,
Claude Code with a review tab, yazi, harlequin for databases, and everyday
CLI tools.

## Install

```bash
git clone git@github.com:mindaugaskasp/dev-terminal-tools.git
cd dev-terminal-tools
make install
```

Pick tools in the menu (↑↓ move, Space toggles, Enter installs), or install
everything with `make install-all`. Running it again is safe: it only adds
what's missing.

## Forgot a shortcut?

```bash
keys          # or: make keys
```

prints every shortcut and command set up here, read from your config files
each time, so it's never out of date. The ones you'll use most:

| Keys | Does |
| --- | --- |
| Ctrl+\` | show or hide Rex from any app (macOS) |
| Cmd+Shift+O | open a saved database connection in Rex |
| `db` (or `make db`) | the same in any terminal |
| `e` in the review tab | open the file in yazi |
| `T` in yazi | maximize the preview |

## Everyday commands

| Command | Does |
| --- | --- |
| `make check-outdated` | list tools with a newer version |
| `make update` | upgrade them |
| `make install <tool>` | install one tool, e.g. `make install k9s` |
| `make uninstall <tool>` | remove one |
| `make help` | everything else; `make help <tool>` explains one tool |

## More

- [Tools](docs/tools.md): what each tool is and how it's installed
- [Commands](docs/commands.md): every make target, updating, uninstalling
- [Rex](docs/rex.md): the Claude Code review tab and the global hotkey setting
- [Databases](docs/databases.md): harlequin, saved connections, DBeaver import
- [yazi](docs/yazi.md): the layout and keys
- [Adding tools and platforms](docs/contributing.md)
