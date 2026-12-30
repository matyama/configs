return {
  -- Base16 and base24 colors (https://github.com/tinted-theming/tinted-nvim)
  {
    "tinted-theming/tinted-nvim",
    lazy = false, -- load at start
    priority = 1000, -- load first
    -- NOTE: no custom `config`, lazy.nvim then calls `setup(opts)`
    opts = {
      -- Fallback scheme (used when selector cannot resolve a scheme).
      default_scheme = "base16-gruvbox-dark-hard",
      -- Compile the scheme for faster startup.
      -- NOTE: run `:TintedNvimClearCache` after changing highlights below
      compile = true,
      -- Follow the scheme set by `tinty apply` (including live reload)
      selector = {
        enabled = true,
        mode = "file",
        watch = true,
      },
      highlights = {
        integrations = {
          telescope = false,
          notify = false,
          cmp = true,
          blink = false,
          dapui = false,
          lualine = false,
          snacks = false,
        },
        -- NOTE: These overrides keep a close match to tinted-vim, except for the
        -- comments and argument highlighting, which are custom.
        overrides = function(p)
          return {
            -- Syntax
            -- Make comments more prominent
            Comment = { link = "Boolean" },
            SpecialComment = { fg = p.base0A, italic = true }, -- e.g. Rust doc comments
            Character = { fg = p.base0C },
            Define = { fg = p.base0C },
            Delimiter = { fg = p.base05 },
            Error = { fg = p.base08, bold = true },
            Exception = { fg = p.base0E },
            Identifier = { fg = p.base05 },
            Include = { fg = p.base0C },
            Keyword = { link = "Statement" },
            Label = { fg = p.base0E },
            Macro = { fg = p.base0C },
            Operator = { fg = p.base0C },
            PreProc = { fg = p.base0C },
            Repeat = { fg = p.base0E },
            SpecialChar = { fg = p.base0A },
            Statement = { fg = p.base0E, bold = true },
            String = { fg = p.base0B, italic = true },
            Structure = { fg = p.base0A },
            Tag = { fg = p.base09 },
            Todo = { fg = p.base0C },
            Underlined = { underline = true },

            -- Treesitter
            ["@attribute"] = { link = "Special" },
            ["@character"] = { link = "Character" },
            ["@character.special"] = { link = "SpecialChar" },
            ["@comment.note"] = { fg = p.base0D, italic = true },
            ["@constructor"] = { fg = p.base0D, bold = true },
            ["@function.macro"] = { link = "Macro" },
            ["@keyword.import"] = { fg = p.base0E, italic = true },
            ["@keyword.operator"] = { link = "Operator" },
            ["@label"] = { link = "Tag" },
            ["@markup.link"] = { fg = p.base08 },
            ["@markup.link.label"] = { link = "@markup.link" },
            ["@markup.link.url"] = { link = "Identifier" },
            ["@markup.quote"] = { link = "String" },
            ["@markup.raw"] = { fg = p.base04 },
            ["@markup.raw.block"] = { link = "Identifier" },
            ["@namespace"] = { link = "Identifier" },
            ["@module"] = { link = "Identifier" },
            ["@module.builtin"] = { fg = p.base05, italic = true },
            ["@operator"] = { link = "Operator" },
            ["@property"] = { link = "@variable.member" },
            ["@punctuation.delimiter"] = { link = "Delimiter" },
            ["@punctuation.special"] = { link = "Special" },
            ["@string"] = { link = "String" },
            ["@string.escape"] = { link = "SpecialComment" },
            ["@string.regexp"] = { link = "SpecialComment" },
            ["@string.special"] = { link = "SpecialComment" },
            ["@string.special.path"] = { fg = p.base0D, italic = true },
            ["@string.special.url"] = { fg = p.base08, italic = true },
            ["@tag"] = { link = "Tag" },
            ["@variable.member"] = { fg = p.base04 },

            -- Floating windows and completion menu
            NormalFloat = { fg = p.base06, bg = p.base01 },
            FloatBorder = { fg = p.base06, bg = p.base01 },
            FloatFooter = { link = "FloatTitle" },
            Pmenu = { fg = p.base05, bg = p.base01 },
            PmenuSel = { fg = p.base06, bg = p.base02 },
            PmenuBorder = { link = "Pmenu" },
            PmenuMatch = { fg = p.base0C },
            PmenuMatchSel = { fg = p.base0C, bg = p.base02 },
            PmenuSbar = { bg = p.base03 },
            PmenuThumb = { bg = p.base04 },

            CmpItemAbbr = { fg = p.base05 },
            CmpItemAbbrDeprecated = { strikethrough = true },
            CmpItemAbbrMatch = { link = "PmenuMatch" },
            CmpItemAbbrMatchFuzzy = { link = "PmenuMatch" },
            CmpItemMenu = { fg = p.base05 },
            CmpItemKind = { link = "Special" },
            CmpItemKindColor = { link = "Keyword" },
            CmpItemKindConstructor = { link = "@constructor" },
            CmpItemKindEnumMember = { link = "Constant" },
            CmpItemKindField = { link = "@property" },
            CmpItemKindFile = { link = "@string.special.path" },
            CmpItemKindFolder = { link = "@string.special.path" },
            CmpItemKindKeyword = { link = "Keyword" },
            CmpItemKindOperator = { link = "Operator" },
            CmpItemKindProperty = { link = "@property" },
            CmpItemKindReference = { link = "Identifier" },
            CmpItemKindSnippet = { link = "String" },
            CmpItemKindText = { link = "String" },
            CmpItemKindTypeParameter = { link = "Identifier" },
            CmpItemKindUnit = { link = "Identifier" },
            CmpItemKindVariable = { link = "Identifier" },

            -- Diagnostics
            DiagnosticInfo = { fg = p.base0C },
            DiagnosticUnderlineInfo = { sp = p.base0C, underline = true },
            DiagnosticFloatingError = { fg = p.base08, bg = p.base01 },
            DiagnosticFloatingWarn = { fg = p.base09, bg = p.base01 },
            DiagnosticFloatingInfo = { fg = p.base0C, bg = p.base01 },
            DiagnosticFloatingHint = { fg = p.base0D, bg = p.base01 },
            DiagnosticFloatingOk = { fg = p.base0B, bg = p.base01 },

            -- LSP
            LspCodeLens = { link = "NonText" },
            LspInlayHint = { link = "NonText" },
            LspReferenceText = { link = "Search" },
            LspReferenceRead = { fg = p.base01, bg = p.base0B },
            LspReferenceWrite = { fg = p.base01, bg = p.base08 },
            -- Highlight current arguments
            LspSignatureActiveParameter = { fg = p.base05, bg = p.base01, bold = true },

            -- Editor UI
            CurSearch = { fg = p.base00, bg = p.base0B },
            IncSearch = { link = "CurSearch" },
            CursorLine = { bg = p.base01 },
            CursorLineNr = { fg = p.base04, bold = true },
            EndOfBuffer = { fg = p.base00 },
            FoldColumn = { fg = p.base03 },
            Folded = { fg = p.base0A },
            LineNr = { fg = p.base03 },
            MatchParen = { fg = p.base06, bold = true },
            MatchWord = { fg = p.base0B, bg = p.base01, underline = true },
            ModeMsg = { fg = p.base05 },
            NonText = { fg = p.base03 },
            QuickFixLine = { bg = p.base01 },
            SignColumn = { fg = p.base03 },
            StatusLine = { fg = p.base04, bg = p.base01 },
            StatusLineNC = { fg = p.base03, bg = p.base01 },
            TabLineFill = { link = "StatusLine" },
            TabLineSel = { fg = p.base01, bg = p.base04 },
            Visual = { bg = p.base02 },
            WildMenu = { fg = p.base00, bg = p.base05 },
            WinBar = { link = "StatusLine" },
            WinBarNC = { link = "StatusLineNC" },
            WinSeparator = { fg = p.base01 },

            -- Diff and spelling
            Added = { fg = p.base0B, italic = true },
            Changed = { fg = p.base0D, italic = true },
            Removed = { fg = p.base08, italic = true },
            -- vim-polyglot links these to unrelated syntax groups
            diffAdded = { link = "Added" },
            diffChanged = { link = "Changed" },
            diffRemoved = { link = "Removed" },
            SpellBad = { sp = p.base08, undercurl = true },
            SpellCap = { sp = p.base0D, undercurl = true },
            SpellLocal = { sp = p.base0C, undercurl = true },
            SpellRare = { sp = p.base0E, undercurl = true },
          }
        end,
      },
    },
  },
}
