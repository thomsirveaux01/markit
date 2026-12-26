"""Genuinely HELD shift: press, pause, arrow, pause, release.
The doskey.py combo fires shift-make/arrow/shift-break as one burst, so the
BIOS has cleared the flag by the time the app reads it. Separating them with
real delays gives the app a window in which shift is physically down."""
import json, time, urllib.request
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
HDR = {"Authorization": "Bearer " + TOK, "Host": "localhost",
       "Content-Type": "application/json"}
def send(k, pressed):
    req = urllib.request.Request("http://127.0.0.1:8386/api/v1/input/sequence",
        data=json.dumps({"events":[{"type":"key","key":k,"pressed":pressed,
                                    "delay_ms":0}]}).encode(), headers=HDR, method="POST")
    urllib.request.urlopen(req, timeout=10).read()
send("KBD_leftshift", True);  time.sleep(0.5)
send("KBD_down", True);       time.sleep(0.05)
send("KBD_down", False);      time.sleep(0.9)
send("KBD_leftshift", False); time.sleep(0.6)
print("held-shift Down injected")
