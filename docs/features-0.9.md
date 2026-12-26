# 0.9 feature plans — feasibility, NOT decisions

The features the user named as the bar for a 0.9 published on GitHub. F1–F4 were the original four;
**F6 and F7 were added 2026-12-04, F8 (search / find-and-replace) 2026-12-05** (F5, the Vim-style
mode, is tracked in `rules.md` and gets its own feasibility pass before it lands here). This records
what is **feasible, what it costs, and what is still undecided**; landed items carry a status line
and their resolved decisions. Each item is taken up one at a time, and the open questions are
resolved with the user before code.

**Status (2026-12-21):** F1, F3, F4, F6, F7, F8 done — F3 (syntax highlighting) landed on main
2026-12-13, disentangled from the spellcheck workstream and shipped without it · **F2
(spellcheck) in progress** on the `bionic/f2-spellcheck` workstream · F5 awaits its feasibility
pass. **Released: v0.8.0a (build 42, 2026-12-09) · v0.8.1a · v0.8.2a — current deploy is
build 65** (GitHub-Flavored variant `MARKITGH.EXE` ships alongside since the GFM merge).

Order of the master to-do entries in `rules.md` is F1..F8; the recommended *execution* order is at
the bottom, and it is not the same.

---

## F1 — Soft wrap (default on, toggle in Options)

**Done (2026-12-04).** The 8088-floor keystroke-latency confirmation is owed in the VM block
(rules.md open issues / questions). Wrap persistence arrived with the separate `MARKIT.INI` config work (2026-12-05), not
the F5 pass.

**Contract:** display-only. The document bytes are never touched — no inserted newlines, real `$09`
tabs stay real tabs, line endings untouched. The current model already satisfies this (logical lines
in `Lines[]`, wrap is purely a paint concern), so the contract is free.

**Why this is the biggest of the four.** The display model assumes *display row == line index*:
`j := VScroll + (row - EDIT_TOP)`. That identity is relied on at **34 `VScroll` sites** and
**22 `HScroll` sites** in `dos/markit.pas` — paint, caret placement, mouse mapping, wheel, page keys,
scrollbar geometry, the status line.

**Already in place, which is why it is feasible at all:**
- `VCols` / `ByteAtCol` already convert between byte offset and *visual* column, handling tab
  expansion and UTF-8 continuation bytes. That is exactly the primitive a wrap needs — a wrap point
  is a visual column.
- The flush layer is **already per screen row** (`RowDirty[1..ROWS]`), with `LineDirty` per line as the
  rebuild flag. A wrapped line simply marks the N rows it occupies dirty. No restructure needed there.

**What has to be built:** a display-row abstraction — `RowOf(line)` / `LineAt(row)` / segment index —
replacing the raw arithmetic, plus a **row index on the heap, not in DGROUP**: worst case is
2 B × 32,767 lines = 64 KB, which DGROUP (25,798 B headroom) cannot absorb and the heap
(measured `MemAvail` 415,448 with a document loaded) can.

**The real risk is keystroke latency mid-document.** Any edit changes one line's row count, which
shifts every row number below it. Recomputing a prefix sum over 30,000 lines on every keystroke is the
thing to measure first. Batch 6b is the cautionary precedent: the flat-line-store refactor was *faster*
at end-of-document and **63× slower mid-document**. Measure on the 8088 performance-floor VM, not in
the container, before committing to a scheme (chunked/coarse index every N lines is the fallback).

**A simplification it buys:** with wrap on there is no horizontal scrolling at all, so `HScroll` and
the horizontal scrollbar go inert on the wrapped path. That removes work rather than adding it.

**Phasing:**
1. Row map + wrapped paint of the visible window; caret on the wrapped row.
2. Everything that maps pointer/key to position through the map: arrows, Home/End, PageUp/Down, wheel,
   selection, mouse click/drag/double-click, drag auto-scroll.
3. Scrollbar geometry (thumb = display rows, not lines), status line "line N", Save/export unaffected.
4. `Options ▸ Wrap` toggle; wrap-off must reproduce today's screen exactly.

**Decisions (locked 2026-12-04, user approved the recommended set):** break at word boundaries,
hard-break only when a single word exceeds the window · no continuation indent at first · the
horizontal scrollbar vanishes when wrap is on (wrap-off documents keep it) · wrap column = window
width, not user-set · global setting, not per-document (persistence landed with the separate
`MARKIT.INI` config work, 2026-12-05) ·
Home/End on a wrapped line jump to the **logical** line's start/end, not the visible row's.

---

## F2 — Spellcheck (Tools menu)

**Delegated to a subagent workstream (branch `bionic/f2-spellcheck`), to be merged later — not a
main-agent task (2026-12-05).** The lookup-mechanism research (how the classic DOS word processors
did it) rides with the subagent; the open questions below do too.

**The governing fact, measured from upstream.** SCOWL/ESDB cumulative word counts (american+english):
size **35 ≈ 50,044** · **50 ≈ 101,362** · **60 ≈ 123,248** · **70 ≈ 166,430**. At roughly 10 bytes per
word as plain text, **a size-60 list is ≈ 1.2 MB — it cannot be loaded into a 640 KB machine.** So
"load the dictionary" is off the table at the base tier.

**The lookup mechanism is NOT decided.** What is settled is only the shape of the problem: the base
tier must answer "is this a word?" without holding a word list in RAM, and the raw list cannot ride the
1.44 MB floppy alongside the app anyway. The user's instruction on how to settle it: **go and look at how
the classic DOS word processors actually did their spellcheck** — they shipped one inside these same
memory limits, so one of them has the answer — and discuss the findings before anything is built.

**Two files, always.** Base dictionary and user dictionary are separate files, because they may have to
live on different disks. The user dictionary also has to support removal and stay inspectable, which rules
out any structure that can only ever grow; a small plain sorted text file satisfies both naturally.

**Dependency on F3.** Spellcheck must skip Markdown syntax — inline code, code fences, URLs, link
destinations, autolinks, raw HTML — or it flags every URL and identifier. That is the same inline-span
scanner F3 needs. **Build it once, share it.** This is the main reason not to do F2 first.

**Interaction model:** the interactive "next misspelling → suggestion list → change / ignore / add to
dictionary" flow, WordPerfect-style — not live squiggles. That matches the locked "DOS on-demand"
decision and it dodges a display problem: text mode has no squiggle channel, and underline is
mono-only (see F3).

**Open questions:** where is the user dictionary created by default — app directory, document
directory, or beside the base dictionary? (This is the same undecided question as T33's
`CLIPBOARD.TXT`; settling the principle once covers both.) Which tier ships by default — size 35 for the
640 KB class, with 60 available as a second file? File naming and extension? Dialect
chosen at build time (one file per dialect) or selectable at runtime? Does any dictionary ship in the
repo/floppy at all, given the 1.44 MB budget?

---

## F3 — Syntax highlighting (non-WYSIWYG)

**Delegated to the same subagent workstream (2026-12-05), to be merged later — not a main-agent
task.** It consumes the shared inline scanner F2 needs, which is why the two travel together.

**The governing hardware fact: text-mode DOS has no bold and no italic.** One character generator per
adapter; there is no bold glyph and no oblique glyph to select. Under plain MS-DOS the only emphasis
channels are **intensity, reverse video, and — on a mono adapter only — underline**; classic on-screen
bold/italic required Hercules RAMFont or later hardware. So "show bold as bold" is not on the table,
and the design has to be built from the channels that do exist.

**Channels actually available:**
- **Mono** (measured: exactly three levels) — mid ink, **bright ink**, lit field; plus underline via
  foreground RGB `001`. No second field, and no dim available on a black field (`$08` is non-display).
- **Colour** — 16 foreground × 8 background; bit 7 is **blink** (keep off by the existing invariant);
  and foreground RGB `001` is a *colour*, not an underline. **Underline is therefore a mono-only
  channel** — the exact inverse of the usual assumption, and the divergence `rules.md` already warns
  about.

**The constraint this exposes, and it is the crux of the design:** *"dim the markup markers" is easy on
colour and impossible on mono-dark.* On colour, marker = foreground 8 (dark grey) on any background.
On mono a dark field has nothing below normal ink — `$08` is invisible text. On mono the only way to
make content stand out from its own markers is to **brighten the content** rather than dim the
markers. Any design that assumes dimmable markers will silently produce invisible characters on MDA.

**Where the span information comes from.** `core/cmark.pas` has **no source-position tracking** — it is
an HTML emitter with pooled slices, built for output, not for mapping back to (line, column). So
highlighting needs a **dedicated display-only inline scanner**: walk one visible line, emit
`(start, end, role)` spans, tolerant of broken and unmatched markup (a spec-conformant parser is the
wrong tool for a line that is mid-typing). Cost is bounded and small: ~21 visible lines × 80 columns
≈ 1,700 characters per full repaint, and only edited lines need rescanning. Keep the attribute map for
**visible rows only** (≈ 1.7 KB) — no whole-document cache, hence no invalidation problem.

**Theme model.** Today there are four surfaces plus `DimInk`, and `RefreshTheme` is the only code that
produces an attribute byte. Highlighting adds **roles** (heading, strong, emph, code, link, marker,
and later misspelling). This is the per-role record the theming work deliberately left room for;
`RefreshTheme` must remain the only producer, or the erase-byte guarantees break.

**What the classics did — researched, because it frames the choice:**
- **WordStar** showed formatting codes *inline in the text flow* (`^B` bold, `^Y` italic, `^S`
  underscore), displacing the text they covered, "so it made it absolutely clear where formatting
  started and finished"; dot commands sat on their own line with a `View ▸ Command Tags` show/hide
  toggle.
- **WordPerfect** kept codes *invisible* in the normal window and revealed them in a separate
  **Reveal Codes** pane (`Alt+F3`/`F11`) showing the same text with bracketed code tokens.
- Word processors that faked WYSIWYG (Word for DOS, WPDOS graphics/page mode) did so by actually
  switching fonts, which needs hardware we do not have.

Both DOS answers are "the source stays visible" or "reveal on demand" — neither pretends a character
cell is a printed page. Markers visible but de-emphasised, content emphasised, is the WordStar
lineage, and it is the right one for a Markdown *source* editor. A Reveal-Codes-style toggle (hide
markers entirely) is a cheap later addition on top of the same scanner.

**EGA/VGA honesty:** in 80×25 text every adapter shows 16 colours at once. EGA picks its 16 from 64
and VGA's palette is redefinable, so per-`VideoKind` palettes buy *better-chosen* colours and more
rows — **never more simultaneous colours**. Palette redefinition is a later refinement, not a
prerequisite for F3. The user's instinct — one contrasting colour on CGA, more colour on EGA/VGA — is
exactly right and is what the model should allow.

**Open questions:** which roles get distinct treatment on mono, given at most two ink levels + reverse
+ underline? Are markers shown-but-dimmed (colour) / content-brightened (mono), or is there a
reveal/hide-markers toggle from the start? Is underline-for-links acceptable as a mono-only behaviour,
knowing colour can't have it? Does highlighting default on?

---

## F4 — Paragraph + Format menus, and keyboard chords

**Done (2026-12-04), container-verified** (all four phases plus the formal Phase 4 battery).
**Resolved as built:** the bar is **seven** menus — File · Edit · Paragraph · Format · Tools ·
Options · Help (`View` dropped by the user 2026-12-05, `Tools` kept for the spellcheck entry);
letters F E P M T O H, so Format is Alt+M, not Alt+F. The Paragraph menu fits the popdown without
splitting (14 rows including dividers); only List Indent uses the flyout. Chords that shipped:
**Strong Ctrl+B · Emphasis Ctrl+I · Underline Ctrl+U · Hyperlink Ctrl+K · Clear Format Ctrl+\\** —
the proposed Ctrl+E (code span) did not ship. (Ctrl+U briefly went to Replace; Replace later dropped
its chord and Ctrl+U became Underline, 2026-12-08.)

Mechanically the cheapest of the four: menu content is table data (`MenuDefs` row plus the flat
`MenuTxt`/`MenuDescs`/`MenuHot` tables), and applying formatting is a text transform that goes through
the existing patch-based undo tape — one operation, one patch, one Ctrl+Z reverts it. That machinery
already exists.

**Hard limits found in the current chrome:**
- **A popdown fits about 22 items** (rows 2..25 less borders). Typora's Paragraph menu has ~28, so it
  **must** be split with submenus — the flyout mechanism already exists (Tabs uses it) — or trimmed.
- **Menu-bar width:** File+Edit+Options+Help is 19 label characters. Adding Paragraph(9) Format(6)
  View(4) Tools(5) gives 43 label characters plus gaps ≈ 57–64 of 80 columns. It fits, but it is
  tight, and the `/P` telemetry drawn on the menu row will collide (debug-only; acceptable).
- **Hotkey collision:** `Alt+F` is File, and the locked rule is *a menu letter beats an item hotkey*,
  so **Format cannot be Alt+F**. Eight menus need a letter plan that does not collide — this is a real
  design decision, not a detail.
- **Three functions key off item index** (`MenuHasFlyout`, `MenuIsEnabled`, `ExecuteMenuItem`); adding
  two menus with submenus edits all three. `rules.md` already flags this hazard.
- **Size:** `MenuTxt` grows from 18 entries to ~40+. Labels and descriptions are strings in RODATA,
  which is inside DGROUP, at roughly `len+9` each → **~2–3 KB DGROUP** against 25,798 B headroom.
  Omitting descriptions for the new items halves it.

**Keyboard chords are safe to add.** `Ctrl+<letter>` carries the modifier in `AL`, so it is unaffected
by the measured trap where the flag byte read *after* `Intr()` can lose a modifier for extended keys.
Taken: `Ctrl+Z Y X C V`. `Ctrl-Break` stays the abort. Free letters include
`A B D E F G I J K L M N O P Q R S T U W`. Shift+letter chords are deliverable (Shift+letter measured
arriving correctly). Starting proposal: `Ctrl+B` strong, `Ctrl+I` emphasis, `Ctrl+U` underline,
`Ctrl+K` link, `Ctrl+E` code span. Avoid chords needing backtick or punctuation — BIOS delivery for
those is unreliable and unmeasured here.

**Open questions — all resolved as built (2026-12-04/05):** layouts locked to the user's item
lists; inline ops TOGGLE (applying Strong to strong text unwraps it); items act on the selection
or the caret's word; `Tools` exists (kept for F2), `View` was dropped.

---

## F6 — Line-endings selector (Edit menu)

**Done, container-verified (2026-12-05).**

**What the code already does (read from the tree; no decision was ever recorded):** on load it counts
CRLF vs LF in the file and **preserves the dominant ending** on save (`UseCRLF := (crlf >= lfcount)`);
new documents default to **LF**; **no final newline** is written — a Save round-trips byte-identical
(TAB byte and CRLF intact, verified in the Phase 3b test).

**What the feature adds:** Typora's Edit-menu selector — `Windows Line Endings (CRLF)` ·
`Unix Line Endings (LF)` · `Insert Final Newline On Save` — with a **checkmark** on the active
setting. Flat checkable items, not a flyout: that is FreeDOS Edit's shape, and it sidesteps the
flyout generalisation F4 Phase 3 needs for List Indent.

**Cost: small.** One new global (`InsertFinalNL: Boolean`), two `ExecuteMenuItem` cases, one
`MenuIsEnabled` line, Edit's `Count` 6 → 10, and a save-path append (one EOL of the active kind after
the last line when the flag is set). The one genuinely new piece is **checkmark draw support**: the
popdown renderer has no per-item "checked" state — add a predicate plus a CP437 `$18` glyph in the
left margin (~10 lines in the item-draw loop).

**Semantics (approved):** per-document, Typora's way — loading a file re-detects and
the checkmark follows the file; picking the other ending flips it for the current document only.
`Insert Final Newline` defaults **off** (keeps the byte-identical round-trip). Persisted with the `MARKIT.INI` config work (2026-12-05):
`CRLF=` and `FINALNL=`.

**Resolved:** line endings are per-document (detection re-wins on each load); `Insert Final
Newline` is the global toggle, default off.

---

## F7 — Display rows: 80×43 and 80×50

**Done, container-verified (2026-12-05).**

**The hardware fact (four sources agree):** there are **no dedicated mode numbers** for 43/50-line
text. The standard mechanism is the normal text mode (3 colour / 7 mono) followed by loading the ROM's
**8×8 font** — `INT 10h AX=1102h` (BL=0) — after which rows = scan lines ÷ 8: **EGA (350) → 80×43,
VGA (400) → 80×50**. For 80×43 on a VGA, first tell it to use 350 scan lines (`AH=12h BL=30h`).
**MDA and CGA cannot do it** — their fonts are fixed in ROM (no font-swapping mechanism), so they
stay 80×25. Availability: MDA 25 · CGA 25 · EGA 25/43 · VGA 25/43/50, on both the colour and mono
paths. Sources: RBIL Table 00010 note [17] (via the `pc-video-adapters` skill), the Linux kernel's
`arch/x86/boot/video-vga.c` (the same sequence, plus `AH=12h BL=20h`/`BL=34h` housekeeping and an
explicit cursor shape), dosbench's INT 10h AH=11h guide, and Ferraro, *Programmer's Guide to the EGA,
VGA and Super VGA Cards* 3rd ed, Table 2.3. **Container measurement (2026-12-05) diverges from the
sources above:** `AX=1112h` is what gives 43/50 rows in the container; `AX=1102h` gives 25. The app
ships the 1112h call; the real-hardware re-check is owed in the VM block (rules.md open issues / questions).

**Why it is cheap for this app specifically (two lucky properties):**
1. **The 160-byte row stride is unchanged.** 80×25 is 25 rows × 160 B; 80×50 is 50 rows × 160 B. The
   `row×160 + col×2` cell arithmetic is byte-identical; only the row count changes. The F1 row map is
   line-based and is untouched.
2. **The layout is already bottom-anchored by name** — `EDIT_BOTTOM=23`, `HSCROLL_ROW=24`,
   `STATUS_ROW=25` are all "from the bottom." Making `ROWS` a runtime variable and deriving those
   three from it is the core of the work; the text area gets taller, the vertical scrollbar stretches,
   and the rest falls out.

**What has to be built:**
1. `ROWS` const → `ScreenRows` variable (25/43/50); `RowDirty` sized to the max (50); bottom rows
   derived.
2. Mode entry in `InitVideo` after the existing adapter detection: if the chosen row count exceeds
   the adapter's capability, fall back to 25. Colour: mode 3 + `AX=1102h` (VGA-43 adds `AH=12h
   BL=30h` first); mono: mode 7 + the same. Cursor shape set for the 8×8 cell (Linux uses scan lines
   6–7). Exit restores the original mode — the machinery already exists.
3. **Live switch (user decision 2026-12-04):** an Options entry — *Screen Rows: 25 / 43 / 50* — with
   unavailable entries dimmed per adapter; switching re-sets the mode and does a full redraw.
4. Verify in the container first (DOSBox implements the EGA/VGA font path, but it needs a
   measurement), then the EGA and VGA VMs in the final VM block.

**Resolved as built:** the entry lives in the **Display window** — a `Rows: 25 43 50` line under
the theme list, Tab to it, ←/→ to pick, live preview as the cursor moves, Cancel restores the
opened count, values above the adapter ceiling dimmed. 43 ships on EGA and VGA (user, 2026-12-05).
The row count persists as `ROWS=` in `MARKIT.INI`.

---

## F8 — Basic search and find-and-replace

Named by the user 2026-12-05 as part of the 0.9 bar. **Done, container-verified (2026-12-05).**

**Scope (approved):** Find = single-line, case-insensitive (ASCII fold), from caret, wrap-around,
a hit is selected and scrolled into view, the dialog stays open (Enter = next, Esc = close).
Replace = the same search plus [Replace] (next hit, stays open) and [Replace All] (whole document,
"N replaced"). Out: multi-line, case-sensitivity/whole-word/regex options, per-hit Y/N/A.

**UI (approved):** Edit menu after Paste (EDIT-style; the item-index shift is accepted);
**chords: Find is Ctrl+F** (2026-12-08, ex-Ctrl+L); the item is 'Find and replace' keeping
accelerator `R` (Redo moved to `E` to free it, 2026-12-07), its chord dropped — Find and Replace
share one dialog.

**Decisions (user-approved 2026-12-05):** Replace All costs **N undo steps** (one per replacement;
`core/undotape.pas` untouched); search semantics are case-insensitive, single-line, from caret,
wrap-around ("yes for now").

**Design points:** the match **is** the selection (`SelectSpan`), so a hit shades like a Shift-arrow
span; Replace routes through `EditSelection`, one `TapeRecord` patch per replacement, so undo/redo,
Modified and the row map come free exactly as in the Paste path. **Replace All uses a dedicated
non-wrapping forward scan** — `FindNext`'s wrap would re-find text an earlier replacement wrote and
loop forever ('a'→'aa' on "aaa" cycles with wrap); the forward scan continues from the caret after
each replacement and terminates by construction. `RenderAll` after every hit/replace: `SelRepaint`
only marks lines dirty, and the dialog's own paint never runs the text pass.

**Cost (measured whole, per the house rule):** Phase 2 build 222,656 B EXE / DGROUP 0xC9B4
(51,636 B, 13,900 B headroom); Phase 2 delta +2,680 B EXE / +92 B DGROUP over the Phase 1 build
(219,976 B / 0xC8E8).

---

## Recommended execution order (differs from the list order)

The order below was the plan; the bar has since been worked in a different order and is mostly
landed — the status line at the top of the file is the current truth.

1. **F1 wrap** — highest structural risk and everything else sits on the row map; do the risky
   refactor while the codebase is smallest. Latency must be measured on the 8088 floor VM.
2. **F4 menus + chords** — independent of everything, cheapest visible value, and `Tools` has to exist
   before F2 can land. Good palate cleanser after F1.
3. **F3 scanner + highlighting** — the scanner is shared infrastructure.
4. **F2 spellcheck** — consumes the F3 scanner; also the item with the most undecided detail.

**What happened instead:** F1 and F4 landed first (2026-12-04); F6 and F7 (parked 2026-12-04) were
worked next (2026-12-05), then F8 (2026-12-05). F2 and F3 went to a subagent workstream rather
than the main agent. F5 still needs its feasibility pass before it can be scheduled at all.
