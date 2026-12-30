-- Search with ripgrep and show the results in the quickfix window
--  - `:Rg [options] {pattern} [paths]` or `<leader>s` for the prompt
--  - without a pattern, search for the word under the cursor
--  - `<leader>s` in visual mode searches for the selected text
local map = vim.keymap.set

local function show_results(query)
  if #vim.fn.getqflist() > 0 then
    vim.cmd("botright copen")
  else
    vim.cmd("cclose")
    vim.notify("No match found for " .. query)
  end
end

-- Search for exact text; runs rg without a shell, so nothing needs escaping
local function rg_literal(text)
  if text == "" then
    return
  end
  local cmd = { "rg", "--vimgrep", "--fixed-strings", "--", text, "./" }
  vim.fn.setqflist({}, " ", {
    title = "Rg " .. text,
    lines = vim.fn.systemlist(cmd),
    efm = vim.o.grepformat,
  })
  show_results(text)
end

-- :Rg [options] {pattern} [paths], or the word under the cursor if empty
vim.api.nvim_create_user_command("Rg", function(cmd)
  if cmd.args == "" then
    rg_literal(vim.fn.expand("<cword>"))
    return
  end
  -- `|` would otherwise end the :grep command
  vim.cmd("silent grep! " .. vim.fn.escape(cmd.args, "|"))
  show_results(cmd.args)
end, { nargs = "*", complete = "file", desc = "RipGrep search" })

map("n", "<leader>s", ":Rg<space>", { desc = "RipGrep search" })
map("x", "<leader>s", function()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  vim.cmd.normal({ "\27", bang = true }) -- leave visual mode
  if #lines > 1 then
    vim.notify("Rg: select text within a single line")
    return
  end
  rg_literal(lines[1])
end, { desc = "RipGrep search for selection" })
