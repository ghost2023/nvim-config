return {
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
		lazy = false, -- `main` does not support lazy-loading
		build = ":TSUpdate",
		dependencies = { "windwp/nvim-ts-autotag" },
		config = function()
			require("nvim-ts-autotag").setup({
				opts = { enable_close_on_slash = true },
			})

			local ts = require("nvim-treesitter")

			local max_size = 1.5 * 1024 * 1024 -- generated bundles and dumps freeze the UI

			local function attach(buf, lang)
				local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(buf))
				if stat and stat.size > max_size then
					return true
				end
				if not pcall(vim.treesitter.start, buf, lang) then
					return false
				end
				vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
				return true
			end

			-- `main` dropped the highlight/indent/auto_install modules, so wire them here.
			-- Each language is installed at most once per session: two installs of the same
			-- parser at the same time delete each other's files. That can still happen when
			-- Neovim is quit and reopened mid-install, so a failure is retried once.
			local waiting = {} ---@type table<string, integer[]> language -> buffers to attach when ready
			local parser_dir = vim.fn.stdpath("data") .. "/site/parser/"
			local function install(langs, is_retry)
				langs = vim.tbl_filter(function(lang)
					return waiting[lang] == nil and not vim.uv.fs_stat(parser_dir .. lang .. ".so")
				end, langs)
				if #langs == 0 then
					return
				end
				for _, lang in ipairs(langs) do
					waiting[lang] = {}
				end
				ts.install(langs):await(vim.schedule_wrap(function()
					local failed = {}
					for _, lang in ipairs(langs) do
						if not vim.uv.fs_stat(parser_dir .. lang .. ".so") then
							table.insert(failed, lang)
						end
						for _, buf in ipairs(waiting[lang]) do
							if vim.api.nvim_buf_is_valid(buf) then
								attach(buf, lang)
							end
						end
					end
					if #failed > 0 and not is_retry then
						vim.defer_fn(function()
							local bufs = {}
							for _, lang in ipairs(failed) do
								bufs[lang], waiting[lang] = waiting[lang], nil
							end
							install(failed, true)
							for lang, list in pairs(bufs) do
								if waiting[lang] then
									vim.list_extend(waiting[lang], list)
								else -- another session finished it meanwhile
									vim.tbl_map(function(buf)
										return vim.api.nvim_buf_is_valid(buf) and attach(buf, lang)
									end, list)
								end
							end
						end, 5000)
					end
				end))
			end

			-- Up front, so a fresh machine is ready after the first start.
			install({
				"bash", "css", "diff", "dockerfile", "git_config", "git_rebase", "gitcommit", "html",
				"javascript", "jsdoc", "json", "kotlin", "lua", "luadoc", "markdown", "markdown_inline",
				"mermaid", "prisma", "regex", "sql", "toml", "tsx", "typescript", "vim", "vimdoc", "yaml",
			})

			-- Anything else, the first time a file of that kind is opened.
			local available = ts.get_available()
			vim.api.nvim_create_autocmd("FileType", {
				callback = function(ev)
					local lang = vim.treesitter.language.get_lang(ev.match)
					if not lang or attach(ev.buf, lang) or not vim.tbl_contains(available, lang) then
						return
					end
					install({ lang })
					if waiting[lang] then
						table.insert(waiting[lang], ev.buf)
					end
				end,
			})

			-- Replaces the old `incremental_selection` module with Nvim 0.12's built-in
			-- node selection. Calls the function directly because the `an` textobject
			-- in treesitter-text-objs.lua shadows the built-in `v_an` mapping.
			-- ponytail: vim.treesitter._select is private; swap to `an`/`in` if it moves.
			local function select_node(dir)
				return function()
					if vim.treesitter.get_parser(nil, nil, { error = false }) then
						local sel = require("vim.treesitter._select")
						local fn = dir > 0 and sel.select_parent or sel.select_child
						fn(vim.v.count1)
					else
						vim.lsp.buf.selection_range(dir * vim.v.count1)
					end
				end
			end

			vim.keymap.set("n", "<C-space>", "v<C-space>", { remap = true, desc = "Select node" })
			vim.keymap.set("x", "<C-space>", select_node(1), { desc = "Expand to parent node" })
			vim.keymap.set("x", "<BS>", select_node(-1), { desc = "Shrink to child node" })
		end,
	},
}
