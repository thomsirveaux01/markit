# GFM support - feature and conformance record

**Status (2026-12-09, main, post-merge):** full compliance
with the current GFM standard (spec 0.29, pinned to cmark-gfm
0.29.0.gfm.13) on top of existing CommonMark 0.31.2 compliance. GFM gate
49/49 · CM gate 652/652 · corpus byte-identical · on-target (i8086) export
byte-identical to native (branch-era run; post-split on-target re-run owed,
see *On-target verification*). Merged from `bionic/standalone` and split into
compile-time flavours (two executables, user decision 2026-12-09): every gate
re-verified after the split; the CM EXE is byte-identical to the v0.8.0a
build-42 release.

## What GFM means here

The flavour is **compile-time** (2026-12-09 split; the branch's runtime
`TFlavor` machinery is gone): `-dGFM` compiles the GFM engine — the CommonMark
core plus the five GFM extensions — and every GFM branch compiles out of the
CM build. One tree, two executables: `markit.exe` (CM) and `markitGH.exe`
(GFM); see docs/flavor-binaries.md. flavourGFM's feature set:

| Extension | Spec section | Added in |
|---|---|---|
| Tables | Tables (extension) | G3 |
| Task lists | Task List Items (extension) | G1 |
| Strikethrough | Strikethrough (extension) | G2 |
| Autolinks | Autolinks (extension) | G4 |
| Disallowed raw HTML | Disallowed Raw HTML (extension) | G1 (tagfilter) |

**Footnotes are out of scope** (user decision D5): they are a cmark-gfm
*implementation* extension, not part of the GFM standard - the spec defines
GFM as the features GitHub supports in user content and has exactly the five
sections above. Separate follow-up if ever wanted.

## Conformance gates

- **GFM gate** (`tests/gfm_test.pas`): the 49 examples that assert GFM
  behaviour - 22 tagged spec.txt examples (tables 198-205, strikethrough
  491-492, autolinks 621-631, tagfilter 652) plus 27 in-scope extensions.txt
  examples (harness numbers 673-699) - all run under -dGFM; every one
  must pass. Mirrors cmark-gfm's own CI (test/CMakeLists.txt): spec.txt runs
  each example with only its per-example tag (untagged = no extensions),
  extensions.txt runs with all extensions on.
- **Base layer (informational)**: the 648 untagged spec examples are still
  run under -dGFM; 9 expected failures, all documented in the harness
  header: 610/616/619/620 (no-autolink assertions the autolink extension
  overrides - the tagged examples 621-631 immediately after assert the same
  shapes MUST link) and 140/141/142/145/147 (raw `<script>`/`<style>` blocks
  that tagfilter escapes whenever it is active). Under one flavour the file
  is unsatisfiable by ANY conforming implementation - the reference resolves
  it with per-example tags, and so do we.
- **CM gate** (`tests/cm_test.pas`): CommonMark 0.31.2, 652/652,
  no define - unchanged by the GFM work.
- **Corpus** (`tests/corpus_test.pas`): no-behaviour-change gate,
  byte-identical to `tests/corpus_golden.txt`.

**Pin:** `tests/gfm_spec.txt` md5 cb49ef1d55cb3d52dec80733c6629980 (672
examples), `tests/gfm_ext.txt` md5 06eccecde6a41588a22edd26c9e66270 (30
examples) - byte-identical at tag 0.29.0.gfm.13 and at master 7fe8904
(verified 2026-11-18). The public spec page (github.github.com/gfm) is stale
relative to its own repo (it shows the disabled task-list examples and
extension examples that moved to extensions.txt): do not "fix" output toward
the page.

## Decisions (each verified against primary sources)

- **Task lists:** type-first serialisation `<input type="checkbox" disabled=""
  />` (checked: `<input type="checkbox" checked="" disabled="" />`), no CSS
  classes. The two "example disabled" spec.txt task-list examples (279/280)
  disagree (disabled-first); they were marked disabled in the very commit that
  added the extension (PR #94, 2018-12-02), and the reference (tasklist.c),
  its active suite, and GitHub's production rendering all use type-first.
- **Emphasis:** the GFM build flattens redundant same-type nesting (the CM
  0.29 behaviour the GFM spec encodes); the CM build keeps CM 0.31.2 nesting.
  Spec-version difference, not a defect - 9 plain spec examples differ on
  this and pass under their own build.
- **Autolinks:** three-part - UrlMatch on ':', WwwwMatch on 'w', bare-email /
  mailto: / xmpp: as a post-pass over finished text nodes; bracket suppression
  (in_bracket); raw-URL storage with the renderer percent-encoding as the
  single escaper (byte-identical to houdini_escape_href).
- **Tables:** row continuation follows cmark-gfm's open_new_blocks - a line
  that would open another block (ATX heading, thematic break, fence,
  blockquote, list marker at EOL, any HTML block type) closes the table
  instead of becoming a row; pipe-less lines are valid one-cell rows
  (`TParser.ClosesTableRow`).
- **Tagfilter:** `filter_html_block` has no block-type restriction -
  disallowed tags (title, textarea, style, xmp, iframe, noembed, noframes,
  script, plaintext) are escaped at their opening `<` in EVERY HTML block
  under -dGFM, type 1 (`<script>`/`<style>`/`<textarea>`) included.
  Verified against the reference with tagfilter active (spec examples
  140/141/142/145/147 match byte-for-byte). An earlier `htmlType >= 6` guard
  left type 1 blocks raw - it misread the gate's untagged-example semantics
  (no extensions active) as GFM rendering behaviour.

## 16-bit build notes

- `core/cmark.pas` carries `{$HUGECODE on}` under `{$IFDEF GFM}` — inert in
  the CM build (build-42 carried none): the GFM code pushed the unit past
  the 64 KB per-module code limit (the LARGE model still caps one module's
  code at 64 KB). No near/far procedures are declared in the unit.
- `ClosesTableRow`'s `ParseListMarker` locals are `Integer`, not `LongInt`:
  call-by-var requires an exact type match on i8086 (16-bit Integer).
- Shipped recipe (container, `-O2 -Os -Xm`), post-split 2026-12-09:
  `markit.exe` (CM) **233,516 B**, DGROUP **51,710 B**, STACK 0x2000 —
  md5 88be794275ddea3fae4d59521322fcf8, **byte-identical to the v0.8.0a
  build-42 release EXE**. `markitGH.exe` (GFM, `-dGFM`) **250,662 B**,
  DGROUP **52,272 B** (13,264 B under the 64 KB ceiling). Comparison
  warnings 0 in both; each binary carries only its own engine.

## On-target verification

`tests/expcheck.pas` replicates the app's export pipeline minus the TUI (raw
byte read, #13/#10 line split, #10 join, DOCTYPE wrapper with escaped
filename title, `RenderBlockToStream`, 512-byte buffered raw write) in both
flavours over SAMPLE.MD, gfmref.md (kitchen sink, from the main tree's
MarkdownTestReference-GFM.md) and gfmext.md (five extension features + G1-G4
paths + table row-continuation and tagfilter edge cases).

- Native build = reference bytes.
- DOS build (ppcross8086, LARGE) run from AUTOEXEC.BAT under DOSBox /
  MS-DOS 3.30, read back with mtype: **all six exports byte-identical to the
  native build** (5,993 + 5,993 + 17,712 + 18,015 + 2,746 + 3,364 B).
- GFM output additionally verified byte-identical to cmark-gfm 0.29.0.gfm.13
  (all extensions, `--unsafe`) on both GFM inputs; CM output identical to the
  reference base layer except the documented 0.29-vs-0.31.2 emphasis case.

**Post-split status (2026-12-10):** on-target (i8086, DOSBox / MS-DOS 3.30,
container) runs of the split builds, compared against native:

- Standard inputs, GFM config: all three exports byte-identical to native
  (5,993 + 18,015 + 3,364 B).
- Capacity ladder, GFM config: U2047/U2048/U2049 (2,048/2,049/2,050 lines),
  U30K (30,000 B), ENT3 (2,125 entities) — first-position exports all
  byte-identical to native (22,634 / 22,645 / 22,656 / 30,117 / 17,501 B).
  A >32,767 B doc (BIG, 64,893 B) dies with a 0-byte log: it is outside the
  app's MaxDocBytes contract and expcheck's 16-bit string read cannot hold it
  — expected ceiling behaviour, not a regression.

**Finding — second-export corruption on i8086 (RESOLVED 2026-12-10; the harness,
not the engine):** when the first export of a process is a large document
(≥22.5 KB / ≥2,047 lines tested; 5.4 KB does not trigger), the NEXT export in
the same process was deterministically corrupted on target (19,169 B vs the
correct 18,015 B; 13 NUL bytes; a ~476 B fragment repeated from mid-document;
tail correct; identical bytes in both configs; native unaffected; the run logged
OK). Root cause, proven by dumping the engine's input strings on target (D/B
.BIN dumps from a diagnostic build): expcheck's own `BuildBody` built the second
export's input with a `Result := Result + ...` concat chain, and that chain
corrupts on i8086 once the heap carries the churn of a prior large export
(~4,000 concats) — the string reached Parse already corrupted (right length,
wrong content: head replaced, fragment repeated), and the engine faithfully
rendered the bad input. The engine is exonerated: with clean inputs it renders
identically on both targets in every run. The app's ExportHtml never
concatenates (one SetLength at final size + Move per line), so the shipped
markit.exe was never affected — the earlier "app-reachable" reading was wrong.
Fix: BuildBody rewritten in the app's two-scan / SetLength / Move pattern.
After the fix the anomaly sequence renders byte-identical to native in both
configs, and the full re-run (std + ladder + both anomaly sequences, 17
comparisons) is 17/17 identical. The standard expcheck inputs never triggered
the anomaly (SAMPLE.MD is small), so the branch-era on-target greens stand but
did not cover this combination.

Separate hardening from the same investigation: `TParser.Create` now initialises
`Root := Nil` — `New()` recycles heap blocks and Parse's opening FreeTree would
`FreeBlock()` an uninitialised Root. Behaviour-neutral (native battery green,
every output unchanged) but it closes a real wild-free hazard for multi-export
sessions. markit.exe/markitGH.exe rebuilt with it: 233,532 B / 250,716 B — the
CM binary is no longer byte-identical to v0.8.0a from this commit on (user
approved the contract ending 2026-12-10).

## App-level export verification (2026-12-10, fx3 builds)

The peak-reduction fixes — soft breaks ride in the text run instead of a
per-break `itNewline` node; the inline parser borrows the caller's source
string instead of copying it; `FBufCap`/`BufNeed` widened to `LongInt` after a
16-bit wrap hung at 32,768 — verified at three levels. Native battery green:
652/652, corpus byte-identical to golden, GFM gate 49/49 (base layer 639/648,
documented), undo 109/109. Output byte-neutral: current-source expcheck refs
identical to the pre-fix `post2-*` baselines on all six standard inputs and to
the native U2047/ENT3 baselines. On-target expcheck 8/8 byte-identical
(CM+GFM standards; U2047-CM 22,634 B; ENT3-GFM 17,501 B).

App level (container, build-42 strings, DOS 3.30): U2047 (22,517 B / 2,047
lines — the pre-fix silent-death input) exports and the app survives; U30K
(30,000 B), U2048 and U2049 likewise; U32K (32,758 B) fails gracefully with
"Export failed: not enough memory", app alive, no file left behind. ENT3
(30,189 B / 2,555 lines) initially died silently in both flavours; the cause
and the fix that resolved it:

- **ENT3**: a silent death, not a hang. Death signature: the frozen frame
  gains the AUTOEXEC `APPDONE` echo / `C:\>` overlay and esc afterwards is
  inert. The guest CPU burn was environmental (idle guest spins ~87%), and the
  previously suspected O(n²) consolidation merge was not the cause (447
  merges). Measured cause: a decodable character reference emitted its own
  inline node (synthetic `&amp;`-per-line doc: 1,001 nodes / 999 consolidation
  merges vs 2 nodes for plain lines) and the entity blob compiles into both
  flavours, so ENT3's one-entity-per-line built 5,551 nodes where U2047/U30K
  build 2 (fix (a) had collapsed the per-line axis). The transient tree
  exceeded the app's loaded heap; `New()` on an exhausted i8086 heap is
  process death, not a deliverable OOM. Fix: the decoded entity text now rides
  in the pending run instead of becoming a node - 6 nodes post-fix; the app
  exports ENT3 in both flavours on target (GH ~40 s; CM after answering the
  overwrite prompt), U2047 stays 2 nodes, U32K stays graceful. One-byte output
  change, spec-conformant: a decoded `&Tab;` at line end is now stripped by
  the soft-break trailing-blank trim, as the pinned spec requires ("Spaces at
  the end of the line ... are removed"); ENT3 export 17,501 -> 17,500 B
  native, 17,498 B from the app (title length).
- **CM + U2047**: exports fine on the stock app (~20 s, frame-verified). An
  earlier "inconclusive" reading was a dropped keystroke, not app behaviour.

Harness notes from these sessions: `/input/type` (dostype.py) intermittently
answers 200 "ok" while no character reaches the guest — verify the screen and
retry; `doskey.py` (`/input/sequence`) was reliable throughout, and list-
navigating the Open dialog (tab + arrows + enter) avoids typing entirely.
`vread.py` text readback can be stale over an open dialog; the video frame is
ground truth. Idle-guest CPU is ~87% in this container - never read CPU as
guest activity. An export onto an existing file asks Overwrite with No
focused - a test that never answers it just waits, which reads as a hang. Stray characters during a dialog-open race dirty the in-memory
doc and the replace-on-open Save prompt then writes it on the next Enter
(observed on C:: U2047.MD +1 B, U2049.MD +10 B) — app contract honoured,
harness at fault; both exports predate those writes.

## App integration

The single render call in `ExportHtml` takes no flavour argument: the binary
**is** the flavour — `markit.exe` (no define) renders CommonMark,
`markitGH.exe` (`-dGFM`) renders GFM. User decision 2026-12-09: one version
number per release, two executables, and the CM binary must stay byte-
identical to the shipped build (it does: v0.8.0a build 42). Release
packaging (floppy layout, artefact names) is an open decision.
