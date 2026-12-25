local opt = vim.opt -- for conciseness

opt.fillchars = { eob = " ", diff = "╱" }
-- line numbers
opt.relativenumber = true -- show relative line numbers
opt.smoothscroll = true -- smooth scrolling

opt.backup = false
opt.backupcopy = "yes"
opt.number = true -- shows absolute line number on cursor line (when relative number is on)

opt.undodir = os.getenv("HOME") .. "/.vim/undodir"
opt.undofile = true

opt.modeline = false -- don't show modelines

-- tabs & indentation
opt.tabstop = 2 -- 2 spaces for tabs (prettier default)
opt.shiftwidth = 2 -- 2 spaces for indent width
opt.expandtab = true -- expand tab to spaces
opt.autoindent = true -- copy indent from current line when starting new one

-- line wrapping
opt.wrap = true -- wrap long lines
opt.linebreak = true -- ...at word boundaries
opt.breakindent = true -- ...keeping the indent

-- search settings
opt.ignorecase = true -- ignore case when searching
opt.smartcase = true -- if you include mixed case in your search, assumes you want case-sensitive

-- cursor line
opt.cursorline = true -- highlight the current cursor line

-- appearance

-- turn on termguicolors for nightfly colorscheme to work
-- (have to use iterm2 or any other true color terminal)
opt.termguicolors = true
opt.background = "dark" -- colorschemes that can be light or dark will be made dark
opt.signcolumn = "yes" -- show sign column so that text doesn't shift

opt.updatetime = 250

-- backspace
opt.backspace = "indent,eol,start" -- allow backspace on indent, end of line or insert mode start position

-- clipboard
opt.clipboard:append("unnamedplus") -- use system clipboard as default register

-- On a headless box (remote VPS: no Wayland/X, so no wl-copy/xclip) there is
-- nothing for "unnamedplus" to talk to and yanks silently go nowhere. Route the
-- + register through OSC 52 so the *terminal* does the copying — herdr forwards
-- OSC 52 from a pane to the local client's clipboard.
-- Neovim only auto-enables this when $SSH_TTY is set, which herdr panes don't inherit.
if vim.env.WAYLAND_DISPLAY == nil and vim.env.DISPLAY == nil then
	local osc52 = require("vim.ui.clipboard.osc52")
	-- Most terminals refuse OSC 52 *reads*, so paste from the last yank rather
	-- than querying the terminal (which would stall and return nothing).
	local function paste()
		return vim.split(vim.fn.getreg("") or "", "\n")
	end
	vim.g.clipboard = {
		name = "OSC 52",
		copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("+") },
		paste = { ["+"] = paste, ["*"] = paste },
	}
end

-- reviewing and investigating
opt.jumpoptions = "view" -- <C-o>/<C-i> restore the scroll position too, not just the line
opt.diffopt:append("algorithm:histogram") -- diffs that follow how code was really edited
opt.inccommand = "split" -- preview every :s match before running it
opt.confirm = true -- ask to save instead of refusing to quit
opt.virtualedit = "block" -- block selections can extend past the end of a line

-- split windows
opt.splitright = true -- split vertical window to the right
opt.splitbelow = true -- split horizontal window to the bottom

-- opt.iskeyword:append("-") -- consider string-string as whole word
opt.whichwrap:append("<,>,[,],h,l")

opt.scrolloff = 8

opt.guicursor = {
	"n-v-c:block",
	"i-ci-ve:ver25",
	"r-cr:hor20",
	"o:hor25",
	"a:blinkwait700-blinkoff400-blinkon250",
}

-- nvim-tree replaces netrw; must be set before plugins load
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- views can only be fully collapsed with the global statusline
vim.opt.laststatus = 3
-- Default splitting will cause your main splits to jump when opening an edgebar.
-- To prevent this, set `splitkeep` to either `screen` or `topline`.
vim.opt.splitkeep = "screen"
