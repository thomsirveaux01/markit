#!/bin/bash
# Bench phase 4: variant p4 (x63p4.exe = width cache + bulk-copy walk).
/root/gapi.sh shutdown > /dev/null 2>&1
for i in $(seq 1 10); do pgrep -x dosbox > /dev/null 2>&1 || break; sleep 2; done
pkill -9 -x dosbox 2>/dev/null; pkill -9 -x Xvfb 2>/dev/null; pkill -9 -x x11vnc 2>/dev/null
sleep 1
/root/start-stack.sh > /tmp/startstack.log 2>&1
for i in $(seq 1 15); do
  R=$(curl -s -m 3 -H "Host: localhost" -H "Authorization: Bearer $(tr -d "\n" < /root/.config/dosbox-automation/webserver/api_token)" http://localhost:8386/api/v1/status 2>/dev/null)
  [ -n "$R" ] && { echo "API up"; break; }; sleep 5
done
v=p4
echo "=== VARIANT $v START $(date +%H:%M:%S)"
rm -f /dos/b61$v.dsk /tmp/b61$v.out /tmp/b61$v.log
cp /dos/markit35.DSK /dos/b61$v.dsk
mcopy -o -i /dos/b61$v.dsk /root/x63p4.exe ::MARKIT.EXE
python3 -u /root/b61run.py /dos/b61$v.dsk > /tmp/b61$v.out 2>&1
echo "--- run out:"; tail -4 /tmp/b61$v.out
/root/gapi.sh shutdown > /dev/null 2>&1
for i in $(seq 1 15); do pgrep -x dosbox > /dev/null 2>&1 || break; sleep 2; done
sleep 2
mcopy -o -i "/dos/dos33.img@@8704" ::MARKITBK.LOG /tmp/b61$v.log 2>&1 && echo "LOG PULLED $(wc -c < /tmp/b61$v.log) bytes"
echo "=== ALL DONE $(date +%H:%M:%S)"
