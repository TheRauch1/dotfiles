-- Without the nixos flake's tree-sitter parsers (apt/brew machines), Nix and
-- Dockerfile files are highlighted by the vim syntax files, and those leave
-- groups undefined or unmatched: see config/highlights.lua,
-- after/syntax/nix.vim and after/syntax/dockerfile.vim. The scratch buffers
-- here never start tree-sitter, so this runs on every machine.
local hl = require("config.highlights")

local function fg(name)
  return vim.api.nvim_get_hl(0, { name = name, link = false }).fg
end

local function open(ft, text)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text, "\n"))
  vim.bo[buf].filetype = ft
  T.eq(vim.bo[buf].syntax, ft, "syntax not loaded for " .. ft)
  return buf
end

-- Is the character at row/col (both 0-based) covered by a coloured group?
local function coloured(buf, row, col)
  for _, s in ipairs(vim.inspect_pos(buf, row, col, { syntax = true }).syntax or {}) do
    local h = vim.api.nvim_get_hl(0, { name = s.hl_group, link = false })
    if h.fg or h.bold then return true end
  end
  return false
end

-- 0-based row and column of the first occurrence of needle.
local function find(buf, needle)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for row = 0, #lines - 1 do
    local col = lines[row + 1]:find(needle, 1, true)
    if col then return row, col - 1 end
  end
  error("fixture has no " .. needle)
end

local function assert_coloured(buf, needle)
  local row, col = find(buf, needle)
  T.ok(coloured(buf, row, col), needle .. " has no colour")
end

-- Share of the non-blank characters with no coloured group; the Containerfile
-- fixture was at 33% before the links and the COPY/ADD match existed.
local function plain(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local uncoloured, total = 0, 0
  for row = 0, #lines - 1 do
    for col = 0, #lines[row + 1] - 1 do
      if lines[row + 1]:sub(col + 1, col + 1):match("%S") then
        total = total + 1
        if not coloured(buf, row, col) then uncoloured = uncoloured + 1 end
      end
    end
  end
  return uncoloured / total
end

return {
  links_resolve = function()
    for group, target in pairs(hl.links) do
      T.ok(fg(target), ("%s -> %s, which has no foreground"):format(group, target))
      T.eq(fg(group), fg(target), group .. " did not take the link")
    end
  end,

  -- syntax/dockerfile.vim links only string, keyword, comment and option: the
  -- image reference and every bare value had no group at all.
  dockerfile_values_coloured = function()
    local buf = open("dockerfile", T.fixture("Containerfile"))
    for _, needle in ipairs({
      "nixos/nix:2.24", -- FROM image
      "1.2.3", -- ARG value
      "slim", -- quoted ARG value
      "/root/.nix-profile/bin", -- ENV value
      "/src", -- WORKDIR, and COPY's destination
      "flake.nix", -- COPY source (the plain form, not a JSON array)
      "thing.tar.gz", -- ADD
      "8080", -- EXPOSE
      "1000", -- --chown
    }) do
      assert_coloured(buf, needle)
    end
  end,

  dockerfile_colour_coverage = function()
    local f = plain(open("dockerfile", T.fixture("Containerfile")))
    T.ok(f < 0.10, ("%.0f%% of the Containerfile has no colour"):format(f * 100))
  end,

  -- nixAttribute's \ze only matched a name not followed by a dot, so every
  -- component of a dotted path but the last one was plain.
  nix_dotted_paths_coloured = function()
    local buf = open("nix", T.fixture("sample.nix"))
    assert_coloured(buf, "services.foo.enable")
    local row, col = find(buf, "services.foo.enable")
    T.ok(coloured(buf, row, col + 9), "second component of the path is plain")
    T.ok(coloured(buf, row, col + 13), "last component of the path is plain")
    assert_coloured(buf, "packages.${system}.default")
  end,

  -- syntax/nix.vim links integers to Integer, which the theme does not define.
  nix_numbers_coloured = function()
    local buf = open("nix", T.fixture("sample.nix"))
    assert_coloured(buf, "42")
    assert_coloured(buf, "1.5")
  end,
}
