# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ FIRST after every compaction.** Single source of truth; the working-dir copy is canonical (pushed
> to the private GitHub remote `markit`; no scratchpad copies — they desync). Update only when the user
> says so.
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
- **No archaeology.** Fixed bugs, shipped features, per-change byte deltas, and "this used to be broken / this
  claim used to be wrong" notes are **not** in this file — `git log` is the issue tracker and the code comments
  hold the rule the code still has to obey. What stays is what is **not yet done**, plus measured facts and
  negative results that would otherwise cost a re-investigation.

## Project
- **"Time to Mark It!"** (availability checked 2026-11-24) — minimalist-but-modern Markdown editors for
  *actual retro hardware*. One shared portable FPC engine, thin per-platform adapters; prefer battle-tested
  code, hand-roll only where nothing fits, document why.
- **Min specs — DOS:** MS-DOS/PC-DOS/FreeDOS 3.3+, 8088, 640 KB, 80×25 text (80×50 / 16-colour are runtime
  enhancements), app ≤ **512 KB**, one 1.44 MB floppy. **Windows:** Win95 OSR2.5+, 386, 8 MB, 800×600;
  stretch: 98/2000/XP and modern 64-bit, Win3.x (DOS is that class's fallback), classic Mac OS, PPC Mac OS X.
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
  exit; `/M` `/C` force either path. **Default theme: `Dark` on mono, `Blue` on colour.** Alternates are
  named **themes** under `Options > Display`, not a per-role colour picker (both user, 2026-12-03). Options
  holds `Tabs` and `Display`.
- **Interrupt hooking: exactly ONE — the INT 1Bh break guard** (`CtrlBreakHook`): `SetVideoMode(OrigMode)`,
  then chain by restoring the saved vector with `SetIntVec` and re-issuing `Intr()` — a real `INT`, never a
  hand-rolled far call. Nothing else is hooked: INT 24h goes to DOS, so `Abort, Retry, Fail?` works (3.3 has
  no "disk full" code to catch — hence the export pre-flight). A past **INT 9** hook wedged input entirely: a
  bad chain reads as "renders fine, ignores all input". **New hooks need explicit approval.** **INT 23h needs
  no hook and no flag poking** — the break-check flag defaults off and INT 23h fires only when `03h` is read
  *by a DOS character-I/O function*, and we read via INT 16h. **⇒ Ctrl-C is safe to bind to Copy**: measured
  on DOS 3.30 and re-confirmed on both real BIOSes, with break-check as-found and **forced ON**. Ctrl-Break
  stays the abort (the one hook) and is unmeasurable here — this host has no Pause key.
- **Menu contract (EDIT-style):** bare **Alt arms the menu bar**; ←/→ move; ↓ or Enter opens; Esc backs out;
  Alt disarms; `Alt+F`/`Alt+O`/`Alt+H` open File / Options / Help; `Alt+<hotkey>` executes; `F10` fallback.
  **A menu letter beats an item hotkey** (FreeDOS Edit's rule), so `Alt+O` opens Options and File|Open is
  `Alt+F` then `O`. A flyout item is a **setting, not a command**: Enter opens the flyout and leaves the menu
  open, Esc/Left back out with nothing committed, and the flyout highlight is the **cursor**, not the committed
  value. **`Right` NEVER opens a flyout** — a flyout swallows `Right` by design, so opening one on `Right`
  would dead-end the bar and make later menus unreachable by arrowing. `Right` always moves menus; only
  `Enter` opens. **Export HTML carries no `Alt+` shortcut** — `Alt+E` is Edit's.
- **Menu dividers are table data, not a parallel list:** a divider is the row whose `MenuTxt` entry is the
  **empty string**, and `MenuIsDivider` is the only predicate. Such a row takes a line and counts toward
  `Count` but is never selectable, never fires, and carries no hotkey, chord or description (the blank status
  row is tested *before* the enabled test, or a divider would read "Not available yet"). **Invariant: no menu
  may START with a divider** — every open path initialises `MenuItem` to 0 without skipping. Current rules:
  File has one **above and below** `Export HTML…`, Edit has one between the undo group and the clipboard
  group. **⚠ Three functions key off ITEM INDEX, so reordering a menu edits all three**: `MenuHasFlyout`,
  `MenuIsEnabled`, `ExecuteMenuItem`. Options is `Display` 0, `Tabs` 1 (user moved Display above Tabs).
- **Dialog focus contract:** `Yes`/`No`/`Cancel` buttons take focus and Tab/Shift+Tab/←/→ walk them; **Esc
  cancels**. The focused button is drawn `AT_TEXT` (`$07`) on the `AT_INV` (`$70`) field, so the active button
  is the dark rectangle. Shift+Tab arrives as an **extended** key (`AL=$00`, scan `$0F`), never as `#9`, so it
  must be matched on the scan code in the extended branch and **not** gated on the shift flag.
- **Document-replacement contract:** every path that replaces or discards the document asks first (`New`,
  `Open`, `Exit`). An untitled document cannot be saved inline — the browser is main-loop driven — so there
  `Yes` opens Save As and **abandons** the New/Open rather than discarding; a Cancel, or a `Yes` whose save
  failed, aborts. `Exit`'s own untitled path sets `PendingExit` before opening the browser and quits once the
  save lands.
- **Overlay contract:** anything painted outside the dirty/overlay model — menu popdowns and dialogs — must
  dirty what it covered on **both** open and close, and must dirty the **union** of the painted and the new
  area; guarding on the new area alone leaves the old paint behind. Viewport rows past the last line need a
  `FillRect` blank of their own, because the dirty array is sized to the line count and cannot reach them.
- **Overwrite contract:** saving onto a name that already belongs to **another** file
  asks `Overwrite <NAME>?` with **Yes/No/Cancel, default No** — the answer that loses data is never the one
  Enter takes. `No`/`Cancel` leave the existing file byte-intact and the document still dirty. **Saving over
  the document's own name is exempt** (case-insensitive, as DOS resolves names), so plain Save and Save As to
  the same name never nag. A directory is not an overwrite target.
  **Export HTML is not exempt:** export writes HTML, so landing on the document's own `.md` name would
  destroy the source rather than update it — `ConfirmOverwrite` takes `OwnNameOk` and export passes `False`.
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
- **License: MIT;** bundled components keep their own licences (ESDB MIT-like, attribution). The DOS TUI is
  **clean-room** — FreeDOS EDIT (GPL-2.0) is reference only. **TDE 5.1v is Public Domain** and a legitimate
  reference: the *Thomson-Davis Editor* (Frank Davis / Jason Hood, 2007; C, line-based) — *not* Borland's Text
  Development Environment. Its line-based `UNDO` record and `MAX_UNDOS 200` corroborate a patch-tape design,
  which transfers to our `Lines[]` model. Do **not** copy its malloc'd doubly-linked node list — that is the
  T1 fault shape, at two far pointers plus ~13 B of allocator overhead per node. Turbo Vision's buffer-gap
  `TEditor` is the unusable one: one undo level, and the clipboard is a whole editor object.

## 🧭 Current state & MASTER TO-DO (2026-12-04)

**Deployed: build 26** to `markit35.DSK` (2026-12-04) — **191,146 B**, DGROUP **40,042 B** (25,494 B
headroom), stack `0x2000`, built with the harness recipe as written, `-Xm` included, so a link map exists for
that binary. Fresh blanked image (blessed geometry, label `MARKIT` and serial `0B2F-07BD` preserved),
every file md5-verified back out, run from A: in the container with About showing the new build. The
working tree is in sync with that floppy.
`APP_BUILD` moves only on the user's explicit word; a test-floppy refresh is not a deploy.

**Sizes do not add up linearly:** re-measure whole, never sum deltas. One item at a time, each approved
separately.

**Everything listed below is NOT done.**

### 0.9 feature bar — what the user has named for shipping 0.9 on GitHub
**Feasibility analysis, measured constraints and open questions for F1–F4, F6 and F7:
[docs/features-0.9.md](docs/features-0.9.md).**
That doc holds the reasoning; this list holds only what is not done. **Work them one at a time.**
**F1 is done (2026-12-04).** Remaining order: **F4 → F3 → F2** — F4 first because `Tools` must exist
before F2 can land, F3's scanner before F2 because spellcheck consumes it.
* **F2 Spellcheck** — `Tools` menu. **A size-60 word list is ≈ 1.2 MB and cannot be loaded in 640 KB**
  (SCOWL/ESDB cumulative: 35 ≈ 50,044 · 50 ≈ 101,362 · 60 ≈ 123,248 · 70 ≈ 166,430 words), so "load the
  dictionary" is off the table at the base tier and the lookup mechanism is **undecided**. **Research
  direction set by the user: examine how the classic DOS word processors did their spellcheck** before
  proposing one; discuss before building. Base and user dictionary stay **separate files** (they may live
  on different disks). WordPerfect-style interactive flow, not live squiggles.
* **F3 Syntax highlighting** — **text-mode DOS has no bold and no italic glyph**; the channels are
  intensity, reverse video, and **underline on a mono adapter only** (on colour, foreground RGB `001` is
  a colour, not an underline). **Crux: "dim the markers" works on colour and is impossible on mono-dark
  — `$08` is non-display, so on mono the content must be *brightened* instead.** `core/cmark.pas` has **no
  source positions**, so this needs a dedicated display-only inline scanner over visible lines only
  (~1.7 KB, no document-wide cache). Adds *roles* to the theme model; `RefreshTheme` stays the only
  attribute producer. EGA/VGA buy a redefinable palette and more rows, **never more simultaneous
  colours**.
* **F4 Paragraph + Format menus + chords** — formatting is a text transform on the existing
  undo tape. **Phase 1 (chrome) is BUILT and container-verified (2026-12-04):** the bar is now
  **File · Edit · Paragraph · Format · View · Tools · Options · Help** (8 menus, fits in 80 cols), all
  item tables in place, **MS-Edit in-label accelerator display** (the accelerator letter is a
  reverse-video character inside the label, replacing the old right-hand shortcut column — chords are
  keyboard-only and never printed, as in EDIT.COM), **Ctrl+S → Save**, and View/Tools are single
  disabled placeholder items (View: *Source Code View*, Tools: *Spell Check*). Every new Paragraph
  item is present but **dimmed ("Not available yet")** until Phase 3 enables it.
  **User decisions (2026-12-04):** Paragraph gets **no shortcuts at all** — no Ctrl chords and no Alt
  accelerators (the whole menu is `MenuHot` `#0`); Format chords are **Strong Ctrl+B · Emphasis Ctrl+I ·
  Hyperlink Ctrl+K**. Menu layouts are locked to
  the user's lists (Paragraph: H1-6, Incr/Decr Heading, Paragraph, ─, Quote, ─, Ordered/Unordered/Task
  List, List Indent [flyout], ─, Horizontal Line; Format: Strong, Emphasis, Strikethrough, Code, ─,
  Hyperlink, Insert Image, ─, Clear Format). **Ctrl+I collides with Tab** (both AL `$09` — Webster's DOS
  Guide App C: I's Ctrl column is `09`, Tab's ASCII is `09`) — disambiguate by scan code (Tab `$0F`,
  I `$17`, corroborated by the app's own `LetterFromScan`), which the app already reads.
  **Phase 2 (Format ops + chords) is BUILT and container-verified (2026-12-04):** all seven ops, one
  undo-tape patch each; an inline op unwraps a span already bracketed on both sides, otherwise wraps
  (the caret's word with no selection, an empty marker pair with no word), and the wrapped content is
  re-selected so a second press unwraps; Clear Format strips links to text, images to alt, and drops
  `*`/`~`/backtick only at a word boundary. **Phase 3 (Paragraph ops + List Indent flyout) is BUILT and
  container-verified (2026-12-04):** 18 ops, each ONE undo-tape patch; toggles (quote/lists/task) are
  decided for the WHOLE span (all marked → remove from all, else add to all), Heading N SETS (Word model,
  "Paragraph" is the removal op), Horizontal Line inserts/removes `---` at the caret (mid-line splits;
  a line that is exactly `---` is removed). The flyout machinery is generalised (Tabs + List Indent);
  `FlyoutRect` is the single source of the flyout box, shared by `DrawFlyout` and the mouse hit-test.
  **`{$HUGECODE on}` is required** (the i8086 linker caps ONE module's code at 64 KB even in LARGE; Phase 3
  crossed it) — EXE is 212,028 B; **container latency (`/P /B`, normalised by the CPU baseline) shows no
  measurable HUGECODE regression** (per-keystroke render sits at the ~0.1 ms container floor for both the
  new build and build 26; chrome path within noise) — the 8088-floor confirmation stays in the VM block.
  **Two bugs found and fixed in verification:** `ParaRange` included a trailing line the selection ended at
  its start (col 0) — now excluded; a right-edge parent (Options > Tabs, once the bar held 8 menus) pushed
  the flyout off-screen — it now flips left of the parent. `Ctrl+<letter>` chords are safe (AL carries the
  modifier); avoid backtick/punctuation chords. A popdown holds ~22 items (Paragraph is 18, fits).
  **Remaining: Phase 4** — a formal container verification pass before 0.9 (the bulk of the battery was
  already exercised during Phase 3 verification).
* **F5 VIM-style input mode** — requested by the user 2026-12-04, on top of the standard chords, not
  instead of them. Lives under a new **`Options > Keyboard`** menu, which is also **the likely occasion to
  build the `.ini` config system** (already a locked decision, still unbuilt: nothing is persisted today).
  No feasibility analysis yet — `docs/features-0.9.md` does not cover F5, so it needs its own pass before
  any work. Unresolved on first sight: a modes editor (insert/normal/visual) changes what every existing key
  does, so it collides with F4's chord table and with the menu hotkeys, and the `Tabs` flyout precedent is
  the only nested-menu machinery that exists.
* **F6 Line-endings selector (Edit menu)** — recorded 2026-12-04, **parked (user: don't work on it
  now)**. The code already preserves the loaded file's dominant ending on save (new docs: LF; no final
  newline — byte-identical round-trip). The feature adds Typora-style Edit items — `Windows Line
  Endings (CRLF)` / `Unix Line Endings (LF)` / `Insert Final Newline On Save` — with a **checkmark on
  the active one**; the popdown renderer has no checked-state support yet (~10-line addition, CP437
  `$18`). Small: one global, two `ExecuteMenuItem` cases, `MenuIsEnabled` line, Edit `Count` 6 → 10,
  save-path append. Open: per-document (detection re-wins on each load — recommended) vs global.
* **F7 Display rows (80×43 / 80×50)** — recorded 2026-12-04, **parked (user: don't work on it
  now)**. **Live switch (user decision 2026-12-04).** No dedicated mode numbers: normal text mode
  (3 colour / 7 mono) + ROM 8×8 font via `INT 10h AX=1102h`; rows = scan lines ÷ 8 → **EGA 43,
  VGA 50** (VGA-43 needs `AH=12h BL=30h` first); MDA/CGA 25-only. Four sources agree (RBIL note
  [17], Linux `video-vga.c`, dosbench, Ferraro 3rd ed). Cheap here: the 160-byte row stride is
  unchanged and the bottom rows are already bottom-anchored names — core work is `ROWS` const →
  `ScreenRows` variable + mode entry/exit around `InitVideo` with fallback to 25. Verify in the
  container first (DOSBox font path needs a measurement), then EGA/VGA VMs in the final block.

### Open — container-testable, no VM needed
* **Mouse — text area, chrome, file browser, prompt dialogs and the Display window all built and
  container-verified; the only remainder is the on-target hand test (Batch 9).** Built: the INT 33h core (IVT vector judged before any call; `AX=0000` reset, then
  the pre-reset position restored with `AX=0004`), click, drag-select, double-click **word select**, drag
  auto-scroll at the top/bottom text rows, and **wheel** on both injection paths. Events ride the keyboard
  dispatcher as one synthetic `KEY_MOUSE` record polled **only from `NextKey`'s idle loop**, so typing pays
  zero INT 33h calls. Contracts a change must not break: every hit box repeats the draw code's arithmetic side
  by side rather than sharing it (as `PlaceCaretAtCell` does for `DrawTextArea`), so geometry changes go in
  both; **a mouse must never take a route the keyboard cannot** (the browser's aftermath is one
  `ApplyBrowserResult` for both); the browser is **modal** — a click outside its box is ignored, not a
  dismissal, and a click on the menu bar while it is open opens no menu; a click clear of every box
  **dismisses an open menu outright** (unlike `Esc`) and is consumed; a popdown row commits on the **PRESS**,
  so a drag cannot run it twice; `MousePressTick` resets on every layer entry/exit or a click in one layer
  pairs with a click in another; **there is no timer**, so holding a scrollbar arrow perfectly still does
  nothing (`ME_DRAG` fires once per motion, so jiggling scrolls); **every loop that consumes a `KEY_MOUSE`
  record must drain `MouseWheelAcc`** unless it scrolls with it — the poll re-raises `ME_WHEEL` while the
  accumulator is non-zero, so a leftover escapes the moment that loop exits and scrolls the text behind it
  (all three `NextKey` sites: main loop, `AskYesNoCancel`, `ShowDisplayDialog`); the wheel scrolls the
  **browser list under the pointer** and takes `BFocus` with it, so `Enter` then runs the entry just
  scrolled to; the right button is **deliberately unclaimed** (EDIT gives it context help, which has no
  equivalent here) and `AX=0005/0006` count button 0 only, so it cannot leak in as a phantom press.
  **Harness:** `tools/container/absmove.py` (closed-loop absolute mover — `xmouse.py abs` does not move a DOS
  pointer at all and a big relative move is clipped) and `aruns.py` (attribute runs). **The "inverse == bit 7"
  test is blind here** — a `$70` field's inverse is `$07`, so a selected row shows no bit 7; verify selection
  by the before/after differential on the same row.
* **`Shift+<arrow>` selection is a VM-block hand test, not container-verifiable** `[MEAS 2026-12-04]`:
  injection delivers Shift+arrows byte-identical to the plain arrow (`f17=$00`), and ring-stuffing does not
  work in the container either — a direct write to the `0040:1E` ring desyncs DOSBox's keyboard state and
  MARKIT replays buffered keys into a runaway (rock-stable when the ring is left alone). Also: MARKIT's
  direct `INT 16h` reads a stuffed entry as `[char,scan]`, not `[scan,char]`. → Batch 9.
* **Reconcile with the GFM engine work** — a separate agent is adding GFM support in another checkout; its
  changes and this repo's have to be merged when it finishes.

### Batch 9 — the VM / hardware pass — **SUSPENDED: VM access revoked 2026-12-03, container-only until the
user re-grants it.**
**Sequencing (user, 2026-12-04): ALL VM work is grouped at the END of the 0.9 pass** — everything below runs as
one block after the feature work, not interleaved. Where a feature's gate needs a VM measurement, build to the
best container evidence and carry the measurement into this block as an explicit open item.
**When granted, the grant has been:** two VMs — one **DOS 3.30 + MDA** (the only machine for DOS-3.3/mono work)
and one **DOS 6.22 + VGA** (much faster: the default for everything else). Launch and kill those at will;
**attach/remove floppy images is the ONLY other setting touchable**. **Names live with the user, not here —
ask which VMs are up and what the current grant covers.** The cycle-accurate 86Box agent VMs are the
**accepted stand-in for hardware: there are no physical machines**, and there is no known hang, so do not
re-open that claim.
**Start cold** from `docs/harness-86box.md` (loop, capture trap, injection rules, **image budget**, disk
workflow) — nothing here repeats them. **Verify what is actually in a VM's A: before assuming:** `lsof -c
86Box` names the image each running VM holds, which is also the check that an image is closed before anything
writes it.
**A test floppy is a disposable artifact, not a record — read the image, never an inventory.** A refresh means:
build `MARKIT.EXE` fresh from source, then rebuild the image from scratch (`dd` + `mkfs.fat` + `mcopy`, never
overwrite in place) **after extracting every existing file** — the fixtures with no entry in git (`ENT3.MD`,
`BIG.MD`, `U2049.MD`, `SEL.MD`) exist only on the disk. **Refreshing A: needs the user's word**, approved per
build and never standing. A guest run **can truncate a file on the disk**, so check sizes back before handing
one over; **compare the files, never the image hash** — a DOS-mounted image drifts from its mtools-written md5
because DOS updates FAT/dir records while reading.

**Open VM work:**
* **F1 wrap latency confirmation on the 8088 floor** — the chunked row index was picked as the
  conservative default from container evidence (known-good ~11 ms mid-document keystroke baseline vs
  the 691.7 ms Batch 6b cautionary tale); confirm mid-document keystroke latency on the DOS 3.30/MDA VM.
* **On-target mouse hand test** — 86Box never receives synthetic pointer events, so every mouse behaviour
  (click, drag, double-click, wheel, the Display window, the browser lists) is container-verified only and
  needs a human at a VM.
* **`Shift+<arrow>` selection hand test** — container-unverifiable (injection loses the shift; ring-stuffing
  runaways, see the container note above). On a VM: type a line, Shift+arrow, confirm the span shades `iBody`
  and a plain arrow drops it.
* **Rebuild + re-stage `HWPROBE`** — the binaries on the floppies predate `0859401` (blank `Hz=`, mislabeled
  `BDA_10_kbdlen`). Deferred by user order 2026-12-03.
* **`Ctrl-Break` is the one input residue still unverified** — no Pause key on this host, so the break
  sequence cannot be injected by any route here.

**Measured VM facts** — the video-detection ladder, the `AH=12h` selector trap, adapter labels,
`VerifyBuffer`, mono luminance, real-BIOS key encodings → `docs/harness-86box.md`.

### T21 — full-feature pre-deploy checklist, per VM
**Passed on DOS 3.30/MDA and DOS 6.22/VGA. Still owed on the CGA and EGA classes** — no CGA/EGA VM has been
offered, so run this whenever one is. **Per VM:** open from a cold prompt on each drive letter, from the command
line and via the Open browser, including a document on a drive other than the app's · plain Save and Save As,
each byte-compared against the native reference · HTML export byte-compared against the native reference ·
export onto the document's own `.md` prompts `Overwrite <name>?` with **No** the default and the focused
button, and leaves the source byte-intact · video mode set and restored (re-read the mode from the guest after
exit) · the menu contract (bare Alt arms, ←/→, ↓ opens, Esc closes then disarms, `Alt+F`/`Alt+H`, F10) ·
Shift+Tab focus walk · About reads the current `v0.1.0 build N` with the **measured adapter kind** and the
credit lines · Save As lists only drives that exist · clean exit to a normal prompt with the mode restored.

### Parked — ready, no work without an order
* **Clipboard remainder (T33) — PARKED 2026-12-02 by user order.** `CLIPBOARD.TXT` disk interop, which needs
  a decision about where to write it. Line-mode copy and the `Ctrl+Ins` binding are the open items above.
* **MARKIT-vs-`EDIT.COM` snappiness** — not measured. `EDIT.COM` runs in the `dos622-test` container (MS-DOS
  6.22) and typed keys reach it reliably there; the keystroke-rate comparison itself still needs a VM.

### Deferred — needs a fresh decision before any work
* **Scrollbars on/off option** (user intent, not yet ordered as work). EDIT shows the right-hand vertical
  border **only with scrollbars off**; ours matches EDIT's scrollbar-ON case, so turning them off has to bring
  the right vertical back at `FRAME_RCOL` and give the text area its own right edge. **That geometry has never
  been cell-measured** — measure it first.
* **T20 export progress** — one pass over a document that already fits conventional RAM, no measured slow
  phase: a progress bar is not justified.
* **Per-`VideoKind` palettes — unstarted.** The theme table is keyed by `VideoKind` **for visibility only**:
  every theme's *ink values* are still one CGA-legal set shared by all four classes. EGA/VGA palette
  redefinition waits on it, as do the WYSIWYG view, find/replace and `Save options`; the theme is **not
  persisted** (no `.ini`).
* **Size levers — none ordered yet.** Map-aggregated on one older arm, so treat these as proportions and
  **re-measure whole before pricing anything**. `RunBench` (the `/B` benchmark, dev-only) −705 B EXE; `RealBuf`
  −4,000 B DGROUP, but the flush diff would then read video memory per cell — a latency risk, and headroom is
  ~26 KB, so it is not needed. **Dead source is not a size lever:** smartlinking already drops ~8,840 sections,
  so unreachable code costs 0 B. DGROUP is ~42% entity blob (v3 prefix-compressed at ~7.8 B/entity; the only
  lever is dropping entities, which stays declined) and ~21% the two video buffers; the FPC RTL is ~24% of CODE
  and is long strings + heap + exception tables, so its only lever is abandoning managed strings, which walks
  into the T1 fault family. `uses Dos` costs 47 B. Unmeasured from the old T16 list: fixed buffers for the
  remaining per-char appends, table-driving `HtmlBlockType`, collapsing repeated set expressions,
  dynamic→fixed/linked arrays (~1.7 KB, but it changes RAM behaviour — its own decision). **Parked 2026-12-03
  by user order** for a thorough pass rather than piecemeal: collapse the ~11 `FillChar`+`Intr($33)` sites into
  one helper (est. 0.5–0.9 KB) and dedupe the caret-carry `WheelScroll` keeps its own copy of. Both unmeasured
  estimates -- candidates, not numbers. Also on the cleanup list by user order 2026-12-04: delete the
  **unreachable `ME_WHEEL: WheelScroll` branch in `HandleMouseText`** (`HandleMouseEvent` handles the wheel and
  exits before the text layer is reached, so it can never fire) and the **dead `AddLine` proc in `markit.pas`**
  (no callers; the `AddLine` hits in `cmark.pas` are a different unit-local proc). Both worth removing for
  **drift, not size** -- dead source costs 0 B, but a second scroll path or a line-adder that looks live is
  exactly what a later change follows.
* **Document ceiling** — `MaxDocBytes` is 32,767 bytes on the 16-bit build (`TODO(buffer-pooling)`,
  `dos/markit.pas`); deferred as unlikely to block an alpha/beta and may fall out of feature work. The real
  ceiling is the engine's **per-line arrays**, not the front-end's storage.

**Heap capacity, measured — gates any future heap-hungry feature.** With a document loaded MARKIT's own heap
has `MemAvail` 415,448 / `MaxAvail` 410,124 (SAMPLE.MD) and 378,192 / 345,812 (a 32 KB document); a single
`GetMem` of 8/16/24/32/48 KB each succeeds and 12 × 16 KB can be held at once, so the heap is **not** one 64 KB
segment. Baseline and caveats: `tools/vmprobes/memprobe.pas` header.

### DECLINED or CLOSED — do not re-open
**Ctrl+Ins / Shift+Ins — declined (user, 2026-12-04):** Copy stays Ctrl-C, Paste Ctrl-V, Cut Ctrl-X; the
Insert-key modifiers are deliberately unbound, so there is no line-mode copy (EDIT.COM's Ctrl+Ins-copies-the-line)
either. Character-wise copy with no selection still refuses with `Nothing selected`. (It was never hand-testable
here anyway: Ctrl+Ins is not injectable from a Mac keyboard — fn+Delete+Ctrl is a macOS system combo.) ·
**T17** hand-rolled command line (quoting changes; PSP format needs a primary source) · **T18** closed size-audit
items, `-G*` (fails on i8086), UPX (RAM unchanged, unverified for 16-bit MZ) · **T24** · **T5** `bothfull`
(invalid on target) · **T6** `-O2 -Os` hardware debt (retired) · **Batch 6a** block I/O · **Batch 7b** aliases
· **container housekeeping** — binding `dosbox-test`'s port 8386 to `127.0.0.1`, and an in-repo Dockerfile
baseline: both dropped by user order; nothing depends on either, and the port fix could only be done by
recreating the container that holds the compiler, DOSBox and every harness script. Settled facts: 8386 **is**
published on `0.0.0.0` (reachable only while DOSBox is up; VNC 5900 is not), and the container is an ad-hoc COW
checkpoint with no rebuild path — `container commit` fails on it and there is no container builder here ·
shrinking the **2,125-entity** table
(CommonMark §2.5 defines the set by reference to HTML5 entities and the suite exercises 17 of the 2,125
names, so a subset stays 652/652 green while failing conformance; user order: it stays) · **Batch 6b** flat
line storage — **rejected on target: a 63× keystroke regression** (11.0 → 691.7 ms); a mid-document edit is
O(document bytes) and undo/redo gets no cheaper (inverse edit O(line) with `Lines[]`, O(document) flat).
`core/linestore.pas` is dormant, tested, unused, on branch `bionic/linestore-switch` — do not land as-is.

## Fault families: do not re-litigate (all measured, all negative)

**T1 (export death) was an FPC 3.2.x i8086 codegen/RTL regression:** automatic managed-type bookkeeping on
heap records. `New` + a grow-in-record `array of string` + `Dispose` is clean on FPC 3.0.4, dies on 3.2.2;
`GetMem` + `FillChar 0` + hand-finalise is clean on both (heap manager rewritten in 3.2.0, same window).
**The standing design rule: keep the mechanism out** (pooling is what removed it) — dodging one instance is
not a fix. **Upstream report open.**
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
**16-bit signed `Integer` against a constant above 32,767** is a recurring family, and invisible natively
where `Integer` is 32-bit. The i8086 log names every instance free: **keep `Comparison might be always false
due to range of constant and expression` at ZERO, never suppress a warning** — the log is an instrument, not
noise. Current build: comparison 0, comment-level 0, total warnings 3, all the deliberate
`NEW`/`DISPOSE`-for-objects hints (hand-managed `New`/`Dispose` keeps managed bookkeeping off the document
path, which is what fixed T1).
**⚠ THE COMPARISON GATE ONLY CATCHES LITERAL ARGUMENTS — a fourth instance hid in a parameter type.**
A helper declared `IntToStr(n: Integer)` truncates **every** call at the call boundary on i8086, and nothing in
the RTL contradicts it: `IntToStr` lives in **SysUtils**, used nowhere in this repo (a probe with only
`uses Dos` fails with "Identifier not found"), so there is **no overload to shadow** and no name clash to hint
at the width — the wrong width is simply invisible. A literal `IntToStr(32768)` *does* warn; a variable does
not. **Check the parameter type of every 16-bit helper, not only the arguments at its call sites.** Where a
value can exceed 32,767 route it to `cmarkutil.IntToStrLocal(LongInt)`; blanket-widening a parameter is
rejected — `LongInt` arithmetic is emulated on the 8086. Measured widths, `tools/vmprobes/itest.pas` and
`szprobe.pas`: 415,448 → `22232`, 65,536 → `0`, 32,768 → a **lone `-`** (the negate overflows, so no digits are
emitted).
**Drive enumeration — measured negatives, expensive to relearn.** **INT 21h/36h is NOT a safe presence probe.**
**The trigger is MEDIA, not the drive number** `[MEAS 2026-12-03, real BIOS, DOS 3.30, through DOS's own 36h
caller CHKDSK]`: a **valid drive with no diskette** raises **INT 24h** ("Not ready error reading drive B / Abort,
Retry, Fail?"), while a **formatted diskette holding zero files** answers cleanly on both machines. **"Empty"
must always be qualified: an empty *drive* prompts, an empty *disk* does not.** The `msdos-programming` skill is
**not** contradicted — its `FFFF`-with-no-`INT 24h` return is for an **invalid drive number**; a valid drive with
no media is the case RBIL/PR leave silent. **Still unreproduced:** the original app-side failure read **"General
Failure error reading drive A"**, a *different* INT 24h code that no condition reproduces through DOS's own
callers — if it returns, capture the INT 24h **error code and drive number** rather than assuming the cause.
Answering 36h needs the BPB, i.e. reading the disk, which is exactly what prompts. **INT 21h/32h rejected**
(reads the disk to update the DPB and returns `FFh` for **network** drives, so it hides them). **INT 21h/0Eh
rejected** (returns the greatest of 5 / `LASTDRIVE` / drives present — it invents letters). **What works:**
**INT 11h** diskette count (bits 7–6 = count−1, only when bit 0 is set — the AT-era encoding uses bits 1–0, and
both agree on all four VMs) + **INT 13h/08h** on `80h`/`81h` through `DrivePresent` (the proven-safe probe) +
always the current drive. **DOSBox's equipment word depends on whether a floppy is mounted** (`0xD426` = "no
diskettes" unmounted, `0xD467` = 2 with one), so a container drive list can be right **for the wrong reason** —
check the equipment word before trusting it.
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
re-propose it. The toolchain measurements behind that (published i8086 cross-packages, the 3.0.4 `nasm`/`wlib`
and corrupt-archive traps, the container's DNS-but-no-HTTPS limit) → *Building* in `docs/harness-dosbox.md`.

## Harnesses & validation
- **Container work** (compile, size, link maps, conformance, corpus, guest logic, disk images, mouse/wheel
  injection) → **[docs/harness-dosbox.md](docs/harness-dosbox.md)**. **VM work** (performance, real
  adapters, BIOS keyboard, pre-deploy validation) → **[docs/harness-86box.md](docs/harness-86box.md)**. Read
  the doc before the job; **the HARD CONSTRAINTS above always outrank it.**
- **Default to the container** for logic; a real VM for machine questions (timing, adapter rendering, BIOS
  input, real memory map) and for validation immediately before a deploy. **Neither** when possible: a native
  Mac `fpc -Cr -Co -Ci` build is the fastest engine check. VM cost: ~30 s to a prompt, ~14 s to launch from
  floppy, and it holds the user's keyboard for the whole burst.
- **Modifier keys CAN be injected in the container**, so selection keys, the clipboard/undo bindings and the
  whole menu contract are container-testable; VM-only is re-confirming encodings on a real BIOS. Container
  delivery checks: *Input* in `docs/harness-dosbox.md`; the real-BIOS `AL`/scan table and why the `f17` flag
  byte cannot be trusted: *Key encodings on a real BIOS* in `docs/harness-86box.md`. **The `AL`/scan pair is
  the only dependable half of a key record — it is what the app matches on.** **Never bind a new key on a
  post-`Intr()` Ctrl sample without measuring it** — for an extended key carrying a modifier the AFTER sample
  can lose it (harmless for Ctrl+letter, which AL carries, and for Shift+arrows).
- **Injection limits and the guest-side ring-stuffing fallback are in the harness docs** (both of them);
  `Shift+<arrow>`, `Ctrl+Ins` and `Ctrl-Break` are the three keys this host cannot inject as themselves.
- **Never call something a hang without a control build in the same boot.** Guest-written files are only
  flushed on a graceful exit — dosbox doc, *Files and disk images*.
- **Never "fix" display attributes to look right in DOSBox** — it does not reproduce adapter rendering and
  doing that has broken real hardware. Display ground truth = a real 86Box VM, and on our mono target `$07`
  and `$70` render at **different** luminances: **measure the pixels, do not read the IBM table** — *Mono
  display truth* in `docs/harness-86box.md`.
- **The container is a mouse + wheel testbed** (driver stack, `CTMOUSE /O`, pointer calibration and the INT 33h
  read-only probe rules: its *Mouse* section, including **`AX=0007`/`AX=0008` being cursor-range WRITES**).
  **An 86Box VM is the opposite case — synthetic pointer events never reach a guest there, even with capture
  active** `[MEAS 2026-12-03]`, while keystroke injection into the same VM works fine — so on-target mouse
  behaviour is a **hand test**.
- **Build recipe, blessed floppy geometry, size/DGROUP measurement, crash symbolisation and the deploy steps**
  all live in `docs/harness-dosbox.md`. What outranks it: **`-WmLarge` LOCKED**, stack from `{$M $2000,$0}` in
  the source, **a fresh directory per variant**, **re-stage and md5-verify before every compile**, and the
  i8086 log warning gate under *Fault families*.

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

## Comment standard (house law)

[docs/comment-practices.md](docs/comment-practices.md) is the bible for every comment here: one sentence or a
fragment, **at most two lines**, never duplicating the code, explain apparently-redundant code so nobody
"simplifies" it away, link copied code and external references, measurable `TODO(scope):` markers, decorative
dividers always cut. A comment states the rule the code still has to obey, not how it got there.
**Kept multi-line on purpose:** binary-format and grammar specs (generated `.inc` headers, the HTML tag
grammar, the line-store layout) and each test harness's header — specs and test-design notes, not prose.
**Tracker IDs live in commit messages, not comments:** `git log --grep=T28` is the issue tracker.
**Counting basis:** full-line `{ }` comment lines only; a trailing comment belongs to its code line.

## Permissions Log
- **2026-11-25** User installed **Apple `container` 1.7.1** (signed `.pkg`) and **FPC 3.2.2 arm64 native** via
  Homebrew for the native conformance test on the Mac. Container-internal packages (Xvfb, xz-utils, python3,
  curl, **mtools**, the **FPC x86_64→i8086-msdos cross-compiler** at `/root/fpc-dos/`) live in the disposable
  VM, not on the Mac.
- **2026-11-29** Use of the 86Box agent VMs granted — agent-designated VMs only, never the app or the user's own
  VMs, and **never VM configuration**.
- **2026-11-30** No retro reference material in this file, and no specific VM identity/disk/drive mapping in it
  (ask which VMs are available; configs and disks stay untouched) · exactly one to-do list · **local Git
  repository** approved in the working dir (branch `main`, no remote, nothing pushed, inside Dropbox).
- **2026-12-01** `dosbox-test` is the working container; test writes go to its own C:, `markit35.DSK` is never
  mounted for tests · commit each checked-off item as it lands · four retrocomputing skills installed under
  `~/.lmstudio/skills/` and directed for codebase review.
- **2026-12-02** Verify suspect skill claims against external sources and correct bad information **at source**
  (via `skill.install`, staged in the scratchpad; nothing under `~/.lmstudio/` written with file tools or
  shell) · updated builds may be written to the test floppies (`mktest*.DSK`) and synced back ·
  **`markit35.DSK` has never been written by the agent**; no deploy and no `APP_BUILD` increment without the
  explicit word.
- **2026-12-03** Two agent VMs (DOS 3.30/MDA + DOS 6.22/VGA) granted for Batch 9 and **revoked the same day**
  — container-only until re-granted. Mouse phase 3–5, theming and the 0.9 feature work landed under this
  grant or in the container; `markit35.DSK` was written by the user's hand for the build-25 deploy.
- **2026-12-04** Private GitHub remote approved: repo `markit`, **`main` only** (no other branches pushed),
  pushed from the working dir. PII scrubbed before first push; the About-page credit line is exempt
  (user decision).
