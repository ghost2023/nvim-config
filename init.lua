-- Fallback tools (C compiler, mermaid renderer) for machines that lack them.
-- Added at the end of PATH, so anything really installed takes priority.
vim.env.PATH = vim.env.PATH .. ":" .. vim.fn.stdpath("config") .. "/bin"

require("ghost.core")
require("ghost.lazy")
require("ghost.pager")
