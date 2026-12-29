vim.api.nvim_create_user_command('TrimTrailingSpaces', function(opts)
  -- Use the range provided in opts.line1 and opts.line2
  -- opts.range is 0 (not nil) when no range was given
  if opts.range == 0 then
    vim.cmd '%s/\\s\\+$//e' -- Remove trailing spaces for the whole file
  else
    -- Remove trailing spaces for the specific range
    vim.cmd(string.format('%d,%d s/\\s\\+$//e', opts.line1, opts.line2))
  end
end, { range = true, desc = 'Remove trailing spaces (with optional range)' })

vim.api.nvim_create_user_command('BackupFile', function()
  -- Get the current file name
  local filename = vim.fn.expand '%'
  -- Get the current timestamp using strftime
  local timestamp = os.date '%Y%m%d%H%M%S'
  -- Create a backup filename
  local backup_filename = filename .. '.' .. timestamp .. '.bak'
  -- Writes the buffer, not the file on disk, so unsaved edits are in the backup
  vim.cmd.write { backup_filename, magic = { file = false }, mods = { keepalt = true, noautocmd = true } }
  -- Print a message to the user
  vim.api.nvim_out_write('Backup created at ' .. backup_filename .. '\n')
end, {})

vim.api.nvim_create_user_command('GitResetBuffer', function()
  -- Prompt the user for confirmation
  local confirm = vim.fn.confirm('Are you sure you want to reset the current buffer?', '&Yes\n&No', 2)

  -- If the user presses 'Yes', proceed with the reset
  if confirm == 1 then
    -- Perform the git reset and reload the file
    -- system(), not :!, which hands `| edit!` to the shell
    local output = vim.fn.system { 'git', 'checkout', '--', vim.fn.expand '%:p' }
    if vim.v.shell_error ~= 0 then
      vim.notify('Git reset failed: ' .. vim.trim(output), vim.log.levels.ERROR)
      return
    end
    vim.cmd 'edit!'
    vim.api.nvim_out_write 'Buffer has been reset to the latest commit.\n'
  else
    -- If the user presses 'No', just show a message and do nothing
    vim.api.nvim_out_write 'Git reset cancelled.\n'
  end
end, { desc = 'Git reset with confirmation' })

-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`
--
--

-- NOTE: JS/TS formatting handled by conform.nvim (see plugins/conform.lua)

-- Return to the last edit position, except in git buffers where the stale mark
-- lands you mid-message
vim.api.nvim_create_autocmd('BufReadPost', {
  callback = function(event)
    -- Matched, not vim.bo: this runs before filetypedetect
    local skip = { gitcommit = true, gitrebase = true, gitsendemail = true }
    if skip[vim.filetype.match { buf = event.buf } or ''] then
      return
    end
    local last_pos = vim.fn.line '\'"'
    if last_pos > 0 and last_pos <= vim.fn.line '$' then
      vim.cmd 'normal! g`"'
    end
  end,
})

-- Auto-resize splits when window is resized
vim.api.nvim_create_autocmd('VimResized', {
  callback = function()
    vim.cmd 'wincmd ='
  end,
})

-- Close certain filetypes with 'q'
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'help', 'startuptime', 'qf', 'lspinfo', 'man', 'checkhealth' },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.keymap.set('n', 'q', '<cmd>close<cr>', { buffer = event.buf, silent = true })
  end,
})

-- Don't carry a comment onto the next line with Enter, o or O
vim.api.nvim_create_autocmd('FileType', {
  callback = function(event)
    -- Scheduled: the built-in filetype plugins turn these back on after this runs
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(event.buf) then
        vim.bo[event.buf].formatoptions = vim.bo[event.buf].formatoptions:gsub('[ro]', '')
      end
    end)
  end,
})

-- Highlight on yanking (copying) text - enhanced
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('highlight-yank', { clear = true }),
  callback = function()
    vim.hl.hl_op { higroup = 'IncSearch', timeout = 300 }
  end,
})

-- Auto-create directories when saving a file
vim.api.nvim_create_autocmd('BufWritePre', {
  callback = function(event)
    if event.match:match '^%w%w+://' then
      return
    end
    local file = vim.uv.fs_realpath(event.match) or event.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ':p:h'), 'p')
  end,
})

-- Trailing whitespace on save lives in conform now (one BufWritePre writer).

-- Auto-save on focus lost (silent - no spam)
vim.api.nvim_create_autocmd('FocusLost', {
  pattern = '*',
  callback = function()
    -- Skip special buffer types
    local excluded_ft = { 'neo-tree', 'TelescopePrompt', 'lazy', 'mason', 'noice', 'snacks_dashboard', 'aerial' }
    if vim.tbl_contains(excluded_ft, vim.bo.filetype) then
      return
    end
    if vim.bo.modifiable and vim.bo.modified and vim.fn.expand '%' ~= '' and not vim.bo.readonly then
      -- Don't reformat the whole file just because focus was lost; explicit
      -- :w and <leader>f still format. Avoids surprise diffs in legacy repos.
      vim.b.disable_autoformat = true
      vim.cmd 'silent! write'
      vim.b.disable_autoformat = false
    end
  end,
})

-- Better word wrapping for markdown files
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'markdown', 'text' },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.breakindent = true
    vim.opt_local.linebreak = true
    vim.opt_local.textwidth = 0
    vim.opt_local.wrapmargin = 0
    vim.opt_local.spell = true
    vim.opt_local.spelllang = 'en_us'
    -- Scroll long wrapped lines a screen row at a time instead of jumping whole lines
    vim.opt_local.smoothscroll = true
    vim.opt_local.scrolloff = 8
    -- Hang wrapped list items under their text, not the bullet
    vim.opt_local.breakindentopt = 'list:-1'

    -- Auto-continue lists and checkboxes on Enter
    vim.keymap.set('i', '<CR>', function()
      -- This buffer-local map shadows blink's <CR>, so hand the key back
      local ok, blink = pcall(require, 'blink.cmp')
      if ok and blink.is_menu_visible() then
        blink.accept()
        return
      end

      local line = vim.api.nvim_get_current_line()
      local indent = line:match('^(%s*)')

      -- Empty list item → remove marker and stay (exit list mode)
      if line:match('^%s*[-*+]%s*$')
        or line:match('^%s*%d+[.)]%s*$')
        or line:match('^%s*- %[.%]%s*$') then
        vim.api.nvim_set_current_line('')
        return
      end

      -- Determine continuation prefix
      local prefix
      if line:match('^%s*- %[.%]') then
        prefix = indent .. '- [ ] '
      else
        local bullet = line:match('^%s*([-*+]) ')
        if bullet then
          prefix = indent .. bullet .. ' '
        else
          local leading, num, sep = line:match('^(%s*)(%d+)([.)])')
          if num then
            prefix = leading .. (tonumber(num) + 1) .. sep .. ' '
          end
        end
      end

      if prefix then
        local row = vim.api.nvim_win_get_cursor(0)[1]
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local before = line:sub(1, col)
        local after = line:sub(col + 1)
        vim.api.nvim_set_current_line(before)
        vim.api.nvim_buf_set_lines(0, row, row, false, { prefix .. after })
        vim.api.nvim_win_set_cursor(0, { row + 1, #prefix })
      else
        local cr = vim.api.nvim_replace_termcodes('<CR>', true, false, true)
        vim.api.nvim_feedkeys(cr, 'n', false)
      end
    end, { buffer = true })
  end,
})

-- Auto-reload files when they change externally
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold', 'CursorHoldI' }, {
  pattern = '*',
  callback = function()
    if vim.fn.mode() ~= 'c' then
      vim.cmd 'checktime'
    end
  end,
})
