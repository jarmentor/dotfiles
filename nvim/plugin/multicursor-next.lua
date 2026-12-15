-- Install: paste into your init.lua,
-- or save as ~/.config/nvim/plugin/multicursor-next.lua (sourced automatically).
--
-- KEYS (defaults)
--   Normal  s    Ctrl+D on a word: place a cursor at the start of the word under the
--                cursor and jump to its next whole-word match. Press again to add more.
--   Visual  s    Ctrl+D on a selection: add a cursor for the selection and select the
--                next match of the exact selected text. Press again to add more.
--   Visual  gs   Ctrl+Shift+L: a cursor on every match of the selected text.
--   Normal  gs   Same, for every whole-word match of the word under the cursor.
--                (Not S: nvim-surround owns it.)
--
--   Normal  Esc  Clear all cursors (keymaps.lua).
--
--   Normal  q=n  Skip a match.
--
-- With the default keys this REPLACES built-ins. Pick other keys below if
-- you use those.
--
-- Matching is exact: case-sensitive (ignores 'ignorecase'), literal (no regex), and
-- selections spanning several lines work.

local keys = {
    next_word = 's', -- normal mode: add cursor, go to next match of word
    next_selection = 's', -- visual mode: add cursor, go to next match of selection
    all_selection = 'gs', -- visual mode: cursor on every match of selection (normal mode: of word)
}

if vim.fn.has('nvim-0.13') == 0 then
    return
end

local mc_ns = vim.api.nvim_create_namespace('nvim.multicursor')

-- Move the primary cursor onto an extra cursor's position, removing that extra cursor
local function take_primary(lnum, col)
    vim.api.nvim_win_set_cursor(0, { lnum, col })
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, mc_ns, { lnum - 1, col }, { lnum - 1, col }, {})) do
        vim.api.nvim_buf_del_extmark(0, mc_ns, m[1])
    end
end

-- Move to the start of <cword> and make it the search pattern: whole word, exact case
-- regardless of 'ignorecase'. Returns false when there is no word.
local function word_pattern()
    local word = vim.fn.expand('<cword>')
    if word == '' then
        return false
    end
    -- On a non-word character (the $ of a PHP variable) <cword> is the word ahead, not behind
    local on_word = vim.fn.matchstr(vim.fn.getline('.'), [[\%]] .. vim.fn.col('.') .. [[c\k]]) ~= ''
    vim.fn.search([[\<]], on_word and 'bc' or 'c', vim.fn.line('.'))
    vim.fn.setreg('/', [[\V\C\<]] .. vim.fn.escape(word, [[\]]) .. [[\>]])
    return true
end

-- Normal s: add a cursor at the current word, jump to its next whole-word match.
vim.keymap.set('n', keys.next_word, function()
    if not word_pattern() then
        return
    end
    vim.bo.follow = false -- off during the jump, so only the primary moves
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    vim.api.nvim_buf_set_extmark(0, mc_ns, row - 1, col, {})
    vim.v.searchforward = 1
    vim.cmd('normal! n')
    -- wrapped around onto an existing cursor: the primary takes its place
    local r, c = unpack(vim.api.nvim_win_get_cursor(0))
    take_primary(r, c)
    vim.bo.follow = true
end, { desc = 'Multicursor: add cursor and go to next match' })

-- Set the search pattern to the exact selected text. Returns selection start, end, pattern.
local function select_pattern()
    local s, e = vim.fn.getpos('v'), vim.fn.getpos('.')
    if s[2] > e[2] or (s[2] == e[2] and s[3] > e[3]) then
        s, e = e, s
    end
    local text = vim.fn.getregion(s, e, { type = vim.fn.mode() })
    local escaped = vim.tbl_map(function(l)
        return vim.fn.escape(l, [[\]])
    end, text)
    vim.fn.setreg('/', [[\V\C]] .. table.concat(escaped, [[\n]]))
    vim.bo.follow = false
    return s, e, vim.fn.getreg('/')
end

-- add a cursor for the selection and select the next match.
-- Cursors are placed with the native `zq` operator (not the extmark API), because only
-- `zq` gives each cursor its own selection. Placing cursors through the API can't do that
-- yet (neovim/neovim#42258).
vim.keymap.set('x', keys.next_selection, function()
    local s, e, pat = select_pattern()
    vim.api.nvim_win_set_cursor(0, { e[2], e[3] - 1 })
    local m = vim.fn.searchpos(pat, 'W')
    if m[1] == 0 then -- no further match: keep the selection as it was
        vim.cmd('normal! \27gv')
        vim.bo.follow = true
        return
    end
    local me = vim.fn.searchpos(pat, 'cenW')
    -- run zq over the range from the first selection to the end of the new match
    vim.cmd('normal! \27')
    vim.api.nvim_buf_set_mark(0, '<', s[2], s[3] - 1, {})
    vim.api.nvim_buf_set_mark(0, '>', me[1], me[2] - 1, {})
    vim.cmd('normal! gvzqgn')
    take_primary(m[1], m[2] - 1)
    vim.cmd('normal! gn\27') -- the primary's own `gv` area is the new match
    vim.bo.follow = true
    -- Sent as if typed, so it repeats at every cursor and each one reselects its match.
    vim.api.nvim_feedkeys('gv', 'n', false)
end, { desc = 'Multicursor: add cursor and go to next match of selection' })

-- Put a cursor on every match of the search pattern; the one at lnum/col is the primary.
local function select_all(lnum, col)
    local view = vim.fn.winsaveview()
    vim.cmd('normal! ggVGzqgn')
    vim.fn.winrestview(view)
    take_primary(lnum, col)
    vim.cmd('normal! gn\27') -- the primary's own `gv` area is its match
    vim.bo.follow = true
    vim.api.nvim_feedkeys('gv', 'n', false) -- as if typed: selects the match at every cursor
end

-- a cursor on every match of the selection.
vim.keymap.set('x', keys.all_selection, function()
    local s = select_pattern()
    vim.cmd('normal! \27')
    select_all(s[2], s[3] - 1)
end, { desc = 'Multicursor: add cursor at every match of selection' })

-- a cursor on every match of the word under the cursor.
vim.keymap.set('n', keys.all_selection, function()
    if word_pattern() then
        vim.bo.follow = false
        select_all(unpack(vim.api.nvim_win_get_cursor(0)))
    end
end, { desc = 'Multicursor: add cursor at every match of word' })
