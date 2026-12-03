import json, sys, urllib.request
token = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
events = []
t = 0
for k in sys.argv[1:]:
    key = "KBD_" + k.lower()
    events.append({"t": t, "type": "key", "key": key, "pressed": True})
    events.append({"t": t + 30, "type": "key", "key": key, "pressed": False})
    t += 60
req = urllib.request.Request(
    "http://127.0.0.1:8386/api/v1/input/sequence",
    data=json.dumps({"events": events}).encode(),
    headers={"Authorization": "Bearer " + token, "Host": "localhost",
             "Content-Type": "application/json"},
    method="POST")
try:
    print(urllib.request.urlopen(req, timeout=10).read().decode())
except Exception as e:
    print("ERROR:", e, file=sys.stderr)
    sys.exit(1)
