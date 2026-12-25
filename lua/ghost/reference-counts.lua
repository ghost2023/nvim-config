-- "3 references" at the end of the line, like inline diagnostics.
--
-- Neovim itself can only draw these (code lenses) on an extra line above the code,
-- which makes the text jump and misaligns side-by-side diffs. It still does all the
-- work here; this only moves what it drew. Should a future version work differently,
-- the counts simply show above the line again.

local M = {}

local function move_to_line_end(buf, namespace, top, bottom)
	local marks = vim.api.nvim_buf_get_extmarks(buf, namespace, { top, 0 }, { bottom, -1 }, { details = true })
	for _, mark in ipairs(marks) do
		local above = mark[4].virt_lines
		if above then
			local text = { { "  ", "LspCodeLensSeparator" } }
			vim.list_extend(text, above[1], 2) -- the first piece is indentation
			vim.api.nvim_buf_set_extmark(buf, namespace, mark[2], 0, {
				id = mark[1],
				virt_text = text,
				virt_text_pos = "eol",
				hl_mode = "combine",
				priority = vim.hl.priorities.diagnostics - 50, -- before diagnostics on the same line
			})
		end
	end
end

function M.setup()
	if not vim.lsp.codelens.enable then
		return
	end
	local ok, lenses = pcall(function()
		return require("vim.lsp._capability").all.codelens
	end)
	if ok and lenses and lenses.on_win and not lenses.ghost_moved then
		local draw = lenses.on_win
		lenses.ghost_moved = true
		lenses.on_win = function(self, top, bottom)
			draw(self, top, bottom)
			for _, state in pairs(self.client_state or {}) do
				if state.namespace then
					move_to_line_end(self.bufnr, state.namespace, top, bottom)
				end
			end
		end
	end
	vim.lsp.codelens.enable(true)
end

return M
