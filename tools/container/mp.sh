#!/bin/bash
S() { python3 /root/b1scr.py 2>/dev/null; }
t() { python3 /root/dostype.py "$1" > /dev/null 2>&1; }
for i in $(seq 1 30); do S | grep -q "Z:" && break; sleep 1; done
echo "--- Z: ready"
t "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40"; sleep 2
S | grep -q "Drive number 2 mounted" && echo "OK C:" || echo "FAIL C:"
t "mount a /dos/mktest.DSK -t floppy"; sleep 2
S | grep -qi "mounted as A drive" && echo "OK A: (label MKTEST)" || echo "FAIL A:"
t "boot -l c"
for i in $(seq 1 12); do sleep 4; S | grep -q "ALLDONE_MP" && break; done
S | grep -q "ALLDONE_MP" && echo "--- PROBE DONE" || echo "--- probe marker not seen"
