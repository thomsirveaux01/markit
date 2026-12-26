# Open LANPARTY.MD, type N x at the caret (line start), dump 0xB800.
import json, sys, time
from gatelib import post, get, text, press, OUT
img, out, n = sys.argv[1], sys.argv[2], int(sys.argv[3])
def seq(events):
    # gatelib.post already retries 409/401 (3 tries, 3 s apart) and prints why it
    # gave up; it returns None on failure, so the verdict is the return value.
    return post("/input/sequence", {"events": events}) is not None
# Deliberately not gatelib.wait_for: this one takes a poll interval (default 3 s).
def wait_for(sub, budget, poll=3):
    t0=time.time()
    while time.time()-t0 < budget:
        if sub in text(): return True
        time.sleep(poll)
    return False
t0=time.time()
while time.time()-t0 < 90:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": break
    time.sleep(3)
post("/drive/swap", {"drive":"A","image":img}); time.sleep(2)
ev=[]; t=0
cmd = "A:\\MARKIT.EXE A:\\LANPARTY.MD"
for ch in cmd:
    if ch == ":":
        ev += [{"t":t,"type":"key","key":"KBD_leftshift","pressed":True},
               {"t":t+80,"type":"key","key":"KBD_semicolon","pressed":True},
               {"t":t+140,"type":"key","key":"KBD_semicolon","pressed":False},
               {"t":t+220,"type":"key","key":"KBD_leftshift","pressed":False}]
        t += 300; continue
    pm = {"\\":"KBD_backslash",".":"KBD_period"," ":"KBD_space"}
    k = pm.get(ch, "KBD_"+ch.lower())
    ev += [{"t":t,"type":"key","key":k,"pressed":True},{"t":t+40,"type":"key","key":k,"pressed":False}]
    t += 70
seq(ev); time.sleep(1)
seq(press("KBD_enter")); time.sleep(3)
if not wait_for("lanparty", 90): print("NO APP"); sys.exit(1)
seq(press("KBD_esc")); time.sleep(2)
for b in range(0, n, 5):
    seq([e for i in range(min(5, n-b)) for e in (
        {"t":i*150,"type":"key","key":"KBD_x","pressed":True},
        {"t":i*150+40,"type":"key","key":"KBD_x","pressed":False})])
    time.sleep(2)
time.sleep(3)
# settle: dump until two consecutive reads match
prev=None
for i in range(8):
    time.sleep(2)
    mem = get("/memory/0xB800/0/4000")
    if mem == prev: break
    prev = mem
open(out,"wb").write(prev)
print("DUMPED", len(prev), "to", out)
print("row2:", repr(text().split(chr(10))[2][:79]))
print("row3:", repr(text().split(chr(10))[3][:79]))
