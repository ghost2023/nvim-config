return {
	{
		"ibhagwan/fzf-lua",
		cmd = "FzfLua",
		init = function()
			---@diagnostic disable-next-line: duplicate-set-field
			vim.ui.select = function(...)
				require("lazy").load({ plugins = { "fzf-lua" } })
				require("fzf-lua").register_ui_select()
				return vim.ui.select(...)
			end
		end,
		config = function()
			local fzf = require("fzf-lua")
			local with_line = require("ghost.line-query").enrich
			fzf.setup({
				fzf_opts = { ["--cycle"] = true },
				winopts = {
					width = 0.90,
					on_create = function(win)
						vim.keymap.set("t", "jk", "<ESC>", {
							buffer = win.bufnr,
						})
					end,
				},
				file_ignore_patterns = {
					"%.png",
					"%.webp",
					"%.jpg",
					"%.jpeg",
					"%.ttf",
					"%.otf",
					"%.otf",
					"%.svg",
					"%.zip",
					"yarn.lock",
					"pnpm-lock.yaml",
					"lazy-lock.json",
					"pubspec.lock",
					"package-lock.json",
					"tsconfig.tsbuildinfo",
				},
				grep = {},
				oldfiles = { enrich = with_line },
				buffers = { enrich = with_line },
				git = { files = { enrich = with_line }, status = { enrich = with_line } },
				files = {
					enrich = with_line,
					prompt = " ",
					cwd_prompt = false,
					previewer = "",
					winopts = {
						width = 0.70,
						height = 0.80,
					},
				},
				commands = {
					sort_lastused = true,
					actions = {
						["enter"] = require("fzf-lua.actions").command,
					},
				},
				command_history = {
					sort_lastused = true,
					actions = {
						["enter"] = require("fzf-lua.actions").command,
					},
				},
			})
		end,
	},
}
