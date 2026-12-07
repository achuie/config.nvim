if vim.g.did_load_whichkey_plugin then
  return
end
vim.g.did_load_whichkey_plugin = true

local whichkey = require('which-key')
whichkey.setup {
  preset = 'helix'
}
whichkey.add({
  { "<leader>c", desc = "[c]hange" },
  { "<leader>s", desc = "[s]earch" },
  { "<leader>g", desc = "[g]it" },
  { "<leader>gf", desc = "[g]it [f]iles" },
  { "<leader>r", desc = "[r]eview" },
  { "<leader>r", desc = "[r]eview", mode = "x" },
  { "<leader>s", desc = "[s]earch", mode = "v" },
  { "<leader>t", desc = "[t]ools / pickers" },
})
