-- config.tmux_nav: Ctrl-h/j/k/l over Neovim's windows, then on to tmux.
local nav = require("config.tmux_nav")

-- Runs fn(calls) as if inside tmux pane %7, recording the tmux commands
-- instead of running them.
local function in_tmux(fn)
  local calls = {}
  local job, sys = vim.fn.jobstart, vim.fn.system
  local env = { vim.env.TMUX, vim.env.TMUX_PANE }
  vim.env.TMUX, vim.env.TMUX_PANE = "/tmp/tmux-test/default,1,0", "%7"
  vim.fn.jobstart = function(cmd) calls[#calls + 1] = { "job", cmd }; return 1 end
  vim.fn.system = function(cmd) calls[#calls + 1] = { "sync", cmd }; return "" end
  local ok, err = pcall(fn, calls)
  vim.fn.jobstart, vim.fn.system = job, sys
  vim.env.TMUX, vim.env.TMUX_PANE = env[1], env[2]
  if not ok then error(err, 0) end
end

return {
  moves_between_windows = function()
    vim.cmd("silent! only")
    vim.cmd("vsplit")
    vim.cmd("wincmd h") -- splitright puts the new window on the right
    local left = vim.api.nvim_get_current_win()
    in_tmux(function(calls)
      nav.navigate("l")
      T.eq(vim.api.nvim_get_current_win() ~= left, true)
      nav.navigate("h")
      T.eq(vim.api.nvim_get_current_win(), left)
      T.eq(#calls, 0)
    end)
    vim.cmd("silent! only")
  end,

  edge_goes_to_the_tmux_pane = function()
    vim.cmd("silent! only")
    in_tmux(function(calls)
      nav.navigate("h")
      nav.navigate("k")
      T.eq(calls, {
        { "job", { "tmux", "select-pane", "-t", "%7", "-L" } },
        { "job", { "tmux", "select-pane", "-t", "%7", "-U" } },
      })
    end)
  end,

  outside_tmux_stays = function()
    vim.cmd("silent! only")
    local env = { vim.env.TMUX, vim.env.TMUX_PANE }
    vim.env.TMUX, vim.env.TMUX_PANE = nil, nil
    local ok = pcall(nav.navigate, "l")
    vim.env.TMUX, vim.env.TMUX_PANE = env[1], env[2]
    T.eq(ok, true)
  end,

  flags_the_pane = function()
    in_tmux(function(calls)
      nav.mark(true)
      nav.mark(false, true)
      T.eq(calls, {
        { "job", { "tmux", "set-option", "-p", "-t", "%7", "@pane-is-vim", "1" } },
        { "sync", { "tmux", "set-option", "-p", "-u", "-t", "%7", "@pane-is-vim" } },
      })
    end)
  end,

  maps_normal_mode_only = function()
    nav.setup()
    for _, key in ipairs({ "<C-h>", "<C-j>", "<C-k>", "<C-l>" }) do
      T.eq(vim.fn.maparg(key, "n") ~= "" or vim.fn.mapcheck(key, "n") ~= "", true)
      T.eq(vim.fn.maparg(key, "t"), "")
    end
  end,
}
