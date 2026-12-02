#!/usr/bin/env python3
"""Verified key send for headless DOSBox: sends a key via the input API and
confirms the BIOS keyboard buffer head (0040:001A) advanced, i.e. the guest
actually enqueued it. The input endpoint returns 200 and silently drops events,
so this delivery check is the only reliable way to drive the TUI."""
import subprocess, sys, time, urllib.request, struct
TOK=lambda:open("/root/.config/dosbox-automation/webserver/api_token").read().strip()
def rd(seg,ofs,n):
    r=urllib.request.Request("http://localhost:8386/api/v1/memory/%s/%s/%d"%(seg,ofs,n),
        headers={"Host":"localhost","Authorization":"Bearer "+TOK()})
    return urllib.request.urlopen(r,timeout=10).read()
def head(): return struct.unpack("<H",rd("0x40","0x1A",2))[0]
def tail(): return struct.unpack("<H",rd("0x40","0x1C",2))[0]
keys=sys.argv[1:]
for k in keys:
    for attempt in range(1,4):
        h0=head()
        subprocess.run(["python3","/root/doskey.py",k],capture_output=True)
        time.sleep(2.5)
        if head()!=h0:
            print("%s: DELIVERED attempt %d (head %02X->%02X, tail %02X)"%(k,attempt,h0,head(),tail()))
            break
        print("%s: dropped attempt %d (head still %02X)"%(k,attempt,h0))
    else:
        print("%s: FAILED after 3 attempts"%k); sys.exit(1)
    time.sleep(1.0)
