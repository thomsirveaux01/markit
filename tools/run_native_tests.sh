#!/usr/bin/env bash
# Build and run the native (host) test programs. No DOS, no container: these
# compile with the host fpc and cover the portable units.
#
#   tools/run_native_tests.sh            everything
#   tools/run_native_tests.sh gfm_test   one program
#
# What each one is, and how this script decides pass/fail:
#   cm_test       CommonMark 0.31.2 spec examples through the real parser
#                 -> needs "Fail: 0" (the program itself always exits 0)
#   gfm_test      the GFM gate, 49 assertions, needs -dGFM like the GH flavour
#                 -> needs "49/49" and no "UNEXPECTED base-layer failures"
#   corpus_test   no-behaviour-change gate: dumps HTML, compared to the golden
#                 -> needs sample.md as argument 1; case 156 renders it
#   mdspan_test   the shared inline-span scanner F3 and F2 both consume
#                 -> prints "IDENTICAL"; exit code is meaningful
#   punct_test    punctuation/symbol table -> Halt(1) on failure
#   undo_test     the undo tape -> Halt(1) on failure
#
# Two rules this script exists to enforce, each learned the hard way:
#   1. EVERY program gets its OWN private copy of the sources and its own unit
#      dir. fpc reuses any .ppu newer than its .pas and silently ignores the
#      command line that did not build it, so a shared unit dir makes the first
#      program's flags win for everyone after it. A run reported gfm_test at
#      5/49 because cm_test had already left a cmark.ppu built without -dGFM in
#      the shared dir — the output carried exactly the documented 9-difference
#      CommonMark signature. Stale .ppu in the source tree is the same trap.
#   2. Exit code alone is not a verdict. cm_test and gfm_test always exit 0, and
#      corpus_test only dumps; each program gets its own explicit check below.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$PWD
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
ONLY=${1:-}
fails=0

# Everything runs with range, overflow and I/O checks on (-Cr -Co -Ci): the
# native suite is where a bad index should crash loudly rather than render
# plausible-looking HTML. They are host-only flags; the DOS build stays bare.
run() {  # run <prog> <check> [fpc flags...] [-- program args...]
  local prog=$1 check=$2; shift 2
  [ -z "$ONLY" ] || [ "$ONLY" = "$prog" ] || return 0
  local flags=(-Cr -Co -Ci) args=()
  while [ $# -gt 0 ]; do
    if [ "$1" = "--" ]; then shift; args=("$@"); break; fi
    flags+=("$1"); shift
  done
  local src=$OUT/$prog
  mkdir -p "$src"
  cp "$ROOT"/core/*.pas "$ROOT"/core/*.inc "$ROOT"/tests/*.pas "$ROOT"/tests/*.inc "$src/"
  if ! fpc -Fu"$src" "${flags[@]}" -FE"$src" -o"$src/$prog" "$src/$prog.pas" >"$src/build.log" 2>&1; then
    echo "BUILD FAIL  $prog"; tail -15 "$src/build.log"; fails=$((fails+1)); return 0
  fi
  local rc=0 verdict
  "$src/$prog" ${args[@]+"${args[@]}"} >"$src/out.txt" 2>&1 || rc=$?
  verdict=$($check "$src/out.txt" "$rc" || true)
  printf '%-12s %s\n' "$prog" "$verdict"
  [ "$verdict" = "PASS" ] || { tail -6 "$src/out.txt" | sed 's/^/    /'; fails=$((fails+1)); }
}

chk_zero()   { [ "$2" = 0 ] && grep -q "Fail: 0$" "$1" && echo PASS || echo "FAIL (exit $2)"; }
chk_gfm()    { grep -q "extensions.txt): 49/49" "$1" \
                 && ! grep -q "UNEXPECTED base-layer" "$1" && echo PASS || echo "FAIL"; }
chk_golden() { cmp -s "$1" "$ROOT/tests/corpus_golden.txt" && echo PASS || echo "FAIL (differs from corpus_golden.txt)"; }
chk_word()   { grep -q "IDENTICAL" "$1" && echo PASS || echo "FAIL"; }
chk_rc()     { [ "$2" = 0 ] && echo PASS || echo "FAIL (exit $2)"; }

run cm_test     chk_zero
run gfm_test    chk_gfm     -dGFM
run corpus_test chk_golden -- sample.md
run mdspan_test chk_word
run punct_test  chk_rc
run undo_test   chk_rc

echo
[ $fails -eq 0 ] && echo "NATIVE TESTS: all programs pass" \
                 || echo "NATIVE TESTS: $fails program(s) failed"
exit $fails
