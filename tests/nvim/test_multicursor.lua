-- config.multicursor: C-d / M-d / M-D and {Visual} R on Neovim 0.13's own
-- cursors, and Esc removing them (keymaps.lua). Before 0.13 there are no
-- such cursors and setup() maps nothing: no tests then.
if vim.fn.has("nvim-0.13") == 0 then return {} end

local mc = require("config.multicursor")

-- Typed ("t"), so Neovim replays the edits at every cursor.
local function feed(keys) vim.api.nvim_feedkeys(vim.keycode(keys), "mtx", false) end

-- Extra cursors as "row:col" (1-based row, 0-based col), and the primary one.
local function cursors()
  local out = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, mc.ns, 0, -1, {})) do
    out[#out + 1] = ("%d:%d"):format(m[2] + 1, m[3])
  end
  return out
end
local function primary() return ("%d:%d"):format(unpack(vim.api.nvim_win_get_cursor(0))) end

local function buffer(lines, row, col)
  vim.fn.setreg("/", "") -- no search left over (from an earlier test or the shada file)
  vim.cmd.nohlsearch()
  mc.clear() -- nor an earlier test's cursors and colours
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_win_set_buf(0, buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_win_set_cursor(0, { row or 1, col or 0 })
  return buf
end

return {
  c_d_selects_the_word_then_adds_matches = function()
    local buf = buffer({ "foo bar foo", "baz foo end", "foo" }, 1, 1)
    feed("<C-d>") -- selects: nothing placed yet, the word and its matches light up
    T.eq(cursors(), {})
    T.eq(vim.fn.getreg("/"), [[\V\<foo\>]])
    T.eq(vim.v.hlsearch, 1)
    T.eq(primary(), "1:1")
    feed("<C-d>") -- a cursor at the start of the word, on to the next match
    T.eq(cursors(), { "1:0" })
    T.eq(primary(), "1:8")
    feed("<M-d>") -- M-d is C-d
    T.eq(cursors(), { "1:0", "1:8" })
    T.eq(primary(), "2:4")
    feed("cgnX<Esc>") -- every cursor plus the primary one
    T.eq(T.lines(buf), { "X bar X", "baz X end", "foo" })
    feed("u") -- all at once
    T.eq(T.lines(buf), { "foo bar foo", "baz foo end", "foo" })
  end,

  n_skips_a_match = function()
    buffer({ "a x a x a x a" })
    feed("<C-d><C-d>n<C-d>")
    T.eq(cursors(), { "1:0", "1:8" })
    T.eq(primary(), "1:12")
  end,

  shift_alt_d_goes_backwards = function()
    buffer({ "a x a x a" }, 1, 8)
    feed("<C-d><M-D>")
    T.eq(cursors(), { "1:8" })
    T.eq(primary(), "1:4")
  end,

  visual_c_d_takes_the_selection_literally = function()
    local buf = buffer({ "a.b x a.b", "axb y a.b" })
    feed("vll<C-d>")
    T.eq(vim.fn.mode(), "n")
    T.eq(cursors(), { "1:0" })
    T.eq(primary(), "1:6")
    feed("<C-d>")
    T.eq(cursors(), { "1:0", "1:6" })
    T.eq(primary(), "2:6") -- axb is no match: the dot is literal
    feed("cgnZ<Esc>")
    T.eq(T.lines(buf), { "Z x Z", "axb y Z" })
  end,

  visual_r_puts_a_cursor_on_every_match = function()
    local buf = buffer({ "a.b x a.b", "axb y a.b" }, 1, 6)
    feed("vllR")
    T.eq(cursors(), { "1:0", "1:6", "2:6" })
    feed("gvcZ<Esc>")
    T.eq(T.lines(buf), { "Z x Z", "axb y Z" })
  end,

  jk_leaves_insert_mode_at_every_cursor = function()
    local buf = buffer({ "foo foo foo" })
    feed("<C-d><C-d>ciwbarjk") -- better-escape: jk is Esc, its j undone everywhere
    T.eq(vim.fn.mode(), "n")
    T.eq(T.lines(buf), { "bar bar foo" })
  end,

  esc_removes_the_cursors_and_gq_brings_them_back = function()
    local buf = buffer({ "foo foo foo" })
    feed("<C-d><C-d><C-d>")
    T.ok(mc.active(buf))
    feed("<Esc>")
    T.eq(mc.active(buf), false)
    T.eq(vim.v.hlsearch, 0)
    feed("gQ")
    T.eq(cursors(), { "1:0", "1:4" })
  end,

  -- What will change looks selected: the match you're on and every cursor's
  -- match alike, the matches you'd skip differently, each cursor as a block;
  -- Esc puts the colours back. (Same screen attribute = same colours.)
  what_will_change_looks_selected = function()
    buffer({ "foo bar foo", "baz foo end" }, 1, 1)
    local cursorline, winhl = vim.wo.cursorline, vim.wo.winhighlight
    vim.wo.cursorline = false
    local function attr(l, c)
      local p = vim.fn.screenpos(0, l, c + 1)
      return vim.fn.screenattr(p.row, p.col)
    end
    feed("<C-d><C-d>") -- a cursor on the first foo, on to the second
    vim.cmd("redraw!")
    local selected, skipped, plain = attr(1, 9), attr(2, 5), attr(1, 5)
    T.eq(attr(1, 1), selected, "a cursor's match looks like the one you're on")
    T.ok(selected ~= skipped and skipped ~= plain and selected ~= plain, "selected / skipped / plain look alike")
    T.ok(attr(1, 0) ~= selected, "the cursor itself is not a block")
    T.eq(mc.statusline(), "2 cursors")
    feed("<Esc>")
    vim.cmd("redraw!")
    T.eq({ attr(1, 1), attr(1, 9), attr(2, 5) }, { plain, plain, plain })
    T.eq(mc.statusline(), "")
    T.eq(vim.wo.winhighlight, winhl)
    vim.wo.cursorline = cursorline
  end,

  c_d_leaves_the_other_cursors_in_follow_mode = function()
    buffer({ "foo 1 foo", "foo 2 foo", "foo 3" })
    feed("VjQ") -- a cursor on each line, and follow mode on
    T.eq(cursors(), { "1:0", "2:0" })
    T.eq(vim.bo.follow, true)
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    feed("<C-d><C-d>") -- only the primary cursor moves on (round to line 1)
    T.eq(cursors(), { "1:0", "2:0", "3:0" })
    T.eq(primary(), "1:0")
    T.eq(vim.bo.follow, false)
  end,
}
