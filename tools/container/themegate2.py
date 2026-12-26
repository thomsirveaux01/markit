#!/usr/bin/env python3
# Chrome-change gate #2: preview themes whose CHROME attr differs from the start
# theme, so the menu bar's own cells must repaint. Settle polls the bar's RAW
# ATTRIBUTE bytes (text alone cannot see an attribute change -- gate #1 caught a
# mid-preview dump that way).
#   launch -> ESC -> Alt+O -> Enter (dialog) -> Down x4 = Terminal (chrome $20)
#   -> dump tb1 -> Tab Tab Enter (commit) -> dump tb2
#   -> Alt+O -> Enter -> Down x3 = Winter (chrome $17) -> dump tb3
#   -> Esc (cancel restores Terminal) -> dump tb4
import json, sys, time, urllib.request, urllib.error
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
BASE = "http://localhost:8386/api/v1"
img, tag = sys.argv[1], sys.argv[2]
def post(path, obj):
    for a in range(3):
        try:
            req = urllib.request.Request(BASE+path, data=json.dumps(obj).encode(),
                headers={"Authorization":"Bearer "+TOK,"Host":"localhost","Content-Type":"application/json"},
                method="POST")
            return urllib.request.urlopen(req, timeout=30).read().decode()
        except urllib.error.HTTPError as e:
            if e.code == 409: time.sleep(3); continue
            print("SEQ FAIL", path, e.code); return None
def get(path):
    req = urllib.request.Request(BASE+path,
        headers={"Authorization":"Bearer "+TOK,"Host":"localhost"})
    return urllib.request.urlopen(req, timeout=30).read()
def text():
    return json.loads(get("/video/text").decode())["text"]
def K(k, t, hold=60): return [{"t":t,"type":"key","key":k,"pressed":True},
                              {"t":t+hold,"type":"key","key":k,"pressed":False}]
def altchord(letter, t):
    return [{"t":t,"type":"key","key":"KBD_leftalt","pressed":True},
            {"t":t+100,"type":"key","key":"KBD_"+letter,"pressed":True},
            {"t":t+200,"type":"key","key":"KBD_"+letter,"pressed":False},
            {"t":t+300,"type":"key","key":"KBD_leftalt","pressed":False}]
def seq(ev, label):
    if post("/input/sequence", {"events":ev}) is None:
        print("SEQ FAIL", label); return False
    return True
def wait_for(sub, budget, label=""):
    t0 = time.time()
    while time.time() - t0 < budget:
        if sub in text(): return True
        time.sleep(3)
    print("[%s] TIMEOUT waiting for %r" % (label, sub)); return False
def barattrs():
    mem = get("/memory/0xB800/0/160")   # video row 0 = the menu bar
    return bytes(mem[1::2])
def settle_attr(rounds=12):
    prev = None
    for i in range(rounds):
        cur = barattrs()
        if cur == prev: return True
        prev = cur
        time.sleep(1.0)
    return False
def dump(name):
    settle_attr()
    mem = get("/memory/0xB800/0/4000")
    open("/tmp/mg_%s_%s.bin" % (tag, name), "wb").write(mem)
    row = mem[0:160]
    chars = "".join(chr(row[2*i]) for i in range(80)).rstrip()
    attrs = sorted(set(row[2*i+1] for i in range(80) if row[2*i] != 32))
    print("dump %s: bar attrs(nonblank)=%s text=%r" %
          (tag+name, [hex(a) for a in attrs], chars[:70]))

if not wait_for("C>", 150, label="boot"): sys.exit(1)
print(post("/drive/swap", {"drive":"A","image":img}))
time.sleep(2)
ev=[]; t=0
for ch in "A:\\MARKIT.EXE":
    if ch == ":":
        ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
               {"t":t+80,"type":"key","key":"KBD_semicolon","pressed":True},
               {"t":t+140,"type":"key","key":"KBD_semicolon","pressed":False},
               {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        t += 300; continue
    pm = {"\\": "KBD_backslash", ".": "KBD_period", " ": "KBD_space"}
    ev += K(pm.get(ch, "KBD_"+ch.lower()), t, 40); t += 70
ev += K("KBD_enter", t+100)
seq(ev, "launch")
if not wait_for("build", 90, label="welcome"): sys.exit(2)
seq(K("KBD_esc",0), "esc-welcome")
dump("tb0")
seq(altchord("o",0) + K("KBD_enter",700), "dialog-open")
dump("tb1")
seq(K("KBD_down",0) + K("KBD_down",700) + K("KBD_down",1400) + K("KBD_down",2100),
    "four-downs")
dump("tb2")
seq(K("KBD_tab",0) + K("KBD_tab",400) + K("KBD_enter",900), "ok-commit")
dump("tb3")
seq(altchord("o",0) + K("KBD_enter",700) + K("KBD_down",1400) + K("KBD_down",2100)
    + K("KBD_down",2800), "reopen-three-downs")
dump("tb4")
seq(K("KBD_esc",0), "cancel")
dump("tb5")
print("THEGATE2 DONE", tag)
