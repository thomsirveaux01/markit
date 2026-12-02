import re
pat = re.compile(r'^\s*([0-9A-Fa-f]{4}):([0-9A-Fa-f]{4,8})\s+(\S.*)$')
syms = []
with open('/root/map16/MARKIT16.map', 'r', errors='replace') as f:
    for n, line in enumerate(f, 1):
        if n < 9290: continue
        m = pat.match(line)
        if m: syms.append((int(m.group(1),16), int(m.group(2),16), m.group(3).strip()))
segs = {}
for s,o,nm in syms:
    segs.setdefault(s, []).append((o,nm))
print("seg    nsym  minoff  maxoff   example symbols")
for s in sorted(segs):
    v = sorted(segs[s])
    print("%04X  %4d  %06X  %06X   %s | %s" % (s, len(v), v[0][0], v[-1][0], v[0][1][:44], v[-1][1][:44]))

def unit_of(seg, off):
    v = [x for x in segs.get(seg, []) if x[0] <= off]
    if not v: return None
    v.sort()
    return v[-1]

print()
print("=== looking for segment pair with link delta == 0x791 (runtime 2820 - 208F) ===")
keys = sorted(segs)
for a in keys:
    for b in keys:
        if b - a == 0x791:
            ua, ub = unit_of(a, 0x05EE), unit_of(b, 0x2AEF)
            ub2 = unit_of(b, 0x093C)
            print("A=%04X B=%04X  frame3->%s  frame1->%s  frame2->%s" % (a, b, ua, ub, ub2))
print()
print("=== segments whose symbol range covers 0x2AEF and 0x093C ===")
for s in keys:
    v = sorted(segs[s])
    if v and v[0][0] <= 0x093C and v[-1][0] >= 0x2AEF:
        print("  %04X (%d syms, %06X..%06X) e.g. %s" % (s, len(v), v[0][0], v[-1][0], v[0][1][:60]))
print("=== segments whose symbol range covers 0x05EE ===")
for s in keys:
    v = sorted(segs[s])
    if v and v[0][0] <= 0x05EE <= v[-1][0]:
        print("  %04X (%d syms) e.g. %s" % (s, len(v), v[0][1][:60]))
