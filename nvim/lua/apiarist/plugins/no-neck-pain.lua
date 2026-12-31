return {
  'shortcuts/no-neck-pain.nvim',
  version = '*',
  config = function()
    require('no-neck-pain').setup({
      width = 120,
      debug = false, -- set to true if you want to see what's happening
      autocmds = {
        enableOnVimEnter = false,
        enableOnTabEnter = false,
        reloadOnColorSchemeChange = true,
        skipEnteringNoNeckPainBuffer = true,
      },
      mappings = {
        enabled = true,
        toggle = '<Leader>nn',
        toggleLeft = '<Leader>nnl',
        toggleRight = '<Leader>nnr',
        widthUp = '<Leader>nn=',
        widthDown = '<Leader>nn-',
      },
      integrations = {
        snacks = {
          enabled = true,
        },
        aerial = {
          position = 'right',
          reopen = true,
        },
      },
    })

    -- Auto-enable for markdown files
    vim.api.nvim_create_autocmd('FileType', {
      pattern = 'markdown',
      callback = function()
        local aerial_ok, aerial = pcall(require, 'aerial')
        if aerial_ok and aerial.is_open() then
          return
        end
        require('no-neck-pain').enable()
      end,
    })

    -- Centre only above this many columns. tmux's main-vertical layout (prefix M-4)
    -- leaves nvim 149 on a 230-column terminal, which should stay uncentred.
    local auto_center_min_columns = 160
    vim.api.nvim_create_autocmd('VimResized', {
      callback = function()
        local width = vim.o.columns
        local nnp = require('no-neck-pain')
        
        -- Add safety check for valid windows
        local current_win = vim.api.nvim_get_current_win()
        if not vim.api.nvim_win_is_valid(current_win) then
          return
        end
        
        -- Check if we're in a special window that should be ignored
        local buf = vim.api.nvim_win_get_buf(current_win)
        local filetype = vim.bo[buf].filetype
        local buftype = vim.bo[buf].buftype
        
        -- Skip if aerial is open anywhere (let the integration handle it)
        local aerial_ok, aerial = pcall(require, 'aerial')
        if aerial_ok and aerial.is_open() then
          return
        end

        -- Skip if we're in aerial, snacks, or other special windows
        if filetype == 'aerial' or
           filetype == 'snacks_dashboard' or 
           filetype == 'snacks_notif' or
           filetype == 'snacks_terminal' or
           filetype == 'snacks_lazygit' or
           buftype == 'nofile' or
           buftype == 'terminal' then
          return
        end
        
        -- Check if plugin is properly initialized before calling enable/disable
        if width > auto_center_min_columns then
          if not nnp.state or not nnp.state.enabled then
            vim.schedule(function()
              nnp.enable()
            end)
          end
        else
          if nnp.state and nnp.state.enabled then
            vim.schedule(function()
              nnp.disable()
            end)
          end
        end
      end,
    })
  end,
}