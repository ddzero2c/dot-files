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

-- Zoom, copy mode and the session picker (tmux defaults: prefix z, [, s)
rex.bind("ctrl+q>z", "pane.zoom")
rex.bind("ctrl+q>[", "pane.copy_mode.enter")
rex.bind("ctrl+q>s", "session.switch")

-- DISABLED: the first design froze the keyboard for 30 s (an action that waits
-- for input holds back every key). Kept here until the redesign is decided.
-- -- easymotion (tmux-easymotion's Rex backend): ctrl+q f, then a character
-- dofile("/Users/ryder/.config/rex/easymotion/easymotion.lua") {
--   s = "ctrl+q>f",
--   smartsign = true,
--   hint1_fg = "1;38;5;33",  -- bold blue
--   hint2_fg = "1;38;5;208", -- bold orange
--   dim = "2;90",            -- dim grey
-- }

-- Ghostty: shift+enter sends a newline (\n is ctrl+j).
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })
