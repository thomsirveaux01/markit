#!/bin/bash
# One sustained-typing session with the same stale-evidence defences as
# benchsession.sh: the stack is restarted, the previous run's log is deleted while
# the stack is DOWN, and the pulled log's md5 is printed beside its size.
#
#   sustainsession.sh <disk> <cmdline> <keys> <gap-ms> <nav> <out-log>
#
# <disk> must carry the DIARY build as MARKIT.EXE (tools/make_disk.sh names it so);
# the log the app writes is C:\MARKIT.LOG -- the swapped-in A: is write-protected in
# the guest, so the CWD (C:\) is the path that lands.
#
# With SUSTAIN_SAVE=1 the driver saves the document back to <disk> after the burst and
# this script prints `DOCBYTES before=... after=... landed=...`: the file-size
# difference is the exact number of characters that reached the document, which is the
# only landing count that survives a run whose view scrolls (see the note in
# sustainrun.py). DOC=<name> picks the file (default SAMPLE.MD).
set -u
# A killed dosbox stays as a zombie row until its parent reaps it, and `pgrep -x`
# matches zombies -- so the usual liveness loop spun to its full budget on every
# session and then SIGKILLed nothing. Liveness means a dosbox that is not Z.
stackdown() { [ "$(ps -eo stat,comm | awk '$2 ~ /dosbox/ && $1 !~ /Z/' | wc -l)" = 0 ]; }

DISK=$1; CMDLINE=$2; KEYS=$3; GAP=$4; NAV=$5; LOG=$6
DOC=${DOC:-SAMPLE.MD}
# Where to read DOC from. A: is write-protected in the guest, so a run meant to save
# its document opens it from C: instead (the DOS 3.3 image, offset 8704) and passes
# DOCIMG here. Default: the A: image under test.
DOCIMG=${DOCIMG:-}
RUNLOG=/tmp/$(basename "$LOG" .log).session.log
# Size of DOC on the image, read with mtools while the guest is down.
docsize() { mdir -i "${DOCIMG:-$DISK}" "::$DOC" 2>/dev/null | awk "/^${DOC%%.*} /{print \$3}" | head -1; }
: > $RUNLOG
echo "=== SUSTAIN BEGIN $(date +%H:%M:%S) disk=$DISK keys=$KEYS gap=$GAP nav=$NAV" | tee -a $RUNLOG
/root/gapi.sh shutdown >/dev/null 2>&1
for i in $(seq 1 10); do stackdown && break; sleep 2; done
pkill -9 -x dosbox 2>/dev/null; pkill -9 -x Xvfb 2>/dev/null; pkill -9 -x x11vnc 2>/dev/null; sleep 2
mdel -i "/dos/dos33.img@@8704" ::MARKIT.LOG 2>/dev/null && echo "stale C: log deleted" | tee -a $RUNLOG || echo "no stale log" | tee -a $RUNLOG
DOCBEFORE=$(docsize); echo "DOCBYTES before=$DOCBEFORE" | tee -a $RUNLOG
/root/start-stack.sh >/tmp/sustainstack.log 2>&1
for i in $(seq 1 40); do sleep 3; python3 /root/vread.py 2>/dev/null | grep -qE "C>" && { echo PROMPT | tee -a $RUNLOG; break; }; done
python3 -u /root/tools/gates/sustainrun.py "$DISK" "$CMDLINE" "$KEYS" "$GAP" "$NAV" 2>&1 | tee -a $RUNLOG
/root/gapi.sh shutdown >/dev/null 2>&1
for i in $(seq 1 15); do stackdown && break; sleep 2; done
pkill -9 -x dosbox 2>/dev/null; pkill -9 -x Xvfb 2>/dev/null; pkill -9 -x x11vnc 2>/dev/null; sleep 2
DOCAFTER=$(docsize)
echo "DOCBYTES after=$DOCAFTER landed=$(( ${DOCAFTER:-0} - ${DOCBEFORE:-0} ))" | tee -a $RUNLOG
rm -f "$LOG"
if mcopy -o -i "/dos/dos33.img@@8704" ::MARKIT.LOG "$LOG" 2>/dev/null; then
  echo "LOG PULLED $(wc -c < "$LOG") bytes md5 $(md5sum "$LOG" | cut -c1-12)" | tee -a $RUNLOG
  head -1 "$LOG" | tee -a $RUNLOG
else
  echo "NO LOG WRITTEN — the run never reached a clean exit" | tee -a $RUNLOG
fi
echo "=== SUSTAIN END $(date +%H:%M:%S)" | tee -a $RUNLOG
