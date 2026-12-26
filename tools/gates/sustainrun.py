# Sustained-typing driver: hold the app at a human cadence and let it fall behind.
#
#   python3 sustainrun.py <disk> <cmdline> <keys> <gap-ms> [nav]
#
# Every window measured before this one injected a burst and averaged it, which is
# the wrong statistic for a 16-deep keyboard buffer: the average hides the tail,
# and the tail is what fills the buffer and sounds the bell. This driver types
# `keys` characters `gap-ms` apart and leaves the per-key record to the app's own
# diary (DIARY-V4: ms= service time, qa= queue depth at arrival>completion).
#
# `nav` is an optional comma list of moves applied before typing, e.g.
#   "down:5,right:40"   -- 5 down arrows then 40 rights (a mid-paragraph caret)
# Valid names: up down left right home end.
#
# The caller (sustainsession.sh) owns the stack lifecycle and pulls C:\MARKIT.LOG.
import os, sys, time
from gatelib import post, press, K, text, wait_for, wait_prompt, launch, type_line

# Probe builds with the painter or the video flush compiled out never put a pixel
# on screen, so the usual "wait for the welcome box, then read letters back" steps
# cannot work: they would call a healthy run a failure. With this set, the driver
# launches on fixed delays, dismisses the welcome box blind, and reports the
# landing count as unknown. The diary log is the evidence for those runs.
BLIND = os.environ.get("SUSTAIN_NOSCREEN") == "1"

# SUSTAIN_SAVE=1 makes the app write the document back to A: after the typing burst
# (Ctrl+S: the doc already has a name, so no dialog). The file size the caller reads
# off the disk image afterwards is then an exact count of the characters that reached
# the document. The screen-letter count cannot give that mid-document: typing past the
# bottom of the window scrolls earlier letters off the top, so `letters()` stops
# counting landed characters that are no longer visible -- measured 2026-12-24, where
# it reported 61 dropped keys in a run whose diary showed the keyboard buffer never
# exceeded one entry. Keep the screen number as a cross-check, not as the measure.
SAVE = os.environ.get("SUSTAIN_SAVE") == "1"

# SUSTAIN_EXITSAVE=1 writes the document on the way out (answer the Save-changes? prompt with Y)
# instead of sending Ctrl+S after the burst. A burst leaves a long queue behind it, and Ctrl+S joins
# that queue -- it can land before the app has caught up, and runs that were meant to save have been
# seen to never reach a clean exit. Exiting with Y puts the write after the queue has drained, in the
# path every run already takes. The file-size delta on the image is still the exact landing count.
EXITSAVE = os.environ.get("SUSTAIN_EXITSAVE") == "1"

PROSE = ("the quick brown fox jumps over the lazy dog while the cat sleeps by the "
         "warm fire and the rain keeps falling on the old town square where the "
         "market closed early today and nobody seems to mind the quiet much at all ")

KEYNAME = {" ": "KBD_space", ".": "KBD_period", ",": "KBD_comma"}
NAVMAP = {"up": "KBD_up", "down": "KBD_down", "left": "KBD_left", "right": "KBD_right",
          "home": "KBD_home", "end": "KBD_end"}


def seq_wait(t_last_ms, extra_ms=2000):
    """Wait for a posted /input/sequence to finish injecting.

    `post` returns the moment the guest accepts the sequence; it does not wait for the
    events to be delivered. A sequence whose last event is stamped t ms is still being
    injected for t ms after that POST returns, and while it runs the guest answers 409
    to any new sequence. So a sequence must be slept out before reading the screen or
    posting the next one.

    This is what broke the first Phase 1.4 sweep: NAVGAP=500 turned a 45-key nav into a
    22.5-second sequence, the code slept 2 s, read the caret after ~4 of the 5 Downs
    (`00005:001` -- no columns moved), then POSTed the burst into a busy guest, which
    409'd until post's 3x3s retry budget ran out (`SEQ STUCK` / `TYPE SEQ REJECTED` /
    landed=0). At the old NAVGAP=120 the nav was 5.4 s and post's 9 s of retries
    outlasted it by luck, which is why the fault only appeared once nav got slower.
    """
    time.sleep((t_last_ms + extra_ms) / 1000.0)


def letters():
    """Letters visible on screen. The differential across a typing run is the number of characters
    that actually reached the document, which is the one saturation measure that works on a stock
    binary: a keystroke the BIOS dropped because its buffer was full (the beep the user hears) shows
    up here as a letter that never appears. Menu bar, status row and title carry letters too, but
    they are identical in both readings and cancel out."""
    return sum(1 for ch in text() if "a" <= ch <= "z")


def key_for(ch):
    if ch in KEYNAME:
        return KEYNAME[ch]
    if "a" <= ch <= "z":
        return "KBD_" + ch
    raise SystemExit("sustainrun: no key name for %r -- keep PROSE unshifted" % ch)


def main():
    disk, cmdline = sys.argv[1], sys.argv[2]
    nkeys, gap = int(sys.argv[3]), int(sys.argv[4])
    nav = sys.argv[5] if len(sys.argv) > 5 else ""
    if not wait_prompt(120):
        print("NO PROMPT"); return 1
    if BLIND:
        print(post("/drive/swap", {"drive": "A", "image": disk}))
        time.sleep(2)
        if post("/input/sequence", {"events": type_line(cmdline)}) is None:
            print("LAUNCH SEQ REJECTED"); return 1
        # No screen to wait on, so give the app its boot time generously and clear
        # the welcome box twice: an Esc that lands before the app is listening would
        # leave the box up and the whole run would type into the intro.
        time.sleep(14)
        post("/input/sequence", {"events": K("KBD_esc", 0)})
        time.sleep(1)
        post("/input/sequence", {"events": K("KBD_esc", 0)})
        time.sleep(2)
    elif not launch(disk, cmdline):
        return 1
    if nav:
        ev, t = [], 0
        # NAVGAP paces the navigation keys, independently of the typing gap. Deep nav
        # points need it: a caret 95 display rows down is 95 Down presses, and at
        # cycles=150 a scroll costs a couple of hundred ms each, so at the 120 ms nav
        # spacing the BIOS ring overflows DURING navigation. The caret then stops short
        # and the burst measures a shallower edit than was asked for. The readback below
        # is what catches that; this is what prevents it.
        navgap = int(os.environ.get("NAVGAP", "120"))
        for tok in nav.split(","):
            name, _, cnt = tok.partition(":")
            if name not in NAVMAP:
                raise SystemExit("sustainrun: bad nav %r" % name)
            for _ in range(int(cnt or 1)):
                ev += K(NAVMAP[name], t); t += navgap
        post("/input/sequence", {"events": ev})
        # t is one slot past the last event; sleep the whole sequence out before touching
        # the screen or posting again (see seq_wait).
        print("NAV %d keys over %.1fs" % (len(ev) // 2, t / 1000.0))
        seq_wait(t)
        # Read the caret back before typing anything. A nav that clamps against a short
        # line silently measures a different edit from the one the caller asked for, and
        # the page still settles, so nothing downstream notices -- that is precisely how
        # the two dead goldens were captured. The status row is the app's own statement
        # of the caret, so print it and let the sweep assert on it.
        # Print the whole status row beside the slice: the slice is only trustworthy if
        # the row it came from is visible too, and this is a run where a wrong slice
        # would silently move the measurement.
        try:
            row = text().split("\n")[24]
            print("CARETROW:", repr(row.strip()))
            print("CARET after nav:", repr(row[69:80].strip()))
        except Exception as exc:
            print("CARET readback failed:", exc)
    text_to_type = (PROSE * (nkeys // len(PROSE) + 1))[:nkeys]
    want = sum(1 for ch in text_to_type if "a" <= ch <= "z")
    seen_before = letters()
    # NEWLINEEVERY=N presses Enter every N characters, so no paragraph ever grows past N.
    # Same key count, same bytes typed, same cells painted, same document length -- the ONLY
    # difference from the plain ramp is the length of the paragraph under the caret. That is the
    # control for the ByteAtColM diagnosis: the walk in mdtext.pas is O(current line), so if it
    # is what makes the ramp expensive, the legs that cover it (byt, and the fast leg that calls
    # it) collapse here while mv (the splice, exactly line-length+1 per key) stays the same.
    nlevery = int(os.environ.get("NEWLINEEVERY", "0"))
    ev, t = [], 0
    for i, ch in enumerate(text_to_type):
        if nlevery and i and i % nlevery == 0:
            ev += K("KBD_enter", t); t += gap
        ev += K(key_for(ch), t); t += gap
    if nlevery:
        print("NEWLINEEVERY=%d -- %d Enter(s) interleaved, max paragraph %d chars"
              % (nlevery, (nkeys - 1) // nlevery, nlevery))
    if post("/input/sequence", {"events": ev}) is None:
        print("TYPE SEQ REJECTED"); return 1
    # Let the queue drain before the exit keystrokes join it, or the log records
    # the drain rather than the steady state. A burst leaves the whole backlog behind:
    # 60 keys at a 20 ms gap arrive in 1.2 s, and at ~130 ms of service each the last one
    # is still being processed ~8 s later, so a fixed short wait sends the exit chords
    # into a queue that is still 50 keys deep.
    drain = max(12.0, nkeys * max(gap, 20) / 1000.0 + 10.0)
    print("DRAIN %.0fs" % drain)
    time.sleep(drain)
    if BLIND:
        print("LANDED unknown: %d keys injected, screen-blind build (diary log is the record)"
              % nkeys)
    else:
        seen_after = letters()
        got = seen_after - seen_before
        print("LANDED letters=%d of %d injected (screen %d -> %d)%s" % (
            got, want, seen_before, seen_after,
            "" if got >= want else "   %d keys DROPPED by the screen count%s" % (want - got,
            "" if got >= want else " (see DOCBYTES: scrolling under-counts, the file is the count)")))
    print("WANTLETTERS=%d" % want)
    if SAVE and not EXITSAVE:
        # Ctrl+S after the drain: the write itself is outside the measured window.
        post("/input/sequence", {"events": [
            {"t": 0, "type": "key", "key": "KBD_leftctrl", "pressed": True},
            {"t": 100, "type": "key", "key": "KBD_s", "pressed": True},
            {"t": 200, "type": "key", "key": "KBD_s", "pressed": False},
            {"t": 300, "type": "key", "key": "KBD_leftctrl", "pressed": False}]})
        time.sleep(6)
    post("/input/sequence", {"events": press("KBD_leftalt")})
    time.sleep(1)
    post("/input/sequence", {"events": [
        {"t": 0, "type": "key", "key": "KBD_leftalt", "pressed": True},
        {"t": 100, "type": "key", "key": "KBD_f", "pressed": True},
        {"t": 200, "type": "key", "key": "KBD_f", "pressed": False},
        {"t": 300, "type": "key", "key": "KBD_leftalt", "pressed": False}]})
    time.sleep(2)
    post("/input/sequence", {"events": press("KBD_up")}); time.sleep(1)
    post("/input/sequence", {"events": press("KBD_enter")}); time.sleep(2)
    post("/input/sequence", {"events": press("KBD_y" if EXITSAVE else "KBD_n")}); time.sleep(4)
    # ExitApp hands the screen to DiaryReport, which waits for a key before the
    # teardown finishes -- without this the run never returns to the prompt.
    post("/input/sequence", {"events": press("KBD_enter")}); time.sleep(2)
    # Accept any prompt line, not only a bare one: a keystroke left in the BIOS ring when the app
    # quits is echoed onto it (C>\), and insisting on an exact match called a clean run a failure.
    # Two screens can be waiting for a key on the way out, and which one it is depends on how
    # long the run was: the "Save changes?" dialog (Y/N/C -- Enter picks the highlighted Yes, N
    # discards), then DiaryReport, which paints a summary and blocks on any key. A long run is
    # still draining injected keys when the chord lands, so the answer can be consumed by the
    # document instead of the dialog, and at cycles = 150 each repaint is about a second.
    # Proven 2026-12-25 by a two-case probe at cycles = 150: a clean doc exits and writes
    # MARKIT.LOG (1,347 B); a 20-key dirty doc also exits and writes it (4,565 B) but only after
    # extra keys, because the dialog was still up when the driver's single answer arrived. So
    # offer N (dismisses the dialog without a disk write) and Enter (dismisses the report) until
    # the prompt is really there. Outside the measured window -- cannot move a timing number.
    if not wait_for("C>", 90, "prompt"):
        for try_no in range(1, 41):
            post("/input/sequence", {"events": press("KBD_n")})
            time.sleep(2)
            post("/input/sequence", {"events": press("KBD_enter")})
            if wait_for("C>", 15, "prompt%d" % try_no):
                print("PROMPT after %d extra key pair(s) -- exit was still waiting" % try_no)
                break
        else:
            print("STILL NOT AT PROMPT"); print(text()[:800]); return 1
    # Clear anything still queued so it cannot land on the next run's command line.
    post("/input/sequence", {"events": press("KBD_enter")}); time.sleep(1)
    print("SUSTAINRUN DONE keys=%d gap=%d nav=%s" % (nkeys, gap, nav or "-"))
    return 0


sys.exit(main())
