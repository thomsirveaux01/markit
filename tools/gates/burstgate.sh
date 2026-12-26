#!/bin/bash
# BURST GATE — the acceptance instrument for the performance program.
#
#   burstgate.sh <disk> <shape> <keys> <gap-ms> <cycles> <out-log>
#   burstgate.sh --all <disk> <tag> [disk-for-blank-shape]
#
# Why this exists: every earlier window injected characters at the MEAN service time,
# and an evenly spaced injection at the mean cannot fill a 16-deep keyboard buffer by
# construction -- the queue sits at 1 or 2 forever. That is why the harness never
# reproduced the bell the user hears. A burst does: keys arrive faster than the app can
# service them, the backlog grows, the ring fills, the BIOS drops the key.
#
# The measure is the exact character count in the saved document (`landed=` from the
# file size on the image), never a count of letters on screen -- characters scrolled
# off the window stop being counted while still sitting in the document, which is what
# made the old "keys dropped" number swing from 61 to 13 on the same binary.
#
#   <shape>   mid   = open C:\SAMPLE.MD, caret 5 paragraphs down and 40 columns in
#             blank = no file argument (a true blank doc; nothing scrolls, so the
#                     driver's screen letter count is exact here)
#   <gap-ms>  spacing between keys: 20 ms is ~300 WPM, i.e. as fast as the input layer
#             will push; 83 ms is 120 WPM; 150 ms is 80 WPM
#   <cycles>  300 = 8088 @ 4.77 MHz (the measurement setting). max is the CONTROL: the
#             app services a key in ~2 ms there, so a shortfall at max is the input
#             layer losing keys, not the app -- and a full landing at max with a
#             shortfall at 300 is proof the loss is the app's buffer overflowing.
#
# Acceptance target: landed == injected, and the queue depth the app saw (`qa`) never
# reaching 15 (a full ring reads as 0 -- DiaryQueueKeys only reads the low byte).
#
# Each run restores the pristine fixture to C: first (a run that saves leaves the
# document modified for the next one) and pins cpu_cycles (it has been observed to
# change across a stack restart with nobody editing it).
set -u
CONF=/root/.config/dosbox-automation/dosbox-automation.conf
PINNED=$CONF.cycles-300-perf
IMG="/dos/dos33.img@@8704"
FIX=/root/fixture/SAMPLE.MD

pin() {  # pin <max|300>
  if [ "$1" = max ]; then sed -i "s/^cpu_cycles = .*/cpu_cycles = max/" "$CONF"
  else sed -i "s/^cpu_cycles = .*/cpu_cycles = $1/" "$CONF"; fi
  grep "^cpu_cycles" "$CONF"
}

one() {  # one <disk> <shape> <keys> <gap> <cycles> <out-log>
  local disk=$1 shape=$2 keys=$3 gap=$4 cyc=$5 log=$6 nav="" cmd exit=1
  case $shape in
    mid)   cmd='A:\MARKIT.EXE C:\SAMPLE.MD'; nav="down:5,right:40" ;;
    blank) cmd='A:\MARKIT.EXE'; exit=0 ;;   # no file name: Y would open Save As
    *) echo "burstgate: unknown shape $shape"; return 2 ;;
  esac
  pin "$cyc"
  mcopy -o -i "$IMG" "$FIX" ::SAMPLE.MD || { echo "burstgate: fixture restore FAILED"; return 1; }
  mdel -i "$IMG" ::MARKIT.LOG 2>/dev/null
  echo "#### burst $shape keys=$keys gap=$gap cycles=$cyc exit-save=$exit $(date +%T)"
  SUSTAIN_EXITSAVE=$exit DOCIMG="$IMG" DOC=SAMPLE.MD \
    bash /root/tools/gates/sustainsession.sh "$disk" "$cmd" "$keys" "$gap" "$nav" "$log"
  echo "#### end $shape $(date +%T)"
}

if [ "${1:-}" = "--all" ]; then
  DISK=$2; TAG=$3
  # mid-paragraph is the shape that reproduces the complaint; blank is the control shape
  # the register lists as never measured with a true no-file-argument launch.
  one "$DISK" mid 60 20 300  "/tmp/bg_${TAG}_mid60g20.log"
  one "$DISK" mid 60 83 300  "/tmp/bg_${TAG}_mid60g83.log"
  one "$DISK" mid 30 20 300  "/tmp/bg_${TAG}_mid30g20.log"
  one "$DISK" mid 60 0  300  "/tmp/bg_${TAG}_mid60g0.log"
  one "$DISK" blank 120 20 300 "/tmp/bg_${TAG}_blank120g20.log"
  # Control last: it runs unpinned, and every measurement run above has already finished.
  one "$DISK" mid 60 20 max  "/tmp/bg_${TAG}_mid60g20max.log"
  pin 300
  echo "ALL DONE"
  exit 0
fi

[ $# -eq 6 ] || { echo "usage: burstgate.sh <disk> <shape> <keys> <gap-ms> <cycles> <out-log> | --all <disk> <tag>"; exit 2; }
one "$@"
