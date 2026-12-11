-- Restored workspaces must open their files with filetype detection, or the
-- buffers come back with no highlighting (bash, yaml, ...): neither Vim's
-- syntax files nor tree-sitter (where the nixos flake's parsers are).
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
      .. "local ts = vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()]; "
      .. "io.write('RESULT=' .. vim.bo.filetype .. '|' .. (ts and 'ts' or tostring(vim.b.current_syntax)) .. '\\n'); "
      .. "vim.cmd('qa!') end, 1500)",
  }, {
    text = true,
    timeout = 20000,
    env = { XDG_STATE_HOME = state, COCKPIT_NAME = "test", NVIM = "" },
  }):wait(25000)

  vim.fn.delete(dir, "rf")
  return res
end

return {
  restored_buffers_have_filetype_and_syntax = function()
    local res = restore_session()
    T.eq(res.code, 0, "restoring Neovim failed:\n" .. (res.stderr or ""))
    T.ok(res.stdout:find("RESULT=sh|bash", 1, true) or res.stdout:find("RESULT=sh|ts", 1, true),
      "restored buffer has no filetype/syntax:\n" .. (res.stdout or "") .. (res.stderr or ""))
  end,
}
