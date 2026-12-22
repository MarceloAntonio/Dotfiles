#!/usr/bin/env python3
"""Geometria das janelas em JSON, uma linha por mudança. Não há evento de movimento no Hyprland, então consulta:
a cada 8 ms enquanto algo muda e a cada 30 ms em repouso. A ordem de j/clients é a de empilhamento."""
import json
import os
import socket
import sys
import time

PATH = f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket.sock"


def query():
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(2)
        s.connect(PATH)
        s.send(b"j/clients")
        data = b""
        while chunk := s.recv(65536):
            data += chunk
    return data


raw, moved = b"", 0.0
last = None
while True:
    try:
        data = query()
        if data != raw:
            raw, moved = data, time.monotonic()
            line = json.dumps([dict(a=c["address"], x=c["at"][0], y=c["at"][1], w=c["size"][0], h=c["size"][1], t=c["title"],
                                    c=c["class"], ws=c["workspace"]["name"], m=c["monitor"], f=c["focusHistoryID"],
                                    fs=c["fullscreen"], fl=c["floating"], pid=c["pid"])
                               for c in json.loads(data) if c["mapped"]], ensure_ascii=False)
            if line != last:
                print(line, flush=True)
                last = line
    except BrokenPipeError:
        sys.exit(0)
    except (OSError, ValueError):
        time.sleep(.5)
    time.sleep(.008 if time.monotonic() - moved < .5 else .03)
