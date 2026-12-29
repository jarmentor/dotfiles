--  See `:help vim.keymap.set()`

-- Clear highlights on search when pressing <Esc> in normal mode
--  See `:help hlsearch`
-- Clears multicursors too: the built-in <C-l> for that belongs to vim-tmux-navigator
vim.keymap.set('n', '<Esc>', function()
  vim.cmd 'nohlsearch'
  vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace 'nvim.multicursor', 0, -1)
end, { desc = 'Clear search highlight and multicursors' })

-- Capital W and Q commands (fixed to work properly)
vim.api.nvim_create_user_command('W', function(opts)
  vim.cmd('w' .. (opts.bang and '!' or ''))
end, { bang = true })
vim.api.nvim_create_user_command('Q', function(opts)
  vim.cmd('q' .. (opts.bang and '!' or ''))
end, { bang = true })

-- Diagnostic keymaps
vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- TIP: Disable arrow keys in normal mode
vim.keymap.set('n', '<left>', '<cmd>echo "Use h to move!!"<CR>')
vim.keymap.set('n', '<right>', '<cmd>echo "Use l to move!!"<CR>')
vim.keymap.set('n', '<up>', '<cmd>echo "Use k to move!!"<CR>')
vim.keymap.set('n', '<down>', '<cmd>echo "Use j to move!!"<CR>')

-- <C-hjkl> window nav comes from vim-tmux-navigator; it overrides anything set here

-- Easy splits: horizontal and vertical
vim.keymap.set('n', '<leader>-', '<cmd>split<CR>', { desc = 'Horizontal split window' })
vim.keymap.set('n', '<leader>|', '<cmd>vsplit<CR>', { desc = 'Vertical split window' })

-- Move selected lines with J/K in visual mode (normal J=join and K=hover stay;
-- visual-mode join is now gJ). Avoids Alt-j/k, which tmux intercepts.
vim.keymap.set('v', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move block down' })
vim.keymap.set('v', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move block up' })

-- Buffer management
vim.keymap.set('n', '<leader>bd', function()
  Snacks.bufdelete()
end, { desc = '[B]uffer [D]elete' })
vim.keymap.set('n', '<leader>bo', function()
  -- scratch/unnamed buffers can never be written, so drop them without prompting
  Snacks.bufdelete.delete {
    force = true,
    filter = function(b)
      return b ~= vim.api.nvim_get_current_buf() and (vim.bo[b].buftype ~= '' or vim.api.nvim_buf_get_name(b) == '')
    end,
  }
  Snacks.bufdelete.other()
end, { desc = '[B]uffer [O]nly (close others)' })
vim.keymap.set('n', '<leader>bn', '<cmd>bnext<CR>', { desc = '[B]uffer [N]ext' })
vim.keymap.set('n', '<leader>bp', '<cmd>bprevious<CR>', { desc = '[B]uffer [P]revious' })
vim.keymap.set('n', '<leader>bt', '<cmd>tabnew<CR>', { desc = '[B]uffer in new [T]ab' })

vim.keymap.set('n', '[b', '<cmd>bprevious<CR>', { desc = 'Previous buffer' })
vim.keymap.set('n', ']b', '<cmd>bnext<CR>', { desc = 'Next buffer' })

-- Tab cycles buffers. Safe because tmux extended-keys (.tmux.conf) lets nvim
-- see <Tab> and <C-i> as distinct keys, so the jumplist keeps working.
vim.keymap.set('n', '<Tab>', '<cmd>bnext<CR>', { desc = 'Next buffer' })
vim.keymap.set('n', '<S-Tab>', '<cmd>bprevious<CR>', { desc = 'Previous buffer' })

-- Better window management
vim.keymap.set('n', '<leader>ww', '<C-w>w', { desc = 'Switch [W]indow' })
vim.keymap.set('n', '<leader>wd', '<C-w>c', { desc = '[W]indow [D]elete/close' })
vim.keymap.set('n', '<leader>w-', '<C-w>s', { desc = '[W]indow split horizontally' })
vim.keymap.set('n', '<leader>w|', '<C-w>v', { desc = '[W]indow split vertically' })
vim.keymap.set('n', '<leader>wo', '<C-w>o', { desc = '[W]indow [O]nly (close others)' })

-- Quickfix and location list navigation
vim.keymap.set('n', '[q', '<cmd>cprevious<CR>', { desc = 'Previous quickfix' })
vim.keymap.set('n', ']q', '<cmd>cnext<CR>', { desc = 'Next quickfix' })
vim.keymap.set('n', '[l', '<cmd>lprevious<CR>', { desc = 'Previous location list' })
vim.keymap.set('n', ']l', '<cmd>lnext<CR>', { desc = 'Next location list' })

-- Better text navigation
vim.keymap.set({ 'n', 'x' }, 'j', "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true, desc = 'Down (visual line)' })
vim.keymap.set({ 'n', 'x' }, 'k', "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true, desc = 'Up (visual line)' })

-- Better indenting
vim.keymap.set('v', '<', '<gv', { desc = 'Indent left and reselect' })
vim.keymap.set('v', '>', '>gv', { desc = 'Indent right and reselect' })

-- Unique selected lines
vim.keymap.set('v', '<leader>u', ':sort u<CR>gv', { desc = '[U]nique selected lines' })

-- Trim trailing whitespace
vim.keymap.set('v', '<leader>tw', [[:s/\s\+$//e<CR>]], { desc = 'Trim trailing whitespace' })

-- Base64 encode/decode selection (line-wise filter through shell)
vim.keymap.set('x', '<leader>be', ':!base64<CR>', { desc = '[B]ase64 [E]ncode selection' })
vim.keymap.set('x', '<leader>bd', ':!base64 -d<CR>', { desc = '[B]ase64 [D]ecode selection' })

-- Center search results
vim.keymap.set('n', 'n', 'nzz', { desc = 'Next search result (centered)' })
vim.keymap.set('n', 'N', 'Nzz', { desc = 'Previous search result (centered)' })
vim.keymap.set('n', '*', '*zz', { desc = 'Search word under cursor (centered)' })
vim.keymap.set('n', '#', '#zz', { desc = 'Search word backward (centered)' })

-- Save with Ctrl+S
vim.keymap.set({ 'n', 'i', 'v' }, '<C-s>', '<cmd>w<CR><Esc>', { desc = 'Save file' })

-- Toggle options
vim.keymap.set('n', '<leader>tw', '<cmd>set wrap!<CR>', { desc = '[T]oggle [W]rap' })
vim.keymap.set('n', '<leader>tn', '<cmd>set number! relativenumber!<CR>', { desc = '[T]oggle [N]umber' })
vim.keymap.set('n', '<leader>ts', '<cmd>set spell!<CR>', { desc = '[T]oggle [S]pell' })
vim.keymap.set('n', '<leader>tF', ':set filetype=', { desc = 'Set [F]iletype (<Tab> completes)' })

-- Toggle diagnostics (linting errors) — in markdown, toggles clean reading mode
local _clean_reading = false
local _clean_reading_saved = {}

vim.keymap.set('n', '<leader>te', function()
  -- Markdown: toggle clean reading mode
  if vim.bo.filetype == 'markdown' then
    _clean_reading = not _clean_reading

    if _clean_reading then
      -- Save current state
      _clean_reading_saved = {
        number = vim.wo.number,
        relativenumber = vim.wo.relativenumber,
        signcolumn = vim.wo.signcolumn,
        cursorline = vim.wo.cursorline,
        spell = vim.wo.spell,
        list = vim.wo.list,
        laststatus = vim.o.laststatus,
        diagnostics = vim.diagnostic.is_enabled(),
      }

      -- Strip chrome
      vim.wo.number = false
      vim.wo.relativenumber = false
      vim.wo.signcolumn = 'no'
      vim.wo.cursorline = false
      vim.wo.spell = false
      vim.wo.list = false
      vim.o.laststatus = 0
      vim.diagnostic.enable(false)
      vim.lsp.enable('harper_ls', false)

      print('Clean reading: on')
    else
      -- Restore saved state
      local s = _clean_reading_saved
      vim.wo.number = s.number
      vim.wo.relativenumber = s.relativenumber
      vim.wo.signcolumn = s.signcolumn
      vim.wo.cursorline = s.cursorline
      vim.wo.spell = s.spell
      vim.wo.list = s.list
      vim.o.laststatus = s.laststatus
      if s.diagnostics then
        vim.diagnostic.enable(true)
        vim.lsp.enable('harper_ls') -- reattaches to open buffers, no :edit needed
      end

      print('Clean reading: off')
    end
    return
  end

  -- Non-markdown: toggle diagnostics as before
  local is_enabled = vim.diagnostic.is_enabled()
  vim.diagnostic.enable(not is_enabled)

  vim.lsp.enable('harper_ls', not is_enabled)
end, { desc = '[T]oggle [E]rrors / clean reading (md)' })

-- Toggle virtual text (inline diagnostic messages)
vim.keymap.set('n', '<leader>tv', function()
  local current = vim.diagnostic.config().virtual_text
  vim.diagnostic.config({ virtual_text = not current })
end, { desc = '[T]oggle [V]irtual text' })

-- <leader>tg removed: it duplicated <leader>te's non-markdown branch

-- LSP utilities
vim.keymap.set('n', '<leader>lr', '<cmd>LspRestart<CR>', { desc = '[L]SP [R]estart' })
vim.keymap.set('n', '<leader>L', '<cmd>Lazy<CR>', { desc = 'Open [L]azy' })

vim.keymap.set({ 'n', 'x' }, '<leader>cd', function()
  require('apiarist.docblock').document()
  vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false) -- leave visual mode
end, { desc = '[C]ode [D]ocblock (PHP, local AI)' })

vim.keymap.set({ 'n', 'x' }, '<leader>cg', function()
  require('apiarist.fill').fill()
end, { desc = '[C]ode: [G]o, finish this snippet (local AI)' })

-- Harper LSP spelling navigation and correction
vim.keymap.set('n', ']s', function()
  vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.HINT, float = true })
end, { desc = 'Next spelling issue' })

vim.keymap.set('n', '[s', function()
  vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.HINT, float = true })
end, { desc = 'Previous spelling issue' })

-- Better spelling correction that selects the whole word
vim.keymap.set('n', '<leader>sp', function()
  -- Select the word under cursor first
  vim.cmd('normal! viw')
  vim.lsp.buf.code_action()
end, { desc = '[S]pelling [P]roposals' })
vim.keymap.set('n', '<leader>tz', '<cmd>ZenMode<CR>', { desc = '[T]oggle [Z]en Mode' })

-- Toggle markdown checkboxes
local function toggle_checkbox()
  local line = vim.api.nvim_get_current_line()
  local row = vim.api.nvim_win_get_cursor(0)[1] - 1 -- 0-indexed
  local indent = line:match('^(%s*)') or ''
  local new_line

  if line:match('^%s*- %[ %]') then
    -- Unchecked → checked
    new_line = line:gsub('%- %[ %]', '- [x]', 1)
  elseif line:match('^%s*- %[x%]') then
    -- Checked → unchecked
    new_line = line:gsub('%- %[x%]', '- [ ]', 1)
  elseif line:match('^%s*[-*+] ') then
    -- Bullet → checkbox (preserve content after the bullet)
    local content = line:match('^%s*[-*+] (.*)')
    new_line = indent .. '- [ ] ' .. content
  else
    -- Plain text or empty → add checkbox
    local text = line:match('^%s*(.-)%s*$') or ''
    new_line = indent .. '- [ ] ' .. text
  end

  vim.api.nvim_buf_set_lines(0, row, row + 1, false, { new_line })
end

vim.keymap.set('n', '<leader>k', toggle_checkbox, { desc = 'Toggle markdown checkbox' })

-- Copy file paths
local function copy_path(expression)
  local path = vim.fn.expand(expression)
  if path == '' then
    return vim.notify('This buffer has no file', vim.log.levels.WARN)
  end
  vim.fn.setreg('+', path)
  vim.notify('Copied: ' .. path)
end

vim.keymap.set('n', '<leader>yp', function() copy_path '%:p' end, { desc = '[Y]ank file [P]ath (absolute)' })
vim.keymap.set('n', '<leader>yr', function() copy_path '%:.' end, { desc = '[Y]ank [R]elative path' })
vim.keymap.set('n', '<leader>yd', function() copy_path '%:p:h' end, { desc = '[Y]ank [D]irectory path' })

-- Not <leader>of: obsidian.nvim's lazy `keys` stub wins that at startup
vim.keymap.set('n', '<leader>O', '<cmd>!open %:p:h<CR>', { desc = '[O]pen in Finder' })

-- Visual mode search - search for selected text
vim.keymap.set('v', '//', 'y/\\V<C-R>=escape(@",\'/\\\')<CR><CR>', { desc = 'Search selected text' })

-- Better diagnostic navigation
vim.keymap.set('n', ']d', function()
  vim.diagnostic.jump({ count = 1, float = true })
end, { desc = 'Next diagnostic' })
vim.keymap.set('n', '[d', function()
  vim.diagnostic.jump({ count = -1, float = true })
end, { desc = 'Previous diagnostic' })
vim.keymap.set('n', ']e', function()
  vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR, float = true })
end, { desc = 'Next error' })
vim.keymap.set('n', '[e', function()
  vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.ERROR, float = true })
end, { desc = 'Previous error' })

-- Quick window equalize
vim.keymap.set('n', '<leader>w=', '<C-w>=', { desc = '[W]indow [=] equalize' })

-- On gA, not gt: gt is built-in next-tab and <leader>bt opens tabs
local function open_ticket()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  
  -- Get Accelo base URL from environment variable
  local base_url = vim.env.ACCELO_BASE_URL
  if not base_url then
    print('Error: ACCELO_BASE_URL environment variable not set')
    return
  end

  -- Find tk pattern (support issues)
  local ticket_pattern = 'tk(%d+)'
  local start_pos, end_pos, ticket_id = string.find(line, ticket_pattern)

  if ticket_id then
    -- Check if cursor is on the tk pattern
    if col >= start_pos - 1 and col <= end_pos then
      local url = string.format('%s/?action=view_support_issue&id=%s', base_url, ticket_id)
      vim.fn.system(string.format('open "%s"', url))
      print(string.format('Opening support issue tk%s in browser', ticket_id))
      return
    end
  end

  -- Find task pattern (tasks) - # is optional
  local task_pattern = 'task #?(%d+)'
  start_pos, end_pos, ticket_id = string.find(line, task_pattern)

  if ticket_id then
    -- Check if cursor is on the task pattern
    if col >= start_pos - 1 and col <= end_pos then
      local url = string.format('%s/?action=view_task&id=%s', base_url, ticket_id)
      vim.fn.system(string.format('open "%s"', url))
      print(string.format('Opening task %s in browser', ticket_id))
      return
    end
  end

  print('No ticket or task pattern found under cursor')
end

vim.keymap.set('n', 'gA', open_ticket, { desc = 'Open [A]ccelo ticket under cursor' })
