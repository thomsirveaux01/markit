# Bench runner: <disk> [exe-bytes] — boot-wait, swap, optional proof the swap
# landed (`dir a:` must show exe-bytes), launch A:\MARKIT.EXE /B /P, exit via the
# menu; the caller pulls MARKITBK.LOG off the C: image after shutdown.
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# post() comes from gatelib, which re-reads the bearer token on every request. That
# matters most in THIS script: it restarts the guest (the disk swap) mid-run, and the
# copy this replaced held a token captured at import -- every call after the swap
# came back 401, and the run spent 20 minutes waiting for a screen nobody was typing on.
from gatelib import post, press
def vscreen():
    import subprocess
    return subprocess.run(['python3','/root/vread.py'],capture_output=True,text=True).stdout
def wait_for(sub, budget, poll=5, label=''):
    t0 = time.time()
    while time.time() - t0 < budget:
        if sub in vscreen(): return True
        time.sleep(poll)
    print('[%s] TIMEOUT waiting for %r' % (label, sub)); return False
def type_line(s):
    # ':' is shift+semicolon on this layout; there is no KBD_colon event name.
    ev, t = [], 0
    pm = {' ': 'KBD_space', '\\': 'KBD_backslash', '.': 'KBD_period', '/': 'KBD_slash'}
    for ch in s:
        if ch == ':':
            ev += [{'t':t,'type':'key','key':'KBD_leftshift','pressed':True},
                   {'t':t+80,'type':'key','key':'KBD_semicolon','pressed':True},
                   {'t':t+140,'type':'key','key':'KBD_semicolon','pressed':False},
                   {'t':t+220,'type':'key','key':'KBD_leftshift','pressed':False}]
            t += 300; continue
        k = pm.get(ch, 'KBD_' + ch.lower())
        ev += [{'t':t,'type':'key','key':k,'pressed':True},{'t':t+40,'type':'key','key':k,'pressed':False}]
        t += 70
    return ev + press('KBD_enter', 60)
img = sys.argv[1]
want = sys.argv[2] if len(sys.argv) > 2 else ''
if not wait_for('C>', 240, label='boot'): sys.exit(1)
print(post('/drive/swap', {'drive':'A','image':img}))
time.sleep(2)
if want:
    post('/input/sequence', {'events': type_line('dir a:')}); time.sleep(3)
    s = vscreen()
    if want not in s:
        print('SWAP NOT PROVEN: expected %s bytes in the dir a: listing' % want)
        print(s[:1500]); sys.exit(4)
    print('SWAP PROVEN: A: carries %s bytes' % want)
post('/input/sequence', {'events': type_line('A:\\MARKIT.EXE /B /P')}); time.sleep(1)
post('/input/sequence', {'events': press('KBD_enter')})
if not wait_for('build', 1200, poll=10, label='bench'): sys.exit(2)
time.sleep(2)
post('/input/sequence', {'events': press('KBD_esc')}); time.sleep(2)
post('/input/sequence', {'events': [{'t':0,'type':'key','key':'KBD_leftalt','pressed':True},
    {'t':100,'type':'key','key':'KBD_f','pressed':True},
    {'t':200,'type':'key','key':'KBD_f','pressed':False},
    {'t':300,'type':'key','key':'KBD_leftalt','pressed':False}]}); time.sleep(2)
post('/input/sequence', {'events': press('KBD_up')}); time.sleep(1)
post('/input/sequence', {'events': press('KBD_enter')}); time.sleep(2)
post('/input/sequence', {'events': press('KBD_n')}); time.sleep(2)
# A DIARY build hands the screen to DiaryReport at exit and waits for a key there, so without
# this the run sits at that report until both exit waits expire (the log is already on disk).
post('/input/sequence', {'events': press('KBD_enter')}); time.sleep(2)
if not wait_for('C>', 120, poll=5, label='exit'):
    post('/input/sequence', {'events': press('KBD_esc')})
    if not wait_for('C>', 90, poll=5, label='exit2'): sys.exit(3)
print('BENCHRUN DONE')
