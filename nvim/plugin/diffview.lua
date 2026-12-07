if vim.g.did_load_diffview_plugin then
  return
end
vim.g.did_load_diffview_plugin = true

local actions = require('diffview.actions')
local keymaps = {
  view = {
    { 'n', '[g', '[c', { desc = 'previous [g]it hunk' } },
    { 'n', ']g', ']c', { desc = 'next [g]it hunk' } },
  },
  file_panel = {
    -- Keep Git mutations explicit via Gitsigns or the terminal.
    ['-'] = false,
    s = false,
    S = false,
    U = false,
    X = false,
  },
  file_history_panel = { X = false },
}

for _, maps in pairs(keymaps) do
  vim.list_extend(maps, {
    { 'n', '[f', actions.select_prev_entry, { desc = 'previous changed [f]ile' } },
    { 'n', ']f', actions.select_next_entry, { desc = 'next changed [f]ile' } },
    { 'n', '<leader>gft', actions.toggle_files, { desc = '[g]it [f]iles [t]oggle' } },
    { 'n', '<leader>gff', actions.focus_files, { desc = '[g]it [f]iles [f]ocus' } },
    { 'n', 'q', vim.cmd.DiffviewClose, { desc = 'close diff view' } },
    -- Don't shadow the existing diagnostic and buffer-picker conventions.
    { 'n', '<leader>e', false },
    { 'n', '<leader>b', false },
  })
end

local diffview = require('diffview')
diffview.setup {
  -- When a revision range ends at HEAD, show the real file on that side.
  -- This keeps Remark and normal LSP features available during PR reviews.
  default_args = { DiffviewOpen = { '--imply-local' } },
  keymaps = keymaps,
}

vim.keymap.set('n', '<leader>gd', vim.cmd.DiffviewOpen, { desc = '[g]it [d]iff with changed-file panel' })
vim.keymap.set('n', '<leader>gfb', function()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or vim.bo.buftype ~= '' then
    vim.notify('Open a file to browse its history', vim.log.levels.INFO)
    return
  end
  -- Pass arguments directly so filenames containing spaces remain one path.
  diffview.file_history(nil, { path })
end, { desc = '[g]it [f]ile history (current [b]uffer)' })
vim.keymap.set('n', '<leader>gfc', function()
  diffview.file_history(nil, { '-C' .. vim.fn.getcwd() })
end, { desc = '[g]it [f]ile history ([c]wd)' })
vim.keymap.set('n', '<leader>gft', vim.cmd.DiffviewToggleFiles, { desc = '[g]it [f]iles [t]oggle' })
vim.keymap.set('n', '<leader>gff', vim.cmd.DiffviewFocusFiles, { desc = '[g]it [f]iles [f]ocus' })
