-- A small native Blink source preserves explicit <C-h> command/search history
-- completion without retaining nvim-cmp or a compatibility layer.
local M = {}

function M.new()
  return setmetatable({}, { __index = M })
end

function M:enabled()
  return vim.fn.mode() == 'c' and vim.tbl_contains({ ':', '/', '?' }, vim.fn.getcmdtype())
end

function M:get_completions(ctx, callback)
  local history = vim.fn.getcmdtype() == ':' and ':' or '/'
  local items, seen = {}, {}
  for index = vim.fn.histnr(history), math.max(1, vim.fn.histnr(history) - 999), -1 do
    local entry = vim.fn.histget(history, index)
    if entry ~= '' and not seen[entry] then
      seen[entry] = true
      items[#items + 1] = {
        label = entry,
        kind = vim.lsp.protocol.CompletionItemKind.Text,
        textEdit = {
          newText = entry,
          range = {
            start = { line = 0, character = 0 },
            ['end'] = { line = 0, character = #ctx.line },
          },
        },
      }
    end
  end
  callback { items = items, is_incomplete_forward = false, is_incomplete_backward = false }
end

return M
