# Menu-flow functional A/B gate. Usage: menugate.py <disk> <tag>
# Boots, swaps A:, launches MARKIT.EXE, then a FIXED scripted menu walk with a
# raw 0xB800 dump (4000 B) after each step: /tmp/mg_<tag>_<step>.bin
# Alt chords use the explicit held-Alt event list (hkfunc2 pattern): a K()
# press/release pair releases Alt BEFORE the letter, which types the letter.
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
def dump(name, probe=None):
    settle()
    mem = get("/memory/0xB800/0/4000")
    open("/tmp/mg_%s_%s.bin" % (tag, name), "wb").write(mem)
    r = text().split("\n")
    print("dump %s: %d bytes | row2=%r | status: %s" %
          (name, len(mem), r[2][:14], r[24][:44].strip()))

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
# P2: dismiss welcome, arm the bar (F10) -> File highlighted on the bar
seq(K("KBD_esc",0) + K("KBD_f10",250), "esc+f10")
dump("1bar")
# P3: open File menu, walk selection to the 3rd selectable item (Save)
seq(K("KBD_down",0) + K("KBD_down",350) + K("KBD_down",700), "file-open+walk")
dump("2filewalk")
# P4: Right switches to the Edit dropdown (footprint change), one Down
seq(K("KBD_right",0) + K("KBD_down",350), "to-edit")
dump("3edit")
# P5: Escape closes the menu; text under the box must be restored
seq(K("KBD_esc",0), "esc-close")
dump("4closed")
# P6: Alt+O opens Options; Down x2 lands on Wrap; Enter toggles it (menu closes)
seq(altchord("o",0) + K("KBD_down",500) + K("KBD_down",850) + K("KBD_enter",1300),
    "altO-wrap-toggle")
dump("5wrapoff", probe="word wrap")
# P7: reopen Options, walk to Wrap: the checkmark must show the NEW state
seq(altchord("o",0) + K("KBD_down",500) + K("KBD_down",850), "altO-wrap-reopen")
dump("6reopen")
# P8: Escape: clean close again
seq(K("KBD_esc",0), "esc-close2")
dump("7closed2")
print("MENUGATE DONE", tag)
