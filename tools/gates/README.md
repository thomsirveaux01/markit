# Screen gates

Ten legs, **50 comparisons**, each against a golden in `tests/golden/`: a raw
0xB800 text page (4000 bytes, character and attribute bytes interleaved) taken
after the screen stops changing. A gate passes only when the page is identical,
so colour regressions fail the matrix exactly like glyph regressions do.

Everything here runs **inside the test container** (`dosbox-test`), where the DOS
guest, the automation webserver and the `/dos` mount live. The scripts read their
endpoints from the environment (`GATE_API`, `GATE_TOKEN_FILE`, `GATE_OUT`; see
`gatelib.py`) and default to the container's own values.

## Running the matrix

```sh
# in the build container: produce the EXE
tools/build_dos.sh --repo /root/s0 --out /root/b --gh

# in the test container: stage it on a gate disk (must be under /dos)
tools/make_disk.sh --out /dos/gate.dsk --exe /root/b/MARKIT.EXE \
  --file GATE.MD=tests/fixtures/gate.md --file SAMPLE.MD=sample.md \
  --file LANPARTY.MD=tests/fixtures/lanparty.md
tools/make_disk.sh --out /dos/gatefx.dsk --exe /root/b/MARKIT.EXE \
  --file GATE.MD=tests/fixtures/gate.md --file SAMPLE.MD=sample.md \
  --file LANPARTY.MD=tests/fixtures/lanparty.md \
  --file FX2.TXT=tests/fixtures/fx2.txt --file FX3.TXT=tests/fixtures/fx3.txt

# still in the test container: ~20 minutes, one fresh boot per leg
tools/gates/run_gates.sh --disk /dos/gate.dsk --fx-disk /dos/gatefx.dsk --tag cur
```

## What each gate holds

| Gate | Dumps | What a change here would break |
|---|---|---|
| `scrgate` | 18 | A 18-step typing session: arrows, 12-char run, backspaces, overwrite mode, tab, Home/End, a 20-char run, Enter, then a scroll. The general "did editing change the screen" gate. |
| `wrapgate` | 1 | Soft-wrap editing across row edges. |
| `rowgate` | 4 | The row-granular dirty mask (M3): mid-paragraph overwrite (shift-0 anchor), a 45-key typed cascade over row edges (declined keys + bulk anchor + rows below), a 25-key backspace cascade, plain nav. These are the rows the mask newly skips painting, so it exists to catch the mask being wrong. |
| `spantest` | 4 | The per-line span store: typing inside a span, beside one, at a line start, at column 0. |
| `lptest` | 1 | Long-line painting (10 x's into a wrapped line). |
| `scrollgate` | 9 | Bulk row shift on scroll: PageDown/PageUp, ±15/±30 rows, edit-then-scroll, edit-then-jump. |
| `menugate` | 7 | Menu bar and popdown walk, including the wrap-off/reopen sequence that used to ghost menus. |
| `hl124` | 4 | Syntax highlighting at four checkpoints: open, Enter, wrap off, wrap on. |
| `fx2`, `fx3` | 2 | Open/save round-trip against fixture files. |

## Rules that keep the gates meaningful

- **A golden changes only deliberately.** If a gate fails, the change is wrong
  until you can say in one sentence why the new screen is the correct one — then
  regenerate that golden and commit it in its own commit with that sentence.
- **Never regenerate to get green.** Two of the project's parked bugs were
  nearly written off this way.
- **Settle before dumping.** Every dump waits for two identical reads
  (`settle_dump`); a dump taken immediately can catch a half-painted frame and
  blame it on the change under test.
- **One fresh boot per leg.** A screen left over from the previous leg has
  masked a real difference before.
- **`rowgate` and `scrollgate` were born as differentials** against the previous
  deployed EXE rather than as goldens. Their build-72 output is now committed as
  the golden, which makes them reproducible from a clone; the differential mode
  in `run_gates.sh` is still there when you want "does this change the screen at
  all" instead of "does it match the approved screen".
