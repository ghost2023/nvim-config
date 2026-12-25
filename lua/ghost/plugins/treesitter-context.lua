return {
	"nvim-treesitter/nvim-treesitter-context",
	event = "VeryLazy",
	config = function()
		require("treesitter-context").setup({
			max_lines = 4, -- enough to see class > method > block while deep in a long file
			multiline_threshold = 1,
		})
		vim.keymap.set("n", "[x", function()
			require("treesitter-context").go_to_context(vim.v.count1)
		end, { desc = "Jump up to the enclosing block" })
	end,
}
