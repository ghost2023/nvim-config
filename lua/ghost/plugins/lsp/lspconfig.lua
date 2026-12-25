return {
	"neovim/nvim-lspconfig",
	event = { "BufReadPre", "BufNewFile" },
	dependencies = {
		{ "antosha417/nvim-lsp-file-operations", config = true },
	},
	config = function()
		local ensure_installed = {
			"html",
			"cssls",
			"tailwindcss",
			"lua_ls",
			"emmet_ls",
			"prismals",
			"jsonls",
			"yamlls",
			"eslint",
			-- TypeScript 7, used when neither the project nor $PATH has it (see `tsc` below)
			"tsgo",
		}
		if vim.fn.executable("go") == 1 then
			table.insert(ensure_installed, "gopls") -- Mason builds it with go
		end

		require("mason-lspconfig").setup({
			ensure_installed = ensure_installed,
			automatic_enable = {
				-- `tsc` below is the only TypeScript server; never start a second one,
				-- even on machines where Mason still has these installed
				exclude = { "ts_ls", "tsgo", "vtsls" },
			},
		})

		vim.lsp.config("emmet_ls", {
			filetypes = { "html", "css", "sass", "scss", "less" },
			showSuggestionsAsSnippets = false,
		})
		vim.lsp.config("qmlls", {
			cmd = { "/usr/lib/qt6/bin/qmlls", "-I", "/usr/lib/qt6/qml" },
		})

		-- TypeScript 7's built-in server. nvim-lspconfig picks the first binary that
		-- supports it: the project's own, then `tsc` on $PATH, then Mason's `tsgo`.
		vim.lsp.config("tsc", {
			capabilities = { experimental = { hoverVerbosityLevel = true } }, -- for ts-expand-hover
			settings = {
				["js/ts"] = {
					maximumHoverLength = 5000,
					implementationsCodeLens = { enabled = false }, -- "0 implementations" on every method
				},
				typescript = {
					-- The project ships its own oRPC declaration contract (.gen/api),
					-- so scanning package.json exports and auto-installing @types is
					-- pure background work.
					disableAutomaticTypeAcquisition = true,
					preferences = { includePackageJsonAutoImports = "off" },
				},
				javascript = {
					disableAutomaticTypeAcquisition = true,
					preferences = { includePackageJsonAutoImports = "off" },
				},
			},
		})
		vim.lsp.enable("tsc")

		if vim.fn.executable("oxlint") == 1 then
			vim.lsp.enable("oxlint")
		end

		require("ghost.reference-counts").setup()
		require("ghost.watch").setup()

		vim.diagnostic.config({
			virtual_text = true,
			update_in_insert = false,
			severity_sort = true, -- errors before warnings on the same line
			float = { border = "single", source = "if_many" },
		})
	end,
}
