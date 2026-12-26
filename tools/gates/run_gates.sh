#!/usr/bin/env bash
# The screen-gate matrix: 10 legs, 50 byte-for-byte comparisons against
# tests/golden/. Runs INSIDE the test container (dosbox-test), where the DOS
# guest, the automation webserver and /dos live.
#
#   tools/gates/run_gates.sh --disk /dos/gate.dsk [--fx-disk /dos/gatefx.dsk] [--tag T]
#
# --disk    A: image carrying MARKIT.EXE + GATE.MD + SAMPLE.MD + LANPARTY.MD
#           (build it with tools/make_disk.sh; it must live under /dos)
# --fx-disk the same plus FX2.TXT and FX3.TXT (the open/save gates)
# --tag     names this run's dumps; defaults to "cur"
#
# Every gate boots a fresh guest: a stale screen from a previous leg has hidden
# a real difference before. Goldens are compared with cmp, so a gate passes only
# if the page is identical -- glyph grid and attribute grid.
#
# The produced dumps are DELETED before the legs start. $OUT defaults to /tmp,
# which survives between runs, and the untagged legs (wrapgate, rowgate, lptest,
# hl124, fx2, fx3) write fixed names — so a dump left by an earlier run would be
# compared, and could pass, even if its leg crashed and wrote nothing at all.
#
# Differential mode (optional, for "does this change the screen at all"): run
# this script twice, once per EXE, with different --tag values, then compare the
# two dump sets directly instead of comparing each to a golden:
#   cmp <out>/sg_a_... <out>/sg_b_...
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
DISK="" FXDISK="" TAG=cur
OUT=${GATE_OUT:-/tmp}
GOLDEN=${GOLDEN_DIR:-$(cd "$HERE/../.." && pwd)/tests/golden}

while [ $# -gt 0 ]; do
  case "$1" in
    --disk) DISK=$2; shift 2 ;;
    --fx-disk) FXDISK=$2; shift 2 ;;
    --tag) TAG=$2; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$DISK" ] || { echo "usage: $0 --disk IMG [--fx-disk IMG] [--tag T]" >&2; exit 2; }
[ -d "$GOLDEN" ] || { echo "no golden dir: $GOLDEN" >&2; exit 2; }

export GATE_OUT=$OUT
LOG=$OUT/gates_$TAG.log
LIST=$(mktemp)
trap 'rm -f "$LIST"' EXIT

# One line per comparison: "<produced dump>|<golden basename>|<label>". This is
# the only place the dump names are written, so the pre-run wipe and the sweep
# can never disagree about what a full matrix looks like.
pairs() {
  local f b c
  for f in "$GOLDEN"/scrgate_*.bin; do b=$(basename "$f" .bin)
    echo "$OUT/sg_${TAG}_${b#scrgate_}.bin|$b|$b"; done
  echo "$OUT/wrapgate.bin|wrapgate|wrapgate"
  for c in nav ovr8 type45 bs25; do echo "$OUT/rg_rowgate.bin_$c.bin|rowgate_$c|rowgate $c"; done
  for f in "$GOLDEN"/spantest_*.bin; do b=$(basename "$f" .bin)
    echo "$OUT/sp_${TAG}_${b#spantest_}.bin|$b|$b"; done
  echo "$OUT/lptest.bin|lptest|lptest"
  for f in "$GOLDEN"/scrollgate_*.bin; do b=$(basename "$f" .bin)
    echo "$OUT/sgate_${TAG}_${b#scrollgate_}.bin|$b|$b"; done
  for f in "$GOLDEN"/menugate_*.bin; do b=$(basename "$f" .bin)
    echo "$OUT/mg_${TAG}_${b#menugate_}.bin|$b|$b"; done
  for f in "$GOLDEN"/hl124_*.bin; do b=$(basename "$f" .bin)
    echo "$OUT/$b.bin|$b|$b"; done
  if [ -n "$FXDISK" ]; then
    echo "$OUT/fx2.bin|fx2|fx2"; echo "$OUT/fx3.bin|fx3|fx3"
  fi
}
pairs >"$LIST"

: >"$LOG"
say() { echo "$@" | tee -a "$LOG"; }

# Up and down are decided by the webserver port, never by pgrep: PID 1 here is
# `sleep infinity` and never reaps, so exited stack members stay as zombie rows
# that pgrep matches forever (measured: nine zombies, port closed, "stack already
# running", BOOT FAIL on every leg after the first).
api_up() { curl -s -m 2 -o /dev/null http://localhost:8386/api/v1/status; }
live() { [ "$(ps -eo stat=,comm= | awk -v n="$1" '$2 == n && $1 !~ /Z/' | wc -l | tr -d ' ')" != 0 ]; }

down() {  # idempotent: no-op when the port is already closed
  api_up || return 0
  /root/gapi.sh shutdown >/dev/null 2>&1
  for _ in $(seq 1 15); do api_up || break; sleep 2; done
  # Never pkill while the guest may still be flushing: only reach for -9 once the
  # API has stopped answering, and then only against live processes.
  for p in dosbox Xvfb x11vnc; do live "$p" && pkill -9 -x "$p" 2>/dev/null; done
  for _ in $(seq 1 5); do api_up || return 0; sleep 2; done
  return 1
}
up() {  # boot, then wait for the DOS prompt (the prompt sits mid-screen: match the line)
  /root/start-stack.sh >"$OUT/stack.log" 2>&1 || return 1
  for _ in $(seq 1 30); do
    sleep 4
    python3 /root/vread.py 2>/dev/null | grep -qE "C>[[:space:]]*$" && return 0
  done
  return 1
}
# Every leg gets its own boot. The gates do not clean up after themselves -- only
# spantest exits MARKIT -- so without this, leg 2 inherits leg 1's open document
# (and, as found on 2026-12-23, inherits a screen with no prompt at all).
leg() { local name=$1; shift
  say "=== LEG $name $(date +%H:%M:%S)"
  down || say "    WARN: stack did not come down cleanly"
  if up; then "$@" >>"$LOG" 2>&1; say "    rc=$?"; else say "    BOOT FAIL"; fi; }

say "=== GATES BEGIN $(date +%H:%M:%S) disk=$DISK tag=$TAG golden=$GOLDEN"
say "    comparisons: $(wc -l <"$LIST" | tr -d ' ')  (wiping their dumps first)"
while IFS='|' read -r prod _gold _label; do rm -f "$prod"; done <"$LIST"

leg scrgate    python3 -u "$HERE/scrgate.py"    "$DISK" "$TAG"
leg wrapgate   python3 -u "$HERE/wrapgate.py"   "$DISK" "$OUT/wrapgate.bin"
leg rowgate    python3 -u "$HERE/rowgate.py"    "$DISK" "$OUT/rowgate.bin"
leg spantest   python3 -u "$HERE/spantest.py"   "$DISK" "$TAG"
leg lptest     python3 -u "$HERE/lptest.py"     "$DISK" "$OUT/lptest.bin" 10
leg scrollgate python3 -u "$HERE/scrollgate.py" "$DISK" "$TAG"
leg menugate   python3 -u "$HERE/menugate.py"   "$DISK" "$TAG"
leg hl124      python3 -u "$HERE/hl124.py"      "$DISK"
if [ -n "$FXDISK" ]; then
  leg fx2 python3 -u "$HERE/fxopen.py" "$FXDISK" "$OUT/fx2.bin" FX2.TXT
  leg fx3 python3 -u "$HERE/fxopen.py" "$FXDISK" "$OUT/fx3.bin" FX3.TXT
fi

say "=== CMP SWEEP $(date +%H:%M:%S)"
fail=0; pass=0
while IFS='|' read -r prod gold label; do
  if [ ! -f "$prod" ]; then say "MISSING $label  ($prod never written)"; fail=$((fail+1)); continue; fi
  if [ ! -f "$GOLDEN/$gold.bin" ]; then say "MISSING $label  (no golden $gold.bin)"; fail=$((fail+1)); continue; fi
  if cmp -s "$prod" "$GOLDEN/$gold.bin"; then pass=$((pass+1)); else say "FAIL $label"; fail=$((fail+1)); fi
done <"$LIST"

say "=== GATES DONE $(date +%H:%M:%S)  pass=$pass fail=$fail"
[ $fail -eq 0 ] && say "MATRIX ALL PASS" || say "MATRIX HAS FAILURES"
down
exit $fail
