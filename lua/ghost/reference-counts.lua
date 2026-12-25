-- "3 references" at the end of the line, like inline diagnostics.
--
-- Neovim itself can only draw these (code lenses) on an extra line above the code,
-- which makes the text jump and misaligns side-by-side diffs. It still does all the
-- work here; this only moves what it drew. Should a future version work differently,
-- the counts simply show above the line again.
--
-- It also asks for the counts one by one. Neovim asks for every line on screen at once,
-- and in a big repository each count is a slow search: "go to definition" then has to
-- wait for all of them, up to 12 s.

local M = {}

-- What you ask for yourself goes before counts
local FIRST = {}
for _, name in ipairs({
	"textDocument/definition",
	"textDocument/declaration",
	"textDocument/typeDefinition",
	"textDocument/implementation",
	"textDocument/references",
	"textDocument/hover",
	"textDocument/completion",
	"textDocument/signatureHelp",
	"textDocument/codeAction",
	"textDocument/prepareRename",
	"textDocument/rename",
	"textDocument/prepareCallHierarchy",
	"callHierarchy/incomingCalls",
	"callHierarchy/outgoingCalls",
	"workspace/symbol",
}) do
	FIRST[name] = true
end

---@class ghost.CountRequest
---@field provider table Neovim's code lens state for one buffer
---@field lens lsp.CodeLens

---@type table<integer, { waiting: ghost.CountRequest[], sent: ghost.CountRequest?, id: integer? }> by client id
local queues = {}

-- The line's entry, if this count is still wanted
local function entry(client_id, item)
	local state = (item.provider.client_state or {})[client_id]
	local row = state and state.row_lenses[item.lens.range.start.line]
	return row and vim.list_contains(row.lenses, item.lens) and row or nil
end

local function on_screen(item)
	local line = item.lens.range.start.line + 1
	return vim.iter(vim.fn.win_findbuf(item.provider.bufnr)):any(function(win)
		return line >= vim.fn.line("w0", win) and line <= vim.fn.line("w$", win)
	end)
end

local function is_pending(client, id)
	local request = id and client.requests[id]
	return request and request.type == "pending" or false
end

local function send_next(client_id, resolve)
	local client, queue = vim.lsp.get_client_by_id(client_id), queues[client_id]
	if not client or client:is_stopped() then
		queues[client_id] = nil
		return
	end
	if is_pending(client, queue.id) then
		return
	end
	queue.sent, queue.id = nil, nil
	for _, request in pairs(client.requests) do
		if request.type == "pending" and FIRST[request.method] then
			return
		end
	end
	while #queue.waiting > 0 do
		local item = table.remove(queue.waiting, 1)
		local row = entry(client_id, item)
		if row and on_screen(item) then
			queue.sent = item
			return resolve(item.provider, client, item.lens)
		elseif row then
			row.version = nil -- ask again when the line is back on screen
		end
	end
end

local function one_by_one(lenses)
	local resolve = lenses.resolve
	local function continue(client_id)
		vim.schedule(function()
			if queues[client_id] then
				send_next(client_id, resolve)
			end
		end)
	end

	lenses.resolve = function(provider, client, lens)
		local queue = queues[client.id] or { waiting = {} }
		queues[client.id] = queue
		local function same(item)
			return item.lens == lens
		end
		if not (queue.sent and same(queue.sent)) and not vim.iter(queue.waiting):any(same) then
			table.insert(queue.waiting, { provider = provider, lens = lens })
		end
		continue(client.id)
	end

	vim.api.nvim_create_autocmd("LspRequest", {
		group = vim.api.nvim_create_augroup("ghost_counts", { clear = true }),
		callback = function(ev)
			local client_id, id, request = ev.data.client_id, ev.data.request_id, ev.data.request
			local queue = queues[client_id]
			if not queue then
				return
			end
			local started = request.type == "pending"
			if request.method == "codeLens/resolve" and started then
				queue.id = id
			elseif FIRST[request.method] and started and queue.id then
				local client, item, current = vim.lsp.get_client_by_id(client_id), queue.sent, queue.id
				queue.sent, queue.id = nil, nil
				if client and is_pending(client, current) then
					table.insert(queue.waiting, 1, item)
					client:cancel_request(current)
				end
			elseif not started and (id == queue.id or FIRST[request.method]) then
				continue(client_id)
			end
		end,
	})
end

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
	if ok and lenses and lenses.on_win and lenses.resolve and not lenses.ghost_moved then
		one_by_one(lenses)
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
