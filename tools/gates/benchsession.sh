#!/bin/bash
# One bench session with proof of which binary executed:
#   benchsession.sh <bench-disk> <exe-byte-count> <host-out-log>
# Stale-log defence: C:\MARKITBK.LOG is deleted while the stack is DOWN, and the
# pulled log's md5 is printed, so a re-read of an earlier run cannot pass as a result.
set -u
DISK=$1; SIZE=$2; LOG=$3
# One run log per out-log: back-to-back sessions must not wipe each other's evidence.
RUNLOG=/tmp/$(basename "$LOG" .log).session.log
: > $RUNLOG
echo "=== BENCHSESSION BEGIN $(date +%H:%M:%S) disk=$DISK size=$SIZE" | tee -a $RUNLOG
/root/gapi.sh shutdown >/dev/null 2>&1
for i in $(seq 1 10); do pgrep -x dosbox >/dev/null 2>&1 || break; sleep 2; done
pkill -9 -x dosbox 2>/dev/null; pkill -9 -x Xvfb 2>/dev/null; pkill -9 -x x11vnc 2>/dev/null; sleep 2
mdel -i "/dos/dos33.img@@8704" ::MARKITBK.LOG 2>/dev/null && echo "stale C: log deleted" | tee -a $RUNLOG || echo "no stale log" | tee -a $RUNLOG
/root/start-stack.sh >/tmp/benchstack.log 2>&1
for i in $(seq 1 40); do sleep 3; python3 /root/vread.py 2>/dev/null | grep -qE "C>" && { echo PROMPT | tee -a $RUNLOG; break; }; done
python3 -u /root/tools/gates/benchrun.py "$DISK" "$SIZE" 2>&1 | tee -a $RUNLOG
/root/gapi.sh shutdown >/dev/null 2>&1
for i in $(seq 1 15); do pgrep -x dosbox >/dev/null 2>&1 || break; sleep 2; done
pkill -9 -x dosbox 2>/dev/null; pkill -9 -x Xvfb 2>/dev/null; pkill -9 -x x11vnc 2>/dev/null; sleep 2
rm -f "$LOG"
if mcopy -o -i "/dos/dos33.img@@8704" ::MARKITBK.LOG "$LOG" 2>/dev/null; then
  echo "LOG PULLED $(wc -c < "$LOG") bytes md5 $(md5sum "$LOG" | cut -c1-12)" | tee -a $RUNLOG
  grep -E "shadow checks|BENCH INVALID" "$LOG" | tee -a $RUNLOG
else
  echo "NO LOG WRITTEN — the run never reached a clean exit" | tee -a $RUNLOG
fi
echo "=== BENCHSESSION END $(date +%H:%M:%S)" | tee -a $RUNLOG
