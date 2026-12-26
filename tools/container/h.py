#!/usr/bin/env python3
"""Verified input helper: retry on 400/409, confirm on screen.
usage: h.py key <name> [--expect SUBSTR] [--timeout S]
       h.py type <text> <cps> [--expect SUBSTR]
       h.py screen
       h.py rows
"""
import json,sys,time,urllib.request,urllib.error
TOK=open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
def post(path,data):
    req=urllib.request.Request("http://localhost:8386"+path,data=json.dumps(data).encode(),
        headers={"Authorization":"Bearer "+TOK,"Host":"localhost","Content-Type":"application/json"},method="POST")
    return urllib.request.urlopen(req,timeout=20).read()
def screen():
    raw=urllib.request.urlopen(urllib.request.Request("http://localhost:8386/api/v1/memory/0xB800/0/4000",
        headers={"Authorization":"Bearer "+TOK,"Host":"localhost"}),timeout=10).read()
    return bytes(raw[0::2])
def send_seq(events):
    for i in range(5):
        try:
            post("/api/v1/input/sequence",{"events":events}); return True
        except urllib.error.HTTPError as e:
            if e.code in (400,409): time.sleep(1.0); continue
            print("HTTP",e.code,e.read().decode()[:150]); return False
    print("gave up after 5 tries"); return False
def key(k,expect=None,timeout=12):
    ok=send_seq([{"type":"key","key":"KBD_"+k,"pressed":True,"delay_ms":80},
                 {"type":"key","key":"KBD_"+k,"pressed":False,"delay_ms":80}])
    if not ok: return False
    if expect is None: time.sleep(1.2); return True
    t0=time.time()
    while time.time()-t0<timeout:
        if expect.encode() in screen(): return True
        time.sleep(0.5)
    print("NOT FOUND after %.0fs: %r"%(timeout,expect)); return False
def chord(mod,letter):
    send_seq([{"type":"key","key":"KBD_"+mod,"pressed":True,"delay_ms":80}]); time.sleep(0.7)
    key(letter); time.sleep(0.5)
    return send_seq([{"type":"key","key":"KBD_"+mod,"pressed":False,"delay_ms":80}])
mode=sys.argv[1]
if mode=="key":
    k=sys.argv[2]; exp=None; to=12
    if "--expect" in sys.argv: exp=sys.argv[sys.argv.index("--expect")+1]
    if "--timeout" in sys.argv: to=float(sys.argv[sys.argv.index("--timeout")+1])
    print("key ok" if key(k,exp,to) else "key FAILED")
elif mode=="type":
    text=sys.argv[2]; cps=float(sys.argv[3]); exp=None
    if "--expect" in sys.argv: exp=sys.argv[sys.argv.index("--expect")+1]
    post("/api/v1/input/type",{"text":text,"cps":cps})
    if exp:
        t0=time.time()
        while time.time()-t0<20:
            if exp.encode() in screen(): print("type ok"); break
            time.sleep(0.5)
        else: print("type NOT FOUND:",exp)
    else: print("type sent")
elif mode=="screen":
    s=screen().decode("latin-1")
    print("\n".join(s[i:i+80].rstrip() for i in range(0,4000,80) if s[i:i+80].strip()))
elif mode=="rows":
    s=screen()
    for i in range(0,4000,80):
        r=s[i:i+80].rstrip().decode("latin-1")
        if r: print(i,r)
