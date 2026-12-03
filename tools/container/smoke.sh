#!/bin/bash
S() { python3 /root/b1scr.py 2>/dev/null; }
t() { python3 /root/dostype.py "$1" > /dev/null 2>&1; }
for i in $(seq 1 30); do S | grep -q "Z:" && break; sleep 1; done
t "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40"; sleep 2
S | grep -q "Drive number 2 mounted" && echo "OK C:" || echo "FAIL C:"
t "boot -l c"; sleep 14
S | grep -q "^C>" && echo "DOS 3.3 booted" || echo "FAIL no C>"
t "MARKIT"; sleep 9
t "HELLO"; sleep 2
echo "===== SCREEN (Batch 2 build) ====="
S | sed -n "1,4p"
echo "...(typing test)..."
S | sed -n "3,4p"
