import re,sys
mp=sys.argv[2] if len(sys.argv)>2 else "/root/sb/baseD/MARKIT.map"
m=open(mp,encoding="utf8",errors="replace").read().splitlines()
name={}
for l in m:
    mm=re.match(r"^/.*\((\w+\.o)\) - \((.+)\)\s*\$?\s*$", l)
    if mm: name[mm.group(1)]=mm.group(2)
tot={}
for l in m:
    mm=re.match(r"^\s+[0-9A-Fa-f]{4}:[0-9A-Fa-f]{4}\s+0x([0-9a-fA-F]+)\s+([\w.]+)\.a\((\w+\.o)\)\s*$", l)
    if mm:
        k=name.get(mm.group(3),mm.group(3))
        tot[k]=tot.get(k,0)+int(mm.group(1),16)
for s,v in sorted(tot.items(), key=lambda kv:-kv[1]):
    if re.search(sys.argv[1],s,re.I): print(v, s)
