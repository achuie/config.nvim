if vim.g.did_load_oil_plugin then
  return
end
vim.g.did_load_oil_plugin = true

local detail = false
require('oil').setup({
  default_file_explorer = true,
  keymaps = {
    ['gd'] = {
      desc = 'Toggle file detail view',
      callback = function()
        detail = not detail
        if detail then
          require('oil').set_columns({ 'icon', 'permissions', 'size', 'mtime' })
        else
          require('oil').set_columns({ 'icon' })
        end
      end,
    },
    ['<C-s>'] = { 'actions.select', opts = { horizontal = true } },
    ['<C-h>'] = { 'actions.select', opts = { vertical = true } },
  },
})

require('oil-git').setup {
  show_file_highlights = true,
  show_directory_highlights = true,
  show_ignored_files = true,
  show_ignored_directories = true,
  symbol_position = 'eol',
  show_branch = false,
  highlights = {
    OilGitAdded = { link = 'GitSignsAdd' },
    OilGitModified = { link = 'GitSignsChange' },
    OilGitModifiedStaged = { link = 'GitSignsAdd' },
    OilGitModifiedUnstaged = { link = 'GitSignsChange' },
    OilGitDeleted = { link = 'GitSignsDelete' },
    OilGitRenamed = { link = 'DiagnosticInfo' },
    OilGitCopied = { link = 'DiagnosticInfo' },
    OilGitConflict = { link = 'DiagnosticError' },
    OilGitUntracked = { link = 'DiagnosticHint' },
    OilGitIgnored = { link = 'Comment' },
  },
}

vim.keymap.set('n', '-', '<CMD>Oil<CR>', { desc = 'Open parent directory' })
