return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
		ft = "markdown",
		dependencies = { "nvim-treesitter/nvim-treesitter", "echasnovski/mini.icons" },
		---@module 'render-markdown'
		---@type render.md.UserConfig
		opts = {},
		keys = {
			{ "<leader>mr", "<cmd>RenderMarkdown toggle<CR>", desc = "Toggle rendered markdown" },
		},
	},
	{
		-- Only the image module: mermaid blocks and images drawn inside the buffer.
		-- Needs Ghostty or Kitty (also works through herdr, tmux and SSH).
		-- `mmdc` comes from mermaid-cli if installed, otherwise from bin/mmdc.
		"folke/snacks.nvim",
		lazy = false,
		priority = 900,
		opts = {
			image = {
				doc = {
					max_width = 120,
					max_height = 30,
					-- Like Obsidian: show the diagram, and its source only while the cursor is on it.
					conceal = function(lang, type)
						return type == "math" or type == "chart"
					end,
				},
			},
		},
		keys = {
			{
				"<leader>mz",
				function()
					require("ghost.diagram").zoom()
				end,
				ft = "markdown",
				desc = "Open the diagram full size",
			},
			{
				"<leader>mi",
				function()
					require("ghost.diagram").toggle()
				end,
				ft = "markdown",
				desc = "Toggle inline diagrams and images",
			},
		},
	},
}
