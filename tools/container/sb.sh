#!/bin/bash
# size build: $1 = out dir name, rest = extra flags
FPC=/root/fpc-dos/bin/ppcross8086
RTL=/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large
OUT=/root/sb/$1; shift
rm -rf "$OUT"; mkdir -p "$OUT"; cp /root/stage/* "$OUT"/
$FPC -Tmsdos -WmLarge -CX -XX -Xm "$@" -Fu$RTL/rtl -Fu$RTL/rtl-console -Fu"$OUT" -o"$OUT/MARKIT.EXE" "$OUT/markit.pas" > "$OUT/log.txt" 2>&1
EC=$?
SZ=$(stat -c %s "$OUT/MARKIT.EXE" 2>/dev/null)
DG=$(grep -m1 -i '^DGROUP' "$OUT/MARKIT.map" 2>/dev/null | awk '{print $3}')
echo "RESULT $OUT exit=$EC size=${SZ:-NONE} dgroup_hex=${DG:-NONE} dgroup=$((0x${DG:-0}))"
grep -c '^Compiling' "$OUT/log.txt" | sed 's/^/compiling_lines=/'
grep -iE 'Error|Fatal|exceeds' "$OUT/log.txt" | head -5
