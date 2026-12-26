#!/bin/bash
# Compile both rmtest shells for the msdos target. Usage: compile_shells.sh [defines...]
set -e
D=/root/rmdiff
EXTRA="$@"
for v in old new; do
  rm -f $D/RM$v.exe
  /root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Xm \
    -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl \
    -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl-console \
    $EXTRA -o$D/RM$v.exe $D/rm_$v.pas > $D/build_$v.log 2>&1
  echo "== $v exit=$? size=$(stat -c%s $D/RM$v.exe 2>/dev/null)"
  grep -i "error" $D/build_$v.log | head -5
done
