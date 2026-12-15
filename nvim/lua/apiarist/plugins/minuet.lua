-- Local AI completion through Ollama (fill-in-the-middle). Shows up as a blink.cmp source.
return {
  'milanglacier/minuet-ai.nvim',
  dependencies = { 'nvim-lua/plenary.nvim' },
  config = function()
    require('minuet').setup {
      provider = 'openai_fim_compatible',
      n_completions = 1,
      context_window = 1024,
      request_timeout = 3,
      provider_options = {
        openai_fim_compatible = {
          api_key = 'TERM', -- Ollama ignores the key, but minuet needs a set env var name
          name = 'Ollama',
          end_point = 'http://localhost:11434/v1/completions',
          model = 'qwen2.5-coder:1.5b',
          optional = { max_tokens = 64, top_p = 0.9 },
        },
      },
    }
  end,
}
