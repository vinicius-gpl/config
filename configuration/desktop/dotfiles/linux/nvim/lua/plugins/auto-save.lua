return {
  "okuuva/auto-save.nvim",
  event = { "InsertLeave", "TextChanged", "BufLeave", "FocusLost" },
  keys = {
    { "<leader>uS", "<cmd>ASToggle<cr>", desc = "Toggle auto-save" },
  },
  opts = {
    trigger_events = {
      immediate_save = { "BufLeave", "FocusLost" },
      defer_save = { "InsertLeave", "TextChanged" },
      cancel_deferred_save = { "InsertEnter" },
    },
    debounce_delay = 1000, -- ms
    condition = function(buf)
      local bo = vim.bo[buf]
      if bo.buftype ~= "" or not bo.modifiable or bo.readonly then
        return false
      end
      if vim.api.nvim_buf_get_name(buf) == "" then
        return false
      end
      local excluded = { "neo-tree", "oil", "gitcommit", "gitrebase", "TelescopePrompt", "lazy", "mason" }
      return not vim.tbl_contains(excluded, bo.filetype)
    end,
  },
}
