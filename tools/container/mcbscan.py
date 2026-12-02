import json, urllib.request, base64, sys
tok = open('/root/.config/dosbox-automation/webserver/api_token').read().strip()
def readphys(addr, length):
    out = bytearray()
    while len(out) < length:
        a = addr + len(out)
        n = min(0x4000, length - len(out))
        url = 'http://localhost:8386/api/v1/memory/0x%X/%d' % (a, n)
        req = urllib.request.Request(url, headers={'Host':'localhost','Authorization':'Bearer '+tok,'Accept':'application/json'})
        d = json.loads(urllib.request.urlopen(req, timeout=20).read())['memory']['data']
        out += base64.b64decode(d)
    return bytes(out[:length])
BASE, END = 0x400, 0xA0000
mem = readphys(BASE, END - BASE)
def mcb(p):
    o = p*16 - BASE
    if o < 0 or o + 16 > len(mem): return None
    sig = mem[o]
    if sig not in (0x4D, 0x5A, 0x53): return None
    owner = mem[o+1] | (mem[o+2] << 8)
    size = mem[o+3] | (mem[o+4] << 8)
    if size == 0 or size > 0xA000: return None
    return sig, owner, size
def walk(start):
    p, blocks = start, []
    for _ in range(200):
        m = mcb(p)
        if not m: return None
        sig, owner, size = m
        blocks.append((p, sig, owner, size))
        if sig in (0x5A, 0x53):
            return blocks if (p + size) >= 0x9000 else None
        p = p + size + 1
    return None
blocks = None
for p in range(0x40, 0x2000):
    blocks = walk(p)
    if blocks: break
if not blocks:
    print('NO CHAIN FOUND'); sys.exit(1)
free = sum(s for _,_,o,s in blocks if o == 0)
big  = max((s for _,_,o,s in blocks if o == 0), default=0)
print('MCBs=%d free=%d bytes largest_free=%d bytes' % (len(blocks), free*16, big*16))
for p, sig, owner, size in blocks:
    print('  para %05X sig %c owner %3d size %7d %s' % (p, chr(sig), owner, size*16, 'FREE' if owner==0 else 'used'))
json.dump(blocks, open(sys.argv[1] if len(sys.argv)>1 else '/tmp/mcb.json','w'))
