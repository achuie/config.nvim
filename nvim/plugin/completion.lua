if vim.g.did_load_completion_plugin then
  return
end
vim.g.did_load_completion_plugin = true

local function show_source(source)
  return function(cmp)
    return cmp.show { providers = { source } }
  end
end

local function toggle(cmp)
  if cmp.is_visible() then
    return cmp.cancel()
  end
  return cmp.show()
end

local function scroll_or_source(direction, source)
  return function(cmp)
    if cmp.is_visible() then
      if direction < 0 then
        cmp.scroll_documentation_up(4)
      else
        cmp.scroll_documentation_down(4)
      end
      return true
    end
    return cmp.show { providers = { source } }
  end
end

local function show_after_word(cmp)
  local col = vim.api.nvim_win_get_cursor(0)[2]
  if col > 0 and vim.api.nvim_get_current_line():sub(col, col):match('%S') then
    return cmp.show()
  end
end

require('blink.cmp').setup {
  enabled = function()
    return vim.bo.buftype ~= 'prompt' and vim.b.completion ~= false
  end,
  keymap = {
    preset = 'none',
    ['<C-n>'] = { 'select_next', 'snippet_forward', show_after_word, 'fallback' },
    ['<C-p>'] = { 'select_prev', 'snippet_backward', 'fallback' },
    ['<Tab>'] = { 'select_next', 'snippet_forward', 'fallback' },
    ['<S-Tab>'] = { 'select_prev', 'snippet_backward', 'fallback' },
    ['<C-e>'] = { toggle },
    ['<C-CR>'] = { 'select_and_accept', 'fallback' },
    ['<C-b>'] = { scroll_or_source(-1, 'buffer') },
    ['<C-f>'] = { scroll_or_source(1, 'path') },
    ['<C-o>'] = { show_source('lsp') },
  },
  completion = {
    keyword = { range = 'full' },
    list = { selection = { preselect = false, auto_insert = true } },
    menu = {
      max_height = 20,
      draw = { columns = { { 'kind_icon' }, { 'label', 'label_description', gap = 1 }, { 'source_name' } } },
    },
    documentation = { auto_show = true },
    ghost_text = { enabled = true },
  },
  -- Native snippets are sufficient for LSP snippets; no separate snippet engine.
  snippets = { preset = 'default' },
  signature = { enabled = true },
  fuzzy = { implementation = 'rust' },
  sources = {
    default = { 'lsp', 'path', 'buffer', 'snippets' },
    providers = {
      lsp = {
        min_keyword_length = function(ctx)
          local trigger = ctx.trigger.initial_kind
          return (trigger == 'manual' or trigger == 'trigger_character') and 0 or 3
        end,
        fallbacks = {},
      },
      path = { fallbacks = {} },
      history = { name = 'History', module = 'user.completion_history', score_offset = -5 },
    },
  },
  cmdline = {
    enabled = true,
    keymap = {
      preset = 'none',
      ['<C-n>'] = { 'select_next', 'show', 'fallback' },
      ['<C-p>'] = { 'select_prev', 'fallback' },
      ['<Tab>'] = { 'show', 'select_next', 'fallback' },
      ['<S-Tab>'] = { 'select_prev', 'fallback' },
      ['<C-e>'] = { toggle },
      ['<C-CR>'] = { 'select_and_accept', 'fallback' },
      ['<C-b>'] = { scroll_or_source(-1, 'buffer') },
      ['<C-f>'] = { scroll_or_source(1, 'path') },
      ['<C-h>'] = { show_source('history') },
      ['<C-c>'] = { show_source('cmdline'), 'fallback' },
    },
    sources = function()
      if vim.fn.getcmdtype() == ':' then
        return { 'cmdline', 'path', 'history' }
      end
      return { 'buffer', 'history' }
    end,
    completion = {
      list = { selection = { preselect = false, auto_insert = true } },
      menu = { auto_show = true },
    },
  },
}
