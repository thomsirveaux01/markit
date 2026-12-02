#!/bin/bash
# cap.sh <vmpid> [outname] - capture ONLY the text area of a VM window and
# upscale it, in one call.
#
# Two rules from docs/harness-86box.md drive this: -R only (never -l), and upscale before
# reading. Added here because these VM windows OVERLAP each other: a region
# capture of a VM that is behind another window captures whatever is on top,
# which yields a perfectly readable screenshot of the WRONG machine. So the
# caller must have made that VM frontmost (ty.sh does it on every burst).
#
# The window chrome is ~16% of the captured height, so the crop starts there and
# the crop is what gets upscaled - fewer pixels, sharper text, one tool call per
# screen read instead of capture + python + view.
pid=$1
out=${2:-shot}
SP="${VMCAP_DIR:-${TMPDIR:-/tmp}/vmcap}"
mkdir -p "$SP"
RECT="${RECT_BIN:-$(dirname "$0")/rect}"
[ -x "$RECT" ] || { echo "cap.sh: rect helper missing - build it: swiftc -O -o tools/vmprobes/rect tools/vmprobes/rect.swift"; exit 4; }
rect=$("$RECT" "$pid")
ons=$(printf '%s' "$rect" | sed -n 's/.*onscreen=\([a-z]*\).*/\1/p')
if [ "$ons" != "true" ]; then echo "NOT-ONSCREEN: $rect"; exit 2; fi
x=$(printf '%s' "$rect" | sed -n 's/.* x=\([0-9-]*\).*/\1/p')
y=$(printf '%s' "$rect" | sed -n 's/.* y=\([0-9-]*\).*/\1/p')
w=$(printf '%s' "$rect" | sed -n 's/.* w=\([0-9-]*\).*/\1/p')
h=$(printf '%s' "$rect" | sed -n 's/.* h=\([0-9-]*\).*/\1/p')
ty=$((y + h*16/100))          # skip the title bar + toolbar
th=$((h*70/100))             # most of the client area: reports can run several lines
screencapture -x -R${x},${ty},${w},${th} "$SP/$out.png"
sips -z $((th*5)) $((w*5)) "$SP/$out.png" --out "$SP/${out}_big.png" >/dev/null 2>&1
echo "captured $SP/${out}_big.png"
