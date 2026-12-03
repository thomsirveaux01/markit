"""rmouse.py -- inject pointer events through the dosbox-automation REST API.
  python3 rmouse.py move  <dx> <dy> [n]
  python3 rmouse.py click [button] [n]
  python3 rmouse.py wheel <delta> [n]
Companion of xmouse.py (XTEST); used to A/B the two injection paths.
"""
import json, sys, urllib.request
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
HDR = {"Authorization": "Bearer " + TOK, "Host": "localhost",
       "Content-Type": "application/json"}
BTN = {1: "left", 2: "right", 3: "middle", 4: "wheelup", 5: "wheeldown"}

def send(events):
    req = urllib.request.Request("http://127.0.0.1:8386/api/v1/input/sequence",
        data=json.dumps({"events": events}).encode(), headers=HDR, method="POST")
    print(urllib.request.urlopen(req, timeout=10).read().decode().strip())

cmd = sys.argv[1]
ev = []
t = 0
if cmd == "move":
    dx, dy = int(sys.argv[2]), int(sys.argv[3])
    n = int(sys.argv[4]) if len(sys.argv) > 4 else 1
    for _ in range(n):
        ev.append({"t": t, "type": "mouse_move", "x_rel": dx, "y_rel": dy}); t += 40
elif cmd == "click":
    b = BTN[int(sys.argv[2])] if len(sys.argv) > 2 else "left"
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for _ in range(n):
        ev.append({"t": t, "type": "mouse_button", "button": b, "pressed": True}); t += 60
        ev.append({"t": t, "type": "mouse_button", "button": b, "pressed": False}); t += 60
elif cmd == "wheel":
    d = int(sys.argv[2]); n = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for _ in range(n):
        ev.append({"t": t, "type": "mouse_wheel", "delta": d}); t += 60
send(ev)
