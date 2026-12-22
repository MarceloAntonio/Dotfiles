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

hl.animation({ leaf = "windowsIn", enabled = false })
hl.animation({ leaf = "windowsOut", enabled = false })
hl.animation({ leaf = "windowsMove", enabled = false })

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

-- Com reserva nativa para quando o Quickshell não responder.
local function rebind(keys, call, native, desc)
  pcall(hl.unbind, keys)
  hl.bind(keys, hl.dsp.exec_cmd('test "$(' .. ipc(call) .. ')" = ok || hyprctl dispatch ' .. "'" .. native .. "'"), { desc = desc })
end
rebind("SUPER + Q", "key close", "hl.dsp.window.close()", "Fechar janela")
rebind("SUPER + F", "key zoom", 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })', "Maximizar janela")
rebind("SUPER + H", "key minimize", "hl.dsp.no_op()", "Minimizar janela")
