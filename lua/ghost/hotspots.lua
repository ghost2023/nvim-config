-- The files that change most often. In an unfamiliar codebase these are
-- usually the core of the system, and where most of the bugs are.

local M = {}

function M.pick(since)
	since = since or "6 months ago"
	require("ghost.repo-picker").with_repo(function(repo)
		local root = repo or vim.fs.root(0, ".git") or vim.fn.getcwd()
		vim.system(
			{ "git", "-C", root, "log", "--since=" .. since, "--no-merges", "--format=", "--name-only", "--relative" },
			{ text = true },
			vim.schedule_wrap(function(out)
				local count = {}
				for file in (out.stdout or ""):gmatch("[^\n]+") do
					count[file] = (count[file] or 0) + 1
				end
				local files = vim.tbl_filter(function(f)
					return vim.uv.fs_stat(root .. "/" .. f) ~= nil -- skip files deleted since
				end, vim.tbl_keys(count))
				if #files == 0 then
					return vim.notify("No commits since " .. since, vim.log.levels.WARN)
				end
				table.sort(files, function(a, b)
					return count[a] == count[b] and a < b or count[a] > count[b]
				end)
				vim.ui.select(files, {
					prompt = "Most changed files> ",
					format_item = function(f)
						return ("%4d  %s"):format(count[f], f)
					end,
				}, function(f)
					if f then
						vim.cmd.edit(vim.fn.fnameescape(root .. "/" .. f))
					end
				end)
			end)
		)
	end)
end

return M
