# Databases

[harlequin](https://harlequin.sh) is a DBeaver-style SQL IDE in the
terminal. `db-shortcuts` adds quick ways to open your saved connections and
to bring them over from DBeaver.

## Opening a connection

| How | Does |
| --- | --- |
| **Cmd+Shift+O** in Rex | pick a saved connection; it opens in a new tab (also "Open Database…" in the command palette), beside its saved queries in `~/sql/NAME` (Ctrl+S saves, Ctrl+O opens) |
| `db` | the same list in any terminal, with fzf |
| `db NAME` | open connection NAME |
| `db -l` | list the connections |

The Rex picker also has **New connection…** (harlequin's setup wizard) and
**Edit connections** (opens `~/.harlequin.toml` in `$EDITOR`). Connections
open in your login shell, so variables from your shell profile, such as
passwords, are set. The action lives in
[`config/rex/harlequin.lua`](../config/rex/harlequin.lua); to use another key,
replace its line in `~/.config/rex/init.lua` with
`require("dev-terminal-tools.harlequin").setup{ key = "alt+cmd+o" }` and run
`rex config reload`.

## Importing from DBeaver

```bash
dbeaver-to-harlequin -n   # preview      (or: make dbeaver-to-harlequin DRY=1)
dbeaver-to-harlequin      # add them to ~/.harlequin.toml (or: make dbeaver-to-harlequin)
dbeaver-to-harlequin --passwords --hard-reset   # redo an earlier import, now with passwords
                                                # (or: make dbeaver-to-harlequin PASSWORDS=1 RESET=1)
```

It reads every DBeaver project and adds a profile for each MySQL, MariaDB,
PostgreSQL, SQLite and DuckDB connection, with host, port, database and user.
Other databases are listed as skipped. Running it again adds only new
connections, and the file is backed up before each change. Installing
`db-shortcuts` offers to run it when it finds DBeaver's data.

Passwords stay out unless you pass `--passwords` (the file is then readable
only by you). Without it, each profile gets a line such as
`password = "${DB_PASSWORD_SHOP_PROD}"`: export that variable in your shell
profile (until you do, harlequin says it isn't set). A connection that went through an SSH tunnel
in DBeaver is marked in the file; harlequin doesn't open tunnels, so start
one with `ssh -L` first.

## harlequin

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

In harlequin, Ctrl+Enter (or Ctrl+J) runs the query, F1 lists the keys, and
Ctrl+Q quits.
