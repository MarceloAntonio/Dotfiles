#!/usr/bin/env python3
"""Roteiro com o modo Mac LIGADO: abre duas janelas de teste no workspace 7 e percorre o caminho do mouse por IPC."""
import json
import subprocess
import sys
import time

def out(*a): return subprocess.run(a, capture_output=True, text=True).stdout.strip()
def ipc(*a): return out("qs", "-c", "control-center", "ipc", "call", "mac", *map(str, a))
def status(): return json.loads(ipc("status"))
def clients(): return [c for c in json.loads(out("hyprctl", "clients", "-j")) if c["class"].startswith("mactest")]
def get(a): return next((c for c in clients() if c["address"] == a), None)
def geo(a): c = get(a); return (*c["at"], *c["size"]) if c else None
def opacity(a): return out("hyprctl", "getprop", f"address:{a}", "opacity")
fails = 0
def check(name, ok, extra=""):
    global fails
    fails += not ok
    print(("OK    " if ok else "FALHA ") + name, extra if not ok else "")
def settle(limit=3):
    end = time.time() + limit
    while time.time() < end:
        time.sleep(.12)
        s = status()
        if not s["actors"] and not s["veiled"] and not s["dragging"]: return True
    return False
def drag(a, x, y, edge="-", dx=300):
    g = geo(a)
    px, py = (g[0] + dx, g[1] - 15) if edge == "-" else (g[0] + g[2] + 2, g[1] + g[3] + 2)
    ipc("press", a, px, py, edge); time.sleep(.2)
    ipc("motion", (px + x) // 2, (py + y) // 2); ipc("motion", x, y); time.sleep(.3); ipc("drop")
    check("terminou o movimento", settle(), status())

if not status()["enabled"]: sys.exit("ligue o modo Mac antes")
cursor = out("hyprctl", "cursorpos")
for n, color in ((1, "#28405e"), (2, "#4b2d55")):
    out("hyprctl", "dispatch", f'hl.dsp.exec_cmd("kitty --class mactest{n} -o background={color}", {{ workspace = "7 silent" }})'); time.sleep(1.4)
one, two = (next(c["address"] for c in clients() if c["class"] == f"mactest{n}") for n in (1, 2))
check("abrir termina visível", settle() and opacity(one) == opacity(two) == "1", (opacity(one), opacity(two)))
if "--open-only" in sys.argv: print(one, two); sys.exit(fails)
base = geo(two)
drag(two, 900, 400); g = geo(two); check("arrastar", g == (600, 415, base[2], base[3]), g)
drag(two, 900, 10); g = geo(two); check("maximizar no topo", g == (4, 70, 1912, 1006), g); time.sleep(.4); check("dock desce", status()["dock"]["eDP-1"] == 90, status()["dock"])
drag(two, 900, 400); g = geo(two); check("soltar devolve o tamanho", g[2:] == base[2:], g); time.sleep(.4); check("dock volta", status()["dock"]["eDP-1"] == 0, status()["dock"])
drag(two, 4, 500); g = geo(two); check("metade esquerda", g == (4, 70, 954, 930), g)
drag(two, 1914, 500); g = geo(two); check("metade direita", g == (962, 70, 954, 930), g)
drag(two, 900, 300); g = geo(two)
drag(two, g[0] + g[2] - 98, g[1] + g[3] - 58, "br"); h = geo(two); check("redimensionar", h == (g[0], g[1], g[2] - 100, g[3] - 60), (g, h))
g = geo(two); ipc("press", two, g[0] + 300, g[1] - 15, "-"); time.sleep(.2); ipc("motion", g[0] + 302, g[1] - 14); ipc("drop"); settle(); check("clique não move", geo(two) == g, geo(two))
ipc("act", two, "max"); settle(); check("botão maximizar", geo(two) == (4, 70, 1912, 1006), geo(two))
ipc("act", two, "max"); settle(); check("e voltar", geo(two) == g, (g, geo(two)))
ipc("act", two, "minimize"); time.sleep(1); check("minimizar", get(two)["workspace"]["name"] == "special:mac" and two in status()["origins"], get(two)["workspace"])
ipc("act", two, "restore"); time.sleep(1); check("restaurar", get(two)["workspace"]["name"] == "7" and geo(two) == g and two not in status()["origins"], (get(two)["workspace"], g, geo(two), status()["origins"]))
ipc("press", two, g[0] + 300, g[1] - 15, "-"); time.sleep(.2); ipc("motion", 2500, 400); time.sleep(.3); ipc("drop"); settle(); c = get(two)
check("arrastar para o outro monitor", c["monitor"] == 1 and c["at"] == [2200, 415], (c["monitor"], c["workspace"]["name"], c["at"]))
ipc("press", two, 2500, 400, "-"); time.sleep(.2); ipc("motion", g[0] + 300, g[1] - 15); time.sleep(.3); ipc("drop"); settle(); c = get(two)
check("e trazer de volta", c["monitor"] == 0 and geo(two) == g, (c["monitor"], c["at"]))
ipc("press", two, g[0] + 300, g[1] - 15, "-"); time.sleep(.2); ipc("motion", 1600, 500); time.sleep(.3); ipc("drop"); settle()
check("soltar entre os dois monitores fica onde soltou", geo(two) == (1300, 515, *g[2:]), geo(two))
check("visíveis no fim", opacity(one) == opacity(two) == "1")
spot = geo(two)
ipc("key", "mission"); time.sleep(.6); check("Mission Control abre", status()["mission"])
ipc("send", one, 8); time.sleep(.3); check("mandar para outro workspace", get(one)["workspace"]["name"] == "8" and status()["mission"], get(one)["workspace"])
ipc("send", one, 7); time.sleep(.3)
ipc("act", one, "choose"); time.sleep(.6); check("escolher janela foca e fecha", not status()["mission"] and get(one)["focusHistoryID"] == 0, get(one)["focusHistoryID"])
ipc("key", "mission"); time.sleep(.6); ipc("open", 8); time.sleep(1)  # o Hyprland refocava a última janela e desfazia a troca
now = next(m["activeWorkspace"]["name"] for m in json.loads(out("hyprctl", "monitors", "-j")) if m["name"] == "eDP-1"); check("trocar de workspace pelo Mission Control", now == "8" and not status()["mission"], now)
ipc("open", 7); time.sleep(.3)
ipc("act", two, "space"); time.sleep(1.2); c = get(two); check("tela cheia em espaço próprio", c["fullscreen"] == 2 and c["workspace"]["name"] not in ("7", "1", "2"), (c["fullscreen"], c["workspace"]["name"]))
ipc("act", two, "space"); time.sleep(1.2); c = get(two); check("sair volta para o lugar", c["workspace"]["name"] == "7" and geo(two) == spot and not status()["spaces"], (c["workspace"]["name"], spot, geo(two)))
if "--keep" not in sys.argv:
    for a in (one, two): ipc("act", a, "close")
    time.sleep(1); check("fechar", not clients())
s = status(); check("nada pendurado", not (s["hidden"] or s["veiled"] or s["actors"] or s["ghosts"]), s)
print("cursor", cursor, "->", out("hyprctl", "cursorpos"), "| falhas:", fails)
sys.exit(bool(fails))
