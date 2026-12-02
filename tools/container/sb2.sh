#!/bin/bash
SRC=$1; OUT=$2; shift 2
FPC=/root/fpc-dos/bin/ppcross8086
RTL=/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large
O=/root/sb/$OUT; rm -rf $O; mkdir -p $O; cp $SRC/* $O/
$FPC -Tmsdos -WmLarge -CX -XX -Xm "$@" -Fu$RTL/rtl -Fu$RTL/rtl-console -Fu"$O" -o"$O/MARKIT.EXE" "$O/markit.pas" > "$O/log.txt" 2>&1
EC=$?; SZ=$(stat -c %s "$O/MARKIT.EXE" 2>/dev/null)
DG=$(grep -m1 -i '^DGROUP' "$O/MARKIT.map" | awk '{print $3}')
echo "RESULT $OUT exit=$EC size=${SZ:-NONE} dgroup=$((0x${DG:-0}))"
grep -iE 'Error|Fatal' "$O/log.txt" | head -3
