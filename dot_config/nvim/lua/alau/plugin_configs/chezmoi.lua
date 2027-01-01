require("chezmoi").setup({})

vim.api.nvim_create_autocmd({"BufRead", "BufNewFile"}, {
    pattern = {os.getenv("HOME") .. "/repos/dotfiles/main/*"},
    callback = function() vim.schedule(require("chezmoi.commands.__edit").watch) end
})
