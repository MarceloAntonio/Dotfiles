#!/usr/bin/env python3
"""Liga e desliga o modo Mac: backend.py on|off|toggle|status. Funciona mesmo sem o Quickshell."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

STATE = Path.home() / ".local/state/quickshell-mac.json"
BAR, TITLE, DOCK = 40, 30, 80
DEFAULT = {
    "enabled": False,
    "csd": ["firefox", "org.gnome.nautilus", "org.gnome.calculator", "org.gnome.texteditor", "org.gnome.loupe",
            "org.gnome.settings", "org.gnome.evince", "org.gnome.fileroller", "org.gnome.papers"],
    "pins": ["org.gnome.Nautilus", "firefox", "kitty", "spotify"],
    "origins": {},  # minimizadas: endereço -> workspace de origem
    "layout": None,  # button-layout do GTK antes de ligar
}
MAC_LAYOUT = "close,minimize,maximize:"
GTK = ["org.gnome.desktop.wm.preferences", "button-layout"]


def load():
    try:
        data = json.loads(STATE.read_text())
        return {**DEFAULT, **data} if isinstance(data, dict) else dict(DEFAULT)
    except (OSError, ValueError):
        return dict(DEFAULT)


def save(state):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(dir=STATE.parent, prefix=".mac-")
    with os.fdopen(fd, "w") as handle:
        json.dump(state, handle, ensure_ascii=False)
    os.replace(name, STATE)


def run(*args):
    return subprocess.run(args, capture_output=True, text=True, timeout=5).stdout


def dispatch(expression):
    out = run("hyprctl", "dispatch", expression).strip()
    if out != "ok":
        print(f"aviso: {expression}: {out}", file=sys.stderr)


def tags(window):
    return {t.rstrip("*") for t in window.get("tags", [])}


def free_geometry(window, monitor, csd):
    """Onde a janela em tiling fica ao ser solta: abre espaço para a barrinha e o dock."""
    x, y = window["at"]
    w, h = window["size"]
    title = 0 if window["class"].lower() in csd else TITLE
    top = max(y + title, monitor["y"] + BAR + title + 2)
    bottom = min(y + h, monitor["y"] + round(monitor["height"] / monitor["scale"]) - DOCK)
    return x, top, w, max(200, bottom - top)


def turn_on():
    state = load()
    if state["enabled"]:
        return
    state["layout"] = run("gsettings", "get", *GTK).strip().strip("'")
    state["enabled"] = True
    save(state)
    monitors = {m["id"]: m for m in json.loads(run("hyprctl", "monitors", "-j"))}
    clients = json.loads(run("hyprctl", "clients", "-j"))
    run("gsettings", "set", *GTK, MAC_LAYOUT)
    run("hyprctl", "reload")
    for c in clients:
        if c["floating"] or c["fullscreen"] or not c["mapped"] or c["monitor"] not in monitors:
            continue
        a = f"address:{c['address']}"
        x, y, w, h = free_geometry(c, monitors[c["monitor"]], state["csd"])
        dispatch(f"hl.dsp.window.float({{ action = 'on', window = '{a}' }})")
        dispatch(f"hl.dsp.window.tag({{ tag = '+mac-float', window = '{a}' }})")
        dispatch(f"function() Mac.place('{c['address']}', {x}, {y}, {w}, {h}) end")


def turn_off():
    state = load()
    if not state["enabled"]:
        return
    clients = json.loads(run("hyprctl", "clients", "-j"))
    for c in clients:
        if c["workspace"]["name"] == "special:mac":
            target = state["origins"].get(c["address"], 1)
            dispatch(f"hl.dsp.window.move({{ workspace = '{target}', follow = false, window = 'address:{c['address']}' }})")
    # da esquerda para a direita, para o tiling voltar numa ordem próxima da original
    for c in sorted(clients, key=lambda c: (c["at"][0], c["at"][1])):
        if "mac-float" in tags(c):
            a = f"address:{c['address']}"
            dispatch(f"hl.dsp.window.float({{ action = 'off', window = '{a}' }})")
            dispatch(f"hl.dsp.window.tag({{ tag = '-mac-float', window = '{a}' }})")
    if state["layout"] is not None:
        run("gsettings", "set", *GTK, state["layout"])
    state.update(enabled=False, origins={}, layout=None)
    save(state)
    run("hyprctl", "reload")  # também revela o que estiver oculto (mac.lua)


def main(argv):
    action = argv[1] if len(argv) > 1 else "status"
    if action == "toggle":
        action = "off" if load()["enabled"] else "on"
    if action == "on":
        turn_on()
    elif action == "off":
        turn_off()
    elif action == "origins":  # escrito pelo Quickshell: mapa completo das minimizadas
        state = load()
        state["origins"] = {str(k): v for k, v in json.loads(argv[2]).items()}
        save(state)
    elif action == "pins":
        state = load()
        state["pins"] = [str(p) for p in json.loads(argv[2])]
        save(state)
    elif action != "status":
        raise SystemExit(2)
    print(json.dumps(load(), ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv)
