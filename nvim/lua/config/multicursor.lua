-- Multiple cursors: Neovim 0.13's own (:help multicursor), no plugin. Edits,
-- `.`, even macros replay at every cursor; u undoes them all at once.
--
-- Neovim's keys: Q puts a cursor here (or removes it), {Visual}Q one on every
-- selected line, zq{motion} one at every target (zq* every match of the word),
-- Ctrl+click one where you click; ]C / [C jump between them, gQ brings the
-- last ones back, q= makes motions move them all. CTRL-L would remove them,
-- but here it is the window/tmux key, so Esc does (keymaps.lua).
--
-- On top, VS Code's Cmd+D (Doom's M-d):
--   C-d / M-d   select the word under the cursor (it and its matches light
--               up); again: a cursor on it, and on to the next match
--   M-D         the same, on to the previous match
--   n / N       skip a match: the one you are on only gets a cursor with C-d
--   {Visual} C-d / M-d / M-D: the same for the selected text
--   {Visual} R  a cursor on every match of the selected text
-- then cgn (or ciw) and type: every match changes.
--
-- What will change looks selected, as in VS Code: from the first C-d until
-- Esc, the match you're on and every cursor's match are MultiCursorSelection,
-- the matches you'd skip only MultiCursorMatch (underlined), each extra
-- cursor a block (MCursor), and the status line counts them (statusline()).
-- Colours: config/highlights.lua.
local M = {}

M.ns = vim.api.nvim_create_namespace("nvim.multicursor")
local sel_ns = vim.api.nvim_create_namespace("config.multicursor")

--- Does the buffer have extra cursors?
function M.active(buf)
  return #vim.api.nvim_buf_get_extmarks(buf or 0, M.ns, 0, -1, { limit = 1 }) > 0
end

--- " 3 cursors" in the status line while there are extra cursors.
function M.statusline()
  local n = #vim.api.nvim_buf_get_extmarks(0, M.ns, 0, -1, {})
  return n > 0 and ("%d cursors"):format(n + 1) or ""
end

-- The selection look for this window, until Esc (M.clear) or a new search:
-- the current match (CurSearch) as selected, the other matches underlined.
local function session_on()
  if vim.w.mc_winhl ~= nil then return end
  vim.w.mc_winhl = vim.wo.winhighlight
  local hl = "Search:MultiCursorMatch,CurSearch:MultiCursorSelection"
  vim.wo.winhighlight = vim.wo.winhighlight == "" and hl or (vim.wo.winhighlight .. "," .. hl)
end

local function session_off()
  if vim.w.mc_winhl == nil then return end
  vim.wo.winhighlight = vim.w.mc_winhl
  vim.w.mc_winhl = nil
end

--- Esc: the extra cursors go, and the selection look with them.
function M.clear()
  vim.api.nvim_buf_clear_namespace(0, M.ns, 0, -1)
  session_off()
end

-- Every cursor's match drawn as selected (redrawn from the cursors and the
-- search each time, so it can't go stale).
local function draw_selections(_, win, buf, top, bot)
  if vim.w[win].mc_winhl == nil then return false end
  local pat = vim.fn.getreg("/")
  if pat == "" then return false end
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, M.ns, { top, 0 }, { bot, -1 }, {})) do
    local row, col = m[2], m[3]
    for _, hit in ipairs(vim.fn.matchbufline(buf, pat, row + 1, row + 1)) do
      if hit.byteidx <= col and col < hit.byteidx + math.max(#hit.text, 1) then
        vim.api.nvim_buf_set_extmark(buf, sel_ns, row, hit.byteidx, {
          end_col = hit.byteidx + #hit.text, hl_group = "MultiCursorSelection", ephemeral = true,
        })
      end
    end
  end
  return false
end

-- Patterns are very nomagic (\V): the text as written, only \ is special.
local function esc(text) return vim.fn.escape(text, "\\") end

local function search_for(pat)
  vim.fn.setreg("/", pat)
  vim.v.hlsearch = 1
end

-- The match of pat the cursor is on, as { row, col } (col 0-based).
local function match_here(pat)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  for _, m in ipairs(vim.fn.matchbufline(vim.api.nvim_get_current_buf(), pat, row, row)) do
    if m.byteidx <= col and col < m.byteidx + math.max(#m.text, 1) then return { row, m.byteidx } end
  end
end

-- A cursor at pos; then the primary cursor moves on to the next match.
local function add_and_move(pos, pat, backward)
  vim.bo.follow = false -- like Q: the other cursors stay where they are
  vim.api.nvim_buf_set_extmark(0, M.ns, pos[1] - 1, pos[2], {})
  vim.fn.search(pat, backward and "bw" or "w")
end

--- C-d / M-d / M-D in Normal mode.
function M.next(backward)
  if vim.v.cascading then return end -- replayed at the other cursors: they stay
  session_on()
  local pat = vim.fn.getreg("/")
  local here = vim.v.hlsearch == 1 and pat ~= "" and match_here(pat)
  if here then return add_and_move(here, pat, backward) end
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  search_for("\\V\\<" .. esc(word) .. "\\>")
  if not match_here(vim.fn.getreg("/")) then vim.fn.search(vim.fn.getreg("/"), "cW") end
end

-- {Visual}: the selected text as a pattern, its start, and back to Normal mode.
local function take_selection()
  local mode, a, b = vim.fn.mode(), vim.fn.getpos("v"), vim.fn.getpos(".")
  local lines = vim.fn.getregion(a, b, { type = mode })
  if a[2] > b[2] or (a[2] == b[2] and a[3] > b[3]) then a, b = b, a end
  local col = mode == "V" and 0 or (mode == "\22" and math.min(a[3], b[3]) or a[3]) - 1
  vim.cmd("normal! \27")
  vim.api.nvim_win_set_cursor(0, { a[2], col })
  search_for("\\V" .. table.concat(vim.tbl_map(esc, lines), "\\n"))
  return vim.fn.getreg("/"), { a[2], col }
end

--- {Visual} C-d / M-d / M-D: the selection is the first match.
function M.next_selected(backward)
  if vim.v.cascading then return end
  session_on()
  local pat, start = take_selection()
  add_and_move(start, pat, backward)
end

--- {Visual} R: a cursor on every match of the selection.
function M.all_selected()
  if vim.v.cascading then return end
  session_on()
  take_selection()
  vim.cmd("normal! zqn")
end

function M.setup()
  if vim.fn.has("nvim-0.13") == 0 then return end -- Q and zq mean other things before
  local function map(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { desc = desc }) end
  for _, lhs in ipairs({ "<C-d>", "<M-d>" }) do
    map("n", lhs, function() M.next() end, "Multicursor: select word / add it, on to the next match")
    map("x", lhs, function() M.next_selected() end, "Multicursor: add selection, on to the next match")
  end
  map("n", "<M-D>", function() M.next(true) end, "Multicursor: add, on to the previous match")
  map("x", "<M-D>", function() M.next_selected(true) end, "Multicursor: add selection, on to the previous match")
  map("x", "R", M.all_selected, "Multicursor: a cursor on every match of the selection")
  vim.api.nvim_set_decoration_provider(sel_ns, { on_win = draw_selections })
  -- A new search is a search again: normal match colours.
  vim.api.nvim_create_autocmd("CmdlineEnter", {
    group = vim.api.nvim_create_augroup("config.multicursor", { clear = true }),
    pattern = { "/", "?" },
    callback = session_off,
  })
end

return M
