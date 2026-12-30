local function gh(repo) return 'https://github.com/' .. repo end

-- Build steps after a plugin is installed or updated. Registered before vim.pack.add() so that it also runs for
-- plugins installed from the lockfile on a fresh machine.
local hooks = {
    -- Block until done (like the old packer hook) so a headless bootstrap doesn't quit mid-download
    ['nvim-treesitter'] = function() require('nvim-treesitter').update():wait(300000) end,
    ['molten-nvim'] = function()
        -- :UpdateRemotePlugins is defined by a runtime plugin that hasn't loaded yet while init.lua runs
        if vim.v.vim_did_enter == 1 then return vim.cmd('UpdateRemotePlugins') end
        vim.api.nvim_create_autocmd('VimEnter', {once = true, command = 'UpdateRemotePlugins'})
    end
}
vim.api.nvim_create_autocmd('PackChanged', {
    callback = function(ev)
        local name, kind = ev.data.spec.name, ev.data.kind
        if not hooks[name] or (kind ~= 'install' and kind ~= 'update') then return end
        if not ev.data.active then vim.cmd.packadd(name) end
        hooks[name]()
    end
})

-- Dependencies are listed before the plugins that need them.
vim.pack.add({
    -- Shared dependencies
    gh('nvim-lua/plenary.nvim'),
    gh('nvim-tree/nvim-web-devicons'),
    gh('MunifTanjim/nui.nvim'),
    gh('nvim-neotest/nvim-nio'),
    gh('lewis6991/async.nvim'),

    -- Tools
    gh('tpope/vim-fugitive'),
    gh('nvim-telescope/telescope.nvim'),
    gh('NeogitOrg/neogit'),
    gh('lewis6991/gitsigns.nvim'),
    gh('nvim-telescope/telescope-live-grep-args.nvim'),
    gh('nvim-telescope/telescope-dap.nvim'),
    gh('jvgrootveld/telescope-zoxide'),
    gh('nvim-tree/nvim-tree.lua'),
    gh('godlygeek/tabular'),
    gh('mg979/vim-visual-multi'),
    gh('folke/flash.nvim'),
    gh('scrooloose/nerdcommenter'),
    gh('goolord/alpha-nvim'),
    gh('stevearc/aerial.nvim'),
    gh('nvim-neotest/neotest'),
    gh('nvim-neotest/neotest-python'),
    gh('fredrikaverpil/neotest-golang'),
    gh('nvim-neotest/neotest-jest'),
    gh('folke/zen-mode.nvim'),
    gh('ThePrimeagen/harpoon'),
    gh('duane9/nvim-rg'),
    gh('jackMort/ChatGPT.nvim'),
    gh('pwntester/octo.nvim'),
    gh('CopilotC-Nvim/CopilotChat.nvim'),
    gh('coder/claudecode.nvim'),
    gh('gbprod/substitute.nvim'),

    -- Utility
    gh('tpope/vim-sensible'),
    gh('tpope/vim-surround'),
    gh('chaoren/vim-wordmotion'),
    gh('DataWraith/auto_mkdir'),
    gh('mrjones2014/smart-splits.nvim'),
    gh('ConradIrwin/vim-bracketed-paste'),
    gh('lambdalisue/suda.vim'),
    {src = gh('nvim-treesitter/nvim-treesitter'), version = 'main'},
    {src = gh('nvim-treesitter/nvim-treesitter-textobjects'), version = 'main'},
    gh('nvim-treesitter/nvim-treesitter-context'),
    gh('xvzc/chezmoi.nvim'),
    {src = gh('mason-org/mason.nvim'), version = 'v1.x'},
    gh('WhoIsSethDaniel/mason-tool-installer.nvim'),
    gh('mfussenegger/nvim-lint'),
    gh('rshkarin/mason-nvim-lint'),
    gh('stevearc/conform.nvim'),
    gh('zapling/mason-conform.nvim'),
    gh('ThePrimeagen/refactoring.nvim'),
    gh('kosayoda/nvim-lightbulb'),
    gh('folke/snacks.nvim'),
    {src = gh('UN-9BOT/nvim-lspimport'), version = 'nvim11'},
    gh('knubie/vim-kitty-navigator'),
    gh('mikesmithgh/kitty-scrollback.nvim'),

    -- Completions
    gh('hrsh7th/nvim-cmp'),
    gh('hrsh7th/cmp-nvim-lsp'),
    gh('L3MON4D3/LuaSnip'),
    gh('hrsh7th/cmp-nvim-lsp-signature-help'),
    gh('saadparwaiz1/cmp_luasnip'),
    gh('rafamadriz/friendly-snippets'),

    -- Debugging
    gh('mfussenegger/nvim-dap'),
    gh('rcarriga/nvim-dap-ui'),
    gh('jay-babu/mason-nvim-dap.nvim'),
    gh('mfussenegger/nvim-dap-python'),
    gh('leoluz/nvim-dap-go'),
    gh('theHamsta/nvim-dap-virtual-text'),

    -- Notebooks
    gh('benlubas/molten-nvim'),
    gh('3rd/image.nvim'),
    gh('jmbuhr/otter.nvim'),
    gh('quarto-dev/quarto-nvim'),
    gh('GCBallesteros/jupytext.nvim'),

    -- Look and feel
    gh('oxfist/night-owl.nvim'),
    gh('nvim-lualine/lualine.nvim'),
    gh('rcarriga/nvim-notify'),

    -- Language support
    gh('statianzo/vim-jade'),
    gh('digitaltoad/vim-pug'),
    gh('qmx/vim-json'),
    gh('saltstack/salt-vim'),
    gh('lepture/vim-jinja'),
    gh('Keithbsmiley/tmux.vim'),
    gh('hynek/vim-python-pep8-indent'),
    gh('mustache/vim-mustache-handlebars'),
    gh('pangloss/vim-javascript'),
    gh('wavded/vim-stylus'),
    gh('udalov/kotlin-vim'),
    gh('jvirtanen/vim-hcl'),
    gh('hashivim/vim-terraform'),
    gh('NoahTheDuke/vim-just'),
    gh('euclidianAce/BetterLua.vim'),
    gh('kchmck/vim-coffee-script'),
    gh('qvalentin/helm-ls.nvim'),
    gh('fladson/vim-kitty')
}, {confirm = false})
