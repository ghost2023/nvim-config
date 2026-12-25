return {
	{
		"dmmulroy/tsc.nvim",
		cmd = "TSC",
		config = function()
			require("tsc").setup()
		end,
	},
	{
		"dmmulroy/ts-error-translator.nvim",
		event = "LspAttach",
		opts = { servers = { "tsc", "tsgo", "ts_ls", "vtsls" } }, -- "tsc" is not in its default list
	},
	{
		"nemanjamalesija/ts-expand-hover.nvim",
		ft = { "typescript", "typescriptreact" },
		opts = {
			keymaps = {
				hover = "<leader>th",
			},
		},
	},
}
