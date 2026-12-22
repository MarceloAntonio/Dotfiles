-- Cores do tema atual do kitty (~/.config/kitty/current-theme.conf) via mini.base16
local function kitty_theme()
  local function mix(a, b, t)
    local out = "#"
    for i = 2, 6, 2 do
      local x, y = tonumber(a:sub(i, i + 1), 16), tonumber(b:sub(i, i + 1), 16)
      out = out .. string.format("%02x", math.floor(x + (y - x) * t + 0.5))
    end
    return out
  end
  local c = {}
  for line in io.lines(vim.fn.expand("~/.config/kitty/current-theme.conf")) do
    local k, v = line:match("^(%S+)%s+(#%x%x%x%x%x%x)")
    if k then c[k] = v end
  end
  local bg, fg = c.background, c.foreground
  require("mini.base16").setup({
    palette = {
      base00 = bg, base01 = mix(bg, c.color0, 0.5), base02 = c.color0, base03 = c.color8,
      base04 = mix(c.color8, fg, 0.5), base05 = fg, base06 = c.color7, base07 = c.color15,
      base08 = c.color1, base09 = c.color9, base0A = c.color3, base0B = c.color2,
      base0C = c.color6, base0D = c.color4, base0E = c.color5, base0F = c.color13,
    },
  })
  -- fundo transparente: o background_opacity do kitty continua valendo
  for _, g in ipairs({ "Normal", "NormalNC", "SignColumn", "LineNr", "EndOfBuffer" }) do
    vim.api.nvim_set_hl(0, g, vim.tbl_extend("force", vim.api.nvim_get_hl(0, { name = g }), { bg = "NONE" }))
  end
  vim.g.colors_name = "kitty"
end

-- Explorer liga/desliga (Ctrl+B)
local function explorer()
  local open = Snacks.picker.get({ source = "explorer" })[1]
  if open then open:close() else Snacks.explorer() end
end

local function hint(label, keys)
  return { align = "center", text = {
    { label, hl = "SnacksDashboardDesc", width = 26 },
    { keys, hl = "SnacksDashboardKey", width = 18, align = "right" },
  } }
end

local term = { win = { height = 15, wo = { winbar = "" } } }

return {
  {
    "echasnovski/mini.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      kitty_theme()
      vim.api.nvim_create_autocmd("FocusGained", { callback = kitty_theme }) -- trocou o tema do kitty
      require("mini.icons").setup()
      require("mini.pairs").setup()
      require("mini.tabline").setup({ set_vim_settings = false })
      -- abas só aparecem com algum arquivo aberto (some na tela inicial e no buffer vazio)
      vim.api.nvim_create_autocmd({ "BufEnter", "BufAdd", "BufDelete", "BufFilePost" }, {
        callback = vim.schedule_wrap(function()
          local named = vim.tbl_filter(function(b)
            return vim.bo[b].buflisted and vim.api.nvim_buf_get_name(b) ~= ""
          end, vim.api.nvim_list_bufs())
          vim.o.showtabline = #named > 0 and 2 or 0
        end),
      })
    end,
  },

  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 1000,
    keys = {
      { "<C-p>", function() Snacks.picker.files() end, mode = { "n", "i" }, desc = "Buscar arquivos" },
      { "<C-r>", function() Snacks.picker.recent() end, mode = { "n", "i" }, desc = "Recentes" },
      { "<C-S-p>", function() Snacks.picker.commands() end, mode = { "n", "i" }, desc = "Paleta de comandos" },
      { "<C-S-f>", function() Snacks.picker.grep() end, mode = { "n", "i" }, desc = "Buscar texto no projeto" },
      { "<C-b>", explorer, mode = { "n", "i" }, desc = "Explorer" },
      { "<C-S-e>", explorer, mode = { "n", "i" }, desc = "Explorer" },
      { "<C-S-g>", function() Snacks.lazygit() end, mode = { "n", "i" }, desc = "Lazygit" },
      -- Terminal: <C-\> ou <C-`> abre/fecha embaixo; 2<C-\> abre o terminal 2
      { "<C-\\>", function() Snacks.terminal.toggle(nil, term) end, mode = { "n", "i", "t" }, desc = "Terminal" },
      { "<C-`>", function() Snacks.terminal.toggle(nil, term) end, mode = { "n", "i", "t" }, desc = "Terminal" },
    },
    opts = {
      explorer = { replace_netrw = true },
      picker = { sources = { explorer = { hidden = true, ignored = true } } },
      dashboard = {
        preset = {
          header = [[
 ███▄ ▄███▓ ██▓ ██ ▄█▀ █    ██     ██▒   █▓ ██▓ ███▄ ▄███▓
▓██▒▀█▀ ██▒▓██▒ ██▄█▒  ██  ▓██▒   ▓██░   █▒▓██▒▓██▒▀█▀ ██▒
▓██    ▓██░▒██▒▓███▄░ ▓██  ▒██░    ▓██  █▒░▒██▒▓██    ▓██░
▒██    ▒██ ░██░▓██ █▄ ▓▓█  ░██░     ▒██ █░░░██░▒██    ▒██
▒██▒   ░██▒░██░▒██▒ █▄▒▒█████▓       ▒▀█░  ░██░▒██▒   ░██▒
░ ▒░   ░  ░░▓  ▒ ▒▒ ▓▒░▒▓▒ ▒ ▒       ░ ▐░  ░▓  ░ ▒░   ░  ░
░  ░      ░ ▒ ░░ ░▒ ▒░░░▒░ ░ ░       ░ ░░   ▒ ░░  ░      ░
░      ░    ▒ ░░ ░░ ░  ░░░ ░ ░         ░░   ▒ ░░      ░
       ░    ░  ░  ░      ░              ░   ░         ░
                                       ░]],
        },
        -- só o logo e as dicas de atalho, nada selecionável (estilo boas-vindas do VSCode)
        sections = {
          { section = "header" },
          hint("Mostrar comandos", "Ctrl + Shift + P"),
          hint("Abrir arquivo", "Ctrl + P"),
          hint("Recentes", "Ctrl + R"),
          hint("Buscar texto", "Ctrl + Shift + F"),
          hint("Explorer", "Ctrl + B"),
        },
      },
    },
    config = function(_, opts)
      -- esconde o cursor na tela inicial: guicursor com um grupo de blend 100
      local normal_cursor = vim.o.guicursor
      vim.api.nvim_set_hl(0, "HiddenCursor", { blend = 100, nocombine = true })
      vim.api.nvim_create_autocmd("User", {
        pattern = { "SnacksDashboardOpened", "SnacksDashboardClosed" },
        callback = function(ev)
          vim.o.guicursor = ev.match == "SnacksDashboardOpened" and "a:HiddenCursor" or normal_cursor
        end,
      })
      require("snacks").setup(opts)
      -- `nvim arquivo.txt` já abre com o explorer do lado, cursor no arquivo
      vim.api.nvim_create_autocmd("VimEnter", {
        callback = function()
          local stat = vim.fn.argc() == 1 and vim.uv.fs_stat(vim.fn.argv(0))
          if stat and stat.type == "file" then
            Snacks.explorer({ enter = false })
          end
        end,
      })
    end,
  },

  {
    "lewis6991/gitsigns.nvim",
    event = "BufReadPre",
    opts = {},
  },

  {
    "nvim-treesitter/nvim-treesitter",
    lazy = false,
    build = function()
      require("nvim-treesitter").install({
        "c", "lua", "vim", "vimdoc", "query", "bash", "json", "markdown",
        "python", "javascript", "typescript", "tsx", "html", "css",
      })
    end,
    config = function()
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(args) pcall(vim.treesitter.start, args.buf) end,
      })
    end,
  },

  {
    "neovim/nvim-lspconfig",
    dependencies = { "mason-org/mason.nvim", "mason-org/mason-lspconfig.nvim" },
    config = function()
      require("mason").setup()
      -- mason-lspconfig dá vim.lsp.enable() em tudo que estiver instalado
      require("mason-lspconfig").setup({
        ensure_installed = { "lua_ls", "pyright", "ruff", "ts_ls", "clangd", "html", "cssls" },
      })
    end,
  },
}
