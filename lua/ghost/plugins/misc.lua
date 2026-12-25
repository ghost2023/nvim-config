return {
  {
    "echasnovski/mini.pairs",
    version = "*",
    opts = {
      modes = { insert = true, command = true, terminal = false },
      -- skip autopair when next character is one of these
      skip_next = [=[[%w%%%'%[%"%.%`%$]]=],
      -- skip autopair when the cursor is inside these treesitter nodes
      skip_ts = { "string" },
      -- skip autopair when next character is closing pair
      -- and there are more closing pairs than opening pairs
      skip_unbalanced = true,
      -- better deal with markdown code blocks
      markdown = true,
    },
  },
  {
    "moll/vim-bbye",
    cmd = { "Bwipeout", "Bdelete" },
  },
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    cmd = "ToggleTerm",
    -- opts = {
    -- },
    config = function()
      require("toggleterm").setup({
        float_opts = {

          width = vim.o.columns - 2,
          height = vim.o.lines - 3,
        },
      })
    end,
  },
  {
    "karb94/neoscroll.nvim",
    event = "VeryLazy",
    -- Every animation frame is a full redraw sent over the network, so skip it on servers.
    cond = not (vim.env.SSH_CONNECTION or vim.env.SSH_TTY),
    opts = {
      easing = "quadratic",
      duration_multiplier = 0.8,
    },
  },
  {
    "folke/lazydev.nvim",
    ft = "lua", -- only load on lua files
    opts = {
      library = {
        -- See the configuration section for more details
        -- Load luvit types when the `vim.uv` word is found
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },
  {
    "folke/persistence.nvim",
    event = "BufReadPre", -- this will only start session saving when an actual file was opened
    config = function()
      require("persistence").setup({})
      vim.api.nvim_create_autocmd("User", {
        pattern = "PersistenceSavePre",
        callback = function()
          -- If the tree is open, close it
          if require("nvim-tree.view").is_visible() then
            require("nvim-tree.view").close()
          end
        end,
      })
    end,
  },
  {
    "kdheepak/lazygit.nvim",
    lazy = true,
    cmd = {
      "LazyGit",
      "LazyGitConfig",
      "LazyGitCurrentFile",
      "LazyGitFilter",
      "LazyGitFilterCurrentFile",
    },
    config = function()
      vim.g.lazygit_floating_window_border_chars = { "", "", "", "", "", "", "", "" }
      vim.g.lazygit_floating_window_scaling_factor = 1
    end,
    -- setting the keybinding for LazyGit with 'keys' is recommended in
    -- order to load the plugin when the command is run for the first time
    keys = {
      {
        "<leader>lg",
        function()
          require("ghost.repo-picker").lazygit()
        end,
        desc = "LazyGit (pick repo if cwd isn't one)",
      },
    },
  },
  {
    "folke/trouble.nvim",
    opts = function()
      return { modes = { outline = require("ghost.outline").mode } }
    end,
    cmd = "Trouble",
  },
  {
    "folke/noice.nvim",
    event = "VeryLazy",
    dependencies = {
      -- if you lazy-load any plugin below, make sure to add proper `module="..."` entries
      "MunifTanjim/nui.nvim",
      -- OPTIONAL:
      --   `nvim-notify` is only needed, if you want to use the notification view.
      --   If not available, we use `mini` as the fallback
      {
        "rcarriga/nvim-notify",
        config = function()
          require("notify").setup({
            background_colour = "#000000",
            top_down = false,
          })
        end,
      },
    },
    config = function()
      require("noice").setup({
        lsp = {
          -- override markdown rendering so that other plugins use **Treesitter**
          override = {
            ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
            ["vim.lsp.util.stylize_markdown"] = true,
          },
        },
        -- you can enable a preset for easier configuration
        presets = {
          bottom_search = true,    -- use a classic bottom cmdline for search
          command_palette = true,  -- position the cmdline and popupmenu together
          long_message_to_split = true, -- long messages will be sent to a split
          inc_rename = false,      -- enables an input dialog for inc-rename.nvim
          lsp_doc_border = false,  -- add a border to hover docs and signature help
        },
      })
    end,
  },
}
