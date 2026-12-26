#!/usr/bin/env python3
"""Resumable rmtest runner: runs whichever OA/OB outputs are missing/empty,
with a generous budget and progress polling. Usage: run_rmdiff2.py"""
import json, os, subprocess, sys, time, urllib.request, urllib.error
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
BASE = "http://localhost:8386/api/v1"
IMG = "/dos/dos622.img@@8704"
def post(path, obj):
    req = urllib.request.Request(BASE+path, data=json.dumps(obj).encode(),
        headers={"Authorization":"Bearer "+TOK,"Host":"localhost","Content-Type":"application/json"},
        method="POST")
    return urllib.request.urlopen(req, timeout=30).read().decode()
def get(path):
    req = urllib.request.Request(BASE+path,
        headers={"Authorization":"Bearer "+TOK,"Host":"localhost"})
    return urllib.request.urlopen(req, timeout=30).read()
def text():
    return json.loads(get("/video/text").decode())["text"]
def K(k, t, hold=60): return [{"t":t,"type":"key","key":k,"pressed":True},
                              {"t":t+hold,"type":"key","key":k,"pressed":False}]
def typecmd(cmd):
    ev = []; t = 0
    for ch in cmd:
        if ch == " ":
            ev += K("KBD_space", t, 40)
        elif ch == ">":
            ev += [{"t":t,"type":"key","key":"KBD_rightshift","pressed":True},
                   {"t":t+80,"type":"key","key":"KBD_period","pressed":True},
                   {"t":t+140,"type":"key","key":"KBD_period","pressed":False},
                   {"t":t+220,"type":"key","key":"KBD_rightshift","pressed":False}]
        elif ch == ".":
            ev += K("KBD_period", t, 40)
        elif ch.isdigit():
            ev += K("KBD_"+ch, t, 40)
        elif ch.isupper():
            ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
                   {"t":t+80,"type":"key","key":"KBD_"+ch.lower(),"pressed":True},
                   {"t":t+140,"type":"key","key":"KBD_"+ch.lower(),"pressed":False},
                   {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        else:
            ev += K("KBD_"+ch, t, 40)
        t += 70
    ev += K("KBD_enter", t+100)
    post("/input/sequence", {"events": ev})
def outsize(name):
    r = subprocess.run(["mdir", "-i", IMG, "::"+name], capture_output=True)
    for line in r.stdout.decode(errors="replace").split("\n"):
        p = line.split()
        if p and p[0].startswith(name[:4]):
            try: return int(p[2])
            except Exception: pass
    return 0
def at_prompt():
    t = text()
    lines = [l for l in t.split("\n") if l.strip()]
    return bool(lines) and lines[-1].rstrip().endswith(">")
def wait_done(expect_nonempty, budget, label):
    t0 = time.time()
    while time.time() - t0 < budget:
        if at_prompt() and outsize(expect_nonempty) > 0:
            return True
        time.sleep(10)
    print("[%s] TIMEOUT %ds" % (label, budget)); return False
runs = [("RMA FIX1.MD > OA1.TXT", "OA1.TXT", "fix1-old"),
        ("RMB FIX1.MD > OB1.TXT", "OB1.TXT", "fix1-new"),
        ("RMA FIX2.MD > OA2.TXT", "OA2.TXT", "fix2-old"),
        ("RMB FIX2.MD > OB2.TXT", "OB2.TXT", "fix2-new")]
t0 = time.time()
for cmd, out, label in runs:
    if outsize(out) > 0:
        print("SKIP", label, "(already", outsize(out), "bytes)"); continue
    print("RUN", label, cmd); sys.stdout.flush()
    typecmd(cmd)
    time.sleep(5)
    if not wait_done(out, 2400, label): sys.exit(2)
    print("  done", label, "in", int(time.time()-t0), "s"); sys.stdout.flush()
print("RMDIFF2 ALL DONE")
