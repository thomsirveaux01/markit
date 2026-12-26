#!/usr/bin/env bash
# Build a test floppy from scratch: zeroed image, blessed FAT12 geometry, files
# copied in, contents verified. Runs INSIDE a container (mtools and dosfstools
# are not on the host), and an image the guest will mount must live under /dos
# (the automation mount policy blocks every other path).
#
#   tools/make_disk.sh --out /dos/gate.dsk --exe /root/build/MARKIT.EXE \
#                      [--file GATE.MD=/root/fixtures/gate.md] ... [--label MKTEST_A]
#
# Why from scratch every time: `mcopy -o` over an existing EXE can leave it
# fragmented on the FAT, and a fragmented EXE behaves differently on a real 8088
# than the same bytes laid out contiguously. Nothing on a test floppy is
# precious, so there is nothing to preserve.
#
# Why mkfs.fat -F 12 -s 1 -r 224 and not the defaults: mkfs.fat's own defaults
# produce a BPB that DOS 3.3 cannot read. This geometry matches the shipped
# 1.44 MB release floppy. -i takes the volume id as bare hex, not 8-4-4.
set -euo pipefail

OUT="" EXE="" LABEL=MKTEST_G
SERIAL=8B5248A9          # the blessed serial: 8B52-48A9
FILES=()

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT=$2; shift 2 ;;
    --exe) EXE=$2; shift 2 ;;
    --file) FILES+=("$2"); shift 2 ;;
    --label) LABEL=$2; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$OUT" ] && [ -n "$EXE" ] || { echo "usage: $0 --out IMG --exe EXE [--file NAME=PATH]..." >&2; exit 2; }
[ -f "$EXE" ] || { echo "no such exe: $EXE" >&2; exit 1; }
command -v mkfs.fat >/dev/null || { echo "no mkfs.fat (run this inside the container)" >&2; exit 2; }

rm -f "$OUT"
dd if=/dev/zero of="$OUT" bs=1474560 count=1 status=none
mkfs.fat -F 12 -s 1 -r 224 -i "$SERIAL" -n "$LABEL" "$OUT" >/dev/null

# Stage under a fresh name and check the byte count BEFORE mcopy: mcopy silently
# refuses some writes and a stale staging file has shipped wrong content before.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
copy_in() {  # copy_in <host path> <8.3 name on disk>
  local src=$1 dst=$2
  cp "$src" "$stage/$dst"
  [ "$(stat -c%s "$stage/$dst")" = "$(stat -c%s "$src")" ] || { echo "stage truncated: $src" >&2; exit 1; }
  mcopy -o -i "$OUT" "$stage/$dst" "::$dst"
  local got
  got=$(mcopy -i "$OUT" "::$dst" - 2>/dev/null | wc -c | tr -d ' ')
  [ "$got" = "$(stat -c%s "$src")" ] || { echo "disk write wrong size: $dst ($got want $(stat -c%s "$src"))" >&2; exit 1; }
}

copy_in "$EXE" MARKIT.EXE
for spec in ${FILES[@]+"${FILES[@]}"}; do
  copy_in "${spec#*=}" "${spec%%=*}"
done

echo "== $OUT"
mdir -i "$OUT" :: | sed -n '1,20p'
echo "image md5 $(md5sum "$OUT" | cut -d' ' -f1)"
