-- Restored workspaces must open their files with filetype detection, or the
-- buffers come back with no syntax highlighting (bash, yaml, ...).
--
-- The restore runs on VimEnter. An :edit inside that event does not trigger
-- filetype detection, so it has to be scheduled after it; this starts a real
-- Neovim (the bug only shows in the startup path) with a saved session.
local function restore_session()
  local dir = vim.fn.tempname()
  local proj = dir .. "/proj"
  local state = dir .. "/state"
  vim.fn.mkdir(state .. "/nvim/cockpit", "p")
  vim.fn.mkdir(proj, "p")
  local file = proj .. "/x.sh"
  vim.fn.writefile({ "#!/bin/bash", "echo hi" }, file)
  vim.fn.writefile({
    vim.json.encode({
      version = 1,
      current = 1,
      tabs = { { cwd = proj, file = file, cursor = { 1, 0 } } },
    }),
  }, state .. "/nvim/cockpit/test.json")

  local res = vim.system({
    "nvim", "--headless",
    "--cmd", "let g:cockpit_restore=1",
    "-c", "lua vim.defer_fn(function() "
      .. "io.write('RESULT=' .. vim.bo.filetype .. '|' .. tostring(vim.b.current_syntax) .. '\\n'); "
      .. "vim.cmd('qa!') end, 1500)",
  }, {
    text = true,
    timeout = 20000,
    env = { XDG_STATE_HOME = state, COCKPIT_NAME = "test", NVIM = "" },
  }):wait(25000)

  vim.fn.delete(dir, "rf")
  return res
end

local function make_repo()
  local dir = vim.fn.tempname()
  local sub = dir .. "/sub"
  vim.fn.mkdir(sub, "p")
  vim.fn.system({ "git", "init", "-q", dir })
  local file = sub .. "/x.txt"
  vim.fn.writefile({ "hello" }, file)
  return dir, file
end
--- Make the current tab look "used" so open_file makes a new one.
local function fill_current_tab()
  local f = vim.fn.tempname() .. ".txt"
  vim.fn.writefile({ "occupied" }, f)
  vim.cmd("edit " .. vim.fn.fnameescape(f))
end

return {
  open_file_workspace_creates_tab_with_repo_cwd = function()
    local ws = require("config.workspaces")
    fill_current_tab()
    local dir, file = make_repo()
    local before = vim.fn.tabpagenr("$")
    T.ok(ws.open_file(file), "open_file failed")
    T.eq(vim.fn.tabpagenr("$"), before + 1, "no new tab")
    T.eq(vim.fn.getcwd(-1, vim.fn.tabpagenr()), dir, "tcd should be the repo root")
    T.eq(vim.api.nvim_buf_get_name(0), file, "file not opened")
    T.eq(vim.t.cockpit_file, file, "cockpit_file not set")
    vim.cmd("tabclose!")
    vim.fn.delete(dir, "rf")
  end,

  open_scratch_opens_new_workspace = function()
    local ws = require("config.workspaces")
    fill_current_tab()
    local before = vim.fn.tabpagenr("$")
    ws.open_scratch()
    T.eq(vim.fn.tabpagenr("$"), before + 1, "no new tab")
    T.eq(vim.bo.buftype, "nofile", "scratch buffer type wrong")
    vim.cmd("tabclose!")
  end,

  snapshot_marks_file_workspaces = function()
    local ws = require("config.workspaces")
    fill_current_tab()
    local dir, file = make_repo()
    ws.open_file(file)
    local snap = ws.snapshot()
    local found = false
    for _, t in ipairs(snap.tabs) do
      if t.file_ws and t.file == file then found = true end
    end
    T.ok(found, "file_ws missing from snapshot")
    vim.cmd("tabclose!")
    vim.fn.delete(dir, "rf")
  end,

  pop_to_split_moves_file_into_previous_tab = function()
    local ws = require("config.workspaces")
    fill_current_tab()
    local dir, file = make_repo()
    local before = vim.fn.tabpagenr("$")
    ws.open_file(file)
    T.ok(ws.pop_to_split("v"), "pop_to_split failed")
    T.eq(vim.fn.tabpagenr("$"), before, "file workspace not closed")
    local found = false
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)) == file then found = true end
    end
    T.ok(found, "file not in a split of the previous tab")
    vim.fn.delete(dir, "rf")
  end,

  restored_buffers_have_filetype_and_syntax = function()
    local res = restore_session()
    T.eq(res.code, 0, "restoring Neovim failed:\n" .. (res.stderr or ""))
    T.ok(res.stdout:find("RESULT=sh|bash", 1, true),
      "restored buffer has no filetype/syntax:\n" .. (res.stdout or "") .. (res.stderr or ""))
  end,
}
