-- Writes a WordPress-style docblock above a PHP function using a local Ollama model.
-- Names, declared types and returned classes come from treesitter; the model only fills
-- in the prose and any undeclared types, so it can't invent a parameter or touch the code.
local M = {}

local ollama = require 'apiarist.ollama'

local PROMPT = [[You write PHPDoc for WordPress PHP, following the WordPress documentation standards.
Describe only what the code shows. Do not guess at behaviour you cannot see.
summary: one sentence under 100 characters, starting with a third-person verb ("Saves", "Registers", "Gets").
descriptions: a short noun phrase ("Post ID.", "Event details."), not a repeat of the name.
types: PHPDoc types such as int, string, bool, array, WP_Post, WP_Error or int|false. No "mixed" unless unavoidable.
return type: "void" if the function never returns a value. List every type it can return.]]

local FUNCTION_NODES = { function_definition = true, method_declaration = true }
local PARAMETER_NODES = { simple_parameter = true, variadic_parameter = true, property_promotion_parameter = true }

local function field_text(node, name, buf)
  local child = node:field(name)[1]
  return child and vim.treesitter.get_node_text(child, buf)
end

-- ?int in code is int|null in PHPDoc
local function doc_type(type)
  return type and (type:gsub('^%?(.*)$', '%1|null'))
end

--- The function the range starts in, else the first one that starts inside it.
local function find_function(buf, first, last)
  local enclosing, inside
  local function visit(node)
    for child in node:iter_children() do
      local start_row, _, end_row = child:range()
      if start_row <= last and end_row >= first then
        if FUNCTION_NODES[child:type()] then
          if start_row <= first then
            enclosing = child
          else
            inside = inside or child
          end
        end
        visit(child)
      end
    end
  end
  visit(vim.treesitter.get_parser(buf, 'php'):parse(true)[1]:root())
  return enclosing or inside
end

local function parameters(node, buf)
  local params = {}
  for child in node:field('parameters')[1]:iter_children() do
    if PARAMETER_NODES[child:type()] then
      table.insert(params, {
        name = field_text(child, 'name', buf):match '%$[%w_\128-\255]+',
        type = doc_type(field_text(child, 'type', buf)),
        variadic = child:type() == 'variadic_parameter',
      })
    end
  end
  return params
end

-- What the function itself returns, ignoring closures inside it: whether it returns
-- a value at all, and the classes of any `return new X`.
local function returned(node, buf)
  local has_value, classes = false, {}
  local function visit(parent)
    for child in parent:iter_children() do
      local type = child:type()
      if type == 'return_statement' then
        local value = child:named_child(0)
        has_value = has_value or value ~= nil
        if value and value:type() == 'object_creation_expression' then
          local class = value:named_child(0)
          if class:type() == 'name' or class:type() == 'qualified_name' then
            classes[vim.treesitter.get_node_text(class, buf)] = true
          end
        end
      elseif type == 'yield_expression' then
        has_value = true
      end
      if not FUNCTION_NODES[type] and type ~= 'anonymous_function' and type ~= 'arrow_function' and type ~= 'anonymous_function_creation_expression' then
        visit(child)
      end
    end
  end
  local body = node:field('body')[1]
  if body then
    visit(body)
  end
  return { has_value = has_value, has_body = body ~= nil, classes = vim.tbl_keys(classes) }
end

-- Model text becomes one tidy comment line that can't close the comment early
local function sentence(text)
  text = vim.trim(text:gsub('%*/', ''):gsub('%s+', ' ')):gsub('%.*$', '')
  return text:sub(1, 1):upper() .. text:sub(2) .. '.'
end

local function type_text(type)
  return (type:gsub('%*/', ''):gsub('%s+', ''))
end

--- Build the docblock lines. `answer` is the model's decoded JSON.
function M.build(params, return_type, returns_in_code, answer)
  local lines = { '/**', ' * ' .. sentence(answer.summary) }
  local type_width, name_width = 0, 0
  for _, param in ipairs(params) do
    param.doc_type = param.type or type_text(answer.params[param.name].type)
    param.doc_name = (param.variadic and '...' or '') .. param.name
    type_width = math.max(type_width, #param.doc_type)
    name_width = math.max(name_width, #param.doc_name)
  end

  if #params > 0 then
    table.insert(lines, ' *')
  end
  for _, param in ipairs(params) do
    local format = ' * @param %-' .. type_width .. 's %-' .. name_width .. 's %s'
    table.insert(lines, format:format(param.doc_type, param.doc_name, sentence(answer.params[param.name].description)))
  end

  local returns = return_type
  if not returns then
    returns = type_text(answer['return'].type)
    if returns_in_code.has_body and not returns_in_code.has_value then
      returns = 'void'
    end
    for _, class in ipairs(returns_in_code.classes) do
      if not vim.tbl_contains(vim.split(returns, '|', { plain = true }), class) then
        returns = returns .. '|' .. class
      end
    end
  end
  if returns ~= 'void' then
    vim.list_extend(lines, { ' *', (' * @return %s %s'):format(returns, sentence(answer['return'].description)) })
  end
  table.insert(lines, ' */')
  return lines
end

-- Ollama holds the model to this shape, with exactly the real parameter names
local function response_schema(params)
  local typed = {
    type = 'object',
    properties = { type = { type = 'string' }, description = { type = 'string' } },
    required = { 'type', 'description' },
  }
  local properties, names = vim.empty_dict(), {}
  for _, param in ipairs(params) do
    properties[param.name] = typed
    table.insert(names, param.name)
  end
  return {
    type = 'object',
    properties = {
      summary = { type = 'string' },
      params = { type = 'object', properties = properties, required = names },
      ['return'] = typed,
    },
    required = { 'summary', 'params', 'return' },
  }
end

local function fail(message)
  vim.notify('Docblock: ' .. message, vim.log.levels.ERROR)
end

--- Document the PHP function under the cursor or in the visual selection.
function M.document()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= 'php' then
    return fail 'only works in PHP files'
  end

  local first, last = vim.fn.line 'v' - 1, vim.fn.line '.' - 1
  local node = find_function(buf, math.min(first, last), math.max(first, last))
  if not node then
    return fail 'no named function here'
  end
  local above = vim.api.nvim_buf_get_lines(buf, math.max(node:start() - 1, 0), node:start(), false)[1] or ''
  if above:match '%*/%s*$' then
    return fail 'this function already has one'
  end

  local params = parameters(node, buf)
  local return_type = doc_type(field_text(node, 'return_type', buf))
  local returns_in_code = returned(node, buf)
  local row = node:start()
  -- Tracks the function if you keep editing while the model works
  local ns = vim.api.nvim_create_namespace 'apiarist.docblock'
  local mark = vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {})

  vim.notify('Writing docblock with ' .. ollama.model .. '...')
  ollama.ask(PROMPT, vim.treesitter.get_node_text(node, buf), response_schema(params), function(answer, err)
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local target = vim.api.nvim_buf_get_extmark_by_id(buf, ns, mark, {})[1]
    vim.api.nvim_buf_del_extmark(buf, ns, mark)
    if err then
      return fail(err)
    end
    local ok, lines = pcall(M.build, params, return_type, returns_in_code, answer)
    if not ok then
      return fail('unusable reply: ' .. lines)
    end

    local indent = vim.api.nvim_buf_get_lines(buf, target, target + 1, false)[1]:match '^%s*'
    vim.api.nvim_buf_set_lines(buf, target, target, false, vim.tbl_map(function(line)
      return indent .. line
    end, lines))
  end)
end

return M
