local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", -- latest stable release
		lazypath,
	})
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({ { import = "ghost.plugins" }, { import = "ghost.plugins.lsp" } }, {
	install = {
		colorscheme = { "material-deep-ocean" },
	},

	rocks = { enabled = false }, -- no plugin here needs luarocks
	change_detection = {
		notify = false,
	},
	performance = {
		rtp = {
			disabled_plugins = { "gzip", "tarPlugin", "zipPlugin", "tohtml", "tutor", "netrwPlugin" },
		},
	},
})
