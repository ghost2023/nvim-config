-- Reviewing what agents changed: side-by-side diffs that update live,
-- comments on any line, and one key to send them all back to an agent.
return {
	{
		"esmuellert/codediff.nvim",
		cmd = "CodeDiff",
		opts = {
			diff = {
				compute_moves = true, -- show moved code as moved, not as deleted + added
				cycle_hunks_across_files = true, -- ]c carries on into the next file
			},
			explorer = {
				view_mode = "tree",
				line_stats = { enabled = true, count_untracked = true },
			},
			keymaps = {
				view = {
					-- same keys as in a normal buffer (see gitsigns.lua)
					stage_hunk = "<leader>gs",
					unstage_hunk = "<leader>gu",
					discard_hunk = "<leader>gr",
				},
			},
		},
	},
	{
		"georgeguimaraes/review.nvim",
		version = "*",
		event = "VeryLazy", -- so notes from earlier sessions show up when a file opens
		dependencies = { "esmuellert/codediff.nvim", "MunifTanjim/nui.nvim" },
		opts = {},
		config = function(_, opts)
			require("review").setup(opts)
			-- `S` in a review sends to sidekick.nvim by default; send to a herdr agent instead.
			require("review.export").to_sidekick = function()
				require("ghost.agent").send_review()
			end
		end,
		keys = {
			{
				"<leader>gd",
				function()
					require("ghost.repo-picker").review()
				end,
				desc = "Review uncommitted changes",
			},
			{ "<leader>gD", "<cmd>Review branch<CR>", desc = "Review a branch against main" },
			{ "<leader>gc", "<cmd>Review commits<CR>", desc = "Review recent commits" },
			{ "<leader>gh", "<cmd>CodeDiff history %<CR>", desc = "History of this file" },
			{ "<leader>gh", ":CodeDiff history<CR>", mode = "x", desc = "History of these lines" },

			-- `:` (not <cmd>) so a visual selection becomes a range note
			{ "<leader>an", ":Review note<CR>", mode = { "n", "x" }, silent = true, desc = "Add a note here" },
			{ "<leader>ae", "<cmd>Review edit<CR>", desc = "Edit the note here" },
			{ "<leader>ad", "<cmd>Review delete<CR>", desc = "Delete the note here" },
			{ "<leader>al", "<cmd>Review list<CR>", desc = "List all notes" },
			{
				"<leader>as",
				function()
					require("ghost.agent").send_review()
				end,
				desc = "Send all notes to an agent",
			},
			{
				"<leader>aa",
				function()
					require("ghost.agent").ask()
				end,
				mode = { "n", "x" },
				desc = "Ask an agent about this code",
			},
		},
	},
}
