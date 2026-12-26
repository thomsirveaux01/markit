#!/usr/bin/env python3
# Theme-change gate for the BarBlankNeeded fix. Usage: themegate.py <disk> <tag>
# Boots, swaps A:, launches MARKIT.EXE, dismisses the welcome, then:
#   Alt+O (Options) -> Enter (Display dialog opens, MenuItem=0) ->
#   Down x2 (two theme previews; every preview = ApplyTheme + RefreshTheme) ->
#   Tab Tab Enter (OK commits) -> Alt+O -> Enter -> Esc (Cancel restores the
#   original theme -- another RefreshTheme + bar repaint).
# Raw 0xB800 dumps (4000 B) after each step: /tmp/mg_<tag>_<step>.bin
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
def settle(rounds=10):
    prev = None
    for i in range(rounds):
        cur = text()
        if cur == prev: return True
        prev = cur
        time.sleep(1.0)
    return False
def dump(name):
    settle()
    mem = get("/memory/0xB800/0/4000")
    open("/tmp/mg_%s_%s.bin" % (tag, name), "wb").write(mem)
    r = text().split("\n")
    print("dump %s: %d bytes | bar=%r | status: %s" %
          (name, len(mem), r[2][:30], r[24][:44].strip()))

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
# T0: dismiss welcome -- baseline bar, original theme
seq(K("KBD_esc",0), "esc-welcome")
dump("th0")
# T1: Options menu opens (MenuItem=0 = Display)
seq(altchord("o",0), "altO")
dump("th1")
# T2: Enter opens the Display dialog (live preview begins)
seq(K("KBD_enter",0), "dialog-open")
dump("th2")
# T3: two theme previews (each = ApplyTheme -> RefreshTheme -> full repaint)
seq(K("KBD_down",0) + K("KBD_down",600), "theme-preview")
dump("th3")
# T4: Tab -> Rows, Tab -> OK, Enter commits
seq(K("KBD_tab",0) + K("KBD_tab",400) + K("KBD_enter",900), "ok-commit")
dump("th4")
# T5: reopen, Enter, Esc -- Cancel restores the original theme
seq(altchord("o",0) + K("KBD_enter",600) + K("KBD_esc",1300), "cancel-restore")
dump("th5")
print("THEGATE DONE", tag)
