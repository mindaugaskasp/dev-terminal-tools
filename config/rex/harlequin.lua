-- Open saved harlequin connections from Rex. Installed by dev-terminal-tools
-- (harlequin-rex), which loads it from init.lua with:
--
--   require("dev-terminal-tools.harlequin").setup{}
--
-- Cmd+Shift+O (or "Open Database…" in the command palette) lists the profiles
-- in ~/.harlequin.toml; the one you pick opens in a new tab, running
-- harlequin -P NAME in your login shell, so ${VARS} from your shell profile
-- (passwords) are set. Its sidebar shows a folder of saved queries for that
-- connection (~/sql/NAME): Ctrl+S saves a query there, Ctrl+O opens one.
-- setup{} takes:
--   config  = path of the harlequin config  (default ~/.harlequin.toml)
--   queries = folder of the per-connection query folders, false for none
--             (default ~/sql)
--   key    = the shortcut, false for none  (default "shift+cmd+o")

local M = {}

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function unquote(v)
  v = v:gsub("%s+#.*$", "")
  return v:match('^"(.*)"$') or v:match("^'(.*)'$") or v:match('^%[%s*"(.-)"') or v
end

-- The [profiles.NAME] tables of a harlequin config, in file order.
-- Returns nil when the file doesn't exist.
function M.profiles(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local list, current = {}, nil
  for line in f:lines() do
    local name = line:match("^%s*%[%s*profiles%.([%w_%-]+)%s*%]")
      or line:match('^%s*%[%s*profiles%."([%w_%-%.]+)"%s*%]')
    if name then
      current = { name = name }
      table.insert(list, current)
    elseif line:match("^%s*%[") then
      current = nil
    elseif current then
      local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
      if k then current[k] = unquote(v) end
    end
  end
  f:close()
  return list
end

-- "mysql · me@db.example.com:3306/shop", never showing a password.
local function describe(p)
  local where
  if p.conn_str then
    where = p.conn_str:gsub("://([^:@/]+):[^@]*@", "://%1@")
  elseif p.host or p.database then
    where = (p.user and p.user .. "@" or "") .. (p.host or "")
      .. (p.port and ":" .. p.port or "") .. (p.database and "/" .. p.database or "")
  end
  return (p.adapter or "duckdb") .. (where and " · " .. where or "")
end

-- A new tab running CMD in the login shell.
local function open_tab(label, cmd)
  local shell = os.getenv("SHELL") or "/bin/zsh"
  local w, err = rex.session.new_window{
    window_label = label,
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = { shell, "-lic", cmd }, shell = "none", cwd = os.getenv("HOME") },
    },
  }
  if err ~= nil then error(err, 0) end
  return w
end

function M.setup(opts)
  opts = opts or {}
  local config = opts.config or (os.getenv("HOME") .. "/.harlequin.toml")
  local queries = opts.queries == nil and (os.getenv("HOME") .. "/sql") or opts.queries

  rex.action{
    name        = "open_database",
    title       = "Open Database…",
    description = "Open a saved harlequin connection in a new tab",
    keywords    = "harlequin sql db mysql mariadb postgres sqlite",
    args        = { profile = "string?" },
    run = function(ctx, args)
      local profiles = M.profiles(config) or {}
      local choice = args.profile
      if choice == nil then
        local items = {}
        for _, p in ipairs(profiles) do
          table.insert(items, { id = p.name, title = p.name, subtitle = describe(p), icon = "database" })
        end
        table.insert(items, { id = "+new", title = "New connection…",
          subtitle = "harlequin's wizard saves a profile to " .. config, icon = "plus" })
        if #profiles > 0 then
          table.insert(items, { id = "+edit", title = "Edit connections",
            subtitle = config, icon = "gear" })
        end
        choice = rex.ui.pick{
          title = "Open database", placeholder = "Filter connections",
          confirm = "Open", items = items,
        }
        if choice == nil then return end
      end

      if choice == "+new" then
        open_tab("db: new connection", "harlequin --config")
      elseif choice == "+edit" then
        open_tab("db: connections", '"${EDITOR:-vi}" ' .. quote(config))
      else
        if not choice:match("^[%w_%-%.]+$") then error("bad profile name: " .. choice, 0) end
        -- No exec: when harlequin fails (wrong password, unreachable host) the
        -- tab stays open on its error instead of closing at once.
        local cmd = "harlequin --config-path " .. quote(config) .. " -P " .. choice
        if queries then
          local dir = queries .. "/" .. choice
          cmd = "mkdir -p " .. quote(dir) .. " && cd " .. quote(dir) .. " && " .. cmd .. " -f ."
        end
        open_tab("db: " .. choice, cmd .. " || { printf '\\nPress Enter to close. '; read -r _; }")
      end
    end,
  }

  if opts.key ~= false then rex.bind(opts.key or "shift+cmd+o", "open_database") end
  return M
end

return M
