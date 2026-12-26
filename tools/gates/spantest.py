# Span-adjacent typing differential gate. Usage: spantest.py <disk> <tag>
# Launches MARKIT.EXE with LANPARTY.MD, then per step: keys + settle-until-
# stable raw 0xB800 dump (4000 B) at $GATE_OUT/sp_<tag>_<step>.bin, plus the status
# line text for caret-position verification. Steps target the code paths of
# SlotTryAdjust: plain in-word insert, insert inside an emphasis span, insert
# beside a '*' delimiter (rescan guard), insert at line start (guard).
import json, sys, time, hashlib
from gatelib import post, K, OUT, get, text, wait_for
img, tag = sys.argv[1], sys.argv[2]

def rights(n, t0=0, step=170):
    ev = []
    for i in range(n):
        ev += K("KBD_right", t0 + i*step)
    return ev
def typek(ch, t0=0):
    return K("KBD_"+ch, t0)

# (name, list of event chunks posted as separate sequences with drains between)
def steps():
    st = []
    # s1: caret 1:1 -> offset 39, insert 'x' (plain in-word, adjust path)
    st.append(("s1plain39", [rights(20), rights(19), typek("x", 500)]))
    # s2: caret ~offset 74, inside *Minecraft* (span-straddle grow)
    st.append(("s2inspan", [rights(17, 0, 220), rights(17, 0, 220), typek("y", 500)]))
    # s3: caret right of the closing '*', insert 'z' (delimiter neighbour -> rescan)
    st.append(("s3byside", [rights(8, 0, 220), typek("z", 500)]))
    # s4: Home then insert at offset 0 (indent-zone guard -> rescan)
    st.append(("s4home0", [K("KBD_home", 0), typek("w", 500)]))
    return st

def settle_dump(name, maxpolls=8):
    prev = None
    for i in range(maxpolls):
        time.sleep(2)
        mem = get("/memory/0xB800/0/4000")
        h = hashlib.md5(mem).hexdigest()[:12]
        if mem == prev:
            open(OUT + "/sp_%s_%s.bin" % (tag, name), "wb").write(mem)
            rows = [l.rstrip() for l in text().split("\n") if l.strip()]
            stl = rows[-1] if rows else ""
            print("dump %-10s %s status=%r" % (name, h, stl[40:70]))
            return
        prev = mem
    open(OUT + "/sp_%s_%s.bin" % (tag, name), "wb").write(prev)
    print("dump %-10s UNSTABLE after %d polls" % (name, maxpolls))

t0=time.time(); ok=False
while time.time()-t0 < 90:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": ok=True; break
    time.sleep(3)
if not ok: print("NO PROMPT"); sys.exit(1)
print(post("/drive/swap", {"drive":"A","image":img}))
time.sleep(2)
ev=[]; t=0
cmd = "A:\\MARKIT.EXE A:\\LANPARTY.MD"
for ch in cmd:
    if ch == ":":
        ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
               {"t":t+80,"type":"key","key":"KBD_semicolon","pressed":True},
               {"t":t+140,"type":"key","key":"KBD_semicolon","pressed":False},
               {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        t += 300; continue
    if ch == "\\": ch = "KBD_backslash"
    elif ch == ".": ch = "KBD_period"
    elif ch == " ": ch = "KBD_space"
    else: ch = "KBD_"+ch.lower()
    ev += K(ch, t, 40); t += 70
ev += K("KBD_enter", t+100)
r = post("/input/sequence", {"events":ev})
if r is None: print("LAUNCH SEQ REJECTED"); sys.exit(3)
time.sleep(3)
if wait_for("build", 45, "welcome"):
    post("/input/sequence", {"events": K("KBD_esc",0)}); time.sleep(2)
else:
    print("NO APP TEXT; screen now:")
    for l in text().split("\n")[:6]: print("  |", l[:78])
for name, chunks in steps():
    for ci, ch in enumerate(chunks):
        post("/input/sequence", {"events": ch})
        time.sleep(2 if ci < len(chunks)-1 else 1)
    settle_dump(name)
# exit the app back to C> for the next run: Alt+F -> Up -> Enter -> n
post("/input/sequence", {"events":[
    {"t":0,"type":"key","key":"KBD_leftalt","pressed":True},
    {"t":100,"type":"key","key":"KBD_f","pressed":True},
    {"t":200,"type":"key","key":"KBD_f","pressed":False},
    {"t":300,"type":"key","key":"KBD_leftalt","pressed":False}]})
time.sleep(2)
post("/input/sequence", {"events": K("KBD_up",0)}); time.sleep(1)
post("/input/sequence", {"events": K("KBD_enter",0)}); time.sleep(2)
post("/input/sequence", {"events": K("KBD_n",0)}); time.sleep(2)
wait_for("C>", 60, "exit")
print("SPANT DONE", tag)