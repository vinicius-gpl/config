-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Garante que os shims do mise (go, gopls, node...) estejam no PATH do nvim
local mise_shims = vim.fn.expand("~/.local/share/mise/shims")
if not vim.env.PATH:find(mise_shims, 1, true) then
  vim.env.PATH = mise_shims .. ":" .. vim.env.PATH
end
