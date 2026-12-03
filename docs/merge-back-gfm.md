# Merge-back notes - `bionic/standalone` -> main tree (GFM work)

**Date:** 2026-12-02 · **Branch:** `bionic/standalone` @ b2b7998 ·
**Range:** e385e6e..b2b7998 (11 commits, on top of 0859401).

The work was done in an independent tree (`markit-bionic`) to avoid stepping
on the ongoing optimization/feature work in the main tree. Nothing in the
main tree was modified; the only cross-tree action was copying
`MarkdownTestReference-GFM.md` in as the `tests/gfmref.md` probe input.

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

## Files

- `core/cmark.pas` (+1,242 lines) - all engine changes: G1-G4, the tagfilter
  block-type fix, `{$HUGECODE on}`, the `ClosesTableRow` 16-bit fix. **This is
  the file the main tree's optimization work also touches - the merge needs
  care here** (the other agent's recent work is on the CM path; the GFM work
  is largely additive new functions plus the flavour-conditional branches).
- `dos/markit.pas` (1 line) - the `RenderBlockToStream` call now passes
  `flavorCommonMark` explicitly (API change from the TFlavor plumbing;
  behaviour unchanged).
- `tests/` - new: gfm_test.pas, gfm_spec.txt, gfm_ext.txt, gfm_spec_data.inc,
  gfm_ext_data.inc, expcheck.pas, gfmref.md, gfmext.md. Changed: cm_test.pas /
  dbg.pas / dbg2.pas (flavour argument only), corpus_test.pas +
  corpus_golden.txt (corpus extended before the GFM merges, per the corpus
  doc's own rule).
- `tools/gen_spec_data.py` - spec data generator (tag parsing, `--number-all`,
  `--label`).
- `docs/gfm.md` - feature + conformance record.
- `rules.md` (+18) - the latent CM-path overrun diagnosis note.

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
2. **Latent CM-path overrun** - diagnosis in `rules.md` (41442ef); the G3
   workaround stays until it is chased (handed off, deliberately not fixed
   here).
3. **Footnotes** - out of scope by decision (D5); a separate follow-up if
   ever wanted.
4. **DOS size** - MARKIT.EXE 183,258 B with the GFM code compiled in
   (155,708 B at build-22); DGROUP 38,024 B. The GFM code is in the binary
   regardless of the app's flavour choice.
