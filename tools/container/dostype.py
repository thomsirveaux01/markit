import json, sys, urllib.request
token = open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
text = sys.argv[1]
if not text.endswith("\n"):
    text += "\n"
req = urllib.request.Request(
    "http://127.0.0.1:8386/api/v1/input/type",
    data=json.dumps({"text": text}).encode(),
    headers={"Authorization": "Bearer " + token, "Host": "localhost",
             "Content-Type": "application/json"},
    method="POST")
try:
    print(urllib.request.urlopen(req, timeout=10).read().decode())
except Exception as e:
    print("ERROR:", e, file=sys.stderr)
    sys.exit(1)
