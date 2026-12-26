# Robust file-open probe. Usage: fxopen.py <disk> <outfile> <filename>
# Flow: wait C> -> swap A: -> launch A:\MARKIT -> welcome Esc ->
#       Ctrl+O -> type A:<filename> (verified, one clear+retry) -> Enter ->
#       verify title -> dump rows + 0xB800.
import json, sys, time, urllib.request, urllib.error
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
BASE = "http://localhost:8386/api/v1"
img, out, FNAME = sys.argv[1], sys.argv[2], sys.argv[3]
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
def wait_for(sub, budget, label=""):
    t0 = time.time()
    while time.time() - t0 < budget:
        if sub in text(): return True
        time.sleep(2)
    print("[%s] not seen: %r" % (label, sub)); return False
# --- boot wait
t0=time.time(); ok=False
while time.time()-t0 < 90:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": ok=True; break
    time.sleep(3)
if not ok: print("NO PROMPT"); sys.exit(1)
post("/drive/swap", {"drive":"A","image":img}); time.sleep(3)
# --- launch app: A:\MARKIT  (colon = shift+semicolon)
ev=[{'t':0,'type':'key','key':'KBD_a','pressed':True},{'t':60,'type':'key','key':'KBD_a','pressed':False},
    {'t':200,'type':'key','key':'KBD_leftshift','pressed':True},
    {'t':300,'type':'key','key':'KBD_semicolon','pressed':True},{'t':360,'type':'key','key':'KBD_semicolon','pressed':False},
    {'t':500,'type':'key','key':'KBD_leftshift','pressed':False},
    {'t':650,'type':'key','key':'KBD_backslash','pressed':True},{'t':710,'type':'key','key':'KBD_backslash','pressed':False}]
t=900
for ch in "markit":
    ev+=K("KBD_"+ch, t); t+=150
post("/input/sequence", {"events":ev}); time.sleep(1)
post("/input/sequence", {"events": K("KBD_enter",0)}); time.sleep(2)
if not wait_for("build", 60, "welcome"): sys.exit(1)
post("/input/sequence", {"events": K("KBD_esc",0)}); time.sleep(1.5)
def open_dialog(fname):
    # Ctrl+O
    post("/input/sequence", {"events":[{'t':0,'type':'key','key':'KBD_leftctrl','pressed':True},
        {'t':250,'type':'key','key':'KBD_o','pressed':True},{'t':310,'type':'key','key':'KBD_o','pressed':False},
        {'t':900,'type':'key','key':'KBD_leftctrl','pressed':False}]}); time.sleep(2)
    if not wait_for("File Name", 20, "dialog"): return False
    for attempt in range(2):
        # type A:<fname> — explicit shift segments, 350 ms spacing
        NEEDSH = set(":")
        full = "A:"+fname
        def needsh(ch): return ch.isupper() or ch in NEEDSH
        def keyfor(ch):
            if ch == ":": return "KBD_semicolon"
            if ch == ".": return "KBD_period"
            return "KBD_" + ch.lower()
        # split into shift / no-shift runs
        runs = []
        for ch in full:
            nsh = needsh(ch)
            if runs and runs[-1][0] == nsh: runs[-1][1] += ch
            else: runs.append([nsh, ch])
        ev = []; t = 350
        for nsh, s in runs:
            if nsh:
                ev.append({'t': t-100, 'type':'key','key':'KBD_leftshift','pressed':True})
            else:
                ev.append({'t': t-100, 'type':'key','key':'KBD_leftshift','pressed':False})
            for ch in s:
                ev += K(keyfor(ch), t); t += 350
        ev.append({'t': t, 'type':'key','key':'KBD_leftshift','pressed':False})
        post("/input/sequence", {"events":ev}); time.sleep(8)
        # verify field
        f=text().split("\n")
        fieldrow=[l for l in f if "File Name:" in l]
        val=fieldrow[0].split("File Name:")[1].split("\u2502")[0].strip() if fieldrow else ""
        if val == "A:"+fname:
            post("/input/sequence", {"events": K("KBD_enter",0)}); time.sleep(5)
            t2=text()
            if fname in t2.split("\n")[1]: return True
            print("title did not change; dialog state:", repr(t2.split("\n")[1][:60]))
            # maybe Enter lost: try again
            post("/input/sequence", {"events": K("KBD_enter",0)}); time.sleep(5)
            if fname in text().split("\n")[1]: return True
            return False
        # wrong field: clear and retry
        print("field mismatch %r (want A:%s), clearing" % (val, fname))
        ev=[]
        tt=0
        for i in range(24):
            ev+=K("KBD_backspace", tt); tt+=120
        post("/input/sequence", {"events":ev}); time.sleep(8)
    return False
if not open_dialog(FNAME):
    print("OPEN FAILED"); sys.exit(2)
time.sleep(2)
rows=text().split("\n")
for i in range(0,12):
    print("row%d:" % i, repr(rows[i][:80]))
print("status:", repr(rows[24][40:]))
mem=get("/memory/0xB800/0/4000")
open(out,"wb").write(mem)
print("DUMPED", len(mem), "bytes to", out)
