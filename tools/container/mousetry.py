#!/usr/bin/env python3
"""mousetry.py -- one mouse experiment, printed as a single verdict line.

Usage (inside the container, DISPLAY=:99, DOSBox booted to C:\>):
    python3 mousetry.py "<driver command or ''>" [label]

Runs the driver, reads INT 33h state via MCHK5, injects pointer motion with XTEST
(libXtst; the path proven to reach SDL), reads again. Prints TICK before/after so
a stale screen readback cannot be mistaken for "no motion".

MCHK5 must be on the guest C:. It prints the BIOS tick itself, plus a
set-then-read-back cursor control that proves the driver and probe are alive.
"""
import json, subprocess, sys, time, urllib.request

DISPLAY = ":99"
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
HDR = {"Authorization": "Bearer " + TOK, "Host": "localhost",
       "Content-Type": "application/json"}


def scr():
    req = urllib.request.Request("http://127.0.0.1:8386/api/v1/video/text",
                                 headers=HDR)
    try:
        t = json.loads(urllib.request.urlopen(req, timeout=10).read())["text"]
        return [l.rstrip() for l in t.split("\n")]
    except Exception as e:
        return ["<screen err %s>" % e]


def tc(c):
    subprocess.run(["python3", "/root/dostype.py", c], capture_output=True, text=True)


def xm(*a):
    r = subprocess.run(["python3", "/root/tools/xmouse.py", *a],
                       capture_output=True, text=True)
    return (r.stdout + r.stderr).strip().split("\n")[-1][:80]


def probe():
    tc("cls"); time.sleep(1.2)
    tc("MCHK6"); time.sleep(3.5)
    rows = [l for l in scr() if l.startswith("M6")]
    out = {}
    for l in rows:                      # "M5 POS1 X=320 Y=96" / "M5 BTN=65535"
        parts = l.split(None, 2)
        if len(parts) < 2:
            continue
        if "=" in parts[1]:
            k, v = parts[1].split("=", 1)
            out[k] = v
        elif len(parts) > 2:
            out[parts[1]] = parts[2]
    return out


def main():
    drv = sys.argv[1] if len(sys.argv) > 1 else ""
    label = sys.argv[2] if len(sys.argv) > 2 else (drv or "no-driver")
    if drv:
        tc("cls"); time.sleep(1)
        tc(drv); time.sleep(4)
        out = [l for l in scr() if l.strip()][-3:]
        print("driver  :", " // ".join(x.strip() for x in out if x.strip()))
    a = probe()
    print("  ->", xm("move", "40", "20", "25"))
    time.sleep(1)
    b = probe()
    keys = ("BTN", "POS1", "MOT", "LCLK", "ACT", "TICK")
    print("%-12s %s" % ("before", " ".join("%s=%s" % (k, a.get(k, "?")) for k in keys)))
    print("%-12s %s" % ("after", " ".join("%s=%s" % (k, b.get(k, "?")) for k in keys)))
    moved = a.get("POS1") != b.get("POS1") or a.get("MOT") != b.get("MOT")
    fresh = a.get("TICK") != b.get("TICK")
    print("VERDICT   %s  (readback fresh: %s)" %
          ("MOUSE MOVES" if moved else "no motion", fresh))


main()
