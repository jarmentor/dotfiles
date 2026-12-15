-- One-shot requests to the local Ollama server. Nothing leaves this machine.
local M = { model = 'qwen3:14b' }

local URL = 'http://localhost:11434/api/chat'
local TIMEOUT_SECONDS = '90' -- the first call also loads the model

--- Ask for a reply in the shape of a JSON schema.
--- Calls on_done(reply) with the decoded table, or on_done(nil, error).
function M.ask(system, user, schema, on_done)
  local request = vim.json.encode {
    model = M.model,
    stream = false,
    think = false,
    format = schema,
    options = { temperature = 0, num_ctx = 8192, num_predict = 2048 },
    messages = { { role = 'system', content = system }, { role = 'user', content = user } },
  }
  vim.system({ 'curl', '-sS', '--max-time', TIMEOUT_SECONDS, '--data-binary', '@-', URL }, { stdin = request, text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        return on_done(nil, 'is Ollama running? ' .. vim.trim(result.stderr))
      end
      local ok, reply = pcall(function()
        local response = vim.json.decode(result.stdout)
        assert(not response.error, response.error)
        return vim.json.decode(response.message.content)
      end)
      if not ok then
        return on_done(nil, 'unusable reply: ' .. reply)
      end
      on_done(reply)
    end)
  end)
end

return M
