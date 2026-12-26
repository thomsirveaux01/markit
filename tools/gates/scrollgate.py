# Scroll-translation differential gate. Usage: scrollgate.py <disk> <tag>
# Opens SAMPLE.MD, then staged key bursts with a settle-stable 0xB800 dump
# after each: 30 Downs (crosses the scroll boundary), 30 Ups (scroll back up),
# edits after scrolling, and PageDown/PageUp jumps (the MarkAllDirty fallback
# path). Pre-fix vs post-fix EXEs must produce byte-identical dumps.
import json, sys, time
from gatelib import post, get, text, press, OUT
img, tag = sys.argv[1], sys.argv[2]
def seq(events):
    # gatelib.post already retries 409/401 (3 tries, 3 s apart) and prints why it
    # gave up; it returns None on failure, so the verdict is the return value.
    return post("/input/sequence", {"events": events}) is not None
def burst(key, n, step=160):
    ev=[]
    for i in range(n):
        ev += [{"t":i*step,"type":"key","key":key,"pressed":True},
               {"t":i*step+40,"type":"key","key":key,"pressed":False}]
    return ev
def dump(name):
    prev=None
    for i in range(10):
        time.sleep(2)
        mem = get("/memory/0xB800/0/4000")
        if mem == prev: break
        prev = mem
    open(OUT + "/sgate_%s_%s.bin" % (tag, name), "wb").write(prev)
    rows=[l.rstrip() for l in text().split("\n") if l.strip()]
    stl = rows[-1] if rows else ""
    print("dump %-8s status=%r" % (name, stl[30:60]))
t0=time.time()
while time.time()-t0 < 90:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": break
    time.sleep(3)
else:
    print("NO PROMPT"); sys.exit(1)
post("/drive/swap", {"drive":"A","image":img}); time.sleep(2)
ev=[]; t=0
cmd = "A:\\MARKIT.EXE A:\\SAMPLE.MD"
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
seq(press("KBD_enter"))
# poll for the file-arg load: the status line shows a transient "Untitled"
# before SAMPLE.MD loads, so only the doc title is a reliable ready signal
t0 = time.time()
while time.time() - t0 < 120:
    if "notebook" in text().lower():
        break
    time.sleep(3)
else:
    print("NO APP"); sys.exit(1)
seq(press("KBD_esc")); time.sleep(2)
dump("s0loaded")
seq(burst("KBD_down", 15)); time.sleep(3); dump("d15")
seq(burst("KBD_down", 15)); time.sleep(3); dump("d30")
seq(burst("KBD_up", 15));   time.sleep(3); dump("u15")
seq(burst("KBD_up", 15));   time.sleep(3); dump("u30")
seq(burst("KBD_x", 5));     time.sleep(3); dump("editscroll")
seq(burst("KBD_pagedown", 2)); time.sleep(3); dump("pgdn")
seq(burst("KBD_x", 3));     time.sleep(3); dump("editjump")
seq(burst("KBD_pageup", 2));   time.sleep(3); dump("pgup")
print("SCROLLGATE DONE", tag)
