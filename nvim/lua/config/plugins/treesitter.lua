return {
  'nvim-treesitter/nvim-treesitter',
  branch = 'main',
  lazy = false,
  build = ':TSUpdate',
  config = function()
    local ts = require 'nvim-treesitter'
    local group = vim.api.nvim_create_augroup('DotfilesTreesitter', { clear = true })

    vim.filetype.add { extension = { blood = 'blood' } }
    -- The installer reloads the parser registry before each install or update.
    local function register_blood()
      require('nvim-treesitter.parsers').blood = {
        install_info = {
          url = 'https://github.com/anomalyco/tree-sitter-blood',
          -- Keep in sync with queries/blood.
          revision = '53868306130cb4039580b2d12bf9d57684f93ab8',
        },
      }
    end
    register_blood()
    vim.api.nvim_create_autocmd('User', { group = group, pattern = 'TSUpdate', callback = register_blood })

    local pending = {}
    local function install(lang)
      if not pending[lang] then
        pending[lang] = ts.install { lang }
        pending[lang]:await(vim.schedule_wrap(function()
          pending[lang] = nil
        end))
      end
      return pending[lang]
    end

    local installed = ts.get_installed()
    for _, lang in ipairs { 'bash', 'blood', 'c', 'html', 'lua', 'markdown', 'vim', 'vimdoc' } do
      if not vim.list_contains(installed, lang) then
        install(lang)
      end
    end

    vim.api.nvim_create_autocmd('FileType', {
      group = group,
      callback = function(event)
        local buf = event.buf
        local lang = vim.treesitter.language.get_lang(event.match)
        if not lang or not require('nvim-treesitter.parsers')[lang] then
          return
        end

        local function attach()
          if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].filetype ~= event.match then
            return
          end
          if vim.treesitter.language.add(lang) and vim.treesitter.query.get(lang, 'highlights') then
            vim.treesitter.start(buf, lang)
            if lang == 'ruby' then
              vim.bo[buf].syntax = 'ruby'
            elseif vim.treesitter.query.get(lang, 'indents') then
              vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
            end
          end
        end

        if pending[lang] or not vim.list_contains(ts.get_installed(), lang) then
          install(lang):await(vim.schedule_wrap(attach))
        else
          attach()
        end
      end,
    })
  end,
}
