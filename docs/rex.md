# Rex

The review tab for Claude Code changes, and the global hotkey setting.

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

Run `rex-review open` (or `make review`) to open a review tab by hand
(`--no-focus`, or `FOCUS=0` with make, keeps your current tab in front).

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
[`claude/skills/rex-review/SKILL.md`](../claude/skills/rex-review/SKILL.md).

If you decline the skill, `make list` shows `skill missing`, and the next run
asks again. A `rex-review` skill that this script didn't install
is never overwritten.

`make uninstall-rex-review-agent-skill` removes the hook, the command and the
skill.

## Global hotkey (macOS)

Rex's own key bindings (`rex.bind` in `init.lua`) only work while Rex is in
front. For a key that shows Rex from any app, or hides it when it's in front,
use Rex → Settings → Global Shortcuts and record it there (e.g. **Ctrl+\`**).
Rex's Quick Terminal takes Ctrl+\` by default: clear or change that one first.
