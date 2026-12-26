#!/usr/bin/env python3
r"""Summarise a DIARY-V4 sustained-typing log (C:\MARKIT.LOG).

    python3 tools/gates/sustainstat.py [--typed] [--rows=A-B] [--gap=MS] <log> [more logs...]

    --typed     keep only records carrying a printable character (32 <= ch < 127). USE THIS for typing
                runs. The driver's navigation keys (down:5,right:40 = 45 keys) are recorded BETWEEN the
                welcome-box Esc and the injected characters, so a row-range slice silently measures
                arrow keys and reports them as typing.

    --scan=NN   keep only records with scancode NN (Down 80, up 72, left 75, right 77). USE THIS for
                motion-key runs such as a scroll sweep; it is the inverse of --typed. It also buckets
                by position in the run, which for a Down-only run is the display row reached.

    --rows=A-B  keep only per-key records A..B (1-based). The log also carries the keys the
                driver itself sends -- Esc off the welcome box, Alt+F/Up/Enter/N to quit -- and
                those repaint whole screens, so leaving them in inflates p90/max with menu work
                that is not typing. Row 1 is the welcome-box Esc; the injected keys follow it.
    --gap=MS    the gap the driver injected at, printed beside the measured cadence.

The complaint this answers is a distribution question, not an average: typing that
keeps up on average and still beeps has a tail. So: percentiles of per-key service
time, the keyboard-buffer depth the app itself saw, and how both move with position
in the line and with the size of the document.

Self-check: the app records the BIOS tick word at each arrival, so the run's own
tick span is an independent clock. sum(ms) must sit inside it; if it does not, the
PIT arithmetic or the run is wrong and nothing below it means anything.
"""
import re
import sys

# DiaryD right-aligns every value, so a field reads as `cel=  12`; the patterns must allow
# those leading spaces or the log parses as having no rows at all.
FIELDS = re.compile(r"(\w+)=\s*(-?\d+)")
# The queue depth is one pair, `qa=NN>MM` (depth at arrival > depth at completion); a plain
# `word=number` scan stops at the `>`, so it needs its own pattern.
QUEUE = re.compile(r"qa=\s*(\d+)\s*>\s*(\d+)")


def parse(path):
    rows = []
    with open(path, encoding="utf-8", errors="replace") as fh:
        head = fh.readline().strip()
        for line in fh:
            if "ms=" not in line or "cel=" not in line:
                continue
            row = {k: int(v) for k, v in FIELDS.findall(line)}
            q = QUEUE.search(line)
            if q:
                row["qa0"], row["qa1"] = int(q.group(1)), int(q.group(2))
            if "ms" in row and "tk" in row:
                rows.append(row)
    return head, rows


def pct(sorted_vals, p):
    if not sorted_vals:
        return 0
    i = min(len(sorted_vals) - 1, int(round(p * (len(sorted_vals) - 1))))
    return sorted_vals[i]


def ms(row):
    return row["ms"] / 10.0


def bucket_table(rows, key, edges, label):
    print("\n  per-key service time by %s" % label)
    print("  %-14s %5s %8s %8s %8s %6s" % ("bucket", "n", "mean", "p90", "max", "maxqa"))
    for lo, hi in edges:
        sel = [r for r in rows if lo <= r.get(key, 0) < hi]
        if not sel:
            continue
        vals = sorted(ms(r) for r in sel)
        print("  %-14s %5d %7.1f  %7.1f %8.1f %6d" % (
            "%d-%d" % (lo, hi - 1) if hi < 10 ** 8 else "%d+" % lo,
            len(sel), sum(vals) / len(sel), pct(vals, 0.90), vals[-1],
            max(r.get("qa0", 0) for r in sel)))


def backlog(rows, cad):
    """Would the BIOS keyboard ring have filled, if these keys had arrived at a steady `cad`?

    The injection layer cannot produce a burst: keys spaced 20 ms apart in host time arrive
    ~160 ms apart in guest time (measured 2026-12-25, mean 160.1 ms with a 2,746 ms worst gap),
    because DOSBox feeds the emulated 8042 one scancode at a time and buffers the rest on its
    side. So queue depth measured through the API is partly the input layer's clumping, not the
    app's. Service time is not: it is measured inside the guest with the 0.1 ms clock. So take
    the measured service times and impose the cadence -- a serial server, key n starts at
    max(arrival_n, finish_{n-1}). Depth is the count of arrived-but-unfinished keys; the ring
    holds 16, and when it is full the BIOS drops the key and beeps.
    Returns (peak depth, keys arriving to a full ring).
    """
    finish, starts, peak, lost = 0.0, [], 0, 0
    for n, r in enumerate(rows):
        a = n * cad                      # arrival time of key n at this cadence
        start = max(finish, a)           # serial server: wait for the previous key
        finish = start + ms(r)
        starts.append(start)
        # A key sits in the ring from arrival until the app reads it, i.e. until it starts.
        depth = (n + 1) - sum(1 for s in starts if s < a)
        if depth > peak:
            peak = depth
        if depth >= 16:
            lost += 1
    return peak, lost


def backlog_table(rows):
    """The acceptance metric: peak ring depth at each human cadence, from measured service times."""
    print("\n  simulated BIOS keyboard-ring depth at a steady cadence (measured service times,")
    print("  synthetic arrival spacing -- the injection layer cannot deliver a real burst)")
    print("  %-18s %6s %10s %12s" % ("cadence", "WPM", "peak depth", "keys to a full ring"))
    for cad, wpm in ((50, 200), (83, 120), (110, 91), (150, 80), (200, 60), (300, 40)):
        peak, lost = backlog(rows, cad)
        print("  %-18s %6d %10d %12d%s" % ("%d ms" % cad, wpm, peak, lost,
                                           "   <-- OVERFLOWS" if peak >= 16 else ""))
    lo, hi = 20, 2000
    while lo < hi - 5:                      # fastest cadence the run survives, by bisection
        mid = (lo + hi) // 2
        if backlog(rows, mid)[0] >= 16:
            lo = mid + 20
        else:
            hi = mid
    print("  fastest cadence that never fills the ring: ~%d ms (~%d WPM)"
          % (hi, int(12000.0 / hi)))


def report(path, lo=None, hi=None, gap=None, typed=False, scan=None):
    head, rows = parse(path)
    print("== %s" % path)
    print("  %s" % head[:118])
    if not rows:
        print("  NO per-key rows (a pre-V4 log has no ms= column?)")
        return
    if typed:
        n0 = len(rows)
        rows = [r for r in rows if 32 <= r.get("ch", -1) < 127]
        print("  typed-only: %d of %d records carry a printable character (the rest are the driver's"
              " nav/motion keys)" % (len(rows), n0))
    if scan is not None:
        # Motion-key runs (a scroll sweep: 200 Down presses) are the opposite of --typed: keep
        # only one scancode. Down is 80, up 72, left 75, right 77. The typed character is 0 for
        # these, so `--typed` would drop every row.
        n0 = len(rows)
        rows = [r for r in rows if r.get("scan", -1) == scan]
        print("  scan-only: %d of %d records carry scancode %d" % (len(rows), n0, scan))
        for n, r in enumerate(rows):
            r["idx"] = n + 1
    if lo is not None or hi is not None:
        rows = rows[(lo or 1) - 1:hi]
        print("  rows sliced to %d per-key records (the driver's own keys, not the launch/exit keys)"
              % len(rows))
    if not rows:
        print("  slice is empty")
        return
    # Arrival cadence, measured in guest time from the arrival tick word. The driver injects at a
    # gap in host time; an emulator that is not running at 1:1 changes what the guest actually sees,
    # and a run whose real cadence is slower than intended does not test the buffer at all.
    if len(rows) > 2:
        d = [(rows[i + 1]["tk"] - rows[i]["tk"]) * 54.925 for i in range(len(rows) - 1)]
        d = [x for x in d if 0 <= x < 60000]
        cad = sum(d) / len(d)
        print("  arrival cadence (guest time, from tk): mean %.1f ms  max %.1f ms%s"
              % (cad, max(d), "" if gap is None else "   injected gap: %d ms" % gap))
    vals = sorted(ms(r) for r in rows)
    total = sum(r["ms"] for r in rows) / 10.0
    span = ((rows[-1]["tk"] - rows[0]["tk"]) * 54.925) + ms(rows[-1])
    print("  keys=%d  ms: min %.1f p50 %.1f p90 %.1f p99 %.1f max %.1f  mean %.1f" % (
        len(rows), vals[0], pct(vals, 0.50), pct(vals, 0.90), pct(vals, 0.99),
        vals[-1], sum(vals) / len(vals)))
    print("  clock cross-check: sum(ms)=%.0f vs tick span=%.0f  (%.1f%% of the run spent in keys)"
          % (total, span, 100.0 * total / span if span else 0.0))
    qa0 = [r.get("qa0", 0) for r in rows]
    qa1 = [r.get("qa1", 0) for r in rows]
    print("  keyboard buffer at arrival: max %d  mean %.2f   at completion: max %d" % (
        max(qa0), sum(qa0) / len(qa0), max(qa1)))
    print("  keys arriving with >=8 already queued: %d of %d" % (
        sum(1 for q in qa0 if q >= 8), len(rows)))
    backlog_table(rows)
    # The anomaly the decomposition has to explain: keys that wrote no cells and scanned no
    # characters still cost tens of milliseconds. Print them rather than averaging them away.
    idle_keys = [r for r in rows if r.get("cel", 0) == 0 and r.get("scn", 0) == 0]
    if idle_keys:
        iv = sorted(ms(r) for r in idle_keys)
        print("\n  keys that wrote ZERO video cells and scanned ZERO wrap characters: %d of %d"
              % (len(idle_keys), len(rows)))
        print("  their service time: p50 %.1f p90 %.1f max %.1f ms  (all keys: p50 %.1f p90 %.1f)"
              % (pct(iv, 0.50), pct(iv, 0.90), iv[-1], pct(vals, 0.50), pct(vals, 0.90)))
    bucket_table(rows, "curlen", [(0, 20), (20, 40), (40, 60), (60, 80), (80, 160),
                                  (160, 320), (320, 10 ** 9)], "columns into the line")
    bucket_table(rows, "lines", [(0, 3), (3, 6), (6, 12), (12, 25), (25, 10 ** 8)],
                 "document size (lines)")
    if scan is not None:
        # A scroll sweep's question is whether the cost grows as you go deeper, so bucket by the
        # key's position in the run: on a Down-only run, position IS the display row reached.
        bucket_table(rows, "idx", [(1, 26), (26, 51), (51, 76), (76, 101), (101, 126),
                                   (126, 151), (151, 176), (176, 10 ** 8)],
                     "position in the run (display row for a Down-only run)")
    print("\n  first 3 / last 6 keys")
    for r in rows[:3] + rows[-6:]:
        print("    ms=%6.1f qa=%d>%d curlen=%3d lines=%3d cel=%4d drw=%4d scn=%5d" % (
            ms(r), r.get("qa0", 0), r.get("qa1", 0), r.get("curlen", 0),
            r.get("lines", 0), r.get("cel", 0), r.get("drw", 0), r.get("scn", 0)))


def main(argv):
    lo = hi = gap = None
    typed = False
    scan = None
    logs = []
    for a in argv:
        if a.startswith("--rows="):
            s = a.split("=", 1)[1].split("-")
            lo = int(s[0]) if s[0] else None
            hi = int(s[1]) if len(s) > 1 and s[1] else None
        elif a.startswith("--gap="):
            gap = int(a.split("=", 1)[1])
        elif a.startswith("--scan="):
            scan = int(a.split("=", 1)[1])
        elif a == "--typed":
            typed = True
        else:
            logs.append(a)
    if not logs:
        sys.exit(__doc__)
    for p in logs:
        report(p, lo, hi, gap, typed, scan)


main(sys.argv[1:])
