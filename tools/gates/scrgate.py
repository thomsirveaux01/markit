# Typing-session screen-diff gate. Usage: scrgate.py <disk> <tag>
# Boots, swaps A:, launches MARKIT.EXE with a fixture document as the command-
# line file argument, then a FIXED key sequence with a settle-until-stable raw
# 0xB800 dump (4000 B) after each step: $GATE_OUT/sg_<tag>_<step>.bin.
# Settle: poll until two consecutive dumps are byte-identical (late key
# delivery and repaint lag both surface as dump changes; menugate pattern).
import json, sys, time, hashlib
from gatelib import post, K, OUT, get, text, wait_for
img, tag = sys.argv[1], sys.argv[2]

# step table: (name, key list). Each key is a K() burst appended in order.
def steps():
    st = []
    st.append(("s0loaded", []))
    st.append(("s1down6",  [K("KBD_down", i*220) for i in range(6)]))
    st.append(("s2right20",[K("KBD_right", i*200) for i in range(20)]))
    st.append(("s3type12", [K("KBD_"+c, i*260) for i,c in enumerate("abcdefghijkl")]))
    st.append(("s4bs13",   [K("KBD_backspace", i*240) for i in range(13)]))
    st.append(("s5type8",  [K("KBD_"+c, i*260) for i,c in enumerate("mnopqrst")]))
    st.append(("s6home",   [K("KBD_home", 0)]))
    st.append(("s7type5",  [K("KBD_"+c, i*260) for i,c in enumerate("xyzab")]))
    st.append(("s8del5",   [K("KBD_delete", i*240) for i in range(5)]))
    st.append(("s9tab",    [K("KBD_tab", 0)]))
    st.append(("s10type6", [K("KBD_"+c, i*260) for i,c in enumerate("qwerty")]))
    st.append(("s11l3bs4", [K("KBD_left", i*200) for i in range(3)] +
                           [K("KBD_backspace", 700+i*240) for i in range(4)]))
    st.append(("s12end",   [K("KBD_end", 0)]))
    st.append(("s13type20",[K("KBD_"+c, i*230) for i,c in enumerate("01234567890123456789")]))
    st.append(("s14enter", [K("KBD_enter", 0)]))
    st.append(("s15type10",[K("KBD_z", i*260) for i in range(10)]))
    st.append(("s16ins5",  [K("KBD_insert", 0)] +
                           [K("KBD_q", 250+i*260) for i in range(5)] +
                           [K("KBD_insert", 1800)]))
    st.append(("s17up5r30",[K("KBD_up", i*200) for i in range(5)] +
                           [K("KBD_right", 1100+i*160) for i in range(30)]))
    return st

def settle_dump(name, maxpolls=8):
    prev = None
    for i in range(maxpolls):
        time.sleep(2)
        mem = get("/memory/0xB800/0/4000")
        h = hashlib.md5(mem).hexdigest()[:12]
        if mem == prev:
            open(OUT + "/sg_%s_%s.bin" % (tag, name), "wb").write(mem)
            print("dump %-10s %s (%d B)" % (name, h, len(mem)))
            return
        prev = mem
    open(OUT + "/sg_%s_%s.bin" % (tag, name), "wb").write(prev)
    print("dump %-10s %s UNSTABLE after %d polls" % (name, hashlib.md5(prev).hexdigest()[:12], maxpolls))

t0=time.time(); ok=False
while time.time()-t0 < 90:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": ok=True; break
    time.sleep(3)
if not ok: print("NO PROMPT"); sys.exit(1)
print(post("/drive/swap", {"drive":"A","image":img}))
time.sleep(2)
ev=[]; t=0
cmd = "A:\\MARKIT.EXE A:\\GATE.MD"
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
for name, keys in steps():
    if keys:
        flat = [e for k in keys for e in k]   # K() returns a pair-list; flatten
        post("/input/sequence", {"events":flat})
    settle_dump(name)
print("SCRGATE DONE", tag)
