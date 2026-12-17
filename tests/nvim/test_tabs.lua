-- The open files as tabs at the top (bufferline, plugins/ui.lua).
require("lazy").load({ plugins = { "bufferline.nvim" } })

local function files(...)
  local dir = vim.fn.resolve(vim.fn.tempname())
  vim.fn.mkdir(dir, "p")
  local out = {}
  for _, name in ipairs({ ... }) do
    out[#out + 1] = dir .. "/" .. name
    vim.fn.writefile({ name }, out[#out])
  end
  return out
end

local function tabline()
  vim.cmd("redrawtabline")
  return vim.api.nvim_eval_statusline(vim.o.tabline, { use_tabline = true, maxwidth = vim.o.columns }).str
end

return {
  every_open_file_gets_a_tab = function()
    local columns = vim.o.columns
    vim.o.columns = 300
    local f = files("tabs-one.lua", "tabs-two.yaml")
    vim.cmd.edit(f[1])
    vim.cmd.edit(f[2])
    vim.bo.modified = true
    local bar = tabline()
    T.ok(bar:find("tabs-one.lua", 1, true), "no tab for the first file: " .. bar)
    T.ok(bar:find("tabs-two.yaml ●", 1, true), "no tab, or no ●, for the unsaved file: " .. bar)
    vim.bo.modified = false
    vim.cmd("%bwipeout!")
    vim.o.columns = columns
  end,

  -- Numbered; SPC 1..9 goes to that number, new
  -- files go at the end so the numbers stay put.
  space_number_goes_to_that_tab = function()
    vim.cmd("silent! %bwipeout!")
    local columns = vim.o.columns
    vim.o.columns = 300
    local f = files("num-a.txt", "num-b.txt", "num-c.txt")
    for _, p in ipairs(f) do vim.cmd.edit(p) end
    local bar = tabline()
    T.ok(bar:find("1 num-a.txt", 1, true) and bar:find("3 num-c.txt", 1, true), "tabs not numbered: " .. bar)
    local function space(n) vim.fn.maparg("<leader>" .. n, "n", false, true).callback() end
    space(2)
    T.eq(vim.fn.expand("%:t"), "num-b.txt")
    space(9) -- no tab 9: stays
    T.eq(vim.fn.expand("%:t"), "num-b.txt")
    space(1)
    vim.cmd.edit(files("num-d.txt")[1])
    T.ok(tabline():find("4 num-d.txt", 1, true), "a new file is not the last tab: " .. tabline())
    vim.cmd("%bwipeout!")
    vim.o.columns = columns
  end,
}
