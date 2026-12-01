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

-- Easymotion: ctrl+q s, a character, then a label. The action only takes a
-- snapshot of the pane and opens Neovim over it in a floating layer, and
-- easymotion.lua does the rest there, so no action ever waits for a key.
local TERMINAL = "com.superlogical.terminal"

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

    local layer, lerr = rex.session.new_layer{
      window_id = window_id,
      bounds    = bounds,
      focus     = true,
      layout    = rex.layout.block{
        flavor  = TERMINAL .. ".shell",
        options = {
          command = {
            "nvim", "--clean",
            "--cmd", "let g:rex_em_file='" .. path .. "'",
            "--cmd", "let g:rex_em_rows=" .. size.rows,
            "--cmd", "let g:rex_em_cols=" .. size.columns,
            "-S", os.getenv("HOME") .. "/.config/rex/easymotion.lua",
          },
        },
      },
    }
    if layer == nil then
      os.remove(path)
      error(lerr, 0)
    end
    -- Start the layer at the pane's size, so the snapshot is replayed at the
    -- size it was taken at even before the app has laid the layer out.
    rex.block.call(TERMINAL, "resize", {
      block_id = layer.block_ids[1], columns = size.columns, rows = size.rows,
    })
    return layer
  end,
}
rex.bind("ctrl+q>s", "easymotion")

-- Ghostty: shift+enter sends a newline (\n is ctrl+j).
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })
