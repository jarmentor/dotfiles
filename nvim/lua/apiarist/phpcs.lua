-- Picks phpcs/phpcbf and the ruleset for a PHP file, shared by nvim-lint and conform.
local M = {}

-- Mason's phpcs shadows this on $PATH but ships without the WordPress standard
local COMPOSER_BIN = vim.fn.expand '~/.composer/vendor/bin/'
local DEFAULT_STANDARD = vim.fn.stdpath 'config' .. '/phpcs-wordpress.xml'
-- Same names, in the same order, as phpcs itself looks for
local RULESET_NAMES = { '.phpcs.xml', 'phpcs.xml', '.phpcs.xml.dist', 'phpcs.xml.dist' }

--- Nearest project ruleset above the file, or nil.
function M.ruleset(filename)
  return vim.fs.find(RULESET_NAMES, { upward = true, path = vim.fs.dirname(filename) })[1]
end

--- The project's own binary when it has a ruleset, else Composer's global one.
function M.bin(name, filename)
  if M.ruleset(filename) then
    for dir in vim.fs.parents(filename) do
      local candidate = dir .. '/vendor/bin/' .. name
      if vim.fn.executable(candidate) == 1 then
        return candidate
      end
    end
  end
  return COMPOSER_BIN .. name
end

-- Passed explicitly: phpcs only searches from its cwd, not from the file
function M.standard_arg(filename)
  return '--standard=' .. (M.ruleset(filename) or DEFAULT_STANDARD)
end

return M
