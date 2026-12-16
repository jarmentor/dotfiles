-- "Here's a snippet, go": a local model finishes the selected lines, or the current line.
-- The code itself is the prompt: an empty function, a TODO, or a comment saying what you want.
local M = {}

local ollama = require 'apiarist.ollama'
local CONTEXT_LINES = 80 -- sent from each side of the snippet
local MAX_LINES = 120

local PROMPT = [[You complete code in an editor. The user sends the code <before> and <after> a snippet, then the <snippet> itself.
Return only the finished snippet as "code". It replaces the snippet, so return all of it. Never repeat or finish code from <before> or <after>: it is already in the file.
Do exactly what its comments, TODOs, names and signatures ask, and fill in empty bodies. Keep every comment, and write the code below it.
Keep working code as it is. Match the style of the file. No explanations, no markdown.
In WordPress PHP: tabs, spaces inside parentheses, array() syntax, sanitize input, escape output late, check nonces and capabilities.
SQL: $wpdb->prepare( 'SELECT id FROM %i WHERE post_id = %d', $wpdb->prefix . 'name', $id ), with %i for table names. Newest first is DESC.]]

local SCHEMA = { type = 'object', properties = { code = { type = 'string' } }, required = { 'code' } }

local function notify(message, level)
  vim.notify('Fill: ' .. message, level or vim.log.levels.ERROR)
end

local function indent_of(lines)
  local shortest
  for _, line in ipairs(lines) do
    local indent = line:match '^(%s*)%S'
    if indent and (not shortest or #indent < #shortest) then
      shortest = indent
    end
  end
  return shortest or ''
end

--- The model's code as lines, moved to the indentation of the lines it replaces.
function M.tidy(code, original)
  code = code:gsub('^%s*```%w*\n', ''):gsub('\n```%s*$', ''):gsub('^%s*\n', ''):gsub('%s+$', '')
  local lines = vim.split(code, '\n', { plain = true })
  local from, to = #indent_of(lines), indent_of(original)
  return vim.tbl_map(function(line)
    return line:match '%S' and to .. line:sub(from + 1) or ''
  end, lines)
end

-- The lines that aren't blank, trimmed, and where each one is
local function compact(lines)
  local text, rows = {}, {}
  for row, line in ipairs(lines) do
    if line:match '%S' then
      table.insert(text, vim.trim(line))
      table.insert(rows, row)
    end
  end
  return text, rows
end

-- How many more brackets the lines open than close
local function depth(lines)
  local code = table.concat(lines, '\n')
  return select(2, code:gsub('[%(%[{]', '')) - select(2, code:gsub('[%)%]}]', ''))
end

--- Cut off any surrounding code the model repeated around the snippet. Only a run that
--- reaches the edge of the reply is cut: the same line further in is the model's own code.
function M.trim_context(lines, original, before, after)
  local known = {}
  for _, line in ipairs(original) do
    known[vim.trim(line)] = true
  end
  -- Short lines such as } repeat everywhere, so they can't prove a repeat on their own
  local function is_repeat(run, context)
    return vim.deep_equal(run, context) and vim.iter(run):any(function(line)
      return #line >= 5 and not known[line]
    end)
  end

  before, after = compact(before), compact(after)
  local text, rows = compact(lines)
  for n = math.min(#text, #before), 1, -1 do
    if is_repeat(vim.list_slice(text, 1, n), vim.list_slice(before, #before - n + 1)) then
      text, rows = vim.list_slice(text, n + 1), vim.list_slice(rows, n + 1)
      break
    end
  end
  for n = math.min(#text, #after), 1, -1 do
    local kept = vim.list_slice(text, 1, #text - n)
    -- If cutting would leave a bracket open, the run closes the model's own block
    if is_repeat(vim.list_slice(text, #text - n + 1), vim.list_slice(after, 1, n)) and depth(kept) <= depth(original) then
      text = kept
      break
    end
  end
  return #text > 0 and vim.list_slice(lines, rows[1], rows[#text]) or {}
end

function M.fill()
  local buf = vim.api.nvim_get_current_buf()
  local first, last = vim.fn.line 'v' - 1, vim.fn.line '.'
  if first >= last then
    first, last = last - 1, first + 1
  end
  local original = vim.api.nvim_buf_get_lines(buf, first, last, false)
  if not table.concat(original):match '%S' then
    return notify 'write a comment or some code first'
  end
  if #original > MAX_LINES then
    return notify('select ' .. MAX_LINES .. ' lines or fewer')
  end

  local before = vim.api.nvim_buf_get_lines(buf, math.max(first - CONTEXT_LINES, 0), first, false)
  local after = vim.api.nvim_buf_get_lines(buf, last, last + CONTEXT_LINES, false)
  local user = ('File type: %s\n\n<before>\n%s\n</before>\n\n<after>\n%s\n</after>\n\n<snippet>\n%s\n</snippet>'):format(
    vim.bo[buf].filetype,
    table.concat(before, '\n'),
    table.concat(after, '\n'),
    table.concat(original, '\n')
  )

  -- Follows the snippet if you keep editing above it while the model works
  local ns = vim.api.nvim_create_namespace 'apiarist.fill'
  local mark = vim.api.nvim_buf_set_extmark(buf, ns, first, 0, {})
  if vim.fn.mode():match '[vV\22]' then
    vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
  end
  notify('writing with ' .. ollama.model .. '...', vim.log.levels.INFO)

  ollama.ask(PROMPT, user, SCHEMA, function(reply, err)
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local row = vim.api.nvim_buf_get_extmark_by_id(buf, ns, mark, {})[1]
    vim.api.nvim_buf_del_extmark(buf, ns, mark)
    if err or type(reply.code) ~= 'string' or not reply.code:match '%S' then
      return notify(err or 'the model returned nothing')
    end
    if not vim.deep_equal(vim.api.nvim_buf_get_lines(buf, row, row + #original, false), original) then
      return notify 'the snippet changed while the model was working, so nothing was replaced'
    end
    local lines = M.tidy(reply.code, original)
    lines = M.trim_context(lines, original, before, after)
    if #lines == 0 then
      return notify 'the model only repeated the code around the snippet'
    end
    vim.api.nvim_buf_set_lines(buf, row, row + #original, false, lines)
    notify('done. Read it, or press u to undo', vim.log.levels.INFO)
  end)
end

return M
