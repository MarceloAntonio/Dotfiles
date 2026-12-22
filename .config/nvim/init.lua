-- nvim estilo VSCode: sem modos (arquivo sempre no modo de digitação) + atalhos do VSCode. Plugins em lua/plugins.lua.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Opções ---------------------------------------------------------------------
local o = vim.opt
o.mouse = "a"
o.clipboard = "unnamedplus"
o.number = true
o.fillchars = { eob = " " } -- sem os ~ nas linhas vazias depois do fim do arquivo
o.signcolumn = "yes"
o.laststatus = 0 -- sem statusline
o.tabstop = 2
o.shiftwidth = 2
o.expandtab = true
o.smartindent = true
o.autowriteall = true

-- Shift + setas seleciona (digitar substitui a seleção), seta sem Shift cancela
o.keymodel = "startsel,stopsel"
o.selectmode = "mouse,key" -- seleção com mouse ou Shift+setas: digitar substitui
o.selection = "exclusive" -- seleção termina antes do cursor, como no VSCode
o.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50,a:blinkwait700-blinkoff400-blinkon250-Cursor/lCursor"

-- Autocompletar nativo (0.12): LSP primeiro, depois palavras dos buffers
o.autocomplete = true
o.complete = "o,.,w,b"
o.completeopt = "menuone,noinsert,popup,fuzzy"

vim.diagnostic.config({ virtual_text = true })

-- Sem modos -----------------------------------------------------------------
-- Em buffer de arquivo, cair no modo normal (Esc, fim de seleção, abrir arquivo)
-- volta direto para a digitação. Explorer, busca, terminal e tela inicial não são afetados.
local function editing()
  return vim.bo.buftype == "" and vim.bo.modifiable and vim.fn.mode() == "n"
end
vim.api.nvim_create_autocmd({ "ModeChanged", "BufEnter" }, {
  callback = vim.schedule_wrap(function()
    if editing() then vim.cmd.startinsert() end
  end),
})

-- Atalhos --------------------------------------------------------------------
local map = vim.keymap.set

-- Esc só fecha a lista de sugestões; não sai da digitação
map("i", "<Esc>", function() return vim.fn.pumvisible() == 1 and "<C-e>" or "" end, { expr = true })

-- Arquivo e abas
map({ "n", "i", "v" }, "<C-s>", "<cmd>w<cr>", { desc = "Salvar" })
-- Sair (salva tudo antes por causa do autowriteall; pergunta só sobre arquivo sem nome)
map({ "n", "i", "v", "t" }, "<C-q>", "<cmd>confirm qa<cr>", { desc = "Sair" })
map("n", "<C-f>", "/", { desc = "Buscar no arquivo" })
map("i", "<C-f>", "<C-o>/", { desc = "Buscar no arquivo" })
map({ "n", "i" }, "<C-w>", function() Snacks.bufdelete() end, { desc = "Fechar aba" })
map({ "n", "i" }, "<C-PageDown>", "<cmd>bnext<cr>", { desc = "Próxima aba" })
map({ "n", "i" }, "<C-PageUp>", "<cmd>bprevious<cr>", { desc = "Aba anterior" })

-- Copiar / colar / cortar
map("n", "<C-c>", '"+yy', { desc = "Copiar linha" })
map("v", "<C-c>", '"+y', { desc = "Copiar seleção" })
map({ "n", "v" }, "<C-v>", '"+p', { desc = "Colar" })
map("i", "<C-v>", "<C-r><C-p>+", { desc = "Colar" })
map("c", "<C-v>", "<C-r>+", { desc = "Colar" })
map("i", "<C-c>", '<C-o>"+yy', { desc = "Copiar linha" })
map("n", "<C-x>", '"+dd', { desc = "Cortar linha" })
map("i", "<C-x>", '<C-o>"+dd', { desc = "Cortar linha" })
map("v", "<C-x>", '"+d', { desc = "Cortar seleção" })

-- Desfazer / refazer / selecionar tudo
map("n", "<C-z>", "u", { desc = "Desfazer" })
map("i", "<C-z>", "<C-o>u", { desc = "Desfazer" })
map("v", "<C-z>", "<Esc>u", { desc = "Desfazer" })
map("n", "<C-y>", "<C-r>", { desc = "Refazer" })
map("i", "<C-y>", "<C-o><C-r>", { desc = "Refazer" })
map("v", "<C-y>", "<Esc><C-r>", { desc = "Refazer" })
map("n", "<C-a>", "ggVG", { desc = "Selecionar tudo" })
map({ "i", "v" }, "<C-a>", "<Esc>ggVG<C-g>", { desc = "Selecionar tudo" }) -- <C-g>: seleção que o texto digitado substitui

-- Mover (Alt + ↑/↓) e duplicar (Shift + Alt + ↑/↓) linhas
map("n", "<A-Up>", "<cmd>m .-2<cr>==", { desc = "Mover linha para cima" })
map("n", "<A-Down>", "<cmd>m .+1<cr>==", { desc = "Mover linha para baixo" })
map("i", "<A-Up>", "<Esc><cmd>m .-2<cr>==gi", { desc = "Mover linha para cima" })
map("i", "<A-Down>", "<Esc><cmd>m .+1<cr>==gi", { desc = "Mover linha para baixo" })
map("x", "<A-Up>", ":m '<-2<cr>gv=gv", { desc = "Mover seleção para cima" })
map("x", "<A-Down>", ":m '>+1<cr>gv=gv", { desc = "Mover seleção para baixo" })
map("n", "<A-S-Down>", "<cmd>t.<cr>", { desc = "Duplicar linha para baixo" })
map("n", "<A-S-Up>", "<cmd>t -1<cr>", { desc = "Duplicar linha para cima" })
map("i", "<A-S-Down>", "<Esc><cmd>t.<cr>gi", { desc = "Duplicar linha para baixo" })
map("i", "<A-S-Up>", "<Esc><cmd>t -1<cr>gi", { desc = "Duplicar linha para cima" })
map("x", "<A-S-Down>", ":t'><cr>gv", { desc = "Duplicar seleção para baixo" })
map("x", "<A-S-Up>", ":t'<-1<cr>gv", { desc = "Duplicar seleção para cima" })

-- Comentar (Ctrl + /); <C-_> é como terminais antigos enviam Ctrl+/
for _, key in ipairs({ "<C-/>", "<C-_>" }) do
  map("n", key, "gcc", { remap = true, desc = "Comentar linha" })
  map("x", key, "gc", { remap = true, desc = "Comentar seleção" })
  map("i", key, "<C-o>gcc", { remap = true, desc = "Comentar linha" })
end

map("i", "<C-BS>", "<C-w>", { desc = "Apagar palavra" })

-- Janelas: Tab alterna, Ctrl + setas vai na direção
map("n", "<Tab>", "<C-w>w", { desc = "Próxima janela" })
map("n", "<C-Left>", "<C-w>h", { desc = "Janela da esquerda" })
map("n", "<C-Right>", "<C-w>l", { desc = "Janela da direita" })
map("n", "<C-Up>", "<C-w>k", { desc = "Janela de cima" })
map("n", "<C-Down>", "<C-w>j", { desc = "Janela de baixo" })

-- Autocompletar: Enter aceita a sugestão, Ctrl+Espaço abre na hora
map("i", "<CR>", function() return vim.fn.pumvisible() == 1 and "<C-y>" or "<CR>" end, { expr = true })
map("i", "<C-Space>", "<C-x><C-o>", { desc = "Sugestões do LSP" })

-- LSP ------------------------------------------------------------------------
-- raiz no diretório com lua/ (a home é um repo git e o lua_ls recusa indexá-la)
vim.lsp.config("lua_ls", { root_markers = { ".luarc.json", "lua", ".git" }, settings = { Lua = { diagnostics = { globals = { "vim", "Snacks" } } } } })

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local function lmap(mode, keys, func, desc)
      map(mode, keys, func, { buffer = args.buf, desc = "LSP: " .. desc })
    end
    local p = Snacks.picker
    lmap({ "n", "i" }, "<F12>", p.lsp_definitions, "Ir para definição")
    lmap({ "n", "i" }, "<S-F12>", p.lsp_references, "Ir para referências")
    lmap({ "n", "i" }, "<F2>", vim.lsp.buf.rename, "Renomear símbolo")
    lmap({ "n", "i", "v" }, "<C-.>", vim.lsp.buf.code_action, "Quick fix")
    lmap({ "n", "i" }, "<S-A-f>", vim.lsp.buf.format, "Formatar documento")
    lmap("n", "gd", p.lsp_definitions, "Ir para definição")
    lmap("n", "gr", p.lsp_references, "Ir para referências")
  end,
})

-- Formatar ao salvar (só se algum LSP do buffer formata)
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function(args)
    if #vim.lsp.get_clients({ bufnr = args.buf, method = "textDocument/formatting" }) > 0 then
      vim.lsp.buf.format({ bufnr = args.buf, timeout_ms = 500 })
    end
  end,
})

-- Plugins --------------------------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", "https://github.com/folke/lazy.nvim.git", lazypath })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = require("plugins"),
  install = { colorscheme = { "habamax" } },
  performance = { rtp = { disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" } } },
})
