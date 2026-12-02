-- Migrated from ~/.tmux.conf and ~/.config/ghostty/config.

-- tmux: the prefix is ctrl+q (tmux.conf:34-36, `prefix None` plus a root C-q binding).
-- ctrl+q twice shows the last tab (tmux: bind ^q last-window). The server
-- steps back to the most recent focus outside this tab, then the app is told
-- to show that tab, because it does not follow the server's focus by itself.
rex.action{
  name  = "last_tab",
  title = "Show Last Tab",
  run   = function(ctx)
    local d, err = rex.session.describe_block{ block_id = ctx.block_id }
    if d == nil then error(err, 0) end
    local r, rerr = rex.call("focus_history.reverse", {
      session_id    = ctx.session_id,
      not_window_id = d.block.window_id,
    })
    if r == nil then error(rerr, 0) end
    if not r.reversed then return end
    local v, verr = rex.session.view{}
    if v == nil then error(verr, 0) end
    for i, w in ipairs(v.windows) do
      if w.window_id == r.window_id then
        rex.client.queue("client.tab.goto", { index = i })
        return
      end
    end
  end,
}
rex.bind("ctrl+q>ctrl+q", "last_tab")

rex.bind("ctrl+q>shift+r", "client.config.reload")

-- Pane navigation
rex.bind("ctrl+q>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+q>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+q>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+q>l", "pane.focus", { direction = "right" })

-- Pane resizing
rex.bind("ctrl+q>shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("ctrl+q>shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+q>shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("ctrl+q>shift+l", "pane.resize", { amount = 5, direction = "right" })

-- Pane splitting (tmux defaults: prefix % and prefix ")
rex.bind("ctrl+q>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+q>shift+'", "pane.split", { direction = "down" })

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
rex.bind("ctrl+q>w", "session.switch")

-- Projects: ctrl+q o picks one and shows its session, creating the session in
-- the project's directory the first time. Add a line here for each project.
local projects = {
  KOCA     = "~/repo/koca",
  PixelJam = "~/repo/Pixel-Jam",
}

local function open_project(name)
  local dir = projects[name]
  if dir == nil then error("unknown project: " .. name, 0) end
  dir = dir:gsub("^~", os.getenv("HOME"))

  local id
  local list, err = rex.call("session.list")
  if list == nil then error(err, 0) end
  for _, s in ipairs(list.sessions or {}) do
    if s.label == name then id = s.session_id end
  end

  if id == nil then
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
    id = created.session_id
  end

  -- The app shows a session only when told to. From the CLI there is no app
  -- to tell, so the call may fail there.
  pcall(rex.client.queue, "session.select", { session_id = id })
  return { session_id = id }
end

rex.action{
  name  = "project",
  title = "Open Project…",
  args  = { name = "string?" },
  run   = function(ctx, args)
    local name = args.name
    if name == nil then
      local items = {}
      for label, dir in pairs(projects) do
        items[#items + 1] = { id = label, title = label, subtitle = dir, icon = "folder" }
      end
      table.sort(items, function(a, b) return a.id < b.id end)
      name = rex.ui.pick{ title = "Open project", placeholder = "Filter projects", items = items }
      if name == nil then return end
    end
    return open_project(name)
  end,
}
rex.bind("ctrl+q>o", "project")

-- Agents: ctrl+q t asks for a name and opens a tab running Claude Code in a
-- git worktree of that name, .claude/worktrees/NAME on branch worktree-NAME.
-- An empty name lets Claude Code pick one. The worktree belongs to the main
-- checkout of the pane's repository, even when the pane is in a subdirectory
-- or in another worktree.
local function repo_root(block_id)
  local p, err = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  if p == nil then error(err, 0) end
  local cwd = (p.foreground and p.foreground.cwd) or (p.ancestors and p.ancestors[1] and p.ancestors[1].cwd)
  if cwd == nil then error("agent: can't read the pane's directory", 0) end
  local r = rex.exec({ "git", "-C", cwd, "rev-parse", "--path-format=absolute", "--git-common-dir" }, { timeout = 5 })
  if not (r and r.ok) then error("agent: " .. cwd .. " is not in a git repository", 0) end
  local root = r.stdout:match("^(.-)/%.git%s*$")
  return root or cwd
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
    return w
  end,
}
rex.bind("ctrl+q>t", "agent")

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

-- Mind map: ctrl+q m opens, in the browser, the mind map of the Claude Code
-- session in the pane. The mindmap skill has Claude write the map as a Markdown
-- outline into a script named by the pane's block ID, and mindmap.html draws
-- that with markmap, again whenever Claude changes it.
rex.action{
  name  = "mindmap",
  title = "Open Mind Map",
  run   = function(ctx)
    local home = os.getenv("HOME")
    local dir = home .. "/.cache/claude-mindmap"
    local id = (ctx.block_id:gsub("^block:", ""))
    local url = "file://" .. home .. "/.config/rex/mindmap.html?file=" .. dir .. "/" .. id .. ".js"
    -- `open` drops the query of a file URL, so it opens a page that goes on
    -- to the URL instead.
    local page = dir .. "/" .. id .. ".html"
    rex.exec({ "mkdir", "-p", dir }, { timeout = 5 })
    local f, ferr = io.open(page, "w")
    if f == nil then error("mindmap: " .. ferr, 0) end
    f:write('<!DOCTYPE html><meta charset="utf-8"><title>Mind map</title><script>location.replace(' .. string.format("%q", url) .. ')</script>\n')
    f:close()
    local r = rex.exec({ "open", page }, { timeout = 10 })
    if not (r and r.ok) then error("mindmap: can't open " .. page, 0) end
  end,
}
rex.bind("ctrl+q>m", "mindmap")

-- Ghostty: shift+enter sends a newline (\n is ctrl+j).
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })
