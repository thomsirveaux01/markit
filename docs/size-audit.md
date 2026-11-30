# Size + RAM audit — build 16 (verified 2026-11-30, second pass)

**Status: nothing here is implemented or approved.** Do the item the user approves, nothing else.

This is the **re-verified** version. Every number below carries an evidence label:
**[M]** measured on our own toolchain in this session · **[X]** external primary source ·
**[A]** arithmetic on measured constants · **[S]** speculation, no evidence yet.
Numbers that changed from the first draft are called out in *Corrections* at the bottom.

Baseline: `dos/markit.pas` build 16, LARGE model, `-Tmsdos -WmLarge -CX -XX` = **198,240 B** **[M]**
(the EXE's own MZ header agrees: 388 pages × 512 − 16 + 96 = 198,240 **[M]**).
Deployed on the hand-test floppy is still build 9 (192,440 B).

## ⚠ The constraint that was missing from the first draft

**DGROUP is effectively full: 64,342 of 65,536 bytes — about 1.2 KB of headroom. [M]**

From `markit-large.map`, `Segments list` (all of these are in DGROUP in the 16-bit LARGE model;
only CODE, STACK and HEAP live outside it):

| segment | size | note |
|---|---|---|
| `_NULL` + `_AFTERNULL` | 34 | fixed RTL |
| `DATA` | 14,720 | |
| `RODATA` | **35,182** | of which `ENT_DATA` = 30,688 |
| `BSS` | 14,406 | |
| **DGROUP total** | **64,342** | **limit 65,536** |

Proved by experiment: changing one `array of string` constant to `array of ShortString`
(62 entries) failed to link with **`Data segment "DGROUP" too large (exceeds 64k by 13520 bytes)` [M]**.

Consequences:
* File size is **not** the only reason to shrink data — RODATA/DATA/BSS growth can break the link outright.
* The entity table is the **only** large DGROUP consumer we own that is shrinkable
  (87% of RODATA). Shaving it buys headroom, not just bytes.
* TDE hit the same wall: its `makefile.dos` carries `/Gt512` `/Ff=2000` with the comment
  *"TDE exceeds the 64K DGROUP"* **[X]**.

## Where the 198,240 bytes are (symbol-attributed, `-Xm` link map)

| bucket | bytes | note |
|---|---|---|
| `cmark.pas` engine code | ~59,482 **[M]** | CommonMark 0.31.2, 652/652 |
| FPC RTL (`system.a` + `dos`/`objpas`/`strings`) | ~40,650 **[M]** | heap, string machinery, exception frames |
| `cmark` constant blobs (RODATA) | 35,182 **[M]** | one symbol `_$CMARK$_Ld1` = **30,688** = `ENT_DATA` |
| `markit.pas` TUI app | ~30,600 **[M]** | the app is ~15% of the binary |
| case-folding tables | 11,622 | `CFTable` + `CFRepl` (full UAX#15) |
| `cmarkutil.pas` | 8,762 **[M]** | UTF-8 decode, casefold |
| *(RAM, not file)* STACK 16,384 + BSS 14,406 | 30,790 | |

Individual symbol sizes re-read from the map and confirmed **[M]**: `DrawStatusBar` 1,398 ·
`FormatPos` 466 · `NormPath` 523 · `Fix83Name` 382 · `RunBench` 705 · `InitEntities` 669 ·
`fpc_dynarray_setlength` 1,219 · `SETUP_ARGUMENTS` 961 · `fpc_unicodestr_concat` 524 ·
`fpc_unicodestr_setlength` 433 · `PushExceptObject` 456 · `RTTISizeAndOp` 494.

## Measured constants that the RAM maths rests on

All measured by compiling a type-size probe with `ppcross8086 -Tmsdos -WmLarge` and reading the
link map (8-element arrays; size/8 = element size) **[M]**:

| type | bytes |
|---|---|
| `SizeInt` | **2** |
| `PtrInt` / `PtrUInt` / `Pointer` | **4** (far pointers in LARGE) |
| AnsiString header (`TAnsiRec`: CodePage `Word` + ElementSize `Word` + Ref `SizeInt` + Len `SizeInt`) | **8** |

So on our target a heap string of length *L* costs `L + 8 + 1` bytes requested.
(The FPC wiki's "3 pointerfuls / 24 bytes" figure is a 32/64-bit statement — on 16-bit LARGE it
is 8. **[X]** + **[M]**)

Heap manager: the **tiny heap** **[M]** — the map contains `REGISTERTINYHEAPBLOCK`,
`INTERNALTINYFREEMEM`, `INTERNALTINYALIGN`, and **no** `GrowHeap`/`ShrinkHeap`/`CheckHeapPtr`
(the classic SysHeap is not linked). From `rtl/inc/tinyheap.inc` on branch `fixes_3_2` **[X]**:

```
TTinyHeapMemBlockSize = PtrUInt;                                  { = 4 bytes here [M] }
TTinyHeapBlock = record Next: PTinyHeapBlock; Size: … end;        { = 8 bytes here [M] }
TinyHeapAllocGranularity = sizeof(TTinyHeapBlock);                { = 8 }
AllocSize := align(Size + sizeof(TTinyHeapMemBlockSize), TinyHeapAllocGranularity);
```

⇒ **per-allocation cost = `align(L + 13, 8)`** for a string of length *L* **[A]**.

## Items, ranked by strength of evidence

### 1. Entity table: repack the blob and stop materialising it — 🔴 biggest, best-evidenced
**File −8,343 to −14,619 B [M content / A format] · RAM −103,856 B ≈ 101.4 KB [A] · DGROUP headroom.**

Re-derived from the raw data (not from the file's own comments): extract with
`sed -n '18p' core/entities.inc | sed -e "s/.*ENT_DATA: string = '//" -e "s/';.*//"`
and validate. Results **[M]**:

| measured | value |
|---|---|
| entities | 2,125 |
| content chars | 30,686 (names 14,004 + hex 12,432 + 2×2,125 separators 4,250) |
| blob in binary | 30,688 B (= content + null) |
| raw UTF-8 bytes of all replacements | 6,216 |
| names byte-wise sorted (violations) | **0** — genuinely sorted |
| min / max name length | 2 (`DD`) / **31** (`CounterClockwiseContourIntegral`) |
| max replacement length | **6 bytes** (`NotSubset`) |
| max prefix-delta suffix length | **29** |
| replacements containing byte `0x3B` (`;`) | **1** |
| replacements that are pure ASCII | 46 |
| names containing chars outside `[A-Za-z0-9#]` | 0 |

Packed-format budgets, all against the 30,688 B blob **[A]**:

| format | size | saving | random access? |
|---|---|---|---|
| A: 1 len byte + absolute name + 1 len byte + raw repl | 24,470 | −6,218 | needs an offset index |
| **A′: one combined len byte** (name ≤ 31, repl ≤ 7 — both confirmed) | 22,345 | **−8,343** | needs an offset index |
| B: prefix-delta names + 1 len byte repls | 18,194 | −12,494 | worse (see caveat) |
| **B′: delta names + repl, combined len byte** | 16,069 | **−14,619** | worse (see caveat) |

**Two caveats that the first draft got wrong:**
* **Do not keep `;` as a separator with raw bytes.** One replacement (`&semi;`) contains byte
  `0x3B` and would corrupt the format. The "store raw bytes, keep the separators" idea saves only
  **1,966 B**, not 6,286 B **[M]**.
* **Any variable-length packed record kills the current binary search** (it needs random access).
  A 2-byte-per-entry offset index costs 4,250 B and eats half the win. Better: names are sorted,
  so all names sharing a first letter are contiguous — a **first-letter index** (62 used letters ×
  2 B = 124 B, or 512 B for all 256) plus a short scan inside the bucket keeps lookups fast at
  essentially the full saving. Entity lookups only happen on `&`, so a bucket scan is cheap;
  note that *non*-entities (e.g. `R&D`) are the common case, so keep a cheap first-char pre-filter.

**RAM [A], using only measured constants:** each entity becomes 2 heap strings
(`align(len+13,8)`) plus 2 pointer-array slots (4 B each):
names 51,056 + replacements 35,800 + pointer arrays 17,000 = **103,856 B (101.4 KB)**, allocated on
the **first entity lookup in any document** (`&amp;`/`&nbsp;` are everywhere) and never freed.
Rounding to the heap granularity is **28,386 B** of that.
*Still an estimate until measured in-guest — see "Must measure".*

Fix shape: binary-search (or bucket-scan) **in place** over the packed blob. Deletes
`InitEntities` (669 B), removes ~4,250 heap allocations and the refcount traffic per lookup, and
frees ~101 KB of conventional RAM and ~8–14 KB of DGROUP.

### 2. Adopt `-O2 -Os` — −8,296 B, re-measured clean
**[M]** baseline 198,240 → `-O2 -Os` **189,944** in a fresh directory. Flags are documented:
`-O2` = level-2 optimisation, `-Os` = "Optimize for size rather than speed" **[X]**.
Needs a full VM validation pass (CGA / EGA / mono) before adoption, and it interacts with the
8088 speed work — `-O2` was declined earlier as a pure size question, but not as a speed question.

Full matrix, all re-measured or previously measured on build 16 (each in a **fresh** dir):

| flags | size | Δ |
|---|---|---|
| current | 198,240 | — |
| `-O2` | 189,976 | −8,264 |
| **`-O2 -Os`** | **189,944** | **−8,296 [M]** |
| `-O3 -Os` | 189,928 | −8,312 |
| `-O2 -Os -Ci-` | 189,864 | −8,376 |
| `-Os` alone | 198,208 | −32 |
| `-O3` alone | 191,864 | −6,376 |
| `-Xs` | 198,240 | **0 — no symbol table in the DOS EXE; idea retired** |

Invalid parameters on this compiler/target: `-CC- -Ct- -Ob- -Oi- -Ov- -Oe- -OoALL`.

### 3. Stack: 16 KB reserved, never declared → +8 KB conventional RAM
**[M]** default `STACK` segment = `0x4000` (16,384 B) with `___stack`/`___stacktop`; compiling the
same probe with **`-Cs8192`** gives `0x2000`. File size does not change (stack is RAM only).
`{$M StackSize,HeapSize}` is the documented directive and `-Cs`/`-Ch` are its command-line forms **[X]**.
TDE links at `/STACK:10240` **[X]**.
⚠ Before adopting: the engine recurses and keeps fixed stacks (`stackPos/stackImage/stackBA:
array[0..200]`, `core/cmark.pas:3391-3393`) — find the high-water mark on the worst document we
own. Do not guess.

### 4. Document buffer: one heap string per line — same pathology TDE's allocator was written for
**RAM: this is what caps document size on 640 KB. [X] precedent, [A] our numbers.**
`dos/markit.pas:169` `Lines: array of string`; the browser repeats it at `:187-188`
(`BFiles`, `BDirs`), re-allocated on every browse.
TDE's `memory.c` header (Public Domain — licence confirmed in `readme_s.txt`: *"a public domain
text (and binary) editor"* **[X]**): two mallocs per line made a 5 MB / 151,173-line file cost
**13 MB instead of 8 MB**; TDE allocates one big block, `MEM_CHUNK 64012u` (just under a 64 KB
real-mode segment, "+12 because Borland uses paragraph allocation, with a four-byte overhead"),
requests ≥ 132 B bypass to `malloc`, blocks sorted by largest free and by address with coalescing **[X]**.
Our per-line overhead with measured constants: `align(L+13,8) − L + 4` ≈ **16–20 B per line [A]**
⇒ 5,000 lines ≈ **100 KB** of pure overhead on top of the text. Biggest effort, biggest payoff.

### 5. Exception handling: −336 B total, not 1–1.5 KB → **not worth it**
**[M]**, each in a fresh directory:

| variant | size | Δ |
|---|---|---|
| baseline | 198,240 | — |
| 2 `except` sites removed (`ReadFileAll`, `WriteFileAll`) | 198,096 | −144 |
| 3 `finally` blocks removed (engine ×2, `ExportHTML`) | 198,048 | −192 |
| all 5 `try` blocks removed | 197,904 | **−336** |
| all 5 removed + `-O2 -Os` | 189,624 | −8,616 |

Also corrected: there are **5 `try` blocks but only 2 `except`** (both in `dos/markit.pas`) and
**3 `finally`** — not "5 try/except sites (3 + 2)". `−336 B` does not justify losing I/O error
recovery or the leak-safe `finally`s. **Recommendation: keep them.** (`-Ci-` alone is only −80 B,
because the frames are pulled by the `try`s, not by IO-checking.)

> **➡ AMENDED (pass 2) [M]: "keep the blocks" still stands, but this item measured the wrong lever.**
> You do not have to *remove* a `try` to save bytes. Changing only the clause
> `on E: TObject do … E.ClassName` to a bare `except` saves **−386 B**, and combined with
> de-classing the engine's two classes it saves **−3,590 B**, because `VMT_TOBJECT` is what holds
> the whole `TObject` family in the link — and it is pulled by that clause. The catch-all still
> catches runtime errors (verified natively). Deferred only because the exception *class name* is
> the live diagnostic for the open export bug. See `rules.md` item 0c (pass 2, 6c–6e) / master to-do **T15**.

### 6. `Tags: array[0..61] of string` — the current form is already the compact one
**[M]** Trying the "obvious" fix — `array[0..61] of ShortString` — **fails to link**:
`DGROUP too large (exceeds 64k by 13520 bytes)`, because a constant array of shortstrings stores
**256 bytes per entry** regardless of length **[X]** (FPC wiki, *Constant strings*). An array of
ansistrings stores pointers + per-string overhead, which is why it fits today. A packed
single-`Char`-blob rewrite would save only a few hundred bytes; the same wiki page's advice
("avoid defining strings in constant arrays") is honoured by the blob rewrite, not by ShortString.
Low value — deprioritise.

> **➡ REOPENED AND SOLVED (pass 2, 2026-11-30) [M].** The blob rewrite is worth **−890 B file and
> −778 B DGROUP**, not "a few hundred bytes", and it is **652/652 with zero behaviour change**.
> Variant `blobtags`: one `|`-delimited blob + `Pos('|'+S+'|', Blob)`. `ShortString` is still
> correctly rejected. The DGROUP half matters more than the file half, because of the 64 KB
> ceiling that frames this audit. See `rules.md` item 0c (pass 2, 6a) / master to-do **T3**.

### 7. Dead — remove from the list
* **`uses cmem`** (C malloc): **not available for our target.** No `cmem` unit exists under
  `units/msdos/8086-large/rtl/` **[M]**, and in the source the non-static path declares
  `external 'c'` — there is no DOS C library to link **[X]**.
* **UTF-16 string machinery** (`fpc_unicodestr_concat` 524 + `setlength` 433): the map attributes
  the references to **`prt0l.o` — the DOS startup object** and to `system.a` internals, **not to
  our units [M]**. Not removable without replacing the RTL startup code.
* **`NormPath` (523) vs `Fix83Name` (382)**: read both — `NormPath` inserts a `\` after a drive
  colon; `Fix83Name` maps `name_ext` → `name.ext`. **No overlap, no saving [M-code-read].**
* **`-Xs`**: 0 B (no symbol table in the DOS EXE).

### 8. Speculative — no evidence yet, rank last
* `DrawStatusBar` 1,398 / `FormatPos` 466 → "table-driven, 0.5–1 KB": sizes are real **[M]**, the
  saving is a guess **[S]**.
* **UPX (`upx --8086 -9`)** — *distribution-time only; RAM is unchanged.* The FPC wiki is actively
  hostile to UPX ("DO NOT UPX binaries routinely", "FPC stopped packaging upx after 2.6.0") and
  lists real penalties: decompression on every run, no memory mapping, AV heuristics **[X]**.
  I could not confirm 16-bit DOS MZ/EXE support from the sources read — **treat as unverified**
  and never adopt it as a substitute for real size work.

## Tier 2 — costs CommonMark compliance. **Recommendation: don't.**

| feature | code bytes |
|---|---|
| Raw HTML (`ParseRawHTML` 2,823 + `ScanHTMLEnd` 2,415 + `ScanHTMLTag` 2,093 + `HTMLBlockType` 2,031 + `ScanCompleteHTMLTag` 1,110) | ≈10,472 **[M]** |
| Link reference definitions (`TryLinkRefDef` 2,036 + `ParseTitle` 1,688 + `ParseDest` 1,605 + `TryRefDefAt` 1,275) | ≈6,604 **[M]** |
| Full UAX#15 case folding (`CFTable` + `CFRepl`) | 11,622 |

The user already declined −42 KB of tables to keep 652/652. These are the spec, not fat.
Note the Raw-HTML trio is *code* (not DGROUP), so cutting it does not help the 64 KB data limit.

## Suggested order — **REMOVED**
Work order lives in exactly one place: **`rules.md` → 🧭 MASTER TO-DO**. This document is the
*measurement record*, not the plan.

Realistic outcome of 1 + 2: **198,240 → ~176–182 KB**, **~101 KB of conventional RAM back**, and
**~8–14 KB of DGROUP headroom** — without touching compliance, features, or the exception handling.

## Must measure (still never done) — these are *measurements owed*, tracked as **T2 / T13** in the
master to-do; kept here because they are open questions, not tasks:
* **Resident conventional-RAM footprint in-guest**: free RAM at prompt → after launch → with
  `SAMPLE.MD` open → **before and after a document containing entities** (isolates item 1).
  **Always record the guest's `CONFIG.SYS` alongside the number.** On 8088 there is no HMA/UMB/XMS/EMS
  — conventional memory only, so the app's own allocations are the whole story.
* 8088 startup latency split (hard disk vs floppy) and real input lag (agent keystroke injection
  is far slower than a human hand).
* Stack high-water mark before shrinking the stack.

## Corrections made in this pass (what the first draft had wrong)
1. `−6,286 B guaranteed by raw bytes` — **false**. Keeping `;` separators saves only 1,966 B, and one
   entity (`&semi;`) contains `0x3B` and would corrupt the format.
2. First entity extraction was contaminated by the file's own comment block; correct extraction is
   line 18 only. Corrected: 2,125 entities / 14,004 name chars / 12,432 hex chars / 6,216 raw bytes.
3. Entity RAM: was "~85 KB", then "~119–136 KB"; with measured constants it is **103,856 B**.
4. AnsiString header on our 16-bit LARGE target is **8 B**, not 12 B (measured; the wiki's
   "3 pointerfuls" is a 32/64-bit statement).
5. try/except cost: was "1–1.5 KB"; measured **−336 B** for all five blocks. An interim "−7,256 B"
   figure was produced in this session and **retracted** — it was stale-`.ppu` contamination.
6. "5 try/except sites (3 + 2)" — actually 5 `try`, **2 `except`**, **3 `finally`**.
7. `cmem` and the UTF-16 string items are **not actionable** (unit absent for msdos; references come
   from the RTL startup object, not our code).
8. `NormPath`/`Fix83Name` "overlapping work" — **no overlap**.
9. The DGROUP 64 KB ceiling (64,342/65,536 used) was missing entirely and is now the framing fact
   of this audit.

## Methodology notes (so the next agent does not repeat the mistakes)
* **Compile each variant in a FRESH directory.** Copying a directory that already contains
  `.ppu`/`.o` files makes FPC silently reuse units compiled with *different* options — this produced
  a bogus −7,256 B result in this session. Proof of a real rebuild: the log shows
  `Compiling …/cmark.pas` and ~8,048 lines compiled.
* `-Xm` takes **no filename** (it writes `<output>.map`). `-vmm` is not a valid option here.
* Map parsing: CODE sections list size/owner on the *following* line, RODATA/DATA/BSS on the *same*
  line; symbol size = next symbol's address − its own within the same segment.
* Type sizes must be measured with a probe program + map, not looked up in docs (docs give 32/64-bit).
* BSD `awk` (host): no `strtonum`, and `/* … */` comments inside a script file are a syntax error —
  use `#`.
* `container exec … bash -lc '…'`: `$M`, `$1` etc. inside single-quoted scripts still expand — quote
  or escape Pascal directives like `{$M}`.

## Environment notes learned alongside this
* New agent VM `8088-dos3-cga-agent`: NEC V20 @16 MHz, `genxt`, 640 KB, CGA, **XT keyboard**, HDD
  `8088-base.vhd`, **`fdd_01` = `mktest.DSK` → the scratch floppy is A: on that machine** (confirm
  drive letters in-guest every time; they differ per VM, and the VM set is the user's to change).
* Verified working there: launch, CGA render, bare-Alt arming, menu open, clean exit. Build number on
  that floppy **not** confirmed (About dialog never opened).
* TDE 5.1v (Public Domain; real-mode `tder.exe` = 147,093 B) is the reference for items 1, 4 and the
  DGROUP workaround. PD ⇒ no clean-room restriction, unlike the GPL FreeDOS EDIT / Blocek.
* Sources: [Size Matters](https://wiki.freepascal.org/Size_Matters) ·
  [FPC Programmer's Guide §$M and string memory](https://www.freepascal.org/daily/doc/prog/progsu104.html) ·
  [TSystemCodePage = Word](https://www.freepascal.org/docs-html/rtl/system/tsystemcodepage.html) ·
  [FPC source `fixes_3_2` rtl/inc](https://gitlab.com/freepascal.org/fpc/source/-/tree/fixes_3_2/rtl/inc) ·
  [TDE on the FreeDOS mirror](https://ibiblio.org/pub/micro/pc-stuff/freedos/files/edit/tde/5.1v/)

---

# Size programme — measurement record (2026-11-30, passes 1 and 2)

All numbers are real `-O2 -Os -Xm` DOS builds of **build-19 source in fresh directories [M]**, plus
the native 652-example harness. **Baseline build 19 = 188,308 B, DGROUP 59,980** (headroom 5,556 of the 64 KB ceiling).
Working tree: `~/markit-size-2026-11-30/` (local, deliberately **not** Dropbox) — `variants/<name>/`
complete buildable trees, `ablations/`, `tables/`, `generators/`, `logs/` (maps + build logs).
Rig scripts live in the container at `/root/p2/` (`build.sh`, `dg.py`, `syms.py`, `graph.py`,
`who.py`, `netdiff.py`) — **the container is throwaway; copy these out if the programme continues.**

## Measured, zero behaviour change
| variant | size | Δ | DGROUP | 652 | note |
|---|---|---|---|---|---|
| `cfr` case-fold → arithmetic ranges | 179,608 | −8,700 | — | ✅ | proven exhaustively |
| `psfull` P/S → full-coverage range table | 188,312 | **+4** | 61,856 | ✅ | astral coverage is free |
| **`bothfull`** = cfr + psfull | **179,612** | **−8,696** | **52,740** | ✅ | **recommended** |
| `blobtags` `IsBlockTagName` → `|`-blob + `Pos` | 187,418 | −890 | 59,202 | ✅ | also −778 DGROUP |
| `htmlbt` `HtmlBlockType` type-6 dedup | 188,020 | −288 | 59,980 | ✅ | |
| `declass` `class` → `object` | 187,720 | −588 | 59,712 | ✅ | net −267 by symbol diff |
| `noexcept` bare `except` | 187,922 | −386 | 59,994 | — | loses class name |
| **`dcne`** declass + noexcept | **184,718** | **−3,590** | 59,590 | — | **conditional** |
| `norefdef1` step 8 → `TryRefDefAt` | 186,244 | −2,064 | 59,980 | ❌ 651 | fails example 210 |
| `both` (P/S trimmed to BMP-only) | 178,308 | −10,000 | 51,660 | ✅ | **rejected — behaviour change** |

* **Case folding → arithmetic range encoding, −8,700 B.** The 1,559-entry UAX#15 table is really
  **198 arithmetic ranges** (`folded = cp + delta`, stride 1 or 2; 186 BMP + 12 astral) **+ 104
  exception folds**: 11,622 B → **2,505 B**. **Proven equivalent exhaustively over all 131,072 code
  points U+0000…U+1FFFF** — 0 mismatches, 0 false folds, ranges disjoint (the old table's code-point
  field is 17 bits, so U+1FFFF is its ceiling anyway).
* **Punctuation/symbol → range table, full Unicode, net −4 B.** `IsPunctOrSymbolCP` is a 334-clause
  boolean expression costing **2,335 B of code**; as sorted `Word` (199 BMP ranges) + `LongWord`
  (135 astral ranges) tables it is **1,876 B of data**. **Astral coverage is FREE once the data is a
  range table** — trimming it buys only 1,304 B more and *does* change behaviour (`_a_`+U+1F600 →
  `<em>a</em>😀` full vs literal `_a_😀` trimmed). Rejected.
* **Entity blob hex → raw bytes: −6,216 B [A]**, all 2,125 entities kept; length-driven walk replaces
  sentinel scanning. Bit-packing the 12-bit header adds ~1,062 B more.
* **`IsBlockTagName`** — see item 6. **Best bytes-per-risk in the whole programme.**
* **The class tax is an interaction, not a lever.** De-classing alone is −588 B, *not* the 3.4–4.5 KB
  a two-trivial-class probe suggested: `VMT_$SYSTEM_$$_TOBJECT` is linked anyway — pulled by
  **`ExportHtml`'s `on E: TObject` / `E.ClassName`** — and that VMT references `Dispatch`,
  `DispatchStr`, `NewInstance`, `Destroy`, `CleanupInstance`, `InitInterfacePointers`, `ToString`,
  `Equals`, `GetHashCode`, `SafeCallException`, `AfterConstruction`, `BeforeDestruction`,
  `FreeInstance`. Only removing **both** the classes *and* the `TObject` clause frees them
  (truly-unlinked 5,215 B − newly-linked 2,215 B = net 3,000 B). **A bare `except` still catches
  runtime errors** (verified natively: divide-by-zero → `TRUE`; `fpc_raiseexception` 244,
  `HANDLE_I8086_ERROR` 275, `PUSHEXCEPT*` 590, `FPC_RUNERROR` 88 all stay linked) — the only loss is
  naming the exception class.
* **`TryRefDefAt` unification is not a delete-one-call job.** Naive routing fails spec **example 210**
  (`[foo]: /url` + `"title" ok` → `<p>&quot;title&quot; ok</p>`): `TryLinkRefDef` is single-line/`Boolean`,
  `TryRefDefAt` returns a next-line index, and `OpenNewBlocks` cannot tell `Parse` to skip lines.
* **`fpc_ansistr_concat_multi` 1,167 B** — sole referencers are our own objects (`RenderBlock` +
  nine `markit` members). `a+b+c` → `(a+b)+c` is semantically identical and calls the 2-operand
  helper, but **all ~12 sites must change in one step or nothing unlinks**. `shortstr_concat_multi`
  (482) is also referenced by `dos0s30.o`/`system0s64.o`, so it may be unreachable by us.
* **The RTL is multi-source: single-site kills are weak.** Of 39.6 KB of RTL, only **2,013 B** is
  referenced by exactly one of our objects. Biggest helper `SYSREALLOCMEM` 2,412.
  `SETUP_ARGUMENTS` 961 + `SETUP_ENVIRONMENT` 289 are pulled **only** by `ParamCount`/`ParamStr` in
  `_main` (~1.25 KB, but changes quoting semantics — declined).
* **Flag sweep is dry:** `-O3 -Os` −32; `-Cr- -Co- -Ci-` −128 (removes checking we need); `-G/-Gn/-Ga/-Gh/-Gr`
  **all fail on i8086**; `-Cg-`, `-b-` no change.
* **Not ours to cut:** RTL Unicode/widestring machinery (2,801 B) and the text-output family are
  pulled by the RTL's own startup and runtime-error printer; our sources contain no `WriteLn`,
  `SetCodePage`, `UTF8Encode` or `UnicodeString`. Only untyped-file I/O (≈ 1,800 B) is ours.

## Price list — what each *feature cut* costs (native 652 ablations)
case fold → ASCII-only: **2** (206, 540) · punct-or-symbol → ASCII-only: **1** (354) · drop *named*
entities: **7** (25, 32, 33, 34, 41, 503, 506) · drop all entities: **13** · drop URL `%%`-encoding:
16 · inline raw HTML: 27 · HTML blocks: 46 · all HTML: 72 · link reference definitions: 77.
Context: **only 14 of 652 examples contain any non-ASCII byte**; the spec uses **12 real named
entities**. **None of these cuts is in the plan.**

## Corrections to earlier estimates
* **`FindRef` "duplicated verbatim, −280 B" is WRONG — it costs nothing.** `TParser.FindRef` is
  absent from the link map; smartlinking already discards the unreferenced copy. **General rule: if a
  copy is unreachable it is already free — test before estimating any "duplicate code" saving.**
  Duplicate-grammar total revised ≈ −6,000 → **≈ −5,700 B** (the two HTML pairs and the code-span
  pair *are* both linked, so those remain live).
* **Item 6 overturned** (blob rewrite worth −890/−778, not "a few hundred bytes").
* **Item 5 amended** (the lever is the exception *clause*, not removing the `try` blocks).
* De-classing 3.4–4.5 KB → **−588 B**; the probe lacked an exception handler.

## Methodology (pass 2) — three map traps that cost an hour
* The map's **reference graph** is in the **`Removing unreferenced sections`** block
  (`Keeping <obj>(<section>) N references` then `References <SYM> in <archive>(<member>)(<seg>)`),
  **not** in `Archive member included because of file (symbol)` — parsing the latter attributes every
  reference to one member and gives nonsense.
* Symbol names appear in **mixed case** for the same symbol → compare case-insensitively.
* Always report the **net** (truly-unlinked minus newly-linked): `declass` looked like −4,756 B gross
  but is **−267 B net**, because constructors reappear under a different mangled name.
* Plus the standing rules: **fresh directory per build** (stale `.ppu` produced a bogus −7,256 B twice),
  `-Xm` takes no filename, and re-run the exhaustive equivalence check for any table re-encoding.
