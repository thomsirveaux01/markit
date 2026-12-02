#!/bin/bash
# Robust boot: waits for Z:, mounts C: + A: with verify+retry, boots C:
TOKEN=$(cat /root/.config/dosbox-automation/webserver/api_token)
screen() {
  curl -s -m 5 -H "Host: localhost" -H "Authorization: Bearer $TOKEN" \
    http://127.0.0.1:8386/api/v1/video/text | python3 -c "import json,sys; print(json.load(sys.stdin)['text'])" 2>/dev/null
}
type_cmd() { python3 /root/dostype.py "$1" > /dev/null 2>&1; }
try_mount() {
  local cmd="$1" expect="$2" i
  for i in 1 2 3 4 5 6; do
    type_cmd "$cmd"
    sleep 2
    if screen | grep -q "$expect"; then
      echo "OK: $expect"
      return 0
    fi
    echo "  retry $i"
  done
  echo "FAILED: $cmd"
  return 1
}
for i in $(seq 1 30); do
  screen | grep -q 'Z:\\\\>' && break
  sleep 1
done
echo "--- Z: prompt ready"
try_mount "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40" "Drive number 2 mounted" || exit 1
try_mount "mount a /dos/mktest-A.DSK -t floppy" "mounted as A drive" || exit 1
type_cmd "boot -l c"
sleep 12
if screen | grep -q '^C>'; then
  echo "--- C> prompt ready"
else
  echo "FAILED: no C> prompt"; screen | tail -5
  exit 1
fi
