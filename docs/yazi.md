# yazi

## Layout and keys

`yazi-config` installs [`config/yazi/`](../config/yazi) into `~/.config/yazi`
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
