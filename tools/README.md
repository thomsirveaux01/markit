# `tools/` — what runs where

Three machines are involved in this project and a tool only works on the right
one. Nothing here guesses: each section says which box it runs on and what it
needs installed there.

| Box | What it is | How you reach it |
|---|---|---|
| **Host (macOS)** | This repo, the editor, `fpc` for the native suites | your shell |
| **`dos622-test`** | Build box: `ppcross8086` at `/root/fpc-dos`, DOS 6.22 guest | `container exec dos622-test …` |
| **`dosbox-test`** | Gate/bench box: DOS 3.30 guest + the automation webserver on host port 8386 | `container exec dosbox-test …` |

`mtools` and `dosfstools` exist **only inside the containers** — no floppy work
on the host. Container mechanics, the GUI stack and its shutdown procedure live
in [`docs/harness-dosbox.md`](../docs/harness-dosbox.md).

## Run on the host

| Tool | What it does |
|---|---|
| `run_native_tests.sh` | Builds and runs all six native suites (`cm_test`, `gfm_test`, `corpus_test`, `mdspan_test`, `punct_test`, `undo_test`) with the host `fpc`. Needs no container. `tools/run_native_tests.sh <name>` runs one. |
| `gen_spec_data.py`, `gen_casefold.py`, `gen_entities.awk`, `gen_punctsym.awk` | Regenerate the `.inc` tables in `core/` and the example tables in `tests/` from their upstream sources. Run by hand when a table is deliberately re-based; the generated file and its source version go in the same commit. |

## Run inside `dos622-test` (the build box)

| Tool | What it does |
|---|---|
| `build_dos.sh` | `--repo <root> --out <dir> [--gh] [--bench]`. Prints size, DGROUP and md5 per flavour. Reproduces the deployed build byte-for-byte: MARKIT 260,828 B / DGROUP 43,994, MARKITGH 277,996 B / DGROUP 44,594. **Every flavour builds in its own directory** — units are reused whenever a `.ppu` is newer than its source, so a shared directory makes the first flavour's `-d` defines apply to all the rest (measured: `MARKITGH.EXE` at 260,866 B, a CommonMark binary wearing the GFM name). |

## Run inside `dosbox-test` (the gate/bench box)

| Tool | What it does |
|---|---|
| `make_disk.sh` | Builds a fresh zeroed 1,474,560-byte FAT12 floppy with the blessed geometry and serial, copies files in and verifies byte counts on both sides. The image must land under `/dos`. |
| `gates/run_gates.sh` | The screen-gate matrix: 10 legs, 50 byte-for-byte comparisons against `tests/golden/`, one fresh boot per leg. See [`gates/README.md`](gates/README.md). |
| `gates/*.py` | The individual gates. Endpoint, token and output dir come from `GATE_API`, `GATE_TOKEN_FILE`, `GATE_OUT` (`gatelib.py`); nothing hardcodes a path. |
| `gates/benchrun.py` | Timed run driver for the bench build: swap `A:`, prove the swap by `dir a:` byte count, launch `A:\MARKIT.EXE /B /P`, exit through the menu. `gates/benchsession.sh` wraps it with the stale-log defences (stack restart, `C:\MARKITBK.LOG` deleted while the stack is down, md5 of the pulled log). |
| `gates/sustainrun.py` | **Sustained-typing** driver — the Phase 1 window. Types N characters at a fixed human cadence (`gap-ms` apart) instead of a burst, so the per-key record is a distribution over a run that can actually fill the 16-deep keyboard buffer. Optional `nav` moves first, e.g. `down:5,right:40` for a mid-paragraph caret. Relies on the DIARY-V4 diary (`ms=` service time, `qa=` buffer depth). |
| `gates/sustainsession.sh` | Session wrapper for `sustainrun.py`, same stale-log defences; pulls `C:\MARKIT.LOG`. `<disk> <cmdline> <keys> <gap-ms> <nav> <out-log>`. |
| `gates/sustainstat.py` | Summarises a DIARY-V4 log: p50/p90/p99/max per-key service time, keyboard-buffer depth at arrival and completion, and the same figures bucketed by column-into-the-line and document size. Cross-checks `sum(ms)` against the run's own BIOS-tick span — if that disagrees, the timing is wrong and nothing below it means anything. |

## Kept for reference, not part of any gate

Two directories hold the history of the harness rather than its current
surface.

- **`container/`** (34 files) — container-side helpers. **This directory is
  often the only copy of them.** Recomputed by filename against both containers'
  `/root` on 2026-12-24:
  *Installed in `dosbox-test` (15):* `absmove.py`, `aruns.py`, `doskey.py`,
  `dostype.py`, `fxopen.py`, `gapi.sh`, `holdkey.py`, `holdsel.py`,
  `menugate.py`, `screen.sh`, `start-stack.sh`, `themegate.py`, `themegate2.py`,
  `vread.py`, `wrapgate.py`.
  *Installed in `dos622-test` (7):* `aruns.py`, `doskey.py`, `dostype.py`,
  `gapi.sh`, `screen.sh`, `start-stack.sh`, `vread.py`.
  *In neither (19):* `b61run.py`, `b6p4loop.sh`, `compile_shells.sh`,
  `doslowsype.py`, `functest.py`, `gen_shells.py`, `h.py`, `ks.py`, `mapagg.py`,
  `q.sh`, `raben.sh`, `rarun2.py`, `rmouse.py`, `run_rmdiff2.py`, `sb.sh`,
  `symdiff.py`, `symsize.py`, `symsize2.py`, `xmouse.py`.
  Restore anything by copying it to `/root/` and running it with `bash` /
  `python3` (several are not executable). The unreferenced remainder are
  superseded per-run loops and one-off probes, kept because they are the only
  record of how a measurement was taken. `ks.py` and `doskey.py` are documented
  broken.
  Pruned 2026-12-24 (43 → 34): nine scripts with no reference anywhere in the
  repo and not installed in either container were deleted — `b1scr.py`,
  `b6p35loop.sh`, `hkfunc2.py`, `jtopen.py`, `mp.sh`, `perfinstr.py`,
  `resolve.py`, `resolve.sh`, `smoke.sh` (they reference each other and nothing
  else references them). `git log --diff-filter=D -- tools/container` recovers
  any of them.
  ⚠ `menugate.py`, `themegate.py`, `fxopen.py` and `wrapgate.py` here are **not
  the gates**. The gates live in `gates/` and are what `run_gates.sh` runs; these
  are older standalone copies that back up dead `/root/*.py` files and still
  snapshot the bearer token at import.
- **`vmprobes/`** (22 files) — small DOS probe programs and host capture scripts
  from hardware sessions (cursor shape, row counts, attribute behaviour, key
  dumps). Each one answers a question about real hardware; recompile per session.

`testdata/sample4k.md` is a 4 KB typing-speed document that `EDIT.COM` can also
open. `themelab/index.html` is the theme colour preview.

## Deleting something in here

The gate matrix and the native suites are the two things that protect a change.
Before deleting a script, confirm no gate, no doc and no `rules.md` to-do still
names it; the harness doc is the index.
