import sys, urllib.request
tok = open('/root/.config/dosbox-automation/webserver/api_token').read().strip()
seg = sys.argv[1] if len(sys.argv) > 1 else '0xB800'
n   = sys.argv[2] if len(sys.argv) > 2 else '4000'
url = 'http://localhost:8386/api/v1/memory/%s/0/%s' % (seg, n)
req = urllib.request.Request(url, headers={'Authorization': 'Bearer ' + tok, 'Host': 'localhost'})
raw = urllib.request.urlopen(req, timeout=10).read()
txt = raw[0::2]  # colour text page: char,attr,char,attr...
rows = [txt[i:i+80].decode('latin-1').rstrip() for i in range(0, min(len(txt), 2000), 80)]
for r, line in enumerate(rows):
    if line.strip(): print("%2d| %s" % (r, line))
