import json, urllib.request, os
tok = open(os.path.expanduser("/root/.config/dosbox-automation/webserver/api_token")).read().strip()
req = urllib.request.Request("http://127.0.0.1:8386/api/v1/video/text",
    headers={"Authorization": "Bearer " + tok, "Host": "localhost"})
print(json.load(urllib.request.urlopen(req, timeout=5))["text"])
