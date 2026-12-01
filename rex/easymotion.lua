-- Easymotion over a snapshot of a Rex pane.
--
-- The easymotion action in init.lua captures the pane as escape sequences and
-- starts `nvim --clean` with this file in a floating layer over the pane.
-- Neovim replays the capture into a terminal buffer, so the layer shows what
-- the pane showed, then asks for a character and labels each match.
--
--   <char>     label every match on screen, then type a label to jump there
--   s          search again
--   v, V, y    select and yank as usual; a yank copies and closes
--   q, <Esc>   close

local HINT_KEYS = "asdghklqwertyuiopzxcvbnmfj;"
-- smartsign: a key also matches the sign typed with shift on a US layout
local SMARTSIGN = {
  ["1"] = "!", ["2"] = "@", ["3"] = "#", ["4"] = "$", ["5"] = "%", ["6"] = "^",
  ["7"] = "&", ["8"] = "*", ["9"] = "(", ["0"] = ")", ["-"] = "_", ["="] = "+",
  ["["] = "{", ["]"] = "}", ["\\"] = "|", [";"] = ":", ["'"] = '"', [","] = "<",
  ["."] = ">", ["/"] = "?", ["`"] = "~",
}

local file = vim.g.rex_em_file
local fh = assert(io.open(file, "rb"))
local data = fh:read("*a")
fh:close()
os.remove(file)

-- The capture starts with the pane's palette as OSC 4. The terminal buffer
-- takes its 16 base colors from g:terminal_color_N, so move them there.
local OSC4 = "\27%]4;(%d+);rgb:(%x%x)/(%x%x)/(%x%x)\27\\"
for n, r, g, b in data:gmatch(OSC4) do
  if tonumber(n) < 16 then vim.g["terminal_color_" .. n] = "#" .. r .. g .. b end
end
data = data:gsub(OSC4, "")

local o = vim.o
o.termguicolors = true
o.laststatus, o.cmdheight, o.showtabline = 0, 0, 0
o.ruler, o.showcmd, o.showmode, o.more = false, false, false, false
o.number, o.relativenumber, o.signcolumn, o.foldcolumn = false, false, "no", "0"
o.wrap, o.scrolloff, o.sidescrolloff = false, 0, 0
o.fillchars = "eob: "
o.clipboard = "unnamedplus"
o.swapfile = false
o.shortmess = o.shortmess .. "I"

local function highlights()
  for _, name in ipairs({ "Normal", "NormalNC", "EndOfBuffer", "TermCursorNC" }) do
    vim.api.nvim_set_hl(0, name, {})
  end
  vim.api.nvim_set_hl(0, "RexEmDim", { fg = vim.g.terminal_color_8 or "#808080" })
  vim.api.nvim_set_hl(0, "RexEmHint1", { fg = "#0087ff", bold = true })
  vim.api.nvim_set_hl(0, "RexEmHint2", { fg = "#ff8700", bold = true })
end
highlights()

local buf = vim.api.nvim_get_current_buf()

local ns = vim.api.nvim_create_namespace("rex_easymotion")

local function quit()
  vim.cmd("qall!")
end

-- Every match of `ch` on screen as { line, col }, nearest the cursor first.
local function targets(ch)
  local want = { [ch:lower()] = true, [ch:upper()] = true }
  if SMARTSIGN[ch] then want[SMARTSIGN[ch]] = true end
  local cur = vim.api.nvim_win_get_cursor(0)
  local top, bottom = vim.fn.line("w0"), vim.fn.line("w$")
  local found = {}
  for lnum, text in ipairs(vim.api.nvim_buf_get_lines(buf, top - 1, bottom, false)) do
    for col = 1, #text do
      if want[text:sub(col, col)] then
        found[#found + 1] = { top + lnum - 1, col - 1 }
      end
    end
  end
  table.sort(found, function(a, b)
    local da = math.abs(a[1] - cur[1]) * 1000 + math.abs(a[2] - cur[2])
    local db = math.abs(b[1] - cur[1]) * 1000 + math.abs(b[2] - cur[2])
    return da < db
  end)
  return found, top, bottom
end

-- One key for the nearest matches, two keys for the rest.
local function labels(count)
  local n = #HINT_KEYS
  local groups = count > n and math.ceil((count - n) / (n - 1)) or 0
  groups = math.min(groups, n)
  local out = {}
  for i = 1, n - groups do out[#out + 1] = HINT_KEYS:sub(i, i) end
  for g = n - groups + 1, n do
    for i = 1, n do out[#out + 1] = HINT_KEYS:sub(g, g) .. HINT_KEYS:sub(i, i) end
  end
  return out
end

local function draw(found, names, top, bottom, typed)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for lnum = top, bottom do
    vim.api.nvim_buf_set_extmark(buf, ns, lnum - 1, 0, {
      end_row = lnum, hl_group = "RexEmDim", priority = 200,
    })
  end
  for i, t in ipairs(found) do
    local name = names[i]
    if name and name:sub(1, #typed) == typed then
      local rest = name:sub(#typed + 1)
      local chunks = { { rest:sub(1, 1), "RexEmHint1" } }
      if #rest > 1 then chunks[2] = { rest:sub(2), "RexEmHint2" } end
      vim.api.nvim_buf_set_extmark(buf, ns, t[1] - 1, t[2], {
        virt_text = chunks, virt_text_pos = "overlay", priority = 300,
      })
    end
  end
  vim.cmd("redraw")
end

-- Returns false when the search was cancelled before a character was typed.
local function motion()
  local ok, ch = pcall(vim.fn.getcharstr)
  if not ok or ch == "\27" or ch == "" then return false end
  local found, top, bottom = targets(ch)
  if #found == 0 then return true end
  local names = labels(#found)
  local typed = ""
  while true do
    draw(found, names, top, bottom, typed)
    local got, key = pcall(vim.fn.getcharstr)
    if not got or key == "\27" then break end
    typed = typed .. key
    local exact, prefix
    for i = 1, #found do
      local name = names[i]
      if name == typed then exact = found[i] end
      if name and #name > #typed and name:sub(1, #typed) == typed then prefix = true end
    end
    if exact then
      vim.api.nvim_win_set_cursor(0, exact)
      break
    end
    if not prefix then break end
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  vim.cmd("redraw")
  return true
end

local map = function(lhs, rhs) vim.keymap.set({ "n", "x" }, lhs, rhs, { buffer = buf, nowait = true }) end
map("q", quit)
map("<Esc>", quit)
map("s", motion)
for _, key in ipairs({ "i", "I", "a", "A", "o", "O" }) do
  vim.keymap.set("n", key, "<Nop>", { buffer = buf })
end

vim.api.nvim_create_autocmd("TextYankPost", {
  buffer = buf,
  callback = function() vim.defer_fn(quit, 80) end,
})

-- Replay the capture, show its last screen and put the cursor where the
-- pane's cursor was. The capture ends by moving to that cell.
local function start()
  local chan = vim.api.nvim_open_term(buf, {})
  vim.bo[buf].scrollback = 100000
  vim.api.nvim_chan_send(chan, data)
  local row, col = data:match("\27%[(%d+);(%d+)H$")
  vim.defer_fn(function()
    local height = vim.api.nvim_win_get_height(0)
    local top = math.max(1, vim.api.nvim_buf_line_count(buf) - height + 1)
    vim.fn.winrestview({ topline = top })
    if row then
      local lnum = math.min(top + tonumber(row) - 1, vim.api.nvim_buf_line_count(buf))
      local byte = vim.fn.virtcol2col(0, lnum, tonumber(col))
      vim.api.nvim_win_set_cursor(0, { lnum, math.max(0, byte - 1) })
    end
    vim.cmd("redraw")
    if not motion() then quit() end
  end, 30)
end

-- The layer starts at a default size and takes the pane's size a moment
-- later. A replay at the wrong size wraps and scrolls differently, so wait
-- for the size the action passed in, but not for long.
local rows, cols = vim.g.rex_em_rows, vim.g.rex_em_cols
local tries = 0
local function wait()
  local ready = not rows or (vim.o.lines == rows and vim.o.columns == cols)
  if ready or tries >= 40 then return start() end
  tries = tries + 1
  vim.defer_fn(wait, 15)
end
wait()
