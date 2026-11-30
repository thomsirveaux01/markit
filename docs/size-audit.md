# Size + RAM audit — build 16 (measured 2026-11-30)

**Status: nothing here is implemented or approved.** This file exists so the findings survive
compaction. Each item is either **measured** (link map / compile matrix) or **estimated**
(arithmetic on measured inputs) — the label is on every number. Do the one the user approves,
nothing else.

Baseline: `dos/markit.pas` build 16, LARGE model, `-Tmsdos -WmLarge -CX -XX` = **198,240 bytes**.
Deployed on the hand-test floppy is still build 9 (192,440 B).

## How to reproduce the numbers (~40 s, no guest needed)

```
# in the container, after re-staging sources to /root/tui
/root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX -Xm \
  -Fu…/units/msdos/8086-large/rtl -Fu…/rtl-console -Fu/root/tui \
  -o/root/tui/markit-large.exe /root/tui/markit.pas
```
- **`-Xm` takes no filename** (`-Xm/path` = "Illegal parameter"). It writes `<output>.map`.
- In the map, the `Segments list` gives per-segment totals; the **`Memory map`** section lists
  per-object and per-symbol addresses. Symbol **size = next symbol's address − its own** within
  the address-sorted list. `-vmm` is not a valid option on this compiler.
- Symbol names carry their unit (`CMARK$_$…`, `P$MARKIT_$$_…`, `SYSTEM_$$…`, `TC_$CMARKUTIL_$$…`),
  which is how the bucket table below was produced.

## Where the 198,240 bytes are (measured, symbol-attributed)

| bucket | bytes | note |
|---|---|---|
| `cmark.pas` engine code | **60,930** | CommonMark 0.31.2, 652/652 |
| FPC RTL | **36,844** | 232 symbols: heap ≈4.6 KB, string machinery ≈5.8 KB, exceptions/RTTI ≈1–1.5 KB, `SETUP_ARGUMENTS` 961, `dynarray_setlength` 1,219 |
| `cmark` constant blobs (RODATA) | **32,668** | one symbol `_$CMARK$_Ld1` = **30,688** — that is `ENT_DATA` |
| `markit.pas` TUI app | **29,304** | 143 symbols — the app is only ~15% of the binary |
| case-folding tables | **11,622** | `CFTable` 6,236 + `CFRepl` 5,386 (full UAX#15) |
| `cmarkutil.pas` | **8,762** | UTF-8 decode, casefold, codepoint→UTF-8 |
| `dos` unit | 1,322 | |
| *(RAM, not file)* stack + BSS markers | 30,800 | `___stack` 16,384 + `_edata`→BSS 14,406 |

**Framing to keep:** engine + spec tables + Unicode helpers ≈ **114 KB**, RTL **36.8 KB**, stack
**16 KB**. Our own app code is **29 KB**. Size growth is the standard we chose, not app bloat.

## Compile-flag matrix (measured, all on build 16)

| flags | size | Δ vs baseline |
|---|---|---|
| current | 198,240 | — |
| `-O2` | 189,976 | **−8,264** |
| `-O2 -Os` | 189,944 | **−8,296** |
| `-O3 -Os` | 189,928 | **−8,312** |
| `-O2 -Os -Ci-` | 189,864 | **−8,376** |
| `-Os` alone | 198,208 | −32 |
| `-Xs` (strip symbols) | 198,240 | **0 — no symbol table in the DOS EXE; idea retired** |
| `-O3` alone | 191,864 | −6,376 (worse than `-O2`) |

Rejected as invalid parameters on this compiler/target: `-CC-`, `-Ct-`, `-Ob-`, `-Oi-`, `-Ov-`,
`-Oe-`, `-OoALL`.
`-O2` was declined earlier when it was only a size question — it is now also an **8088 speed**
question, so it deserves a re-look plus a VM validation pass before adoption.

## Tier 1 — free wins (no compliance loss, no feature loss)

### 1. Entity table: repack the blob **and** stop materialising it. 🔴 TOP PRIORITY
**File −12…15 KB, RAM −~85 KB (estimated), plus a lookup speed win.**
- `ENT_DATA` is one constant = **30,688 B** in the binary (`_$CMARK$_Ld1`). Measured composition
  from `core/entities.inc`: 2,125 entities, **14,260 name chars + 12,571 chars of HEX TEXT** for
  the replacements + ~2,130 `;` separators ≈ 29 KB of content.
- Replacements are stored as **hex characters** (`E2889D` = 6 bytes for 3 bytes of UTF-8).
  Storing raw UTF-8 bytes instead: **−6,286 B, guaranteed, zero behaviour change.**
- Names are already byte-wise sorted → drop per-entry separators and use prefix-delta encoding:
  **another ~5–9 KB (estimate)**. Realistic total: 30.7 KB → ~14–16 KB.
- **The RAM bug hiding in here:** `core/cmark.pas:1936-1937` parses the blob into
  `gEntNames, gEntRepls: array of string` — **4,250 individually heap-allocated AnsiStrings** plus
  two 2,125-element pointer arrays (2 × 2,125 × 4 B = 17,000 B). From the measured average lengths
  (6.7 name / 3.0 repl) + FPC's 8-byte string headers + heap size-class rounding ⇒ **~85 KB of
  conventional RAM allocated on the FIRST entity lookup in any document** (`&amp;`/`&nbsp;` are
  everywhere). *Estimated — confirm with the in-guest free-RAM probe (see "Must measure").*
- Fix shape: binary-search **in place** over the packed blob (no `array of string`, no per-entity
  allocation). Deletes `InitEntities` (669 B), removes ~11 `AnsiString` compares + refcount traffic
  per lookup, and reduces the `dynarray`/string RTL pull-in.

### 2. Document buffer is one heap string per line — same pathology TDE's allocator was written to fix
**RAM: the item that decides max document size on 640 KB.**
- `dos/markit.pas:169` `Lines: array of string`; the browser repeats it at
  `dos/markit.pas:187-188` (`BFiles`, `BDirs`), re-allocated on every browse.
- Reference point (TDE's own `memory.c` notes, Public Domain): two mallocs per line made a
  5 MB / 151,173-line file cost **13 MB instead of 8 MB**. Same arithmetic here: a 5,000-line doc
  ≈ 20 KB of pointer array + **~100–120 KB of per-line string overhead** over the text itself
  (*estimated*).
- Fix shape (TDE-style, PD — free to copy): pooled allocator over **64,012-byte chunks** (just
  under a real-mode 64 KB segment, +12 for compiler paragraph overhead), blocks sorted by
  largest-free and by address with coalescing, requests >131 B bypassing to `malloc`.
  Biggest effort here, biggest payoff.

### 3. Adopt `-O2 -Os` (−8,296 B) after a VM validation pass — see matrix above.

### 4. Stack: 16 KB reserved, never declared. **+8 KB free conventional RAM**
- There is **no `{$M}` directive anywhere**, so the EXE reserves `STACK = 0x4000` (16,384 B).
  TDE links at `/STACK:10240`. Setting 8 KB is a one-line `{$M}`.
- ⚠ Measure before doing it: the engine recurses and uses fixed stacks
  (`stackPos/stackImage/stackBA: array[0..200]`, `core/cmark.pas:3391-3393`). Find the high-water
  mark with a probe on the worst document we own — do not guess.

## Tier 2 — costs CommonMark compliance. **Recommendation: don't.** Listed so the number exists.

| feature | code bytes |
|---|---|
| Raw HTML: `ParseRawHTML` 2,823 + `ScanHTMLEnd` 2,415 + `ScanHTMLTag` 2,093 + `HTMLBlockType` 2,031 + `ScanCompleteHTMLTag` 1,110 | **≈10,472** |
| Link reference definitions: `TryLinkRefDef` 2,036 + `ParseTitle` 1,688 + `ParseDest` 1,605 + `TryRefDefAt` 1,275 | **≈6,604** |
| Full UAX#15 case folding (`CFTable` + `CFRepl`) | **11,622** |

The user already declined −42 KB of tables to keep 652/652. These are the spec, not fat.

## Tier 3 — small / cosmetic
- **≈1 KB of UTF-16 string machinery linked in**: `fpc_unicodestr_concat` 524 +
  `fpc_unicodestr_setlength` 433. Find what references them; if incidental, kill the reference.
- **5 `try/except` sites** (3 in `dos/markit.pas`, 2 in `core/cmark.pas`) pull `PushExceptObject`
  456 + `RTTISizeAndOp` 494 + friends ≈ **1–1.5 KB**. Replace with error codes if we want it.
- `Tags: array[0..61] of string` (`core/cmark.pas:433`) — 62 startup-allocated strings; same
  anti-pattern as the entities, just smaller. Pack into a Char-array blob.
- `DrawStatusBar` **1,398** and `FormatPos` **466** → table-driven, ~0.5–1 KB.
- `NormPath` 523 / `Fix83Name` 382 — check for overlapping work.
- `/P` telemetry + `/B` bench = **2,514 B** (measured earlier) — keep while debugging, strip at release.
- Largest app functions for reference: `DrawStatusBar` 1,398 · `RenderAll` 1,394 ·
  `ListBrowserDir` 1,262 · `DrawBrowser` 1,054 · `LoadFile` 879 · `ExportHTML` 793 · `RunBench` 705.

## Suggested order (each needs its own approval)
1. **Entity table repack + in-place search** — biggest, safest; helps size *and* RAM *and* the
   input path (thousands of heap allocations per file disappear).
2. **Stack high-water probe**, then `{$M}` to 8 KB.
3. **`-O2 -Os`** with a full VM validation pass (CGA / EGA / mono agent VMs).
4. **Document-buffer pooling** — its own project.

Realistic outcome of 1 + 3: **198,240 → ~166–174 KB**, plus roughly **90 KB of conventional RAM
back** and a much higher practical document ceiling from item 2.

## Must measure (still never done)
- **Resident conventional-RAM footprint in-guest**: free RAM at prompt → after launch → with
  `SAMPLE.MD` open → **before and after a document containing entities** (this isolates item 1).
  **Always record the VM's `CONFIG.SYS` alongside the number.** On 8088 there is no HMA/UMB/XMS/EMS
  — conventional memory only, so the app's own allocations are the whole story.
- 8088 startup latency split (hard disk vs floppy) and real input lag (agent keystroke injection
  is far slower than a human hand).

## Environment notes learned alongside this
- New agent VM `8088-dos3-cga-agent`: NEC V20 @16 MHz, `genxt`, 640 KB, CGA, **XT keyboard**,
  HDD `8088-base.vhd`, and **`fdd_01` = `mktest.DSK` → the scratch floppy is A: on this machine**
  (confirm drive letters in-guest every time; they differ per VM).
- Verified working there: launch, CGA render, bare-Alt arming, menu open, clean exit to a normal
  prompt. Build number on that floppy was **not** confirmed (About dialog not opened).
- TDE 5.1v (Public Domain, real-mode build `tder.exe` = 147,093 B) is the reference implementation
  for items 1–2 and for the pooled-allocator design. PD ⇒ no clean-room restriction, unlike the
  GPL FreeDOS EDIT / Blocek.
