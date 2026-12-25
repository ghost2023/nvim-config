local js_based_languages = {
	"typescript",
	"javascript",
	"typescriptreact",
	"javascriptreact",
	"vue",
}

local function dap(method)
	return function()
		require("dap")[method]()
	end
end

return {
	"mfussenegger/nvim-dap",
	cmd = { "DapNew", "DapContinue", "DapToggleBreakpoint" },
	dependencies = {
		"rcarriga/nvim-dap-ui",
		"nvim-neotest/nvim-nio",
		{ "theHamsta/nvim-dap-virtual-text", opts = {} },
	},
	-- Declared here (not inside config) so the keys work before the debugger has loaded.
	-- .vscode/launch.json is picked up automatically by continue.
	keys = {
		{ "<leader>dp", dap("toggle_breakpoint"), desc = "Toggle breakpoint" },
		{ "<leader>dc", dap("continue"), desc = "Start / continue" },
		{ "<leader>da", dap("continue"), desc = "Start / continue" },
		{ "<leader>do", dap("step_over"), desc = "Step over" },
		{ "<leader>di", dap("step_into"), desc = "Step into" },
		{ "<leader>dO", dap("step_out"), desc = "Step out" },
		{ "<leader>dq", dap("terminate"), desc = "Stop" },
		{
			"<leader>du",
			function()
				require("dapui").toggle()
			end,
			desc = "Toggle debugger panels",
		},
	},
	config = function()
		local dap, dapui = require("dap"), require("dapui")
		dapui.setup()

		dap.listeners.before.attach.dapui_config = function()
			dapui.open()
		end
		dap.listeners.before.launch.dapui_config = function()
			dapui.open()
		end
		dap.listeners.before.event_terminated.dapui_config = function()
			dapui.close()
		end
		dap.listeners.before.event_exited.dapui_config = function()
			dapui.close()
		end

		-- JS / TS: js-debug-adapter is installed by Mason (see lsp/mason.lua)
		for _, adapter in ipairs({ "pwa-node", "pwa-chrome" }) do
			dap.adapters[adapter] = {
				type = "server",
				host = "localhost",
				port = "${port}",
				executable = {
					command = vim.fn.stdpath("data") .. "/mason/bin/js-debug-adapter",
					args = { "${port}" },
				},
			}
		end
		-- launch.json files written for VS Code use the short names
		dap.adapters.node = dap.adapters["pwa-node"]
		dap.adapters.chrome = dap.adapters["pwa-chrome"]
		require("dap.ext.vscode").type_to_filetypes = {
			node = js_based_languages,
			chrome = js_based_languages,
			["pwa-node"] = js_based_languages,
			["pwa-chrome"] = js_based_languages,
		}

		for _, language in ipairs(js_based_languages) do
			dap.configurations[language] = {
				{
					type = "pwa-node",
					request = "launch",
					name = "Launch file",
					program = "${file}",
					cwd = "${workspaceFolder}",
					sourceMaps = true,
				},
				-- start the process with --inspect first
				{
					type = "pwa-node",
					request = "attach",
					name = "Attach",
					processId = require("dap.utils").pick_process,
					cwd = "${workspaceFolder}",
					sourceMaps = true,
				},
				{
					type = "pwa-chrome",
					request = "launch",
					name = "Launch & Debug Chrome",
					url = function()
						local co = coroutine.running()
						return coroutine.create(function()
							vim.ui.input({
								prompt = "Enter URL: ",
								default = "http://localhost:3000",
							}, function(url)
								if url and url ~= "" then
									coroutine.resume(co, url)
								end
							end)
						end)
					end,
					webRoot = "${workspaceFolder}",
					sourceMaps = true,
					userDataDir = false,
				},
			}
		end

		dap.adapters.delve = function(callback, config)
			if config.mode == "remote" and config.request == "attach" then
				callback({
					type = "server",
					host = config.host or "127.0.0.1",
					port = config.port or "38697",
				})
			else
				callback({
					type = "server",
					port = "${port}",
					executable = {
						command = "dlv",
						args = { "dap", "-l", "127.0.0.1:${port}", "--log", "--log-output=dap" },
						detached = vim.fn.has("win32") == 0,
					},
				})
			end
		end

		-- https://github.com/go-delve/delve/blob/master/Documentation/usage/dlv_dap.md
		dap.configurations.go = {
			{
				type = "delve",
				name = "Debug",
				request = "launch",
				program = "${file}",
			},
			{
				type = "delve",
				name = "Debug test", -- configuration for debugging test files
				request = "launch",
				mode = "test",
				program = "${file}",
			},
			-- works with go.mod packages and sub packages
			{
				type = "delve",
				name = "Debug test (go.mod)",
				request = "launch",
				mode = "test",
				program = "./${relativeFileDirname}",
			},
		}
	end,
}
