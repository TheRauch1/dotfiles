return {
  -- `jk` typed quickly leaves insert mode: iPad keyboards have no Esc.
  -- (C-[ also works.) Doom: evil-escape, 0.2 s.
  {
    "max397574/better-escape.nvim",
    event = "InsertEnter",
    opts = {
      timeout = 200,
      default_mappings = false,
      mappings = {
        i = { j = { k = "<Esc>" } },
        c = { j = { k = "<C-c>" } },
      },
    },
  },

  -- Multi-cursor (C-d / M-d, like VS Code's Cmd+D) is Neovim's own since
  -- 0.13: lua/config/multicursor.lua.

  -- ys / cs / ds surround, like evil-surround.
  { "kylechui/nvim-surround", event = "VeryLazy", opts = {} },

  -- Auto-close brackets (Doom +smartparens).
  { "nvim-mini/mini.pairs", event = "InsertEnter", opts = {} },

  -- Detect indentation from the file (Doom whitespace +guess).
  { "NMAC427/guess-indent.nvim", event = { "BufReadPost", "BufNewFile" }, opts = {} },

  -- Folder browser (Doom dired): h = up a folder, l = open.
  {
    "stevearc/oil.nvim",
    cmd = "Oil",
    init = function()
      -- Take over `nvim some/dir` (netrw is disabled).
      local arg = vim.fn.argv(0)
      if vim.fn.argc() == 1 and type(arg) == "string" and vim.fn.isdirectory(arg) == 1 then
        require("oil")
      end
    end,
    opts = {
      default_file_explorer = true,
      columns = vim.g.have_nerd_font and { "icon" } or {},
      skip_confirm_for_simple_edits = true,
      view_options = { show_hidden = true },
      float = { padding = 2, max_width = 100, max_height = 30 },
      keymaps = {
        ["h"] = { "actions.parent", mode = "n" },
        ["l"] = { "actions.select", mode = "n" },
        ["q"] = { "actions.close", mode = "n" },
        ["+"] = { function() vim.api.nvim_feedkeys("o", "n", false) end, mode = "n", desc = "New file / folder/ (type a name, then :w)" },
      },
    },
  },
}
