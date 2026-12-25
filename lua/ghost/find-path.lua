-- Search files and folders, then land on the match in the file tree, with only the
-- way to it opened, so what's around it can be explored from there.

local M = {}

local ns = vim.api.nvim_create_namespace("ghost_find_path")

local function search_command(cwd)
	local cmd = { "fd", "--hidden", "--color=always", "--exclude", ".git", "--exclude", "node_modules" }
	-- Outside a project (usually the home folder) caches are 95% of all paths.
	if not vim.fs.root(cwd, ".git") then
		vim.list_extend(cmd, { "--exclude", ".cache", "--exclude", ".local", "--exclude", ".npm" })
	end
	return table.concat(cmd, " ")
end

--- Entries of a folder, folders first
local function list(dir)
	local entries = {}
	for name, type in vim.fs.dir(dir) do
		if name ~= ".git" and name ~= "node_modules" then
			local is_dir = type == "directory" or (type == "link" and vim.fn.isdirectory(dir .. "/" .. name) == 1)
			entries[#entries + 1] = { name = name, is_dir = is_dir }
		end
	end
	table.sort(entries, function(a, b)
		if a.is_dir ~= b.is_dir then
			return a.is_dir
		end
		return a.name:lower() < b.name:lower()
	end)
	return entries
end

-- The preview: the match among its neighbours, and what's inside when it is a folder.
local function draw_area(buf, cwd, path)
	path = path:gsub("/$", "")
	local parent, name = vim.fs.dirname(path), vim.fs.basename(path)
	local devicons = require("nvim-web-devicons")
	local lines, marks, match_row = {}, {}, 1

	local function add(entry, indent)
		local icon, hl = "󰉋", "Directory"
		if not entry.is_dir then
			icon, hl = devicons.get_icon(entry.name, nil, { default = true })
		end
		lines[#lines + 1] = ("%s%s %s%s"):format(indent, icon, entry.name, entry.is_dir and "/" or "")
		marks[#marks + 1] = { row = #lines - 1, col = #indent, end_col = #indent + #icon, hl = hl }
		if entry.is_dir then
			marks[#marks + 1] = { row = #lines - 1, col = #indent + #icon, end_col = #lines[#lines], hl = "Directory" }
		end
	end

	lines[1] = " " .. (parent == "." and vim.fn.fnamemodify(cwd, ":~") or parent) .. "/"
	marks[1] = { row = 0, col = 0, end_col = #lines[1], hl = "Comment" }
	for _, entry in ipairs(list(cwd .. "/" .. parent)) do
		add(entry, "  ")
		if entry.name == name then
			match_row = #lines
			if entry.is_dir then
				for _, child in ipairs(list(cwd .. "/" .. path)) do
					add(child, "      ")
				end
			end
		end
	end

	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	for _, m in ipairs(marks) do
		vim.api.nvim_buf_set_extmark(buf, ns, m.row, m.col, { end_col = m.end_col, hl_group = m.hl })
	end
	vim.api.nvim_buf_set_extmark(buf, ns, match_row - 1, 0, { line_hl_group = "Visual" })
	return match_row
end

local function previewer(cwd)
	local Area = require("fzf-lua.previewer.builtin").base:extend()
	function Area:new(o, opts)
		Area.super.new(self, o, opts)
		return setmetatable(self, Area)
	end
	function Area:populate_preview_buf(entry)
		local buf = self:get_tmp_buffer()
		local row = draw_area(buf, cwd, entry)
		self:set_preview_buf(buf, true)
		local win = self.win.preview_winid
		vim.api.nvim_win_set_cursor(win, { row, 0 })
		vim.api.nvim_win_call(win, function()
			vim.cmd("normal! zz")
		end)
	end
	return Area
end

--- Show a path in the file tree, closing every folder that isn't on the way to it.
---@param path string absolute
function M.reveal(path)
	local api = require("nvim-tree.api")
	path = vim.uv.fs_realpath(path)
	if not path then
		return
	end
	api.tree.open()
	local root = api.tree.get_nodes()
	if not (root and vim.fs.relpath(root.absolute_path, path)) then
		api.tree.change_root(vim.fn.getcwd())
	end
	api.tree.collapse_all()
	api.tree.find_file({ buf = path, open = true, focus = true })

	local node = api.tree.get_node_under_cursor()
	if node and node.type == "directory" and node.absolute_path == path and not node.open then
		api.node.open.edit()
	end
	vim.cmd("normal! zz")
	return node and node.absolute_path == path
end

function M.pick()
	local cwd = vim.fn.getcwd()
	local fzf = require("fzf-lua")
	local line_query = require("ghost.line-query")

	local function with_path(fn)
		return function(selected)
			if selected and selected[1] then
				fn(cwd .. "/" .. selected[1]:gsub("/$", ""))
			end
		end
	end

	fzf.fzf_exec(search_command(cwd), {
		cwd = cwd,
		prompt = "Find in tree> ",
		enrich = line_query.enrich,
		previewer = previewer(cwd),
		winopts = { width = 0.85, height = 0.80, preview = { horizontal = "right:45%" } },
		fzf_opts = {
			["--ansi"] = true,
			["--scheme"] = "path",
			["--header"] = "enter: show in tree   ctrl-o: open it too\nctrl-g: search text there   /$: folders only",
		},
		actions = {
			["enter"] = with_path(M.reveal),
			["ctrl-o"] = with_path(function(path)
				local line = line_query.line(fzf.get_info().last_query)
				if M.reveal(path) and vim.fn.isdirectory(path) == 0 then
					require("nvim-tree.api").node.open.edit()
					if line then
						vim.api.nvim_win_set_cursor(0, { math.min(tonumber(line), vim.api.nvim_buf_line_count(0)), 0 })
						vim.cmd("normal! zz")
					end
				end
			end),
			["ctrl-g"] = with_path(function(path)
				fzf.live_grep({ cwd = vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path) })
			end),
		},
	})
end

return M
