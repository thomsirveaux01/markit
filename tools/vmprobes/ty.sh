#!/bin/bash
BS=$'\\'   # a single backslash, for safe comparison (unusable as a case pattern)
# ty.sh <vmpid> <mode> <delay> <text> [enter]
#   mode ks  -> System Events `keystroke` per character (reproduces the known
#               digit/. -> KEYPAD translation fault, on purpose: it is one of the
#               two things being measured)
#   mode kc  -> explicit ANSI `key code` per character (the fix being measured)
#   mode ctrlz -> send Ctrl-Z three times (end burst; 3x because one can be lost)
#   mode ctrlq -> send Ctrl-] three times (end burst + quit the probe)
#   mode alt -> bare Alt HELD (an instant key code 58 lands only sporadically)
#   mode altkey -> Alt + one letter, for the menu contract's Alt+<hotkey>
#   mode keys -> space-separated NAMED keys, the modifier/NAV path `kc` cannot
#               express: Shift+Tab, F10, Esc, arrows, Ctrl-C (the VM pass needs all)
# docs/harness-86box.md: frontmost + ONE KEY CODE AT A TIME is the only path that works.
pid=$1; mode=$2; delay=$3; text=$4; enter=$5

# Mac virtual keycodes for the keys `kc` cannot spell (no ASCII for them).
keyname() {
  case "$1" in
    enter) echo 36;;  esc) echo 53;;   tab) echo 48;;  shifttab) echo "48 using shift down";;
    left) echo 123;; right) echo 124;; up) echo 126;;  down) echo 125;;
    bksp) echo 51;;  del) echo 117;;   home) echo 115;; end) echo 119;;
    pgup) echo 116;; pgdn) echo 121;;  space) echo 49;; ins) echo 117;;
    f1) echo 122;;   f2) echo 120;;    f3) echo 99;;   f4) echo 118;;
    f5) echo 96;;    f6) echo 97;;     f7) echo 98;;   f8) echo 100;;
    f9) echo 101;;   f10) echo 109;;   f11) echo 103;; f12) echo 111;;
    ctrlc) echo "8 using control down";;  ctrlz) echo "6 using control down";;
    ctrlq) echo "30 using control down";;
    alt) echo "hold-58";;
    *) echo "";;
  esac }

altcode() {
  case "$1" in
    a) echo 0;;  b) echo 11;; c) echo 8;;  d) echo 2;;  e) echo 14;; f) echo 3;;
    g) echo 5;;  h) echo 4;;  i) echo 34;; j) echo 38;; k) echo 40;; l) echo 37;;
    m) echo 46;; n) echo 45;; o) echo 31;; p) echo 35;; q) echo 12;; r) echo 15;;
    s) echo 1;;  t) echo 17;; u) echo 32;; v) echo 9;;  w) echo 13;; x) echo 7;;
    y) echo 16;; z) echo 6;;
    *) echo "";;
  esac }

f="${VMCAP_DIR:-${TMPDIR:-/tmp}/vmcap}/_ty.scpt"
mkdir -p "$(dirname "$f")"

hdr=( "tell application \"System Events\"" "tell (first process whose unix id is $pid)" "set frontmost to true" "delay 0.6" )
ftr=( "end tell" "end tell" )

emit() { printf '  %s\n' "$1" >> "$f"; }

: > "$f"
for l in "${hdr[@]}"; do printf '  %s\n' "$l" >> "$f"; done

case "$mode" in
  # Ctrl-Z = key code 6 (Z), NOT 44. 44 is the SLASH key: sending "key code 44
  # using control down" is Ctrl-/, which the guest happily accepts as an ordinary
  # character and which therefore ends NO burst. This cost a whole sweep round.
  # Verified: Z=6 (and ']' = 30, which is why the quit key worked all along).
  ctrlz)
    for i in 1 2 3; do emit "key code 6 using control down"; emit "delay 0.2"; done ;;
  ctrlq)
    for i in 1 2 3; do emit "key code 30 using control down"; emit "delay 0.2"; done ;;
  # ksbulk = ONE keystroke call carrying the whole string. This is the exact form
  # harness-86box.md blames for `keystroke "type config.sys"` arriving as `tygsys`; it
  # is a DIFFERENT code path from per-character keystroke: System Events posts the
  # whole string itself instead of us looping. It must be measured separately,
  # because "strings under 10 chars survive" is a claim about THIS form only.
  alt)
    emit "key down 58"; emit "delay 1.3"; emit "key up 58" ;;
  altkey)
    n=$(printf '%s' "$text" | tr 'A-Z' 'a-z' | cut -c1)
    k=$(altcode "$n")
    [ -n "$k" ] || { echo "ty.sh: no key code for alt+$n" >&2; exit 3; }
    emit "key code $k using option down" ;;
  keys)
    for tok in $text; do
      k=$(keyname "$tok")
      [ -n "$k" ] || { echo "ty.sh: unknown key name '$tok'" >&2; exit 3; }
      case "$k" in
        hold-*) emit "key down ${k#hold-}"; emit "delay 1.3"; emit "key up ${k#hold-}" ;;
        *)      emit "key code $k" ;;
      esac
      emit "delay $delay"
    done ;;
  ksbulk)
    esc=${text//\\/\\\\}; esc=${esc//\"/\\\"}
    emit "keystroke \"$esc\"" ;;
  ks)
    n=${#text}
    for ((i=0;i<n;i++)); do
      c="${text:$i:1}"
      esc=${c//\\/\\\\}; esc=${esc//\"/\\\"}
      emit "keystroke \"$esc\""; emit "delay $delay"
    done ;;
  kc)
    code() {
      # Backslash is compared BEFORE the case: as a case pattern it needs quoting
      # that bash then re-interprets, which is how this silently fell through to
      # "no key code" once already. $BS is $'\\' set at the top of the script.
      if [ "$1" = "$BS" ]; then echo 42; return; fi
      case "$1" in
        a) echo 0;;  b) echo 11;; c) echo 8;;  d) echo 2;;  e) echo 14;; f) echo 3;;
        g) echo 5;;  h) echo 4;;  i) echo 34;; j) echo 38;; k) echo 40;; l) echo 37;;
        m) echo 46;; n) echo 45;; o) echo 31;; p) echo 35;; q) echo 12;; r) echo 15;;
        s) echo 1;;  t) echo 17;; u) echo 32;; v) echo 9;;  w) echo 13;; x) echo 7;;
        y) echo 16;; z) echo 6;;
        1) echo 18;; 2) echo 19;; 3) echo 20;; 4) echo 21;; 5) echo 23;; 6) echo 22;;
        7) echo 26;; 8) echo 28;; 9) echo 25;; 0) echo 29;;
        " ") echo 49;; .) echo 47;; ,) echo 43;; /) echo 44;; -) echo 27;; =) echo 24;;
        ";") echo 41;; "'") echo 39;; "[") echo 21;; "]") echo 30;; "\") echo 42;;
        ") echo 50;;  tab) echo 48;;
        # shifted punctuation, emitted as shift + base key (marked with a leading
        # '!'). Deliberately a SHORT list: only what the harness actually types.
        # A '#' or '%' case pattern is a comment/glob hazard in bash, so neither
        # is offered here rather than half-working.
        ":") echo "!41";; "_") echo "!27";; "?") echo "!44";; "\"") echo "!39";;
        ">") echo "!47";; "<") echo "!43";; "!") echo "!18";;
        *) echo "";;
      esac }
    n=${#text}
    for ((i=0;i<n;i++)); do
      c="${text:$i:1}"
      u=""
      case "$c" in
        [A-Z]) u=" using shift down"; c=$(printf '%s' "$c" | tr 'A-Z' 'a-z');;
      esac
      k=$(code "$c")
      if [ -z "$k" ]; then echo "ty.sh: no key code for '$c'" >&2; exit 3; fi
      # a leading '!' from code() means the character needs Shift held
      case "$k" in
        !*) k=${k#!}; emit "key code $k using shift down";;
        *)  emit "key code $k$u";;
      esac
      emit "delay $delay"
    done ;;
  *) echo "bad mode $mode" >&2; exit 3 ;;
esac

if [ "$enter" = "enter" ]; then emit "delay 0.4"; emit "key code 36"; fi
for l in "${ftr[@]}"; do printf '  %s\n' "$l" >> "$f"; done

# DRY=1 generates the AppleScript and exits without touching the keyboard, so a
# mapping bug can be caught by reading the file instead of by corrupting a prompt.
if [ -n "$DRY" ]; then echo "DRY: $f"; grep -c 'key code\|keystroke' "$f"; exit 0; fi
osascript "$f" 2>&1 | head -5
