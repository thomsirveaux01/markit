# hl124.py — highlight regression check for the span-cache fix.
import json, sys, time
from gatelib import post, K, OUT, get, text, wait_for
img = sys.argv[1]
def altchord(letter, t):
    return [{"t":t,"type":"key","key":"KBD_leftalt","pressed":True},
            {"t":t+100,"type":"key","key":"KBD_"+letter,"pressed":True},
            {"t":t+200,"type":"key","key":"KBD_"+letter,"pressed":False},
            {"t":t+300,"type":"key","key":"KBD_leftalt","pressed":False}]
def settle(polls=10, gap=2):
    """Poll the page until two consecutive reads agree.

    A fixed sleep can grab the page mid-reflow, and a mid-reflow page settles just
    fine afterwards, so nothing downstream can tell it apart from a real state. That
    is how the original 4wrapon golden was captured. See the round-trip check below.
    """
    prev = None
    for _ in range(polls):
        time.sleep(gap)
        mem = get("/memory/0xB800/0/4000")
        if mem == prev:
            return mem
        prev = mem
    return prev

def dump(name):
    mem = settle()
    open(OUT + "/hl124_%s.bin" % name, "wb").write(mem)
    r = text().split("\n")
    print("dump %-8s %d bytes | title=%r | row2=%r" % (name, len(mem), r[1][:50], r[2][:40]))

t0=time.time(); ok=False
while time.time()-t0 < 120:
    lines=[l.rstrip() for l in text().split("\n") if l.strip()]
    if lines and lines[-1].strip()=="C>": ok=True; break
    time.sleep(3)
if not ok: print("NO PROMPT"); sys.exit(1)
print(post("/drive/swap", {"drive":"A","image":img})); time.sleep(3)

# cd to A: first so the file argument resolves against A:\
post("/input/sequence", {"events": [{"t":0,"type":"key","key":"KBD_leftshift","pressed":True},
    {"t":100,"type":"key","key":"KBD_a","pressed":True},{"t":160,"type":"key","key":"KBD_a","pressed":False},
    {"t":300,"type":"key","key":"KBD_semicolon","pressed":True},{"t":360,"type":"key","key":"KBD_semicolon","pressed":False},
    {"t":500,"type":"key","key":"KBD_leftshift","pressed":False},
    {"t":600,"type":"key","key":"KBD_enter","pressed":True},{"t":660,"type":"key","key":"KBD_enter","pressed":False}]})
time.sleep(2)
if not wait_for("A>", 15, "A-prompt"): print("no A> prompt"); sys.exit(2)
# type launch line: markit sample.md  (no shift needed)
runs = [(False,"markit sample.md")]
ev=[]; t=350
for nsh, s in runs:
    ev.append({'t':t-100,'type':'key','key':'KBD_leftshift','pressed':nsh})
    for ch in s:
        if ch==":": k="KBD_semicolon"
        elif ch=="\\": k="KBD_backslash"
        elif ch==".": k="KBD_period"
        elif ch==" ": k="KBD_space"
        else: k="KBD_"+ch.lower()
        ev += K(k, t); t += 300
ev.append({'t':t,'type':'key','key':'KBD_leftshift','pressed':False})
post("/input/sequence", {"events":ev})
# rules: verify the echoed command line BEFORE Enter
ok_echo = wait_for("sample.md", 25, "cmd-echo")
scr = [l for l in text().split("\n") if l.strip()]
print("echo:", repr(scr[-1][:60]))
if not ok_echo:
    print("echo incomplete - aborting for manual fix"); sys.exit(2)
post("/input/sequence", {"events": K("KBD_enter",0)}); time.sleep(3)
if not wait_for("build", 60, "welcome"): sys.exit(1)
post("/input/sequence", {"events": K("KBD_esc",0)}); time.sleep(3)
if not wait_for("sample.md", 30, "title"): print("(title check off - continuing)")
dump("1open")

# user repro: cursor to line 2, press Enter, header must stay colored
post("/input/sequence", {"events": K("KBD_down",0) + K("KBD_enter",500)}); time.sleep(2)
dump("2enter")

# wrap off then on via Options > Wrap
post("/input/sequence", {"events": altchord("o",0) + K("KBD_down",500) + K("KBD_down",850) + K("KBD_enter",1300)}); time.sleep(2)
dump("3wrapoff")
post("/input/sequence", {"events": altchord("o",0) + K("KBD_down",500) + K("KBD_down",850) + K("KBD_enter",1300)}); time.sleep(2)
dump("4wrapon")

# Wrap off then on leaves the document and the caret untouched, so the BODY must come
# back exactly as it was before the pair of toggles. Row 24 is excluded on purpose: it
# carries a transient message that reads "Loaded 5408B 130L" before the toggles and
# "Wrap on" after them, so the two pages legitimately differ there and nowhere else.
# The original 4wrapon golden fails this test against its own capture: its body is
# byte-identical to 3wrapoff's (7 cells differ between them, all of them the status
# bar's "Wrap off" text) -- the wrap message had cleared while the body still held the
# wrap-off layout, i.e. the dump raced the second toggle's keystrokes. That is a
# transient, not a state any correct build sits in, which is why every build since has
# "missed" it by ~1,050 cells. Refuse to finish green on it.
BODY = range(2 * 80, 24 * 80)     # rows 2..23: the text area, no chrome, no status row
a = open(OUT + "/hl124_2enter.bin", "rb").read()
b = open(OUT + "/hl124_4wrapon.bin", "rb").read()
d = [i for i in BODY if a[i] != b[i]]
print("wrap round-trip: %d bytes of the text area differ from the pre-toggle page" % len(d))
if d:
    print("HL124 ABORTED -- wrap off/on did not restore the layout; not recording it as a reference")
    sys.exit(4)
# The status row is the app's own statement of the wrap state, so check that it says so.
if not wait_for("Wrap on", 15, "wrap indicator back on"):
    print("HL124 ABORTED: status row reads %r, expected the wrap-on indicator"
          % (text().split("\n")[24][28:60],))
    sys.exit(4)
print("HL124 DONE")
