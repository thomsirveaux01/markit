#!/bin/bash
# imgbudget.sh [show|spend <n> [note]|reset]
#
# The engine rejects a request with more than 64 images, and every view_images
# result stays in the conversation for the rest of the session -- deleting the PNGs
# frees nothing. So the budget is counted OUTSIDE the conversation, in this log.
#
# Spend rules that keep a VM session alive: OCR the screen instead of viewing it
# (ocr.swift), montage N machines into one image (mont.swift), and view pixels only
# for what OCR cannot see -- colour/intensity/inverse video, and the pre-Enter echo
# check of any command that writes.
LOG="${IMGBUDGET_LOG:-${TMPDIR:-/tmp}/imgbudget.log}"
LIMIT="${IMGBUDGET_LIMIT:-64}"
WARN="${IMGBUDGET_WARN:-40}"

used() { [ -f "$LOG" ] && awk -F'|' '{s+=$1} END{print s+0}' "$LOG" || echo 0; }

case "${1:-show}" in
  show)
    u=$(used); r=$((LIMIT - u))
    echo "images used=$u limit=$LIMIT remaining=$r (warn at $WARN)"
    [ -f "$LOG" ] && tail -6 "$LOG"
    [ "$u" -ge "$WARN" ] && echo "WARNING: over the warn mark - switch to OCR/montage only, and consider a fresh session per phase"
    ;;
  spend)
    n=${2:-1}; note=${3:-unspecified}
    printf '%s|%s|%s\n' "$n" "$(date '+%H:%M:%S')" "$note" >> "$LOG"
    u=$(used); echo "spent $n ($note) -> used=$u remaining=$((LIMIT - u))"
    [ "$u" -ge "$WARN" ] && echo "WARNING: over the warn mark ($WARN) of $LIMIT"
    ;;
  reset)
    : > "$LOG"; echo "budget log reset: $LOG"
    ;;
  *) echo "usage: imgbudget.sh [show|spend <n> [note]|reset]" >&2; exit 2 ;;
esac
exit 0
