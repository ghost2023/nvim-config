local function on(event, opts)
	opts.group = vim.api.nvim_create_augroup("ghost_" .. opts.desc:gsub("%W+", "_"), { clear = true })
	vim.api.nvim_create_autocmd(event, opts)
end

on("TextYankPost", {
	desc = "Highlight yanked text",
	callback = function()
		(vim.hl.hl_op or vim.hl.on_yank)()
	end,
})

on("BufReadPost", {
	desc = "Reopen files at the last cursor position",
	callback = function(ev)
		if vim.bo[ev.buf].filetype == "gitcommit" then
			return
		end
		local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
		if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

on("VimResized", {
	desc = "Even out splits when the terminal is resized",
	callback = function()
		local tab = vim.fn.tabpagenr()
		vim.cmd("tabdo wincmd =")
		vim.cmd("tabnext " .. tab)
	end,
})

on("BufWritePre", {
	desc = "Create missing folders on save",
	callback = function(ev)
		if not ev.match:match("^%w%w+:[\\/][\\/]") then
			vim.fn.mkdir(vim.fn.fnamemodify(vim.uv.fs_realpath(ev.match) or ev.match, ":p:h"), "p")
		end
	end,
})

on("FileType", {
	desc = "Close throwaway windows with q",
	pattern = { "help", "man", "qf", "checkhealth", "notify", "gitsigns-blame", "lspinfo" },
	callback = function(ev)
		vim.bo[ev.buf].buflisted = false
		vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = ev.buf, silent = true, nowait = true })
	end,
})

on("FileType", {
	desc = "Open help on the right",
	pattern = { "help", "man" },
	command = "wincmd L",
})
