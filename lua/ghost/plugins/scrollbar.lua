return {
	"petertriho/nvim-scrollbar",
	event = "UIEnter",
	branch = "v1",
	config = function()
		-- Colours used to come from tokyonight; these are the same values without the plugin.
		require("scrollbar").setup({
			handle = { color = "#2f334d" },
			marks = {
				Search = { color = "#ff966c" },
				Error = { color = "#c53b53" },
				Warn = { color = "#ffc777" },
				Info = { color = "#0db9d7" },
				Hint = { color = "#4fd6be" },
				Misc = { color = "#fca7ea" },
			},
		})
		require("scrollbar.handlers.search").setup({
			override_lens = function() end,
		})
		require("scrollbar.handlers.gitsigns").setup()
	end,
}
