#!/usr/bin/env python3
"""Geometria das janelas em JSON, uma linha por mudança. Não há evento de movimento no Hyprland, então consulta:
a cada 8 ms enquanto algo muda e a cada 30 ms em repouso. A ordem de j/clients é a de empilhamento."""
import json
import os
import socket
import select
import subprocess
import sys
import time

PATH = f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket.sock"


def query(what=b"[[BATCH]]j/clients;j/monitors"):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(2)
        s.connect(PATH)
        s.send(what)
        data = b""
        while chunk := s.recv(65536):
            data += chunk
    return data


def orphaned():
    """O Quickshell fechou a outra ponta? (também quando nada muda na tela)"""
    p = select.poll()
    p.register(sys.stdout.fileno(), 0)
    return bool(p.poll(0))


def revive():
    """Se ele caiu com o modo ligado, religa. --no-duplicate evita duas barras quando foi só um reinício."""
    time.sleep(1.2)
    try:
        query()
        with open(os.path.expanduser("~/.local/state/quickshell-mac.json")) as f:
            if not json.load(f)["enabled"]:
                return
    except (OSError, ValueError, KeyError):
        return  # sessão encerrada ou modo desligado
    subprocess.Popen(["qs", "-c", "control-center", "--no-duplicate", "--daemonize"], stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, cwd=os.path.expanduser("~"))


raw, moved = None, 0.0
last = None
while True:
    if orphaned():
        revive()
        sys.exit(0)
    try:
        data = query()
        if data != raw:
            raw, moved = data, time.monotonic()
            wins, _, screens = data.partition(b"\n\n\n")
            line = json.dumps(dict(cursor=[int(v) for v in query(b"cursorpos").split(b",")], active={m["name"]: m["activeWorkspace"]["name"] for m in json.loads(screens)}, windows=[dict(a=c["address"], x=c["at"][0], y=c["at"][1], w=c["size"][0], h=c["size"][1], t=c["title"],
                                    c=c["class"], ws=c["workspace"]["name"], m=c["monitor"], f=c["focusHistoryID"],
                                    fs=c["fullscreen"], fl=c["floating"], pid=c["pid"])
                               for c in json.loads(wins) if c["mapped"]]), ensure_ascii=False)
            if line != last:
                print(line, flush=True)
                last = line
    except BrokenPipeError:
        continue  # orphaned() cuida
    except (OSError, ValueError):
        time.sleep(.5)
    time.sleep(.008 if time.monotonic() - moved < .5 else .03)
