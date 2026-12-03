import re, collections, sys
path=sys.argv[1]
lines=open(path,encoding="utf-8",errors="replace").read().split("\n")
start=next(i for i,l in enumerate(lines) if l.strip()=="Memory map")
end=next((i for i in range(start+1,len(lines)) if lines[i].startswith("Header data")), len(lines))
blk=lines[start+1:end]
SEC=re.compile(r"^\s*(\S+)\|\|(\w+)\s*(.*)$")
ROW=re.compile(r"^\s*([0-9A-Fa-f]{4,5}):([0-9A-Fa-f]{4})\s+0x([0-9A-Fa-f]+)\s+(\S+)")
bylib=collections.Counter(); byclass=collections.Counter()
bylibclass=collections.Counter(); syms=[]
i=0
while i < len(blk):
    m=SEC.match(blk[i])
    if m:
        cls=m.group(2); rest=m.group(3).strip(); hit=None
        if rest:
            r=ROW.match(" "+rest)
            if r: hit=r
        if hit is None and i+1 < len(blk):
            r=ROW.match(blk[i+1])
            if r: hit=r
        if hit:
            size=int(hit.group(3),16); owner=hit.group(4)
            lib=re.match(r"([A-Za-z0-9_+]+)\.a\(",owner)
            lib=lib.group(1) if lib else re.sub(r"\(.*\)","",owner)
            bylib[lib]+=size; byclass[cls]+=size; bylibclass[(lib,cls)]+=size
            syms.append((size,cls,owner))
    i+=1
print("=== TOTAL by class ===")
for c,v in byclass.most_common(): print("  %-10s %9s B"%(c,format(v,",")))
print("  %-10s %9s B"%("ALL",format(sum(byclass.values()),",")))
print()
print("=== by library (all classes) ===")
for l,v in bylib.most_common(14): print("  %-12s %9s B"%(l,format(v,",")))
print()
print("=== DGROUP members only (RODATA/DATA/BSS/BEGDATA) ===")
dg=collections.Counter()
for (l,c),v in bylibclass.items():
    if c in ("RODATA","DATA","BSS","BEGDATA"): dg[l]+=v
for l,v in dg.most_common(12): print("  %-12s %9s B"%(l,format(v,",")))
print("  %-12s %9s B"%("DGROUP tot",format(sum(dg.values()),",")))
print()
print("=== top 25 individual sections ===")
for s,c,o in sorted(syms,reverse=True)[:25]:
    print("  %8s B  %-8s %s"%(format(s,","),c,o[:70]))
