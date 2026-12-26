import json, sys, time, urllib.request, urllib.error
TOK = open('/root/.config/dosbox-automation/webserver/api_token').read().strip()
BASE = 'http://localhost:8386/api/v1'
def post(path, obj):
    req = urllib.request.Request(BASE+path, data=json.dumps(obj).encode(),
        headers={'Authorization':'Bearer '+TOK,'Host':'localhost','Content-Type':'application/json'},
        method='POST')
    return urllib.request.urlopen(req, timeout=30).read().decode()
def get(path):
    req = urllib.request.Request(BASE+path,
        headers={'Authorization':'Bearer '+TOK,'Host':'localhost'})
    return urllib.request.urlopen(req, timeout=30).read().decode()
def screen():
    return json.loads(get('/video/text'))['text']
def seq(events, label):
    for attempt in range(3):
        try:
            post('/input/sequence', {'events': events})
            return True
        except urllib.error.HTTPError as e:
            if e.code == 409:
                time.sleep(3); continue
            print('SEQ FAIL', label, e.code, e.read()[:100]); return False
    print('SEQ 409 STUCK', label); return False
def press(k, hold=60):
    return [{'t':0,'type':'key','key':k,'pressed':True},
            {'t':hold,'type':'key','key':k,'pressed':False}]
def wait_for(sub, budget, poll=8, label=''):
    t0 = time.time()
    while time.time() - t0 < budget:
        s = screen()
        if sub in s:
            print('[%s] found %r after %ds' % (label, sub, int(time.time()-t0)))
            return True
        time.sleep(poll)
    print('[%s] TIMEOUT waiting for %r' % (label, sub))
    return False
img = sys.argv[1]
# 1. C: prompt
if not wait_for('C>', 120, label='boot'): sys.exit(1)
# 2. fresh A: swap
print(post('/drive/swap', {'drive':'A','image':img}))
time.sleep(2)
# 3. command line, paced, then Enter
cmd = 'A:\\MARKIT.EXE /B /P'
ev, t = [], 0
for ch in cmd:
    if ch == ':':
        ev += [{'t':t,'type':'key','key':'KBD_leftshift','pressed':True},
               {'t':t+80,'type':'key','key':'KBD_semicolon','pressed':True},
               {'t':t+140,'type':'key','key':'KBD_semicolon','pressed':False},
               {'t':t+220,'type':'key','key':'KBD_leftshift','pressed':False}]
        t += 300
        continue
    pm = {' ': 'KBD_space', '\\': 'KBD_backslash', '.': 'KBD_period', '/': 'KBD_slash'}
    k = pm.get(ch, 'KBD_'+ch.lower())
    ev += [{'t':t,'type':'key','key':k,'pressed':True},
           {'t':t+40,'type':'key','key':k,'pressed':False}]
    t += 70
seq(ev, 'cmdline'); time.sleep(1)
seq(press('KBD_enter'), 'enter'); time.sleep(1)
# 4. bench: welcome box shows build number
if not wait_for('build 6', 300, label='bench'):
    open("/tmp/b61stall.txt","w").write(screen())
    print(screen()[-600:]); sys.exit(1)
time.sleep(2)
# 5. exit: Esc (welcome) -> Alt+F -> Up -> Enter -> n -> Esc (diary) -> C>
seq(press('KBD_esc'), 'esc-welcome'); time.sleep(2)
seq([{'t':0,'type':'key','key':'KBD_leftalt','pressed':True},
     {'t':100,'type':'key','key':'KBD_f','pressed':True},
     {'t':200,'type':'key','key':'KBD_f','pressed':False},
     {'t':300,'type':'key','key':'KBD_leftalt','pressed':False}], 'altf')
time.sleep(2)
seq(press('KBD_up'), 'up'); time.sleep(1)
seq(press('KBD_enter'), 'enter2'); time.sleep(2)
seq(press('KBD_n'), 'no'); time.sleep(2)
if not wait_for('C>', 90, poll=5, label='exit'):
    # maybe the diary report waits for a key
    seq(press('KBD_esc'), 'esc-diary')
    if not wait_for('C>', 60, poll=5, label='exit2'):
        print(screen()[-600:]); sys.exit(1)
print('RUN DONE')
