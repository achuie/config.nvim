if vim.g.did_load_snacks_plugin then
  return
end
vim.g.did_load_snacks_plugin = true

local snacks = require('snacks')
snacks.setup {
  indent = {
    enabled = true,
    indent = { char = '│' },
    scope = { enabled = true },
    animate = { enabled = false },
  },
  picker = {
    enabled = true,
    layout = { preset = 'ivy' },
    db = { sqlite3_path = vim.env.LIBSQLITE },
    sources = {
      grep = { follow = true },
      lsp_symbols = { filter = { default = true } },
      treesitter = { filter = { default = true } },
    },
    win = {
      input = {
        keys = {
          ['<C-q>'] = { 'qflist_all', mode = { 'i', 'n' } },
          ['<C-l>'] = { 'loclist', mode = { 'i', 'n' } },
          ['<M-p>'] = { 'toggle_preview', mode = { 'i', 'n' } },
          -- Telescope's alternate-preview cycling has no direct equivalent.
          -- Do not silently turn these into split/select-all actions.
          ['<C-s>'] = false,
          ['<C-a>'] = false,
        },
      },
      list = {
        keys = {
          ['<C-q>'] = 'qflist_all',
          ['<C-l>'] = 'loclist',
          ['<M-p>'] = 'toggle_preview',
        },
      },
    },
  },
}

local picker = snacks.picker
local function map(mode, lhs, rhs, desc)
  if type(rhs) == 'string' then
    local source = rhs
    rhs = function()
      picker[source]()
    end
  end
  vim.keymap.set(mode, lhs, rhs, { desc = desc })
end

local function same_extension()
  local extension = vim.fn.expand('%:e')
  -- Unlike rg --type, globs also work for extensions such as .hpp and .tsx.
  return extension ~= '' and { glob = '*.' .. vim.fn.escape(extension, '*?[]{}\\') } or {}
end

local function fuzzy_grep(opts)
  picker.grep(vim.tbl_extend('force', {
    title = 'Fuzzy grep',
    live = false,
    search = '',
    need_search = false,
  }, opts or {}))
end

local function grep_string(opts)
  picker.grep(vim.tbl_extend('force', {
    search = vim.fn.expand('<cword>'),
    live = false,
    regex = false,
  }, opts or {}))
end

local function project_files()
  local result = vim.system({ 'git', 'rev-parse', '--is-inside-work-tree' }, { text = true }):wait()
  if result.code == 0 then
    picker.git_files()
  else
    picker.files()
  end
end

local function selection()
  return table.concat(
    vim.fn.getregion(vim.fn.getpos('v'), vim.fn.getpos('.'), {
      type = vim.fn.mode(),
    }),
    '\n'
  )
end

map('n', '<leader>sf', 'files', '[s]earch [f]iles')
map('n', '<leader>?', 'recent', '[?] recently opened files')
map('n', '<leader>sg', 'grep', '[s]earch via [g]rep')
map('n', '<leader>sG', fuzzy_grep, '[s]earch fuzzily via [G]rep')
map('n', '<leader>st', function()
  picker.grep(same_extension())
end, '[s]earch current file[t]ype')
map('n', '<leader>sT', function()
  fuzzy_grep(same_extension())
end, '[s]earch fuzzily in current file[T]ype')
map('n', '<leader>s*g', grep_string, '[s]earch current string [*] via [g]rep')
map('n', '<leader>s*t', function()
  grep_string(same_extension())
end, '[s]earch current string [*] in file[t]ype')
map('n', '<leader>sp', project_files, '[s]earch [p]roject files')
map('n', '<leader><space>', function()
  picker.buffers { sort_lastused = true }
end, '[ ] existing buffers')
map('n', '<leader>/', 'lines', '[/] fuzzy search current buffer')
map('x', '<leader>sg', function()
  picker.grep { search = selection() }
end, '[s]earch selection via [g]rep')
map('x', '<leader>/', function()
  picker.lines { pattern = selection() }
end, '[/] fuzzy search selection in buffer')

-- Retain the old <leader>t namespace as "tools", independent of picker plugin.
map('n', '<leader>tc', 'qflist', '[t]ools quickfix list [c]')
map('n', '<leader>tq', 'command_history', '[t]ools command history [q]')
map('n', '<leader>tl', 'loclist', '[t]ools [l]ocation list')
map('n', '<leader>tr', 'registers', '[t]ools [r]egisters')
map('n', '<leader>tds', 'lsp_symbols', '[t]ools [d]ocument [s]ymbols')
map('n', '<leader>tws', 'lsp_workspace_symbols', '[t]ools [w]orkspace [s]ymbols')
map('n', '<leader>tt', 'treesitter', '[t]ools [t]ree-sitter symbols')
