# Wrap-ON render gate: launch, type 100 x (wraps into 2 rows), dump 0xB800.
# Usage: wrapgate.py <disk> <outfile>
import json, sys, time, urllib.request, urllib.error
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
BASE = "http://localhost:8386/api/v1"
img, out = sys.argv[1], sys.argv[2]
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
def seq(events, label):
    for attempt in range(3):
        try:
            post("/input/sequence", {"events": events}); return True
        except urllib.error.HTTPError as e:
            if e.code == 409: time.sleep(3); continue
            print("SEQ FAIL", label, e.code); return False
    print("SEQ 409 STUCK", label); return False
def press(k, hold=60):
    return [{"t":0,"type":"key","key":k,"pressed":True},
            {"t":hold,"type":"key","key":k,"pressed":False}]
def wait_for(sub, budget, label=""):
    t0 = time.time()
    while time.time() - t0 < budget:
        if sub in text(): return True
        time.sleep(3)
    print("[%s] TIMEOUT" % label); return False
# boot: clean C> prompt as the LAST non-empty line
t0 = time.time(); ok = False
while time.time() - t0 < 90:
    lines = [l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip() == "C>": ok = True; break
    time.sleep(3)
if not ok: print("NO CLEAN PROMPT"); sys.exit(1)
post("/drive/swap", {"drive":"A","image":img}); time.sleep(2)
ev, t = [], 0
for ch in "A:\\MARKIT.EXE":
    if ch == ":":
        ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
               {"t":t+80,"type":"key","key":"KBD_semicolon","pressed":True},
               {"t":t+140,"type":"key","key":"KBD_semicolon","pressed":False},
               {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        t += 300; continue
    pm = {"\\":"KBD_backslash",".":"KBD_period"}
    k = pm.get(ch, "KBD_"+ch.lower())
    ev += [{"t":t,"type":"key","key":k,"pressed":True},
           {"t":t+40,"type":"key","key":k,"pressed":False}]
    t += 70
seq(ev, "cmd"); time.sleep(1)
seq(press("KBD_enter"), "enter"); time.sleep(2)
if not wait_for("build", 60, "welcome"): sys.exit(1)
seq(press("KBD_esc"), "esc"); time.sleep(1)
# 100 x in 10-key batches (small sequences: the 50-event batches were the ones
# that stalled the PIC scheduler in earlier sessions)
for b in range(10):
    seq([e for i in range(10) for e in (
        {"t":i*130,"type":"key","key":"KBD_x","pressed":True},
        {"t":i*130+40,"type":"key","key":"KBD_x","pressed":False})], "bx%d" % b)
    time.sleep(2)
time.sleep(2)
rows = text().split("\n")
print("row2:", repr(rows[2][:80]))
print("row3:", repr(rows[3][:80]))
st = rows[24]
print("status:", repr(st[55:]))
mem = get("/memory/0xB800/0/4000")
open(out, "wb").write(mem)
print("DUMPED", len(mem), "bytes to", out)
