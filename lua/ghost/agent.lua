-- Talk to coding agents running in other herdr panes.
-- Outside herdr everything lands on the clipboard instead, ready to paste.

local M = {}

local last ---@type string? pane id used last, offered first next time

local function notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = "agent" })
end

---@param cb fun(agents: table[])
local function list(cb)
	vim.system({ "herdr", "agent", "list" }, { text = true }, function(out)
		vim.schedule(function()
			local ok, res = pcall(vim.json.decode, out.stdout or "")
			local agents = ok and vim.tbl_get(res, "result", "agents") or {}
			local cwd = vim.fs.root(0, ".git") or vim.fn.getcwd()
			-- last used first, then agents working in this project
			local function rank(a)
				return a.pane_id == last and 0 or (a.cwd == cwd and 1 or 2)
			end
			table.sort(agents, function(a, b)
				if rank(a) ~= rank(b) then
					return rank(a) < rank(b)
				end
				return a.pane_id < b.pane_id
			end)
			cb(agents)
		end)
	end)
end

--- Pick an agent and submit `text` to it. `on_sent` runs only after herdr accepted it.
---@param text string
---@param on_sent? fun()
function M.send(text, on_sent)
	if not vim.env.HERDR_ENV then
		vim.fn.setreg("+", text)
		return notify("Not inside herdr: copied to the clipboard instead")
	end
	list(function(agents)
		if #agents == 0 then
			vim.fn.setreg("+", text)
			return notify("No agent is running: copied to the clipboard instead", vim.log.levels.WARN)
		end
		vim.ui.select(agents, {
			prompt = "Send to agent> ",
			format_item = function(a)
				local title = a.terminal_title_stripped or a.agent
				return ("%s  [%s] %s  %s"):format(title, a.agent, a.agent_status, vim.fn.fnamemodify(a.cwd or "", ":~"))
			end,
		}, function(agent)
			if not agent then
				return
			end
			vim.system({ "herdr", "agent", "prompt", agent.pane_id, text }, { text = true }, function(out)
				vim.schedule(function()
					if out.code ~= 0 then
						local why = (out.stderr or ""):find("agent_blocked")
								and "it is waiting for you to answer a question"
							or vim.trim(out.stderr or "unknown error")
						return notify("Not sent: " .. why, vim.log.levels.ERROR)
					end
					last = agent.pane_id
					notify("Sent to " .. (agent.terminal_title_stripped or agent.agent))
					if on_sent then
						on_sent()
					end
				end)
			end)
		end)
	end)
end

--- Ask about (or give an instruction for) the current line or visual selection.
function M.ask()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" or vim.bo.buftype ~= "" then
		return notify("This buffer is not a file", vim.log.levels.WARN)
	end
	local from, to = vim.fn.line("v"), vim.fn.line(".")
	if from > to then
		from, to = to, from
	end
	local where = file .. ":" .. from .. (to > from and "-" .. to or "")
	vim.ui.input({ prompt = "Ask about " .. vim.fs.basename(where) .. ": " }, function(question)
		if question and question ~= "" then
			M.send(where .. "\n\n" .. question)
		end
	end)
end

--- Send every review comment to an agent, then archive them so they can't be sent twice.
function M.send_review()
	local store = require("review.store")
	store.load(true)
	if store.count() == 0 then
		return notify("No review comments yet", vim.log.levels.WARN)
	end
	M.send(require("review.export").generate_markdown(), function()
		require("review").clear()
	end)
end

return M
