-- Colour for the syntax groups the vim syntax files leave unlinked.
--
-- There are no treesitter parsers in this config (they need a C toolchain), so
-- Nix and Dockerfile files are highlighted by syntax/nix.vim and
-- syntax/dockerfile.vim. Those leave the interesting half of a Dockerfile with
-- no group at all, and link a few groups to names no theme defines, so the text
-- came out in the default foreground.
--
-- Applied on ColorScheme: loading a theme runs `hi clear`, which drops anything
-- defined before it.

local M = {}

M.links = {
  -- dockerfile.vim defines these as bare regions: the image reference, and
  -- every value of ARG, ENV, LABEL, WORKDIR, EXPOSE, USER, VOLUME and COPY.
  dockerfileFrom = "String",
  dockerfileValue = "String",
  -- Its @JSON include (CMD/ENTRYPOINT/RUN in [...] form) uses Quote and Noise
  -- for the quotes and separators; no theme defines either.
  Quote = "Delimiter",
  Noise = "Delimiter",
  -- syntax/nix.vim links integers to Integer, which onedark does not define
  -- (it has Number), so every number in a Nix file was colourless.
  Integer = "Number",
}

local function apply()
  for group, target in pairs(M.links) do
    vim.api.nvim_set_hl(0, group, { link = target })
  end
  -- The workspace strip in the status line: bold, the green the rest of
  -- the setup uses (sway waybar's accent green). The selected workspace
  -- gets it as background, like the waybar's focused button.
  vim.api.nvim_set_hl(0, "CockpitWsNum", { fg = "#9ece6a", bold = true })
  vim.api.nvim_set_hl(0, "CockpitWsSel", { bg = "#9ece6a", fg = "#1a1b26", bold = true })
end

apply()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("config.highlights", { clear = true }),
  callback = apply,
  desc = "Colour the syntax groups the theme leaves undefined",
})

return M
