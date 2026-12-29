return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = {
    filesystem = {
      filtered_items = {
        visible = true, -- show hidden/ignored files by default (dimmed); H toggles inside the tree
        hide_dotfiles = false, -- show dotfiles by default (H toggles inside the tree)
        never_show = { ".git", ".DS_Store" },
      },
    },
  },
}
