vim.pack.add({
  { src = "https://github.com/mason-org/mason.nvim.git" },
  { src = "https://github.com/neovim/nvim-lspconfig.git" },
  { src = "https://github.com/junegunn/fzf" },
  { src = "https://github.com/junegunn/fzf.vim" },
  { src = "https://github.com/kylechui/nvim-surround" },
  { src = "https://github.com/keaising/im-select.nvim" },
})

require("mason").setup()
require('nvim-surround').setup({})
require('im_select').setup({
  default_im_select = "com.apple.keylayout.ABC",
  default_command = "im-select",
  set_default_events = { "VimEnter", "FocusGained", "InsertLeave", "CmdlineLeave" },
  set_previous_events = { "InsertEnter" },
  async_switch_im = false,
})

-- settings
vim.g.mapleader = " "
vim.o.signcolumn = "auto"
vim.o.fillchars = "eob: "
vim.o.wrap = false
vim.o.mouse = "n"
vim.o.undofile = true
vim.o.clipboard = "unnamedplus"
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.winborder = 'single'
vim.o.statusline = "%<%f %h%m%r %= %{v:lua.lsp_status_all()} %=%-14.(%l,%c%V%) %P"
vim.g.omni_sql_no_default_maps = 1
vim.g.fzf_colors = {
  ['hl'] = { 'fg', 'FzfAccent' },
  ['fg+'] = { 'fg', 'Statement' },
  ['bg+'] = { 'bg', 'Visual' },
  ['hl+'] = { 'fg', 'FzfAccent' },
  ['info'] = { 'fg', 'Comment' },
  ['border'] = { 'fg', 'IndentLine' },
  ['prompt'] = { 'fg', 'FzfAccent' },
  ['pointer'] = { 'fg', 'FzfAccent' },
  ['marker'] = { 'fg', 'FzfAccent' },
  ['spinner'] = { 'fg', 'FzfAccent' },
  ['header'] = { 'fg', 'Comment' },
}
_G.lsp_status_all = function()
  local c = vim.lsp.get_clients({ bufnr = 0 })
  return #c > 0 and table.concat(vim.tbl_map(function(x) return x.name end, c), ", ") or ""
end

vim.diagnostic.config({
  virtual_text = { source = true },
  float = { source = true, focusable = true },
})
vim.lsp.enable({ "lua_ls", "gopls", "dartls", "pyright", "ruff" })


-- keymaps
vim.keymap.set('i', '<C-c>', '<Esc>')
vim.keymap.set("n", "<Tab>", "<cmd>cnext<CR>zz")
vim.keymap.set("n", "<S-Tab>", "<cmd>cprev<CR>zz")
vim.keymap.set("n", "<leader>p", '<cmd>Files<cr>', { desc = 'Fuzzy finder' })

-- commands
vim.api.nvim_create_user_command('RG', function(opts)
  local search_term = opts.args
  local results = vim.fn.system('rg --vimgrep ' .. vim.fn.shellescape(search_term))
  vim.fn.setqflist({}, ' ', {
    title = 'Search Results',
    lines = vim.split(results, '\n', { trimempty = true })
  })
  vim.cmd('copen')
end, {
  nargs = '+',
  desc = 'Search using ripgrep and populate quickfix list'
})
vim.cmd.ca('rg', 'RG')


-- autocmds
vim.api.nvim_create_autocmd("FileType", {
  pattern = {
    "css", "dart", "gotmpl", "html", "javascript", "javascriptreact", "json",
    "lua", "sql", "typescript", "typescriptreact", "vim", "yaml",
  },
  callback = function()
    vim.bo.tabstop = 2
    vim.bo.softtabstop = 2
    vim.bo.shiftwidth = 2
    vim.bo.expandtab = true
  end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
  pattern = "*",
  callback = function()
    local mark = vim.api.nvim_buf_get_mark(0, '"')
    local lcount = vim.api.nvim_buf_line_count(0)
    if mark[1] > 1 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end
})

vim.api.nvim_create_autocmd('BufWinEnter', {
  callback = function()
    local matches = vim.fn.getmatches()
    for _, m in ipairs(matches) do
      if m.pattern == [[\s\+$]] then return end
    end
    vim.fn.matchadd('TrailingWhitespace', [[\s\+$]])
  end
})

vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    local opts = { buffer = args.buf }
    vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
    vim.keymap.set("n", "<leader>f", vim.lsp.buf.format, opts)
    vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float, opts)
    vim.keymap.set("n", "<leader>q", vim.diagnostic.setqflist, opts)
    vim.keymap.set("n", "<C-p>", function() vim.diagnostic.jump({ count = -1 }) end, opts)
    vim.keymap.set("n", "<C-n>", function() vim.diagnostic.jump({ count = 1 }) end, opts)

    local augroup = vim.api.nvim_create_augroup("LspFormatting", { clear = false })
    vim.api.nvim_clear_autocmds({ group = augroup, buffer = args.buf })
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = augroup,
      buffer = args.buf,
      callback = function()
        vim.lsp.buf.format({ bufnr = args.buf })
      end,
    })
  end,
})
