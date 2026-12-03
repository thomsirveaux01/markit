import re,sys
m=open("/root/sb/baseD/MARKIT.map",encoding="utf8",errors="replace").read().splitlines()
name={}
for l in m:
    mm=re.match(r"^/.*\((\w+\.o)\) - \((.+)\)\s*$", l)
    if mm: name[mm.group(1)]=mm.group(2)
tot={}
for l in m:
    mm=re.match(r"^\s+[0-9A-Fa-f]{4}:[0-9A-Fa-f]{4}\s+0x([0-9a-fA-F]+)\s+([\w.]+)\.a\((\w+\.o)\)\s*$", l)
    if mm:
        sz=int(mm.group(1),16); obj=mm.group(3)
        sym=name.get(obj,obj)
        tot[sym]=tot.get(sym,0)+sz
rows=sorted(tot.items(), key=lambda kv:-kv[1])
pat=sys.argv[1] if len(sys.argv)>1 else "."
for s,v in rows:
    if re.search(pat,s,re.I): print(v, s)
