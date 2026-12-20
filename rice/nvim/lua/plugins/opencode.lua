return {
  "sudo-tee/opencode.nvim",
  dependencies = {
    -- Optional picker (falls back to vim.ui.select if none is installed):
    -- "folke/snacks.nvim",
    -- "nvim-telescope/telescope.nvim",
    -- "ibhagwan/fzf-lua",

    -- Optional completion integration (falls back to built-in completion):
    -- "saghen/blink.cmp",
    -- "hrsh7th/nvim-cmp",

    {
      "MeanderingProgrammer/render-markdown.nvim",
      opts = {
        anti_conceal = { enabled = false },
        file_types = { "markdown", "opencode_output" },
      },
      ft = { "markdown", "opencode_output" },
    },
  },
  opts = {
    -- Uses the `opencode` CLI from $PATH by default (server is auto-detected).
    -- All options: https://github.com/sudo-tee/opencode.nvim/blob/main/docs/configuration.md
    -- In Neovim: :help opencode.nvim
  },
}
