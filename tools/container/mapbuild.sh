#!/bin/bash
FPC=/root/fpc-dos/bin/ppcross8086
RTL=/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large
rm -rf /root/map16; mkdir -p /root/map16; cp /root/ctl16/* /root/map16/
$FPC -Tmsdos -WmLarge -CX -XX -Xm -Fu$RTL/rtl -Fu$RTL/rtl-console -Fu/root/map16 -o/root/map16/MARKIT16.EXE /root/map16/markit.pas > /root/map16/log.txt 2>&1
echo "exit=$? size=$(stat -c %s /root/map16/MARKIT16.EXE 2>/dev/null) map=$(stat -c %s /root/map16/MARKIT16.map 2>/dev/null)"
