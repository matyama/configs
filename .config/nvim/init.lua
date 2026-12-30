-- Change <leader> from '/' to '<Space>'
vim.g.mapleader = " "
vim.keymap.set("n", "<Space>", "<Nop>", { silent = true })

require("options")
require("mappings")
require("ripgrep")

-------------------------------------------------------------------------------
-- Configuring diagnostics
-------------------------------------------------------------------------------
vim.diagnostic.config({
  virtual_text = true,
  virtual_lines = false,
  update_in_insert = true,
  jump = {
    -- Show the diagnostic in a floating window after vim.diagnostic.jump()
    on_jump = function(diagnostic, bufnr)
      if not diagnostic then
        return
      end
      vim.diagnostic.open_float({
        bufnr = bufnr,
        scope = "cursor",
        focus = false,
      })
    end,
  },
})

-- Setup plugin manager (https://github.com/folke/lazy.nvim)
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- latest stable release
    lazypath,
  })
end

vim.opt.rtp:prepend(lazypath)

-- Auto-discover and setup plugins
-- https://github.com/folke/lazy.nvim/#-structuring-your-plugins
require("lazy").setup("plugins")

require("autocmds")
