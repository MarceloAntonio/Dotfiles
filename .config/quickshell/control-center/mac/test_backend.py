"""Testes puros: nenhuma chamada ao Hyprland nem ao gsettings."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("mac_backend", Path(__file__).with_name("backend.py"))
backend = importlib.util.module_from_spec(spec)
spec.loader.exec_module(backend)

MON = [dict(id=0, x=0, y=0, width=1920, height=1080, scale=1)]
def win(a, **k):
    return {**dict(address=a, floating=False, fullscreen=0, mapped=True, monitor=0, at=[2, 42], size=[1916, 1036],
                   tags=[], workspace=dict(id=6, name="6"), **{"class": "kitty"}), **k}

class BackendTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.calls = []; self.clients = []
        def run(*args):
            self.calls.append(args)
            if args[:2] == ("hyprctl", "clients"): return json.dumps(self.clients)
            if args[:2] == ("hyprctl", "monitors"): return json.dumps(MON)
            if args[:2] == ("gsettings", "get"): return "'appmenu:close'\n"
            return "ok"
        for p in (patch.object(backend, "STATE", Path(self.temp.name) / "s.json"), patch.object(backend, "run", run)):
            p.start(); self.addCleanup(p.stop)
    def text(self): return "\n".join(" ".join(c) for c in self.calls)

    def test_geometria_abre_espaco(self):
        self.assertEqual(backend.free_geometry(win("0x1"), MON[0], []), (2, 72, 1916, 928))
        self.assertEqual(backend.free_geometry(win("0x1"), MON[0], ["kitty"]), (2, 42, 1916, 958))
    def test_ligar_solta_so_o_que_estava_em_tiling(self):
        self.clients = [win("0x1"), win("0x2", floating=True), win("0x3", fullscreen=2)]
        backend.turn_on()
        self.assertIn("0x1", self.text()); self.assertNotIn("0x2", self.text()); self.assertNotIn("0x3", self.text())
        self.assertEqual(backend.load()["layout"], "appmenu:close")
        n = len(self.calls); backend.turn_on(); self.assertEqual(len(self.calls), n)  # não regrava o layout salvo
    def test_desligar_restaura(self):
        backend.save({**backend.DEFAULT, "enabled": True, "layout": "appmenu:close", "origins": {"0x1": "3"}})
        self.clients = [win("0x1", floating=True, tags=["mac-float*"], workspace=dict(id=-98, name="special:mac")), win("0x2", floating=True)]
        backend.turn_off()
        self.assertIn("workspace = '3', follow = false, window = 'address:0x1'", self.text())
        self.assertIn("action = 'off', window = 'address:0x1'", self.text()); self.assertNotIn("0x2", self.text())
        self.assertIn("button-layout appmenu:close", self.text())
        self.assertFalse(backend.load()["enabled"])
    def test_estado_corrompido(self):
        backend.STATE.write_text("{x"); self.assertFalse(backend.load()["enabled"])

if __name__ == "__main__":
    unittest.main()
