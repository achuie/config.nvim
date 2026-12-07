if vim.g.did_load_remark_plugin then
  return
end
vim.g.did_load_remark_plugin = true

local remark = require('remark')
remark.setup {
  -- Export is deliberate: copy the gh command, then run and submit externally.
  github = { mode = 'copy', open = false },
}

local function comment(opts)
  if vim.bo.buftype ~= '' or vim.api.nvim_buf_get_name(0) == '' then
    vim.notify('Remark needs a real file; use gf from a revision diff first', vim.log.levels.INFO)
    return
  end
  remark.comment(opts)
end

vim.keymap.set('n', '<leader>rc', function()
  comment()
end, { desc = '[r]eview [c]omment on line' })
vim.keymap.set('x', '<leader>rc', function()
  local first, last = vim.fn.line('v'), vim.fn.line('.')
  comment { line1 = math.min(first, last), line2 = math.max(first, last) }
end, { desc = '[r]eview [c]omment on selection' })
vim.keymap.set('n', '<leader>rf', function()
  comment { file = true }
end, { desc = '[r]eview [f]ile comment' })
vim.keymap.set('n', '<leader>rl', remark.list, { desc = '[r]eview [l]ist comments' })
vim.keymap.set('n', '<leader>re', remark.edit, { desc = '[r]eview [e]dit comment' })
vim.keymap.set('n', '<leader>rx', remark.delete, { desc = '[r]eview delete comment [x]' })
vim.keymap.set('n', '<leader>rv', remark.view, { desc = '[r]eview [v]iew export' })
vim.keymap.set('n', '<leader>rd', remark.done, { desc = '[r]eview [d]one: copy comments' })
vim.keymap.set('n', '<leader>rg', function()
  remark.export('github')
end, { desc = '[r]eview export to [g]ithub' })
vim.keymap.set('n', '<leader>rs', remark.start, { desc = '[r]eview [s]tart fresh (confirm)' })
