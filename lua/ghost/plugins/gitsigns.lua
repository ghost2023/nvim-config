return {
	"lewis6991/gitsigns.nvim",
	event = "VeryLazy",
	config = function()
		local gs = require("gitsigns")
		gs.setup({
			current_line_blame_opts = { delay = 300 },
		})

		local function map(mode, lhs, rhs, desc)
			vim.keymap.set(mode, lhs, rhs, { desc = desc })
		end
		local function selection()
			return { vim.fn.line("."), vim.fn.line("v") }
		end

		map("n", "]g", function()
			gs.nav_hunk("next", { wrap = true })
		end, "Next git hunk")
		map("n", "[g", function()
			gs.nav_hunk("prev", { wrap = true })
		end, "Previous git hunk")

		map("n", "<leader>gs", gs.stage_hunk, "Stage hunk (again to unstage)")
		map("n", "<leader>gr", gs.reset_hunk, "Discard hunk")
		map("x", "<leader>gs", function()
			gs.stage_hunk(selection())
		end, "Stage selected lines")
		map("x", "<leader>gr", function()
			gs.reset_hunk(selection())
		end, "Discard selected lines")
		map("n", "<leader>gS", gs.stage_buffer, "Stage whole file")
		map("n", "<leader>gp", gs.preview_hunk_inline, "Preview git hunk")
		map("n", "<leader>gq", function()
			gs.setqflist("all")
		end, "All changed hunks to quickfix")
		map({ "o", "x" }, "ih", gs.select_hunk, "Git hunk")

		-- blame (replaces git-blame.nvim)
		map("n", "<leader>gb", function()
			gs.blame_line({ full = true })
		end, "Who changed this line, and why")
		map("n", "<leader>gB", gs.blame, "Blame whole file")
		map("n", "<leader>tb", gs.toggle_current_line_blame, "Toggle blame at end of line")
	end,
}
