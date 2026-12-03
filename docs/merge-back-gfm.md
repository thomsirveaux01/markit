# Merge-back notes - `bionic/standalone` -> main tree (GFM work)

**Date:** 2026-12-02 · **Branch:** `bionic/standalone` (merge point tagged
`gfm-merge-point`) · **Range:** e385e6e..branch tip (14 commits at time of
writing, on top of 0859401).

The work was done in an independent tree (`markit-bionic`) to avoid stepping
on the ongoing optimization/feature work in the main tree. Nothing in the
main tree was modified; the only cross-tree action was copying
`MarkdownTestReference-GFM.md` in as the `tests/gfmref.md` probe input.

## How to merge (pre-flighted 2026-12-02)

Dry run against main @ 24eb069 (`git merge-tree --write-tree`, executed in
the bionic tree only - main tree untouched): **clean merge, zero
conflicts**. Merged tree verified: the `rules.md` section below is present
with all cross-reference anchors resolved (`SURVIVING IS NOT SAFE`, `T28`,
`Symbolising a DOS crash address`), the one-line `dos/markit.pas` change is
present, `core/cmark.pas` is the 5,460-line GFM version, and both sides' new
files (`core/undotape.pas`, `tests/undo_test.pas` / the GFM files) are
present.

From the main tree (commit or stash in-flight work first):

```
git fetch /Users/andrew/Library/CloudStorage/Dropbox/Github/markit-bionic bionic/standalone
git merge FETCH_HEAD
```

(or cherry-pick e385e6e..tip). If a textual conflict appears anyway (e.g.
from in-flight work not in 24eb069): the `dos/markit.pas` resolution is the
one-line change listed under Files; the `rules.md` resolution is in
RULES.MD CHANGES at the bottom of this file.

## Commits (oldest first)

| Commit | What |
|---|---|
| e385e6e | cmark: TFlavor plumbing (parser field + render-pass global), no behaviour change |
| 6699a68 | tests: pin GFM 0.29.0.gfm.13 suites, 675-example gate, baseline 641/675 |
| 3a1bcfc | cmark: GFM G1 - emphasis flattening, tagfilter, task lists (641->654/675) |
| 0d9f1c6 | cmark: GFM G2 - strikethrough (654->656/675) |
| f1f7dcd | cmark: GFM G3 - tables (656->671/675) |
| 41442ef | rules.md: note the latent CM-path overrun diagnosis (handed off; keep G3 workaround) |
| 7df4571 | cmark: GFM G4 - extended autolinks; gate redefined to 49 GFM-relevant examples |
| 94e1fa4 | cmark: GFM tagfilter - disallowed tags escaped in every HTML block type |
| f768c84 | tests: on-target export byte-identity probe (expcheck) + GFM inputs |
| 3a9a93b | cmark: 16-bit target fixes - HUGECODE + exact-type var args |
| b2b7998 | tests: expcheck - 8.3-valid output names |
| b2e7cc4 | docs: GFM feature + conformance record; merge-back notes |
| 8704d8d | docs: per-flavour binaries (Option A) - preliminary findings |
| (this commit) | docs: merge-back notes - merge pre-flight results, RULES.MD CHANGES |

## Files

- `core/cmark.pas` (+1,242 lines) - all engine changes: G1-G4, the tagfilter
  block-type fix, `{$HUGECODE on}`, the `ClosesTableRow` 16-bit fix. The main
  tree has not touched this file since the fork, so it merges cleanly.
- `dos/markit.pas` (1 line) - the `RenderBlockToStream` call now passes
  `flavorCommonMark` explicitly (API change from the TFlavor plumbing;
  behaviour unchanged).
- `tests/` - new: gfm_test.pas, gfm_spec.txt, gfm_ext.txt, gfm_spec_data.inc,
  gfm_ext_data.inc, expcheck.pas, gfmref.md, gfmext.md. Changed: cm_test.pas /
  dbg.pas / dbg2.pas (flavour argument only), corpus_test.pas +
  corpus_golden.txt (corpus extended before the GFM merges, per the corpus
  doc's own rule). No overlap with the main tree's new `tests/undo_test.pas`.
- `tools/gen_spec_data.py` - spec data generator (tag parsing, `--number-all`,
  `--label`).
- `docs/gfm.md` - feature + conformance record.
- `docs/flavor-binaries.md` - per-flavour binary (Option A) preliminary
  findings (research only; nothing implemented).
- `rules.md` (+18) - the latent CM-path overrun diagnosis note. **Full text
  and absorption guidance: RULES.MD CHANGES at the bottom of this file.**

## Verify after merge (repo root; fresh output dirs, a stale .ppu is a trap)

```
D=$(mktemp -d); fpc -Cr -Co -Ci -Fu"$PWD/core" -Fu"$PWD/tests" -FE"$D" tests/gfm_test.pas && "$D/gfm_test"
D=$(mktemp -d); fpc -Cr -Co -Ci -Fu"$PWD/core" -Fu"$PWD/tests" -FE"$D" tests/cm_test.pas && "$D/cm_test"
D=$(mktemp -d); fpc -Cr -Co -Ci -Fu"$PWD/core" -Fu"$PWD/tests" -FE"$D" tests/corpus_test.pas && "$D/corpus_test" sample.md | cmp - tests/corpus_golden.txt
```

Expect: **GFM gate 49/49 · base-layer 639/648 (9 expected, listed in the
harness header) · CM 652/652 · corpus byte-identical.**

## Open items for the main tree

1. **App default flavour** - `dos/markit.pas` still exports
   `flavorCommonMark`; GFM mode is a one-line change (product decision, not
   yet made).
2. **Latent CM-path overrun** - diagnosis in `rules.md` (41442ef; text in
   RULES.MD CHANGES below); the G3 workaround stays until it is chased
   (handed off, deliberately not fixed here).
3. **Footnotes** - out of scope by decision (D5); a separate follow-up if
   ever wanted.
4. **DOS size** - MARKIT.EXE 183,258 B with the GFM code compiled in
   (155,708 B at build-22); DGROUP 38,024 B. Measured on the pre-fork
   recipe; the main tree's recipe now includes `-O2 -Os` (2a1414a, build
   24), so re-measure after the merge - do not treat 183,258 B as the
   post-merge number. The GFM code is in the binary regardless of the app's
   flavour choice (per-flavour variants: docs/flavor-binaries.md).

## RULES.MD CHANGES

The only `rules.md` change on this branch is `41442ef`: one new 18-line
section, inserted between the toolchain paragraph (ending "push in with
`container exec -i … bash -c "cat > /abs/path"`") and `## Harnesses &
validation`. It is an **open item, not archaeology** - keep it. In the
pre-flighted merge it lands at line 392 of the merged `rules.md` and all of
its cross-references resolve in the current structure; if you prefer it
elsewhere in your layout, relocate the whole section. Verbatim:

```markdown
## Open: latent CM-path buffer overrun (handed off 2026-12-02 — not yet root-caused)
**Confirmed:** the committed engine is *correct* — the G3 workaround (`f1f7dcd`) keeps the heap layout
byte-identical to G2, so the overrun stays dormant and all gates pass (cm 652/652 · corpus IDENTICAL ·
gfm 671/675). The *clean* table design (column count/alignments/visited as `TBlock` fields, row scratch in
`TParser`; repro worktree `g2wt` = G2 + those fields, no G3 logic) **crashes reliably on a native-Mac corpus
run**, and the crash is **layout-dice-dependent** (see *SURVIVING IS NOT SAFE* above).
**Leading suspect:** the growable arrays, not the parser — per the T28 note above, a cliff near 2ⁿ is an
allocation-shape signature (a geometric ×2 grower asking for one contiguous block). Inspect the capacity
bookkeeping in `SliceArrAppend` / `PtrArrGrow` / `RefArrAppend` and the inline `BufNeed`/`BufAppend` for an
off-by-one or a write past a stale capacity; growing `TBlock`/`TParser` shifts the layout so a latent
over-write lands on something live.
**Dead end (do not repeat):** a native-Mac guard-page custom memory manager traps the write but then wedges
in the Mac RTL's string-heap interaction (0 frees seen through the manager, yet block bases reused) — a
Mac-RTL artifact, not the engine bug; custom managers are already forbidden on the i8086 target.
**Suggested next step:** reproduce on the **16-bit DOS target** (tighter RAM surfaces the over-write),
symbolise per *Symbolising a DOS crash address*, then fix the grow path in source. Keep the committed
workaround until the fix is proven on-target.
```
