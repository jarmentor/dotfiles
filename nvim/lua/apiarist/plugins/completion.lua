return {
  {
    'saghen/blink.cmp',
    event = { 'InsertEnter', 'CmdlineEnter' },
    dependencies = { 'rafamadriz/friendly-snippets', 'L3MON4D3/LuaSnip', 'milanglacier/minuet-ai.nvim' },
    version = '1.*',
    opts = {
      keymap = {
        preset = 'default',
        ['<CR>'] = { 'accept', 'fallback' },
        ['<Tab>'] = { 'select_next', 'fallback' },
        ['<S-Tab>'] = { 'select_prev', 'fallback' },
        ['<C-n>'] = { 'select_next', 'fallback' },
        ['<C-p>'] = { 'select_prev', 'fallback' },
        ['<C-y>'] = { 'accept', 'fallback' },
        ['<C-e>'] = { 'cancel', 'fallback' },
        -- Ask the local model for a completion right now
        ['<A-y>'] = { function(cmp) cmp.show { providers = { 'minuet' } } end },
      },
      appearance = {
        nerd_font_variant = 'mono'
      },
      completion = {
        ghost_text = {
          enabled = true,
        },
      },
      -- LuaSnip holds both the markdown snippets and friendly-snippets (from_vscode)
      snippets = { preset = 'luasnip' },
      sources = {
        default = { 'lsp', 'path', 'snippets', 'buffer' }, -- minuet only on <A-y>
        providers = {
          minuet = {
            name = 'minuet',
            module = 'minuet.blink',
            async = true,
            timeout_ms = 3000, -- matches minuet request_timeout
            score_offset = 50,
          },
        },
        per_filetype = {
          markdown = { 'lsp', 'path', 'snippets', 'buffer' },
        },
      },
      cmdline = {
        keymap = {
          preset = 'default',
          ['<Tab>'] = { 'select_next', 'fallback' },
          ['<S-Tab>'] = { 'select_prev', 'fallback' },
          ['<C-n>'] = { 'select_next', 'fallback' },
          ['<C-p>'] = { 'select_prev', 'fallback' },
          ['<CR>'] = { 'accept', 'fallback' },
          ['<Right>'] = { 'accept', 'fallback' },
          ['<C-y>'] = { 'accept', 'fallback' },
          ['<C-e>'] = { 'cancel', 'fallback' },
        },
        completion = {
          menu = { auto_show = true },
          ghost_text = { enabled = true },
          list = { selection = { preselect = false, auto_insert = false } },
        },
      },
      signature = { 
        enabled = true,
        window = {
          border = 'rounded',
          winblend = 0,
          winhighlight = 'Normal:BlinkCmpSignatureHelp,FloatBorder:BlinkCmpSignatureHelpBorder'
        }
      }
    }
  }
}
