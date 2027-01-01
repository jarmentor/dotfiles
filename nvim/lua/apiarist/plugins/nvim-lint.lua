return {
  { -- Linting
    'mfussenegger/nvim-lint',
    event = { 'BufReadPre', 'BufNewFile' },
    config = function()
      local lint = require 'lint'

      -- nvim-lint calls these per run, with the linted buffer current
      local php = require 'apiarist.phpcs'
      local phpcs = lint.linters.phpcs
      phpcs.cmd = function()
        return php.bin('phpcs', vim.api.nvim_buf_get_name(0))
      end
      phpcs.args = {
        '-q',
        '--report=json',
        function()
          return php.standard_arg(vim.api.nvim_buf_get_name(0))
        end,
        function()
          return '--stdin-path=' .. vim.api.nvim_buf_get_name(0)
        end,
        '-',
      }
      -- A syntax error sets off a pile of bogus style errors. `php -l` reports the real one.
      local parse = phpcs.parser
      phpcs.parser = function(...)
        local diagnostics = parse(...)
        local has_syntax_error = vim.iter(diagnostics):any(function(d)
          return d.code == 'Generic.PHP.Syntax.PHPSyntax'
        end)
        return has_syntax_error and {} or diagnostics
      end

      -- Code that won't run gets a red line and its message, unlike style errors
      vim.diagnostic.config({
        signs = { linehl = { [vim.diagnostic.severity.ERROR] = 'DiffDelete' } },
        virtual_text = { severity = vim.diagnostic.severity.ERROR },
      }, lint.get_namespace 'php')

      -- Linter setup for specific filetypes
      lint.linters_by_ft = {
        markdown = { 'markdownlint' },
        json = { 'jsonlint' },
        php = { 'php', 'phpcs' },
      }

      -- Create autocommand to run linting on BufEnter, BufWritePost, InsertLeave
      local lint_augroup = vim.api.nvim_create_augroup('lint', { clear = true })

      -- Linting autocommand with condition
      vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufWritePost', 'InsertLeave' }, {
        group = lint_augroup,
        callback = function()
          if vim.o.buftype ~= '' then
            return
          end
          lint.try_lint()
        end,
      })

      -- Keymap for manual diagnostic hover
      vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Show line diagnostics ([E]rror float)' })
    end,
  },
}
