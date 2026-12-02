#!/bin/bash
TOKEN=$(cat /root/.config/dosbox-automation/webserver/api_token)
screen() { curl -s -m 5 -H "Host: localhost" -H "Authorization: Bearer $TOKEN" \
  http://127.0.0.1:8386/api/v1/video/text | python3 -c "import json,sys; print(json.load(sys.stdin)['text'])" 2>/dev/null; }
type_cmd() { python3 /root/dostype.py "$1" > /dev/null 2>&1; }
for i in $(seq 1 30); do screen | grep -q 'Z:\\' && break; sleep 1; done
echo "--- Z: ready"
for i in 1 2 3; do
  type_cmd "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40"; sleep 2
  screen | grep -q "Drive number 2 mounted" && break
done
screen | grep -q "Drive number 2 mounted" && echo "OK: C: mounted" || { echo "FAILED mount"; exit 1; }
type_cmd "boot -l c"
echo "BOOT ISSUED (AUTOEXEC launches MKTB C:\TABTEST.MD)"
