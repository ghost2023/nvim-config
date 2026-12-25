-- Tells the TypeScript server about files changed outside Neovim, by an agent, git or
-- a generator. On Linux Neovim doesn't, so references, errors and definitions would be
-- out of date for every file that isn't open.
--
-- Only folders with files git knows about are watched, so never node_modules.

local M = {}

local SERVER = "tsc"
local MAX_DIRS = 5000
local INTERVAL = 500 -- ms; an agent writing many files causes at most two updates a second
local EXTENSIONS =
	{ ts = true, tsx = true, mts = true, cts = true, js = true, jsx = true, mjs = true, cjs = true, json = true }
local CREATED, CHANGED, DELETED = 1, 2, 3

---@type table<string, { files: table<string, true>, dirs: table<string, uv.uv_fs_event_t>, changed: table<string, true>, timer: uv.uv_timer_t }>
local projects = {}

local function is_source(path)
	return EXTENSIONS[path:match("%.(%w+)$") or ""] or false
end

local function stop(root)
	local project = projects[root]
	projects[root] = nil
	for _, watcher in pairs(project.dirs) do
		watcher:close()
	end
	project.timer:close()
end

local function notify(root, changes)
	local clients = vim.tbl_filter(function(client)
		return client.root_dir == root
	end, vim.lsp.get_clients({ name = SERVER }))
	if #clients == 0 then
		return stop(root)
	end
	if #changes == 0 then
		return
	end
	for _, client in ipairs(clients) do
		client:notify("workspace/didChangeWatchedFiles", { changes = changes })
		-- What is on screen was worked out from the old files, so ask for it again.
		for _, method in ipairs({ "workspace/codeLens/refresh", "workspace/diagnostic/refresh" }) do
			local handler = vim.lsp.handlers[method]
			if handler then
				pcall(handler, nil, nil, { client_id = client.id, method = method })
			end
		end
	end
end

local update

local function watch_dir(root, dir)
	local project = projects[root]
	if project.dirs[dir] or vim.tbl_count(project.dirs) >= MAX_DIRS then
		return
	end
	local watcher = assert(vim.uv.new_fs_event())
	local ok = watcher:start(dir, {}, function(err, name)
		if err or not name or projects[root] ~= project then
			return
		end
		project.changed[dir .. "/" .. name] = true
		if not project.timer:is_active() then
			project.timer:start(
				INTERVAL,
				0,
				vim.schedule_wrap(function()
					update(root)
				end)
			)
		end
	end)
	if ok then
		project.dirs[dir] = watcher
	else
		watcher:close()
	end
end

-- Ask git which files there are, watch new folders, and report what came and went.
local function scan(root, on_done)
	vim.system(
		{ "git", "ls-files", "--cached", "--others", "--exclude-standard", "-z" },
		{ cwd = root },
		vim.schedule_wrap(function(out)
			local project = projects[root]
			if not project then
				return
			end
			if out.code ~= 0 then
				return stop(root) -- not a git repository
			end
			local files, changes = {}, {}
			watch_dir(root, root)
			for name in out.stdout:gmatch("[^%z]+") do
				local path = root .. "/" .. name
				if is_source(path) and vim.uv.fs_stat(path) then
					files[path] = true
					if not project.files[path] then
						changes[#changes + 1] = { uri = vim.uri_from_fname(path), type = CREATED }
					end
					local dir = vim.fs.dirname(path)
					while #dir > #root and not project.dirs[dir] do
						watch_dir(root, dir)
						dir = vim.fs.dirname(dir)
					end
				end
			end
			for path in pairs(project.files) do
				if not files[path] then
					changes[#changes + 1] = { uri = vim.uri_from_fname(path), type = DELETED }
				end
			end
			for dir, watcher in pairs(project.dirs) do
				if not vim.uv.fs_stat(dir) then
					watcher:close()
					project.dirs[dir] = nil
				end
			end
			project.files = files
			on_done(changes)
		end)
	)
end

function update(root)
	local project = projects[root]
	if not project then
		return
	end
	local paths, changes, rescan = project.changed, {}, false
	project.changed = {}
	for path in pairs(paths) do
		local stat = vim.uv.fs_stat(path)
		if project.files[path] and stat then
			changes[#changes + 1] = { uri = vim.uri_from_fname(path), type = CHANGED }
		elseif
			project.files[path]
			or project.dirs[path]
			or (stat and (stat.type == "directory" or is_source(path)))
		then
			rescan = true
		end
	end
	if not rescan then
		return notify(root, changes)
	end
	scan(root, function(more)
		notify(root, vim.list_extend(changes, more))
	end)
end

local function start(client)
	local root = client.root_dir
	local watched = vim.tbl_get(client.capabilities, "workspace", "didChangeWatchedFiles", "dynamicRegistration")
	if not root or projects[root] or watched then -- on macOS Neovim does this itself
		return
	end
	projects[root] = { files = {}, dirs = {}, changed = {}, timer = assert(vim.uv.new_timer()) }
	scan(root, function() end)
end

function M.setup()
	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("ghost_watch", { clear = true }),
		callback = function(ev)
			local client = vim.lsp.get_client_by_id(ev.data.client_id)
			if client and client.name == SERVER then
				start(client)
			end
		end,
	})
end

--- For testing and curiosity: how much is being watched
function M.status()
	return vim.tbl_map(function(project)
		return { files = vim.tbl_count(project.files), dirs = vim.tbl_count(project.dirs) }
	end, projects)
end

return M
