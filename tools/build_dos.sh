#!/usr/bin/env bash
# Build the DOS executables. Runs INSIDE a build container (dos622-test): the
# i8086 cross-compiler lives at /root/fpc-dos there and nowhere else.
#
#   tools/build_dos.sh --repo <repo root> --out <dir> [--gh] [--bench]
#                      [--variant NAME:DEFINE[,DEFINE...]] ...
#
# --variant builds one probe executable per flag set, for the compile-out
# decomposition (Phase 0.4): NAME is the output file, the comma-separated list is
# the -d defines, e.g. `--variant V_NORENDER.EXE:P2_NORENDER`. They go through the
# same build() as the shipped flavours, so each still gets its own unit directory,
# its DGROUP from its own linker map and its md5 -- a probe measured at the wrong
# size or against a stale unit is not a control.
#
# The bench build (MARKITBK.EXE) always carries -dINVARIANT: it checks the
# per-line array contract and prints `shadow checks=… failing=…` in the bench
# log, so every timing lands beside the proof that the document it was taken on
# was a real one. A bench log without `failing=0` is not evidence. Stock
# flavours never get it.
#
# Prints EXE size, DGROUP and md5 for every flavour it builds. DGROUP is a hard
# 65,536-byte compile ceiling, so it is measured on every build, not sampled.
#
# Units and objects go to --out, never into the source tree: a stale .ppu left
# beside a unit makes the next build silently compile the old interface.
#
# ppcross8086 is SILENT on this box: no banner, no progress, and the build log is
# always 0 bytes. The exit code is the only compile signal, and "0 warnings"
# cannot be claimed from the log -- prove a clean build by the artefact (md5
# against a known build) or by a native rebuild of the shared units.
set -euo pipefail

FPC=${FPC:-/root/fpc-dos/bin/ppcross8086}
RTL=${RTL:-/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large}
REPO="" OUT="" WANT_GH=0 WANT_BENCH=0
VARIANTS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    --gh) WANT_GH=1; shift ;;
    --bench) WANT_BENCH=1; shift ;;
    --variant) VARIANTS+=("$2"); shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$REPO" ] && [ -n "$OUT" ] || { echo "usage: $0 --repo DIR --out DIR [--gh] [--bench]" >&2; exit 2; }
[ -f "$REPO/dos/markit.pas" ] || { echo "no dos/markit.pas under $REPO" >&2; exit 2; }
# A .ppu beside a unit is found through -Fu and reused whenever it is newer than
# the .pas, whatever this command line says. Refuse rather than ship a binary
# that does not match the source in front of you.
if ls "$REPO"/core/*.ppu "$REPO"/dos/*.ppu >/dev/null 2>&1; then
  echo "refusing to build: .ppu found in the source tree (stale units)" >&2
  echo "  rm $REPO/core/*.ppu $REPO/dos/*.ppu   # units belong in --out" >&2
  exit 3
fi
[ -x "$FPC" ] || { echo "no compiler at $FPC (run this inside the build container)" >&2; exit 2; }
mkdir -p "$OUT"

# -WmLarge: far code AND far data (LARGE, not compact). HUGECODE is required on
# top of it: the i8086 linker caps one module's code at 64 KB even in LARGE, and
# markit.pas is over that. -CX -XX: smartlinked RTL. -O2 -Os: see docs.
# OPT is overridable for the optimisation A/B (perf plan 1.1: -Os has been in the
# flags since the beginning and had only ever been priced in BYTES, never timed).
# Override with a full replacement string, e.g. OPT="-O2" to drop size-preference.
OPT=${OPT:--O2 -Os}
base_flags=(-Tmsdos -WmLarge -CX -XX -Xm -FM $OPT
            -Fu"$RTL/rtl" -Fu"$RTL/rtl-console"
            -Fu"$REPO/core" -Fu"$REPO/dos")

dgroup() {  # sum the DGROUP-group segments out of the linker map
  python3 - "$1" <<'PY'
import sys
tot = 0
for line in open(sys.argv[1], errors="ignore"):
    f = line.split()
    if len(f) == 5 and f[2] == "DGROUP":
        tot += int(f[4], 16)
print(tot)
PY
}

# EVERY FLAVOUR BUILDS IN ITS OWN DIRECTORY. This is not tidiness: units land in
# -FE/-FU and are reused whenever they are newer than the source, so a shared
# directory makes the first flavour's defines apply to every flavour after it.
# Measured: with a shared dir, MARKITGH.EXE built at 260,866 B (the CommonMark
# size, +38 B over MARKIT.EXE) because MARKIT.EXE had already left a non-GFM
# cmark.ppu behind; the real GFM build is 277,996 B. A deploy from that script
# would have shipped "GFM Edition" with no GFM compiled into it.
build() {  # build <name> <extra fpc flags...>
  local name=$1; shift
  local base=${name%.*}
  local od="$OUT/$base"
  rm -rf "$od"; mkdir -p "$od"
  if ! "$FPC" "${base_flags[@]}" "$@" -FE"$od" -FU"$od" -o"$OUT/$name" \
       "$REPO/dos/markit.pas" >"$od/build.log" 2>&1; then
    echo "BUILD FAILED: $name" >&2; tail -20 "$od/build.log" >&2; return 1
  fi
  # The linker map is named after the output file and lands beside the
  # executable (in --out), not in the -FE unit directory.
  local map
  map=$(find "$OUT" -maxdepth 1 -iname "$base.map" | head -1)
  [ -n "$map" ] || map=$(find "$od" -maxdepth 1 -iname "$base.map" | head -1)
  [ -n "$map" ] || { echo "NO LINKER MAP for $name (looked in $OUT and $od)" >&2; return 1; }
  printf '%-14s %8s B  DGROUP %6s  md5 %s\n' \
    "$name" "$(stat -c%s "$OUT/$name")" "$(dgroup "$map")" \
    "$(md5sum "$OUT/$name" | cut -d' ' -f1)"
}

echo "== build $REPO -> $OUT"
build MARKIT.EXE
if [ $WANT_GH -eq 1 ]; then build MARKITGH.EXE -dGFM -Sg; fi
if [ $WANT_BENCH -eq 1 ]; then
  build MARKITBK.EXE -dDIARY -dPFZ -dINVARIANT
fi
for spec in ${VARIANTS[@]+"${VARIANTS[@]}"}; do
  name=${spec%%:*}; defs=${spec#*:}
  flags=()
  IFS=',' read -ra parts <<< "$defs"
  for d in "${parts[@]}"; do [ -n "$d" ] && flags+=("-d$d"); done
  build "$name" "${flags[@]}"
done
