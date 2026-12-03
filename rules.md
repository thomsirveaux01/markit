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
- **No archaeology.** Fixed bugs, shipped features, per-change byte deltas, and "this used to be broken / this
  claim used to be wrong" notes are **not** in this file — `git log` is the issue tracker and the code comments
  hold the rule the code still has to obey. What stays is what is **not yet done**, plus measured facts and
  negative results that would otherwise cost a re-investigation.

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
  exit; `/M` `/C` force either path. **Default theme: `Dark` on a mono display, `Blue` on a colour display**
  (user, 2026-12-03, superseding "white-on-black on every adapter"; `Dark` is still exactly that screen and
  still the mono default). Alternates are named **themes** under `Options > Display`, not a per-role colour
  picker (user, 2026-12-03). Options holds `Tabs` and `Display`.
- **Interrupt hooking: exactly ONE — the INT 1Bh break guard** (`CtrlBreakHook`,
  [dos/markit.pas:838](<dos/markit.pas:838>)): `SetVideoMode(OrigMode)`, then chain by restoring the saved
  vector with `SetIntVec` and re-issuing `Intr()` (a real `INT`), never a hand-rolled far call. Nothing else
  hooked: INT 24h → DOS, so `Abort, Retry, Fail?` works (3.3 has no "disk full" error code to catch — hence
  the pre-flight). A past **INT 9** hook wedged input entirely; a bad chain reads as "renders fine, ignores all
  input". **New hooks need explicit approval.** **INT 23h needs no hook and no flag poking:** the break-check
  flag defaults **off**, and INT 23h fires when `03h` is read **by a DOS character-I/O function** — we read via
  INT 16h, so `03h` never passes through DOS and nothing latches. Measured on DOS 3.30: an `INT 21h AH=40h`
  write survived consuming Ctrl-C, and survived again with break-check forced on. `0040:26` is **unchanged** by
  Ctrl-C (the "BIOS latches Ctrl-C there" premise is false); Ctrl-C sets `0040:18` bit 0, while bit 7 (`$80`)
  is the Ctrl-**Break** bit plain Ctrl-C does not set. **⇒ Ctrl-C is safe to bind to Copy.** Ctrl-Break stays
  the abort (INT 1Bh, the one hook). **Re-run on the real BIOSes `[MEAS 2026-12-03]`, `keydump` on both
  machines (DOS 3.30/MDA and DOS 6.22/VGA):** after consuming Ctrl-C with INT 16h, `INT 21h AH=40h` survived
  twice on each — once with break-check as-found (flag `00`) and once with it **forced ON** — with INT 23h
  still pointing at the DOS default handler. Ctrl-C → Copy is safe on a real BIOS. Ctrl-Break itself remains
  unmeasurable here: this host has no Pause key, so the break sequence cannot be injected at all.
- **Menu contract (EDIT-style):** bare **Alt arms the menu bar**; ←/→ move; ↓ or Enter opens; Esc backs out;
  Alt disarms; `Alt+F`/`Alt+O`/`Alt+H` open File / Options / Help; `Alt+<hotkey>` executes; `F10` fallback.
  **A menu letter beats an item hotkey** (FreeDOS Edit's rule), so `Alt+O` opens Options and File|Open is
  `Alt+F` then `O`. A flyout item is a **setting, not a command**: Enter opens the flyout and leaves the menu
  open, Esc/Left back out with nothing committed, and the flyout highlight is the **cursor**, not the committed
  value. **`Right` NEVER opens a flyout** — a flyout swallows `Right` by design, so opening one on `Right`
  would dead-end the bar and make later menus unreachable by arrowing. `Right` always moves menus; only
  `Enter` opens. **Export HTML carries no `Alt+` shortcut** — `Alt+E` is Edit's.
- **Menu dividers are table data, not a parallel list.** A divider is the row whose
  `MenuTxt` entry is the **empty string**; `MenuIsDivider` tests that and is the only
  predicate. Such a row occupies a line and counts toward `Count`, but is **never
  selectable** (`MenuStepItem` skips it on ↑/↓), **never fires** (`MenuIsEnabled` returns
  False, so `ExecuteMenuItem` no-ops), has no hotkey, no chord, no description (the status
  row goes blank — checked *before* the enabled test, or a rule would read "Not available
  yet"), and draws `G_H` across the interior instead of a label, never the inverse attr.
  **Invariant: no menu may START with a divider** — every open path initialises
  `MenuItem` to 0 without skipping. Current rules: File has one **above and below**
  `Export HTML…`, Edit has one between the undo group and the clipboard group.
  **⚠ Three functions key off ITEM INDEX, so reordering a menu edits all three**:
  `MenuHasFlyout` (Tabs), `MenuIsEnabled` (Edit's five), `ExecuteMenuItem` (all four
  menus). Options is now `Display` 0, `Tabs` 1 — Display was moved above Tabs (user).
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

## 🧭 Current state & MASTER TO-DO (2026-12-03)

**Deployed: build 25** (`APP_BUILD`, `dos/markit.pas`), deployed 2026-12-03 to `markit35.DSK`. `APP_BUILD`
moves only on the user's explicit word.

**Deployed binary: 175,668 B**, DGROUP `0x9AA8` = **39,592 B** (25,944 B headroom under the 64 KB segment
limit), stack `0x2000`, against the 512 KB ceiling; built with the recipe in `docs/harness-dosbox.md` as
written, `-O2 -Os -Xm` included — so a link map exists for this binary if a crash address ever needs
symbolising. Gates green on its source: conformance **652/652**, differential corpus **IDENTICAL** to
golden, `undo_test` **109/109**, `ls_test` 61/61, `punct_test` OK; comparison-warning gate at zero, total
warnings the 3 deliberate `NEW`/`DISPOSE`-for-objects hints. This deploy carries the theming engine (nine
Title-case themes, per-class defaults), the Display window, Edit menu + undo tape, Tabs dialog, and the
EDIT-style scrollbars. Confirmed on target before deploying: About reads **`v0.1.0 build 25`** with the
current credit lines, `A:\SAMPLE.MD` opens and renders, the app exits cleanly to `C:`, and **A: was not
written** during the boot pass (image md5 unchanged after the run). Image md5 `63291ed7…` (label `MARKIT`,
serial `0B2F-07BD`, both files contiguous); the `MARKIT.EXE` inside it round-trips byte-identical to the
boot-tested binary (md5 `8f2b9ee6…`). Pre-deploy image backed up at
`~/markit-floppy-backup/markit35.DSK.pre-deploy-build24`.

**Working tree == deployed floppy.** A deploy needs the user's explicit word.

**Sizes do not add up linearly:** re-measure whole, never sum deltas. One item at a time, each approved
separately.

**Everything listed below is NOT done.**

### 0.9 feature bar — the four items the user named for shipping 0.9 on GitHub
**Feasibility analysis, measured constraints and open questions for all four: [docs/features-0.9.md](docs/features-0.9.md).**
That doc holds the reasoning; this list holds only what is not done. **Work them one at a time.**
Recommended execution order is **F1 → F4 → F3 → F2**, which is *not* the list order: F1 first because
it is the structural risk and the others sit on its row map, F4 second because `Tools` must exist
before F2 can land, F3's scanner before F2 because spellcheck consumes it.
* **F1 Soft wrap** — default on, toggle in Options, display-only (document bytes untouched). Biggest of
  the four: the display model assumes *display row == line* (`VScroll + (row - EDIT_TOP)`) at **34
  `VScroll` and 22 `HScroll` sites**. `VCols`/`ByteAtCol` already give the visual-column primitive a wrap
  needs, and the flush layer is already per screen row, which is why it is feasible. **The row index goes
  on the heap, never in DGROUP** (worst case 2 B × 32,767 lines = 64 KB vs 25,798 B DGROUP headroom).
  **Gate: measure mid-document keystroke latency on the 8088 floor VM before committing to a scheme** —
  Batch 6b was faster at end-of-document and 63× slower mid-document.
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
* **F4 Paragraph + Format menus + chords** — cheapest; formatting is a text transform on the existing
  undo tape. **Hard limits: a popdown holds ~22 items** (Typora's Paragraph has ~28 → submenus
  required, and the flyout mechanism exists), **and `Format` cannot be `Alt+F`** because File holds it
  and a menu letter beats an item hotkey. Three functions key off item index. ~2–3 KB DGROUP for the
  table growth. `Ctrl+<letter>` chords are safe (AL carries the modifier); avoid backtick/punctuation
  chords.
  **Menu bar order is the user's, and it is DECIDED: File (F) · Edit (E) · Paragraph (P) · Format (M) ·
  View (V) · Tools (T) · Options (O) · Help (H)** — `Format` is `Alt+M`, because `Alt+F` is File's and a
  menu letter beats an item hotkey. Four menus today, so this is five additions and every item index in
  `MenuHasFlyout` / `MenuIsEnabled` / `ExecuteMenuItem` moves with them.
  **Shortcut display is DECIDED too: MS-Edit style — the shortcut letter is shown as a REVERSE-VIDEO
  character inside the label** (**N**ew, Save **A**s), replacing the right-hand shortcut column that
  `DrawPopdown` draws today. Not built.

### Open — container-testable, no VM needed
* **Mouse support — text area and chrome shipped in the working tree (NOT yet deployed); browser and
  dialogs not started.** Built and container-verified: INT 33h core (IVT-vector judged before any call,
  `AX=0000` reset then the pre-reset position restored with `AX=0004`), text-area click, drag-select,
  double-click **word select**, drag auto-scroll at the top/bottom text rows, and **wheel** on both
  injection paths. Events ride the existing keyboard dispatcher as one synthetic record (`KEY_MOUSE`) and
  are polled **only from `NextKey`'s idle loop**, so typing pays zero INT 33h calls.
  **Chrome:** a caption click opens its menu, another caption switches, the open caption closes it, and
  **dragging along the bar tracks the pointer**; a popdown row commits on the **PRESS** (a drag only moves
  the cursor, so dragging across an item cannot run it twice), a divider row and the box border are inert,
  a disabled item moves the cursor and runs nothing exactly as `Enter` does, the Tabs flyout commits a
  click on a row, and a click clear of every box dismisses the menu outright — the mouse does not walk back
  to the armed bar the way `Esc` does. **Scrollbars:** arrows step, a track click jumps to the fraction it
  marks, and **drag-repeat on an arrow or along the track works** — `ME_DRAG` fires once per motion, so
  jiggling a held button scrolls; **holding it perfectly still still does nothing, because this design has
  no timer** (EDIT keeps scrolling while held). Every hit box is the same arithmetic as the draw code that
  paints it, kept side by side rather than shared — the mirroring `PlaceCaretAtCell` already does for
  `DrawTextArea` — so a title-width change has to be reflected in both. `TAB_FLY_W` is a shared constant
  precisely because the painted flyout and the hit-tested flyout must be one box.
  **A view moved by the mouse carries the caret with it** (`SetVScroll` / `SetHByte`): `UpdateScroll` runs
  after every event and snaps the scroll back to keep the caret visible, so a view change that leaves the
  caret behind is silently undone. `WheelScroll` still keeps its own copy of that caret-carry; deduping it
  is a candidate for the optimisation pass, not done here.
  **Remaining:** double-click **open file**, then the file browser and the dialogs (Yes/No/Cancel, the name
  field, the Files and Dirs lists, the Display and Tabs windows). Right button stays **unclaimed** (EDIT
  gives it context help). On-target behaviour is a **hand test** — 86Box never receives synthetic pointer
  events.
  **Cost, three fresh arms, one flag set:** HEAD (mouse text area, no word fix) 179,452 B / DGROUP
  `0x9B3A` 39,738 B → +word fix **+80 B** → +phase 3 **+1,616 B EXE, +16 B DGROUP**, to **181,148 B /
  `0x9B4A` 39,754 B** (25,782 B DGROUP headroom). The shipped mouse code as a whole is **+3,784 B** over
  the deployed build 25 binary.
* **`Ctrl+Ins` is unbound and the mechanism is still open.** Measured twice on two boots: it is delivered
  (the BIOS ring head advances) and does **nothing** — it reaches neither branch of the scan `$52` case.
  `keydump` reads the record as correct (`AL=$00`, `sc=$52`) but the post-`Intr()` `0040:17` sample goes
  `84`→`02` — Ctrl gone, a shift bit present. **That is a correct read, not a broken one:** the `Ptr()^` and
  `Mem[seg:ofs]` absolute-read idioms are proven by disassembly to emit the same far access through `ES`, so
  the hardware really does drop Ctrl from the flag byte by the time `Intr()` returns. **Derive nothing from
  the flag byte after `Intr()` — use the scan code.** **Line-mode copy** (Ctrl+Ins copying the current
  line, as EDIT.COM / FreeDOS EDIT do) is unbuilt for the same reason; character-wise copy with no selection
  refuses with `Nothing selected`.
  **A VM cannot close this either:** `Ctrl+Ins` is not injectable from a Mac keyboard — it either vanishes
  or arrives as Ctrl+Backspace (`AL=$08`, `sc=$0E`), because fn+Delete+Ctrl is a macOS system combination.
  Closing it needs ring-stuffing or a hand session on a PC-layout keyboard.
* **`Shift+<arrow>` selection cannot be verified by injection on this host.** Mechanism-tested both ways
  (`using shift down`, and explicit shift make/break held around the arrow): Shift+F1 arrives as
  `sc=$54, f17=$02` and Shift+A as `AL=$41, f17=$02`, so the modifier IS delivered and the flag byte IS
  updated — but Shift+Left/Right/Up/Down arrive **byte-identical to the plain arrow** (`AL=$00`, scans
  `4B/4D/48/50`, `f17=$00`) in every sample on both VMs and both DOS versions. The BIOS record therefore
  carries no shift state for an injected arrow, so an in-guest selection test cannot distinguish "the app
  ignored Shift" from "the injection lost Shift". To verify selection on a VM, stuff the ring instead
  (`0040:17` + `(AL,scan)` at `0040:1E`) — see *Fallback if injection wedges* in *Harnesses & validation*.
* **An `Esc` right after a disabled menu item is swallowed** — once "Not available yet" has been shown, the
  first `Esc` does nothing and a second is needed to back out. Reported from a hand session; not yet
  reproduced or root-caused.
* **Reconcile with the GFM engine work** — a separate agent is adding GFM support in another checkout; its
  changes and this repo's have to be merged when it finishes. Never build from the shared `/root/stage`.

### Batch 9 — the VM / hardware pass — **ACTIVE 2026-12-03: two agent VMs granted**
**Grant (user, 2026-12-03):** two VMs are ours — one **DOS 3.30 + MDA** (the only machine for DOS-3.3/mono
work) and one **DOS 6.22 + VGA** (much faster: the default for everything else). Launch and kill both at
will; **attach/remove floppy images is the ONLY other setting touchable**. Names live with the user, not here.
**Start cold:** read `docs/harness-86box.md` first — loop, capture trap, injection rules, **image budget**
and disk workflow are there; nothing below repeats them. **Ask which VMs are up** (no VM names live in the
repo). **Verify what is actually in a VM's A: before assuming** — the mono VM was hand-testing from
`markit35.DSK`, not a mktest disk. `lsof -c 86Box` names the image each running VM holds, which is also the
check that an image is closed before anything writes it.

**A test floppy is a disposable artifact, not a record.** A refresh means: build `MARKIT.EXE` fresh from
source, then rebuild the image from scratch — `dd` + `mkfs.fat` + `mcopy`, never overwrite in place, and
**extract every existing file first**, because the fixtures with no entry in git (`ENT3.MD`, `BIG.MD`,
`U2049.MD`, `SEL.MD`) exist only on the disk. Staging recipe and fragmentation warning:
`docs/harness-dosbox.md`; manifest of what a staged disk holds: `docs/harness-86box.md`. **Refreshing A:
needs the user's word**, approved per build and never standing.

**What is on a disk is whatever the last staging put there — read the image, never an inventory.** This
paragraph used to record sizes and md5s and was stale within one refresh. Two facts that do *not* expire:
`EGAID.EXE` md5 `f03818ae…` is the correct-register probe, and **any EGAID from an earlier disk asked the BIOS
the wrong question, so its answers are worthless**. `README.TXT` is a hand-check sheet **regenerated at every
staging** — a stale README has already misled a session. **A guest test run can truncate a file on the disk**
(`SAMPLE.MD` was found at 0 bytes); check the sizes back before handing a disk over. **Compare the files,
never the image hash** — a DOS-mounted image drifts from its mtools-written md5 because DOS updates FAT/dir
access records while reading. Previous images are backed up locally in `~/markit-floppy-backup/`
(never in Dropbox).

**Open VM work:**
* **T21 on the remaining display classes** — the checklist below is executed on the DOS-3.3/MDA and
  DOS-6.22/VGA machines; the CGA and EGA classes are not in the current grant, so their per-VM passes
  (open, Save, Save As, export, menu contract, Shift+Tab, exit) are still owed when such a machine is offered.
* **Rebuild + re-stage `HWPROBE`** — the binaries on the floppies predate `0859401` (blank `Hz=`, mislabeled
  `BDA_10_kbdlen`). Deferred by user order 2026-12-03.
* **`40:84` is a BYTE and only some BIOSes maintain it** `[MEAS 2026-12-03, rows84 → ROWS.TXT read off the
  disk, not OCR]`: DOS-6.22/VGA machine in mode 3 → `$18` (25 rows), neighbour `40:85`=`$10`; the old
  "unreadable `0E18`/`1018`" was HWPROBE reading a **word**. DOS-3.30/MDA machine in mode 7 → **`$00`**
  (and `40:85`=`$00`, word `$0000`), i.e. **the field is not maintained on a PC/XT-class BIOS**, where reading
  it as rows−1 yields 1 row. **Never derive a row count from `40:84` on a pre-AT BIOS** — mode + INT 11h are
  the row source. `tools/vmprobes/rows84.pas` prints byte, neighbour and the word side by side.
* **`SWATCH` — MEASURED on the mono VM `[MEAS 2026-12-03]`; the mono questions are closed.**
  `tools/vmprobes/attrswatch.pas` → `SWATCH.EXE` (staged on `mktest-A.DSK`; **8.3 name required** — see
  `docs/harness-dosbox.md`). Pixel-measured off the user's capture, blink-disabled frame, grid calibrated on
  the probe's own full-width bands and cross-checked against the `$01` underline landing on scanline 12:
  **the mono target has exactly THREE levels** — black `rgb(0,0,0)`; **mid green `rgb(11,188,43)`** L=140;
  **bright green `rgb(57,255,96)`** L=201. The reachable cells are:
  `$07` = mid ink on black · **`$0F` = BRIGHT ink on black** (L=201, 44% above `$07` — the intensity bit is a
  real second ink level, and it is a level no theme uses yet) · `$70` = black ink on a bright field ·
  `$78` = mid ink on a bright field (a 31%-below-field dim, so `AT_DIM` is sound) · `$00`/`$08` = black.
  `$70` ≡ `$F0` and `$78` ≡ `$F8` (bit 7 buys nothing on the field); `$7F`/`$FF` fields are BLACK, confirming
  the field lights only when fg RGB = `000`. **Consequence for theming: a "paper" body plus brighter UI is
  expressible today with nibbles the model already allows** (`fg` nibbles 8–15 are legal; only `bg` is capped
  at 0–7) — hierarchy comes from ink level vs field, never from two fields. **`$F0` does blink** — observed
  live on the mono VM (a static capture cannot show it), which is exactly why `InvOf` masks bit 7 and no
  theme emits a bit-7 byte.
* **Real-BIOS re-confirm — one residue.** Key encodings, the drive list, the `Ctrl-C` hazard, and INT 21h/36h
  against a present-but-empty diskette are all now measured on real BIOSes on both machines (see *Harnesses &
  validation*, *Drive enumeration*, and the `keydump` records).
  Still unverified: **`Ctrl-Break`** — this host has no Pause key, so it cannot be injected by any route here.
  **`CHKDSK` is on the DOS 3.3 machine but not reachable from `A:\>`** — `PATH` does not cover it, so run it as
  `c:` then `chkdsk a:`.

**Video detection — the DISPLAY decides, not the card (changed 2026-12-03; deployed in build 25):**
`InitVideo` picks mono/colour from **BDA `40:63`** (`$3B4` mono, `$3D4` colour — measured correct on all four
machines), so a colour EGA or VGA now gets **mode 3** instead of being forced into mono mode 7. The old chain
asked "is this EGA-or-VGA?" and answered "then mono", which is display-blind — the `F000:AA55` signature is
present on EGA *and* VGA whatever monitor is attached — and it left the colour path unreachable on 2 of the 4
machines. That chain survives only as the fallback when `40:63` holds neither known port. INT 11h still
discriminates nothing (`AX=446D` on CGA/EGA/VGA, `447D` on MDA, `AH=$44` on all four, video field `11b` on all
four), so `EgaPlusAdapter`/`MonoAdapter` are fallback-only.
**`VideoKind`** (`vkMono/vkCga/vkEga/vkVga`) = `40:63` for the display, **`AX=1A00` answered with `BX≠0`** ⇒
VGA-class (mono/CGA/EGA echo it as an IRET stub), then **`AH=12h BL=10h`** to split EGA from CGA. The kind
prints on the About version line so a VM screenshot can confirm it. `/M` `/C` override everything.
**`AH=12h` subfunctions are selected by `BL`, NOT `AL`** — IBM PS/2 & PC BIOS Interface TR p.2-32 and its
Video Presence Test p.4-14, RBIL, Dyck/Dyck/Kliewer 2nd ed, Epson DBIOS ("subfunctions for function 12h are
called by (BL) register values, and not (AL) register values as in other functions"). Returns **`BH` = video
state** (00 colour /3Dx/, 01 mono /3Bx/) and **`BL` = installed memory** (00=64K 01=128K 02=192K 03=256K),
`CH` feature connector, `CL` switch settings. Presence = `BL≤3` and the `BH=$FF` sentinel moved. **Never test
`AH` after the call** — the Tseng ET4000 BIOS v8.00n destroys it `[RBIL]`. The 04/05 "EGA colour/mono" codes
are **Display Combination Codes from `AX=1A00` BX** (RBIL table 00039: 1 MDA, 2 CGA, 4 EGA colour, 5 EGA
mono, 7 VGA mono, 8 VGA colour), *not* returns of `AH=12h`.
**⚠ A `12h` call with the selector in `AL` is an unknown subfunction: the BIOS leaves the registers alone, so
such a test can only ever answer "no EGA"** — a false negative that looks exactly like a working test, and the
reason a wrong-register probe once "measured" that DOSBox does not implement this call at all. `EGAID.EXE`
carries the correct call; the `F000:AA55` system-BIOS string is not a card test and is gone.
**Container as CGA negative control `[MEAS 2026-12-03]`:** with the correct call, `machine=cga` gives
`BH=FF BL=10` (sentinels survive → CGA) and `AX=1A00` echoes; the default machine gives `BH=00 BL=03` but
`AX=1A00` answers VGA first. App About reads **`[CGA]`** under `machine=cga` and **`[VGA]`** by default. So
the CGA half of the ladder is container-checkable. The **EGA positive** is measured on the VMs: the EGA
86Box VM's About line reads **`[EGA]`** `[MEAS 2026-12-03]` with Blue as its default theme. That is
agreement with **86Box's EGA BIOS implementation**, not a measurement of a physical IBM EGA card — there are
**no physical machines**, the VMs are the accepted stand-in (T21). The label is **self-evidencing**: a
wrong-register `12h` call leaves the registers untouched so the sentinel survives and the answer is always
"no EGA", therefore `[EGA]` cannot have come from pre-`9d52b17` code.
Consequence of the old bug was **nil visually**: the theme table is not keyed by `VideoKind`, so EGA got Blue
whatever the label said, and the bug was confined to the About readout.
**`VerifyBuffer`** write-reads one cell at startup (**8** attempts — CGA snow makes a single failed
read-back meaningless) and follows whichever buffer is really there, because EGA can relocate its text buffer
and a misdetected combo card otherwise paints perfectly into RAM nothing scans.

### T21 — full-feature pre-deploy checklist
**Executed `[MEAS 2026-12-03]` on the two granted machines — DOS 3.30/MDA and DOS 6.22/VGA — every line below
passes on both:** cold-prompt open (command line and via the Open browser, including a document on a drive
other than the app's) · Save As byte-identical to the source (`SAVEMD.MD`/`SAVET21.MD` = 5408 B, md5
`30182a27…` = repo `sample.md`) · HTML export byte-identical to `sample-export.htm` (5993 B, md5 `d14d5a27…`,
LF-only) · export onto the document's own `.md` prompts `Overwrite <name>?` with **No** the default and the
focused button, and leaves the source byte-intact · menu contract (bare Alt arms, ←/→, ↓ opens, Esc closes then
disarms, `Alt+F`/`Alt+H`, F10) · Shift+Tab focus walk · About reads `v0.1.0 build 25` with the **measured
adapter kind** (`[MDA]` on the mono machine, `[VGA]` on the other) and the credit lines · Save As Dirs/Drives
lists only the drives that exist (A, B, C — no phantom letters) · clean exit to a normal prompt with the video
mode restored (mode `07` re-read from the guest after exit). Plain Save round-trips faithfully: the one Save
made during testing differed from the source by exactly the single stray newline that was in the buffer and
nothing else.
The cycle-accurate 86Box agent VMs are the accepted stand-in for
hardware — **there are no physical machines**, and there is no known hang, so do not re-open that claim.
**Per VM:** open from a cold prompt on each drive letter · plain Save and Save As, each byte-compared against
the native reference · HTML export byte-compared · mode set and restore · the menu contract (bare Alt, arrows,
`Alt+F`/`Alt+H`, F10) · Shift+Tab walk · clean exit restoring a normal prompt.

### Parked — ready, no work without an order
* **Clipboard remainder (T33) — PARKED 2026-12-02 by user order.** `CLIPBOARD.TXT` disk interop, which needs
  a decision about where to write it. Line-mode copy and the `Ctrl+Ins` binding are the open items above.
* **MARKIT-vs-`EDIT.COM` snappiness** — not measured. `EDIT.COM` runs in the `dos622-test` container (MS-DOS
  6.22) and typed keys reach it reliably there; the keystroke-rate comparison itself still needs a VM.
### Theming — deployed in build 25 (2026-12-03)
  Four surfaces `sfBody / sfChrome / sfDialog / sfStatus` + `DimInk`, each an `fg`/`bg` **nibble** pair in
  `Ink[]`; **`RefreshTheme` is the only code in the program that produces an attribute byte** (`aX` normal,
  `iX` inverse = selection / focus / frame glyphs / armed caption, `bX` invisible erase). Draw code reads the
  derived bytes and must never compute one. `bX` is *derived*, which is what removes the `AT_BG=$00`
  black-hole class of bug (any non-black background left black patches wherever a cell was erased).
* **`TTheme` table + `Options > Display`, applied live.** A theme is the whole colour answer for one adapter
  class — the user picks a NAME and every surface follows, so no combination can be chosen that was never
  designed together. **`Options > Display` is a window, not a flyout** (user's call): Tabs is a number, a
  theme recolours the screen. Focus walks list → OK → Cancel on Tab, ←/→ walk too, **Up/Down move the theme
  cursor and apply it immediately** — the editor behind the window is the preview, which is the only honest
  preview of a theme — and **Esc/Cancel restores the theme the window was opened with** (a saved `orig`, not
  `ThemeIndex`, which the preview has already overwritten).
* **Nine themes: `Dark`, `Blue`, `Light`, `Red`, `Pink`, `Terminal`, `Spring`, `Autumn`, `Winter`.**
  The last six are the user's own designs (2026-12-03), all **colour-only field themes** — each says
  something by tinting the page, and on MDA a bg nibble is only lit or dark, so each would decode as
  plain white-on-black and look broken rather than different. They set no bg nibble above `$07`, so
  nothing blinks. **`Winter`'s inverse chrome/dialog/status byte is `$71`** (foreground RGB `001`), so it
  carries the same second, independent reason to stay off mono that `Blue` does. `dimMono` is recorded on
  them but never read — `ApplyTheme` only takes it on a mono display, where they are never listable.
  `Dark` is the old hard-coded screen and is the one theme on all
  four classes — it is "the mono theme shipped on colour" (user). `Blue` is colour-only: on MDA a bg nibble of
  `$01` is not reverse video, so a "blue page" would decode as ordinary white-on-black and look broken rather
  than different. **`Light` is mono-only**: black ink on a lit field for the document, mid green ink on black
  for the chrome and status bar, bright green ink on black for dialogs. **No "gray"** (user) — the measured
  target has three levels, not the four the IBM write-ups describe, and a grey-on-grey theme is not one of the
  things they buy.
  Mono shows `{Dark, Light}` (2 entries), colour shows `{Dark, Blue, Red, Pink, Terminal, Spring, Autumn,
  Winter}` (8) — **a theme never appears on a class it was not designed for**, which is how `EDIT.COM` does
  it (user). **The Display window's box is sized from `ThemeCount` and then centred** — the old fixed
  `BT`/`BB` were designed around two entries and eight ran the list straight out through the buttons. Two
  entries still land on exactly the rows they always did (box 7–18, measured); eight give 3–20 (measured).
  **`DefaultThemeIndex` picks the default by display class** — **Dark on mono, Blue on colour** (user,
  2026-12-03) — and is the only caller that may name a theme index. It asks the table whether `Blue` is
  listable rather than testing `IsMono`, so the default cannot drift from the sets; `Dark` is on every class,
  so the fallback can never land on a hidden theme.
* **⚠ MDA has exactly ONE lit field, so "black ink on green" can be spent on exactly ONE surface.** Dark
  spends it on the chrome; Light spends it on the document, so Light's chrome must separate by **ink**, not by
  field. This is the answer to "why can Dark use two shades but Light can't" — both themes use both fields
  (black + the one green field), they just assign them to opposite surfaces. A **"dim green field" is
  unconstructible**, not merely unsupported: the background has no intensity bit (bit 7, where it would live,
  is BLINK), so background is on or off and never half-on — and dithering cannot rescue it either, because
  black ink requires that cell's field to be lit and a dithered cell is not lit. Hierarchy on mono comes from
  **ink level vs field, never from two fields.**
* **`Light` uses all three measured levels**: `$70` black-on-lit-field body, `$07` mid ink for the chrome and
  status bar, `$0F` bright ink for dialogs (they pop off the paper rather than match the bars). Chrome and
  status were **`$0F` first and the user moved them down to `$07`** — softer bars. Both inverse to **`$70`, not
  `$F0`** — see `InvOf` below.
  **Accepted cost, and it is real:** with the chrome at mid ink there is **nothing dimmer left on a black
  field** — `$08` is non-display, i.e. invisible text — so `Light`'s `dimMono` is `$07`, deliberately
  **identical to the chrome ink**, and its disabled menu items read as normal rather than dim. Degrading to
  normal is the correct fallback; degrading to invisible is not. `dimMono` is `$07` and not the usual `$78`
  because dim here sits on a **black** field, where `$78`'s lit field would light up a whole menu row.
  **A theme's `dimMono` is only valid for the field its own chrome sits on** — and a theme whose chrome sits on
  a black field at mid ink simply has no dim available.
* **Theme visibility is a per-row `onKinds: set of TVideoKind` keyed by the measured `VideoKind` — NOT a
  prefix of the table.** The visible sets are mono `{Dark, Light}` and CGA/EGA/VGA `{Dark, Blue}` — disjoint
  where a theme is class-specific, which is the point: the next theme need not be either "everywhere" or
  "colour-only" (EGA+VGA-only, or mono+VGA, are both expressible) and a prefix mechanism would force it to be.
  Consequences:
  **`ThemeCount` is a COUNT, not a table bound** (never compare a theme index against it); the table is sparse
  and the list dense, so anything walking the list goes through **`ThemeIndexAt`/`ThemeSlotOf`/`ThemeStep`**,
  never a raw index; `ApplyTheme` validates with `ThemeVisible`, not a range check. **Table order is free.**
  `High(TThemes)` is the only valid table bound, and no consumer may hardcode an index.
* **⚠ `VideoKind` must be set before the first `ApplyTheme`.** `SetTextPalette` applies a theme part-way
  through `InitVideo`, long before the measured kind is assigned, and `VideoKind` defaults to `vkMono` —
  gating on that stale value would hide the colour themes from a colour machine and clamp its default to
  `Dark`. `SetTextPalette` therefore sets a provisional kind from the mode actually chosen (`vkCga` for a
  colour path), and `InitVideo` refines it after `VerifyBuffer`, re-applying the default only if the theme on
  screen became unlistable. A latent hazard of the same shape existed under the old `IsMono` gate.
* **Verified on target across the display classes** (container, using `[dosbox] machine=` — see
  `docs/harness-dosbox.md`; the section fix makes the container a three-class testbed for the first time):
  **`machine=hercules` lists `Dark` only — a ONE-entry list — and `machine=cga` lists `Dark`, `Blue`.** The
  list box sizes itself to the entries either way (measured: box rows 10–12 with the single entry on row 11 in
  mono; rows 10–13 for two entries on CGA), and five Up/Down presses on the one-entry mono list stay on `Dark`
  — no blank row, no wrap, no hang. CGA's About reads `[CGA]` and its default is **Blue, not clamped to Dark**
  — attribute plane measured: body entirely `$11`, no bit-7 byte and no `$01` anywhere in the 4000-byte page.
  Default (`svga_s3`) lists both themes.
* **Mono themes verified on the attribute plane, not by eye** `[MEAS 2026-12-03]` (container, `[dosbox]
  machine=hercules`, reading `0xB000` — the container cannot *render* mono but it can read the bytes the app
  emits, which is the right instrument for an erase-byte question):
  **`Light` = `$70` 1830 cells + `$07` 170, no `$77`, no bit-7 byte, no `$01`** — and every one of the 21 body
  rows is **100% `$70`**, so the paper is continuous: no black to the right of short lines, no black below the
  document, lit title row, lit scrollbar row. Menu and status rows are all `$07`; the title row is paper with a
  `$07` filename notch. With the Options flyout open the page is `$70`/`$07`/**`$0F`** — dialogs confirmed to
  render in bright ink, so all three levels are genuinely in use on one screen. **`Dark` on mono is byte-identical between the pre-change and post-change binaries**
  (`cmp` of the full 4000-byte page, same file, same `/M` flag) — the erase-byte rewrite provably moves nothing
  on a shipped theme. On colour, `Blue` remains the default (`$17` text on `$11` erase, status `$30`) and
  **`Light` does not appear in the list** — `{Dark, Blue}` only.
  Cost of the third theme: **+56 B EXE, +24 B DGROUP** (`0x9A0A` → `0x9A22`), both arms built fresh in private
  dirs with identical flags and md5-verified sources.
* **Every theme carries `dim` AND `dimMono`.** Mono can only dim *inside a bright field* (`$78` = reverse
  video + fg intensity is the only below-normal level MDA has); on a theme whose dialog field is dark, `$08`
  there is fg `000` = **non-display = invisible text**, so `dimMono` exists to degrade to normal rather than to
  invisible. A theme with a dark dialog field must never ship a `dimMono` written for a bright one.
* **On MDA a bright field requires foreground RGB `000`** — IBM's four-decoding table (`bg 111` + `fg 000` =
  Reverse Video) and the hardware-tested restatement agree, and its reachable-pair table lists no "bright ink on
  a bright field" row at all. So **`$70` is paper** (black ink on a lit field — what MS-DOS Edit shows on MDA)
  and **`$77` is white on BLACK**, not white-on-white as IBM's "any other code" line suggests. (The "`77h`
  displays as solid green" claim in circulation is from the **3270 PC clone** section of the same notes,
  not MDA.)
  **The erase byte is therefore display-class dependent** (`RefreshTheme`): mono takes `$70` for a lit body and
  `$00` for a dark one, colour keeps `fg := bg`. It cannot be one formula for both, because `bBody` is no rare
  corner — `RenderTextRows` clears **the whole visible width of every dirty row** to it before painting text over
  the top, and the tail rows, the title row and the horizontal-scrollbar row are `FillRect(..., 32, bBody)`.
  **The caveat that must keep being true: no byte can both light the field and refuse to draw ink, so mono's
  `$70` erase is invisible ONLY because every `bBody` write is a space** (`FillRect`/`ClearShadow` write
  `Ch := 32` alongside it — verified, never paired with a glyph). That is a weaker guarantee than CGA's
  `fg = bg`, which is invisible under any glyph: **never pair `bBody` with a character, and never use `$F0` —
  same field, but it blinks.**
  **Measured on the mono VM `[MEAS 2026-12-03]`: a lit field has exactly ONE level — `$70` and `$F0`
  are pixel-identical (`rgb(57,255,96)`, luminance delta `0.0`) — so blink-disable at `3B8h` is neither wanted
  nor needed: `$70` is already the brightest field the adapter gives.** `MS Edit` also draws a *bright* menu bar
  with a *dark* filename notch, which needs two chrome surfaces — the theme model has one, so a paper theme
  inverts the whole chrome row instead.
* **`InvOf` is what makes a bright-ink theme safe to ship.** Inverting an ink pair moves the ink nibble into the
  field position, and **bit 7 there is BLINK, not brightness** — so the naive inverse of `$0F` chrome is a
  blinking `$F0`. `InvOf` masks bit 7 off the promoted nibble, which lands on `$70` (black ink on a lit field):
  the highlight we actually want. This makes "nothing ever blinks" **structural** rather than table discipline,
  and it is a no-op for every ink nibble `$07` or below, so no earlier theme moves. Any future surface that
  wants bright ink must go through `InvOf`, not hand-derive its inverse.
* **Scrollbars copy EDIT's bar, measured off `EDIT.COM`'s video RAM: the thumb has no glyph.** Track =
  `$B0` LIGHT SHADING in the surface's normal attr (`aBody`); thumb = **one space carrying the inverse attr**
  (`iBody`), one row / one column, marking **position** rather than extent — `scroll × (track−1) ÷
  (total − visible)`, clamped inside the arrows, at the track head when the content fits (as EDIT is on an
  empty file). No proportional-length thumb and no `G_THUMB` constant. **The scrollbar arrows are EDIT's
  thin `$18 ↑ $19 ↓ $1A → $1B ←`**; the solid triangle `$10` survives only as `G_PTR`, the Options submenu
  pointer, which is a different sign ("this opens", not "scroll") and must not be conflated with the arrows.
  Verified on the attribute plane at head, tail and mid-scroll (Blue: track `$17`, thumb `$71`): cell-for-cell
  identical to EDIT's bar geometry, arrows and corner cells included.
* **Table invariants, both from the attribute layout the four adapters share:** every `bg` nibble stays 0–7 so
  **bit 7 is never set and nothing blinks** on CGA/EGA/VGA (no blink-disable needed anywhere), and no theme may
  emit a byte whose **foreground RGB is `001`** — that is the underline case.
  **⚠ The invariant used to be written as "never emit `$01`", which is too narrow.** On hardware MDA the
  underline fires on foreground RGB `001` **whatever the background** — `$11`, `$21`, `$71`, `$79` all underline
  — and it is a coloured glyph on CGA instead, which is the divergence the rule exists to prevent. Testing the
  whole byte against `$01` would have passed `Blue`, whose derived selection byte is **`$71`** and whose
  invisible-erase byte is **`$11`**: on mono those underline wherever they paint, including across everything
  the erase byte clears. `Blue` is already excluded from mono by `onKinds`, so nothing shipped is affected, but
  this is a second, independent reason it must stay excluded.
  Re-measured on the current three-theme table: no bit-7 byte and no `fg RGB 001` byte anywhere in the CGA page.
* **`ApplyTheme` is the only writer of `Ink`/`DimInk`** and must force `FullRedraw` + `ChromeStaticOk := False`
  **+ `MarkAllDirty`** — a theme change rewrites every attribute byte, so the Shadow mirror is stale too, and
  without `MarkAllDirty` the document keeps its old colours and only the frame changes.
* **Verified on target** (container, `/C` and `/M`): `Dark` reproduces the deployed build 24 screen
  **byte-identically** across the whole 4000-byte video page (chars *and* attributes) — re-proved against a
  build from `HEAD`, which reproduced 171,822 B exactly. With the per-class default in place, `/C` opens
  **Blue** (attribute plane measured: `$17` body ink, `$11` blank body cells, `$70` chrome, `$30` status) and
  `/M` opens **Dark** (`$00/$07/$70` only); no bit-7 byte and no `$01` in either. Esc restores the theme the
  window was opened with. Gates green: **652/652**, corpus
  **IDENTICAL** to golden, `undo_test` 109/109, `ls_test` 61/61, `punct_test` OK, comparison warnings 0.
* **Deployed size (build 25**, nine-theme table, thin arrows): **175,668 B EXE, DGROUP `0x9AA8` = 39,592 B**
  (25,944 B headroom under the 64 KB segment limit). Re-measure whole — sizes do not add up linearly.
* **Still open:** the table is keyed by `VideoKind` **for visibility only** — every theme's *ink values* are
  still one CGA-legal set shared by all four classes, so per-`VideoKind` palettes (and the EGA/VGA
  palette-redefinition work) are unstarted. **`Blue`'s palette was the agent's design**; the user has since
  made it the colour default, so it stands unless replaced. Theme is **not persisted** (no `.ini`).
  **Do not assume EGA/VGA give more text colours.** In 80×25 text every adapter shows 16 at once; CGA's 16 are
  fixed RGBI, EGA picks its 16 from 64 hardware colours (`[OA2]` "16 of 64 colors", attribute controller at
  `3C0h`) and VGA's palette is redefinable too — so an EGA-vs-VGA split buys a *redefinable* palette and
  43/50-row text, never more simultaneous colours. WYSIWYG view, find/replace and `Save options` still wait on
  the `.ini`.
* **Designing new themes:** `tools/themelab/index.html` is an offline interactive lab that previews the
  **colour display only** — the MDA decoder, *View as* switch and mono presets were torn out on 2026-12-03;
  the measured mono facts live in the `SWATCH` bullet above and the git history. It draws the real 80×25
  window (geometry, glyphs, menu columns and dialog boxes transcribed from `dos/markit.pas` — keep the
  transcription current when the app's chrome changes) and exports **paste-ready `TThemes` rows**.
  **`BUILTIN` must mirror `TThemes` ROW FOR ROW, in table order** — the whole-array export is meant to be
  pasted straight back over `TThemes`, so a row missing in the lab is a row silently DELETED from the app;
  that is why the lab still carries the mono-only `Light` row and passes every row's `dimMono` through the
  export untouched even though it neither edits nor previews it. The mirror is verified by **parsing both
  sides and diffing** (rows, order, values) after any edit to either. `onKinds` round-trips per row and table
  order is free (no sort). "Copy colours to clipboard" emits the plain-text nibble summary for chat; the
  library stores rows under `markit-theme-lab-v2` and migrates v1 `needsColor` on read. A design aid, not a
  build input — no gate covers it; the mirror diff is a scratchpad harness, not CI.

### Deferred — needs a fresh decision before any work
* **Scrollbars on/off option** (user intent, not yet ordered as work). EDIT shows the right-hand vertical
  border **only when the scrollbars are switched off**; with them on the text runs into the scrollbar column
  and there is no right border at all. Our frame matches EDIT's scrollbar-ON case, so this is the missing
  other half: turning scrollbars off has to bring the right vertical back at `FRAME_RCOL` and give the text
  area its own right edge. **The scrollbar-off geometry has never been cell-measured** — measure it first.
* **T20 export progress** — one pass over a document that already fits conventional RAM, no measured slow
  phase: a progress bar is not justified.
* **Size levers, measured 2026-12-02** (map-aggregated on the deployed build, 171,822 B / DGROUP 39,016 B);
  none ordered yet. `RunBench`
  (the `/B` startup benchmark, dev-only) = **−705 B EXE**. `RealBuf` = **−4,000 B DGROUP**, but the flush diff
  would then read video memory per cell instead of a RAM mirror — a latency risk, and DGROUP headroom is
  26,520 B, so it is not needed. **Dead source is not a size lever:** smartlinking already drops 8,840
  sections, so unreachable code costs 0 B. DGROUP is 42% entity blob (16,480 B, already v3 prefix-compressed
  at ~7.8 B/entity — the only lever is dropping entities, which stays declined) and 21% the two video buffers.
  The FPC RTL is 34,813 B of CODE (24%) and is long strings + heap + exception tables, not features; the only
  lever there is abandoning managed strings, which walks into the T1 fault family. `uses Dos` costs 47 B.
  Still unmeasured from the old T16 list: fixed buffers for the remaining per-char appends, table-driving
  `HtmlBlockType`, collapsing repeated set expressions, dynamic→fixed/linked arrays (~1.7 KB, but it changes
  RAM behaviour, so it is its own decision).
  **From the mouse work: collapse the ~11 `FillChar`+`Intr($33)` call sites into one helper (est. 0.5–0.9 KB)**
  — **PARKED 2026-12-03 by user order**, to be taken up inside a thorough optimisation pass rather than
  piecemeal. Unmeasured estimate, so it enters that pass as a candidate, not a number.
* **Document ceiling** — `MaxDocBytes` is 32,767 bytes on the 16-bit build (`TODO(buffer-pooling)`,
  `dos/markit.pas`); deferred as unlikely to block an alpha/beta and may fall out of feature work. The real
  ceiling is the engine's **per-line arrays**, not the front-end's storage.

**Heap capacity, measured — gates any future heap-hungry feature.** With a document loaded MARKIT's own heap
has `MemAvail` 415,448 / `MaxAvail` 410,124 (SAMPLE.MD) and 378,192 / 345,812 (a 32 KB document); a single
`GetMem` of 8/16/24/32/48 KB each succeeds and 12 × 16 KB can be held at once, so the heap is **not** one 64 KB
segment. Baseline and caveats: `tools/vmprobes/memprobe.pas` header.

### DECLINED or CLOSED — do not re-open
**T17** hand-rolled command line (quoting changes; PSP format needs a primary source) · **T18** closed size-audit
items, `-G*` (fails on i8086), UPX (RAM unchanged, unverified for 16-bit MZ) · **T24** · **T5** `bothfull`
(invalid on target) · **T6** `-O2 -Os` hardware debt (retired) · **Batch 6a** block I/O · **Batch 7b** aliases
· **container housekeeping** — binding `dosbox-test`'s port 8386 to `127.0.0.1`, and an in-repo Dockerfile
baseline: both dropped by user order, since nothing depends on either and the port fix could only be done by
recreating the container that holds the compiler, DOSBox and every harness script. Facts so they stay settled:
8386 **is** published on `0.0.0.0` (reachable only while DOSBox is up; VNC 5900 is not), and the container is an
ad-hoc COW checkpoint with no rebuild path — `container commit` fails on it (`could not read block`) and there
is no container builder on this host · shrinking the **2,125-entity** table
(CommonMark §2.5 defines the set by reference to HTML5 entities and the suite exercises 17 of the 2,125
names, so a subset stays 652/652 green while failing conformance; user order: it stays) · **Batch 6b** flat
line storage — **rejected on target: a 63× keystroke regression** (11.0 → 691.7 ms); a mid-document edit is
O(document bytes) and undo/redo gets no cheaper (inverse edit O(line) with `Lines[]`, O(document) flat).
`core/linestore.pas` is dormant, tested, unused, on branch `bionic/linestore-switch` — do not land as-is.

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
**The trigger is MEDIA, not the drive number** `[MEAS 2026-12-03, real BIOS, DOS 3.30, driven through DOS's own
36h caller CHKDSK]`: a **valid drive with no diskette** raises **INT 24h** ("Not ready error reading drive B /
Abort, Retry, Fail?"); a **formatted diskette holding zero files** answers cleanly on both machines
(DOS 3.30/MDA → `1457664 bytes available`, no prompt; DOS 6.22/VGA likewise), so the old phrase
"present-but-empty" meant an empty **drive**, not an empty **disk**. **The `msdos-programming` skill is not
contradicted after all** — its `FFFF`-with-no-`INT 24h` return is for an **invalid drive number** (correct and
multi-sourced: MS-DOS PR 3.3, RBIL, R. Brown's book); a valid drive with no media is a different case, which
RBIL/PR leave silent. **One thing still unreproduced:** the original app-side failure read **"General Failure
error reading drive A"**, a *different* INT 24h code from the "Not ready" that no-media produces, and neither
condition reproduces it through DOS's own callers — if it ever returns, capture the INT 24h **error code and
drive number** rather than assuming the cause. Rely on the mechanism the skill already cites: answering 36h
needs the BPB, which means reading the disk, which is exactly what prompts. **INT 21h/32h rejected** (reads the
disk to update the DPB, and returns `FFh` for **network** drives, so it would hide them). **INT 21h/0Eh rejected** (DOS 3.0+ returns the greatest of 5 /
`LASTDRIVE` / drives present — it invents letters). **What works:** **INT 11h** diskette count (bits 7–6 =
count−1, only when bit 0 is set — the AT-era encoding uses bits 1–0; both agree on all four VMs) + **INT
13h/08h** on `80h`/`81h` through `DrivePresent` (reset + params, the proven-safe probe) + always the current
drive. **DOSBox's equipment word depends on whether a floppy is mounted** — `0xD426` (bit 0 clear = "no
diskettes") unmounted, `0xD467` (AL bits 7–6 = 1 ⇒ 2 diskettes) with one mounted — so a container drive list
can come out right **for the wrong reason**; check the equipment word before trusting it.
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
- **Modifier keys CAN be injected in the container.** `/input/sequence` takes raw press/release events for
  **106 `KBD_` names** including `KBD_leftshift/leftctrl/leftalt`, and `/root/doskey.py` composes
  `shift+tab`/`ctrl+c`/`alt+x`. Measured in `dosbox-test` (DOS 3.30) with `tools/vmprobes/keydump.pas`, 21 sent
  / 20 logged (95%), and 13 Alt sends all HTTP 200 with the app alive throughout:
  `Shift+Tab` = AL `$00`, scan `$0F`, `f17 $02` · Shift+Up/Dn/Lf/Rt/Home/End = AL `$00`, scan
  `48/50/4B/4D/47/4F`, `f17 $02` · Ctrl+Z/Y/X/C/V = `$1A/$19/$18/$03/$16`, scan `2C/15/2D/2E/2F`, `f17 $04`
  · Alt+letter = AL `$00` + letter scan, `f17 $08`. ⇒ **Selection keys, the clipboard/undo bindings and the
  whole menu contract are container-testable.**
- **Re-confirmed on a real BIOS `[MEAS 2026-12-03]`** (`tools/vmprobes/keydump.pas`, log written to the floppy
  and read back with mtools — never OCR'd): Tab `AL=$09 sc=$0F` · Shift+Tab `AL=$00 sc=$0F f17=$02` · plain
  arrows/Home/End `sc 4B/4D/48/50/47/4F f17=$00` · `Ctrl+Z/Y/X/C/V` = `1A/19/18/03/16`, scans
  `2C/15/2D/2E/2F` · Alt+letter `AL=$00` + the letter's scan. **Ins and Shift+Ins are indistinguishable**
  (`AL=$00 sc=$53`, `f17=$00` for both) — the BIOS reports no shift for Ins, so a Shift+Ins binding cannot be
  distinguished from plain Ins by the record alone. **The `f17` flag byte is unreliable from injection, in both
  directions:** `Ctrl+V` read `f17=$04` on one machine and `$00` on the other, `Alt+F`/`Alt+H` arrived with
  `f17=$00` twice out of three sends yet `Alt+E` carried `$08`, and `Ctrl+Z` has been seen with `$00` — the
  `AL`/scan pair is the only dependable half, which is what the app matches on. **`0040:26` is inside the
  keyboard ring buffer** (`0040:1E..3F`), not a flag byte: `keydump`'s `f26` column merely tracked the last
  word written there, which is why "`0040:26` is unchanged by Ctrl-C" holds.
- **⚠ Sample `0040:17` at the right moment.** `Ctrl+Ins` reads `$84` *before* `Intr()` and `$02` *after*, and
  `NextKey` samples **after**, so for an extended key carrying a modifier the AFTER sample can lose it.
  Harmless for Ctrl+letter (AL carries it) and Shift+arrows (`$02` in all six) — which is exactly why
  `Shift+Del` and `Shift+Ins` work while `Ctrl+Ins` reaches nothing. **Never bind a new key on a
  post-`Intr()` Ctrl sample without measuring it.**
- **Fallback if injection ever does wedge: stuff the keyboard from inside the guest.** Poke `0040:17` for the
  modifier state and write `(AL,scan)` pairs into the BIOS ring at `0040:1E`, bumping the tail at `0040:1C`
  — INT 16h then returns exactly the chosen record, with no HTTP, no drops, no wedge.
- **Never call something a hang without a control build in the same boot**, and never believe a 0-byte
  guest-written file: DOSBox flushes guest writes only on a graceful exit (**SIGTERM, never SIGKILL first**).
- **Never "fix" display attributes to look right in DOSBox** — it does not reproduce adapter rendering and
  doing that has broken real hardware. Display ground truth = a real 86Box VM.
- **The container is a mouse + wheel testbed** `[MEAS 2026-12-03]`: pointer motion, clicks and wheel
  deltas reach a guest driver over **both** XTEST and REST `/input/sequence`, measured A/B against a
  no-injection control in one boot (injected `moved=Y x=104..632 y=24..192 presses=2/0 maxwhl=1` vs
  control `moved=N x=104..104 y=24..24 presses=0/0`). Driver stack, REST schema and the `CTMOUSE /O` wheel
  requirement: Mouse section of `docs/harness-dosbox.md`. **An 86Box VM is the opposite case — synthetic
  pointer events never reach a guest there, even with capture active** `[MEAS 2026-12-03]`, while keystroke
  injection into the same VM works fine — so on-target mouse behaviour is a **hand test**.
- **⚠ INT 33h probes destroy what they measure.** `AX=0000` is a **reset** (zeroes counters, recentres,
  restores the default cursor range); `AX=000C` sets the position; and **`AX=0007`/`AX=0008` are the
  cursor-range WRITES, not reads** (RBIL `M-330007`/`08`, MS Mouse PR functions 7/8, CTMOUSE `hrange_07`/
  `vrange_08`) — `tools/vmprobes/mchk7.pas` calls both with `CX=DX=0`, so it clamps the driver cursor to
  `(0,0)` and can then never see motion, which is exactly the signature it then reports. **Use
  `tools/vmprobes/mprobe.pas`** (`MPROBE [log] [N]`; `N` mode writes nothing at all). Read-only evidence:
  `AX=0003` (position / buttons / wheel), `0005`/`0006` (press / release counts), `000B` (mickeys —
  **unreliable**, reads 0 on MS 9.01 while the position moves), `0011` (wheel capability), `0026` (max
  coords ⇒ cell size). **Never accept a changed mutable field as evidence of motion unless the probe
  provably did not write it.**
- **⚠ Our mono target renders `$07` and `$70` at DIFFERENT luminances — measure the pixels, do not read the
  IBM table.** Pixel-measured from a user capture of the mono VM (2026-12-02): a space at `$70` (menu bar,
  status bar, open-menu field) is `rgb(13,193,46)`; a glyph **or a solid `█`** at `$07` (body text, both
  scrollbars) is `rgb(3,148,22)` — **body text is 23% dimmer than the UI field**. Both samples are
  100%-coverage cells, so coverage/anti-aliasing cannot explain the gap. IBM's table and the
  `pc-video-adapters` skill both say normal foreground = 2/3 and reverse background = 2/3, i.e. **equal** —
  **the table does not predict our accepted target, so do not reason from it.** **Levels beyond `$07`/`$70` in
  86Box mono are UNMEASURED** → `ATTRSWATCH`, under Batch 9 parked.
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
