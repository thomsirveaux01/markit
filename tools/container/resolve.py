import re, sys
syms = []
pat = re.compile(r'^\s*([0-9A-Fa-f]{4}):([0-9A-Fa-f]{4,8})\s+(\S.*)$')
with open('/root/map16/MARKIT16.map', 'r', errors='replace') as f:
    for n, line in enumerate(f, 1):
        if n < 9290:
            continue
        m = pat.match(line)
        if m:
            syms.append((int(m.group(1), 16), int(m.group(2), 16), m.group(3).strip()))
print("symbols:", len(syms))
segs = {}
for s, o, name in syms:
    segs[s] = segs.get(s, 0) + 1
print("segments seen:", sorted(segs.items())[:14])

def resolve(seg, off):
    print("--- frame %04X:%04X ---" % (seg, off))
    cands = [(s, o, nm) for s, o, nm in syms if s == seg and o <= off]
    nxt = [(s, o, nm) for s, o, nm in syms if s == seg and o > off]
    if not cands:
        print("   no symbol at or before it in segment %04X (%d symbols there)" % (seg, segs.get(seg, 0)))
    else:
        cands.sort(key=lambda t: t[1])
        s, o, nm = cands[-1]
        print("   base %04X:%04X  +0x%X  %s" % (s, o, off - o, nm))
    if nxt:
        nxt.sort(key=lambda t: t[1])
        print("   next symbol: %04X:%04X  %s" % (nxt[0][0], nxt[0][1], nxt[0][2]))

resolve(0x2820, 0x2AEF)
resolve(0x2820, 0x093C)
resolve(0x208F, 0x05EE)
