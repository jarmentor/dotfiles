-- Filetypes oxfmt doesn't cover, so trimming is all they get.
local trim_only = {
  'python',
  'text',
  'yaml',
  'css',
  'scss',
  'html',
  'vue',
  'svelte',
  'astro',
  'sh',
  'bash',
  'zsh',
}

local PROJECT_FORMATTERS = {
  oxfmt = { '.oxfmtrc.json', '.oxfmtrc.jsonc' },
  biome = { 'biome.json', 'biome.jsonc' },
  prettier = {
    '.prettierrc', '.prettierrc.json', '.prettierrc.json5', '.prettierrc.yaml', '.prettierrc.yml', '.prettierrc.toml',
    '.prettierrc.js', '.prettierrc.cjs', '.prettierrc.mjs', '.prettierrc.ts',
    'prettier.config.js', 'prettier.config.cjs', 'prettier.config.mjs', 'prettier.config.ts',
  },
}

local function has_prettier_key(dir)
  local ok, package = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(dir .. '/package.json'), '\n'))
  end)
  return ok and type(package) == 'table' and package.prettier ~= nil
end

-- The formatter the nearest project config asks for, else oxfmt, which ignores the others'
-- configs. If the project's formatter isn't installed, nothing runs: no LSP stand-in.
local function web_formatter(bufnr)
  for dir in vim.fs.parents(vim.api.nvim_buf_get_name(bufnr)) do
    for formatter, names in pairs(PROJECT_FORMATTERS) do
      for _, name in ipairs(names) do
        if vim.uv.fs_stat(dir .. '/' .. name) then
          return { formatter, lsp_format = 'never' }
        end
      end
    end
    if has_prettier_key(dir) then
      return { 'prettier', lsp_format = 'never' }
    end
  end
  return { 'oxfmt' }
end

return { -- Autoformat
  'stevearc/conform.nvim',
  event = { 'BufWritePre' },
  cmd = { 'ConformInfo' },
  keys = {
    {
      '<leader>f',
      function()
        -- Without a range conform formats the whole buffer, even from a selection
        local range = nil
        local mode = vim.fn.mode()
        if mode == 'v' or mode == 'V' or mode == '\22' then
          local a, b = vim.fn.getpos 'v', vim.fn.getpos '.'
          if a[2] > b[2] or (a[2] == b[2] and a[3] > b[3]) then
            a, b = b, a
          end
          range = { start = { a[2], a[3] - 1 }, ['end'] = { b[2], b[3] } }
        end
        require('conform').format { async = true, range = range }
      end,
      mode = { 'n', 'v' },
      desc = '[F]ormat buffer/selection',
    },
    {
      '<leader>tf',
      function()
        vim.g.disable_autoformat = not vim.g.disable_autoformat
        vim.notify('Format on save: ' .. (vim.g.disable_autoformat and 'OFF' or 'ON'))
      end,
      desc = '[T]oggle [F]ormat on save',
    },
  },
  opts = function()
    local formatters_by_ft = {
      lua = { 'stylua' },
      javascript = web_formatter,
      typescript = web_formatter,
      javascriptreact = web_formatter,
      typescriptreact = web_formatter,
      json = web_formatter,
      jsonc = web_formatter,
      markdown = web_formatter, -- keeps trailing double-space hard breaks
      tex = { 'latexindent' },
      bib = { 'bibtex-tidy' },
      php = { 'phpcbf' },
    }
    -- Trimming here keeps one BufWritePre writer; two left extmarks stale
    for _, ft in ipairs(trim_only) do
      formatters_by_ft[ft] = { 'trim_whitespace' }
    end

    return {
      notify_on_error = true,
      default_format_opts = { lsp_format = 'fallback' },
      format_on_save = function(bufnr)
        -- Buffer flag is set during focus-lost autosave, so legacy repos don't
        -- get surprise whole-file diffs
        if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
          return
        end
        local is_php = vim.bo[bufnr].filetype == 'php'
        -- No ruleset means a legacy repo: format those on demand with <leader>f
        if is_php and not require('apiarist.phpcs').ruleset(vim.api.nvim_buf_get_name(bufnr)) then
          return
        end
        -- Languages without a well standardized style
        local disable_filetypes = { c = true, cpp = true, markdown = true }
        return {
          timeout_ms = is_php and 5000 or 500, -- phpcbf needs 1-2s on big files
          lsp_format = disable_filetypes[vim.bo[bufnr].filetype] and 'never' or nil,
        }
      end,
      formatters_by_ft = formatters_by_ft,
      formatters = {
        phpcbf = {
          command = function(_, ctx)
            return require('apiarist.phpcs').bin('phpcbf', ctx.filename)
          end,
          args = function(_, ctx)
            return { require('apiarist.phpcs').standard_arg(ctx.filename), '$FILENAME' }
          end,
        },
      },
    }
  end,
}
