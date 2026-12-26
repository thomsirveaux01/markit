#!/bin/bash
# Full old-vs-new RM bench: old run, pull, new run, pull.
set -x
rm -f /tmp/rbench_old.txt /tmp/rbench_new.txt
python3 -u /root/rarun2.py a || exit 1
/root/gapi.sh shutdown > /dev/null 2>&1
for i in $(seq 1 15); do pgrep -x dosbox > /dev/null 2>&1 || break; sleep 2; done
sleep 2
mcopy -o -i "/dos/dos33.img@@8704" ::BENCH.OUT /tmp/rbench_old.txt && echo OLD-PULLED
/root/start-stack.sh > /tmp/startstack.log 2>&1
for i in $(seq 1 15); do
  R=$(curl -s -m 3 -H "Host: localhost" -H "Authorization: Bearer $(tr -d "\n" < /root/.config/dosbox-automation/webserver/api_token)" http://localhost:8386/api/v1/status 2>/dev/null)
  [ -n "$R" ] && break; sleep 5
done
python3 -u /root/rarun2.py b || exit 1
/root/gapi.sh shutdown > /dev/null 2>&1
for i in $(seq 1 15); do pgrep -x dosbox > /dev/null 2>&1 || break; sleep 2; done
sleep 2
mcopy -o -i "/dos/dos33.img@@8704" ::BENCH.OUT /tmp/rbench_new.txt && echo NEW-PULLED
echo RABENCH-ALL-DONE
