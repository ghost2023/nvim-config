return {
	{
		"stevearc/conform.nvim",
		event = "BufWritePre",
		cmd = "ConformInfo",
		init = function()
			vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"
		end,
		keys = {
			{
				"<leader>tf",
				function()
					vim.g.format_on_save = vim.g.format_on_save == false
					vim.notify("Format on save " .. (vim.g.format_on_save and "on" or "off"))
				end,
				desc = "Toggle format on save",
			},
		},
		config = function()
			-- first one available; without stop_after_first they all run, one after the other
			local ecma = { "oxfmt", "prettierd", "prettier", stop_after_first = true }
			local ecma_ft = { javascript = 1, typescript = 1, javascriptreact = 1, typescriptreact = 1 }

			require("conform").setup({
				formatters_by_ft = {
					lua = { "stylua" },
					python = { "isort", "black" },
					rust = { "rustfmt", lsp_format = "fallback" },
					javascript = ecma,
					typescript = ecma,
					javascriptreact = ecma,
					typescriptreact = ecma,
				},
				format_on_save = function(buf)
					if vim.g.format_on_save == false then
						return
					end
					return {
						timeout_ms = 1000,
						-- In a JS/TS project without a formatter, don't let the language server
						-- restyle the whole file: it buries a one-line fix in a noisy diff.
						lsp_format = ecma_ft[vim.bo[buf].filetype] and "never" or "fallback",
					}
				end,
			})
		end,
	},
}
