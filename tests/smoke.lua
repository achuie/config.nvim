-- Run with the built editor:
--   nvim --headless -i NONE '+luafile tests/smoke.lua'
-- No GitHub writes; all Git changes are confined to a disposable repository.
local api = vim.api
local root = '/tmp/nvim-tests/nvim-smoke-' .. vim.fn.getpid()
local previous_cwd = vim.fn.getcwd()
local errors = {}
local notify = vim.notify
vim.notify = function(message, level, opts)
  if level == vim.log.levels.ERROR then
    errors[#errors + 1] = tostring(message)
  end
  notify(message, level, opts)
end

local function check(condition, message)
  assert(condition, message)
end

local function await(condition, message, timeout)
  check(vim.wait(timeout or 5000, condition, 10), message)
end

local function with_input(keys, callback)
  local ok, err
  -- Run with Neovim actually processing Insert mode: Blink uses complete()
  -- while applying previews, which cannot be exercised from Normal mode.
  vim.defer_fn(function()
    ok, err = xpcall(callback, debug.traceback)
    api.nvim_feedkeys(api.nvim_replace_termcodes('<Esc>', true, false, true), 'n', false)
  end, 10)
  api.nvim_feedkeys(keys, 'nx!', false)
  check(ok, err or 'input-mode test did not run')
end

local function git(...)
  local args = { 'git', '-C', root }
  vim.list_extend(args, { ... })
  local result = vim.system(args, { text = true }):wait()
  check(result.code == 0, result.stderr)
  return vim.trim(result.stdout)
end

local function mapping(lhs, mode)
  local leader = vim.g.mapleader or '\\'
  local map = vim.fn.maparg(lhs:gsub('<leader>', leader), mode or 'n', false, true)
  check(type(map.callback) == 'function', 'missing callback for ' .. lhs)
  return map.callback
end

local function picker_done(picker)
  check(
    vim.wait(5000, function()
      return picker.finder:count() > 0 and not picker.finder:running() and not picker.matcher.task:running()
    end, 10),
    'picker timed out'
  )
  return picker:items()
end

local function run()
  check(vim.v.errmsg == '', 'startup error: ' .. vim.v.errmsg)
  vim.wait(200)
  local capabilities = require('user.lsp').make_client_capabilities()
  check(capabilities.textDocument.completion.completionItem.snippetSupport, 'missing Blink LSP capabilities')
  check(not pcall(require, 'cmp'), 'nvim-cmp still installed')
  check(not pcall(require, 'telescope'), 'Telescope still installed')
  check(not pcall(require, 'neogit'), 'Neogit still installed')
  check(not pcall(require, 'diffbandit'), 'DiffBandit still installed')
  check(vim.fn.exists(':Git') ~= 2, 'Fugitive still installed')
  for _, executable in ipairs { 'git', 'gh', 'rg', 'fd' } do
    check(vim.fn.executable(executable) == 1, 'missing runtime tool: ' .. executable)
  end

  local blink = require('blink.cmp.config')
  check(not blink.completion.list.selection.preselect(), 'completion unexpectedly preselects')
  check(blink.completion.list.selection.auto_insert(), 'completion must insert when selecting an item')
  check(not blink.cmdline.completion.list.selection.preselect, 'command-line completion unexpectedly preselects')
  check(blink.cmdline.completion.list.selection.auto_insert, 'command-line selection must preview in the input')
  check(blink.fuzzy.implementation == 'rust', 'native Blink matcher not configured')
  local fuzzy_matcher = require('blink.cmp.fuzzy')
  check(fuzzy_matcher.implementation_type == 'rust', 'native Blink matcher did not load')
  check(#fuzzy_matcher.get_words('alpha beta') == 2, 'native Blink matcher failed')
  check(blink.cmdline.keymap['<C-h>'] ~= nil, 'missing history completion mapping')
  local action
  local fake_cmp = {
    is_visible = function()
      return false
    end,
    show = function(opts)
      action = opts.providers[1]
      return true
    end,
    cancel = function()
      action = 'cancel'
      return true
    end,
    scroll_documentation_down = function()
      action = 'scroll'
      return false
    end,
  }
  blink.keymap['<C-f>'][1](fake_cmp)
  check(action == 'path', 'C-f must request path completions when closed')
  fake_cmp.is_visible = function()
    return true
  end
  blink.keymap['<C-f>'][1](fake_cmp)
  check(action == 'scroll', 'C-f must not switch sources while the menu is visible')
  blink.keymap['<C-e>'][1](fake_cmp)
  check(action == 'cancel', 'C-e must revert the preview and hide a visible menu')
  vim.fn.histadd(':', 'echo "history smoke test"')
  local result
  local getcmdtype = vim.fn.getcmdtype
  vim.fn.getcmdtype = function()
    return ':'
  end
  require('user.completion_history').new():get_completions({ line = 'echo' }, function(value)
    result = value
  end)
  vim.fn.getcmdtype = getcmdtype
  check(result.items[1].label == 'echo "history smoke test"', 'history source lost most recent entry')
  check(result.items[1].textEdit.range['end'].character == 4, 'history must replace the entire command line')

  local oil_config = require('oil-git.config').get()
  check(oil_config.show_ignored_files and oil_config.show_ignored_directories, 'ignored Git indicators disabled')
  check(oil_config.symbol_position == 'eol', 'Oil symbols should not depend on statuscolumn')

  vim.fn.mkdir(root .. '/ignored', 'p')
  vim.fn.writefile({ 'ignored/', 'ignored.txt' }, root .. '/.gitignore')
  vim.fn.writefile({ 'first line', 'old value', 'third line' }, root .. '/one.txt')
  vim.fn.writefile({ 'unrelated' }, root .. '/two.txt')
  vim.fn.writefile({ 'ignored' }, root .. '/ignored/file.txt')
  vim.fn.writefile({ 'ignored' }, root .. '/ignored.txt')
  git('init', '--initial-branch=main')
  git('config', 'user.name', 'Neovim smoke test')
  git('config', 'user.email', 'nvim-test@example.invalid')
  git('add', '.')
  git('commit', '-m', 'Initial fixture')
  vim.fn.writefile({ 'unrelated update' }, root .. '/two.txt')
  git('commit', '-am', 'Only two.txt')
  vim.fn.writefile({ 'first line', 'new value', 'third line' }, root .. '/one.txt')
  vim.cmd.cd(root)
  vim.cmd.edit(root .. '/one.txt')

  -- Exercise Blink's actual menu and buffer edits, not just its settings.
  local cmp = require('blink.cmp')
  local completion_list = require('blink.cmp.completion.list')
  api.nvim_buf_set_lines(0, 0, -1, false, { 'alphaOne alphaTwo', 'al ' })
  api.nvim_win_set_cursor(0, { 2, 2 })
  with_input('i', function()
    cmp.show { providers = { 'buffer' } }
    await(function()
      return cmp.is_menu_visible() and #completion_list.items >= 2
    end, 'completion menu did not open')
    check(completion_list.get_selected_item() == nil, 'opening the menu selected its first item')
    check(api.nvim_get_current_line() == 'al ', 'opening the menu changed the input')
    check(blink.keymap['<Tab>'][1] == 'select_next', 'Tab must select without accepting')
    cmp.select_next()
    await(function()
      return completion_list.selected_item_idx == 1
    end, 'Tab action did not select the first item')
    check(
      api.nvim_get_current_line() == completion_list.get_selected_item().label .. ' ',
      'selection did not fill input'
    )
    cmp.select_next()
    await(function()
      return completion_list.selected_item_idx == 2
    end, 'second Tab action did not select the next item')
    check(
      api.nvim_get_current_line() == completion_list.get_selected_item().label .. ' ',
      'next selection did not update input'
    )
    blink.keymap['<C-e>'][1](cmp)
    await(function()
      return not cmp.is_visible()
    end, 'completion did not cancel')
    check(api.nvim_get_current_line() == 'al ', 'cancelling completion did not restore the typed input')
  end)
  with_input('/al', function()
    cmp.show { providers = { 'buffer' } }
    await(function()
      return cmp.is_menu_visible() and #completion_list.items >= 2
    end, 'command-line completion did not open')
    check(completion_list.get_selected_item() == nil, 'command-line menu opened with a selection')
    check(vim.fn.getcmdline() == 'al', 'command-line menu auto-filled its first item')
    cmp.select_next()
    await(function()
      return completion_list.selected_item_idx == 1
    end, 'command-line Tab action did not select')
    check(vim.fn.getcmdline() == completion_list.get_selected_item().label, 'command-line selection did not fill input')
    blink.cmdline.keymap['<C-e>'][1](cmp)
    await(function()
      return not cmp.is_visible()
    end, 'command-line completion did not cancel')
    check(vim.fn.getcmdline() == 'al', 'command-line cancel did not restore the typed input')
  end)
  vim.cmd.edit { bang = true, args = { root .. '/one.txt' } }

  local picker = require('snacks').picker
  -- Real process-backed file, live grep and fuzzy grep sources.
  local files = picker.files { cwd = root }
  check(#picker_done(files) >= 2, 'file picker returned no files')
  files:show()
  await(function()
    return files.input.win:valid() and files.list.win:valid() and files.preview.win:valid()
  end, 'picker layout did not open')
  files:close()
  local grep = picker.grep { cwd = root, search = 'new value' }
  check(#picker_done(grep) == 1, 'live grep did not find fixture')
  grep:close()
  local fuzzy = picker.grep { cwd = root, live = false, search = '', need_search = false, glob = '*.txt' }
  check(#picker_done(fuzzy) >= 3, 'fuzzy grep failed to enumerate lines')
  fuzzy:close()

  -- Preserve extension filters (including extensions not registered as rg types).
  local original_grep = picker.grep
  local captured
  picker.grep = function(opts)
    captured = opts
  end
  vim.cmd.file('fixture.hpp')
  mapping('<leader>st')()
  check(captured.glob == '*.hpp', 'same-extension search used an rg type instead of glob')
  mapping('<leader>s*g')()
  check(captured.live == false and captured.regex == false, 'word search must remain literal')
  vim.fn.setreg('v', 'preserve this register')
  vim.cmd.normal { bang = true, args = { 'gg0v4l' } }
  mapping('<leader>sg', 'x')()
  check(captured.search == 'first', 'visual grep lost the selection')
  check(vim.fn.getreg('v') == 'preserve this register', 'visual grep clobbered a register')
  api.nvim_feedkeys(api.nvim_replace_termcodes('<Esc>', true, false, true), 'nx', false)
  picker.grep = original_grep
  vim.cmd.edit(root .. '/one.txt')

  -- Ignored file and directory markers must actually render in Oil.
  require('oil').open(root)
  check(
    vim.wait(5000, function()
      if vim.bo.filetype ~= 'oil' then
        return false
      end
      local namespace = api.nvim_get_namespaces()['oil_git_status_' .. api.nvim_get_current_buf()]
      if not namespace then
        return false
      end
      local ignored = 0
      for _, mark in ipairs(api.nvim_buf_get_extmarks(0, namespace, 0, -1, { details = true })) do
        local text = mark[4].virt_text
        if text and text[1][2] == 'OilGitIgnored' then
          ignored = ignored + 1
        end
      end
      return ignored >= 2
    end, 10),
    'Oil did not render ignored file and directory indicators'
  )
  vim.cmd.edit(root .. '/one.txt')

  -- Git review tools belong to the full variant; the minimal editor must start
  -- without sourcing their configuration or installing their mappings.
  local has_diffview = vim.fn.exists(':DiffviewOpen') == 2
  if vim.env.NVIM_SMOKE_VARIANT then
    check(has_diffview == (vim.env.NVIM_SMOKE_VARIANT == 'full'), 'review plugins do not match the requested variant')
  end
  if has_diffview then
    local diffview = require('diffview')
    local lib = require('diffview.lib')
    mapping('<leader>gd')()
    await(function()
      local view = lib.get_current_view()
      return view and view.initialized and view.files:len() >= 1
    end, 'Diffview did not load changed files')
    local view = lib.get_current_view()
    check(view.panel:is_open(), 'missing changed-file panel')
    local editable
    await(function()
      for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
        local buf = api.nvim_win_get_buf(win)
        if vim.bo[buf].buftype == '' and api.nvim_buf_get_name(buf) == root .. '/one.txt' then
          editable = win
          return true
        end
      end
    end, 'diff target is not a real working-tree file')
    api.nvim_set_current_win(editable)
    check(not vim.tbl_isempty(vim.fn.maparg(']g', 'n', false, true)), 'missing diff hunk mapping')
    check(vim.fn.maparg(']d', 'n', false, true).desc:find('diagnostic'), 'diff overwrote diagnostics')
    check(vim.fn.maparg(']c', 'n', false, true).desc:find('quickfix'), 'diff overwrote quickfix')

    -- Add a multiline remark without interactive input or posting to GitHub.
    local input = vim.ui.input
    vim.ui.input = function(_, callback)
      callback('Please check this range')
    end
    vim.cmd.normal { bang = true, args = { 'ggVj' } }
    mapping('<leader>rc', 'x')()
    api.nvim_feedkeys(api.nvim_replace_termcodes('<Esc>', true, false, true), 'nx', false)
    vim.ui.input = input
    local review = require('remark.ui').review()
    check(#review.comments == 1 and review.comments[1].end_line == 2, 'remark range not captured')
    check(require('remark.config').options.github.mode == 'copy', 'GitHub publishing must be explicit')
    mapping('<leader>rv')()
    check(api.nvim_buf_get_name(0) == 'remark://review', 'remark export preview missing')
    diffview.close()

    -- A PR range ending at HEAD must also use the real file for Remark.
    vim.cmd.edit(root .. '/one.txt')
    diffview.open { 'HEAD~1...HEAD' }
    await(function()
      local range = lib.get_current_view()
      return range and range.initialized and range.files:len() >= 1
    end, 'revision range did not load')
    check(lib.get_current_view().right.type == require('diffview.vcs.rev').RevType.LOCAL, 'HEAD is not implied local')
    diffview.close()

    -- File history must not accidentally include unrelated repository commits.
    vim.cmd.edit(root .. '/one.txt')
    local file_history = diffview.file_history
    local history_args
    diffview.file_history = function(_, args)
      history_args = args
    end
    mapping('<leader>gfb')()
    check(vim.deep_equal(history_args, { root .. '/one.txt' }), 'file history is not scoped to current file')
    vim.cmd.file(root .. '/file with spaces.txt')
    mapping('<leader>gfb')()
    check(vim.deep_equal(history_args, { root .. '/file with spaces.txt' }), 'file history split a filename at spaces')
    mapping('<leader>gfc')()
    check(vim.deep_equal(history_args, { '-C' .. root }), 'repository history is not scoped to cwd')
    diffview.file_history = file_history
  else
    check(not pcall(require, 'diffview'), 'minimal variant unexpectedly includes Diffview')
    check(not pcall(require, 'remark'), 'minimal variant unexpectedly includes Remark')
    local leader = vim.g.mapleader or '\\'
    check(vim.fn.maparg(leader .. 'gd', 'n') == '', 'minimal variant installed diff mappings')
    check(vim.fn.maparg(leader .. 'rc', 'n') == '', 'minimal variant installed review mappings')
  end

  -- Native commenting preserves gcc and the comment operator.
  vim.bo.commentstring = '# %s'
  vim.cmd.normal('gggcc')
  check(api.nvim_buf_get_lines(0, 0, 1, false)[1]:match('^#'), 'native gcc commenting unavailable')
  vim.cmd.edit { bang = true, args = { root .. '/one.txt' } }
  check(#errors == 0, table.concat(errors, '\n'))
  check(vim.v.errmsg == '', 'runtime error: ' .. vim.v.errmsg)
end

local ok, err = xpcall(run, debug.traceback)
vim.cmd.cd(previous_cwd)
-- This exact test-owned directory is the only recursive cleanup target.
vim.fn.delete(root, 'rf')
if not ok then
  io.stderr:write(err .. '\n')
  vim.cmd.cquit(1)
else
  print('Neovim modernization smoke tests passed')
  vim.cmd('qa!')
end
