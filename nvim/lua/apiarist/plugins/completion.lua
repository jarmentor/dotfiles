-- Tab expands a selected Emmet abbreviation such as ul*3 or div.card. Plain words such as
-- ul still move down the list, since they're often the start of something else.
local function expand_emmet(cmp)
  local item = cmp.get_selected_item()
  if item and item.client_name == 'emmet_language_server' and item.label:find '[.#>+*%[{]' then
    return cmp.accept()
  end
end

-- phpactor returns nothing once the word is itself a PHP keyword, so array_map vanished
-- at "array". Keep what it offered a keystroke earlier.
-- shortcut: needs that earlier reply, so a word typed faster than phpactor answers still goes blank
local last_php = {}
local function keep_php_functions(lsp, context, callback)
  return lsp:get_completions(context, function(response)
    local items = vim.tbl_filter(function(item) return item.client_name == 'phpactor' end, response.items)
    if #items > 0 then
      last_php = { id = context.id, items = items }
    elseif last_php.id == context.id then
      local word = context:get_keyword()
      vim.list_extend(response.items, vim.tbl_filter(function(item)
        return vim.startswith(item.label, word)
      end, last_php.items))
    end
    callback(response)
  end)
end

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
        ['<Tab>'] = { expand_emmet, 'select_next', 'fallback' },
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
        -- Docs for the selected item, beside the menu. <C-b>/<C-f> scroll, <C-space> toggles
        documentation = { auto_show = true, auto_show_delay_ms = 200 },
      },
      -- LuaSnip holds both the markdown snippets and friendly-snippets (from_vscode)
      snippets = { preset = 'luasnip' },
      sources = {
        default = { 'lsp', 'path', 'snippets', 'buffer' }, -- minuet only on <A-y>
        providers = {
          lsp = { override = { get_completions = keep_php_functions } },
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
