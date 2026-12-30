---@module 'hl'
-- Modo Mac: janelas livres com barrinha e dock desenhados pelo Quickshell (control-center/mac).
-- Liga e desliga por ~/.local/state/quickshell-mac.json; quem escreve lá é mac/backend.py.

local HIDDEN, FLOATED = "mac-hidden", "mac-float"
local stamp = {} -- endereço -> geração; só o temporizador da última geração revela
local function sel(a) return "address:" .. a end
local function tagged(w, tag)
  for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
    if t:gsub("%*$", "") == tag then return true end
  end
  return false
end

Mac = {}

-- TRAVA DE SEGURANÇA: nada fica invisível por mais de 1,5 s sem o Quickshell renovar.
function Mac.show(a)
  stamp[a] = nil
  if not hl.get_window(sel(a)) then return end
  hl.dispatch(hl.dsp.window.set_prop({ prop = "opacity", value = "1", window = sel(a) }))
  hl.dispatch(hl.dsp.window.tag({ tag = "-" .. HIDDEN, window = sel(a) }))
end
function Mac.renew(a)
  local generation = (stamp[a] or 0) + 1
  stamp[a] = generation
  hl.timer(function() if stamp[a] == generation then Mac.show(a) end end, { timeout = 1500, type = "oneshot" })
end
function Mac.hide(a)
  if not hl.get_window(sel(a)) then return end
  Mac.renew(a)
  hl.dispatch(hl.dsp.window.tag({ tag = "+" .. HIDDEN, window = sel(a) }))
  hl.dispatch(hl.dsp.window.set_prop({ prop = "opacity", value = "0", window = sel(a) }))
end
-- O reload apaga os temporizadores: revela o que ficou marcado, com o modo ligado ou não.
function Mac.recover()
  for _, w in ipairs(hl.get_windows() or {}) do
    if tagged(w, HIDDEN) then Mac.show(w.address) end
  end
end
-- Executa sem o cursor saltar para o centro da janela focada.
function Mac.quiet(fn)
  local old = hl.get_config("cursor.no_warps")
  hl.config({ cursor = { no_warps = true } })
  local ok, err = pcall(fn)
  hl.config({ cursor = { no_warps = old } })
  if not ok then error(err) end
end
function Mac.raise(a)
  if not hl.get_window(sel(a)) then return end
  Mac.quiet(function()
    hl.dispatch(hl.dsp.focus({ window = sel(a) }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = sel(a) }))
  end)
end
function Mac.place(a, x, y, w, h)
  if not hl.get_window(sel(a)) then return end
  hl.dispatch(hl.dsp.window.resize({ x = w, y = h, window = sel(a) }))
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = sel(a) }))
end

pcall(Mac.recover)

local file = io.open(os.getenv("HOME") .. "/.local/state/quickshell-mac.json", "r")
local state = file and file:read("a") or ""
if file then file:close() end
Mac.enabled = state:match('"enabled"%s*:%s*true') ~= nil
if not Mac.enabled then return end

local function ipc(call) return "qs -c control-center ipc call mac " .. call end

-- O vidro usa o desfoque já pronto do wallpaper, como nas janelas em tiling. Ao vivo, o Hyprland refaz a tela inteira a cada
-- quadro (a camada do Quickshell cobre o monitor) e a GPU não sustenta 144 Hz.
hl.config({ decoration = { blur = { xray = true } } })
hl.layer_rule({ name = "mac-xray", match = { namespace = "^qs-(mac|bar)$" }, xray = true })

hl.animation({ leaf = "windowsIn", enabled = false })
hl.animation({ leaf = "windowsOut", enabled = false })
hl.animation({ leaf = "windowsMove", enabled = false })
for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do hl.animation({ leaf = leaf, enabled = false }) end -- o Quickshell desliza as áreas com as barrinhas

hl.on("window.open", function(w)
  if not w or w.class == "" or w.fullscreen ~= 0 and w.fullscreen ~= nil then return end
  local a = w.address
  Mac.hide(a) -- o Quickshell anima a abertura e revela; sem ele, a trava revela
  if not w.floating then
    local m = w.monitor
    hl.dispatch(hl.dsp.window.float({ action = "on", window = sel(a) }))
    hl.dispatch(hl.dsp.window.tag({ tag = "+" .. FLOATED, window = sel(a) }))
    if m then -- 60% x 65% da tela, em cascata, entre a barra e o dock
      local n = 0
      for _, o in ipairs(hl.get_windows()) do
        if o.workspace and w.workspace and o.workspace.id == w.workspace.id and o.address ~= a then n = n + 1 end
      end
      local sw, sh = m.width / m.scale, m.height / m.scale
      local ww, wh, step = math.floor(sw * .6), math.floor(sh * .65), (n % 6) * 32
      Mac.place(a, math.floor(m.x + (sw - ww) / 2 - 80 + step), math.floor(m.y + 100 + step), ww, wh)
    end
  end
end)
hl.on("window.minimize", function(w, wanted)
  if w and wanted ~= false then hl.exec_cmd(ipc("minimize " .. w.address)) end
end)

-- Apps com barra própria (Firefox, Arquivos): o botão verde e o duplo clique pedem para maximizar. windowrules.lua ignora
-- esse pedido em todos os apps; aqui ele passa só nestes, é desfeito na hora e o Quickshell maximiza entre a barra e o dock.
local csd, names = {}, {}
for c in (state:match('"csd"%s*:%s*%[(.-)%]') or ""):gmatch('"([^"]+)"') do
  csd[c:lower()] = true
  names[#names + 1] = (c:gsub("%.", "\\."))
end
if #names > 0 then
  hl.window_rule({ name = "suppress-maximize-events", match = { class = "negative:(?i)^(" .. table.concat(names, "|") .. ")$" }, suppress_event = "maximize" })
end
hl.on("window.fullscreen", function(w)
  if not w or w.fullscreen ~= 1 or not csd[(w.class or ""):lower()] then return end
  local a = w.address
  hl.timer(function() -- fora do evento: o Hyprland ainda está no meio da troca
    if not hl.get_window(sel(a)) then return end
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = sel(a) }))
    hl.dispatch(hl.dsp.event("mac max " .. a))
  end, { timeout = 1, type = "oneshot" })
end)
hl.bind("SUPER + D", hl.dsp.event("mac desktop"), { desc = "Mostrar a mesa" })

-- Com reserva nativa para quando o Quickshell não responder.
local function rebind(keys, call, native, desc)
  pcall(hl.unbind, keys)
  hl.bind(keys, hl.dsp.exec_cmd('test "$(' .. ipc(call) .. ')" = ok || hyprctl dispatch ' .. "'" .. native .. "'"), { desc = desc })
end
rebind("SUPER + Q", "key close", "hl.dsp.window.close()", "Fechar janela")
rebind("SUPER + F", "key zoom", 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })', "Maximizar janela")
rebind("SUPER + H", "key minimize", "hl.dsp.no_op()", "Minimizar janela")
-- Troca de área: avisa por evento, na hora. Abrir um `qs ipc` por tecla custava uns 40 ms antes de qualquer movimento.
-- O Quickshell confirma em Mac.ack; sem resposta, troca pelo Hyprland (repetir a troca não faz mal).
Mac.ack = 0
local asked = 0
local function travel(keys, where, workspace, desc)
  pcall(hl.unbind, keys)
  hl.bind(keys, function()
    asked = asked + 1
    local n = asked
    hl.dispatch(hl.dsp.event("mac " .. n .. " " .. where))
    hl.timer(function() if Mac.ack < n then hl.dispatch(hl.dsp.focus({ workspace = workspace })) end end, { timeout = 300, type = "oneshot" })
  end, { desc = desc })
end
for i = 1, 10 do travel("SUPER + " .. i % 10, i, i, i == 1 and "Ir para workspace" or nil) end
travel("SUPER + mouse_down", "next", "e+1", "Trocar workspace")
travel("SUPER + mouse_up", "prev", "e-1")
rebind("SUPER + Tab", "key mission", "hl.dsp.no_op()", "Mission Control")

-- Apps com barra própria (Firefox, Arquivos) são arrastados pelo Hyprland, que não avisa. Ao apertar o botão guarda onde
-- a janela está; se ela andar sem mudar de tamanho, é arraste: o Quickshell mostra a prévia e, ao soltar, encaixa.
local held, watch
local serial = os.time() -- só cresce, mesmo depois de um reload
local function geometry(w) return { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y } end
local function dragged()
  local w = held and hl.get_window(sel(held.a))
  if not w or not w.floating then return nil end
  local g = geometry(w)
  if g.w ~= held.w or g.h ~= held.h or (g.x == held.x and g.y == held.y) then return nil end
  return g
end
local function letGo()
  if watch then watch:set_enabled(false) end
  watch = nil
end
hl.bind("mouse:272", function()
  letGo()
  local w = hl.get_active_window()
  held = nil
  if not w or not w.floating then return end
  held = geometry(w)
  held.a = w.address
  watch = hl.timer(function()
    if dragged() then
      letGo()
      serial = serial + 1
      held.serial = serial
      hl.exec_cmd(ipc("carry " .. held.a .. " " .. serial))
    end
  end, { timeout = 40, type = "repeat" })
end, { non_consuming = true, transparent = true })
hl.bind("mouse:272", function()
  letGo()
  local g, c = dragged(), hl.get_cursor_pos()
  if held and held.serial then g = g or held end -- a prévia foi aberta: avisa sempre, para ela fechar
  if g and c then
    if not held.serial then serial = serial + 1 end
    local n = {}
    for i, v in ipairs({ c.x, c.y, held.x, held.y, g.x, g.y }) do n[i] = math.floor(v + .5) end
    hl.exec_cmd(ipc("dropped " .. held.a .. " " .. (held.serial or serial) .. " " .. table.concat(n, " ")))
  end
  held = nil
end, { release = true, non_consuming = true, transparent = true })
