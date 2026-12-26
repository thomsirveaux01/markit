#!/usr/bin/env python3
"""Send key events to dosbox-automation. Usage: doskey.py key [key ...]
Keys: enter esc tab up down left right back del f1 f10 a-z 0-9 . \\ / - _
Combos: shift+tab, ctrl+c, alt+x (modifiers held for that combo only)"""
import json, sys, urllib.request

MAP = {
    "enter": "KBD_enter", "esc": "KBD_esc", "tab": "KBD_tab", "space": "KBD_space",
    "up": "KBD_up", "down": "KBD_down", "left": "KBD_left", "right": "KBD_right",
    "back": "KBD_backspace", "del": "KBD_delete",
    "f1": "KBD_f1", "f2": "KBD_f2", "f3": "KBD_f3", "f4": "KBD_f4", "f5": "KBD_f5", "f6": "KBD_f6", "f7": "KBD_f7", "f8": "KBD_f8", "f9": "KBD_f9", "f10": "KBD_f10", "end": "KBD_end", "home": "KBD_home", "pgup": "KBD_pageup", "pgdn": "KBD_pagedown", "ins": "KBD_insert",
}
MODS = {"shift": "KBD_leftshift", "ctrl": "KBD_leftctrl", "alt": "KBD_leftalt"}
for ch in "abcdefghijklmnopqrstuvwxyz0123456789\\/-_":
    MAP[ch] = "KBD_" + ch
MAP["."] = "KBD_period"   # the API rejects KBD_. (400), measured 2026-12-09
MAP[chr(92)] = "KBD_backslash"   # API rejects the raw name (400); backslash is KBD_backslash

def name_of(p):
    return MAP.get(p) or MODS.get(p)

def token():
    return open("/root/.config/dosbox-automation/webserver/api_token").read().strip()

events = []
def press(n): events.append({"type": "key", "key": n, "pressed": True, "delay_ms": 40})
def release(n): events.append({"type": "key", "key": n, "pressed": False, "delay_ms": 40})

held = []
for arg in sys.argv[1:]:
    parts = arg.lower().split("+")
    for p in parts:
        n = name_of(p)
        if not n: sys.exit("unknown key: " + p)
        press(n)
        if p in MODS: held.append(n)
    for p in reversed(parts):
        if p not in MODS: release(name_of(p))
for n in reversed(held): release(n)

req = urllib.request.Request(
    "http://localhost:8386/api/v1/input/sequence",
    data=json.dumps({"events": events}).encode(),
    headers={"Host": "localhost", "Authorization": "Bearer " + token(),
             "Content-Type": "application/json"},
    method="POST")
with urllib.request.urlopen(req, timeout=30) as r:
    print(r.status, r.read().decode()[:200])
