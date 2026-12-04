# Closed-loop absolute pointer move for the DOSBox container.
#
# WHY: a DOS mouse driver integrates RELATIVE mickeys and never learns where the X
# cursor is, so `xmouse.py abs` does not move the guest pointer at all, and a large
# single relative move is clipped by the X screen (measured: -400 px moved only 128).
# This script therefore dead-reckons: it reads the cell MARKIT itself reports on its
# /P telemetry line (0xB800 row 0, "M col,row") and steps toward the target in
# whole-cell increments until the app confirms arrival.
#
# INVARIANT: PX_COL/PX_ROW must be re-calibrated EVERY BOOT against that telemetry --
# the X-px-per-cell ratio varies 2x between boots (window scale), see
# docs/harness-dosbox.md, "CALIBRATE THE POINTER EVERY BOOT". The values below are a
# STARTING GUESS only: 2026-12-04 measured 100 px = 37 cols / 18 rows on two boots,
# earlier boots measured exactly half that.
#
# Run: python3 /root/absmove.py COL ROW [click]     (1-based screen cells)
import sys, re, time, urllib.request, subprocess
TOK = open('/root/.config/dosbox-automation/webserver/api_token').read().strip()
PX_COL, PX_ROW = 3, 5          # starting guess -- see the INVARIANT above
def tel():
    req = urllib.request.Request('http://localhost:8386/api/v1/memory/0xB800/0/160',
                                 headers={'Authorization':'Bearer '+TOK,'Host':'localhost'})
    raw = urllib.request.urlopen(req, timeout=10).read()
    m = re.search(r'M (\d+),(\d+)', raw[0::2].decode('latin-1'))
    return (int(m.group(1)), int(m.group(2))) if m else None
def move(dx, dy, n):
    subprocess.run(['python3','/root/xmouse.py','move',str(dx),str(dy),str(n)],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
def goto(tc, tr, tries=14):
    for _ in range(tries):
        c, r = tel()
        if (c, r) == (tc, tr):
            return True
        dc, dr = tc-c, tr-r
        nc = max(-8, min(8, dc)); nr = max(-5, min(5, dr))
        move(nc*PX_COL, nr*PX_ROW, 1)
        time.sleep(0.45)
    return False
if __name__ == '__main__':
    tc, tr = int(sys.argv[1]), int(sys.argv[2])
    ok = goto(tc, tr)
    print('at %s want %d,%d %s' % (tel(), tc, tr, 'OK' if ok else 'FAILED'))
    if len(sys.argv) > 3 and sys.argv[3] == 'click':
        subprocess.run(['python3','/root/xmouse.py','click','1'],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
        print('clicked')
