-- VSCode-style keymaps.
-- Each row: { mode, key, action, description, extra options (optional) }
-- Ctrl+W stays as the nvim window prefix; use <leader>bd to close a buffer.

local function fzf(fn)
  return function() require("fzf-lua")[fn]() end
end

local function register(list)
  for _, map in ipairs(list) do
    local opts = vim.tbl_extend("force", { desc = map[4] }, map[5] or {})
    vim.keymap.set(map[1], map[2], map[3], opts)
  end
end

-- ── Terminal ───────────────────────────────────────────
local terminal = {
  { "n", "<leader>ft", "<cmd>ToggleTerm<CR>", "Open terminal" },
  { { "n", "i", "t" }, "<C-`>", "<cmd>ToggleTerm<CR>", "Toggle terminal" },
  { { "n", "i", "t" }, "<A-t>", "<cmd>ToggleTerm<CR>", "Toggle terminal" },
}

-- ── Copy/paste in visual mode ──────────────────────────
-- For block visual mode, use Ctrl+Q.
local clipboard = {
  { "v", "<C-c>", "y", "Copy", { silent = true } },
  { "v", "<C-v>", "p", "Paste", { silent = true } },
}

-- ── Files and navigation ───────────────────────────────
local navigation = {
  { "n", "<C-p>", fzf("files"), "Find file" },
  { "n", "<C-S-f>", fzf("live_grep"), "Grep in project" },
  { { "n", "i" }, "<C-S-p>", fzf("commands"), "Command palette" },
  { "n", "<C-b>", "<cmd>Neotree toggle<CR>", "Explorer" },
  { "n", "<C-Tab>", "<cmd>bnext<CR>", "Next buffer" },
  { "n", "<C-S-Tab>", "<cmd>bprevious<CR>", "Previous buffer" },
  {
    "n",
    "<C-g>",
    function()
      vim.ui.input({ prompt = "Go to line: " }, function(line)
        if line and tonumber(line) then
          vim.cmd(line)
        end
      end)
    end,
    "Go to line",
  },
}

-- ── Editing ────────────────────────────────────────────
local editing = {
  { { "n", "v", "i" }, "<C-s>", "<cmd>w<CR>", "Save" },

  -- Move line
  { "n", "<A-Up>", "<cmd>m .-2<CR>==", "Move line up" },
  { "n", "<A-Down>", "<cmd>m .+1<CR>==", "Move line down" },
  { "i", "<A-Up>", "<Esc><cmd>m .-2<CR>==gi", "Move line up" },
  { "i", "<A-Down>", "<Esc><cmd>m .+1<CR>==gi", "Move line down" },
  { "v", "<A-Up>", ":m '<-2<CR>gv=gv", "Move selection up", { silent = true } },
  { "v", "<A-Down>", ":m '>+1<CR>gv=gv", "Move selection down", { silent = true } },

  -- Duplicate line
  { "n", "<A-S-Down>", "<cmd>t.<CR>", "Duplicate line down" },
  { "n", "<A-S-Up>", "<cmd>t.-1<CR>", "Duplicate line up" },
  { "i", "<A-S-Down>", "<Esc><cmd>t.<CR>gi", "Duplicate line down" },
  { "i", "<A-S-Up>", "<Esc><cmd>t.-1<CR>gi", "Duplicate line up" },

  -- Delete line (without polluting the register)
  { { "n", "i" }, "<C-S-k>", '<cmd>normal! "_dd<CR>', "Delete line" },

  -- Undo/redo in insert mode
  { "i", "<C-z>", "<cmd>undo<CR>", "Undo" },
  { "i", "<C-y>", "<cmd>redo<CR>", "Redo" },
}

-- Comment: Ctrl+/ arrives as <C-_> in many terminals, so we map both.
for _, key in ipairs({ "<C-/>", "<C-_>" }) do
  vim.list_extend(editing, {
    { "n", key, "gcc", "Comment line", { remap = true } },
    { "v", key, "gc", "Comment selection", { remap = true } },
    { "i", key, "<Esc>gcca", "Comment line", { remap = true } },
  })
end

-- ── Code (LSP) ─────────────────────────────────────────
local lsp = {
  { "n", "<F12>", vim.lsp.buf.definition, "Go to definition" },
  { "n", "<S-F12>", vim.lsp.buf.references, "References" },
  { { "n", "v" }, "<C-.>", vim.lsp.buf.code_action, "Code actions" },
  {
    { "n", "v" },
    "<A-S-f>",
    function() LazyVim.format({ force = true }) end,
    "Format",
  },
  {
    "n",
    "<F2>",
    function() return ":IncRename " .. vim.fn.expand("<cword>") end,
    "Rename symbol",
    { expr = true },
  },
}

for _, group in ipairs({ terminal, clipboard, navigation, editing, lsp }) do
  register(group)
end
