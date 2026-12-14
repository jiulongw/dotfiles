return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    config = function()
      require("catppuccin").setup({
        transparent_background = true,
      })
    end
  },
  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
  },
  {
    "kylechui/nvim-surround",
    version = "^3.0.0",
    event = "VeryLazy",
    config = function()
      require("nvim-surround").setup({})
    end
  },
  {
    "nvim-telescope/telescope.nvim",
    cmd = "Telescope",
    dependencies = {
      { "nvim-lua/plenary.nvim", branch = "master" },
    },
    config = function()
      local telescope = require("telescope")
      local actions = require("telescope.actions")
      telescope.setup({
        defaults = {
          mappings = {
            i = {
              ["<esc>"] = actions.close,
              ["<C-q>"] = actions.smart_send_to_qflist + actions.open_qflist,
            },
          },
        },
      })
    end,
  },
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
    keys = {
      {
        "<leader>?",
        function()
          require("which-key").show({ global = false })
        end,
        desc = "Buffer Local Keymaps (which-key)",
      },
    },
  },
  "mbbill/undotree",
  {
    "tpope/vim-fugitive",
    cmd = {
      "G", "Git", "Gcd", "Glcd", "Ggrep", "Glgrep", "Gclog", "GcLog", "Gllog", "GlLog",
      "Ge", "Gedit", "Gpedit", "Gsplit", "Gvsplit", "Gtabedit", "Gdrop", "Gr", "Gread",
      "Gdiffsplit", "Ghdiffsplit", "Gvdiffsplit", "Gw", "Gwrite", "Gwq",
      "GRemove", "GUnlink", "GDelete", "GMove", "GRename", "GBrowse",
    },
  },
}
