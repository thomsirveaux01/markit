# Per-flavour binaries (Option A) - preliminary findings

**Status (2026-12-09, main):** Option A **implemented** — in-place
`{$IFDEF GFM}` split, measured below. The 2026-12-02 research findings
(branch `bionic/standalone` @ b2e7cc4, `bionic-dos` measurements) stand as
history. Original question: can the markdown engine live outside `main.exe`
without a performance cost, and does the flavour landscape justify shipping
one binary per flavour?

## Why the performance question is moot

The engine is export-only: `Parse` ([dos/markit.pas:1763](../dos/markit.pas:1763))
and `RenderBlockToStream` ([dos/markit.pas:1806](../dos/markit.pas:1806)) have
exactly those two call sites, both in `ExportHtml`. The editing hot path never
touches the engine, so moving it in or out of the process changes hot-path
performance by zero. The only real questions are RAM and export latency.

## Measured footprints (i8086, LARGE model, `-Xm`)

| Build | EXE | DGROUP |
|---|---|---|
| App + GFM engine (branch-era) | 183,258 B | 38,024 B |
| App + stub engine (measurement-only fake, never ship) | 76,974 B | 15,002 B |
| Engine only, GFM | 133,104 B | 25,598 B |
| Engine only, CM (pre-GFM cmark) | 114,300 B | 25,006 B |
| MARKIT-CM.EXE (build 22, deployed) | 155,708 B | - |
| MARKIT-GFM.EXE (G5) | 183,258 B | 38,024 B |

The engine adds 78,734 B to the app (CM, vs the stub) and 27,550 B (GFM over
CM). 155,708 B cross-verified against rules.md (build 22).

## Option A - build-time flavour variants (recommended)

Ship one binary per flavour from one tree. Zero runtime cost, no double RTL,
no new failure modes. It scales: a future flavour is a future binary, and you
pay RAM only for the flavours you ship.

**Implemented 2026-12-09 (main, post-merge)** as in-place `{$IFDEF GFM}` in
`core/cmark.pas` rather than a separate unit: the branch's GFM code is
interleaved as `TParser`/`TInlineParser` methods, and unit extraction would
require exposing internals; the in-place wrap gives the same binary separation
with zero CM codegen drift — proven by md5: the merged tree's CM build is
**byte-identical to the v0.8.0a build-42 release EXE** (233,516 B, md5
88be794275ddea3fae4d59521322fcf8, DGROUP 51,710 B). `markitGH.exe` (`-dGFM`, plus `-Sg` on the
i8086 cross and a fresh unit dir per flavour — see the *Building* section of
[harness-dosbox.md](harness-dosbox.md)):
**250,662 B**, DGROUP **52,272 B** (the shipped build steps, container). The runtime
`TFlavor` machinery is gone; `RenderBlockToStream` / `ParseInlineString` /
`TInlineParser.Create` keep the build-42 signatures in both configs.

## Option B - two processes (rejected)

DOS 3.3 has no DLLs/DLMs; a separate EXE (INT 21h EXEC) is the only
externalisation mechanism, and a loaded EXE is fully resident (no demand
paging). Design: the child reads the .MD itself (already on disk - zero data
transfer), writes the .HTM, exits with a status code the app maps onto the
existing `EXP_*` kinds.

- Editing RAM: 76,974 B (~106 KB less than today).
- GFM export peak: 76,974 + 133,104 = 210,078 B - 26,820 B **more** than
  today (double RTL + driver + PSP; the app's document heap can no longer be
  freed before the tree grows, so the realistic delta is ~40-60 KB -
  estimate, not measured).
- Export latency: +0.1-1 s per export (estimate: EXEC load of 133 KB is
  ~70-130 ms on an IDE HDD, ~440 ms on a 3.5" HD floppy, plus child I/O).
  Acceptable for a cold path.
- Crash isolation is the one real benefit (an engine fault kills the child,
  not the TUI session) and it is niche: the document path is managed-free
  since the T1 fix.
- The 64 KB DGROUP ceiling is relieved (each process gets its own 64 KB), but
  not urgently: headroom is 27,512 B (65,536 - 38,024, computed).
- Does not generalise to Windows: a future Windows build would use a DLL
  (in-process, on-demand, single RTL) - strictly better than a process split.

Hybrid (CM in-process + GFM external): worst export peak of all options
(~289 KB). Rejected.

## Does the flavour landscape justify a third binary?

The standardized spectrum is Original -> CommonMark -> GFM -> supersets.
There is no standardized flavour between CM and GFM, and none below CM:

- The IANA Markdown Variants registry (12 entries, last updated 2023-03-21)
  contains no variant that is a subset of CommonMark. Registration is
  first-come-first-served and "any level of documentation is sufficient"
  (RFC 7763 sec 6.1.2): it is a naming registry, not a conformance standard.
- GFM is the canonical "regimented middle tier": CM + five extensions.
- The only lighter registered variant, Gruber "Original", could not shrink
  our binary: it is a *rule* variant, not a *code* subset of CM (CM changed
  Gruber's edge-case behaviour for lists, emphasis, code spans, HTML blocks
  and reference links), and it is ambiguous - no numbered spec, no maintained
  reference, no conformance gate to build against.
- The mid-tier flavours that do exist (PHP Markdown Extra, MultiMarkdown,
  Pandoc's Markdown) are built on Gruber's ambiguous core or are supersets.
  Adding one means new parser features (footnotes, definition lists, math,
  citations) - a feature project producing a binary at least GFM-sized, not a
  variant switch. Footnotes is the deferred D5 follow-up.

Sources: [IANA Markdown Variants registry](https://www.iana.org/assignments/markdown-variants/markdown-variants.xhtml)
· [RFC 7763](https://www.rfc-editor.org/rfc/rfc7763.txt) ·
[RFC 7764](https://www.rfc-editor.org/rfc/rfc7764.txt) ·
[Markdown Extra spec](https://michelf.ca/projects/php-markdown/extra) ·
[MultiMarkdown-7](https://github.com/fletcher/MultiMarkdown-7) (7.0.0-beta.2,
C, MIT, test suite + fuzzing; MMD-6 deprecated) ·
[Pandoc manual](https://pandoc.org/MANUAL.html) (variants
`markdown_phpextra`/`markdown_mmd`/`commonmark`/`gfm`, `+ext/-ext` system) ·
three independent feature matrices (ditig.com, markdific.com, markdown.is).

## If "smaller than CM" is ever wanted (parked)

The CM engine's ~25 KB DGROUP is almost entirely data tables:

| Table | Size | Removable while staying CM-conformant? |
|---|---|---|
| `entities.inc` (2,125 HTML5 named references) | ~16.5 KB packed (from the .inc layout, not a binary measurement) | No - CM 0.31.2 sec 2.5 mandates the set; shrinking it stays gate-green but fails conformance (already declined, see rules.md) |
| `casefold.inc` | 10,679 B source | No |
| `punctsym.inc` (smart punctuation) | 6,459 B source | Yes - a cmark option, off by default |

So a conformant "minimal" build saves only a few KB. A genuinely smaller
build is a proprietary dialect (CM minus entities/raw HTML/reference links;
~20 KB estimated from source data sizes) or a hand-rolled mini-renderer
(5-15 KB of code, a second export path, no standard to conform to). Neither
recommended: the CM binary (155,708 B) is the small binary.

## Recommendation

Option A. CM = small (155,708 B), GFM = big (183,258 B). Two processes
rejected on export-RAM peak, non-generalisation to Windows, and a niche
crash-isolation benefit. Multiplatform is already served by `core/`
(source-level platform-neutral, no DOS units) + a future Windows DLL.

## Open items if pursued

1. ~~Split GFM code into its own unit + conditional `uses`~~ — done 2026-12-09
   as in-place `{$IFDEF GFM}` (rationale above).
2. ~~App default flavour~~ (open item in [merge-back-gfm.md](merge-back-gfm.md))
   — resolved: no runtime flavour exists; each binary is one flavour
   (`markit.exe` = CM, `markitGH.exe` = GFM).
3. A third flavour, if ever wanted, is a feature project (footnotes first),
   shipped as a third binary under Option A.
4. ~~Owed before any markitGH.exe deploy: on-target (i8086) expcheck re-run of
   the split GFM build + the capacity ladder on the GFM config.~~ Done
   2026-12-10: both pass — standard inputs and the full ladder (2,048/2,049/
   2,050-line, 30 KB, entity docs) byte-identical to native. One finding came
   out of it (second-export corruption on i8086 after a large first export) —
   root-caused to expcheck's own BuildBody concat chain, harness fixed, engine
   exonerated, app never affected; resolved, detail in [gfm.md](gfm.md).
