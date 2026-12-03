import re, sys, collections
def load(path):
    syms=[]
    started=False
    for line in open(path, 'r', errors='replace'):
        if not started:
            if re.match(r'^Symbol table', line, re.I): started=True
            continue
        m=re.match(r'^\s*([0-9A-Fa-f]{4}):([0-9A-Fa-f]{4,8})\s+(\S+)', line)
        if m:
            syms.append((int(m.group(1),16), int(m.group(2),16), m.group(3)))
    # size = next symbol address within same segment
    byseg=collections.defaultdict(list)
    for seg,off,name in syms: byseg[seg].append((off,name))
    out={}
    for seg,lst in byseg.items():
        lst.sort()
        for i,(off,name) in enumerate(lst):
            nxt = lst[i+1][0] if i+1<len(lst) else off
            sz = nxt-off
            key=name.lower()
            out[key]=max(out.get(key,0), sz)
    return out
a=load(sys.argv[1]); b=load(sys.argv[2])
keys=set(a)|set(b)
d=sorted(((b.get(k,0)-a.get(k,0), k, a.get(k,0), b.get(k,0)) for k in keys), reverse=True)
print("top +size")
for delta,k,x,y in d[:15]:
    if delta>0: print("  %+6d  %s  %d -> %d" % (delta,k,x,y))
print("top -size")
for delta,k,x,y in d[::-1][:10]:
    if delta<0: print("  %+6d  %s  %d -> %d" % (delta,k,x,y))
print("sum of deltas: %d over %d symbols" % (sum(x[0] for x in d), len(keys)))
