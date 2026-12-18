return {
  {
    'joegoggin/codex-complete.nvim',
    config = function()
      local codex = require 'codex_complete'
      -- The plugin checks length after generation, so request short output too.
      local prompt = require 'codex_complete.prompt'
      prompt.developer_instructions = prompt.developer_instructions
        .. ' For inline completion, finish only the current word or a short phrase on this line. Never add a newline.'
      codex.setup {
        debounce_ms = 100,
        loading_indicator = false,
        context = {
          before_lines = 8,
          after_lines = 2,
          related = { enabled = false },
        },
        suggestion = { max_lines = 1, max_bytes = 64 },
        codex = { model = 'gpt-6-luna', effort = 'low' },
        keymaps = {
          accept = false,
          trigger = false,
          comment_trigger = false,
          comment_accept = false,
          toggle = false,
          select_model = false,
          select_effort = false,
        },
      }

      -- Start the app server while typing the first line.
      vim.api.nvim_create_autocmd('InsertEnter', {
        once = true,
        callback = function()
          codex.list_models(function() end)
        end,
      })

      vim.keymap.set('i', '<M-CR>', function()
        if not codex.accept() then
          vim.api.nvim_feedkeys(vim.keycode '<CR>', 'ni', false)
        end
      end, { silent = true, desc = 'Accept Codex suggestion' })
    end,
  },
}
