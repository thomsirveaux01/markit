#!/bin/bash
TOKEN=$(cat /root/.config/dosbox-automation/webserver/api_token)
curl -s -m 5 -H "Authorization: Bearer $TOKEN" -H "Host: localhost" http://127.0.0.1:8386/api/v1/video/text | python3 -c "import json,sys; print(json.load(sys.stdin)[\"text\"])"
