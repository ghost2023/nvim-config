-- Lets file searches end in a line number, so a path can be pasted from a stack
-- trace, a compiler error, GitHub or an agent: file.ts:852, file.ts:852:7,
-- file.ts(852,7), file.ts#L852
--
-- fzf-lua has a `line_query` option for this, but it forgets the line in pickers
-- without a preview, and starts a Neovim process for every key typed.

local M = {}

local patterns = { ":(%d+):%d*$", ":(%d+)$", "%((%d+),?%d*%)?$", "#L(%d+)$" }

---@return string? line
function M.line(query)
	query = (query or ""):gsub("%s+$", "")
	for _, pattern in ipairs(patterns) do
		local line = query:match(pattern)
		if line then
			return line
		end
	end
end

-- Makes fzf search for the query without its line number. Plain sh, as this runs on
-- every key. Also drops a trailing ":", when the number is still being typed.
local strip = [=[q={q}; case "$q" in *[:\(\#]*) ]=]
	.. [=[n=$(printf %s "$q" | sed -E 's/(:[0-9]*(:[0-9]*)?|\(([0-9]+(,[0-9]*)?\)?)?|#(L[0-9]*)?)[[:space:]]*$//'); ]=]
	.. [=[[ "$n" = "$q" ] || printf 'search(%s)' "$n";; esac]=]

--- For the `enrich` option of any fzf-lua picker that lists files.
function M.enrich(opts)
	local fzf, utils = require("fzf-lua"), require("fzf-lua.utils")
	opts._fzf_cli_args = opts._fzf_cli_args or {}
	table.insert(
		opts._fzf_cli_args,
		require("fzf-lua.libuv").cli_raw_arg("--bind=", "start,change:+transform:" .. strip)
	)
	utils.map_set(opts, "winopts.preview.winopts.cursorline", true)

	fzf.get_info().query = nil -- left over from the previous picker
	opts.line_query = function()
		local info = fzf.get_info()
		local previewing = vim.bo.filetype == "fzf"
		if previewing then
			return M.line(info.query)
		end
		local line = M.line(info.last_query)
		if line then
			opts.no_action_set_cursor = false -- the buffer picker leaves the cursor alone by default
			vim.schedule(function() -- the file may have become shorter since the line was quoted
				local last = vim.api.nvim_buf_line_count(0)
				if tonumber(line) > last then
					pcall(vim.api.nvim_win_set_cursor, 0, { last, 0 })
				end
			end)
		end
		return line
	end
	return opts
end

return M
