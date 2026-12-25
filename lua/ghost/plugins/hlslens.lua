return {
	"kevinhwang91/nvim-hlslens",
	event = "UIEnter",
	config = function()
		require("hlslens").setup({
			build_position_cb = function(plist, _, _, _)
				require("scrollbar.handlers.search").handler.show(plist.start_pos)
			end,
		})

		-- Without these the match counter only ever showed for the first match.
		for _, key in ipairs({ "n", "N" }) do
			vim.keymap.set("n", key, function()
				local ok, err = pcall(vim.cmd.normal, { vim.v.count1 .. key, bang = true })
				if not ok then
					return vim.notify((err:gsub("^.-:(E%d+)", "%1")), vim.log.levels.WARN)
				end
				require("hlslens").start()
			end)
		end

		vim.cmd([[
	       augroup scrollbar_search_hide
	           autocmd!
	           autocmd CmdlineLeave : lua require('scrollbar.handlers.search').handler.hide()
	       augroup END
	   ]])
	end,
}
