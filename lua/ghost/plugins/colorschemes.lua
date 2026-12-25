return {
	"marko-cerovac/material.nvim",
	lazy = false,
	priority = 1000,
	config = function()
		require("material").setup({
			custom_highlights = {
				-- Reference counts are always on screen, so as quiet as a comment
				LspCodeLens = { link = "Comment" },
				LspCodeLensSeparator = { link = "Comment" },
			},
		})
		vim.cmd("colorscheme material-deep-ocean")
	end,
}
