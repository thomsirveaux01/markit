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
  INT 16h, so `03h` never passes through DOS and nothing latches. **⇒ Ctrl-C is safe to bind to Copy** —
  measured on DOS 3.30 and **re-confirmed on both real BIOSes `[MEAS 2026-12-03]`**: after consuming Ctrl-C
  with INT 16h, an `INT 21h AH=40h` write survived on every pass, with break-check as-found (flag `00`) and
  with it **forced ON**, INT 23h still on the DOS default handler. Ctrl-C sets `0040:18` bit 0, while bit 7
  (`$80`) is the Ctrl-**Break** bit plain Ctrl-C does not set; `0040:26` is **unchanged** by Ctrl-C (the "BIOS
  latches Ctrl-C there" premise is false — it is inside the keyboard ring). Ctrl-Break stays the abort (INT
  1Bh, the one hook) and is unmeasurable here: this host has no Pause key, so the break sequence cannot be
  injected by any route.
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

**Deployed: build 25** (`APP_BUILD`, `dos/markit.pas`), deployed 2026-12-03 to `markit35.DSK`: **175,668 B**,
DGROUP `0x9AA8` = **39,592 B** (25,944 B headroom under the 64 KB segment limit), stack `0x2000`, against the
512 KB ceiling; built with the recipe in `docs/harness-dosbox.md` as written, `-O2 -Os -Xm` included — so a
link map exists for this binary if a crash address ever needs symbolising. Gates green on its source:
conformance **652/652**, differential corpus **IDENTICAL** to golden, `undo_test` **109/109**, `ls_test`
**61/61**, `punct_test` OK; comparison-warning gate at zero, total warnings the 3 deliberate
`NEW`/`DISPOSE`-for-objects hints. Carries the theming engine, the Display window, the Edit menu + undo tape,
the Tabs dialog and the EDIT-style scrollbars. `APP_BUILD` moves only on the user's explicit word.

**The working tree is AHEAD of the deployed floppy:** the mouse work committed since the build-25 deploy is in
git but **not on `markit35.DSK`**. A deploy needs the user's explicit word; a test-floppy refresh is not a
deploy.

**Sizes do not add up linearly:** re-measure whole, never sum deltas. One item at a time, each approved
separately.

**Everything listed below is NOT done.**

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
  on the heap, never in DGROUP** (worst case 2 B × 32,767 lines = 64 KB vs ~25.8 KB DGROUP headroom).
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
* **Mouse support — text area, chrome, the file browser and the prompt dialogs built (working tree, NOT
  deployed); only the Display window is left.** Built and container-verified: the INT 33h core (IVT vector
  judged before any call; `AX=0000` reset, then the pre-reset position restored with `AX=0004`), text-area
  click, drag-select, double-click **word select**, drag auto-scroll at the top/bottom text rows, and **wheel**
  on both injection paths. Events ride the existing keyboard dispatcher as one synthetic record (`KEY_MOUSE`), polled **only
  from `NextKey`'s idle loop**, so typing pays zero INT 33h calls. **Every hit box is the same arithmetic as
  the draw code that paints it, kept side by side rather than shared** — the mirroring `PlaceCaretAtCell`
  already does for `DrawTextArea` — so a title-width change must be reflected in both; `TAB_FLY_W` is a shared
  constant precisely because the painted and the hit-tested flyout must be one box. **A view moved by the
  mouse carries the caret with it** (`SetVScroll`/`SetHByte`): `UpdateScroll` runs after every event and snaps
  the scroll back to keep the caret visible, so a view change that leaves the caret behind is silently undone
  (`WheelScroll` still keeps its own copy of that caret-carry — deduping it is a candidate for the
  optimisation pass). A click clear of every box **dismisses an open menu outright** rather than walking back
  to the armed bar the way `Esc` does, and that dismissing click is **consumed**; a popdown row commits on the
  **PRESS**, so a drag across an item cannot run it twice. **There is no timer, so holding a scrollbar arrow
  perfectly still does nothing** (EDIT keeps scrolling while held) — `ME_DRAG` fires once per motion, so
  jiggling a held button does scroll.
  **The browser is MODAL and the mouse must respect that:** a click outside its box is ignored, not a
  dismissal, and a click on the menu bar while it is open opens no menu (both measured). A list row takes
  focus on a PRESS and a DRAG, and a **double-click runs it** — file opens (or lands in the name field in
  Save/Export mode), directory descends, `..` goes up, `~X~` switches drive. A click on the File Name field
  focuses it; it only appends, so a click cannot place a caret inside it. Because a **click can close the
  browser, the post-browser aftermath lives in one `ApplyBrowserResult`** taken out of the main loop and
  called from both paths — a mouse must never take a different route from `Enter`. `AskYesNoCancel` answers
  from a button PRESS on row 13 and ignores a press anywhere else. Help and About close on **any** click,
  mirroring `HandleDialogKey`'s "any key", which also leaves no box geometry to drift out of step with Draw.
  **`MousePressTick` is reset on entering and leaving the browser and on entering `AskYesNoCancel`**, or a
  click in one layer pairs with a click in another and fires a phantom double-click.
  Whole-build cost: **182,060 B / DGROUP `0x9B4C` 39,756 B** (25,780 B headroom) against the deployed
  175,668 B. **Remaining:** the **Display window** (`ShowDisplayDialog`) takes no mouse input yet — a
  `KEY_MOUSE` record reaches its `case KeyScan of` and matches no branch, so it is ignored harmlessly, not
  mis-handled (all three `NextKey` call sites audited for exactly this). The wheel does not scroll the
  browser's lists. Right button stays **unclaimed** (EDIT gives it context help). On-target behaviour is a
  **hand test** — 86Box never receives synthetic pointer events.
  **Container mouse harness:** `tools/container/absmove.py` is the closed-loop absolute pointer mover
  (`xmouse.py abs` does not move a DOS pointer at all, and a big single relative move is clipped), and
  `tools/container/aruns.py` prints attribute runs — **the "inverse == bit 7" test is blind here**, because a
  dialog field of `$70` has inverse `$07`, so a selected row shows no bit 7 at all. Verify selection by the
  before/after differential on the same row, never off an absolute attribute.
* **The browser's `Help` button does nothing, from the keyboard as much as from the mouse** — `BrowserEnter`
  has no `case 5`, so focusing it and pressing Enter is a no-op; a click sets `BFocus := 5` (the caption
  correctly draws active) and then hits the same no-op. Measured in the container 2026-12-04. Needs a
  decision: wire it to the Help screen, or drop the button. The mouse deliberately mirrors the keyboard here
  rather than inventing behaviour the keyboard does not have.
* **`Ctrl+Ins` is unbound and the mechanism is still open.** Measured twice on two boots: it is delivered (the
  BIOS ring head advances) and does **nothing** — it reaches neither branch of the scan `$52` case. `keydump`
  reads the record as correct (`AL=$00`, `sc=$52`) but the post-`Intr()` `0040:17` sample goes `84`→`02` —
  Ctrl gone, a shift bit present. **That is a correct read, not a broken one:** the `Ptr()^` and
  `Mem[seg:ofs]` absolute-read idioms are proven by disassembly to emit the same far access through `ES`, so
  the hardware really does drop Ctrl from the flag byte by the time `Intr()` returns. **Derive nothing from the
  flag byte after `Intr()` — use the scan code.** **Line-mode copy** (Ctrl+Ins copying the current line, as
  EDIT.COM / FreeDOS EDIT do) is unbuilt for the same reason; character-wise copy with no selection refuses
  with `Nothing selected`. **A VM cannot close this:** `Ctrl+Ins` is not injectable from a Mac keyboard — it
  either vanishes or arrives as Ctrl+Backspace (`AL=$08`, `sc=$0E`), because fn+Delete+Ctrl is a macOS system
  combination. Closing it needs ring-stuffing or a hand session on a PC-layout keyboard.
* **`Shift+<arrow>` selection cannot be verified by injection on this host**, so an in-guest selection test
  cannot distinguish "the app ignored Shift" from "the injection lost Shift". Mechanism-tested both ways
  (`using shift down`, and an explicit shift make/break held around the arrow): Shift+F1 arrives as
  `sc=$54, f17=$02` and Shift+A as `AL=$41, f17=$02`, so the modifier IS delivered and the flag byte IS
  updated — but Shift+Left/Right/Up/Down arrive **byte-identical to the plain arrow** (`AL=$00`, scans
  `4B/4D/48/50`, `f17=$00`) in every sample on both VMs and both DOS versions. To verify selection on a VM,
  **stuff the ring instead** (`0040:17` + `(AL,scan)` at `0040:1E`, bump the tail at `0040:1C` — INT 16h then
  returns exactly the chosen record, with no HTTP, no drops, no wedge).
* **An `Esc` right after a disabled menu item is swallowed** — once "Not available yet" has been shown, the
  first `Esc` does nothing and a second is needed to back out. Reported from a hand session; not yet
  reproduced or root-caused.
* **Reconcile with the GFM engine work** — a separate agent is adding GFM support in another checkout; its
  changes and this repo's have to be merged when it finishes. Never build from the shared `/root/stage`.

### Batch 9 — the VM / hardware pass — **ACTIVE 2026-12-03: two agent VMs granted**
**Grant (user, 2026-12-03):** two VMs are ours — one **DOS 3.30 + MDA** (the only machine for DOS-3.3/mono
work) and one **DOS 6.22 + VGA** (much faster: the default for everything else). Launch and kill both at
will; **attach/remove floppy images is the ONLY other setting touchable**. **Names live with the user, not
here — ask which VMs are up.** The cycle-accurate 86Box agent VMs are the **accepted stand-in for hardware:
there are no physical machines**, and there is no known hang, so do not re-open that claim.
**Start cold:** read `docs/harness-86box.md` first — loop, capture trap, injection rules, **image budget**
and disk workflow are there; nothing below repeats them. **Verify what is actually in a VM's A: before
assuming** (the mono VM was hand-testing from `markit35.DSK`, not a mktest disk). `lsof -c 86Box` names the
image each running VM holds, which is also the check that an image is closed before anything writes it.
**A test floppy is a disposable artifact, not a record.** A refresh means: build `MARKIT.EXE` fresh from
source, then rebuild the image from scratch — `dd` + `mkfs.fat` + `mcopy`, never overwrite in place — and
**extract every existing file first**, because the fixtures with no entry in git (`ENT3.MD`, `BIG.MD`,
`U2049.MD`, `SEL.MD`) exist only on the disk. Staging recipe and fragmentation warning:
`docs/harness-dosbox.md`; manifest of what a staged disk holds: `docs/harness-86box.md`. **Refreshing A:
needs the user's word**, approved per build and never standing.
**What is on a disk is whatever the last staging put there — read the image, never an inventory.** Two facts
that do *not* expire: `EGAID.EXE` md5 `f03818ae…` is the correct-register probe, and **any EGAID from an
earlier disk asked the BIOS the wrong question, so its answers are worthless**. `README.TXT` is a hand-check
sheet **regenerated at every staging** — a stale README has already misled a session. **A guest test run can
truncate a file on the disk** (`SAMPLE.MD` was found at 0 bytes) — check the sizes back before handing a disk
over. **Compare the files, never the image hash:** a DOS-mounted image drifts from its mtools-written md5
because DOS updates FAT/dir access records while reading. Previous images are backed up locally in
`~/markit-floppy-backup/` (never in Dropbox).

**Open VM work:**
* **T21 on the CGA and EGA display classes** — those machines are not in the current grant, so their per-VM
  passes (open, Save, Save As, export, menu contract, Shift+Tab, exit) are owed whenever one is offered.
  Checklist under *T21*.
* **Rebuild + re-stage `HWPROBE`** — the binaries on the floppies predate `0859401` (blank `Hz=`, mislabeled
  `BDA_10_kbdlen`). Deferred by user order 2026-12-03.
* **`Ctrl-Break` is the one input residue still unverified** — this host has no Pause key, so the break
  sequence cannot be injected by any route here.
* **`CHKDSK` is on the DOS 3.3 machine but not reachable from `A:\>`** — `PATH` does not cover it, so run `c:`
  then `chkdsk a:`.

**Measured VM facts** — the video-detection ladder, the `AH=12h` selector trap, adapter labels,
`VerifyBuffer`, mono luminance, real-BIOS key encodings → `docs/harness-86box.md`.

### T21 — full-feature pre-deploy checklist
**Executed `[MEAS 2026-12-03]` on the two granted machines — DOS 3.30/MDA and DOS 6.22/VGA — every line below
passed on both.** **Per VM:** open from a cold prompt on each drive letter, from the command line and via the
Open browser, including a document on a drive other than the app's · plain Save and Save As, each
byte-compared against the native reference · HTML export byte-compared against the native reference · export
onto the document's own `.md` prompts `Overwrite <name>?` with **No** the default and the focused button, and
leaves the source byte-intact · video mode set and restored (re-read the mode from the guest after exit) · the
menu contract (bare Alt arms, ←/→, ↓ opens, Esc closes then disarms, `Alt+F`/`Alt+H`, F10) · Shift+Tab focus
walk · About reads the current `v0.1.0 build N` with the **measured adapter kind** and the credit lines · Save
As Dirs/Drives lists only the drives that exist (no phantom letters) · clean exit to a normal prompt with the
video mode restored. Plain Save round-trips faithfully: a Save made during testing differed from the source by
exactly the single stray newline that was in the buffer and nothing else.

### Parked — ready, no work without an order
* **Clipboard remainder (T33) — PARKED 2026-12-02 by user order.** `CLIPBOARD.TXT` disk interop, which needs
  a decision about where to write it. Line-mode copy and the `Ctrl+Ins` binding are the open items above.
* **MARKIT-vs-`EDIT.COM` snappiness** — not measured. `EDIT.COM` runs in the `dos622-test` container (MS-DOS
  6.22) and typed keys reach it reliably there; the keystroke-rate comparison itself still needs a VM.

### Theming — invariants a change must not break (in `dos/markit.pas`; the implementation is the code)
* Four surfaces `sfBody / sfChrome / sfDialog / sfStatus` + `DimInk`, each an `fg`/`bg` **nibble** pair in
  `Ink[]`. **`RefreshTheme` is the only code that produces an attribute byte** (`aX` normal, `iX` inverse =
  selection / focus / frame glyphs / armed caption, `bX` invisible erase); draw code reads the derived bytes
  and must never compute one. Deriving `bX` is what removes the `AT_BG=$00` black-hole class of bug.
  **`ApplyTheme` is the only writer of `Ink`/`DimInk`** and must force `FullRedraw` + `ChromeStaticOk := False`
  **+ `MarkAllDirty`** — a theme change rewrites every attribute byte, so the Shadow mirror is stale too.
* **Table invariants, both from the attribute layout the four adapters share:** every `bg` nibble stays 0–7 so
  **bit 7 is never set and nothing blinks** anywhere, and no theme may emit a byte whose **foreground RGB is
  `001`** — on hardware MDA that underlines **whatever the background** (`$11`, `$21`, `$71`, `$79` all
  underline), and on CGA it is a colour instead. Testing the whole byte against `$01` is too narrow: `Blue`'s
  derived selection byte is `$71` and its erase byte `$11`, both of which pass such a test and would underline
  all over a mono screen. `Blue` is excluded from mono by `onKinds` anyway; this is a second, independent
  reason it must stay excluded.
* **`InvOf` is what makes a bright-ink theme safe to ship.** Inverting an ink pair moves the ink nibble into
  the field position, where **bit 7 is BLINK, not brightness** — the naive inverse of `$0F` chrome is a
  blinking `$F0`. `InvOf` masks bit 7 off the promoted nibble, landing on `$70`, and is a no-op for ink
  nibbles `$07` or below. **Any future surface that wants bright ink goes through `InvOf`, never a
  hand-derived inverse.**
* **The erase byte is display-class dependent** (`RefreshTheme`): mono takes `$70` for a lit body, `$00` for a
  dark one; colour keeps `fg := bg`. One formula cannot serve both, because `bBody` is no rare corner —
  `RenderTextRows` clears the whole visible width of every dirty row to it before painting over the top, and
  the tail/title/horizontal-scrollbar rows are `FillRect(..., 32, bBody)`. **Mono's `$70` erase is invisible
  ONLY because every `bBody` write is a space (`FillRect`/`ClearShadow` write `Ch := 32` alongside it) —
  never pair `bBody` with a character, and never emit `$F0`:** same field, but it blinks.
* **Visibility is a per-row `onKinds: set of TVideoKind` keyed by the measured `VideoKind` — NOT a prefix of
  the table**, so a theme need not be either "everywhere" or "colour-only" (EGA+VGA-only, mono+VGA, are both
  expressible). Consequences: **`ThemeCount` is a COUNT, not a table bound** (never compare a theme index
  against it; `High(TThemes)` is the only valid bound); the table is sparse and the list dense, so anything
  walking the list goes through **`ThemeIndexAt`/`ThemeSlotOf`/`ThemeStep`**, never a raw index; `ApplyTheme`
  validates with `ThemeVisible`, not a range check; **table order is free** and no consumer may hardcode an
  index. **A theme never appears on a class it was not designed for** — how `EDIT.COM` does it.
* **⚠ `VideoKind` must be set before the first `ApplyTheme`.** `SetTextPalette` applies a theme part-way
  through `InitVideo`, before the measured kind is assigned, and `VideoKind` defaults to `vkMono` — gating on
  the stale value would hide the colour themes from a colour machine and clamp its default to `Dark`.
  `SetTextPalette` sets a provisional kind from the mode actually chosen (`vkCga` for a colour path);
  `InitVideo` refines it after `VerifyBuffer`, re-applying the default only if the theme on screen became
  unlistable.
* **`DefaultThemeIndex` is the only caller that may name a theme index**, and asks the table whether `Blue` is
  listable rather than testing `IsMono`, so the default cannot drift from the sets. **Mono `{Dark, Light}`;
  CGA/EGA/VGA `{Dark, Blue, Red, Pink, Terminal, Spring, Autumn, Winter}`** — **Dark on mono, Blue on colour**;
  `Dark` is the only theme on all four classes. The six user-designed themes are field themes setting no bg
  nibble above `$07`; on MDA a bg nibble is only lit or dark, so each would decode as plain white-on-black and
  look broken rather than different — and `Winter`'s inverse chrome byte is `$71`, so it carries the underline
  reason too. **No "gray" theme** (user). The Display window's box sizes from `ThemeCount` then centres.
* **A theme's `dimMono` is only valid for the field its own chrome sits on.** Mono can dim only *inside* a lit
  field (`$78` is MDA's only below-normal level); on a black field `$08` there is non-display. So `Light`,
  whose chrome sits on black at mid ink, has **no dim available**: its `dimMono` is `$07`, deliberately
  identical to its chrome ink, so disabled menu items read as normal. **Degrading to normal is the correct
  fallback; degrading to invisible is not.** Never ship a dark-dialog theme a `dimMono` written for a bright
  one. `dimMono` is read only on a mono display, so it is dead data on colour-only themes — carried so an
  export cannot lose it.
* **`Options > Display` is a window, not a flyout** (user's call) — a theme recolours the screen, so it needs
  the editor behind it as the only honest preview. Focus walks list → OK → Cancel on Tab, ←/→ walk too,
  **Up/Down move the theme cursor and apply immediately**, and **Esc/Cancel restores the theme the window was
  opened with**: a saved `orig`, not `ThemeIndex`, which the preview has already overwritten.
* **Still open:** the table is keyed by `VideoKind` **for visibility only** — every theme's *ink values* are
  still one CGA-legal set shared by all four classes, so **per-`VideoKind` palettes and the EGA/VGA
  palette-redefinition work are unstarted**. The theme is **not persisted** (no `.ini`); WYSIWYG view,
  find/replace and `Save options` wait on it. `Blue`'s palette was the agent's design, but the user made it
  the colour default, so it stands unless replaced.
* **⚠ `tools/themelab/index.html` `BUILTIN` must mirror `TThemes` ROW FOR ROW, in table order** — the
  whole-array export is pasted straight back over `TThemes`, so a row missing in the lab is a row silently
  **DELETED** from the app. Hence the lab still carries the mono-only `Light` row and passes every `dimMono`
  through the export untouched though it neither edits nor previews it. Verify by **parsing both sides and
  diffing** (rows, order, values) after any edit to either; `onKinds` round-trips per row. The lab is
  **colour-only** (the MDA decoder, *View as* switch and mono presets were torn out 2026-12-03), draws the
  real 80×25 window transcribed from `dos/markit.pas` (keep the transcription current when the chrome
  changes), and exports paste-ready `TThemes` rows; the library stores them under `markit-theme-lab-v2` and
  migrates v1 `needsColor` on read. **A design aid, not a build input — no gate covers it.**

### Deferred — needs a fresh decision before any work
* **Scrollbars on/off option** (user intent, not yet ordered as work). EDIT shows the right-hand vertical
  border **only when the scrollbars are switched off**; with them on the text runs into the scrollbar column
  and there is no right border at all. Our frame matches EDIT's scrollbar-ON case, so this is the missing
  other half: turning scrollbars off has to bring the right vertical back at `FRAME_RCOL` and give the text
  area its own right edge. **The scrollbar-off geometry has never been cell-measured** — measure it first.
* **T20 export progress** — one pass over a document that already fits conventional RAM, no measured slow
  phase: a progress bar is not justified.
* **Size levers — none ordered yet.** Figures below are map-aggregated on a single older arm, so treat them as
  proportions and **re-measure whole before pricing anything**. `RunBench` (the `/B` startup benchmark,
  dev-only) = **−705 B EXE**. `RealBuf` = **−4,000 B DGROUP**, but the flush diff would then read video memory
  per cell instead of a RAM mirror — a latency risk, and DGROUP headroom is ~26 KB, so it is not needed.
  **Dead source is not a size lever:** smartlinking already drops ~8,840 sections, so unreachable code costs
  0 B. DGROUP is ~42% entity blob (already v3 prefix-compressed at ~7.8 B/entity — the only lever is dropping
  entities, which stays declined) and ~21% the two video buffers. The FPC RTL is ~24% of CODE and is long
  strings + heap + exception tables, not features; the only lever there is abandoning managed strings, which
  walks into the T1 fault family. `uses Dos` costs 47 B. Still unmeasured from the old T16 list: fixed buffers
  for the remaining per-char appends, table-driving `HtmlBlockType`, collapsing repeated set expressions,
  dynamic→fixed/linked arrays (~1.7 KB, but it changes RAM behaviour, so it is its own decision).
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
**The trigger is MEDIA, not the drive number** `[MEAS 2026-12-03, real BIOS, DOS 3.30, driven through DOS's own
36h caller CHKDSK]`: a **valid drive with no diskette** raises **INT 24h** ("Not ready error reading drive B /
Abort, Retry, Fail?"); a **formatted diskette holding zero files** answers cleanly on both machines
(DOS 3.30/MDA → `1457664 bytes available`, no prompt; DOS 6.22/VGA likewise). **"Empty" must always be
qualified: an empty *drive* (no media) prompts, an empty *disk* does not.** **The `msdos-programming` skill is not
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
