#!/bin/bash
# Start the headless DOSBox stack (idempotent). Run after: container start dosbox-test
#   container exec -d dosbox-test /root/start-stack.sh
#
# LIVENESS IS AN HTTP PROBE, NOT A pgrep. PID 1 in this container is
# `sleep infinity`, which never reaps children, so every dosbox / Xvfb / x11vnc
# that has ever exited stays in the process table as a zombie row forever, and
# `pgrep` still matches those rows (a zombie has an empty cmdline, so `pgrep -f`
# falls back to the name). The old check here therefore answered "stack already
# running" while nothing was listening: measured 2026-12-23 with nine zombie rows
# and port 8386 closed, and every gate leg after the first died with BOOT FAIL.
# An API that answers means up; a refused connection means down. Nothing else
# tells those two apart here.
B=http://localhost:8386
DOSA=/root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/dosbox-automation
TOKEN=/root/.config/dosbox-automation/webserver/api_token

is_up() { curl -s -m 2 -o /dev/null "$B/api/v1/status"; }

# Live (non-zombie) process ids of one command name.
live() { ps -eo stat=,comm= | awk -v n="$1" '$2 == n && $1 !~ /Z/ { print $0 }' | wc -l | tr -d ' '; }

if is_up; then
  echo "stack already running"
  exit 0
fi

# Port closed but a member still alive (Xvfb up, dosbox crashed): clear the live
# ones before rebinding. Zombies are unkillable and harmless now that nothing
# tests for them.
for p in dosbox Xvfb x11vnc; do
  [ "$(live "$p")" != 0 ] && pkill -9 -x "$p"
done
sleep 1

# clear stale X11 state (rootfs persists /tmp across container stops)
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99
export DISPLAY=:99
Xvfb :99 -screen 0 1024x768x24 >/root/xvfb.log 2>&1 &
sleep 3
DISPLAY=:99 "$DOSA" >/root/dosbox.log 2>&1 &
x11vnc -display :99 -forever -shared -rfbauth /root/.vncpass -listen 0.0.0.0 -rfbport 5900 -noxdamage -wait 100 >/root/x11vnc.log 2>&1 &

# Wait for the webserver instead of sleeping a fixed 12 s: the token file appears
# when it is ready, and the port answering is the thing callers actually need.
for _ in $(seq 1 30); do
  sleep 2
  is_up && [ -s "$TOKEN" ] && { echo "stack started; token: $(cat "$TOKEN")"; exit 0; }
done
echo "stack FAILED to start: port $B never answered; see /root/dosbox.log and /root/xvfb.log" >&2
exit 1
