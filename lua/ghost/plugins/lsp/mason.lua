return {
	"williamboman/mason.nvim",
	cmd = { "Mason", "MasonInstall", "MasonUninstall", "MasonUpdate", "MasonLog" },
	dependencies = {
		"williamboman/mason-lspconfig.nvim",
	},
	config = function()
		require("mason").setup({
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		})

		-- Tools that are not language servers (those are listed in lspconfig.lua).
		-- Checked a little after startup so it never delays opening a file.
		vim.defer_fn(function()
			local registry = require("mason-registry")
			for _, name in ipairs({ "js-debug-adapter" }) do
				if not registry.is_installed(name) then
					registry.refresh(function()
						registry.get_package(name):install()
					end)
				end
			end
		end, 3000)
	end,
}
