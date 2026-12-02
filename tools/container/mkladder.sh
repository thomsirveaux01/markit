#!/bin/bash
set -e
D=/root/lad4; rm -rf $D; mkdir -p $D
cp /root/entfix/U2047.MD /root/entfix/U2048.MD /root/entfix/U2049.MD /root/entfix/U30K.MD /root/entfix/ENT3.MD $D/
# > 32,767 B document
awk 'BEGIN{for(i=1;i<=1200;i++) print "line " i ": the quick brown fox jumps over the lazy dog"}' > $D/BIG.MD
# 2,048-line golden doc used before: U2047.MD has 2047 newlines -> 2048 lines
cp /root/sb/b4x/MARKIT.EXE $D/B4X.EXE
cp /root/sb/ctl4x/MARKIT.EXE $D/CTLX.EXE
printf '@ECHO OFF\r\n' > $D/AUTOEXEC.BAT
run() { printf 'ECHO %s\r\nC:\\%s.EXE /X C:\\%s C:\\%s C:\\%s\r\nECHO %sDONE\r\n' "$1" "$2" "$3" "$4" "$5" "$1" >> $D/AUTOEXEC.BAT; }
run C3 CTLX U2049.MD C3.HTM C3.LOG
run B3 B4X    U2049.MD B3.HTM B3.LOG
run C2 CTLX U2048.MD C2.HTM C2.LOG
run B1 B4X    U2047.MD B1.HTM B1.LOG
run B2 B4X    U2048.MD C2B.HTM B2.LOG
run B4 B4X    U30K.MD  B4.HTM B4.LOG
run B5 B4X    ENT3.MD  B5.HTM B5.LOG
run B6 B4X    BIG.MD   B6.HTM B6.LOG
run C1 CTLX U2047.MD C1.HTM C1.LOG
printf 'ECHO ALLDONE4\r\n' >> $D/AUTOEXEC.BAT
ls -la $D
echo "--- BIG.MD size ---"; stat -c %s $D/BIG.MD
echo "--- AUTOEXEC ---"; cat -A $D/AUTOEXEC.BAT | head -6
