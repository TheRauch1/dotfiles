-- The open files as tabs at the top (bufferline, plugins/ui.lua), and the
-- project remembering them (config/workspaces.lua).
require("lazy").load({ plugins = { "bufferline.nvim" } })
local ws = require("config.workspaces")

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

  -- Numbered like ide's project tabs; SPC 1..9 goes to that number, new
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

  -- What a restart brings back: the files, in their tab order.
  the_project_remembers_its_files = function()
    local f = files("snap-a.txt", "snap-b.txt")
    vim.cmd.edit(f[1])
    vim.cmd.edit(f[2])
    local saved = ws.snapshot().tabs[vim.fn.tabpagenr()].files or {}
    local ia, ib = vim.fn.index(saved, f[1]), vim.fn.index(saved, f[2])
    T.ok(ia >= 0 and ib > ia, "saved files: " .. vim.inspect(saved))
    vim.cmd("%bwipeout!")
  end,

  -- The project list in the bottom bar: only in `dev`, not in ide nor in a
  -- plain nvim.
  project_list_only_in_dev = function()
    local ide, restore = vim.env.COCKPIT_IDE, vim.g.cockpit_restore
    vim.env.COCKPIT_IDE, vim.g.cockpit_restore = nil, nil
    T.eq(ws.is_dev(), false, "plain nvim")
    vim.g.cockpit_restore = 1
    T.eq(ws.is_dev(), true, "dev")
    vim.env.COCKPIT_IDE = "1"
    T.eq(ws.is_dev(), false, "ide")
    vim.env.COCKPIT_IDE, vim.g.cockpit_restore = ide, restore
  end,

  -- `dev` (several projects as tab pages in one Neovim): a project's tabs
  -- are its own files; ide (one Neovim per project) shows them all.
  tabs_belong_to_the_project = function()
    local f = files("in.txt")
    local other = files("out.txt")[1]
    vim.cmd.edit(f[1])
    local inside, outside = vim.fn.bufnr(f[1]), vim.fn.bufadd(other)
    vim.cmd("tabnew")
    vim.cmd("tcd " .. vim.fn.fnameescape(vim.fs.dirname(f[1])))
    local ide = vim.env.COCKPIT_IDE
    vim.env.COCKPIT_IDE = nil
    T.eq({ ws.in_project(inside), ws.in_project(outside) }, { true, false })
    vim.env.COCKPIT_IDE = "1"
    T.eq(ws.in_project(outside), true)
    vim.env.COCKPIT_IDE = ide
    vim.cmd("tabclose")
    vim.cmd("%bwipeout!")
  end,
}
