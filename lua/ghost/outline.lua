-- The outline of a file (<leader>ol), opened only as deep as fits on the screen.
--
-- Language servers list everything, imports and throwaway locals included, so a
-- 900 line component is 500+ rows. This hides that noise, picks the deepest level
-- that still fits, and also opens the function the cursor is in.

local M = {}

M.config = {
	max_depth = 3, -- never open deeper than this by itself, even when it would fit
	width = 40,
}

local show_all = false

local FUNCTION = { Function = true, Method = true, Constructor = true }
local VALUE = { Variable = true, Constant = true, Property = true, Field = true, Object = true }
local FUNCTION_NODE = { arrow_function = true, function_expression = true, generator_function = true }
-- Wrappers whose result is still a function: `const save = useCallback(() => ...)`
local WRAPPER = { useCallback = true, memo = true, forwardRef = true }

local function is_function_value(node, buf)
	if not node then
		return false
	end
	if FUNCTION_NODE[node:type()] then
		return true
	end
	if node:type() ~= "call_expression" then
		return false
	end
	local callee, args = node:field("function")[1], node:field("arguments")[1]
	local name = callee and vim.treesitter.get_node_text(callee, buf):match("([%w_]+)$")
	return WRAPPER[name] and args and is_function_value(args:named_child(0), buf) or false
end

---@return boolean is_import, boolean is_function
local function inspect(item)
	local ok, node = pcall(vim.treesitter.get_node, { bufnr = item.buf, pos = { item.pos[1] - 1, item.pos[2] } })
	if not ok or not node then
		return false, false
	end
	local parent = node:parent()
	local is_function = parent ~= nil
		and parent:type() == "variable_declarator"
		and is_function_value(parent:field("value")[1], item.buf)
	local at = node ---@type TSNode?
	while at do
		if at:type():find("^import") then
			return true, is_function
		end
		at = at:parent()
	end
	return false, is_function
end

-- Which symbols to list, each with its parent and depth among the listed ones.
local function analyse(items)
	local buf = items[1] and items[1].buf
	if buf then
		pcall(function()
			vim.treesitter.get_parser(buf):parse()
		end)
	end

	local info, siblings, kept = {}, {}, {}
	for _, item in ipairs(items) do -- parents always come before their children
		local up = item.parent and info[item.parent]
		local kind, name = item.kind, item.symbol.name
		local is_import, is_function = false, FUNCTION[kind] or false
		if VALUE[kind] then
			is_import, is_function = inspect(item)
		end

		local noise = is_import or (kind == "Package" and vim.bo[item.buf].filetype == "lua") -- lua_ls lists every `if`
		if FUNCTION[kind] then
			-- Unnamed callbacks. `describe("cart") callback` says something, `map() callback` doesn't.
			noise = name:find("^<") ~= nil
				or (name:find(" callback$") ~= nil and not name:find("[\"'`]") and not name:find("^useEffect"))
		elseif VALUE[kind] and up and up.in_function then
			noise = kind == "Property" or not is_function
		end

		-- Trouble identifies rows by line number, which forgets every fold as soon as a
		-- line is added above. The path of names survives edits.
		local path = (up and up.path or item.filename) .. "\n" .. name
		siblings[path] = (siblings[path] or 0) + 1
		if siblings[path] > 1 then
			path = path .. "#" .. siblings[path]
		end
		item.id = path

		local listed = show_all or not noise
		local parent = up and (up.listed and item.parent or up.parent) or nil
		info[item] = {
			path = path,
			listed = listed,
			parent = parent,
			depth = parent and info[parent].depth + 1 or 1,
			in_function = is_function or (up and up.in_function) or false,
		}
		if listed then
			kept[#kept + 1] = item
			if parent then
				info[parent].has_children = true
			end
		end
	end
	return { kept = kept, info = info, hidden = #items - #kept, show_all = show_all }
end

local function get_view()
	local found = require("trouble.view").get({ mode = "outline" })
	return found[#found] and found[#found].view
end

local function height(view)
	local win = view.win.win
	return win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_height(win) or vim.o.lines - 4
end

local function fitting_depth(view, result)
	local rows = {}
	for _, item in ipairs(result.kept) do
		local depth = result.info[item].depth
		rows[depth] = (rows[depth] or 0) + 1
	end
	local best, total = 1, 0
	for depth = 1, math.min(#rows, M.config.max_depth) do
		total = total + rows[depth]
		if total <= height(view) then
			best = depth
		end
	end
	return best
end

-- Start on the symbol the cursor is in, or the closest listed one around it.
local function select_current(view, main)
	local best
	for row, loc in pairs(view.renderer._locations) do
		local range = loc.item and loc.item.range
		local inside = range and main.cursor[1] >= range.pos[1] and main.cursor[1] <= range.end_pos[1]
		if inside and main.buf == loc.item.buf and (not best or row > best) then
			best = row
		end
	end
	if best then
		vim.api.nvim_win_set_cursor(view.win.win, { best, 0 })
	end
end

local function update_hint(view, result)
	view:wait(function()
		local win = view.win.win
		if not (win and vim.api.nvim_win_is_valid(win)) then
			return
		end
		-- Keep the window's own fold level equal, or trouble copies the window's back.
		vim.wo[win].foldlevel = view.renderer.foldlevel
		local noise = result.show_all and "a: hide details"
			or result.hidden > 0 and ("a: +%d hidden"):format(result.hidden)
			or ""
		vim.wo[win].winbar = "%#Comment# l/h: open/close  L/H: all  " .. noise
	end)
end

-- Decide what starts out open. Runs before drawing, and only for symbols this
-- window hasn't seen, so whatever you opened or closed stays that way.
local function apply_folds(view, result)
	if view.outline_result == result then
		return
	end
	view.outline_result = result

	local main = view:main()
	if not view.outline_files then
		view.outline_files = {}
		view:wait(function()
			if main and view.win:valid() then
				select_current(view, main)
			end
		end)
	end

	local first = result.kept[1]
	if not first then
		return
	end
	local file = view.outline_files[first.filename]
	local is_new = not file or file.show_all ~= result.show_all
	if is_new then
		file = { level = fitting_depth(view, result) - 1, seen = {}, show_all = result.show_all }
		view.outline_files[first.filename] = file
	end
	view.outline_file = file
	view.renderer.foldlevel = file.level

	for _, item in ipairs(result.kept) do
		local i = result.info[item]
		if i.has_children and not file.seen[i.path] then
			file.seen[i.path] = true
			local range = item.range
			local around_cursor = is_new
				and main
				and main.buf == item.buf
				and range
				and main.cursor[1] >= range.pos[1]
				and main.cursor[1] <= range.end_pos[1]
			view.renderer._folded[i.path] = (i.depth > file.level and not around_cursor) or nil
		end
	end
	update_hint(view, result)
end

local analysed = setmetatable({}, { __mode = "k" }) -- trouble asks again on every cursor move

local function filter(items)
	local result = analysed[items]
	if not result or result.show_all ~= show_all then
		result = analyse(items)
		analysed[items] = result
	end
	local view = get_view()
	if view then
		apply_folds(view, result)
	end
	return result.kept
end

local function go_to(view, node)
	for row, loc in pairs(view.renderer._locations) do
		if loc.node == node then
			vim.api.nvim_win_set_cursor(view.win.win, { row, 0 })
			return
		end
	end
end

local function open(view, ctx)
	if ctx.node and not ctx.node:is_leaf() then
		view:fold(ctx.node, { action = "open" })
	end
end

-- Close this symbol, or the one around it when there is nothing to close here.
local function close(view, ctx)
	local node = ctx.node
	if not node then
		return
	end
	if node:is_leaf() or view.renderer:is_folded(node) then
		node = node.parent
		if not (node and node.item) then
			return
		end
		go_to(view, node)
	end
	view:fold(node, { action = "close" })
end

local function level(add)
	return function(view)
		view:fold_level({ add = add * vim.v.count1 })
		if view.outline_file then
			view.outline_file.level = view.renderer.foldlevel
			update_hint(view, view.outline_result)
		end
	end
end

local function jump(view, ctx)
	if ctx.item then
		view:jump(ctx.item)
	end
end

local one_more = { action = level(1), desc = "One level more, everywhere" }
local one_less = { action = level(-1), desc = "One level less, everywhere" }

M.mode = {
	mode = "lsp_document_symbols",
	desc = "outline of this file",
	focus = true,
	title = false, -- it would count as a level of its own
	max_items = false, -- the default of 200 silently drops the rest of a big file
	groups = {},
	filter = filter,
	format = "{kind_icon} {symbol.name}",
	win = { position = "right", size = M.config.width },
	keys = {
		l = { action = open, desc = "Open one step" },
		h = { action = close, desc = "Close, or close the parent" },
		L = one_more,
		H = one_less,
		zr = one_more,
		zm = one_less,
		o = {
			action = function(view, ctx)
				if ctx.node and not ctx.node:is_leaf() then
					view:fold(ctx.node)
				else
					jump(view, ctx)
				end
			end,
			desc = "Open/close, or jump when there is nothing inside",
		},
		e = { action = jump, desc = "Jump to it" },
		a = {
			action = function(view)
				show_all = not show_all
				view:refresh()
			end,
			desc = "Show/hide imports and local variables",
		},
	},
}

local function open_view()
	local view = package.loaded["trouble.view"] and get_view()
	return view and view.win:valid() and view or nil
end

local function listen()
	local group = vim.api.nvim_create_augroup("ghost_outline", { clear = true })

	-- Trouble doesn't notice files changed on disk, which is how agents edit.
	vim.api.nvim_create_autocmd("FileChangedShellPost", {
		group = group,
		callback = function(ev)
			vim.schedule(function()
				require("trouble.cache").symbols[ev.buf] = nil
				local view = open_view()
				if view then
					view:refresh()
				end
			end)
		end,
	})

	-- `:q` on the last file should not leave the outline behind.
	vim.api.nvim_create_autocmd("QuitPre", {
		group = group,
		callback = function()
			local view = open_view()
			if not view then
				return
			end
			for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
				local floating = vim.api.nvim_win_get_config(win).relative ~= ""
				if not floating and win ~= view.win.win and win ~= vim.api.nvim_get_current_win() then
					return
				end
			end
			if vim.api.nvim_get_current_win() ~= view.win.win then
				view:close()
			end
		end,
	})

	-- Otherwise a restored session has an empty window where the outline was.
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = "PersistenceSavePre",
		callback = function()
			local view = open_view()
			if view then
				view:close()
			end
		end,
	})
end

function M.toggle()
	local view = open_view()
	if view then
		return view:close()
	end
	if #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/documentSymbol" }) == 0 then
		return vim.notify("No outline: no language server for this file (or it is still starting)", vim.log.levels.WARN)
	end
	listen()
	show_all = false
	-- Not trouble's own toggle: after one empty result it thinks a view is still opening.
	require("trouble").open({ mode = "outline", new = true })
end

return M
