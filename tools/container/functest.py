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
    for attempt in range(4):
        try:
            post('/input/sequence', {'events': events})
            return True
        except urllib.error.HTTPError as e:
            if e.code == 409:
                time.sleep(3); continue
            print('SEQ FAIL', label, e.code, e.read()[:120]); return False
    print('SEQ 409 STUCK', label); return False
def press(k, hold=50):
    return [{'t':0,'type':'key','key':k,'pressed':True},
            {'t':hold,'type':'key','key':k,'pressed':False}]
SHIFTMAP = {':': 'KBD_semicolon', '*': 'KBD_8', '#': 'KBD_3'}
PM = {'.': 'KBD_period', ',': 'KBD_comma', '\\': 'KBD_backslash',
      '/': 'KBD_slash', ' ': 'KBD_space', '`': 'KBD_grave', '-': 'KBD_minus'}
def type_text(s, pace=80, label='text'):
    ev, t = [], 0
    for ch in s:
        if ch in SHIFTMAP:
            ev += [{'t':t,'type':'key','key':'KBD_leftshift','pressed':True},
                   {'t':t+60,'type':'key','key':SHIFTMAP[ch],'pressed':True},
                   {'t':t+110,'type':'key','key':SHIFTMAP[ch],'pressed':False},
                   {'t':t+170,'type':'key','key':'KBD_leftshift','pressed':False}]
            t += 240
            continue
        k = PM.get(ch)
        if k is None:
            k = 'KBD_'+ch.lower() if ch.isalnum() else None
        if k is None:
            print('no key for', repr(ch)); return
        ev += [{'t':t,'type':'key','key':k,'pressed':True},
               {'t':t+40,'type':'key','key':k,'pressed':False}]
        t += pace
    seq(ev, label)
def wait_for(sub, budget, poll=6, label=''):
    t0 = time.time()
    while time.time() - t0 < budget:
        s = screen()
        if sub in s:
            print('[%s] ok after %ds' % (label, int(time.time()-t0)))
            return True
        time.sleep(poll)
    print('[%s] TIMEOUT for %r' % (label, sub))
    return False

img = sys.argv[1]
if not wait_for('C>', 120, label='boot'): sys.exit(1)
print(post('/drive/swap', {'drive':'A','image':img}))
time.sleep(2)
ev, t = [], 0
for ch in 'A:\\MARKIT.EXE':
    if ch == ':':
        ev += [{'t':t,'type':'key','key':'KBD_leftshift','pressed':True},
               {'t':t+60,'type':'key','key':'KBD_semicolon','pressed':True},
               {'t':t+110,'type':'key','key':'KBD_semicolon','pressed':False},
               {'t':t+170,'type':'key','key':'KBD_leftshift','pressed':False}]
        t += 240; continue
    k = 'KBD_backslash' if ch=='\\' else ('KBD_period' if ch=='.' else 'KBD_'+ch.lower())
    ev += [{'t':t,'type':'key','key':k,'pressed':True},
           {'t':t+40,'type':'key','key':k,'pressed':False}]
    t += 80
seq(ev, 'cmd'); time.sleep(1)
seq(press('KBD_enter'), 'enter'); time.sleep(2)
if not wait_for('Press Esc', 60, label='welcome'):
    print(screen()[-500:]); sys.exit(1)
seq(press('KBD_esc'), 'esc'); time.sleep(1)
type_text('# Heading one', 70, 'h1')
seq(press('KBD_enter'), 'e1'); time.sleep(1)
type_text('Plain text line with no markup at all here ok', 60, 'p1')
seq(press('KBD_enter'), 'e2'); time.sleep(1)
type_text('Bold **strong** then *emphasis* and `code` end', 60, 'm1')
seq(press('KBD_enter'), 'e3'); time.sleep(1)
type_text('aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj kkkk llll mmmm nnnn oooo pppp qqqq rrrr ssss tttt uuvw **LAST**', 45, 'wrap')
time.sleep(2)
print('=== SCREEN ==='); print(screen()[:1300])
seq([{'t':0,'type':'key','key':'KBD_leftctrl','pressed':True},
     {'t':80,'type':'key','key':'KBD_a','pressed':True},
     {'t':140,'type':'key','key':'KBD_a','pressed':False},
     {'t':220,'type':'key','key':'KBD_leftctrl','pressed':False}], 'ctrl-a')
time.sleep(2)
s = screen()
print('SEL:', 'Selected' in s)
seq(press('KBD_esc'), 'selclear'); time.sleep(1)
seq(press('KBD_end'), 'end'); time.sleep(1)
seq(press('KBD_home'), 'home'); time.sleep(1)
seq(press('KBD_up'), 'up'); time.sleep(1)
seq(press('KBD_down'), 'down'); time.sleep(2)
print('=== SCREEN2 ==='); print(screen()[:900])
print('FUNCDONE')
