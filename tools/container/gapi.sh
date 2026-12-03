#!/bin/bash
# dosbox-automation API helper (token read the way that works in this image)
T=$(tr -d "\n" < /root/.config/dosbox-automation/webserver/api_token)
B=http://localhost:8386
h() { curl -s -H "Host: localhost" -H "Authorization: Bearer $T" "$@"; }
case "$1" in
  status) h $B/api/v1/status ;;
  mem)    h "$B/api/v1/memory/$2/$3/$4" ;;
  key)    h -X POST -H "Content-Type: application/json" -d "{\"key\":\"$2\"}" $B/api/v1/input/key ;;
  type)   h -X POST -H "Content-Type: application/json" -d "{\"text\":\"$2\",\"delay_ms\":150}" $B/api/v1/input/type ;;
  frame)  h -o "${2:-/tmp/frame.png}" $B/api/v1/video/frame ;;
  shutdown) h -X POST $B/api/v1/control/shutdown ;;
  *) echo "usage: gapi.sh status|mem|key|type|frame|shutdown" ;;
esac
