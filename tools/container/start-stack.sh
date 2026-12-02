#!/bin/bash
# Start the headless DOSBox stack (idempotent). Run after: container start dosbox-test
#   container exec -d dosbox-test /root/start-stack.sh
if pgrep -f "dosbox-automation-0.85.1.*bin/dosbox" > /dev/null; then
  echo "stack already running"
  exit 0
fi
# clear stale X11 state (rootfs persists /tmp across container stops)
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99
export DISPLAY=:99
Xvfb :99 -screen 0 1024x768x24 >/root/xvfb.log 2>&1 &
sleep 3
DISPLAY=:99 /root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/dosbox-automation >/root/dosbox.log 2>&1 &
x11vnc -display :99 -forever -shared -rfbauth /root/.vncpass -listen 0.0.0.0 -rfbport 5900 -noxdamage -wait 100 >/root/x11vnc.log 2>&1 &
sleep 12
echo "stack started; token: $(cat /root/.config/dosbox-automation/webserver/api_token 2>/dev/null)"
