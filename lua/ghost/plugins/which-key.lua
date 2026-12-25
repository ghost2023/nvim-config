return {
	"folke/which-key.nvim",
	event = "VeryLazy",
	init = function()
		vim.o.timeout = true
		vim.o.timeoutlen = 500
	end,
	opts = {
		spec = {
			{ "<leader>a", group = "agent / notes", mode = { "n", "x" } },
			{ "<leader>c", group = "code" },
			{ "<leader>d", group = "diagnostics / debug" },
			{ "<leader>f", group = "find", mode = { "n", "x" } },
			{ "<leader>g", group = "git / review", mode = { "n", "x" } },
			{ "<leader>l", group = "lsp" },
			{ "<leader>m", group = "markdown" },
			{ "<leader>o", group = "outline / imports" },
			{ "<leader>s", group = "symbols" },
			{ "<leader>t", group = "tabs / toggles" },
			{ "<leader>w", group = "windows" },
		},
	},
}
