-- <C-h/j/k/l> moves between splits; at the edge it carries on into the
-- neighbouring herdr (or tmux) pane. Replaces vim-tmux-navigator, which does
-- nothing under herdr because it only looks for $TMUX.

local M = {}

local herdr = { h = "left", j = "down", k = "up", l = "right" }
local tmux = { h = "-L", j = "-D", k = "-U", l = "-R" }

function M.go(dir)
	local from = vim.api.nvim_get_current_win()
	vim.cmd.wincmd(dir)
	if vim.api.nvim_get_current_win() ~= from then
		return
	end
	if vim.env.HERDR_PANE_ID then
		vim.system({ "herdr", "pane", "focus", "--direction", herdr[dir], "--pane", vim.env.HERDR_PANE_ID })
	elseif vim.env.TMUX then
		vim.system({ "tmux", "select-pane", "-t", vim.env.TMUX_PANE, tmux[dir] })
	end
end

for dir, name in pairs(herdr) do
	vim.keymap.set("n", "<C-" .. dir .. ">", function()
		M.go(dir)
	end, { desc = "Go " .. name .. " (split, then pane)" })
end

return M
