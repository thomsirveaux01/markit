"""Hold a modifier, tap a key, release -- with generous pauses.
Usage: holdkey.py <modifier> <key>  e.g. holdkey.py KBD_leftctrl KBD_b"""
import json, sys, time, urllib.request
TOK = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
HDR = {"Authorization": "Bearer " + TOK, "Host": "localhost",
       "Content-Type": "application/json"}
def send(k, pressed):
    req = urllib.request.Request("http://127.0.0.1:8386/api/v1/input/sequence",
        data=json.dumps({"events":[{"type":"key","key":k,"pressed":pressed,
                                    "delay_ms":0}]}).encode(), headers=HDR, method="POST")
    urllib.request.urlopen(req, timeout=10).read()
mod, key = sys.argv[1], sys.argv[2]
send(mod, True);  time.sleep(0.5)
send(key, True);  time.sleep(0.05)
send(key, False); time.sleep(0.9)
send(mod, False); time.sleep(0.6)
print("held %s + %s injected" % (mod, key))
