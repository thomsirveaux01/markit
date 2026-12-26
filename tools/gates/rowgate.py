# Row-mask render gate (M3): the shapes the row-level dirty mask newly skips.
# Mid-paragraph overwrite (shift-0 anchor), a 45-char typed cascade across
# row edges (declined keys + anchor + rows below), then a backspace cascade.
# Usage: rowgate.py <disk> <outfile>
import json, sys, time
from gatelib import post, K, OUT, get, text, wait_for
img, out = sys.argv[1], sys.argv[2]
def burst(key, n, pace):
    return [e for i in range(n) for e in K(key, i*pace)]
def seq(events, label):
    # gatelib.post already retries 409/401 (3 tries, 3 s apart) and prints why it
    # gave up; it returns None on failure, so the verdict is the return value.
    return post("/input/sequence", {"events": events}) is not None
def settle_dump(name, maxpolls=10):
    prev = None
    for i in range(maxpolls):
        time.sleep(2)
        mem = get("/memory/0xB800/0/4000")
        if mem == prev:
            open(OUT + "/rg_%s_%s.bin" % (out.rsplit("/",1)[-1], name), "wb").write(mem)
            print("dump %-12s %d B" % (name, len(mem)))
            return
        prev = mem
    open(OUT + "/rg_%s_%s.bin" % (out.rsplit("/",1)[-1], name), "wb").write(prev)
    print("dump %-12s UNSTABLE" % name)
# boot: clean C> as the LAST non-empty line
t0 = time.time(); ok = False
while time.time() - t0 < 90:
    lines = [l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip() == "C>": ok = True; break
    time.sleep(3)
if not ok: print("NO CLEAN PROMPT"); sys.exit(1)
# swap-verify: a swap issued while the stack is still initializing is lost
# silently (guest answers "Bad command" later); verify A: carries the fixture
for attempt in range(4):
    print(post("/drive/swap", {"drive":"A","image":img}))
    time.sleep(2)
    post("/reset/type", {"text": "dir a:\\"}) if False else None
    import subprocess
    subprocess.run(["python3","/root/dostype.py","dir a:\\"], timeout=30)
    time.sleep(2)
    if "GATE" in text(): break
    print("SWAP NOT VISIBLE, retry", attempt)
    time.sleep(3)
else:
    print("SWAP DEAD"); sys.exit(2)
import subprocess
subprocess.run(["python3","/root/dostype.py","A:\\MARKIT.EXE A:\\GATE.MD"], timeout=60)
pass
if not wait_for("build", 45, "welcome"): sys.exit(3)
seq(K("KBD_esc", 0), "esc"); time.sleep(2)
# step 1: Home, right x30 (mid first display row)
seq(K("KBD_home",0) + burst("KBD_right", 30, 120), "nav"); time.sleep(2)
settle_dump("nav")
# step 2: type 45 chars -- overflows the row mid-run (declined keys + anchor)
seq(burst("KBD_x", 45, 170), "type45"); time.sleep(2)
settle_dump("type45")
# step 3: overwrite mode, 8 chars mid-paragraph (shift-0 path)
seq(K("KBD_insert",0) + burst("KBD_q", 8, 170) + K("KBD_insert", 1600), "ovr8")
time.sleep(2)
settle_dump("ovr8")
# step 4: backspace cascade x25 (negative-shift reflow)
seq(burst("KBD_backspace", 25, 160), "bs25"); time.sleep(2)
# Delivery is asserted here, not assumed. A keystroke dropped by the BIOS keyboard
# ring is never seen by the app at all, so what follows is a perfectly legal screen
# of a SHORTER edit -- and it settles, so settle_dump sees nothing wrong with it.
# The original bs25 golden was captured exactly that way: rebuilding its page from
# tests/fixtures/gate.md and this leg's own keystrokes leaves 31 characters where 25
# backspaces leave 28, and the page's own status row agrees (00001:062 where a full
# burst gives 00001:059) -- 22 of 25 arrived. No build has been able to "pass" it
# since, because current builds deliver all 25.
# The status row is the app's own statement of the caret, so wait for the position a
# full burst must produce and refuse to record a page that came from a lost burst.
if not wait_for("00001:059", 25, "bs25 caret after 25 backspaces"):
    print("BS25 UNDELIVERED: status row reads %r, expected 00001:059"
          % (text().split("\n")[24][69:80],))
    print("ROWGATE ABORTED -- not recording a page for an edit that did not happen")
    sys.exit(4)
settle_dump("bs25")
rows = text().split("\n")
print("status:", repr(rows[24][55:]))
print("ROWGATE DONE")
