-- Tree-sitter: colour from real parsers, like VS Code's grammars.
--
-- Neovim brings parsers for Lua, Vim, C, Markdown and its help. The nixos
-- flake adds prebuilt ones for about 50 more (YAML, Helm, Python, Go, Rust,
-- TypeScript, Nix, Bash, Dockerfile, ...) with their queries, linked at
-- ~/.local/share/nvim/treesitter. Without that (a machine without Nix) those
-- languages keep Vim's regex syntax files. Nothing here ever compiles a
-- parser. config/autocmds.lua starts tree-sitter in each buffer that has one.
local bundle = vim.fn.stdpath("data") .. "/treesitter"

return {
  {
    dir = bundle,
    name = "treesitter-parsers",
    lazy = false,
    cond = vim.uv.fs_stat(bundle) ~= nil,
  },

  -- Sticky scroll (VS Code): the function, class or YAML keys around the
  -- cursor stay pinned at the top of the window. SPC t c turns it off.
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = { "BufReadPost", "BufNewFile" },
    cmd = "TSContext",
    opts = { max_lines = 5, multiline_threshold = 1, trim_scope = "inner" }, -- as VS Code: up to 5, the outer ones kept
  },
}
