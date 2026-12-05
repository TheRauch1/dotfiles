-- Projects as workspaces (tab pages), remembered across restarts.
--
-- One Neovim holds all your projects: each tab page is one project (its
-- own :tcd), with its own agent drawer (config/agent.lua). The status line
-- lists them with their numbers and the agent's state, so you see at a
-- glance which project is waiting for you.
--
-- The layout is saved to stdpath("state")/cockpit/<name>.json whenever it
-- changes and on exit: per project its directory, the file you were in,
-- the cursor, and whether it had an agent. `dev` (bin/dev) starts
-- Neovim with vim.g.cockpit_restore, so after a reboot every project comes
-- back, and Alt+a resumes each agent's last conversation (pi -c).
local M = {}

M.name = vim.env.COCKPIT_NAME or "default"

local function session_file()
  local d = vim.fn.stdpath("state") .. "/cockpit"
  vim.fn.mkdir(d, "p")
  return ("%s/%s.json"):format(d, M.name)
end
M.session_file = session_file

--- Git repo containing `path` (a file or folder), or nil. Works through the
--- links of a workspace folder (~/ws/acme/api -> ~/dev/acme-api).
function M.repo_of(path)
  return vim.fs.root(path, ".git")
end

--- Repos linked in a workspace folder (subfolders with a .git), sorted.
function M.workspace_repos(dir)
  local out = {}
  for name in vim.fs.dir(dir) do
    local p = dir .. "/" .. name
    if vim.fn.isdirectory(p) == 1 and vim.uv.fs_stat(p .. "/.git") then out[#out + 1] = p end
  end
  table.sort(out)
  return out
end

local function tab_cwd(tabnr) return vim.fn.getcwd(-1, tabnr) end

local function empty_tab(tab)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local ft = vim.bo[buf].filetype
    if vim.api.nvim_buf_get_name(buf) ~= "" and ft ~= "snacks_dashboard" then return false end
    if vim.bo[buf].modified then return false end
  end
  return true
end

--- Go to the workspace of `dir`, creating it (a new tab, :tcd dir) if needed.
--- A new workspace starts in the watch layout (agent beside the live diff;
--- vim.g.cockpit_layout = "code" opens the file picker instead).
--- opts.files = false skips the file picker, opts.layout overrides.
function M.open(dir, opts)
  opts = opts or {}
  dir = vim.fs.normalize(vim.fn.fnamemodify(dir, ":p")):gsub("/$", "")
  for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
    if tab_cwd(i) == dir then
      vim.api.nvim_set_current_tabpage(tab)
      return false
    end
  end
  if not empty_tab(0) then vim.cmd("tabnew") end
  vim.cmd("tcd " .. vim.fn.fnameescape(dir))
  local layout = opts.layout or vim.g.cockpit_layout or "watch"
  if layout == "watch" and vim.fs.root(dir, ".git") then
    require("config.agent").watch(dir)
  elseif opts.files ~= false then
    pcall(function() Snacks.picker.files({ cwd = dir, title = "Files in " .. vim.fn.fnamemodify(dir, ":~") }) end)
  end
  M.save()
  return true
end

--- Open `file` in its own workspace tab (tcd = the file's repo root, else
--- its folder), labelled with the file name in the tab line. Picker and oil
--- opens use this; project tabs are unaffected. The tab count grows by one
--- per open (Vim's `:tab drop`-style dedup is deliberately not used).
function M.open_file(file)
  local path = vim.fn.fnamemodify(file, ":p")
  if vim.fn.filereadable(path) ~= 1 then
    vim.notify("no such file: " .. path, vim.log.levels.WARN)
    return false
  end
  if not empty_tab(0) then vim.cmd("tabnew") end
  local root = M.repo_of(path) or vim.fn.fnamemodify(path, ":h")
  vim.cmd("tcd " .. vim.fn.fnameescape(root))
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  vim.t.cockpit_file = path
  M.save()
  return true
end

--- Open an oil buffer in its own workspace tab (see open_file).
function M.open_buffer_in_workspace(buf)
  local file = vim.api.nvim_buf_get_name(buf)
  local root = (file ~= "" and (M.repo_of(file) or vim.fn.fnamemodify(file, ":h"))) or vim.fn.getcwd()
  if not empty_tab(0) then vim.cmd("tabnew") end
  vim.cmd("tcd " .. vim.fn.fnameescape(root))
  vim.api.nvim_set_current_buf(buf)
  if file ~= "" then vim.t.cockpit_file = file end
  M.save()
  return true
end

--- Open a scratch buffer in a new workspace tab.
function M.open_scratch()
  if not empty_tab(0) then vim.cmd("tabnew") end
  local buf = vim.api.nvim_create_buf(true, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_name(buf, ("scratch://cockpit/%d"):format(buf))
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  M.save()
  return buf
end

--- Close the current workspace tab (like :tabclose, kept for the keymap).
--- The last tab instead deletes the buffer, so it never errors out.
function M.close_tab()
  if vim.fn.tabpagenr("$") > 1 then
    local ok, err = pcall(vim.cmd.tabclose)
    if not ok then vim.notify(err, vim.log.levels.WARN) end
  else
    pcall(vim.cmd.bdelete)
  end
end

--- Move the file shown in this (single-window) workspace into a split of
--- the previous tab (default) or the next one when this is the first tab.
--- dir = "v" splits right, "s" splits below. When the current tab has more
--- than one window, or the only tab, it splits in place instead.
function M.pop_to_split(dir)
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  if vim.bo[buf].buftype ~= "" or file == "" or file:match("^%w+://") then
    vim.notify("not a file buffer", vim.log.levels.WARN)
    return false
  end
  local tabs = vim.api.nvim_list_tabpages()
  local cur_nr = vim.fn.tabpagenr()
  local cmd = dir == "v" and "vsplit" or "split"
  if #tabs == 1
    or #vim.api.nvim_tabpage_list_wins(vim.api.nvim_get_current_tabpage()) > 1 then
    vim.cmd(cmd .. " " .. vim.fn.fnameescape(file))
    return true
  end
  local cur = vim.api.nvim_get_current_tabpage()
  local target = cur_nr > 1 and tabs[cur_nr - 1] or tabs[2]
  vim.api.nvim_set_current_tabpage(target)
  vim.cmd(cmd .. " " .. vim.fn.fnameescape(file))
  -- Close the file's workspace tab when nothing in it is modified.
  local clean = true
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(cur)) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].modified then clean = false end
  end
  if clean then
    vim.api.nvim_set_current_tabpage(target)
    vim.cmd("tabclose " .. cur_nr)
  else
    vim.api.nvim_set_current_tabpage(cur)
    vim.notify("workspace kept: something in it is unsaved", vim.log.levels.WARN)
  end
  return true
end

--- SPC p p: pick a project under ~/dev, open it as a workspace.
function M.pick_project()
  if require("config.agent").ide then
    -- ide: projects are tmux tabs; the same picker as prefix p.
    vim.fn.jobstart({ "tmux", "display-popup", "-E", "-w", "70%", "-h", "60%",
      vim.fn.expand("~/.config/cockpit/ide/pick-project.sh") })
    return
  end
  Snacks.picker.projects({
    confirm = function(picker, item)
      picker:close()
      if item then M.open(item.file) end
    end,
  })
end

---------------------------------------------------------------------------
-- The workspace strip for the status line: " 1 dotfiles │ 2 a.txt ◐ ".
-- Numbers match SPC TAB 1..9; clickable; at most 9 entries windowed around
-- the current one; labels capped. The current workspace is highlighted.
---------------------------------------------------------------------------

--- The status line can't use %N T click regions (tabline only); %N@func@
--- does the same for the status line. Middle click closes the workspace.
function M.switch(minwid, _, button, _)
  if button == "m" then
    local ok, err = pcall(vim.cmd, "tabclose " .. tostring(minwid))
    if not ok then vim.notify(err, vim.log.levels.WARN) end
  else
    vim.cmd("tabnext " .. tostring(minwid))
  end
end

function M.component()
  local agent = require("config.agent")
  local tabs = vim.api.nvim_list_tabpages()
  local n = #tabs
  if n == 0 then return "" end
  local cur = vim.fn.tabpagenr()
  local window = 9
  local start = 1
  if n > window then
    start = math.max(1, math.min(cur - math.floor(window / 2), n - window + 1))
  end
  local entries = {}
  for i = start, math.min(start + window - 1, n) do
    local tab = tabs[i]
    local root = tab_cwd(i)
    local label = vim.t[tab].cockpit_file
        and vim.fn.fnamemodify(vim.t[tab].cockpit_file, ":t")
      or (root and vim.fn.fnamemodify(root, ":t") or "")
    if label == "" then label = "[no file]" end
    if #label > 18 then label = label:sub(1, 17) .. "…" end
    local mark = root and agent.mark(root) or ""
    local group = i == cur and "%#CockpitWsSel#" or "%#TabLine#"
    local num_group = i == cur and "%#CockpitWsSel#" or "%#CockpitWsNum#"
    local click = ("%%%d@v:lua.require'config.workspaces'.switch@"):format(i)
    entries[#entries + 1] = table.concat({
      group, click,
      " ", num_group, tostring(i),
      group, " ", label,
      mark ~= "" and (" " .. mark) or "",
      group, " %X",
    })
  end
  local s = table.concat(entries, "%#TabLineFill#│")
  if start > 1 then s = " %#TabLine#%#CockpitWsNum#<%#TabLineFill#│" .. s end
  if start + window - 1 < n then s = s .. "%#TabLineFill#│%#TabLine#%#CockpitWsNum#> " end
  return s
end

---------------------------------------------------------------------------
-- Save / restore
---------------------------------------------------------------------------

local function main_file(tab)
  local best, area = nil, -1
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype == "" and name ~= "" and vim.api.nvim_win_get_config(win).relative == "" then
      local a = vim.api.nvim_win_get_width(win) * vim.api.nvim_win_get_height(win)
      if a > area then best, area = { file = name, cursor = vim.api.nvim_win_get_cursor(win) }, a end
    end
  end
  return best
end

function M.snapshot()
  local agents = require("config.agent").roots_with_agents()
  local tabs = {}
  local current = 1
  for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local cwd = tab_cwd(i)
    local f = main_file(tab)
    local ag = agents[cwd]
    local layout = vim.t[tab].cockpit_watch and "watch" or nil
    tabs[#tabs + 1] = { cwd = cwd, file = f and f.file, cursor = f and f.cursor,
      agent = ag and true or nil, session = type(ag) == "string" and ag or nil, layout = layout,
      file_ws = vim.t[tab].cockpit_file and true or nil }
    if tab == vim.api.nvim_get_current_tabpage() then current = i end
  end
  return { version = 1, current = current, tabs = tabs }
end

local restoring = false

function M.save()
  if restoring or vim.g.cockpit_restore == nil then return end
  local data = M.snapshot()
  -- Never overwrite a saved multi-project session with an empty start.
  if #data.tabs == 1 and not data.tabs[1].file and not data.tabs[1].agent then return end
  local path = session_file()
  local tmp = path .. ".tmp"
  vim.fn.writefile({ vim.json.encode(data) }, tmp)
  local uv = vim.uv or vim.loop
  uv.fs_rename(tmp, path)
end

function M.restore(data)
  if not data then
    local path = session_file()
    if vim.fn.filereadable(path) == 0 then return false end
    local ok, d = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
    if not ok or type(d) ~= "table" or type(d.tabs) ~= "table" then return false end
    data = d
  end
  restoring = true
  local agent = require("config.agent")
  local first = true
  local watch = {}
  for _, t in ipairs(data.tabs) do
    if type(t.cwd) == "string" and vim.fn.isdirectory(t.cwd) == 1 then
      if not first then vim.cmd("tabnew") end
      first = false
      vim.cmd("tcd " .. vim.fn.fnameescape(t.cwd))
      if t.file and vim.fn.filereadable(t.file) == 1 then
        if t.file_ws then vim.t.cockpit_file = t.file end
        vim.cmd("edit " .. vim.fn.fnameescape(t.file))
        if type(t.cursor) == "table" then
          pcall(vim.api.nvim_win_set_cursor, 0, { t.cursor[1], t.cursor[2] })
          vim.cmd("normal! zz")
        end
      end
      if t.agent then agent.mark_resume(t.cwd, t.session) end
      if t.layout == "watch" then
        watch[#watch + 1] = vim.api.nvim_get_current_tabpage()
        vim.t.cockpit_watch = t.cwd
      end
    end
  end
  local n = vim.fn.tabpagenr("$")
  vim.cmd("tabnext " .. math.min(math.max(tonumber(data.current) or 1, 1), n))
  restoring = false
  -- Watch tabs come back with their agent beside the live diff.
  local cur = vim.api.nvim_get_current_tabpage()
  for _, tab in ipairs(watch) do
    vim.api.nvim_set_current_tabpage(tab)
    agent.watch(vim.t.cockpit_watch, { insert = false })
  end
  vim.api.nvim_set_current_tabpage(cur)
  vim.cmd.stopinsert()
  return not first
end

function M.setup()
  if vim.env.COCKPIT_IDE then
    -- ide: tmux shows the projects; this Neovim is one project with the
    -- file tree and git panel open, like VS Code's side bar.
    local sidebar = require("config.sidebar")
    sidebar.min_columns = 0
    vim.api.nvim_create_autocmd("VimEnter", {
      group = vim.api.nvim_create_augroup("cockpit_ide", { clear = true }),
      once = true,
      callback = function()
        vim.defer_fn(function()
          pcall(sidebar.toggle_tree)
          pcall(function() vim.cmd("wincmd p") end)
          local git = M.repo_of(vim.fn.getcwd()) or M.workspace_repos(vim.fn.getcwd())[1]
          if git then pcall(sidebar.show_git, git) end
        end, 100)
      end,
    })
    -- Tell tmux which repo you're in, so prefix g opens lazygit there (in a
    -- workspace of several repos, the one of the current file).
    if vim.env.TMUX and vim.env.TMUX_PANE then
      vim.api.nvim_create_autocmd({ "BufEnter", "DirChanged" }, {
        group = vim.api.nvim_create_augroup("cockpit_ide_git", { clear = true }),
        callback = function(ev)
          local name = vim.api.nvim_buf_get_name(ev.buf)
          local root = (vim.bo[ev.buf].buftype == "" and name ~= "" and M.repo_of(name)) or M.repo_of(vim.fn.getcwd())
          if root == M._git_root then return end
          M._git_root = root
          vim.fn.jobstart({ "tmux", "set", "-p", "-t", vim.env.TMUX_PANE, root and "@git_root" or "-u",
            root and root or "@git_root" })
        end,
      })
    end
  else
    -- The workspace strip lives in the status line (lualine component).
  end
  local group = vim.api.nvim_create_augroup("cockpit_workspaces", { clear = true })
  vim.api.nvim_create_autocmd({ "TabNewEntered", "TabClosed", "TabEnter", "DirChanged", "BufEnter", "VimLeavePre" }, {
    group = group,
    callback = function()
      -- During startup and on quick buffer hops, save a moment later, once.
      if M._pending then return end
      M._pending = true
      vim.defer_fn(function() M._pending = false; pcall(M.save) end, 200)
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", { group = group, callback = function() pcall(M.save) end })
  vim.api.nvim_create_user_command("Cockpit", function()
    vim.g.cockpit_restore = vim.g.cockpit_restore or 1
    if not M.restore() then vim.notify("No saved projects yet (" .. session_file() .. ")") end
  end, { desc = "Restore saved projects and agents" })
  if vim.g.cockpit_restore and vim.fn.argc() == 0 then
    vim.api.nvim_create_autocmd("VimEnter", {
      group = group,
      once = true,
      nested = true,
      callback = function()
        -- Restore after VimEnter: an :edit inside the event does not run
        -- filetype detection, so every restored buffer came back with no
        -- filetype and no syntax highlighting (bash, yaml, ...).
        vim.schedule(function() M.restore() end)
      end,
    })
  end
end

return M
