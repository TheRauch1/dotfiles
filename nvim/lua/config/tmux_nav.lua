-- Ctrl-h/j/k/l: to the window in that direction, and past Neovim's edge on
-- to the tmux pane there (vim-tmux-navigator's idea, without the plugin).
--
-- tmux's half is in cockpit/ide/tmux.conf: it sends these keys to a pane
-- whose @pane-is-vim option is set and moves between panes everywhere
-- else. This module sets that option on its pane while Neovim runs (and
-- clears it when Neovim exits or is suspended), so tmux needs no `ps` per
-- key and no guess at the process name.
--
-- Normal mode only: in a terminal buffer (the agent drawer, :terminal)
-- Ctrl-h/j/k/l stay the program's (backspace, newline, kill-line, clear).
local M = {}

M.tmux_dir = { h = "L", j = "D", k = "U", l = "R" }

local function in_tmux()
  return vim.env.TMUX ~= nil and vim.env.TMUX ~= "" and vim.env.TMUX_PANE ~= nil
end

-- tmux against the server and pane Neovim runs in. sync: wait for it (on
-- exit, so the flag is gone before the pane's shell gets the keys again).
function M.tmux(args, sync)
  if not in_tmux() then return end
  local cmd = vim.list_extend({ "tmux" }, args)
  if sync then
    vim.fn.system(cmd)
  else
    vim.fn.jobstart(cmd)
  end
end

function M.navigate(key)
  local win = vim.api.nvim_get_current_win()
  vim.cmd("wincmd " .. key)
  if vim.api.nvim_get_current_win() == win then
    M.tmux({ "select-pane", "-t", vim.env.TMUX_PANE, "-" .. M.tmux_dir[key] })
  end
end

function M.mark(on, sync)
  if on then
    M.tmux({ "set-option", "-p", "-t", vim.env.TMUX_PANE, "@pane-is-vim", "1" }, sync)
  else
    M.tmux({ "set-option", "-p", "-u", "-t", vim.env.TMUX_PANE, "@pane-is-vim" }, sync)
  end
end

function M.setup()
  local names = { h = "left", j = "down", k = "up", l = "right" }
  for key, name in pairs(names) do
    vim.keymap.set("n", "<C-" .. key .. ">", function() M.navigate(key) end,
      { silent = true, desc = "Window " .. name .. " (or the tmux pane there)" })
  end
  if not in_tmux() then return end
  local group = vim.api.nvim_create_augroup("tmux_nav", { clear = true })
  vim.api.nvim_create_autocmd({ "VimEnter", "VimResume" }, {
    group = group, callback = function() M.mark(true) end,
  })
  vim.api.nvim_create_autocmd({ "VimLeavePre", "VimSuspend" }, {
    group = group, callback = function() M.mark(false, true) end,
  })
end

return M
