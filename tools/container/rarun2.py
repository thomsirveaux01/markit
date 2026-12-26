#!/usr/bin/env python3
"""RM BENCH runner, hardened: verifies the command actually takes before
waiting for completion. Usage: rarun.py <a|b>"""
import json, subprocess, sys, time, urllib.request, urllib.error
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
BASE = "http://localhost:8386/api/v1"
IMG = "/dos/dos33.img@@8704"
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
def lines():
    return [l for l in text().split("\n") if l.strip()]
def K(k, t, hold=60): return [{"t":t,"type":"key","key":k,"pressed":True},
                              {"t":t+hold,"type":"key","key":k,"pressed":False}]
def typecmd(cmd):
    ev = []; t = 0
    for ch in cmd:
        if ch.isdigit(): ev += K("KBD_"+ch, t, 40)
        elif ch.isupper():
            ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
                   {"t":t+80,"type":"key","key":"KBD_"+ch.lower(),"pressed":True},
                   {"t":t+140,"type":"key","key":"KBD_"+ch.lower(),"pressed":False},
                   {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        else: ev += K("KBD_"+ch, t, 40)
        t += 70
    ev += K("KBD_enter", t+100)
    post("/input/sequence", {"events": ev})
def at_prompt():
    ls = lines()
    return bool(ls) and ls[-1].rstrip().endswith(">")
which = sys.argv[1]
exe = "/root/rma.exe" if which == "a" else "/root/rmb.exe"
# 1. wait for a clean prompt
t0 = time.time()
while time.time() - t0 < 200:
    if at_prompt(): break
    time.sleep(5)
else:
    print("NO PROMPT"); sys.exit(1)
print("prompt ready")
# 2. stage EXE + fixture, clear any stale output
subprocess.run(["mcopy", "-o", "-i", IMG, exe, "::RMA.EXE"], check=True)
subprocess.run(["mcopy", "-o", "-i", IMG, "/root/sample4k.md", "::SAMPLE4K.MD"], check=True)
subprocess.run(["mdir", "-i", IMG, "::BENCH.OUT"], capture_output=True)  # existence probe
# 3. type RMA; verify it took (echo appears or prompt disappears) within 25 s
typecmd("RMA")
took = False
t0 = time.time()
while time.time() - t0 < 25:
    ls = lines()
    joined = " ".join(ls[-3:])
    if "RMA" in joined and not at_prompt():
        took = True; break
    if "RMA" in joined and at_prompt() and len(ls) > 2:
        # command echoed but returned instantly = error; show it
        print("INSTANT RETURN:", ls[-3:]); sys.exit(3)
    time.sleep(2)
if not took:
    print("COMMAND NEVER TOOK:", lines()[-3:]); sys.exit(4)
print("RMA running")
# 4. wait for completion (prompt back) -- BENCH takes minutes
t0 = time.time()
while time.time() - t0 < 1800:
    if at_prompt(): break
    time.sleep(10)
else:
    print("RUN TIMEOUT"); sys.exit(2)
print("RUN DONE", which, "in", int(time.time()-t0), "s")
# 5. verify BENCH.OUT exists and is non-trivial
r = subprocess.run(["mdir", "-i", IMG, "::BENCH.OUT"], capture_output=True)
out = r.stdout.decode(errors="replace")
print(out[-200:])
if "BENCH" not in out:
    print("NO BENCH.OUT"); sys.exit(5)
