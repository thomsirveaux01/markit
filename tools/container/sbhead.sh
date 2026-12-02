#!/bin/bash
FPC=/root/fpc-dos/bin/ppcross8086
RTL=/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large
OUT=/root/sb/head_opt; rm -rf "$OUT"; mkdir -p "$OUT"; cp /root/stage_head/* "$OUT"/
$FPC -Tmsdos -WmLarge -CX -XX -Xm -O2 -Os -Fu$RTL/rtl -Fu$RTL/rtl-console -Fu"$OUT" -o"$OUT/MARKIT.EXE" "$OUT/markit.pas" > "$OUT/log.txt" 2>&1
echo "HEAD-source build exit=$? size=$(stat -c %s $OUT/MARKIT.EXE) dgroup=$((0x$(grep -m1 -i '^DGROUP' $OUT/MARKIT.map | awk '{print $3}')))"
grep -c '^Compiling' "$OUT/log.txt" | sed 's/^/compiling_lines=/'
