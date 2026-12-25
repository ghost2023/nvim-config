-- Tells the TypeScript server about files changed outside Neovim, by an agent, git or
-- a generator. On Linux Neovim doesn't, so references, errors and definitions would be
-- out of date for every file that isn't open.
--
-- Only folders with files git knows about are watched, so never node_modules.

local M = {}

local SERVER = "tsc"
local MAX_DIRS = 20000
local INTERVAL = 500 -- ms; an agent writing many files causes at most two updates a second
local BATCH = 200 -- files looked at in one go while starting, so a huge project doesn't freeze the screen
local EXTENSIONS =
	{ ts = true, tsx = true, mts = true, cts = true, js = true, jsx = true, mjs = true, cjs = true, json = true }
local CREATED, CHANGED, DELETED = 1, 2, 3

---@type table<string, { files: table<string, true>, dirs: table<string, uv.uv_fs_event_t>, dir_count: integer, changed: table<string, true>, timer: uv.uv_timer_t, warned: boolean? }>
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

-- Look at `path` in the next update
local function mark(root, path)
	local project = projects[root]
	project.changed[path] = true
	if not project.timer:is_active() then
		project.timer:start(
			INTERVAL,
			0,
			vim.schedule_wrap(function()
				update(root)
			end)
		)
	end
end

local function unwatch_dir(project, dir)
	project.dirs[dir]:close()
	project.dirs[dir] = nil
	project.dir_count = project.dir_count - 1
end

local function watch_dir(root, dir)
	local project = projects[root]
	if project.dirs[dir] then
		return
	end
	local watcher = assert(vim.uv.new_fs_event())
	local ok = project.dir_count < MAX_DIRS
		and watcher:start(dir, {}, function(err, name)
			if not err and name and projects[root] == project then
				mark(root, dir .. "/" .. name)
			end
		end)
	if ok then
		project.dirs[dir] = watcher
		project.dir_count = project.dir_count + 1
		return
	end
	watcher:close()
	if not project.warned and vim.uv.fs_stat(dir) then
		project.warned = true
		vim.notify(
			("Too many folders to watch them all (%d). Counts and errors can be out of date after changes made outside Neovim; <leader>ls restarts the server."):format(
				project.dir_count
			),
			vim.log.levels.WARN,
			{ title = "watch" }
		)
	end
end

-- Once, at the start: ask git which files there are, and watch their folders.
local function scan(root)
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
			watch_dir(root, root)
			local next_name = out.stdout:gmatch("[^%z]+")
			local function batch()
				if projects[root] ~= project then
					return
				end
				for _ = 1, BATCH do
					local name = next_name()
					if not name then
						return
					end
					local path = root .. "/" .. name
					if is_source(path) and vim.uv.fs_stat(path) then
						project.files[path] = true
						local dir = vim.fs.dirname(path)
						while #dir > #root and not project.dirs[dir] do
							watch_dir(root, dir)
							dir = vim.fs.dirname(dir)
						end
					end
				end
				vim.defer_fn(batch, 1)
			end
			batch()
		end)
	)
end

-- New files and folders: skip what git ignores, watch the folders, look inside them.
local function add(root, paths, on_done)
	vim.system(
		{ "git", "check-ignore", "-z", "--stdin" },
		{ cwd = root, stdin = table.concat(paths, "\0") .. "\0" },
		vim.schedule_wrap(function(out)
			local project = projects[root]
			if not project then
				return
			end
			local ignored, created, found = {}, {}, false
			for path in (out.stdout or ""):gmatch("[^%z]+") do
				ignored[path] = true
			end
			for _, path in ipairs(paths) do
				local stat = not ignored[path] and vim.uv.fs_stat(path)
				if stat and stat.type ~= "directory" then
					project.files[path] = true
					created[#created + 1] = { uri = vim.uri_from_fname(path), type = CREATED }
				elseif stat and not vim.uv.fs_stat(path .. "/.git") then -- not another repo or worktree
					watch_dir(root, path) -- first, so nothing created meanwhile is missed
					for name in vim.fs.dir(path) do
						if not project.files[path .. "/" .. name] then
							project.changed[path .. "/" .. name] = true
							found = true
						end
					end
				end
			end
			on_done(created)
			if found and projects[root] == project then
				update(root) -- straight away, or every nested folder would add a delay
			end
		end)
	)
end

function update(root)
	local project = projects[root]
	if not project then
		return
	end
	local paths, changes, new = project.changed, {}, {}
	project.changed = {}
	local function check(path, stat)
		changes[#changes + 1] = { uri = vim.uri_from_fname(path), type = stat and CHANGED or DELETED }
		project.files[path] = stat and true or nil
	end
	for path in pairs(paths) do
		local stat = vim.uv.fs_stat(path)
		if project.files[path] then
			check(path, stat)
		elseif project.dirs[path] then -- deleted, moved, or replaced by another with the same name
			local inside = path .. "/"
			for dir in pairs(project.dirs) do
				if dir == path or vim.startswith(dir, inside) then
					unwatch_dir(project, dir)
				end
			end
			for file in pairs(project.files) do
				if vim.startswith(file, inside) then
					check(file, vim.uv.fs_stat(file))
				end
			end
		end
		local wanted = stat and (is_source(path) or (stat.type == "directory" and vim.fs.basename(path) ~= ".git"))
		if wanted and not project.files[path] then
			new[#new + 1] = path
		end
	end
	if #new == 0 then
		return notify(root, changes)
	end
	add(root, new, function(created)
		notify(root, vim.list_extend(changes, created))
	end)
end

local function start(client)
	local root = client.root_dir
	local watched = vim.tbl_get(client.capabilities, "workspace", "didChangeWatchedFiles", "dynamicRegistration")
	if not root or projects[root] or watched then -- on macOS Neovim does this itself
		return
	end
	projects[root] = { files = {}, dirs = {}, dir_count = 0, changed = {}, timer = assert(vim.uv.new_timer()) }
	scan(root)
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
