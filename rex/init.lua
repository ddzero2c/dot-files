-- Migrated from ~/.tmux.conf and ~/.config/ghostty/config.

-- tmux: the prefix is ctrl+q (tmux.conf:34-36, `prefix None` plus a root C-q binding).
-- ctrl+q twice shows the last tab (tmux: bind ^q last-window), in whichever
-- session it is. The server steps back to the most recent focus outside this
-- tab, then the app is told to show that tab (and its session, if it is
-- another one), because it does not follow the server's focus by itself.
rex.action{
  name  = "last_tab",
  title = "Show Last Tab",
  run   = function(ctx)
    local d, err = rex.session.describe_block{ block_id = ctx.block_id }
    if d == nil then error(err, 0) end
    -- reverse always skips the newest place in the history, taking it for
    -- where the app is. Showing another session in the app records nothing,
    -- so record this pane first, or the tab just left is the one skipped.
    local f, ferr = rex.call("session.focus_block", {
      session_id = ctx.session_id,
      block_id   = ctx.block_id,
    })
    if f == nil then error(ferr, 0) end
    local r, rerr = rex.call("focus_history.reverse", {
      not_window_id = d.block.window_id,
    })
    if r == nil then error(rerr, 0) end
    if not r.reversed then return end
    -- client.tab.goto counts the tabs of every session, so it can't take a
    -- place in this session's view. session.select names the tab itself.
    rex.client.queue("session.select", { session_id = r.session_id, window_id = r.window_id })
  end,
}
rex.bind("ctrl+q>ctrl+q", "last_tab")

rex.bind("ctrl+q>shift+r", "client.config.reload")

-- Pane navigation
rex.bind("ctrl+q>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+q>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+q>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+q>l", "pane.focus", { direction = "right" })

-- Pane splitting (tmux defaults: prefix % and prefix ")
rex.bind("ctrl+q>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+q>shift+'", "pane.split", { direction = "down" })
-- The app splits with cmd+shift+arrows. The same on h, j, k and l.
rex.bind("cmd+shift+h", "pane.split", { direction = "left" })
rex.bind("cmd+shift+j", "pane.split", { direction = "down" })
rex.bind("cmd+shift+k", "pane.split", { direction = "up" })
rex.bind("cmd+shift+l", "pane.split", { direction = "right" })

-- Tabs and panes (tmux defaults: prefix c, x, n, p, 1-9)
rex.bind("ctrl+q>c", "client.tab.new")
rex.bind("ctrl+q>x", "client.close") -- pane, else tab (pane.close leaves a tab's only pane)
rex.bind("ctrl+q>n", "client.tab.next")
rex.bind("ctrl+q>p", "client.tab.previous")
for i = 1, 9 do
  rex.bind("ctrl+q>" .. i, "client.tab.goto", { index = i })
end

-- Zoom, copy mode and the session picker (tmux defaults: prefix z, [, w)
rex.bind("ctrl+q>z", "pane.zoom")
rex.bind("ctrl+q>[", "pane.copy_mode.enter")

-- Projects: cmd+k lists the open sessions, then every directory in ~/repo that
-- has no session yet. Picking a session shows it; picking a directory creates
-- a session named after it, in that directory. This replaces the app's own
-- cmd+k, which lists the open sessions only.
local REPO = "~/repo"

local function list_projects()
  local root = REPO:gsub("^~", os.getenv("HOME"))
  local r = rex.exec({ "ls", "-1p", root }, { timeout = 5 })
  if not (r and r.ok) then error("project: can't list " .. REPO, 0) end
  local found = {}
  for entry in r.stdout:gmatch("[^\n]+") do
    local name = entry:match("^(.+)/$")
    if name then found[name] = REPO .. "/" .. name end
  end
  return found
end

-- The session labelled name, created in the project's directory if there is
-- none yet.
local function ensure_session(name)
  local dir = list_projects()[name]
  if dir == nil then error("unknown project: " .. name, 0) end
  dir = dir:gsub("^~", os.getenv("HOME"))

  local list, err = rex.call("session.list")
  if list == nil then error(err, 0) end
  for _, s in ipairs(list.sessions or {}) do
    if s.label == name then return s.session_id end
  end

  local created, cerr = rex.call("session.create", {
    label = name,
    initial_windows = { {
      layout = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        options = { cwd = dir },
      },
    } },
  })
  if created == nil then error(cerr, 0) end
  return created.session_id
end

-- Ask for a session or a project, and return the session's ID, creating the
-- session for a project that has none. Returns nil if the person cancels.
local function pick_session(title)
  local list, err = rex.call("session.list")
  if list == nil then error(err, 0) end
  local items, open = {}, {}
  for _, s in ipairs(list.sessions or {}) do
    local label = s.label or s.session_id
    open[label] = true
    items[#items + 1] = { id = "s:" .. s.session_id, title = label, subtitle = "session", icon = "terminal" }
  end
  local dirs = {}
  for label, dir in pairs(list_projects()) do
    if not open[label] then
      dirs[#dirs + 1] = { id = "d:" .. label, title = label, subtitle = dir, icon = "folder" }
    end
  end
  table.sort(dirs, function(a, b) return a.id < b.id end)
  for _, item in ipairs(dirs) do items[#items + 1] = item end
  local id = rex.ui.pick{ title = title, placeholder = "Filter sessions and projects", items = items }
  if id == nil then return nil end
  if id:sub(1, 2) == "s:" then return id:sub(3) end
  return ensure_session(id:sub(3))
end

-- The app shows a session only when told to. From the CLI there is no app to
-- tell, so the call may fail there.
local function show_session(session_id, window_id)
  pcall(rex.client.queue, "session.select", { session_id = session_id, window_id = window_id })
end

rex.action{
  name  = "project",
  title = "Open Project…",
  args  = { name = "string?" },
  run   = function(ctx, args)
    local id
    if args.name ~= nil then id = ensure_session(args.name) else id = pick_session("Open project") end
    if id == nil then return end
    show_session(id)
    return { session_id = id }
  end,
}
rex.bind("cmd+k", "project")

-- cmd+n: a new session starts in ~/repo. The app's own New Session takes no
-- directory, so this replaces it.
rex.action{
  name  = "new_session",
  title = "New Session in ~/repo",
  run   = function()
    local created, err = rex.call("session.create", {
      initial_windows = { {
        layout = rex.layout.block{
          flavor  = "com.superlogical.terminal.shell",
          options = { cwd = (REPO:gsub("^~", os.getenv("HOME"))) },
        },
      } },
    })
    if created == nil then error(err, 0) end
    pcall(rex.client.queue, "session.select", { session_id = created.session_id })
    return { session_id = created.session_id }
  end,
}
rex.bind("cmd+n", "new_session")

-- Agents: the action asks for a name and opens a tab running Claude Code in a
-- git worktree of that name, .claude/worktrees/NAME on branch worktree-NAME.
-- An empty name lets Claude Code pick one. The worktree belongs to the main
-- checkout of the pane's repository, even when the pane is in a subdirectory
-- or in another worktree.
local function git_root(cwd)
  local r = rex.exec({ "git", "-C", cwd, "rev-parse", "--path-format=absolute", "--git-common-dir" }, { timeout = 5 })
  if not (r and r.ok) then error("agent: " .. cwd .. " is not in a git repository", 0) end
  local root = r.stdout:match("^(.-)/%.git%s*$")
  return root or cwd
end

local function repo_root(block_id)
  local p, err = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  if p == nil then error(err, 0) end
  local cwd = (p.foreground and p.foreground.cwd) or (p.ancestors and p.ancestors[1] and p.ancestors[1].cwd)
  if cwd == nil then error("agent: can't read the pane's directory", 0) end
  return git_root(cwd)
end

rex.action{
  name  = "agent",
  title = "New Claude Worktree…",
  args  = { name = "string?" },
  run   = function(ctx, args)
    local dir = repo_root(ctx.block_id)
    local name = args.name
    if name == nil then
      name = rex.ui.input{ title = "New Claude worktree", placeholder = "Name (empty: let Claude pick)" }
      if name == nil then return end
    end
    name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "-")
    if name:find("[^%w._-]") then error("agent: use only letters, digits, '.', '_' and '-' in the name", 0) end

    local command = { "claude", "--worktree" }
    if name ~= "" then command[#command + 1] = name end
    local w, werr = rex.call("session.new_window", {
      session_id   = ctx.session_id,
      window_label = name ~= "" and name or nil,
      layout       = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        options = { cwd = dir, command = command },
      },
    })
    if w == nil then error(werr, 0) end
    -- A queued session.select reaches the app before it has heard of the new
    -- tab, and does nothing. client.perform runs it after, and the tab shows.
    -- From the CLI the caller is not the app, so fall back to the queue.
    local shown = rex.call("client.perform", {
      client_id = ctx.client_id,
      action    = "session.select",
      args      = { session_id = ctx.session_id, window_id = w.window_id },
    })
    if shown == nil then show_session(ctx.session_id, w.window_id) end
    return w
  end,
}
-- cmd+shift+t: no prompt, Claude Code picks the name.
rex.bind("cmd+shift+t", "agent", { name = "" })

-- Easymotion: ctrl+q s, a character, then a label. The action only takes a
-- snapshot of the pane and opens Neovim over it in a floating layer, and
-- easymotion.lua does the rest there, so no action ever waits for a key.
local TERMINAL = "com.superlogical.terminal"

-- Find Neovim once, when the file loads. The layer then starts it directly:
-- going through the login shell would read the profile first, which leaves
-- the layer blank for a moment on every use.
local NVIM
do
  local shell = os.getenv("SHELL") or "/bin/bash"
  local r = rex.exec({ shell, "-lc", "asdf which nvim 2>/dev/null || command -v nvim" }, { timeout = 10 })
  if r and r.ok then NVIM = r.stdout:match("([^\n]+)%s*$") end
end

local function find_rect(node, block_id)
  if type(node) ~= "table" then return nil end
  if node.block_id == block_id and node.rect then return node.rect end
  for _, child in pairs(node) do
    local rect = find_rect(child, block_id)
    if rect then return rect end
  end
end

rex.action{
  name  = "easymotion",
  title = "Easymotion",
  run   = function(ctx)
    local id = ctx.block_id
    local cap, err = rex.block.call(TERMINAL, "format", {
      block_id = id, format = "vt", extra_cursor = true, extra_palette = true,
    })
    if cap == nil then error(err, 0) end
    local size, serr = rex.block.call(TERMINAL, "size", { block_id = id })
    if size == nil then error(serr, 0) end
    local view, verr = rex.session.view{}
    if view == nil then error(verr, 0) end

    -- Where the pane sits in its window, as fractions of the window.
    local window_id, bounds
    for _, w in ipairs(view.windows) do
      for _, layer in ipairs(w.layers) do
        local rect = find_rect(layer.layout, id)
        if rect then
          window_id = w.window_id
          local b = layer.bounds
          bounds = { b[1] + rect[1] * b[3], b[2] + rect[2] * b[4], rect[3] * b[3], rect[4] * b[4] }
          if w.zoomed_block_id == id then bounds = { 0, 0, 1, 1 } end
        end
      end
    end
    if window_id == nil then error("easymotion: the pane is not in a window", 0) end

    local path = os.tmpname()
    local f = assert(io.open(path, "wb"))
    f:write(cap.content)
    f:close()

    -- sh prints the snapshot on both screens before Neovim starts: on the
    -- primary one, which shows again for an instant as Neovim exits, and on
    -- the alternate one, which Neovim draws over. The layer then shows the
    -- pane's picture from its first frame to its last. It starts at the
    -- pane's size, so nothing wraps differently.
    -- -u NONE loads no config and no plugins at all. --clean would still load
    -- the built-in ones, such as matchparen, which highlights on its own.
    local nvim = { NVIM or "nvim", "-u", "NONE", "-i", "NONE",
      "--cmd", "set runtimepath=$VIMRUNTIME packpath=",
      "--cmd", "let g:rex_em_file='" .. path .. "'",
      "--cmd", "let g:rex_em_rows=" .. size.rows,
      "--cmd", "let g:rex_em_cols=" .. size.columns,
      "-S", os.getenv("HOME") .. "/.config/rex/easymotion.lua",
    }
    local command = { "/bin/sh", "-c", 'cat "$1"; printf "\\033[?1049h"; cat "$1"; shift; exec "$@"', "sh", path }
    for _, arg in ipairs(nvim) do command[#command + 1] = arg end

    local layer, lerr = rex.session.new_layer{
      window_id = window_id,
      bounds    = bounds,
      focus     = true,
      layout    = rex.layout.block{
        flavor  = TERMINAL .. ".shell",
        options = {
          command = command,
          shell   = NVIM and "none" or nil,
          login   = false,
          exit    = { on_completion = true, quick_exit_threshold_ms = 0 },
          size    = {
            columns = size.columns, rows = size.rows,
            cell_width_px = size.cell_width_px, cell_height_px = size.cell_height_px,
          },
        },
      },
    }
    if layer == nil then
      os.remove(path)
      error(lerr, 0)
    end
    return layer
  end,
}
rex.bind("ctrl+q>s", "easymotion")

-- Ghostty: shift+enter sends a newline (\n is ctrl+j).
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })
