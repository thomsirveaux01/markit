# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ FIRST after every compaction.** Single source of truth; the Dropbox copy is the only one (no
> scratchpad copies — they desync). Update only when the user says so.
> **The only to-do list is *Current state & MASTER TO-DO* below**; any other checklist is stale — fold it in
> or delete it.

## ⛔ HARD CONSTRAINTS (do NOT violate)
- **Host:** no installs, host Python scripts or one-off binaries without asking (compilers, emulators,
  package managers, Homebrew/pip/uv, SDKs). Log grants in the **Permissions Log**. Never edit
  `~/.lmstudio/` with file tools — protected, no shell route-around; skills only via
  `bionic_tool(name="skill.install", args=["--skill-folder-path", <scratchpad folder>])`.
- **⛔ NEVER TOUCH 86Box VM CONFIGURATION — EVER.** Nothing under
  `~/Library/Application Support/86Box/Virtual Machines/` (incl. `86box.cfg`): no edits, `sed`, reverts,
  CLI overrides, renderer/CPU/clock experiments, **not even temporarily**. Have the user do it in the UI.
- **⛔ Desktop scope is the agent VMs and NOTHING ELSE.** Never quit the 86Box app. Only user-designated
  agent VMs are ours (**set changes; ask, never assume**); kill only our own VM process (`kill -9 <vmpid>`
  from `pgrep -fl "vmname <vm>"`; SIGTERM ignored). No Finder, other apps, or window/file/automation work
  outside the VMs; `set frontmost` on an agent 86Box process is allowed. Never move windows to fix an
  occluded capture — verify the frame.
- **⛔ Typing into a VM STEALS THE USER'S KEYBOARD.** Never batch a run: one short line, screenshot, **read
  the echoed command back BEFORE Enter.** Never type while the user might be. **Prefer the headless
  container** (no keyboard, no focus); ask for a hands-off window if unavoidable.
- **⛔ Never write the hand-test floppy (`markit35.DSK`)** — no in-guest write, host `mcopy` or remount
  experiment — **without an EXPLICIT deploy order**; guest A: writes are erratic, verify on **C:**.
  **Deploy** = `APP_BUILD` increment + binary copied to the image, **only on the user's explicit word**; a
  test update is not a deploy.
- **No invented `rules.md` policy either way:** do exactly what the user says about this file, each time;
  never generalise an instruction into a standing rule or prohibition. **One standing exception, given by
  the user 2026-12-02:** retire or correct a to-do item in this file as soon as it is done or overtaken,
  **without asking**. That is the only class of `rules.md` edit that needs no per-edit order — new policy,
  new constraints and new sections still need the user's explicit word.
- **Container:** stop it when not needed (compile-only start fine: `sleep infinity`, no DOSBox/VNC).
  **GUI stack down when a job finishes:** `POST /control/shutdown`, wait, `pkill -9 -x`
  dosbox/Xvfb/x11vnc (`-x`, never `-f`; zombie rows normal). Test-env snapshots: LOCALLY, never Dropbox.
- **⚠ Scope discipline:** one approved change = that change only, no bundled "improvements"; report anything
  else noticed.
- **⏱ Waits and `timeout_ms` stay SHORT: 10 s, retry twice (3 × 10 s), then report state with a screenshot.
  Never escalate to 30/45/60/120 s** — a long `sleep` in a bridge pipe blocks the call. Batch work, reply
  concisely, don't pause needlessly; after two failures stop, re-read this file, change strategy.
- **Reporting:** read your own screenshots; never make the user read one. Verify against a primary source
  before recording; never present an inference as a measurement. Never call a reference implementation or
  known-good output "the oracle" — say *reference*, *baseline*, *check*.
- **Read the existing docs rather than writing new docs or helper scripts for a tooling problem.** If they
  genuinely don't cover it, **pause and report** rather than improvising.

## What this file does NOT contain
- **No MS-DOS / retro-hardware programming reference** — no interrupt tables, BDA offsets, adapter
  registers, real-mode minutiae. **Never re-add any of it from memory.** When needed, read the installed
  skills, every fact cited to a primary source: **`msdos-programming`** (INT 21h) · **`realmode-pc`** (8088,
  IVT, BDA, BIOS INTs) · **`pc-video-adapters`** (MDA/CGA/EGA/VGA, INT 10h) · **`fpc-dos`** (FPC
  i8086/msdos) · **`msdos-command-line`** (prompt, wildcards, batch, `CONFIG.SYS`).
- **⚠ A skill citation is not a verification.** Skills have contained errors — in their own "do not repeat
  these errors" lists, phrased as verified corrections with citations, and in pre-digested INT 21h **table
  rows**, the highest-risk place, since a row is exactly what gets copied without its prose. Before acting
  on any bit-layout, register or interrupt claim: **second independent source, or measure.** Corrections go
  back **at source** — staged in the scratchpad, applied with `skill.install`.
- **INT 21h/36h: keep the raw call, never the RTL `DiskFree`** (it drags in the 7303h CD-ROM probe).
  **Free bytes = AX × BX × CX**; DX is the *total* cluster count, not part of the product.
- **Which 86Box VMs exist**, their disks/drives/hardware — the user owns and changes the set. **Ask which
  are available**; confirm drive letters in-guest. Method recorded, targets not.
- **Implementation detail and code-choice reasoning** → comments in `dos/markit.pas` / `core/*.pas`; the code
  is the source of truth. Behaviour looks wrong: read the code, then a primary source, then change it.
- **Harness mechanics** (container, DOSBox automation, mtools, 86Box, capture, injection) →
  `docs/harness-dosbox.md`, `docs/harness-86box.md`. They were 57 KB of this file, paid on every read; do
  not re-add them.
- **Claims about what real hardware does** — any outcome here ("renders correctly on CGA", "verified on the
  VM") is a test result, not a hardware explanation.

## Project
- **"Time to Mark It!"** (availability checked 2026-11-24) — minimalist-but-modern Markdown editors for
  *actual retro hardware*. One shared portable FPC engine, thin per-platform adapters; prefer battle-tested
  code, hand-roll only where nothing fits, document why.
- **Min specs — DOS:** MS-DOS/PC-DOS/FreeDOS 3.3+, 8088, 640 KB, 80×25 text (80×50 / 16-colour are runtime
  enhancements), app ≤ **512 KB**, one 1.44 MB floppy. **Windows:** Win95 OSR2.5+, 386, 8 MB, 800×600
  (stretch 98/2000/XP + modern 64-bit); **Win3.x** stretch (DOS is the fallback for that class); stretch
  ports classic Mac OS, PPC Mac OS X.
- **Core features (both platforms where possible):** open `.md` from other apps; plain + WYSIWYG views;
  `.txt`/`.html` import/export; `.doc`/`.rtf` import (optional); autosave; persisted user flavour;
  native-feel keyboard **and** mouse; persistent working directory.
- **Usable DOS RAM (~580–600 KB loaded) is the #1 constraint;** the 512 KB ceiling is hard.

## Decisions (locked)
- **Engine:** FPC, one codebase → DOS + Win32 (+ retro ports); DOS build framework-free (no LCL),
  smartlinked. Fallbacks if FPC/DOS fails: Open Watcom (V2 fork), TCC, NASM.
- **Memory model: LARGE — LOCKED** (SMALL overflows the 64 KB code limit); never "simplify" back without
  re-measuring.
- **Display:** adapter-aware, hardware-truth first — detect at runtime, verify after setting, restore on
  exit; `/M` `/C` force either path. **All adapters white-on-black** (user, 2026-11-29); alternate palettes
  belong to the Options menu, which opened 2026-12-02 with `Tabs` as its only setting; palettes are still
  unoffered there.
- **Interrupt hooking: exactly ONE — the INT 1Bh break guard** (`CtrlBreakHook`,
  [dos/markit.pas:838](<dos/markit.pas:838>)): `SetVideoMode(OrigMode)`, then chain by restoring the saved
  vector with `SetIntVec` and re-issuing `Intr()` (a real `INT`), never a hand-rolled far call. Nothing else
  hooked: INT 24h → DOS, so `Abort, Retry, Fail?` works (3.3 has no "disk full" error code to catch — hence
  the pre-flight); INT 23h = the wedged-app escape hatch. A past **INT 9** hook wedged input entirely; a bad
  chain reads as "renders fine, ignores all input". **New hooks need explicit approval.**
- **Menu contract (EDIT-style):** bare **Alt arms the menu bar**; ←/→ move; ↓ or Enter opens; Esc backs out;
  Alt disarms; `Alt+F`/`Alt+O`/`Alt+H` open File / Options / Help; `Alt+<hotkey>` executes; `F10` fallback.
  **A menu letter beats an item hotkey** (FreeDOS Edit's rule), so since Options landed `Alt+O` opens the
  menu and File|Open is `Alt+F` then `O`. A flyout item is a **setting, not a command**: Enter opens the
  flyout and leaves the menu open, Esc/Left back out with nothing committed, and the flyout highlight is the
  **cursor**, not the committed value. **`Right` NEVER opens a flyout (T46, 2026-12-02):** a flyout swallows
  `Right` by design, so opening one on `Right` dead-ended the bar at Options and made Help unreachable by
  arrowing. `Right` always moves menus; only `Enter` opens.
- **Overwrite contract (T45, 2026-12-02):** saving onto a name that already belongs to **another** file
  asks `Overwrite <NAME>?` with **Yes/No/Cancel, default No** — the answer that loses data is never the one
  Enter takes. `No`/`Cancel` leave the existing file byte-intact and the document still dirty. **Saving over
  the document's own name is exempt** (case-insensitive, as DOS resolves names), so plain Save and Save As to
  the same name never nag. A directory is not an overwrite target.
  **Export HTML is not exempt** (2026-12-02): export writes HTML, so landing on the document's own `.md`
  name would destroy the source rather than update it -- `ConfirmOverwrite` takes `OwnNameOk` and export
  passes `False`.
- **Tabs:** a TAB is a real `$09` byte in the document, never soft tabs, so files from other apps round-
  trip. Display width is a run-time setting, **default 8** (EDIT/terminal convention, measured on EDIT.COM);
  CommonMark 0.31.2 §2.2 measures 4 and CSS `tab-size` defaults to 8, so there is no single right answer —
  hence the setting rather than a constant. Stop **0 = raw tabs**: one cell holding the `$09` byte, drawn by
  the CP437 font, matching FreeDOS Edit. One Backspace deletes a whole TAB **always** — EDIT.COM's own
  conditional behaviour was measured and deliberately **not** copied (it is not a function of buffer state;
  see `docs/harness-dosbox.md`). Settings are **not persisted** — no `.ini` yet.
- **Export contract (build 19):** export **always** asks where to write — browser opens on the document's own
  drive/directory, derived name pre-filled and editable. Extension **`.htm`** (8.3), **no `<style>` block**
  (user orders). Pre-flight free space (`need = 2 × document + 2048`), refuse with a clear message; **any**
  failure → **erase the created file**; the message names the reason (codes: `ExportHtml`).
- **Markdown 1.0 = CommonMark only;** GFM, Gruber, MultiMarkdown, Pandoc later as user flavours.
- **Windows binary:** single 32-bit Win32 ANSI, Win95 API subset (95/98/ME/2000/XP, modern 64-bit via WOW64);
  Unicode path optional later.
- **Config:** `.ini` on both platforms (portable, no registry): working dir, flavour, shortcuts.
- **Encoding:** UTF-8 internally and on disk, no BOM, no editor fingerprints; convert to the platform code
  page only at the display/input boundary. **Line endings:** detect on open, keep the dominant style on save,
  new files LF, `.ini` override.
- **Spellcheck:** one shared FPC compact-dictionary engine (hash flag + Levenshtein), **ESDB** data
  (github.com/en-wl/wordlist) as a **separate file**; no Hunspell. DOS on-demand, Windows live squiggles.
  Sizes 35/50/**60 default**/70; dialects A=US B=GB-ise Z=GB-ize C=CA D=AU; build tooling (Python+SQLite)
  must **not** ship.
- **Max doc size:** dynamic, sized to available RAM, graceful "too large", allocation failures caught;
  ~256 KB (DOS) / ~4–8 MB (Win) are expectations, not caps.
- **License: MIT;** bundled components keep their own licences (ESDB MIT-like, attribution). DOS TUI is
  **clean-room** — FreeDOS EDIT (GPL-2.0) reference only; TDE 5.1v is **Public Domain**, a legitimate
  reference for the allocator/DGROUP work. **TDE = the Thomson-Davis Editor** (Frank Davis / Jason Hood, PD
  2007; C, line-based) — *not* Borland's Text Development Environment: the PD status stands, the identity was
  wrong. Its `UNDO` record `(line,col,op,len,text,dirty,mod,group)`, `MAX_UNDOS 200` and
  `UndoGroup`/`UndoMove` options independently corroborate a patch-tape undo design, and being line-based it
  transfers to our `Lines[]` model. Do **not** copy its malloc'd doubly-linked node list — that is the T1
  fault shape, and it costs two far pointers plus ~13 B of allocator overhead per node. Turbo Vision's
  buffer-gap `TEditor` is the unusable one: one level of undo only, and the clipboard is a whole editor
  object.

## 🧭 Current state & MASTER TO-DO (2026-12-02)

**Deployed: build 22** (`APP_BUILD`, `dos/markit.pas`), user-confirmed loading and exporting HTML on the
4.77 MHz 8088 / DOS 6.22 VM. Fixed-bug archaeology and tracker IDs live in `git log` and comments. **Sizes
do not add up linearly:** re-measure whole, never sum deltas. One item at a time, each approved separately.

**Built and container-verified since build 22, NOT deployed** (`APP_BUILD` still 22 — a deploy needs the
user's explicit word): Esc no longer quits; TAB is a real `$09` byte; `Yes/No/Cancel` labels; the About
credits; column-exact horizontal scrolling; the corrected h-scrollbar arrow glyphs; **Options ▸ Tabs**
(tab stop 0/2/4/6/8, default 8, per-run, not persisted); and the EDIT-style **open frame** — no bottom
border row, no right border column, text area 21 rows × 78 cols instead of 20 × 77, and the **T34 overlay
 dead-pixel fix**; and **T35, the `IntToStr` truncation** (renamed to `Int16ToStr`, the two
 counter sites moved to `IntToStrLocal`); and **Phase 1 — the table-driven 4-menu bar and the Edit menu
shell** (`MenuDefs` + flat `MenuTxt`/`MenuDescs`/`MenuHot` tables replace every `MenuSel` selector chain;
bar order **File Edit Options Help**; `Alt+E` opens Edit, which costs Export HTML its `Alt+` shortcut by
design; Edit = `Undo U · Redo R · Cut X · Copy C · Paste V`, all **disabled** and drawn `AT_DIM`, navigable
but executing nothing; a disabled item's status row reads `Not available yet`); and **Phase 2 — the
selection model** (an anchor `SelLine/SelCol` plus the cursor, never a copy of the text; `SelSpanFor` hands
`DrawTextArea` a per-row byte span, rendered `AT_INV`; Shift+↑↓←→/Home/End/PgUp/PgDn extend, plain motion
drops, a cursor returning onto the anchor collapses, and `Esc` — inert in the editor ever since the Esc-quit
fix — now clears a selection);
and **Phase 3a — the undo tape** (new unit `core/undotape.pas`: a patch is
`(Line,Col,Removed,Inserted)` recorded in the PRE-edit document, with byte `#10` meaning a
**line break**, so one patch covers inserts, deletes, splits, joins and multi-line replaces;
one `SplicePatch` applies it forward and backward and is the only code path any of them take;
text lives in a byte arena and the records hold offsets, **no managed field is ever stored in a
record** (T1); 200-record rings and a 16 KB arena, and on arena overflow it **forgets history and
keeps the current edit — text is never at risk**; a contiguous typed run coalesces into one record,
**deletes deliberately do not** (an open UX question, cf. TDE's `UndoGroup`); `Ctrl+Z`/`Ctrl+Y` and
Edit ▸ Undo/Redo, which are the first two live menu items; undo restores the cursor **and the
`Modified` flag**, and does not cross `New`/`Open`); and **Phase 3b — replace-on-type and
delete-with-selection** (`EditSelection` turns typing, `Enter`, `Tab`, `Backspace` and `Del` over a live
selection into **one** patch whose `Removed` is the whole `SpanText` of the range, so one `Ctrl+Z` brings the
selection back exactly; a refused splice records nothing and the caller runs its ordinary primitive);
and **the T36–T42 dialog / browser / menu batch** (`GuardUnsaved` puts the `Exit` guard on `New` and
`Open`; `ConfirmExit` becomes `AskYesNoCancel`, whose buttons take focus and whose Esc works;
`RenderAll` dirties on a menu-popdown footprint change; the browser draws its lists **inside** the boxes
with a per-list scroll window; the Drives list comes from BIOS configuration instead of `A:`–`D:`);
and **T43** (`File|Exit` → `Yes` on an untitled doc now quits once the save lands); and **T45 + T46** (the
`Overwrite <NAME>?` confirmation with **No** focused, and `Right` no longer dead-ending the menu bar at
Options); and the **export overwrite guard** (Export HTML went straight through `ExportHtml`, silently
replacing any existing file -- it now runs the same `Overwrite <NAME>?` confirmation, **No** focused, with the
own-name exemption off).
`AT_DIM` was dead code and
is now **`$78` on both paths** — dim on the `AT_INV` field, the only surface it is drawn on. Current test
binary **171,046 B**, DGROUP `0x9850` = **38,992 B** (26,544 B headroom under the 64 KB segment limit)
(the byte figure once printed here as 38,002 was a bad hex→decimal conversion of the same `0x946A`),
against the 512 KB ceiling (T34 cost +146 B / +2 B; T35 cost **+16 B / DGROUP unchanged**; Phase 1
**+640 B / +432 B DGROUP**, almost all RODATA for the new labels and descriptions; **T30+T31 +16 B / DGROUP
unchanged**; **Phase 2 +1,140 B / +16 B DGROUP**; **Phase 3a +4,968 B / +222 B DGROUP** — the tape
itself is heap, 2 rings × 200 records × 14 B + a 16,384 B arena = **21,984 B allocated at startup**
against Phase 0's measured `MaxAvail` 410,124, so ~5 % of the free heap; **Phase 3b +2,154 B / +10 B
DGROUP**; **T36–T42 +1,216 B / +40 B DGROUP**; **T43 +2 B DGROUP** (its binary delta was never
recorded, so **T43 + Phase 4 together = +1,646 B / +248 B DGROUP** from the 168,666 B / `0x973A` build);
**Phase 4 (clipboard) +246 B DGROUP**; **T45+T46 +702 B / +30 B DGROUP**; **export overwrite guard +32 B /
DGROUP unchanged**); comparison warnings 0,
the 3 deliberate NEW/DISPOSE hints, 9,415 lines compiled).
**Verified on target (container, DOS 3.30):** four captions at cols 1/8/15/right; `Alt+E` opens Edit;
attribute readback of video memory confirms `Redo/Cut/Copy/Paste` = `$78` while the selected `Undo` = `$07`
and the armed caption = `$07`; Enter on a disabled item runs nothing, keeps the menu open and shows
`Not available yet`; ←/→ wraps across all four; `Alt+F`/`Alt+O`/`Alt+H`, the Tabs flyout (commit shows
`Tab stop: 2`, label `Tabs (2)`), F10 arm/toggle and `Alt+F`→`X` clean exit all still work; native gates
**652/652** and the corpus **IDENTICAL**.

**Phase 2 verified on target (container DOS 3.30, by scanning `0xB800` for `$70` runs — not screenshots):**
forward extend across a TAB shades **every cell the TAB expands into** (4 `Shift+Right` = 11 cells = the 8
stop cells + 3 glyphs); a 3-row selection shades head-to-EOL / whole middle rows / 0-to-cursor, and
shrinking back across a row boundary un-shades the row it left; `Shift+End`/`Home`/`PgDn`/`PgUp` all correct,
`PgDn` scrolling a whole page with the selection live and leaving no stale cell; collapse-onto-anchor, plain
motion and `Esc` each clear the area **completely**; a **reversed** selection (anchor below the cursor)
normalises; a live selection survives an `Alt+E` dropdown drawn over the same rows and repaints intact after
`Esc`; `Alt+F`→`X`→`N` exits to a clean prompt. **One bug found and fixed here:** `SelRepaint` guarded its
dirty loop on the *new* span being non-empty, so clearing (empty new span) dirtied nothing and left the whole
first row inverse — the T34 shape again, caught by readback; the guard is on the **union** of painted and
new, and that rule now lives in the comment.

**Phase 3a verified on target (container DOS 3.30):** typed `hello` → **one** `Ctrl+Z` removed the whole
word (coalescing works on target) and `Ctrl+Y` put it back, cursor included; `Enter` split a line and one
undo re-joined it; with an empty tape `Ctrl+Z` said `Nothing to undo` and left the document byte-identical;
`Edit` ▸ **Redo** ran from the menu and closed it, while the dim `Undo` item ran nothing and read
`Not available yet`; attribute readback of the open menu showed the gate is live — enabled `Redo` `$70`,
disabled `Cut/Copy/Paste` `$78`, selected item `$07`; `File|New` cleared the tape; and the end-to-end proof
of the flag restore — type, undo back to the clean state, `File|Exit` → **no `Save changes?` prompt**, straight
to `C>`. Native: `tests/undo_test.pas` **84/84** under `-Cr -Co -Ci` (63 at Phase 3a; Phase 3b's replace cases
take it to 84; Phase 4's paste cases take it to **109** — see the validation bar), including a 150-step
differential sweep (tape splice vs an independent naive flat-string edit
at every step, cursor contract, undo/redo against
per-depth snapshots) and a second sweep forced through **real arena overflow** — the suite asserts the
overflow actually happened, so it cannot pass vacuously. It found three bugs before anything reached a VM:
the arena writer stored every byte at the same offset (only 1-byte texts survived), the splice computed the
tail column from 0 instead of the patch column when `Removed` held no break, and the cursor after a produced
break counted from the patch column instead of 0.

**Phase 3b verified on target (container DOS 3.30):** `Shift+Right`×4 over the leading TAB (11 cells) then
`X` → span replaced by `X`, **no `$70` cell left**, cursor after the `X`; **one** `Ctrl+Z` returned the whole
span. A 3-row selection + `Backspace` → range gone, rows collapsed, `sel.py` clean, one `Ctrl+Z` restored
both lines; selection + `Enter` → replaced by a break (blank row then `bravo`, cursor on the new line);
selection + `Del` → the **whole span** deleted, cursor at the patch column; `Esc` cleared a 3-cell selection
and did **not** quit; plain typing with no selection still inserts, and one `Ctrl+Z` removed the single char.
The `Edit` gate read live again — `Undo` `$78` while `Redo` was the `$07` selection, `Cut/Copy/Paste` `$78`,
and the status row switched from `Not available yet` to `Redoes the last undone change`. **Round-trip
proof:** after undoing every edit the buffer was byte-identical to the fixture — `File|Save` rewrote `SEL.MD`
at 264 B with the TAB byte and CRLF intact and the **dir-entry timestamp advanced**, so the read was not a
stale cluster — and `File|Exit` then exited to `C>` with **no** prompt, the `Modified` restore holding across
a full replace cycle.

**T36–T42 verified on target (container DOS 3.30, attribute readback):** browser entries now render
**inside** the boxes (items rows 10–16, borders 9 and 17, captions row 8, buttons row 18) and the Files
window scrolls — 10× Down puts index 10 (`COMP.COM`) on the last visible row at `top=4`, 12× Up brings
`IO.SYS` back to first; the Drives list reads `~A~ ~C~` with **no INT 24h** and the phantom `D:` gone;
`Yes` starts focused and Tab→No, Right→Cancel, Left→No, Shift+Tab→Yes, Enter on the focused Cancel
cancels, and **Esc cancels** with the app alive; walking `File→Edit→Options` leaves only the current
popdown's `$70` runs and Esc leaves the text area **clean**, with **no File-menu ghost under a dialog**;
`File|New` on a modified doc prompts, **Cancel leaves the document intact**, `N` discards correctly;
Backspace + Del no-ops then `File|Exit` goes **straight to `C>` with no prompt**; closing the dialog leaves
**no leftover box** (`sel.py` clean after Esc; positive control while open = rows 9–13 cols 24–54); About
has a blank line above and below the credit and closes clean.

**T39 drive enumeration — measured negatives, expensive to relearn.** **INT 21h/36h is NOT a safe
presence probe:** on a present-but-empty diskette drive it raised **INT 24h** ("General Failure error
reading drive A / Abort, Retry, Fail?") and wedged the browser `[MEAS 2026-12-02, container guest DOS 3.30
under DOSBox — not yet re-run on a VM]`. This **contradicts the `msdos-programming` skill**; the
`FFFF`-invalid-drive return is correct and multi-sourced (MS-DOS PR 3.3, RBIL, R. Brown's book) but its
"with no INT 24h prompt" claim is not, and is corrected at source. RBIL/PR say nothing either way about a
hard error here, so the mechanism argument is the one the skill already cites: answering 36h needs the BPB,
which means reading the disk, which is exactly what prompts. **INT 21h/32h rejected** (RBIL: it reads
the disk to update the DPB, and returns `FFh` for **network** drives, so it would hide them). **INT 21h/0Eh
rejected** (DOS 3.0+ returns the greatest of 5 / `LASTDRIVE` / drives present — it invents letters).
What works: **INT 11h** diskette count (bits 7–6 = count−1, only when bit 0 is set — the AT-era encoding
uses bits 1–0; **both agree on all four VMs**, measured `447D` mono / `446D` colour ⇒ A:, B:, HDD takes
C:, which is exactly the reported machine and confirms `D:` was a phantom) + **INT 13h/08h** on `80h`/`81h`
through `DrivePresent` (reset + params, the proven-safe probe) + always the current drive.
**DOSBox's equipment word depends on whether a floppy is mounted** — `0xD426` (bit 0 clear = "no
diskettes") with A: unmounted, which is how the container was first probed and why its list came out
`A: C:` for the wrong reason, but **`0xD467`** (AL bits 7–6 = 1 ⇒ 2 diskettes) with a floppy mounted, and
then the container's list is right **for the right reason**: `~A~ ~B~ ~C~`, exactly what the four VMs'
BIOSes report. The earlier "the container cannot test this" note was wrong; a VM still has to confirm it on
a real BIOS, but the mechanism is container-checkable.

**Phase 4 (clipboard) verified on target (container DOS 3.30, text + attribute readback):** `Ctrl+C` →
`Copied` with the selection **left marked**; `Ctrl+V` with no selection inserted the block and parked the
cursor after it; **one** `Ctrl+Z` removed a whole multi-line paste and **`Ctrl+Y` put it back** (line 2
`02 bravo` → `02 bravo02 b` → undo → `02 bravo` → redo → `02 bravo02 b`, status `Redo`, cursor `00002:013`);
`Ctrl+X` and `Shift+Del` both cut and drop the selection; plain `Ins` copies and `Shift+Ins` pastes;
**the clipboard survives `File|New`** — copied from `SEL.MD`, `New` gave an empty Untitled doc, `Ctrl+V`
there produced `02 b` with `Pasted`, i.e. copy-from-one-file/paste-into-another works. The `Edit` menu is no
longer dead: with no selection `Cut`/`Copy` read `$78` and `Redo`/`Paste` `$70`, and a selection flips
`Cut`/`Copy` to **`$70`**; Enter on **Copy** executed (`Copied`). Selection size reads exactly in the hint
slot (`Selected 2 bytes`, `Selected 8 bytes`, `Selected 16 bytes`).
**`Ctrl+Ins` is deliberately NOT bound — measured twice on two boots, and the mechanism is STILL OPEN.**
It is delivered (BIOS ring head advances) and does **nothing**: no `Copied`, no `Nothing selected`, no
`Pasted`, no text change, cursor unmoved — so it reaches **neither** branch of the `$52` case, which is not
explained by the binding as written. `keydump` says the record itself looks right (`AL=$00`, `sc=$52`) but
its post-`Intr()` `0040:17` sample is `84`→`02`, i.e. Ctrl gone and a shift bit present, so the flag byte
cannot be trusted for this combination. **Do not re-derive this from the flag byte; re-measure.**

**T45 + T46 verified on target (container DOS 3.30):** menu bar — bare Alt arms `File`, and **three `Right`
presses walk File→Edit→Options→Help** (armed caption tracked by its `$07` attribute run at cols 1-6 / 8-13 /
15-23 / 74-79); `Enter` on Options still opens the `Tabs (8)` flyout and `Esc` backs out of it to the menu,
from which `Right` then reaches Help. Overwrite — Save As onto an existing `KEEP.NEW` raises
`Overwrite KEEP.NEW?` with **`< No >` at `$07` and Yes/Cancel at `$70`** (default No, by attribute readback not
inference); **No** (Enter), **Esc** and **Cancel** each left `KEEP.NEW` at 29 B with `DO NOT LOSE ME` intact
and the app alive, and **Yes** wrote it to 264 B with the document's content; Save As onto the document's own
name (`SEL.MD`) saved with **no prompt**, and the dialog closes with no leftover box (T42 family).
The 0-byte read of `KEEP.NEW` immediately after `Yes` was the documented DOSBox flush trap, not a failed
write — it re-read complete after a graceful shutdown.

**Export overwrite guard verified on target (container DOS 3.30, 2026-12-02):** File ▸ Export HTML onto an
existing `EXPNO.HTM` raises `Overwrite EXPNO.HTM?` with **`< No >` at `$07` and Yes/Cancel at `$70`** — the
same focus convention as T45 (`AT_TEXT` = active). **No** returned to the editor with no `Exported` message
and left the 31 B sentinel **byte-identical with its directory stamp unmoved** (the staging time), so nothing
was written rather than merely nothing visible; `Enter` on the default is likewise No. **Yes** exported
(`Exported EXPTEST.HTM`) and the guest's export of `SAMPLE.MD` is **5,993 B, byte-identical to
`sample-export.htm`** — gate 3 of the validation bar — with the guest's `SAMPLE.MD` md5-identical to the
repo's. **Not target-tested, by omission:** the no-collision case (export to a name that does not exist must
not nag) and the own-name case (export onto the document's own `.md`, where the exemption is now deliberately
off). Both are single-branch reads of `PathIsExistingFile`, upstream of the prompt that is tested.

### Batch 9 — the VM / hardware pass — **PARKED 2026-12-02: agent host control withdrawn**
**Start cold:** read `docs/harness-86box.md` first — loop, capture trap, injection rules, **image budget**
and disk workflow are there; nothing below repeats them. **Ask which VMs are up** (no VM names live in the
repo). **`mktest-A.DSK` carries the current WIP *test* build** (`MARKIT.EXE` 168,666 B, md5 `2e2e2f45…` =
the T36–T42 build, `APP_BUILD` still **22** — a deploy was never ordered, so Help→About reads `build 22`;
tell the WIP build by its **`File Edit Options Help`** menu bar, which build 22 lacks, and by the size).
Its `README.TXT` says all this at the point of use **and carries a numbered hand-check list for the seven
fixes** (Drives box · box geometry and scrolling · the `Save changes?` dialog · dialog and menu ghosts ·
the New/Open guard · the no-op-key exit · About spacing); `SEL.MD` (264 B,
line 1 starts with a TAB) is there for selection.
**That image is now several builds behind** — T43, the Phase 4 clipboard and T45/T46 are **not** on it, so
the hand-test floppy cannot exercise Cut/Copy/Paste or the overwrite prompt. Refreshing it needs the user's
word (it was approved for the previous build, not as a standing permission).
**Boot-verified off A:, not just mtools-verified** (DOS 3.30, `A:\MARKIT.EXE A:\SEL.MD` from the floppy):
loads `264B`, Save As opens on **`A:\`** with the name pre-filled, entries sit inside the boxes, Drives =
**`~A~ ~B~ ~C~`** with no `D:`, closing the browser leaves the text area clean, and Exit goes straight to
`C>` with no prompt. Image md5 `a99e37e8…` — it **drifts** from the mtools-written value because DOS
updates FAT/dir access records while reading, so compare the **files**, never the image hash; the previous
image is backed up locally in `~/markit-floppy-backup/` (never in Dropbox).
**B/C/D still carry build 22** (`MARKIT.EXE` 155,708 B, md5 `093b439d…` identical on all three) — boot and
test without restaging. All four were cleaned 2026-12-02 to the same 10-file set
(`mktest-D`'s guest writes `SAMPLE.HTM`/`U2049.HTM`/`SAVED1.MD` deleted); D keeps its own serial while A/B/C
share one, i.e. they were copied from a single image. **Verify what is actually in a VM's A: before assuming**
— the mono VM was hand-testing from `markit35.DSK`, not a mktest disk; `lsof -c 86Box` names the image each
running VM holds, which is also the check that an image is closed before anything writes it.

**Completed on VMs (evidence: agent captures, one user-supplied screenshot, and a guest-written file):**
* CGA/VGA rendering + mode restore, bare-Alt menu, plain Save to B:, clean exit (earlier sessions).
* **EGA rendering** — MARKIT on EGA: white-on-black body, inverse chrome, clean borders, `Loaded 5408B 130L`.
* **EGA menus** — bare Alt arms the bar; `Alt+F` opens File; Help→About reads `v0.1.0 build 22`.
* **Mono / MDA rendering** — user-run on the mono VM: `markit a:sample.md` from a cold prompt opened the file
  and Help→About reads `v0.1.0 build 22`. Menu bar, About dialog and `< Press any key >` render as a filled
  field with black text, body text bright-on-black, borders clean, scrollbar as dithered mono patterns — no
  attribute garbage, no mode-7 artefacts. **This was the last never-exercised adapter.**
* **Cold-prompt open across drives** — user-run: app on `A:`, document on `B:` (`markit b:sample.md`) opened
  fine. This is the case that once came back with an empty `CurFile`, so the browser bare-name `X:`-strip fix
  is now verified on target, and a non-default-drive document loads correctly.
* **Browser path** — Save As opens on `A:\` with Files + Dirs/Drives + OK/Cancel/Help. First time ever
  exercised: every earlier guest run was File→Save on a named document. **Starting drive is wrong for a
  document on another drive → T30.**
* **Save As end-to-end** — file written to A:, status `Saved`, title bar updated, file on the image.
  **Byte-exactness NOT established:** the buffer carried one stray leading `\n` from an injected Enter, so
  the saved bytes legitimately differed from the source. One clean re-run closes it.
* **T29 `AX` capture on all four machines** — result below; the INT 11h question is settled.

**T29 outcome (measured on four machines; per-machine table in `docs/harness-86box.md`):** INT 11h `AX` =
`446D` on CGA **and** EGA **and** VGA, `447D` on MDA; the video field (AL bits 4–3) reads `11b` on all four,
so **the equipment word discriminates nothing here**, and both code tests are confirmed dead on target
(`AH=$44`: `(AH and $30)=$30` false, `(AH and $08)` false → always False). What does discriminate: **BDA
`40:63`** (`$3B4` mono vs `$3D4` colour) and **INT 10h AX=1A00 answered with `BX≠0`** ⇒ VGA-class; on
mono/CGA/EGA the call comes back echoed (IRET stub). **Still unmeasured:** the `IBM RUNTIME CONFIG` @
`F000:AA55` signature `EgaVgaRom` depends on — `HWPROBE` never tests it. `/M` `/C` stay the escape hatch;
do not rewrite either test before that last measurement exists.

**Parked — the remainder:** clean Save As byte-check · rebuild + re-stage `HWPROBE` (the binaries on the
floppies predate `0859401`: blank `Hz=`, mislabeled `BDA_10_kbdlen`) · the `40:84` rows−1 reading is
unresolved and must be re-measured, not guessed · **`ATTRSWATCH`: one boot, one screenshot — draw `$07 $0F
$70 $78 $01 $08 $04` as labelled swatches on both a black field and a reverse-video field, on mono and on
colour.** This converts every remaining mono-attribute question into a measurement — notably whether `$78`
(documented "reverse video + foreground intensity", hardware-confirmed "dark green on green") really renders
as a usable dim for grayed menu items, which is what `AT_DIM` now assumes. Shift+Tab and the browser's
starting drive were settled by hand at the keyboard on 2026-12-02, filed as **T31** and **T30**, and **both
are now FIXED and container-verified**; Ctrl-C was settled as reserved-for-Copy (T32, closed).

### Bugs found on target (2026-12-02, hand-test on the mono VM) — all FIXED
* **T30 — Save As ignored the document's drive and directory. FIXED 2026-12-02, verified on target.**
  Was: with a document open from another drive, Save As opened the browser on the DOS current disk. The
  File|Save As item called `BeginBrowser(2)` with **no seed**, and `BeginBrowser` then defaulted to
  `BDrive := GetDrive` with `BPath` reset to the root. Export had always seeded correctly, so the fix is to
  do what export does: `BeginBrowser(2, CurFile)`. **The rule that survives: any browser opened against the
  current document must seed from `CurFile`** — the other two mode-2 call sites are guarded by
  `CurFile = ''`, which is why they were never bugs.
  **Verified in-container on both halves:** doc in `C:\MDOC\` → Save As opens on `C:\MDOC`; doc opened from
  `A:` with the DOS current drive `C:` (the reported shape, via a scratch floppy) → Save As opens on `A:\`,
  name pre-filled. Nothing was ever written to `markit35.DSK` or to A:.
* **T31 — Shift+Tab did not walk focus backwards. FIXED 2026-12-02, verified on target.**
  **Shift+Tab arrives as an EXTENDED key: `AL=$00`, scan `$0F`, `0040:17=$02` (measured, not expected),** so
  the `#9` handler could never see it — the ASCII was never `#9`, which is why no amount of shift-flag
  testing could help. Fix: match scan `$0F` in the extended-key branch. **Deliberately NOT gated on the
  shift flag**: `NextKey` samples `0040:17` *after* `Intr()` and that sample can lose the modifier (see the
  `Ctrl+Ins` caveat), and plain Tab is never extended while Ctrl/Alt+Tab are unbound, so the scan code alone
  is both the correct and the more robust match. **Verified in-container by attribute readback:** Tab×4 puts
  focus on Cancel (`$07`), one Shift+Tab moves it back to OK (`$07`, Cancel `$70`).
* **T32 — Ctrl-C: never was an escape hatch, and nothing uses it — reserved for Copy.** Measured on
  target: inert (no exit, no message, editing unaffected). Code-level reason, read directly: the editor
  dispatch handles Esc/Enter/Backspace/Tab/printables only and drops every control character at the
  `KeyCh >= #32` filter (`dos/markit.pas:3182`); the app has **zero Ctrl-key bindings**, so nothing ever
  claimed Ctrl-C. The comment "Ctrl-C stays the raw escape hatch" (`dos/markit.pas:837`; the hook itself is
  :838) is wrong twice — the app never yields to DOS while editing, and the interrupt-time exit is the hooked
  INT 1Bh (Ctrl-Break), which does the video teardown. **Decision 2026-12-02 (user): reserve Ctrl-C for
  Copy** when the clipboard lands (T32 → **landed 2026-12-02, Phase 4: Ctrl+C is Copy**); **Ctrl-Break is
  the documented abort**. The `CtrlBreakHook` comment is already corrected (`3469a97`) — nothing left here.
  **Ctrl-C arrives as `AL=$03`, scan `$2E`, `0040:17=$04` — MEASURED 2026-12-02.**
  **THE INT 23h QUESTION IS CLOSED, and the earlier warning about it was wrong.** Measured with `keydump` on
  DOS 3.30: the INT 23h vector was the **DOS default** `0C5B:013C` (so a fired INT 23h genuinely would have
  terminated the probe — the test was real), the break-check flag defaults **`$00`, OFF**, and after
  consuming Ctrl-C via INT 16h an `INT 21h AH=40h` write **survived — and survived again with break-check
  forced ON** (`AH=33h AL=01 DL=01`), twice. `0040:26` is **unchanged** by Ctrl-C, so the "BIOS latches
  Ctrl-C there" premise is false; Ctrl-C sets `0040:18` to `$01` (bit 0), while bit 7 (`$80`) is the
  Ctrl-**Break** bit that plain Ctrl-C does not set. Mechanism, matching the MS-DOS Encyclopedia: INT 23h
  fires when `03h` is the character read **by a DOS character-I/O function**, and on other calls only with
  Break ON — we read via INT 16h, so `03h` never passes through DOS and nothing latches. **⇒ Ctrl-C is safe
  to bind to Copy: no INT 23h hook and no flag poking needed.** Ctrl-Break stays the abort (INT 1Bh, hooked).
  Caveat: DOS 3.30 under DOSBox — mechanism understood *and* measured, not yet re-run on the 86Box VMs.

* **T34 — closed overlays left dead pixels that were never repainted. FIXED 2026-12-02, verified on target.**
  Was: open Export HTML and Esc out and the browser's and File popdown's cells stayed on screen forever.
  **Root cause:** `DrawTextArea` cleared a viewport row only when `j < Length(LineDirty)`, and `LineDirty` is
  sized to `Length(Lines)`, so whenever the document was shorter than the 21-row window **every row below the
  last line was never rebuilt** — and `MarkAllDirty` could not reach those rows either, only marking
  `0..High(LineDirty)`, which made `RenderAll`'s `Overlay <> PrevOverlay → MarkAllDirty` insurance a no-op
  for exactly the rows overlays dirty. Same cause ghosted a **deleted last line** and a **shorter loaded
  file**. **Fix:** a `TailDirty` flag blanks the viewport rows past the last line (`FillRect`, so it marks
  `RowDirty`); set by `MarkAllDirty` and by a line-count/scroll backstop in `RenderAll`. Verified in-container
  on DOS 3.30: Esc from the Export browser, `File|New` over 3 typed lines, and closing Help all leave the
  text area completely clean.

* **T35 — `IntToStr` silently truncated anything above 32,767. FIXED 2026-12-02, verified on target.**
  `dos/markit.pas` declared its own `function IntToStr(n: Integer)`; `Integer` is 16-bit signed on i8086, so
  a `LongInt` argument was truncated **at the call boundary** and nothing warned — the comparison-warning
  gate fires on literal arguments only. Measured (`tools/vmprobes/itest.pas`): 415,448 → `22232`, 65,536 →
  `0`, 32,768 → a lone `-`.
  **Only two call sites could actually overflow, and proving that is the part worth keeping.** FPC declares
  `Length(S): SizeInt` for strings **and** `Length(A): SizeInt` for dynamic arrays, and `SizeInt` is 16-bit
  on this port — measured twice on target (`tools/vmprobes/szprobe.pas`: `SizeOf` = 2, and exact-width
  overload resolution picks the 16-bit overload for `Length()` of both kinds, with declared-type controls
  proving the oracle works). So `IntToStr(Length(data))` and `IntToStr(Length(Lines))` **could never
  truncate**: the value cannot exist. They were on the fix list until measured.
  **Fix applied:** the helper is renamed `Int16ToStr` — the trap was a name that implies
  width-independence while taking a 16-bit parameter. (It is **not** correct to say it
  "shadowed the RTL's `IntToStr`": a probe with only `uses Dos` fails to compile with
  "Identifier not found", so **no** RTL `IntToStr` is in scope on this target without
  SysUtils — there was nothing to shadow, which is exactly why the wrong width was
  invisible.) The two genuinely unbounded counters — `AltSeen` and `KeyCount`, both
  `LongInt`, both `/P` telemetry — now go through `cmarkutil.IntToStrLocal(LongInt)`,
  which the map shows was **already linked**, so no new helper; the other ten sites keep
  the cheap 16-bit path, because `LongInt` arithmetic is emulated on the 8086 and they
  cannot overflow. Net cost **+16 B, DGROUP unchanged**. Verified on target: `Loaded
  5408B 130L`, About `v0.1.0 build 22`, and the telemetry counters climbing correctly
  (`a2 n=7`). Native gates re-run: conformance **652/652**, differential corpus
  **IDENTICAL** to golden.

* **T36 — `File|New` silently destroyed an unsaved document. FIXED 2026-12-02, verified on target.**
  `New` and `Open` now go through `GuardUnsaved`, the guard `Exit` already had. The rule that survives:
  **every path that replaces the document asks first** — and an untitled document cannot be saved inline
  (the browser is main-loop driven), so there `Yes` opens Save As and **abandons** the New/Open rather than
  discarding; a Cancel, or a `Yes` whose save failed, aborts.
  **Checked and CLEARED, do not file:** the browser's own mode-1 `LoadFile` return path was flagged as
  skipping `GuardUnsaved`. It cannot be reached unguarded — `BeginBrowser(1)` has **exactly one** caller,
  the guarded `File|Open` item (grep `BeginBrowser(`). The guard belongs on the opener, not the return path.
* **T37–T42 — six more from the same hand-test, all FIXED 2026-12-02 and container-verified** (results in
  the batch paragraph above, mechanisms in the commit): a **no-op** Backspace/Del set `Modified`, so an
  untouched file asked to be saved (**T37**) · the browser drew its entries **on** the box borders, neither
  list could scroll, and long names overflowed their frames (**T38**) · the Drives box was hardcoded
  `A:`–`D:` and **invented drives the machine does not have** (**T39**) · the `Yes/No/Cancel` buttons took no
  focus, ignored Tab and ignored Esc — the Esc test read scan code `$01`, but Esc is never an extended key
  (**T40**) · walking the menu bar ghosted every menu passed, and a dialog opened from a menu appeared over
  the still-painted popdown (**T41**) · closing a dialog left its box on screen (**T42**).
  **The family lesson, third occurrence after T34:** anything painted outside the dirty/overlay model — menu
  popdowns and dialogs — has to dirty what it covered on **both** open and close.
* **T43 — `File|Exit` → `Yes` on an *untitled* modified document saved through the browser but never
  exited. FIXED 2026-12-02, verified on target.** `HandleEsc`'s `CurFile = ''` branch now sets `PendingExit`
  before opening the browser, and the main loop quits when the save lands. Same family as T36 — it is
  `Exit`'s own path, which `GuardUnsaved` was never meant to reach.

### T21 — full-feature pre-deploy checklist (REDEFINED 2026-12-02; blocked only on VM control)
The old wording ("the user's two physical machines", "64 MB DOS 6.22 box whose reported hang has never been
reproduced") was **fabricated**: there are no physical machines, the claim and the phantom hang are deleted,
and that hang is not a bug — do not re-open it. The four cycle-accurate 86Box VMs (MDA/CGA/EGA/VGA;
DOS 3.30 ×2, DOS 6.22 ×2) are the accepted stand-in for hardware.
**The checklist, per VM:** open from a cold prompt on each drive letter · plain Save and Save As, each
byte-compared against the native reference · HTML export byte-compared · mode set and restore · the menu
contract (bare Alt, arrows, `Alt+F`/`Alt+H`, F10) · Shift+Tab walk · clean exit restoring a normal prompt.
**T32 (Ctrl-C reserved for Copy) still sits inside it.** T30 and T31 were fixed and container-verified
2026-12-02, so a VM pass now only has to **re-confirm** them on a real BIOS, not establish them.

### Parked — ready, no work without an order
* **MARKIT-vs-`EDIT.COM` snappiness** — still not measured. `EDIT.COM` **has** now been run, in the
  `dos622-test` container (MS-DOS 6.22), and typed keys reach it reliably there; the old "nobody has run
  EDIT.COM / typed characters never arrive" note was wrong. A keystroke-rate comparison still needs a VM.

### Deferred — needs a fresh decision before any work
* **T33 — clipboard: LANDED 2026-12-02 (Phase 4), two deliberate exclusions left as its remainder.**
  Built and container-verified: in-memory `ClipText`, **Ctrl+C / Ctrl-X / Ctrl-V**, the aliases `Ins` =
  Copy / `Shift+Ins` = Paste / `Shift+Del` = Cut, Cut/Copy/Paste live in the `Edit` menu and gate on
  `MenuIsEnabled`, and a selection-size readout on the status line. **What was consciously NOT built, and
  is all that remains: (a) `CLIPBOARD.TXT` disk interop — needs a decision about where to write it; (b)
  mouse-drag selection — needs a mouse driver, of which there is still none at all.** Also unbuilt by
  choice: **line-mode copy** (Ctrl+Ins copying the current line, as EDIT.COM / FreeDOS EDIT do) —
  character-wise copy with no selection refuses with `Nothing selected`. And `Ctrl+Ins` itself is unbound
  for the measured reason in the Phase 4 record above.
* **T22 remaining options** — the Options menu itself **shipped** 2026-12-02 with `Tabs` as its first
  setting. What is left of T22: colour schemes, WYSIWYG view, find/replace (**undo/redo landed
  2026-12-02**, Phase 3a).
  **The per-step RAM/perf measurement that gated undo is DONE (Phase 0, 2026-12-02).** With a document
  loaded MARKIT's own heap has `MemAvail` 415,448 / `MaxAvail` 410,124 (SAMPLE.MD) and 378,192 /
  345,812 (a 32 KB document); a single `GetMem` of 8/16/24/32/48 KB each succeeds and 12 × 16 KB can be
  held at once, so the heap is **not** one 64 KB segment and a byte-arena undo tape in the 8–32 KB range
  has roughly an order of magnitude of margin. Perf baseline and every caveat: `tools/vmprobes/memprobe.pas`
  header + `p0journal.patch`. `Save options` (persisting settings to disk) waits on the `.ini`.
* **Scrollbars on/off option** (user, 2026-12-02 — stated intent, not yet ordered as work). EDIT shows the
  right-hand vertical border **only when the scrollbars are switched off**; with them on, the text runs into
  the scrollbar column and there is no right border at all. Our frame now matches EDIT's scrollbar-ON case,
  so this option is the missing other half: turning scrollbars off has to bring the right vertical back at
  `FRAME_RCOL` and give the text area its own right edge. Both cases need a target check — the frame
  geometry was measured off EDIT with scrollbars on, and the scrollbar-off screenshot has not been
  cell-measured.
* **T20 export progress** — one pass over a document that already fits conventional RAM, no measured slow
  phase: a progress bar is not justified.
* **T16 unmeasured engine ideas** — fixed buffers for the remaining per-char appends, table-driving
  `HtmlBlockType`, collapsing repeated set expressions, dynamic→fixed/linked arrays (~1.7 KB, but it changes
  RAM behaviour, so it is its own decision).
* **Document ceiling** — `MaxDocBytes` is 32,767 bytes on the 16-bit build (`TODO(buffer-pooling)`,
  `dos/markit.pas`); deferred as unlikely to block an alpha/beta and may fall out of feature work. The real
  ceiling is the engine's **per-line arrays**, not the front-end's storage.

### DECLINED or CLOSED — do not re-open
**T17** hand-rolled command line (quoting changes; PSP format needs a primary source) · **T15** `dcne`
(landed) · **T18** closed size-audit items, `-G*` (fails on i8086), UPX (RAM unchanged, unverified for 16-bit
MZ) · **T24** · **T5** `bothfull` (invalid on target) · **T6** `-O2 -Os` hardware debt (retired) · **T25**
(fixed by Batch 7a) · **Batch 6a** block I/O · **Batch 7b** aliases · shrinking the **2,125-entity** table
(CommonMark §2.5 defines the set by reference to HTML5 entities and the suite exercises 17 of the 2,125
names, so a subset stays 652/652 green while failing conformance; user order: it stays) · **Batch 6b** flat
line storage — **rejected on target: a 63× keystroke regression** (11.0 → 691.7 ms); a mid-document edit is
O(document bytes) and undo/redo gets no cheaper (inverse edit O(line) with `Lines[]`, O(document) flat).
`core/linestore.pas` is dormant, tested, unused, on branch `bionic/linestore-switch` — do not land as-is.

### Housekeeping (T23) — **CLOSED 2026-12-02**
The harness and size-rig scripts are copied out of the container to **`tools/container/`** (21 files,
md5-verified against the container; the only copy of the boot/stack/key-injection/readback tooling was
inside it). The other two items — binding `dosbox-test`'s port 8386 to `127.0.0.1`, and an in-repo Dockerfile
baseline — were **dropped by user order, do not re-open**: nothing depends on either, and the port fix could
only be done by recreating the container that holds the compiler, DOSBox and every harness script, which is
not what housekeeping is for. Facts recorded so they stay settled: 8386 **is** published on `0.0.0.0`
(reachable only while DOSBox is up; VNC 5900 is not published), and the container is an ad-hoc COW checkpoint
with no rebuild path — `container commit` fails on it (`could not read block`), and there is no container
builder on this host.

## Fault families: do not re-litigate (all measured, all negative)

**T1 (export death) was an FPC 3.2.x i8086 codegen/RTL regression:** automatic managed-type bookkeeping on
heap records. `New` + a grow-in-record `array of string` + `Dispose` is clean on FPC 3.0.4, dies on 3.2.2;
`GetMem` + `FillChar 0` + hand-finalise is clean on both (heap manager rewritten in 3.2.0, same window).
Fixed by **removing the mechanism** (pooling), never by dodging one instance. **Upstream report open.**
**⛔ SURVIVING IS NOT SAFE here:** the outcome was decided by build/heap **layout**, not data shape — the
same logical shape died in one build and passed every pass in another, and the fields × records-alive matrix
was **non-monotonic in both axes**. Record-reshaping re-rolls the dice; only the **link map** distinguishes
"removed the mechanism" from "re-rolled the layout".
**⛔ DO NOT RE-TEST:** memory supply at any scale · stack overflow (`-Ct` raised no RTE 202 at any size) ·
guard allocators and **any** custom memory manager (`GetMemoryManager` hangs, `SetMemoryManager` kills the
program — a user-installed manager is impossible here) · `Copy`/concatenation and string temporaries · raw
`GetMem`/`FreeMem` churn · class-instance managed fields · `try..except` frames · pointer arrays ·
`NewBlock`/`FreeBlock` or any record reshaping as a fix · pre-sized or grown arrays as a fix · upgrading
inside FPC 3.2.x (3.2.0 dies exactly like 3.2.2) · every `-O*` codegen differential ·
`ParamStr`/global-AnsiString · range checking at any scope · file logging inside `ExportHtml` (it does **not**
crash).
**Facts that keep saving time:** the i8086 long-string header is **4 bytes** (refcount Int16 at `data-4`,
length Int16 at `data-2`), **not the 12 of 32-bit targets** · a header word reading as ASCII is document
text, not corruption, so test inputs must be **distinct per line** or a bad pointer names nothing.
**16-bit signed `Integer` against a constant above 32,767** is a recurring family — three found (the
punctuation range table, `WaitTick`'s anti-hang bound, the T5 case-fold literals), all invisible natively
where `Integer` is 32-bit. The i8086 log names every instance free: **keep `Comparison might be always false
due to range of constant and expression` at ZERO, never suppress a warning** — the log is an instrument, not
noise. Current build: comparison 0, comment-level 0, total warnings 3, all the deliberate
`NEW`/`DISPOSE`-for-objects hints (hand-managed `New`/`Dispose` keeps managed bookkeeping off the document
path, which is what fixed T1).
**⚠ THE GATE ONLY CATCHES LITERAL ARGUMENTS — a fourth instance hid in a parameter type.**
`dos/markit.pas` declared its own `IntToStr(n: Integer)`; on i8086 `Integer` is 16-bit signed, so every call
truncated at the call boundary. Nothing in the RTL contradicted it: `IntToStr` lives in **SysUtils**, used
nowhere in this repo (a probe with only `uses Dos` fails with "Identifier not found"), so there was **no
overload to shadow** and no name clash to hint at the width — the wrong width was simply invisible.
Measured on target, `tools/vmprobes/itest.pas`: 415,448 → `22232`, 65,536 → `0`, 40,000 → `-25536`, and
32,768 → a **lone `-`** (the negate overflows so no digits are emitted). A literal `IntToStr(32768)` *does*
warn; a variable does not, which is how it cost two boots of wrong conclusions. `cmarkutil.pas` already
sidesteps it with `IntToStrLocal(LongInt)` — hence the engine never showed the symptom. **Fixed as T35** by
renaming the helper `Int16ToStr` and routing only the sites that can exceed 32,767 to `IntToStrLocal`;
blanket-widening the parameter was rejected — `LongInt` arithmetic is emulated on the 8086.
**An out-of-memory RAISE CANNOT BE DELIVERED on an exhausted heap:** raising allocates the exception object
and message, that fails too, and the process ends running no `except`, `finally` or cleanup of ours (proved
in-guest, two nested handler nets on the export path). Never rely on catching OOM — the design must not need
cleanup after it (why `ExportHtml` parses **before** creating the output file); the cure is a lower peak.
**A cliff at a count near 2ⁿ is an allocation-shape signature, not a data signature:** T28 appeared between
2,049 and 2,050 *lines* in documents whose byte size was irrelevant — what a geometric ×2 grower asking for
one contiguous 24,576-byte block looks like. Suspect the growable arrays before the parser.
**Route B2 (a different compiler) is CLOSED:** FPC 3.0.4 is clean on the fatal construct but the app will not
link on it (`SYSTEM_TEXT` over 64k by 1,182 B, `DGROUP` over by 11,476 B, probes +26 % size). Nothing newer
than 3.2.2 exists for i8086 and the 3.3.1 trunk snapshot is **rejected by the user** as too unstable — do not
re-propose it.
**Toolchain (measured on the download server):** `ppcross8086 -iV` is **3.2.2 [2021-05-17]**, as is
Homebrew's native `fpc` — the **newest published i8086 cross-compiler**: `dist/` stops at 3.2.2 and neither
`beta/3.2.4-rc1` nor `beta/3.2.4-rc2` has a `cross.i8086-msdos` package, so **3.2.4 has no i8086 build** and
"upgrade the DOS compiler" is unavailable. Cross-packages exist for **3.0.4**, **3.2.0**, **3.2.2** only.
**3.0.4 cannot build this app:** its i8086 port predates FPC's internal assembler/linker and needs **`nasm`**
(Debian `nasm_2.16.01` deb works) plus Watcom **`wlib`**, and no current Open Watcom Linux URL resolves —
every 3.0.4 build dies with `Error: Util wlib not found`. Its published x86_64 cross-package is **corrupt
upstream** (xz decode fails at `units/msdos/8086-large`); units are host-independent, so `ppcross8086` from
the intact archive plus `8086-large` units from the **i386** package extracts cleanly. **The container has
DNS but no outbound HTTPS** (`curl` → `000`), so `apt` cannot be used: download on the Mac, push in with
`container exec -i … bash -c "cat > /abs/path"`.

## Harnesses & validation
- **Container work** (compile, size, link maps, conformance, corpus, guest logic, disk images) →
  **[docs/harness-dosbox.md](docs/harness-dosbox.md)**. **VM work** (performance, real adapters, BIOS
  keyboard, pre-deploy validation) → **[docs/harness-86box.md](docs/harness-86box.md)**. Read the doc before
  the job; **the HARD CONSTRAINTS above always outrank it.**
- **Default to the container** for logic; a real VM for machine questions (timing, adapter rendering, BIOS
  input, real memory map) and for validation immediately before a deploy. **Neither** when possible: a native
  Mac `fpc -Cr -Co -Ci` build is the fastest engine check. VM cost: ~30 s to a prompt, ~14 s to launch from
  floppy, and it holds the user's keyboard for the whole burst.
- **Modifier keys CAN be injected in the container — the old "cannot" claim was wrong.** It reasoned from
  `/input/key` being 404, but `/input/sequence` takes raw press/release events for **106 `KBD_` names**
  including `KBD_leftshift/leftctrl/leftalt`, and `/root/doskey.py` has composed `shift+tab`/`ctrl+c`/`alt+x`
  since Nov 27 and nobody used it. **Measured 2026-12-02** in `dosbox-test` (DOS 3.30) with
  `tools/vmprobes/keydump.pas`, 21 sent / 20 logged (95%), all `[MEAS]`:
  `Shift+Tab` = AL `$00`, scan `$0F`, `f17 $02` · Shift+Up/Dn/Lf/Rt/Home/End = AL `$00`, scan
  `48/50/4B/4D/47/4F`, `f17 $02` · Ctrl+Z/Y/X/C/V = `$1A/$19/$18/$03/$16`, scan `2C/15/2D/2E/2F`, `f17 $04`
  · Alt+letter = AL `$00` + letter scan, `f17 $08` (**7/7**; bare Alt moves MARKIT's `AltSeen`, and
  `Alt+F`/`Alt+O` were seen opening their menus on screen). **The documented "alt+letter reliably wedges
  into 409" did not reproduce**: 13 Alt sends, every one HTTP 200, MARKIT alive throughout (`n=` kept
  counting). ⇒ **Selection keys, the five clipboard/undo bindings and the whole menu contract are
  container-testable.** VM-only now: re-confirm these encodings on the real BIOS, plus performance.
- **⚠ Sample `0040:17` at the right moment.** `Ctrl+Ins` read `$84` *before* `Intr()` and `$02` *after*;
  `NextKey` samples **after**, so for an extended key carrying a modifier the AFTER sample can lose it.
  Harmless for Ctrl+letter (AL carries it) and Shift+arrows (`$02` in all six). **Measured consequence,
  2026-12-02: `Shift+Del` works as Cut and `Shift+Ins` works as Paste, but `Ctrl+Ins` reaches nothing at
  all and is left unbound** (see the Phase 4 record) — the flag byte is fine for Shift and useless for
  Ctrl+Ins. Never bind a new key on a post-`Intr()` Ctrl sample without measuring it.
- **Fallback if injection ever does wedge: stuff the keyboard from inside the guest.** Poke `0040:17` for the
  modifier state and write `(AL,scan)` pairs into the BIOS ring at `0040:1E`, bumping the tail at `0040:1C`
  — INT 16h then returns exactly the chosen record, with no HTTP, no drops, no wedge.
- **Never call something a hang without a control build in the same boot**, and never believe a 0-byte
  guest-written file: DOSBox flushes guest writes only on a graceful exit (**SIGTERM, never SIGKILL first**).
- **Never "fix" display attributes to look right in DOSBox** — it does not reproduce adapter rendering and
  doing that has broken real hardware. Display ground truth = a real 86Box VM.
- **⚠ Our mono target renders `$07` and `$70` at DIFFERENT luminances — measure the pixels, do not read the
  IBM table.** Pixel-measured from a user capture of the mono VM (2026-12-02): a space at `$70` (menu bar,
  status bar, open-menu field) is `rgb(13,193,46)`; a glyph **or a solid `█`** at `$07` (body text, both
  scrollbars) is `rgb(3,148,22)` — **body text is 23% dimmer than the UI field**. Both samples are
  100%-coverage cells, so coverage/anti-aliasing cannot explain the gap. IBM's table and our
  `pc-video-adapters` skill both say normal foreground = 2/3 and reverse background = 2/3, i.e. **equal**,
  so the table does not predict our accepted target — two wrong conclusions were reached from it in one
  session. **Levels beyond `$07`/`$70` in 86Box mono are UNMEASURED** → `ATTRSWATCH` under Batch 9 parked.
- **Never build a floppy image with `mkfs.fat` defaults** — real DOS 3.3 reports "Error in EXE file" while
  every host-side check passes. Blessed geometry and verification standard: dosbox doc.
- **Build recipe** (DOS + native conformance, all flags): dosbox doc, "Building". Non-negotiables:
  **`-WmLarge` LOCKED**, `-CX -XX` smartlink, stack from `{$M $2000,$0}` in the source (no `-Cs`), **fresh
  directory per variant**, **re-stage before every compile**, `sb.sh` takes its optimisation flags as
  arguments, and the i8086 log stays warning-clean by the gate under *Fault families*.

### Validation bar for ANY change to the engine or the export path
1. native conformance **652/652** with `-Cr -Co -Ci`; 2. the **187-case corpus** byte-identical to the
golden; 3. an **on-target** export byte-identical to the native reference; 4. for capacity work, the
**line-count ladder** (T28) at 2,048 / 2,049 / 2,050 / 30 KB / the 2,125-entity document; 5. for any change
to `core/undotape.pas` or to the edit primitives that record patches, **`tests/undo_test.pas` 109/109** with
`-Cr -Co -Ci` — and it must stay a *differential* suite: a tape test that only asks the tape about itself
proves nothing (that is how the arena bug passed a first reading).
**Surviving is NOT passing** — gates 1 and 2 can both be green while a target-only bug ships. **652/652
proves spec conformance, not identical behaviour**: extend the differential corpus *before* refactoring,
never after. Before believing any target corruption, **re-extract under a fresh filename and re-run** —
stale-cluster readbacks have manufactured whole sessions. A deploy needs the user's explicit word.

## Symbolising a DOS crash address (PROVEN — use this instead of guessing)
1. Rebuild the **exact** crashing binary with **`-Xm`**; verify the output size matches byte-for-byte (that
   proves the map belongs to that binary).
2. Parse the map's symbol table (`SEG:OFF name` lines after the section table). Map segments are link-time;
   the loader relocates by **whole paragraphs**, so **the offset inside a segment is preserved** and only the
   segment number shifts by a constant.
3. The trace gives two segments; find the map-segment pair whose difference matches — that fixes the delta
   and identifies both unambiguously.
4. Worked example (`Runtime error 217 at $2820:2AEF`): the only pair with the right delta was
   `18B1`/`1120` → `SYSTEM_$$_DOUNHANDLEDEXCEPTION` (+0x85) ← `fpc_reraise` (+0x20) ← `_main` (+0x5E2), i.e.
   an exception escaping `main`. **217 = unhandled exception; `try..finally` does NOT catch.**

## Size/RAM measurement method (PROVEN — use this instead of guessing)

**DGROUP has a hard 64 KB ceiling and this app lives close to it.** Failure is a link error,
`Data segment "DGROUP" too large (exceeds 64k by N bytes)`. RODATA/DATA/BSS growth can break the link even
when the `.EXE` would still fit, so **check headroom after any change that adds static data.** DGROUP =
`_NULL`+`_AFTERNULL`+`DATA`+`RODATA`+`BSS`, read from the `-Xm` map's `Segments list`. The entity blob is the
only large shrinkable DGROUP consumer we own.

**Measured i8086 / LARGE-model constants** (probe + map; docs give 32/64-bit values): `SizeInt` = **2** ·
**`Length()` returns `SizeInt` for strings AND for dynamic arrays**, so on this port a string length or an
array length **cannot exceed 32,767 by construction** — re-measured both ways (`tools/vmprobes/szprobe.pas`)
·
`Pointer`/`PtrInt` = **4** (far) · AnsiString header `TAnsiRec` = **8**, not 12 (the FPC wiki's "3
pointerfuls / 24 B" is a 32/64-bit statement). The linked heap manager is the **tiny heap** (map has
`REGISTERTINYHEAPBLOCK`, no `GrowHeap`), so a string of length L costs **`align(L + 13, 8)`** per allocation.
**"Tiny" is not a 64 KB cap** — measured 12 × 16 KB (196,608 B) held at once with a document loaded, and
single blocks to 49,152 B obtainable. Do not size a buffer off the manager's name.

**Binary composition:** compile with `-Xm` (~40 s, no guest), aggregate the map by unit/segment. CODE lists
size/owner on the *following* line, RODATA/DATA/BSS on the *same* line; symbol size = next symbol's address
− its own within a segment. The reference graph is in the **`Removing unreferenced sections`** block
(`Keeping … N references` / `References …`), *not* in `Archive member included because of file`. Symbol case
is mixed — compare case-insensitively. Structurally: engine ~43% of code, FPC RTL ~28% (long strings + heap +
exception tables, not features); most of the data segment is the engine's constant tables — the price of
652/652 (−42 KB available if dropped; declined).

**Rules:**
* **Fresh directory per build:** stale `.ppu`/`.o` makes FPC silently link units built with different
  options. Proof of a real rebuild: `Compiling …/cmark.pas` and ~8,048 lines compiled in the log.
* **Report NET, not gross** — de-classing looked like −4,756 B gross, was **−267 B net** (constructors
  reappear under mangled names).
* **An unreachable duplicate is already free** — smartlinking drops it (`TParser.FindRef` never appears in
  the map). Test before estimating any "duplicated code" saving.
* `-Xm` takes **no filename** (writes `<output>.map`); `-vmm` is not a valid option here.
* **⚠ Tick-based timings are machine-relative** — the bench counts the emulated timer: immune to host
  slowdown, comparable only within one machine. **Never divide one machine's figure by an *assumed* figure
  for another to conclude "N× slower".**
* Type sizes: measure with a probe + map, never from documentation.
* Host BSD `awk`: no `strtonum`, and `/* … */` comments in a script file are a syntax error — use `#`.
* `container exec … bash -lc '…'` still expands `$M`, `$1` inside single quotes — quote or escape Pascal
  directives like `{$M}`.
* Entity blob format: `&semi;` contains `0x3B`, so `;` can never be a name/value separator.
* try/except size is the **`except` clause**, not the `try` block (all five sites measured −336 B).
* **A control that changes two things measures nothing.** Emptying a typed-const initializer also deletes its
  static literal, and a smaller load block raises `MemAvail` by exactly that much — which is what a published
  "+18.6 KB startup copy" actually measured. Change one thing; check the arithmetic against the map. A
  typed-const `string` is already an AnsiString in RODATA (blob = `Length(S) + 9`), so a 4-byte symbol
  pointing at a RODATA blob is **zero copy**, not evidence of a startup copy.
* **Price both columns** — app size *and* DGROUP (`RODATA` is in DGROUP) — and before accepting a trade,
  check the encoding width: page-biased `Word`s took 648 B off the binary **and** 664 B off DGROUP where a
  `LongInt` table had been priced as unavoidable. Let the generator prove the bound and refuse to write if it
  breaks. Don't bit-pack a hot path: the 8086 has **no barrel shifter**, so unpacking is a loop.
* **Gate a helper's removal on the map, not a source grep** (`fpc_ansistr_concat_multi` count in
  `MARKIT.map` = 0): one intermediate that is still multi-operand keeps the call alive.
* **Measure edit latency on a mid-document insert**, not at the end: the refactor that was faster at
  end-of-document was **63× slower** mid-document.

**Sources:** [Size Matters](https://wiki.freepascal.org/Size_Matters) ·
[FPC §$M and string memory](https://www.freepascal.org/daily/doc/prog/progsu104.html) ·
[TSystemCodePage = Word](https://www.freepascal.org/docs-html/rtl/system/tsystemcodepage.html) ·
[FPC `fixes_3_2` rtl/inc](https://gitlab.com/freepascal.org/fpc/source/-/tree/fixes_3_2/rtl/inc) ·
[TDE 5.1v (PD) on the FreeDOS mirror](https://ibiblio.org/pub/micro/pc-stuff/freedos/files/edit/tde/5.1v/)
— PD ⇒ no clean-room restriction, unlike GPL FreeDOS EDIT / Blocek.

## Deploy workflow (PROVEN) — ONLY on the user's explicit word
1. Increment `APP_BUILD` in the app source. 2. Rebuild with the container recipe
(`docs/harness-dosbox.md`).
3. Graceful-shutdown DOSBox so the image flushes: `POST /api/v1/control/shutdown`, wait for exit.
4. `mcopy -ov -i /dos/markit35.DSK /root/tui/markit-large.exe ::/MARKIT.EXE`; verify with `mdir -i`.
5. Restart the stack, mount C: + A:, `boot -l c`, **run the app and confirm About shows the new build**.
6. Sync back: `container exec dosbox-test base64 /dos/markit35.DSK > /tmp/img.b64`, then
   `base64 -D -i /tmp/img.b64 -o <workingdir>/markit35.DSK`; verify md5. (**`cat` returns 0 bytes for
   binary — use `base64`.**)

## Comment standard (house law)

[docs/comment-practices.md](docs/comment-practices.md) is the bible for every comment in this repo: one
sentence or a fragment, **at most two lines**, never duplicating the code, explain apparently-redundant code
so nobody "simplifies" it away, link copied code and external references, measurable `TODO(scope):` markers,
decorative dividers always cut.
**Kept multi-line on purpose:** binary-format and grammar specs — generated `.inc` headers, the HTML tag
grammar, the line-store layout — and each test harness's header (WHY, invariants, build/run recipe). Those
are specs and test-design notes, not prose.
**Tracker IDs live in commit messages, not comments:** `git log --grep=T28` is the issue tracker. Fixed bugs
are git history; a comment states the rule the code still has to obey, not how it got there.
**Counting basis:** full-line `{ }` comment lines only; a trailing comment belongs to its code line and is
not counted (the bible's own measure).

## Permissions Log
- 2026-11-25: **User** installed **Apple `container` 1.7.1** (signed `.pkg`, admin password) and **FPC
  3.2.2 arm64 native** via Homebrew for the native conformance test on the Mac. Permitted.
  Container-internal packages (Xvfb, xz-utils, python3, curl, **mtools**, the **FPC x86_64→i8086-msdos
  cross-compiler** at `/root/fpc-dos/`) live inside the disposable VM — not on the Mac.
- 2026-11-29: **User** granted use of 86Box agent VMs (**the set changes; old names are stale — ask**). Only
  agent-designated VMs are ours; the 86Box app and the user's own VMs are off-limits. **Never modify VM
  configuration** — absolute, no exceptions.
- 2026-11-30: **User** orders — MS-DOS/retro reference material is not in this file and must not be
  reconstructed from memory · every specific 86Box VM identity, guest disk and drive mapping is deleted from
  this file (**ask which VMs are available**; configs and disks stay untouched) · keep exactly one to-do list
  (the master one), trim stale archaeology, keeping knowledge won · **local Git repository** approved in the
  working dir (branch `main`, no remote, nothing pushed), inside Dropbox.
- 2026-12-01: **User** orders — `dosbox-test` is the working container; test writes go to its own C:
  (`322-raw.img`); `markit35.DSK` is never mounted for tests · commit each checked-off item as it lands ·
  installed four retrocomputing skills (`msdos-programming`, `realmode-pc`, `pc-video-adapters`, `fpc-dos`)
  under `~/.lmstudio/skills/` and directed their use for codebase review.
- 2026-12-02: **User** orders — verify suspect skill claims against external sources and delete bad
  information at source; updated builds may be written to the test floppies (`mktest*.DSK`) in the container
  and synced back. **`markit35.DSK` has never been written by the agent**; no deploy and no `APP_BUILD`
  increment without the explicit word. **Four skills reinstalled via `skill.install`** (`fpc-dos`,
  `msdos-programming`, `msdos-command-line`, `realmode-pc`), staged in the session scratchpad; nothing under
  `~/.lmstudio/` written with file tools or shell. Every added fact is cited; two existing skill claims were
  wrong and are corrected at source (typed-const `string` is zero-copy, not startup-copied; `0040:001A` is
  the keyboard ring HEAD, not the tail). No correction needed a source-code change.
