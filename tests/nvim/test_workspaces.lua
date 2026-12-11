-- Restoring a project (config/workspaces.lua): its files come back with
-- filetype detection, or the buffers have no highlighting (bash, yaml, ...):
-- neither Vim's syntax files nor tree-sitter (where the nixos flake's
-- parsers are). And all its open files come back as its file tabs.
--
-- The restore runs on VimEnter. An :edit inside that event does not trigger
-- filetype detection, so it has to be scheduled after it; these start a real
-- Neovim (the bug only shows in the startup path) with a saved session.
-- tab(proj, file) returns the saved project (file(name, lines) writes one of
-- its files); report is a Lua expression the restored Neovim prints.
local function restore_session(tab, report)
  local dir = vim.fn.tempname()
  local proj = dir .. "/proj"
  local state = dir .. "/state"
  vim.fn.mkdir(state .. "/nvim/cockpit", "p")
  vim.fn.mkdir(proj, "p")
  local function file(name, lines)
    local path = proj .. "/" .. name
    vim.fn.writefile(lines, path)
    return path
  end
  local saved = tab(proj, file)
  saved.cwd = proj
  vim.fn.writefile({ vim.json.encode({ version = 1, current = 1, tabs = { saved } }) },
    state .. "/nvim/cockpit/test.json")

  local res = vim.system({
    "nvim", "--headless",
    "--cmd", "let g:cockpit_restore=1",
    "-c", "lua vim.defer_fn(function() io.write('RESULT=' .. (" .. report .. ") .. '\\n'); vim.cmd('qa!') end, 1500)",
  }, {
    text = true,
    timeout = 20000,
    env = { XDG_STATE_HOME = state, COCKPIT_NAME = "test", NVIM = "" },
  }):wait(25000)

  vim.fn.delete(dir, "rf")
  T.eq(res.code, 0, "restoring Neovim failed:\n" .. (res.stderr or ""))
  return res.stdout or ""
end

return {
  restored_buffers_have_filetype_and_syntax = function()
    local out = restore_session(function(_, file)
      return { file = file("x.sh", { "#!/bin/bash", "echo hi" }), cursor = { 1, 0 } }
    end, [[vim.bo.filetype .. '|' .. (vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] and 'ts' or tostring(vim.b.current_syntax))]])
    T.ok(out:find("RESULT=sh|bash", 1, true) or out:find("RESULT=sh|ts", 1, true),
      "restored buffer has no filetype/syntax:\n" .. out)
  end,

  -- The file tabs come back in their order, the file you were in current.
  restored_project_has_its_file_tabs = function()
    local out = restore_session(function(_, file)
      local a, b, c = file("a.txt", { "a" }), file("b.txt", { "b" }), file("c.txt", { "c" })
      return { file = b, cursor = { 1, 0 }, files = { c, a, b, "/nonexistent/gone.txt" } }
    end, [[table.concat(vim.tbl_map(function(b) return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ':t') end,
      vim.tbl_filter(function(b) return vim.bo[b].buflisted and vim.api.nvim_buf_get_name(b) ~= '' end, vim.api.nvim_list_bufs())), ',')
      .. '|' .. vim.fn.expand('%:t')]])
    T.ok(out:find("RESULT=c.txt,a.txt,b.txt|b.txt", 1, true), "restored file tabs:\n" .. out)
  end,
}
