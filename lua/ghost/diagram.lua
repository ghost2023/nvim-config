-- Extras for the inline mermaid diagrams drawn by snacks.nvim.

local M = {}

--- Open the diagram (or image) under the cursor in its own tab, as large as fits.
function M.zoom()
	if not Snacks.image.supports_terminal() then
		return vim.notify("This terminal can't show images", vim.log.levels.WARN)
	end
	Snacks.image.doc.at_cursor(function(src)
		if not src then
			return vim.notify("No diagram or image under the cursor", vim.log.levels.WARN)
		end
		vim.cmd("tabnew")
		local buf = vim.api.nvim_get_current_buf()
		vim.bo[buf].buftype = "nofile"
		vim.bo[buf].bufhidden = "wipe"
		for opt, value in pairs(Snacks.image.config.wo) do
			vim.wo[0][0][opt] = value
		end
		local image = Snacks.image.placement.new(buf, src, { auto_resize = true })
		vim.keymap.set("n", "q", function()
			image:close()
			vim.cmd("tabclose")
		end, { buffer = buf, nowait = true, desc = "Close" })
	end)
end

--- Turn inline images off (plain source) or back on.
function M.toggle()
	local on = not Snacks.image.config.doc.enabled
	Snacks.image.config.doc.enabled = on
	local buf = vim.api.nvim_get_current_buf()
	if on then
		vim.b[buf].snacks_image_attached = nil
		Snacks.image.doc.attach(buf)
	else
		pcall(vim.api.nvim_del_augroup_by_name, "snacks.image.inline." .. buf)
		Snacks.image.placement.clean(buf)
	end
	vim.notify("Inline diagrams " .. (on and "on" or "off"))
end

return M
