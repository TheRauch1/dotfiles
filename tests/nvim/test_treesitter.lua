-- The nixos flake's tree-sitter parsers and queries (plugins/treesitter.lua).
-- Skipped on machines without them. A nixpkgs update can bring queries that
-- no longer fit a parser: then a language loses its colour, quietly, so
-- every query is compiled here.
local bundle = vim.fn.stdpath("data") .. "/treesitter"
if not vim.uv.fs_stat(bundle) then return {} end

return {
  every_parser_and_query_loads = function()
    local parsers = vim.fn.globpath(bundle .. "/parser", "*.so", false, true)
    T.ok(#parsers > 40, ("only %d parsers in %s"):format(#parsers, bundle))
    local bad = {}
    for _, so in ipairs(parsers) do
      local lang = vim.fn.fnamemodify(so, ":t:r")
      local ok, err = pcall(vim.treesitter.language.add, lang)
      if not ok then bad[#bad + 1] = lang .. ": " .. tostring(err) end
      for _, kind in ipairs({ "highlights", "injections", "folds", "indents" }) do
        local good, e = pcall(vim.treesitter.query.get, lang, kind)
        if not good then bad[#bad + 1] = ("%s/%s: %s"):format(lang, kind, tostring(e):sub(1, 200)) end
      end
    end
    T.eq(bad, {})
  end,

  -- nvim-treesitter's plugin/filetypes.lua: filetypes whose parser has
  -- another name.
  filetypes_map_to_their_parsers = function()
    T.eq(vim.treesitter.language.get_lang("sh"), "bash")
    T.eq(vim.treesitter.language.get_lang("typescriptreact"), "tsx")
    T.eq(vim.treesitter.language.get_lang("yaml.helm-values"), "yaml")
  end,

  starts_in_files = function()
    for name, text in pairs({ ["x.py"] = "print(1)\n", ["x.nix"] = "{ a = 1; }\n", ["x.yaml"] = "a: 1\n" }) do
      local path = vim.fn.tempname() .. name
      vim.fn.writefile(vim.split(text, "\n"), path)
      vim.cmd("edit " .. vim.fn.fnameescape(path))
      T.ok(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()], "no tree-sitter in " .. name)
      vim.cmd("bwipeout!")
    end
  end,
}
