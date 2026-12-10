# GFM support - feature and conformance record

**Status (2026-12-02, branch `bionic/standalone` @ b2b7998):** full compliance
with the current GFM standard (spec 0.29, pinned to cmark-gfm
0.29.0.gfm.13) on top of existing CommonMark 0.31.2 compliance. GFM gate
49/49 · CM gate 652/652 · corpus byte-identical · on-target (i8086) export
byte-identical to native.

## What GFM means here

`TFlavor = (flavorCommonMark, flavorGFM)` (core/cmark.pas). The parser carries
the flavour (`p^.Flavor := ...` before `Parse`); the renderer takes it as an
argument (`RenderBlockToStream(root, W, flavor)`). flavourGFM = the CommonMark
core plus the five GFM extensions:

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
  examples (harness numbers 673-699) - all run under flavourGFM; every one
  must pass. Mirrors cmark-gfm's own CI (test/CMakeLists.txt): spec.txt runs
  each example with only its per-example tag (untagged = no extensions),
  extensions.txt runs with all extensions on.
- **Base layer (informational)**: the 648 untagged spec examples are still
  run under flavourGFM; 9 expected failures, all documented in the harness
  header: 610/616/619/620 (no-autolink assertions the autolink extension
  overrides - the tagged examples 621-631 immediately after assert the same
  shapes MUST link) and 140/141/142/145/147 (raw `<script>`/`<style>` blocks
  that tagfilter escapes whenever it is active). Under one flavour the file
  is unsatisfiable by ANY conforming implementation - the reference resolves
  it with per-example tags, and so do we.
- **CM gate** (`tests/cm_test.pas`): CommonMark 0.31.2, 652/652,
  flavourCommonMark - unchanged by the GFM work.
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
- **Emphasis:** flavourGFM flattens redundant same-type nesting (the CM 0.29
  behaviour the GFM spec encodes); flavourCommonMark keeps CM 0.31.2 nesting.
  Spec-version difference, not a defect - 9 plain spec examples differ on
  this and pass under their own flavours.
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
  under flavourGFM, type 1 (`<script>`/`<style>`/`<textarea>`) included.
  Verified against the reference with tagfilter active (spec examples
  140/141/142/145/147 match byte-for-byte). An earlier `htmlType >= 6` guard
  left type 1 blocks raw - it misread the gate's untagged-example semantics
  (no extensions active) as GFM rendering behaviour.

## 16-bit build notes

- `core/cmark.pas` carries `{$HUGECODE on}`: the GFM code pushed the unit past
  the 64 KB per-module code limit (the LARGE model still caps one module's
  code at 64 KB). No near/far procedures are declared in the unit.
- `ClosesTableRow`'s `ParseListMarker` locals are `Integer`, not `LongInt`:
  call-by-var requires an exact type match on i8086 (16-bit Integer).
- MARKIT.EXE (shipped recipe, no `-O2 -Os`): **183,258 B** (build-22 baseline
  155,708 B; +27,550 B is the GFM feature set - it compiles in regardless of
  the app's flavour choice). DGROUP **38,024 B** (25,952 B under the 64 KB
  ceiling), STACK 0x2000, warning gate 3 NEW/DISPOSE / 0 comparison /
  0 comment.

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

## App integration

`dos/markit.pas` exports with `flavorCommonMark` (the single render call in
`ExportHtml`). Switching the app to GFM is a one-line change
(`flavorCommonMark` -> `flavorGFM` there) - a product decision, not yet made.
Both paths compile in either case.
