-- Checks that PHP is linted and formatted to the WordPress standard.
-- Run: nvim --headless -c 'luafile nvim/tests/php-wordpress.lua' -c 'qa!'

local BAD = { '<?php', 'function demo_save() {', "\techo $_POST['id'];", '\t$x=array(1,2);', '}' }
vim.fn.inputlist = function() return 0 end -- phpactor's setup questions would block the run
local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')

local function open(name)
  local file = dir .. '/' .. name
  vim.fn.writefile(BAD, file)
  vim.cmd('edit ' .. file)
  return file
end

local function check(label, ok)
  print((ok and 'ok   ' or 'FAIL ') .. label)
  if not ok then
    vim.cmd 'cquit'
  end
end

local file = open 'plain.php'
local function has_escape_error()
  return vim.iter(vim.diagnostic.get(0)):any(function(d)
    return d.code == 'WordPress.Security.EscapeOutput.OutputNotEscaped'
  end)
end
check('unescaped output is flagged', vim.wait(10000, has_escape_error))
check('missing docblocks are not', not vim.iter(vim.diagnostic.get(0)):any(function(d)
  return vim.startswith(tostring(d.code), 'Squiz.Commenting')
end))

-- phpcs:disable silences phpcs, so this also proves `php -l` is the one reporting
local php_errors = require('lint').get_namespace 'php'
vim.fn.writefile({ '<?php', '// phpcs:disable', 'return instanceof A;' }, dir .. '/broken.php')
vim.cmd('edit ' .. dir .. '/broken.php')
local function red_lines()
  return vim.iter(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })):filter(function(mark)
    return mark[4].line_hl_group == 'DiffDelete'
  end):map(function(mark) return mark[2] + 1 end):totable()
end
check('a syntax error turns its line red', vim.wait(10000, function() return vim.deep_equal(red_lines(), { 3 }) end))
vim.api.nvim_buf_set_lines(0, 2, 3, false, { 'return $a instanceof A;' })
require('lint').try_lint()
check('fixing it clears the red', vim.wait(10000, function()
  return #red_lines() == 0 and #vim.diagnostic.get(0, { namespace = php_errors }) == 0
end))
vim.cmd('edit! ' .. file)

vim.cmd 'write'
check('save leaves files without a ruleset alone', vim.deep_equal(vim.fn.readfile(file), BAD))

vim.fn.writefile({ '<?xml version="1.0"?>', '<ruleset name="t"><rule ref="WordPress"/></ruleset>' }, dir .. '/phpcs.xml')
file = open 'ruled.php'
vim.cmd 'write'
local saved = vim.fn.readfile(file)
check('save formats when there is a ruleset', vim.tbl_contains(saved, '\t$x = array( 1, 2 );'))
check('WordPress brace style survives', saved[2] == 'function demo_save() {')

-- A bare $name in php.snippets expands to nothing, so parse every expansion
local luasnip = require 'luasnip'
local count = 0
for _, snippet in ipairs(luasnip.get_snippets 'php') do
  if vim.startswith(snippet.trigger, 'wp') then
    count = count + 1
    vim.cmd 'enew!'
    vim.bo.filetype = 'php'
    local opener = snippet.trigger == 'wpnonce' and '<?php ?>' or '<?php'
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { opener, '' })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    luasnip.snip_expand(snippet)
    local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    vim.fn.system({ 'php', '-l' }, text)
    local lost_variable = text:find '[^$%w_]wpdb%->' or text:find '[^$%w_]_POST'
    check(snippet.trigger .. ' expands to valid PHP', vim.v.shell_error == 0 and not lost_variable)
  end
end
check('WordPress snippets are loaded', count > 0)
for _, construct in ipairs { 'isset', 'empty', 'unset', 'list' } do
  check(construct .. ' can be completed', vim.iter(luasnip.get_snippets 'php'):any(function(snippet)
    return snippet.trigger == construct
  end))
end

check('filled code takes the indentation of the snippet', vim.deep_equal(
  require('apiarist.fill').tidy('```php\nif ( $a ) {\n\tgo();\n\n}\n```', { '\t// go' }),
  { '\tif ( $a ) {', '\t\tgo();', '', '\t}' }
))
check('filled code drops repeated surroundings', vim.deep_equal(
  require('apiarist.fill').trim_context(
    { '<?php', '', '// go', 'go();', '', 'function next_one() {', '}' },
    { '// go' }, { '<?php', '' }, { '', 'function next_one() {', '}' }
  ),
  { '// go', 'go();' }
))

-- phpactor returns nothing once the word is itself a keyword, such as array
local function complete(id, word, labels)
  local items = vim.tbl_map(function(label) return { label = label, client_name = 'phpactor' } end, labels)
  local shown
  require('blink.cmp.config').sources.providers.lsp.override.get_completions(
    { get_completions = function(_, _, callback) callback { items = items } end },
    { id = id, get_keyword = function() return word end },
    function(response) shown = vim.tbl_map(function(item) return item.label end, response.items) end
  )
  return shown
end
require('lazy').load { plugins = { 'blink.cmp' } }
complete(1, 'arra', { 'array_map', 'is_array' })
check('array_map stays in the menu at array', vim.deep_equal(complete(1, 'array', {}), { 'array_map' }))
check('old functions do not leak into the next completion', vim.deep_equal(complete(2, 'array', {}), {}))

local GUARD = { '\tif ( ! $a ) {', '\t\treturn;', '\t}' }
check('filled code keeps its own lines that also appear nearby', vim.deep_equal(
  require('apiarist.fill').trim_context(
    { '$x = 1;', 'one();', '$x = 1;', 'return;', 'two();' }, { '// go' }, { '$x = 1;', 'zero();' }, { 'return;', '}' }
  ),
  { '$x = 1;', 'one();', '$x = 1;', 'return;', 'two();' }
))
check('filled code keeps a closing block that looks like the code below', vim.deep_equal(
  require('apiarist.fill').trim_context(GUARD, { '\t// bail' }, { 'function a( $a ) {' }, { '\treturn;', '}' }),
  GUARD
))

local ollama = require 'apiarist.ollama'
local ask = ollama.ask
ollama.ask = function(_, _, _, on_done)
  local guess = { type = 'string', description = 'the value' }
  on_done { summary = 'saves it */', params = { ['$id'] = guess, ['$rest'] = guess }, ['return'] = guess }
end
vim.cmd 'enew!'
vim.bo.filetype = 'php'
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
  '<?php', 'class A {', '\t#[Foo]', '\tfunction save( ?int $id, ...$rest ) {',
  '\t\tadd_action( "init", function () { return 1; } );', '\t\treturn new WP_Error( "no" );', '\t}', '}',
})
vim.api.nvim_win_set_cursor(0, { 5, 0 })
require('apiarist.docblock').document()
ollama.ask = ask
check('docblock uses the types in the code', vim.deep_equal(vim.api.nvim_buf_get_lines(0, 2, 11, false), {
  '\t/**', '\t * Saves it.', '\t *', '\t * @param int|null $id      The value.', '\t * @param string   ...$rest The value.',
  '\t *', '\t * @return string|WP_Error The value.', '\t */', '\t#[Foo]',
}))

file = open 'unsaved.php'
vim.api.nvim_buf_set_lines(0, 1, 2, false, { '// unsaved' })
vim.cmd 'BackupFile'
local backup = vim.fn.glob(file .. '.*.bak', false, true)[1]
check('BackupFile saves unsaved edits', vim.fn.readfile(backup)[2] == '// unsaved')
check('BackupFile leaves the buffer alone', vim.fn.getline(2) == '// unsaved' and vim.bo.modified)

local confirm = vim.fn.confirm
vim.fn.confirm = function() return 1 end
vim.cmd 'GitResetBuffer' -- an untracked file, so git fails
vim.fn.confirm = confirm
check('a failed GitResetBuffer keeps unsaved edits', vim.fn.getline(2) == '// unsaved')
vim.cmd 'enew!'

local function formatter_with(config, content)
  local project = dir .. '/uses-' .. config
  vim.fn.mkdir(project, 'p')
  vim.fn.writefile({ content }, project .. '/' .. config)
  vim.cmd.edit(project .. '/a.js')
  return require('conform').list_formatters_for_buffer(0)[1]
end
check('JS uses the formatter the project is set up for',
  formatter_with('.prettierrc', '{}') == 'prettier'
  and formatter_with('package.json', '{"prettier":{}}') == 'prettier'
  and formatter_with('biome.json', '{}') == 'biome'
  and formatter_with('other.json', '{}') == 'oxfmt')

vim.fn.delete(dir, 'rf')
