#!/bin/bash
MAP=/root/map16/MARKIT16.map
# extract "SEG:OFF symbol" from the symbol table (after line 9296), sort numerically
awk 'NR>9296 && match($0, /^[ \t]*([0-9A-Fa-f]{4}):([0-9A-Fa-f]{4,8})[ \t]+(.+)$/, m) {
       printf "%s %s %s\n", toupper(m[1]), toupper(m[2]), m[3]
     }' "$MAP" | sort -k1,1 -k2,2 > /tmp/syms.txt
echo "symbols: $(wc -l < /tmp/syms.txt)"
resolve() {
  local seg=$1 off=$2
  echo "--- frame $seg:$off ---"
  awk -v S="$seg" -v O="$off" 'BEGIN{bs="";bo="";bn=""}
    { if ($1==S && strtonum("0x"$2) <= strtonum("0x"O)) { bs=$1; bo=$2; bn=$3 } }
    END{ if(bs=="") print "  no symbol in segment " S; else printf "  base %s:%s  +0x%X  %s\n", bs, bo, strtonum("0x"O)-strtonum("0x"bo), bn }' /tmp/syms.txt
  awk -v S="$seg" -v O="$off" '$1==S && strtonum("0x"$2) > strtonum("0x"O) { printf "  next: %s:%s  %s\n", $1,$2,$3; exit }' /tmp/syms.txt
}
resolve 2820 2AEF
resolve 2820 093C
resolve 208F 05EE
echo "--- distinct CODE segments present ---"
awk '{print $1}' /tmp/syms.txt | uniq -c | sort -rn | head -12
