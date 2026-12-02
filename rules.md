# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ THIS FIRST after every compaction.** Single source of truth; the Dropbox copy is the only
> one (no scratchpad copies — they desync). Update it when the user says so.
> **The only to-do list in this project is [🧭 MASTER TO-DO](#-master-to-do--the-one-work-list) below.**
> There are deliberately no other checklists; if you find one, it is stale — fold it in or delete it.
> Detailed measurement records live in [`docs/size-audit.md`](docs/size-audit.md) — link, don't copy.

## ⛔ HARD CONSTRAINTS (do NOT violate)
- **No installs on the user's Mac without explicit permission** (compilers, emulators, package
  managers, Homebrew/pip/uv, SDKs). **No Python scripts or one-off binaries on the host without
  asking.** Log every grant in the **Permissions Log** at the bottom.
- **⛔ NEVER TOUCH ANY 86Box VM CONFIGURATION — EVER.** No edits to `86box.cfg` or anything under
  `~/Library/Application Support/86Box/Virtual Machines/`: no `sed`, no "just reverting it", no
  command-line overrides, no renderer/CPU/clock experiments, **even temporarily to test a
  hypothesis**. A past session edited a config while the VM ran and corrupted it, nearly destroying
  the VM. If a config change looks necessary: say so and let the user do it in the 86Box UI.
- **Never quit the 86Box application, and never touch the user's own VMs.** Only agent VMs the user
  explicitly designates are ours — **the VM set changes; ask, never assume.** Kill only our own VM
  process (`kill -9 <vmpid>`, found via `pgrep -fl "vmname <vm>"`); SIGTERM is ignored.
- **⛔ Agent desktop scope is the VMs and NOTHING ELSE (USER ORDER, 2026-12-02).** No Finder, no opening
  or closing or rearranging windows or files outside the VMs, no other applications, no desktop
  automation. `set frontmost` on an agent 86Box process is in scope; touching anything else on the
  user's desktop is not. If a capture looks occluded, **assume the frame is untrustworthy and verify**
  - do not move windows to make it readable, and do not blame the user's screen layout.
- **⛔ Typing into an 86Box VM STEALS THE USER'S KEYBOARD — the user has complained repeatedly.**
  Input requires 86Box frontmost, so a keystroke the harness loses lands in the user's editor or
  chat. Therefore: **never batch a multi-command run**; type one short line, screenshot it, **read
  back the echoed command and confirm it is correct BEFORE sending Enter**. Never type while the
  user might be typing. **Prefer the headless DOSBox container** — it needs no keyboard and no
  focus. If a VM run is unavoidable, say so in advance and ask for a hands-off window.
- **⛔ Never write to the hand-test floppy (`markit35.DSK`)** — no in-guest writes, no host-side
  `mcopy`, no remount experiments — **unless the user gives an EXPLICIT deploy order.** Guest writes
  to A: are erratic and once survived onto the user's hand-test disk. Verify on **C:** instead.
- **A deploy means EXACTLY TWO things:** (1) increment `APP_BUILD` in the app source, (2) copy the
  binary to the floppy image. **Deploying happens ONLY on the user's explicit word.** Updating an
  app for testing is NOT a deploy.
- **No invented policy about `rules.md`, in either direction (USER ORDER, 2026-12-02).** Do exactly what
  the user says about this file, each time they say it. Do not generalise one past instruction into a
  standing rule, and do not infer a prohibition from one.
- **Test-env snapshots live LOCALLY, never in Dropbox** (a 550 GB sparse container disk must not sync).
- **GPU is the user's #1 concern.** Stop the container when it is not needed; starting it briefly
  for a compile only (`sleep infinity`, no DOSBox/VNC stack) is fine. **The GUI stack (DOSBox + Xvfb +
  x11vnc) must be shut down when a job finishes** - `POST /control/shutdown`, wait, then
  `pkill -9 -x` each of dosbox/Xvfb/x11vnc (`-x`, never `-f`; zombie rows are normal).

- **⚠ Scope discipline:** when the user approves ONE change, make that one change. No bundled
  "improvements", nothing beyond what was asked. Report anything else you noticed; let the user decide.
- **⏱ Wait protocol (USER-DEFINED).** Never block for minutes on a DOS command, injected keystroke,
  or API call. **Use 10-second waits; if not visibly complete, retry twice more (3 × 10 s) and then
  report state with a screenshot.** Do not escalate to 30/45/60/120 s sleeps. A long `sleep` inside
  a bridge pipe blocks the whole call and looks hung (a `sleep 50` call got cancelled this way).
- **The user is impatient with long operations** - short timeouts, batch your work, concise replies,
  no needless pausing. If an approach fails twice, stop, re-read this file, change strategy.
- **Keep `timeout_ms` SHORT.** Long tool timeouts have drawn the user's complaint three times.
  Use the 10 s wait protocol above; never escalate to 30/45/60/120 s.

- **Do not edit anything under `~/.lmstudio/` with file tools** — protected, refusal cannot be
  worked around; don't route around it with shell writes. Global skills:
  `bionic_tool(name="skill.install", args=["--skill-folder-path", "<staged folder in scratchpad>"])`.
- **Read screenshots with your own vision.** Never ask the user to read a screen you have captured.
- **Never call a reference implementation or a known-good output "the oracle."** Say *reference*,
  *baseline*, or *check*. (Explicit user instruction.)
- **Keep `timeout_ms` SHORT.** Long tool timeouts waste the user's time and have drawn complaints
  twice. Use the 10 s wait protocol; never escalate to 30/45/60/120 s.
- **Don't write new documentation or new helper scripts to solve a tooling problem - read the existing
  docs and do what they say.** Every such problem has already been solved and written down here; re-
  solving it from scratch is the single biggest observed waste in this project. If the docs genuinely
  don't cover it, **pause and report** rather than improvising.
- **Verify a claim against a primary source before recording it.** Never present an assumed baseline
  or an unverified inference as a measurement.

## What this file deliberately does NOT contain
- **No MS-DOS / retro-hardware programming reference** — no interrupt tables, BIOS Data Area offsets,
  adapter registers, real-mode minutiae. Removed 2026-11-30 because it could not be trusted.
  **Do not re-add any of it from memory.** When a task needs it, read the installed global skills
  (built 2026-12-01, every fact cited to a primary source):
  - **`msdos-programming`** — MS-DOS INT 21h (DOS kernel), cited to MS-DOS 3.3/5.0/6.x references.
  - **`realmode-pc`** — 8088/real-mode + original IBM PC BIOS (segment:offset, IVT, BDA, INT 11/12/13/16/1A/1B), cited to the 1981 PC TR & Intel 8086 manual.
  - **`pc-video-adapters`** — MDA/CGA/EGA/VGA (INT 10h, video memory, modes, CRTC ports, attribute bytes), cited to IBM OA2 1984 & RBIL.
  - **`fpc-dos`** — Free Pascal i8086/msdos (DOS unit, memory models, interrupt directive, Mem/Port, managed types), cited to FPC 3.2.2 docs/source.
  - **⚠ Skills carry errors too. Five were found and FIXED AT SOURCE on 2026-12-02** (user order;
    edited via `skill.install` - see the Permissions Log). **A skill citation is not a verification:**
    two of the first three sat inside the skill's own *"do not repeat these errors"* list, phrased as
    verified corrections **with citations**, and one contradicted a table vendored in that same
    skill's own `data/` folder. **The last two sat in a pre-digested INT 21h *table row*** - the
    highest-risk place of all, because a table row is exactly what an agent copies from without
    reading the prose around it. Before acting on any bit-layout, register or interrupt claim, get a
    **second independent source, or measure** (gotcha 106). What was wrong, and what is true:
    * **`pc-video-adapters` - text-mode attribute byte.** It claimed "bit 4 = blink, bits 5-7 =
      background", and for MDA "bit 7 = intensity, bit 5 = reverse, bit 3 = underline". **Truth,
      identical on MDA/CGA/EGA/VGA: bit 7 blink (or background intensity when blink is off) · bits
      6-4 background · bit 3 foreground intensity · bits 2-0 foreground** - IBM PC TR form 6025008
      pp.2-39 and 2-49, IBM PC XT TR (1502234), IBM PCjr TR, RBIL Table 00014, and our own CGA
      measurement. On MDA, reverse is the **value `$70`**, not a bit, and underline is **bit 0**.
      **No code change - our `$07`/`$70`/`$08` were already right.** Open question now recorded in
      the skill: our mono `AT_DIM = $04` is not one of the four attribute patterns IBM documents for
      MDA, so it is **unverified on real MDA/Hercules**.
    * **`msdos-programming` - INT 1Bh was labelled "warm boot".** It is the **Ctrl-Break handler**
      (INT 09h invokes it, it returns via IRET, the ROM default is an IRET stub, and DOS points it at
      the Ctrl-C flag so INT 23h runs). **The warm boot is Ctrl-Alt-Del → INT 09h sets
      0040:0072=1234h → POST → INT 19h (Bootstrap Loader)**; calling INT 19h directly is not the same
      thing and can lock the machine. This one mattered because **the app hooks INT 1Bh**
      (`CtrlBreakHook`: restores the video mode, then chains by restoring the saved vector and
      re-issuing `Intr($1B)`) - a reader who believed the label could "fix" a working video-restore
      hook into a reboot path.
    * **`msdos-programming` - INT 21h AH=4Eh: the attribute mask is CX, not AL.** The table row said
      `AL=attributes` and called the DTA contents an "FCB". **Truth: `CX` = attribute mask, `DS:DX` =
      ASCIZ filespec; AL is an APPEND-only flag; 4Eh fills the FindFirst *data block*, not an FCB**
      (that conflated 4Eh with FCB search AH=11h). Sources: 3.3 PR verbatim ("CX Attributes to match")
      · RBIL 214e · **Microsoft's own released source** (`github.com/microsoft/MS-DOS`,
      `v2.0/source/SYSCALL.txt`: `MOV CX, attr`) · o3one DOSREF. **Practical payoff: the 3.3 PR states
      the recipe outright - "to search all directory entries except the volume label, set the attribute
      byte to 16H", and a mask of `$08` alone returns *only* the label.** That is the fix for the open
      browser bug where the volume label is listed as a file (we pass `$3F`).
    * **`msdos-programming` - INT 21h AH=1Ah Set DTA takes DS:DX, not ES:BX.** The table had merged the
      two directions of the DTA pair into one row. **Truth: Set DTA (1Ah) takes `DS:DX`; `ES:BX` is only
      the *return* of Get DTA (2Fh)**; default DTA = 128 bytes at PSP:0080, and INT 21h AH=0Dh (reset
      disk) resets it to the default. **Both of these register corrections confirm our own
      `FindFirstCls()` was already right** (`dx := Ofs(sr); ds := Seg(sr); ah := $1A`, mask in `r.cx`)
      - **no source change, no rebuild, no size impact.** Following the table instead would have left
      the DTA at PSP:80 and scribbled over our own PSP/command tail.
  - **⚠ INT 21h/36h: keep the raw call, never the RTL `DiskFree`.** The old "the raw call returns
    garbage" claim - which stood in `msdos-programming` known-bad #5 tagged `[MEAS]`, and is now
    corrected there too - came from a **bad probe**: it multiplied `BX x CX x DX`, omitted AX, and ran
    against a fake-geometry dir-mount. **Free bytes = AX x BX x CX**; DX is the *total* cluster count
    and is not part of the product. On a real FAT16 volume the raw call matches RTL `DiskFree`
    **byte-for-byte**, and the export pre-flight calls INT 21h/36h directly - see *The `DiskFree`
    finding*. **Do not "fix" the raw call back to the RTL**: that drags the 7303h CD-ROM probe, which
    build 21 deliberately removed (984 B).

- **DOS command-line usage** (navigation, wildcards, switches, batch, `CONFIG.SYS`) → the
  **`msdos-command-line` skill**.
- **Which 86Box VMs exist** and their disks/drives/hardware — the user owns and changes the set, so
  identities were deleted on 2026-11-30 and would now be wrong. **Ask which VMs are available** and
  confirm drive letters in-guest. The *method* is recorded; the *targets* are not.
- **Implementation detail and the reasoning behind code choices** → comments in `dos/markit.pas` and
  `core/*.pas`. The code is the source of truth. If behaviour looks wrong: read the code, then check
  a primary source before changing it.
- **Claims about what real hardware does.** Anything here describing an outcome ("renders correctly
  on CGA", "verified on the VM") is a test result, not a hardware explanation.

## Project
- **Goal:** minimalist-but-modern Markdown editors for *actual retro hardware*. Name: **"Time to
  Mark It!"** (availability checked 2026-11-24).
- **Targets:** (1) **DOS** — MS-DOS 3.3+ (PC-DOS/FreeDOS); (2) **Windows** — Win95 OSR2.5+ minimum,
  stretch Win98/2000/XP and modern 64-bit; (3) **Win3.x** stretch (DOS is the fallback for that class).
- **One shared FPC engine + thin per-platform front-ends.** Stretch ports: classic Mac OS, PPC Mac OS X.
- **Min specs — DOS:** MS-DOS 3.3+, 8088, 640 KB RAM, 80×25 text (80×50 / 16-colour are runtime
  enhancements), app ≤ **512 KB**, fits one 1.44 MB floppy. **Windows:** Win95 OSR2.5+, 386, 8 MB RAM, 800×600.
- **Core features (both platforms where possible):** open `.md` from other apps; plain + WYSIWYG
  views; `.txt`/`.html` import/export; `.doc`/`.rtf` import (optional); autosave; user-selectable
  persisted flavour; native-feel keyboard **and** mouse; persistent working directory.
- **Principles:** prefer battle-tested code over hand-rolling; hand-roll only where nothing fits and
  document why. Keep the core unified and portable; platform code in thin adapters.
- **Usable DOS RAM (~580–600 KB on a loaded system) is the #1 constraint.** App ceiling 512 KB hard.
  [context](https://techdigestor.com/dos-development-in-the-early-days-what-it-was-actually-like-to-ship-software-on-640kb/) ·
  [FPC size guidance](https://wiki.freepascal.org/Size_Matters)

## Decisions (locked)
- **Engine:** Free Pascal, one codebase → DOS + Win32 (+ retro ports). DOS build framework-free (no
  LCL) with smartlinking. Fallbacks if FPC/DOS fails: Open Watcom (V2 fork), TCC, NASM.
- **Memory model: LARGE — LOCKED** (supersedes an earlier "MEDIUM"; small overflows the 64 KB code
  limit). Don't "simplify" back without re-measuring.
- **Display: adapter-aware, hardware-truth first, verified on real CGA / EGA / mono.** Detection at
  runtime, mode verified after setting, original mode restored on exit. `/M` `/C` force either path.
  **All adapters white-on-black** (user's choice 2026-11-29); alternate palettes belong to a future
  Options menu the user will not open until the bug list is clear.
- **Interrupt hooking: exactly ONE hook is allowed - the INT 1Bh break guard.** This constraint read
  as a blanket **"no interrupt hooking in this app"** for weeks and was **false as written** - the app
  has always installed one handler. Corrected against the code on 2026-12-02 (third time raised).
  The single hook is `CtrlBreakHook` ([dos/markit.pas:1049](<dos/markit.pas:1049>), INT 1Bh), whose only
  job is `SetVideoMode(OrigMode)` before chaining; installed by `InstallBreakGuard` and uninstalled by
  `RemoveBreakGuard`, both guarded by `BreakGuardOn`/`OldInt1B`. **Nothing else is hooked:** INT 24h
  (critical error) is deliberately left to DOS so `Abort, Retry, Fail?` still works (gotcha 14), and
  INT 23h (Ctrl-C) is left alone as the escape hatch for a wedged app. **Why the rule exists:** a past
  **INT 9** hook wedged input entirely, and a bad hook chain fails as "renders fine, ignores all
  input". **The chaining rule that made 1Bh safe** - and the reason it is the one exception - is: never
  make a hand-rolled far call through a saved vector; put the original vector back with `SetIntVec` and
  re-issue the interrupt with `Intr()`, which emits a real `INT` instruction. **Any new hook needs the
  user's explicit approval first.**
- **Menu contract (EDIT-style, verified on real hardware):** bare **Alt arms the menu bar**; ←/→ move
  between menus; ↓/Enter opens; Esc backs out; Alt again disarms. `Alt+F`/`Alt+H` open, `Alt+<hotkey>`
  executes, `F10` is a fallback.
- **Export contract (user-approved, build 19):** export **always** asks where to write — browser opens
  on the document's own drive/directory with the derived `.html` name pre-filled and editable. Before
  creating anything it **pre-flights free space** (`need = 2 × document + 2048`) and refuses with a
  clear message; on **any** failure it **erases the file it created**. Messages name the reason:
  cannot create file / not enough space on disk / write error <code> / the exception class name.
- **Markdown default for 1.0: CommonMark only.** Other flavours (GFM, Gruber, MultiMarkdown, Pandoc)
  come later as user-selectable options.
- **Windows binary:** single 32-bit Win32 ANSI, Win95 API subset → 95/98/ME/2000/XP + modern 64-bit
  via WOW64; optional Unicode path later.
- **Config:** `.ini` on both platforms (portable, no registry) — working dir, flavour, shortcuts.
- **Encoding:** UTF-8 internally and on disk, no BOM, no editor fingerprints; convert to the platform
  code page only at the display/input boundary. **Line endings:** detect on open, preserve dominant
  style on save, new files LF, `.ini` override.
- **Spellcheck:** one shared FPC compact-dictionary engine (compact hash to flag + Levenshtein
  suggestions), data from **ESDB** (github.com/en-wl/wordlist), shipped as a **separate file**; DOS =
  on-demand small dictionary, Windows = live debounced squiggles. Skip Hunspell. Sizes 35/50/**60
  (vetted default)**/70; dialects A=US B=GB-ise Z=GB-ize C=CA D=AU. Build tooling is Python+SQLite
  but must **not** ship.
- **Max doc size:** dynamic, sized to available RAM, graceful "too large", caught allocation
  failures. ~256 KB (DOS) / ~4–8 MB (Win) are expectations, not caps.
- **License: MIT.** Bundled components keep their own licences (ESDB MIT-like, attribution). The DOS
  TUI is **clean-room** — FreeDOS EDIT is GPL-2.0, reference only, no code copied; the app stays MIT.
  TDE 5.1v is **Public Domain** (licence confirmed), so it is a legitimate reference for the
  allocator/DGROUP work.

## Current state (2026-12-02)

**HEAD is at 155,708 B / DGROUP 37,534 / headroom 27,998.** **Batch 7c landed (2026-12-02): the P/S
table's range starts are now page-biased Words instead of LongInts, which costs NOTHING to get and gives
back 664 B of DGROUP while also taking 648 B off the binary.** The user asked whether 7a's DGROUP cost
could be bought back by paying app size; it turned out no trade was needed, because the table had been
stored twice as wide than the data requires (no range straddles U+10000, and the highest start is 129,940).
**Proven on target, not just natively: 1,850 on-target checks sweeping every range edge plus the page
boundary, table vs the original chain inside the i8086 binary, 0 fails.** That run is also what finally
explained the recurring 0-byte-probe-file mystery (gotcha 75: DOSBox buffers guest writes; SIGKILL
 DESTROYS them; use SIGTERM). **Batch 8 landed (2026-12-02): the adapter text palette is defined once in `SetTextPalette`, and the mono attribute values are now documented truth instead of folklore - MDA has no dim, `$04` is an undocumented placeholder kept deliberately until the Batch 9 real-MDA pass. +16 B, DGROUP unchanged.** **Batch 7 is CLOSED** (7a landed; **7b DROPPED by the user** after measurement). **Batch 7a landed (2026-12-02): the Unicode
P/S punctuation table is now a generated sorted range table, which FIXES BUG N1** - the 16-bit-signed
parameter that made 4,453 code points answer "not punctuation" on the target. **−108 B app, +2,004 B
DGROUP** (the table is 334 x 6 B of RODATA and RODATA is in DGROUP), i8086 "always false" warnings
**307 -> 1**, then **-> 0** with the `WaitTick` fix. Proven natively over all 1,114,112 code points
(0 mismatches) AND on MS-DOS 3.3 with a purpose-built probe (12/12, above-wall cases included).
Gates re-run green on the shipped shape: 652/652 with `-Cr -Co -Ci`, corpus byte-identical to the
golden (`5880fa57…`).

_Superseded: _**HEAD was 156,448 B / DGROUP 36,194.** **Batch 5 landed on top of Batch 4: −1,918 B**, the first real
size reduction since the correctness purchases, and verified **byte-identical on the target**: the
2,050-line export still produces md5 `6d4ed0ed…` (22,655 B) and the 2,048-line golden is still
`3d5cede5…`. Batch 6 was attempted in the same pass and **not landed** - see the findings under
*Batch 6 re-scoped* in the batch plan; it needs its own pass.

**Before Batch 5 (superseded, kept for the ledger): 158,366 B / DGROUP 36,208** - **Batch 4 landed 2026-12-02 and CLOSED T28: the 2,050-line
export succeeds on MS-DOS 3.3 where it used to kill the process** (re-confirmed on the Batch 5 build). Batches 1-3 sit under it
(156,328 / 156,836 / 157,742). Gates re-verified green **on the Batch 4 build**: native **652/652** with
`-Cr -Co -Ci`, the differential corpus **byte-identical to the golden** (17,606 B, md5
`5880fa57ce42a715a01a9aa462a1537c`), and in-guest the 2,048-line export is **byte-identical to the
pre-Batch-3 build's** (22,633 B, md5 `3d5cede5d9a7381f00562848f872da2e`) - so the peak reduction changed
no output byte. **Batch 4 is +624 B and DGROUP is UNCHANGED at 36,208** (control rebuild of the Batch 3
source in a second fresh dir: exactly 157,742 / 36,208).
**BUG T28 is FIXED** (2,050 lines exports; the 2,555-line/30,189 B document still dies - recorded, not a
regression, and it died identically before Batch 3). See **BUG T28**.
**The test floppy `mktest.DSK` still carries the Batch 3 build** (`a0d99597…`) - nothing from Batch 4
onwards has been put on it. **Build 22 is now the DEPLOYED build** (`markit35.DSK` md5 `f2ff7ad5…`,
`MARKIT.EXE` 155,708 B / DGROUP 37,534, `APP_BUILD` 21->22) - see the build-22 deploy record. It carries
every fix in this session, most importantly the emphasis-flanking bug (BUG N1) and the export
allocation-safety work (BUG T28). Build 21 was the last build to SHIP both of those bugs.
**Hardware confirmation (user, 2026-12-02): `Alt+F` works on the real VM** - the Batch 1 keyboard fix is
confirmed live and that Batch 9 item is retired. **Shift+Tab is still unverified.**

**THE LINE-STORAGE REFACTOR WAS BUILT, MEASURED ON TARGET, AND REJECTED - main is NOT on it (2026-12-02).**
`core/linestore.pas` (contiguous text buffer + Word offset index) and `tests/ls_test.pas` (61 checks) are
committed at `0ab92f0` as **dormant, tested infrastructure - nothing in `dos/markit.pas` uses them**.
The front-end switch-over is preserved on branch **`bionic/linestore-switch`** (`a9244a3`, patch also at
`/tmp/linestore-switchover.patch`) so it is recoverable, and it is **not to be landed as-is**. Measured
against a same-boot alternating control on MS-DOS 3.3:
* **Size: neutral** - +82 B app / +76 B DGROUP (156,530 / 36,270 vs a 156,448 / 36,194 control). It was
  never a size batch; do not describe it as one.
* **Acceptance test FAILED** - the ENT3 case (2,555 lines / 30,189 B) **still does not export**.
* **Capability gain, real but narrow** - the line ceiling moved from ~2,050 to between 2,500 and 3,000
  (2,500 lines / 20,000 B exports where the control dies outright; 3,000 raises inside the engine).
* **A 63x regression on the primary interaction** - inserting at the start of line 0 in a 2,000-line /
  20 KB document went **11.0 ms -> 691.7 ms**. Unusable on a 4.77 MHz 8088.
* **The regression is inherent to the design, not a tunable artifact.** `EditLine` -> `InsertBytes` does
  `SetLength(Buf, n+m)` plus a `Move` of the whole tail, then `ShiftStarts` walks every index entry after
  the edit: **O(document bytes) per keystroke, by construction**. The old `array of string` representation
  costs **O(one line)**. No contiguous-buffer layout closes that gap - it is the definition of the trade.
* **The batch's premise about undo/redo was wrong, and this is the part to remember.** Contiguous storage
  was justified as making undo/redo and find/replace affordable. It does the opposite: real editors undo
  by recording the **inverse edit**, not by snapshotting, and an inverse edit is a *line-local* operation -
  **O(line) with `Lines[]`, O(document) with a flat buffer**. The shape we rejected is the better shape for
  the feature work it was supposed to unlock. `[MEAS 2026-12-02]`
* **Where the remaining ceiling actually is: the engine's per-line arrays, not the front-end's storage.**
  Evidence: 30,000 B / 501 lines exports fine, 20,000 B / 3,000 lines does not - the limit tracks **line
  count**, not bytes, and the new storage did not move it. A single-paragraph N-line document costs the
  engine `FLines` (N x 6 B) **plus** one block `content` array (~1.25 N x 6 B) **plus** the pooled copy of
  the text, i.e. several separate large `GetMem`s on a fragmented heap. Any further capacity work belongs
  in `core/cmark.pas`. ⚠ Note before pricing it: the ladder and ENT3 documents are **pathological** -
  maximum lines per byte, no blank lines, so every line lands in one block's `content` array. A document
  with normal blank-line spacing distributes lines over many small blocks and never builds those arrays.
**T1 (the HTML export bug) is FIXED** - the document-buffer pooling project (stages 1-3c) closed it;
see **BUG T1** below. ~~**A NEW BUG IS OPEN: `T28`, export dies at >= 2,050 lines, and deployed build
21 ships it.**~~ **T28 IS NOW FIXED, and build 22 is the first DEPLOYED build that carries the fix
(2026-12-02).** Build 21 shipped it. See **BUG T28** - it was a different bug from T1 (real heap
exhaustion at a much larger document scale) and T1's "memory supply is dead" finding must not be used to
dismiss it.
The 3.3.1 trunk snapshot was declined by the user as too unstable to ship on, so it is not to be
re-proposed.


**BUILD 21 IS DEPLOYED** (2026-12-01, on the user's explicit word - "Deploy as a new build").
`APP_BUILD` 20 -> **21**; the floppy carries `MARKIT.EXE` **163,978 B** (md5
`f14663e80cb6d1225db8312c018e6d0f`); image md5 `f9151bb4e83eb951fc9dd9ff3336eaa7`. The rebuild from the
md5-matched committed source is **byte-identical** to the binary extracted back out of the deployed
image, and **About on the deployed floppy reads `v0.1.0 build 21`**, launched from A:, clean exit to
`C>`. Build 21 is the size pass: **-21,326 B app and -15,576 B DGROUP versus build 20**, with the export
verified **byte-identical to build 20's** on MS-DOS 3.3. Pre-deploy backup
`~/markit-dos33-snapshot/markit35.DSK.pre-build21` (md5 `3bd1fa46ad167e100ad4a7dcf7f385dd`).
**The two-VM full-feature checklist has STILL not been run, and build 21 has never been run on the
user's physical hardware either** - see *Deploy workflow* and **T21**. The prior line is kept for the
record:

**Batch A (measure-only) DONE 2026-12-01 - and one of its headline findings was WRONG.** No code
changed; no image write; no deploy; guest stack shut down afterwards. What survived:

| measurement | result |
|---|---|
| `ENT_DATA` itself in DGROUP | **4 B** - a far pointer |
| entity blob literal in DGROUP (`_$CMARK$_Ld1$strlab`) | **18,604 B** = 8-byte AnsiString header + 18,595 chars + NUL |
| heap consumed at start-up by a copy of the entity blob | **ZERO - there is no copy** (retraction below, **T24**) |
| MemAvail at app start, bare DOS 3.3 / 640 KB (instrumented build) | **409,116 B** |
| MemAvail at app start with the stack halved to 8 KB | **417,356 B -> +8,240 B**, of which 8,192 is the stack |
| MemAvail after loading + parsing `SAMPLE.MD` (5,408 B, 130 lines) | **401,432 B** -> the document costs **7,684 B** (1.42x its file size) |
| MemAvail after a full HTML export | **391,424 B** with `MaxAvail` **351,028 B** -> ~40 KB fragmented during export |
| peak stack used (load + full export of `SAMPLE.MD`) | **1,404 B** of the 16,384 B then allocated |
| BSS total, and the three big buffers | **15,218 B**, of which `Shadow` 4,000 + `RealBuf` 4,000 + `ReadBuf` 4,096 = **12,096 B** |
| export produced by the harness | `C:\REF.HTM` **5,993 B**, no `<style>`, md5 `d14d5a27773a02e639e2567cc5b01188` - now committed as `sample-export.htm` |

**⛔ RETRACTED: "the entity table is paid for twice, 18,608 B of heap."** The A/B that "proved" it was
**confounded**: its control emptied the initializer, which removed the 18,604-byte static literal from
the image *as well as* the hypothesised copy, so the measured +18,608 was simply the image getting
smaller. The correct control - keep the bytes, change only the storage (`ENT_DATA` as `PChar`) - moved
free memory at start-up by **+48 B**. And the arithmetic closes without any measurement: 
`Length(ENT_DATA)` is 18,595, and 8 + 18,595 + 1 = **18,604 = the RODATA blob exactly**, i.e. the blob
*is* a fully-formed pre-built AnsiString in DGROUP and the 4-byte symbol points straight at it. Nothing
to copy. Gotchas **93**/**94**; **T24** closed as refuted. **A control that changes two things measures
nothing.**


**A structural correction that re-prices two items: the 16 KB stack is NOT part of DGROUP.** Summing the
build-21 map's segment extents gives DATA 4,768 + RODATA 22,488 + BSS 15,218 = **42,474 B**, which is
the linker's reported **DGROUP 42,508** (34 B of alignment); `STACK` is a **separate** 16,384-byte
segment at `29FC:0000` and `HEAP` is declared 0 and grown at startup. So the ledger's "headroom" column
is *near-data only*. Consequence: **T13 (`-Cs8192`) buys conventional RAM but zero DGROUP**, and **T24
buys heap - i.e. document capacity - but zero DGROUP**. Neither moves the number the ledger tracks;
both move the number that actually limits document size, which has always been the stated #1 constraint.

**The user has run build 21 on their own 86Box VM (4.77 MHz 8088, 640 KB RAM, MS-DOS 6.22): it loads and
exports HTML correctly.** First time that configuration - the one whose reported hang was never
reproduced outside the container - has been exercised with a passing result. The two-VM checklist and
the physical machines remain open (**T21**).

**Build 20 was deployed 2026-12-01** (user's word): `APP_BUILD` 19 -> 20, floppy `MARKIT.EXE`
185,304 B (md5 `034cb2c506b0185ca72d9fe1c1ef49b5`), image md5 `3bd1fa46ad167e100ad4a7dcf7f385dd`,
pre-deploy backup `~/markit-dos33-snapshot/markit35.DSK.pre-build20`. Superseded the same day by
build 21; the validation it owed (**T21**) carried forward to build 21.


**Size ledger - all `-O2 -Os -Xm`, fresh directory per build, one recipe (`/root/sb.sh` in
`dosbox-test`, which prints size + DGROUP every build).** This is the session baseline; re-measure,
never sum:

| build | bytes | Δ | DGROUP | headroom |
|---|---|---|---|---|
| committed HEAD (build-19 source) | **188,308** | - | 59,980 | 5,556 |
| + the two browser fixes | 188,454 | +146 | 59,982 | 5,554 |
| + the two file-I/O fixes (committed, `e04c7cf`) | **189,654** | +1,200 | 60,098 | 5,438 |
| + pooling stage 1: `TBlock.content` / `.info` de-managed | 190,752 | +1,098 | 60,204 | 5,332 |
| + pooling stage 2: `TInline.data/url/title` de-managed | **190,724** | **−28** | 60,160 | 5,376 |
| + `.HTM` extension (committed `66466f4`) | **190,724** | **0** | 60,160 | 5,376 |
| + `blobtags` + `htmlbt` (T3+T4, one build) | **189,562** | **−1,162** | **59,382** | **6,154** |
| + link-reference table de-managed (pooling stage 3a) | **188,092** | **−1,470** | **59,160** | **6,376** |
| + pooling stage 3b: `FLines` / `path` / `FDelims` dynamic arrays gone | **186,972** | **−1,120** | **58,136** | **7,400** |
| + pooling stage 3c: `TInlineParser.FSource` / `.FBuf` de-managed | **185,304** | **−1,668** | **58,084** | **7,452** |
| **= build 20 (DEPLOYED, `16cd1f4`)** | **185,304** | **0** | **58,084** | **7,452** |
| + `<style>` block removed from the export (`60f7035`) | 185,032 | −272 | 57,876 | 7,660 |
| + classic INT 21h find + de-class the engine (`56716d9`) | 179,784 | −5,248 | 57,486 | 8,050 |
| + export pre-flight calls INT 21h/36h directly (`e339173`) | 178,800 | −984 | 57,458 | 8,078 |
| + entity blob stores raw UTF-8 bytes (`4c98b0c`) | 172,472 | −6,328 | 51,242 | 14,294 |
| **+ case folding as a range table (`c1c142b`)** | **163,978** | **−8,494** | **42,508** | **23,028** |
| **= build 21 (DEPLOYED, `APP_BUILD` 20→21)** | **163,978** | **0** | **42,508** | **23,028** |
| + stack halved 16 KB → 8 KB (`{$M $2000,$0}`, 2026-12-01, **not deployed**) | **163,978** | **0** | **42,508** | **23,028** |
| + every multi-way concat rewritten as sequential appends (`36f7c95`) | **162,180** | **−1,798** | 42,518 | 23,018 |
| + raw inline-HTML grammar unified into one scanner (`8a3108d`) | **160,420** | **−1,760** | 42,518 | 23,018 |
| + link reference definitions: one parser, spec-correct parens (`8611753`) | **158,388** | **−2,032** | 42,518 | 23,018 |
| + the 4 KB file buffer off DGROUP, onto the heap (`d1e1bdd`, **not deployed**) | **158,596** | **+208** | **38,422** | **27,114** |
| + UTF-8 decode: cast before the shift (`203264b`) | **158,644** | **+48** | 38,422 | 27,114 |
| (`3789a4f`) - entities v3, one packed header byte | **156,312** | **−2,332** | 36,042 | 29,494 |
| + **Batch 1 keyboard fix: `KeyFlags` from BDA `0040:0017`, Shift mask `$0A`→`$03` (2026-12-02)** | **156,328** | **+16** | **36,042** | **29,494** |
| **+ Batch 2 correctness: volume-label mask, CON guard, Save free-space pre-flight, quit-path save check, dead `IsSpace` deleted (2026-12-02)** | **156,836** | **+508** | **36,118** | **29,420** |
| **+ Batch 3 export allocation-safety: 7 engine nil-guards, `CmarkOutOfMemory`, two export nets, parse-before-create, 32-bit `total`, `EXP_MEM`/`EXP_TOOBIG` (2026-12-02)** | **157,742** | **+906** | **36,208** | **29,330** |
| **+ Batch 4 allocation peak: `DoSplit` exact-sized, `GrowCap` (+25 % not doubling), both content joins de-quadratised, content slices borrow the pool, `LoadFile` pre-size, `SaveFile` exact join - CLOSES T28 (2026-12-02)** | **158,366** | **+624** | **36,208** | **29,330** |
| **+ Batch 5 hot-path allocations: `TryRefDefAt` reads pooled bytes instead of building a line string at 50 sites, four per-character builders made single-allocation (2026-12-02)** | **156,448** | **−1,918** | **36,194** | **29,344** |
| **+ Batch 7a: Unicode P/S as a generated sorted range table - FIXES the 16-bit-parameter bug (2026-12-02)** | **156,340** | **−108** | **38,198** | **27,338** |
| **+ `WaitTick` dead anti-hang bound fixed (same 16-bit-signed family, 2026-12-02)** | **156,340** | **0** | **38,198** | **27,338** |
| + last two comment-level warnings in `cmark.pas` cleared (2026-12-02) | 156,340 | 0 | 38,198 | 27,338 |
| **+ Batch 8 VGA/mono groundwork: `SetTextPalette(mono)`, verified MDA attribute facts, EGA buffer-relocation notes (2026-12-02)** | **156,356** | **+16** | **38,198** | **27,338** |
| **+ Batch 7c: P/S starts re-encoded as page-biased Words - the DGROUP cost of 7a partly bought BACK (2026-12-02)** | **155,708** | **−648** | **37,534** | **27,998** |
| **= build 22 (DEPLOYED, `APP_BUILD` 21→22, 2026-12-02)** | **155,708** | **0** | **37,534** | **27,998** |

(`21a9a24` touched `tests/` and `rules.md` only - no source change, so no row.)

**Session 2026-12-01/02 total: 163,978 -> 155,708 B = −8,270 B app; DGROUP 42,508 -> 37,534 = −4,974 B.**
**Batch 7c is the second row in the ledger that moves the two columns together, and it moves them both
DOWN: −648 B app AND −664 B DGROUP.** It is not a trade - the 7a table was simply stored too wide. See
the Batch 7 row for the encoding.
**Batch 7a is the first row in this ledger that trades the two columns against each other:** −108 B of
binary for **+2,004 B of DGROUP**, because the P/S information used to live in CODE (as comparisons)
and now lives in DATA (a 334-entry table), and **DGROUP contains RODATA**. The trade is correct - the
code was 2,112 B and BROKEN, the data is 2,004 B and right - but it is a trade, and it is the reason
the headroom column went DOWN while the byte column went down too. Control rebuilt in a second fresh
dir at exactly **156,448 / 36,194**, reproducing the Batch 5 row, so both deltas are measured.
(Batches 1-4 are four correctness/peak purchases totalling +2,054 B on top of the −7,666 B of size work
that preceded them in the same period.)
**Batch 3's +906 B is the most expensive correctness purchase so far** (the estimate was +200…400) and it
buys the two worst failures in the program: a nil allocation no longer writes to the interrupt vector
table (the machine-wedging), and a failed export no longer leaves a 0-byte file. Where the bytes went:
seven nil-guards in the engine, two exception nets in `ExportHtml`, the parse-before-create
restructure, and two new status messages (~70 B of literal). **The control build discipline held:** the
Batch 2 source was rebuilt in a second fresh directory and came out at **exactly 156,836 B / 36,118**,
so the +906 is measured, not assumed.
**Batch 2's +508 B / +76 B DGROUP is all correctness** (a free-space pre-flight, an
empty-path guard in both file routines, a save-must-succeed-before-exit check, and the `FIO_NOSPACE`
message). Deleting the dead `IsSpace`/`IsSpaceAt` pair bought **exactly 0 B** - smart linking had
already dropped it from the binary, which is the third confirmation of this project's rule that
**dead code costs nothing on this target, so deleting it is a clarity win, never a size win**.
The `+16` on the Batch 1 row is the price of a far memory read replacing a register read; DGROUP is
untouched. It buys back three dead Alt paths and Shift+Tab, so it is a correctness purchase, not a
regression. **The `+16` was validated, not assumed:** the pre-Batch-1 source was rebuilt in a second
fresh directory and came out at **exactly 156,312 B**, so the baseline and the delta are both real
(guarding against the fake-delta failure mode that fresh-directory builds exist to prevent).
The `+208` on the `ReadBuf` row is the price of the `+4,096` DGROUP **freed** above it
(GetMem/FreeMem/finally code) - a RAM purchase, not a size regression, which is why it is its own row
and its own commit. The `+10` DGROUP on the appends row is linker alignment noise, recorded because
it is real.


**Three gates, all green at HEAD (re-verified 2026-12-02):** (1) native conformance **652/652 with
`-Cr -Co -Ci`**; (2) the **187-case differential corpus** (`tests/corpus_test.pas`, golden
`tests/corpus_golden.txt` 17,606 B md5 `5880fa57ce42a715a01a9aa462a1537c`), whole output compared
byte-for-byte; (3) **on-target export of the 713-entity document == the native reference** (added
2026-12-02 - gotcha 102 records why it exists). Corpus: `fpc -Cr -Co -Ci -Fu$PWD/core -FE$D
tests/corpus_test.pas && $D/corpus_test sample.md`, then `cmp` against the golden - `sample.md` is
argument 1 (case 156 renders it), so the golden is only reproducible with it. 652/652 alone **cannot
see behaviour drift in branches the spec never exercises** - that is exactly where the two
link-reference parsers had drifted, and the corpus is what priced and then gated that merge (gotcha
101). The golden records the **post-paren-fix** behaviour: 3 cases intentionally moved when those
parsers were unified. **A fourth gate is owed and is currently FAILING:** the on-target line-count
ladder of **T28**.


**That last row moves no column in this table, which is the point:** the ledger tracks the binary and
DGROUP, and halving the stack changes neither - it returns **8,192 bytes of conventional RAM to the
document**, measured as MemAvail 409,116 → 417,356 B. Working-tree build (not deployed): binary md5
`f35ea137e5ae4dc36eb2f8a2b44869d8`, STACK segment `0x2000`. **Any RAM change must be recorded as a
MemAvail number, not as a row in this table** - the table cannot see it.

**Size-pass session total (closed by build 21): 189,562 -> 163,978 B = −25,584 B app; DGROUP 59,382
-> 42,508 = −16,874 B RAM**; versus build 20 that is **−21,326 B app / −15,576 B DGROUP**.
**Headroom in this table is always `65,536 − DGROUP`** (the DGROUP 64 KB ceiling), the same definition
every row uses, so the headroom column *is* the current number: **29,494 B**.


**Verified on MS-DOS 3.3 in `dosbox-test` after all four commits** (2026-12-01, current HEAD
`MARKIT.EXE` 163,978 B on guest C:): loads `SAMPLE.MD` (`Loaded 5408B 130L`), **File→Export HTML writes
`C:\SAMPLE.HTM` 5,993 B and the status line reads `Exported SAMPLE.htm`**, and the app **exits cleanly
to a normal `C>` prompt** - no crash, no hang, no drive prompt, no 0-byte file. The exported file is
**byte-identical to the build-20 reference export**: `sample-export.htm` 6,163 B minus the 170-byte
`<style>` block = 5,993 B. Separately `DFCHECK` in-guest confirms the new raw free-space call:
`drive C AX=4 BX=15815 CX=512 DX=16329 mine=32389120 rtl=32389120` then `ALL-OK`.

**Structural fact that reframes every size item: DGROUP CONTAINS RODATA.** The app's data tables live in
DGROUP, so they cost *conventional RAM*, not just disk. Before the case-fold rewrite three tables
(case-fold 11,622 + entity blob 24,811 + punctsym) were **36,442 of 57,486 DGROUP bytes - 63 %**.
That is why the two data-format items moved DGROUP by 6,216 and 8,734 while the code items barely moved
it, and why **any future table-driven change must be priced in DGROUP, not just in the .inc file size.**

**The `DiskFree` finding (why the export pre-flight now calls INT 21h/36h itself).** The old comment in
`dos/markit.pas` warned that the raw call disagreed with the RTL. That probe was wrong three ways: it
**multiplied `BX × CX × DX`** (DX is the *total* cluster count, not part of the free-space product), it
**omitted AX** (sectors-per-cluster, the actual multiplier), and it ran against a **fake-geometry
dir-mount** rather than a real FAT volume. Re-probed on a real FAT16 volume: raw INT 21h/36h matches RTL
`DiskFree` **byte-for-byte** (drive 3: AX=4 BX=15844 CX=512 DX=16329 → 32,448,512 = the RTL value), and
re-confirmed in-guest on this session's build (`mine=32389120 rtl=32389120 / ALL-OK`). Absent A:/B:
return `AX=$FFFF` **with no INT 24h prompt**, so the pre-flight cannot hang on an empty floppy.
Primary source for 36h semantics: *MS-DOS 3.3 Programmer's Reference* (PCjs) - AX = sectors/cluster
(`$FFFF` = invalid), BX = free clusters, CX = bytes/sector, DX = total clusters. **Safety rule now in the
code:** if AX or CX come back zero, report "unknown" (−1) and *skip* the pre-flight rather than falsely
refuse; BX = 0 (genuinely full) still returns 0 and does refuse. The linked map confirms `DISKFREE`,
`DO_DISKDATA` and `DISKDATA_CDROM/7303/36` are all gone.

**What the pooling work bought, read off the link map (not from a probe surviving):** an engine-only
driver (no TUI, no app dynamic arrays) links **144,716 B / 77 `fpc_*` helpers** with the stage-2
engine and **136,636 B / 64** with the current one. Gone for good: `fpc_dynarray_setlength`,
`fpc_dynarray_high`, `FPC_DYNARRAY_ASSIGN`, `FPC_DYNARRAY_INCR_REF`, `FPC_COPY`, `fpc_copy_proc`,
`FPC_INITIALIZE`, `FPC_INITIALIZE_ARRAY`, `FPC_ADDREF`, `FPC_INTF_ASSIGN`, `FPC_INTF_INCR_REF`,
`FPC_UNICODESTR_INCR_REF`, `FPC_UNICODESTR_DECR_REF`, `FPC_VARIANT_INIT`, `fpc_finalize`.
`fpc_ansistr_concat_multi` is now unlinked too (T9: 0 occurrences in the current map, was 14
referencing members); `fpc_shortstr_concat_multi` stays only because the RTL's own `system0s64.o`
references it. **Still linked, still attackable:** the Unicode-string machinery
(`fpc_unicodestr_concat` 524 + `_setlength` 433 + `INITUNICODESTRINGMANAGER` 176 = 1,133 B) - T18
closed that route, do not re-open it without new evidence.


**Pooling project (T14) - COMPLETE.** A document byte pool in `core/cmark.pas` (bump allocator over
4 KB chunks, freed wholesale by `TParser.FreeTree`) plus `TSlice = record p: PChar; len: Integer end`,
and then every managed field and every dynamic array removed from the document path:
`TBlock.content`/`.info`, `TInline.data/url/title`, `TLinkRef.url/title`,
`TParser.FLines/FRefs/FRefLabels`, `TInlineParser.FSource/FBuf/FDelims`. `TInlineParser.FDelims` was
found to be **written on every delimiter run and never read by anything** - deleted outright. The
last one to find mattered most: `TInlineParser` had two `string` **fields** inside a heap object
created and destroyed **once per line** - verbatim the fatal shape from the bisect table, and neither
rules.md nor the pooling plan had listed it. All ~70 use sites are inside `core/cmark.pas`; the app
and `cmarkutil` touch none of them. Slice arrays are indexed by byte offset (`SliceAt`/`SlicePut`) on
purpose - a declared `array[0..N]` would cap lines-per-block and would raise under the native `-Cr`
build. **This is what fixed the export.** It did **not** fix document *capacity* - see **BUG T28**.


## BUG T1: 16-bit export death - **FIXED 2026-12-01** (gates met; hardware pass outstanding)

**STATUS 2026-12-01: FIXED**, by the document-buffer pooling project (T14), completed as stages
3a/3b/3c. Every validation gate that existed at the time is met, including the real app's `ExportHtml`.
**NOT yet run on the user's physical machines**, and **a new, different export bug is open - T28** - so
"the export works" must be read as "it works up to ~2,049 lines".

### HOW IT WAS FIXED, AND THE PROOF THAT IS NOT "A PROBE SURVIVED"
The fault family (rules.md's own finding) is the FPC i8086 compiler's **automatic managed-type
bookkeeping on heap records**. B1 removes the mechanism by taking every managed field off the document
path. Stages 1-2 did `TBlock` and `TInline`; this session finished the job:
* **3a** `TLinkRef` (`url`/`title` -> pooled `TSlice`); `TParser.FRefs`/`FRefLabels` -> raw `GetMem`.
* **3b** `TParser.FLines: array of string` -> pooled `PSlice` array; `Parse`'s per-line
  `path: array of PBlock` -> a raw growable array; **`TInlineParser.FDelims` + `FDelimCount` deleted
  outright - written on every delimiter run and NEVER READ by anything.** The engine now has **zero
  dynamic arrays**.
* **3c - the one that mattered, and the one the plan had missed:** `TInlineParser` still had **two
  `string` FIELDS** (`FSource`, `FBuf`) inside a **heap-allocated class the parser creates and destroys
  once per LINE**. That is verbatim the fatal shape from the bisect table, and neither rules.md nor the
  pooling plan had listed it. Now `FSourceP/FSourceLen` and `FBufP/FBufLen/FBufCap` - raw `GetMem`
  buffers freed by hand. `DecodeUtf8Char`/`TryDecodeEntity` gained `PChar`+length twins (string
  versions are thin wrappers, so still exactly one body each).
**THE EVIDENCE (link map, not survival):** an engine-only driver (no TUI, no app dynamic arrays) links
**144,716 B / 77 `fpc_*` helpers** with the stage-2 engine and **136,636 B / 64** with this one.
Gone for good: `fpc_dynarray_setlength`, `fpc_dynarray_high`, `FPC_DYNARRAY_ASSIGN`,
`FPC_DYNARRAY_INCR_REF`, `FPC_COPY`, `fpc_copy_proc`, `FPC_INITIALIZE`, `FPC_INITIALIZE_ARRAY`,
`FPC_ADDREF`, `FPC_INTF_ASSIGN`, `FPC_INTF_INCR_REF`, `FPC_UNICODESTR_INCR_REF`,
`FPC_UNICODESTR_DECR_REF`, `FPC_VARIANT_INIT`, `fpc_finalize`. **The compiler no longer emits automatic
managed bookkeeping anywhere on the document path** - the mechanism is absent, not dodged.
**THE GATES (MS-DOS 3.3, `dosbox-test`, zero keystrokes, probe `PEXP6` = app-shaped join + Parse +
render into both a counting sink and the app's 512-byte buffered `BlockWrite`):** 13 inputs - the 10
reference-definition constructs D01-D10, `sample.md` (5,408 B), T51 (3,060 B, the historic death point)
and U96 (5,760 B) - **all byte-exact against the native reference, both phases, `END`, zero
exceptions**, in **two consecutive boots**. Native reference: D01 39/5587 D02 65/12177 D03 79/16056
D04 109/27606 D05 80/16352 D06 96/21788 D07 88/18918 D08 100/23075 D09 85/17939 D10 90/19494
sample 5883/435881 T51 3067/381693 U96 5767/399054.
**GATE 4 - THE REAL APP (this is what the user reported broken):** a container-only test build of
`dos/markit.pas` with a `/X` hook that calls the **real `ExportHtml`** with no keystrokes, then logs
whether the app survived. On MS-DOS 3.3: **`EXPORT OK` for all five documents and "app still alive
after export" for all five** - no crash, no hang, no drive prompt, no 0-byte file. Byte-exactness
proved arithmetically, since the head/footer are fixed and the body is checksum-verified:
head + body + 17-byte footer = the actual file size in all five cases
(sample 263+5883+17=**6163**=actual, D01 260+39+17=**316**, D02 260+65+17=**342**, T51
260+3067+17=**3344**, U96 260+5767+17=**6044**). `mtype` confirms correct HTML.
### What T1 was, and the standing warnings from it

**One symptom, one bug:** exporting a document whose paragraph text exceeded ~3 KB died **silently** -
no `Runtime error`, nothing on stdout (the redirect file was 0 bytes), COMMAND.COM continued the
batch. Historically misread as a "freeze", as `Runtime error 217`, as "killed the machine", and as a
"279-byte empty export".

**Root cause: a FPC 3.2.x i8086 codegen/RTL regression** - the compiler's automatic managed-type
bookkeeping on heap records. Strict same-source/same-boot A/B across compilers: `New`+Integer+
`Dispose` clean on 3.0.4 **and** 3.2.2; **`New` + a grow-in-record `array of string` + `Dispose`
clean on 3.0.4 and dies on 3.2.2**; `GetMem`+`FillChar 0`+hand-finalise clean on both. The FPC heap
manager was itself rewritten in 3.2.0, which is the same window. Fixed by **removing the mechanism**
(pooling), not by dodging an instance of it. **Reporting upstream is still open** and that A/B table
is exactly what an FPC bug report needs.

**⛔ STANDING WARNING - SURVIVING IS NOT SAFE for this fault family.** The outcome was decided by
build/heap **layout**, not by data shape: the *same logical shape* died in one build and completed
every pass in another, and the fields x records-alive-at-once matrix was **non-monotonic in both
axes** (3 fields x 5 live died, 3 x 10 completed, 2 x 50 died). Record-reshaping re-rolls the dice;
only the **link map** distinguishes "removed the mechanism" from "re-rolled the layout". Two false
"fix found" claims is the recorded cost of forgetting this.

**⛔ DO NOT RE-TEST - all measured, all negative or exonerated:** memory supply at any scale (the
user's 64 MB DOS 6.22 machine hung identically, with ~350 KB `MaxAvail` free in DOSBox) · stack
overflow (`-Ct` raised no RTE 202 at any size; the old "that test was vacuous" caveat is now resolved
as negative) · guard allocators and **any** custom memory manager (`GetMemoryManager` hangs,
`SetMemoryManager` kills the program, `MemoryManager` lives in a `const` section of the system unit -
a user-installed manager is *impossible* on this target) · `Copy`/concatenation and string
temporaries · raw `GetMem`/`FreeMem` churn · class-instance managed fields (the `TParser.FLines`
shape, 400/400 byte-exact) · `try..except` frames · pointer arrays · `NewBlock`/`FreeBlock` or
`TInline` **record reshaping as a fix** · pre-sized/grown arrays as a fix · upgrading inside FPC 3.2.x
(3.2.0 dies exactly like 3.2.2) · every `-Oo*`/codegen differential (no-opt/-O1/-O2/-Os behave
identically) · `DoSplit`'s per-line `SetLength` as *the* cause (pre-counting made k=16/20/24 exactly
correct and moved the fault to k=32) · `ParamStr`/global-AnsiString · range checking at every scope
(`{$R+}`/`-Cr` on `cmark.pas` busts the code segment by 22,723 B, and `-Cr -Ci -Co` on a standalone
probe also fails) · file logging inside `ExportHtml` (it does **not** crash - an earlier claim that it
did was wrong).

**Exonerated as the source of the bad value:** `Copy`, `DoSplit`'s arithmetic, `AddLine`,
`TryRefDefAt`, `TrimLeft`, the read path, and the RTL. Two facts that keep saving time: the i886
long-string header is **4 bytes** (refcount Int16 at `data-4`, length Int16 at `data-2`) **not the 12
of 32-bit targets**, so every "one block past the end" argument built on a 12-byte header was
computed at the wrong offsets (gotcha 32); and **a header word that reads as ASCII is document text,
not corruption** - every "corrupted header" seen (`$6F64`="do", `$6961`="ai") was a byte pair of the
source line. Test inputs must be **distinct per line** or a bad pointer names nothing.

**Void - do not resurrect:** the "free-list corruption / +72 aliasing" theory, the "36-byte repro",
the ordered-list "279-byte empty body" (that scratch build never loaded its file - gotcha 20), the
"E-series" element-7/8 aliasing, and all six source ablations (`privcopy`, `nilslot`, `hoist`,
`staticpath`, `rebuild`, `JoinContent`), each of which died at the identical point. `rebuild` was the
surprise - it removed `SetLength(content,n+1)` growth *entirely* and still died. **Two of the six are
worth landing on their own merits, not as fixes:** `staticpath` (~150 B smaller) and the pre-sized
`JoinContent` join (a real O(n²)→O(n) win). Both are live candidates under **T28**, where the problem
*is* allocation shape.

**Route B2 (a different compiler) is CLOSED.** FPC 3.0.4 is clean on the fatal construct but the app
**will not link** on it - `SYSTEM_TEXT` over 64k by 1,182 B, group `AUTO` over by 1,168 B, `DGROUP`
over by 11,476 B; probes +26 % size (121,360 B vs 96,238 B). Nothing newer than 3.2.2 exists for
i8086; the 3.3.1 trunk snapshot is **rejected by the user** as too unstable to ship on - do not
re-propose it. See *Toolchain facts* below for the full download-server record.

**Still not proven for T1:** the user's **physical** DOS 3.3 machine and the **64 MB DOS 6.22** box,
and the two-VM full-feature checklist. All of it is **T21**, and it now applies to build 21.


### TOOLCHAIN FACTS - FPC versions available for i8086/msdos (measured on the download server)
`ppcross8086 -iV` in the container is **3.2.2 [2021-05-17]**, and Homebrew's native `fpc` is also
**3.2.2**. That is the **newest published i8086 cross-compiler**: `dist/` stops at 3.2.2, and neither
`beta/3.2.4-rc1` nor `beta/3.2.4-rc2` contains a `cross.i8086-msdos` package - **3.2.4 has no i8086
build at all**, so "upgrade the DOS compiler" is not available. Published i8086 cross-packages exist
for **3.0.4**, **3.2.0** and **3.2.2** only. The FPC wiki describes this target as a project that
"started as a hobby project meant to explore how to port FPC to a new platform".
* **3.2.0 is installed** in `dosbox-p2` at `/root/fpc-320` (units for `msdos/8086-large` included) and works.
* **3.0.4 is installed** at `/root/fpc-304` and `ppcross8086 -iV` runs, **but it cannot build**: the
  3.0.4 i8086 port predates FPC's internal assembler/linker and needs **`nasm`** (solved - Debian
  `nasm_2.16.01` deb, extracted to `/usr/local/bin/nasm`) and Watcom **`wlib`** (not solved - no current
  Open Watcom Linux URL resolves; `openwatcom.org/files/owlinux64-base.tar.gz` and the SourceForge
  paths all 404). Every 3.0.4 build dies with `Error: Util wlib not found`.
* **The published 3.0.4 x86_64 cross-package is corrupt upstream**: `fpc-3.0.4.x86_64-linux.cross.i8086-msdos.tar.xz`
  (sha256 `8fa9be06…`) fails xz decode at `80186-small/rtl/sysutils.a`, byte-identical on re-download,
  and the damage destroys exactly `units/msdos/8086-large`. **Workaround that works: units are
  host-independent** - take `ppcross8086` from the intact x86_64 archive and `units/msdos/8086-large`
  from the **i386** package, which extracts cleanly.
* **The container has DNS but no outbound HTTPS** (`curl` -> `000`), so `apt` cannot be used; download
  on the Mac and push in with `container exec -i … bash -c "cat > /abs/path"`.

## BUG T28: export dies at >= 2,050 lines - **FIXED 2026-12-02 (Batch 4)**

**Measured 2026-12-02 on MS-DOS 3.3, one boot, nine ladder rows, alternating the Batch 4 probe and a
control probe built from the Batch 3 source with the SAME hook** (so the probe's own footprint - gotcha
113 - cancels out of every comparison):

| document | control (Batch 3 source) | **Batch 4** |
|---|---|---|
| 2,048 lines / 22,517 B | OK, 22,633 B, md5 `3d5cede5…` | **OK, 22,633 B, md5 `3d5cede5…` - byte-identical** |
| 2,049 lines / 22,528 B | OK, 22,644 B | OK, 22,644 B |
| **2,050 lines / 22,539 B** | **DIES, no file** | **XOK - 22,655 B written** |
| 501 lines / 30,000 B | (not run) | OK, 30,115 B |
| 2,555 lines / 30,189 B | (not run) | **still dies, no file** - unchanged, was already dying |
| 64,893 B (> 32,767 limit) | (not run) | refused, `lines=0`, 109 B file (the size pre-flight rejects it before the parse) |

**The pass condition was "2,050 lines must export, and 2,048-line output must stay md5
`3d5cede5d9a7381f00562848f872da2e`". Both met.** The 2,050-line row is the one that used to freeze the
machine (pre-Batch 3) and then kill the process (Batch 3); it now writes the file and returns `XOK`.
The 2,555-line/30,189 B document still dies - that is a bigger document, it died identically before this
batch, and the next lever for it is the `Lines` storage shape (Batch 6), exactly as the post-Batch-3
contingency predicted.

**What Batch 4 actually changed** (all in `core/cmark.pas` + `dos/markit.pas`, +624 B, DGROUP unchanged):
1. `DoSplit` counts the line breaks first and makes **one exactly-sized `GetMem`** for `FLines`, then fills
   it directly. No doubling, so the 24,576-byte worst-case request is gone.
2. `GrowCap(n, cap)` = **needed + 25 %, never doubling**, used by `SliceArrAppend`, `PtrArrGrow` and
   `RefArrAppend`. Bounds the largest single request at 1.25× the need instead of 2×.
3. Both content joins in `ParseInlinesInTree` (paragraph and heading) went through one new `JoinSlicesNL`
   that pre-sums the lengths and copies once. The old `txt := txt + SliceToStr(...)` loop was O(n²) -
   ~23 MB of copying for the ladder document, and it held the old and new string simultaneously.
4. **A paragraph-continuation line that container matching did not touch now borrows the `DoSplit` pool
   slice instead of being copied again** (`AddLineSlice` + a `stripped` flag + `StartsBlank`). This is the
   one that mattered: it removes the engine's **second whole copy of the document** (22.5 KB on the ladder
   doc). Safe because the pool is append-only and `PoolReset` frees the chunks both kinds of slice point into.
5. `LoadFile` counts the newlines and sizes `Lines`/`LineDirty` **once** instead of `SetLength(+1)` per
   line (which reallocated and copied the pointer array once per line, holding old and new simultaneously).
6. `SaveFile` builds the file image at the exact pre-flight length instead of `data := data + Lines[i]`.

**Direct measurement of the win, from the same boot:** after `LoadFile` of the 2,050-line document the
control reported `MaxAvail` **11,044** and Batch 4 reported **16,596** - the same document costs about
**5.5 KB less** to hold before the export even starts. (`MaxAvail` itself is unreliable - gotcha 112 - but
the two probes are the same size, so the delta between them is meaningful.)

**Harness reusable as-is:** `/root/splice.sh` + `/root/fixdisp.sh` (hook splice), `/root/mkladder.sh`
(ladder dir), `/root/b3build.sh` (build + size/DGROUP), `/root/b3boot.sh` (boot). AUTOEXEC.BAT was
restored to its 2 bytes and every file added to C: was deleted; both floppy images verified untouched
afterwards (`markit35.DSK f9151bb4…`, `mktest.DSK a0d99597…`).

---

**Stage 1 record (Batch 3, 2026-12-02), kept for history:**

**Stage 1 landed 2026-12-02 (Batch 3).** Measured on MS-DOS 3.3 with the real `ExportHtml`, one boot, six
ladder rows, probe `/X` hook (so: no keystrokes, no video assumptions):

| document | before Batch 3 | after Batch 3 |
|---|---|---|
| 2,048 lines / 22,517 B | OK | OK, **byte-identical** to before (22,633 B, md5 `3d5cede5d9a7381f00562848f872da2e`) |
| 2,049 lines / 22,528 B | OK | OK (22,644 B) |
| **2,050 lines / 22,539 B** | **wedged the machine** (tick advanced, keys not consumed) **+ 0-byte file** | process dies, **DOS survives, NO file left** |
| 501 lines / 30,000 B | OK | OK (30,115 B) |
| **`all_ents`-class 2,555 lines / 30,189 B** | **wedged + 0-byte file** | process dies, **no file left** |
| > 32,767 B document (typed-past-the-limit case) | `total` wrapped through zero | **refused: "Export failed: document too large", no file** |

**Fixed by stage 1:** (1) the **machine-wedging** - all seven engine `GetMem` sites are nil-checked, so a
failed allocation no longer writes through `0000:0000` (the IVT); the guest now loses a process instead of
losing the boot. (2) The **garbage** - a failed export leaves no 0-byte file, because the parse now runs
*before* `Rewrite` creates (and truncates) anything. (3) The **16-bit `total` overflow** in `ExportHtml`
(it is `LongInt` now) plus a `MaxDocBytes` pre-flight that refuses a document no 16-bit string could hold
anyway, before touching the disk. (4) Two honest failure kinds, `EXP_MEM` ("not enough memory") and
`EXP_TOOBIG` ("document too large"), and an engine-wide `CmarkOutOfMemory` flag.

**NOT fixed:** the process still **dies** at >= 2,050 lines, with no message shown. That is not fixable by
catching - see **gotcha 111**: the out-of-memory raise cannot be delivered on an exhausted heap, so no
net, `finally` or cleanup can run. The cure is **Batch 4 (lower the allocation peak)**: kill the 24,576-byte
doubling requests, stop copying the document five times, de-quadratic the joins. One free win already
taken in Batch 3: the document copy is now released **before** the render instead of after, which is one
whole copy off the render's peak.

**Original findings, kept for the record:**

**Found 2026-12-01 while validating the entity work.** Exporting a document of **2,050 or more lines**
leaves a **0-byte output file and a spinning app** (BIOS tick advances, keys not consumed - the old
wedged-guest detector). Reproduced on the current engine **and** on the previous one, so **build 21
has it**. Not entity-related, not content-related, not byte-size-related:

| probe | result |
|---|---|
| `U2047.MD` - 2,048 uniform lines | **OK** |
| `U2048.MD` - 2,049 uniform lines | **OK** |
| `U2049.MD` - 2,050 uniform lines | **dies**; phase log stops at `L`, output file 0 B |
| 500 lines / 30 KB uniform | OK |
| 2,033 lines / 19.6 KB entity doc | OK |
| `all_ents.md` - 30,189 B / 2,555 lines | **dies**, both engines |

**Uniform content reproduces it, so the trigger is the line count - and the cliff is the geometric
doubling.** Both growable line arrays hold **6-byte `TSlice` records** and double
4 → 8 → … → 2,048 → **4,096**; that last step asks the allocator for **one contiguous 24,576-byte
block**. The paragraph content array makes the same jump one line later, which is why the boundary
sits at 2,050 and not 2,049. (Gotcha 104: a threshold near 2ⁿ is an allocation-shape signature.)

**The document text is resident about five times** for a single-paragraph document:

| # | copy | where |
|---|---|---|
| 1 | `Lines[]` - whole document + ~20 B overhead per line | the editor's array, `dos/markit.pas` |
| 2 | `body` - whole document | `ExportHtml` join, `dos/markit.pas` |
| 3 | every line copied into the pool | `DoSplit`, `core/cmark.pas` |
| 4 | every line copied into the pool **again** | `core/cmark.pas:561` `PoolAddStr(ALine)` |
| 5 | a rebuilt whole-document string grown by repeated `+` | `core/cmark.pas:2175` - **quadratic** |

plus the two slice arrays with a 1.5x transient during every doubling and the inline parser's working
buffer. A 22.5 KB document measured **~350-400 KB** consumed.

**⚠ This does NOT contradict T1's "memory supply is dead".** That finding was about a **3 KB**
document with ~350 KB free, and about a *managed-type codegen* fault. This is a **2,000-line**
document where the heap genuinely runs out. Two different bugs; the old finding must not be used to
wave this one away, and this one must not be used to re-open that one.

**Not yet nailed:** *which* allocation returns nil. Every `GetMem` in the engine is **unchecked**
(`PoolAlloc` ~249, `PtrArrGrow` ~393, `SliceArrAppend` ~418, `RefArrAppend` ~461/462,
`TInlineParser.BufNeed` ~2945), so a nil comes back as a nil write and the app spins; and `MaxAvail`
on this target is unreliable - it printed **negative** at start-up (gotcha 103). The instrumented
build exits cleanly after the two sites it does check, so the guilty one is unchecked.

**Fix plan - three commits, each measured separately, NOT yet approved by the user:**
1. **Safety net** - nil-check every engine allocation, set an out-of-memory flag, bail out of
   `Parse`/render, make `ExportHtml` report *"not enough memory"* and **erase the file it created**
   (that contract already exists). Converts hang + 0-byte file into a reported error with the editor
   alive - and names the guilty allocation.
2. **Peak reduction** - pre-count the newlines so `FLines` and the paragraph content array each get
   **one** exactly-sized allocation (kills the 24,576-byte request and every doubling transient);
   make paragraph content slices point into the `DoSplit` pool copy instead of making copy #4;
   rewrite the quadratic join at `cmark.pas:2175` (the old `JoinContent` ablation, worth landing on
   its own merits now); same treatment for `LoadFile`, which grows `Lines` one element at a time.
3. **Re-validate** - all three gates plus the on-target ladder at 2,048 / 2,049 / 2,050 / 30 KB /
   the 2,125-entity document, size and DGROUP recorded per stage.

**Harness that works TODAY (verified 2026-12-02, reuse it for Batch 4 rather than rebuilding it).**
Container side: `/root/b3build.sh <stage-dir> <out-dir> [-O2 -Os]` builds from any stage dir and prints
`RESULT <dir> exit=… size=… dgroup=…` (size + DGROUP from the map); `/root/b3boot.sh` waits for the `Z:`\>
prompt, mounts `c /dos/322-raw.img -t hdd -fs none -chs 64,2,40` and types `boot -l c`; the ladder itself is
C:'s `AUTOEXEC.BAT` (CRLF!), driven by `/root/start-stack.sh` which restarts only what is down. **The image
must be refreshed while DOSBox is DOWN** - mcopy the probe EXE, the ladder docs and `AUTOEXEC.BAT` in with
`mcopy -o -i "/dos/322-raw.img@@20480"`, then kill and restart DOSBox, or it boots a cached directory.
Read results out of the image while it runs with `mtype -i "$IMG" ::Yn.LOG`. Host side: the `/X` + `/Y` hook
source is `f4/b3probe/hook.txt` (splice it into `dos/markit.pas` before the `{ ==== main ==== }` banner and
add the two-line dispatch after main's `begin` - the awk one-liner is in this session's history), ladder
docs `U2047/U2048/U2049.MD` (2,048/2,049/2,050 lines) and `U30K.MD`/`ENT3.MD` in `f4/entfix/` and in
`/root/entfix/`. **Three traps learned doing this:** a probe build shifts the cliff it measures (gotcha
113); `Phase` markers are the ONLY reliable progress signal, because a dead process writes nothing; and the
hook incidentally paints the editor UI via `LoadFile` (video globals uninitialised) which looks alarming on
the screen dump and means nothing - **trust the log files, not the screen**. Clean up afterwards: restore
`AUTOEXEC.BAT` (it is 2 bytes: CR LF) and delete every file you added to C:.

**Original harness note** (all container-only; the repo tree is untouched by it): a `/X` app hook that
calls the **real `ExportHtml`** with no keystrokes, driven from C:'s `AUTOEXEC.BAT`, with phase
logging and `-dXPROBE` instrumentation, one boot per ladder, one fresh output filename per step.
Ladder documents and probe sources are in the session scratchpad (`f4/entfix/`) and container
`/root/entfix/`.


### File I/O - FIXED 2026-12-01 (measured)
**Both file-I/O bugs are fixed and verified on MS-DOS 3.3** (commit `e04c7cf`). The fix: `BlockWrite`
now passes and compares its record-count out-parameter plus `IoResult`, exactly like `OutFlush`;
`SaveFile` pre-flights the assembled size in `LongInt` arithmetic *before* building the string, so an
over-large document is refused and **the existing file is left untouched** instead of truncated;
`ReadFileAll` refuses a file that cannot fit in a string; `WriteFileAll` refuses a string whose
`Length` has gone negative; both routines run `{$I-}` + `IoResult` so a failure is *reported* rather
than raised; and the status line names the reason (`cannot open file` / `document too large` /
`error <code>` / `not enough memory`) through `FileFailMsg`.
**Measured on target:** 40,000-byte open -> `Open failed: document too large`, app stays alive, and the
file's md5 is unchanged afterwards (nothing created, nothing damaged) · `sample.md` -> `Loaded 5408B
130L` · File->Save -> `Saved` with the file **byte-identical** to the original · native conformance
652/652. **Still not induced in-guest: a genuine partial write** - a full disk on DOS 3.3 goes through
DOS's own `Abort, Retry, Fail?` rather than returning a short count (gotcha 14), so the container
cannot produce the clean case; the check mirrors the export writer that already ships.
**Ceiling fact (this is why the old code could lie):** on a 16-bit target a long string's length is a
**signed Int16**, so the largest string is **32,767 bytes** and anything longer reads back with a
**negative** `Length` - which made the write loop run zero times and return success. `MaxDocBytes` in
`dos/markit.pas` names it (32767 under `{$ifdef CPU16}`, `MaxInt` elsewhere).
**⚠ THE CEILING IS STILL THERE.** Pooling (T14) landed and `MaxDocBytes` is still 32,767 on the target,
because `ReadFileAll`/`WriteFileAll`/`ExportHtml` still move whole documents through a managed `string`.
**The app therefore cannot open or export a document over 32,767 B on any machine, however much RAM it
has** - reported honestly as "document too large", but it is a hard product limit, and it is the same
managed-string path that **T28** is about. Raised as an item in the 2026-12-02 review.
**Found, deliberately NOT fixed (user's call, logged in T19):** `Assign(f,'')` still binds CON in these
same functions (gotcha 18) · the quit path calls `SaveFile` and **ignores the result** · `Save` has no
free-space pre-flight while export has one.

### HARNESS WIN - zero-typing runs (use this from now on)
`Enter` keystrokes are dropped intermittently even with the delivery-checked sender (gotchas 9/10/25),
which silently loses whole runs. **Put the probe in the C: drive's `AUTOEXEC.BAT` and boot** - zero
keystrokes, and `ECHO ... DONE` on screen confirms completion. **The full run loop is in
the *Second container `dosbox-p2`* section below (the method still applies to `dosbox-test` verbatim).
Restore `AUTOEXEC.BAT` to a single `\r` afterwards or every later boot re-runs the probe.

### The size ladder - now a permanent regression gate (T28 needs it extended)
Inputs `t01..t51.md`: k **distinct** 59-char lines, each suffixed `..agaNN`, each file **`60 x k`
bytes** (t51 = 3,060 B - so this is 60 *times the line count*, NOT 60 kilobytes; the old "60k"
notation read as 61,440 and misled a session), and **expected HTML is exactly `60 x k + 7`**.
Distinct lines are what made a bad pointer *nameable*. Only 14 of the 51 survive in
`dosbox-test:/root/sizes/inputs/` (`t01,t02,t04,t06,t08,t10,t12,t16,t20,t24,t32,t40,t48,t51`) -
regenerate the rest. `END` = clean; `**WRONG** html=N want=M` = corruption, and N is a number to
bisect against. **T28 needs this ladder extended past 2,000 lines - nothing in it currently gets
there**, which is why the bug survived every gate ever run on it.


### Validation bar for ANY change to the engine or the export path
1. native conformance **652/652** with `-Cr -Co -Ci`; 2. the **187-case corpus** byte-identical to the
golden; 3. an **on-target** export byte-identical to the native reference; 4. for capacity work, the
**line-count ladder** (T28) at 2,048 / 2,049 / 2,050 / 30 KB / the 2,125-entity document.
**Surviving is NOT passing** - an instrumented build once survived while silently rendering 3,057 B
where native renders 3,067, and gates 1 and 2 were green the whole time a target-only bug shipped
(gotcha 102). A deploy needs the user's explicit word.


## Choosing the harness: container vs 86Box VM (USER-DEFINED)
**Default to the container.** Faster, cycle-inaccurate, display-unreliable, costs the user nothing.
*Logic* questions → container: compiling/cross-compiling, size measurement, link maps, `-Xm`,
conformance runs, parser/renderer logic, differential output, file I/O and path handling, browser/dialog
logic, any measurement you will repeat, and reading the guest screen **as text** (no screenshots).
*Machine* questions → a real 86Box agent VM: performance and latency (typing feel, boot time, redraw
cost — only a cycle-accurate 8088 tells the truth), real adapter rendering (CGA/EGA/mono, mode set and
restore), BIOS-owned keyboard behaviour, **validation immediately before a deploy**, and
conventional-RAM numbers under the real memory map.
**VM cost, stated plainly: ~30 s to a prompt, ~14 s to launch the app from floppy, and it takes the
user's keyboard for the whole burst.**
**Neither, when possible:** a native Mac build (`fpc`, already permitted) is the fastest way to test
engine logic — build it with `-Cr -Co -Ci` to catch latent bugs the DOS build never checks. That is how
the engine was cleared as a suspect in the export crash.
Container caveats: **never** trust it for display/attribute fidelity; it is 386+ class, so **never**
take timing or memory numbers from it; in-app keyboard works but is unreliable (gotchas 9–11).

## Container + DOSBox (`dosbox-test`)
Runtime is Apple's native **`container`** CLI v1.7.1 — **not** Docker/Colima/OrbStack. Ubuntu 26.04,
amd64 under Rosetta 2 (`--rosetta --platform linux/amd64`), 4 CPU / 1 GB, publishes host port 8386.
Main process is `sleep infinity`; drive it with `container exec dosbox-test …`. There is **no
`container ps`/`status`** — use `container list`; `container stop` prints a spurious `options.json`
error but does stop. **`container exec -i` is REQUIRED when piping a file in**, or the destination is empty.
- **Emulator:** dosbox-automation 0.85.1 (x86_64 tarball, runs under Rosetta) at
  `/root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/`, headless under Xvfb `:99`.
- **REST API** `http://localhost:8386`, bearer token in `/root/.config/dosbox-automation/webserver/api_token`.
  `GET /api/v1/video/text`, `GET /api/v1/video/frame`, `POST /api/v1/input/type|/sequence`,
  `POST /api/v1/drive/swap`, `POST /api/v1/control/shutdown`,
  `GET|PUT /api/v1/memory/<seg>/<ofs>/<len>` (guest memory read/write — a live debugger). Swagger `/api.html`.
- **Guest DOS:** MS-DOS 3.30 on C: (`/dos/322-raw.img`), mounted `-t hdd -fs none -chs 64,2,40` then
  `boot -l c`. Source media: `~/Downloads/Microsoft MS-DOS 3.30 (5.25)/`.
- **Boot sequence:** start stack → `dostype "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40"` →
  `dostype "mount a /dos/markit35.DSK -t floppy"` → `dostype "boot -l c"` → wait ~25 s → confirm with
  the **PNG frame**, not `/video/text`. **Reboot cycle:** shutdown endpoint → wait ~8 s →
  `container exec -d dosbox-test /root/start-stack.sh` → wait for the token to reappear (10–40 s) →
  re-mount → boot.
- **Helpers:** `/root/start-stack.sh` (idempotent; run **only** when the GUI stack is needed — GPU);
  `/root/dostype.py "cmd"` (types + Enter; never hand-roll curl JSON); `/root/doskey.py <key>…` (raw
  keys, **no Enter** — the tool for menus; unknown names exit silently sending nothing, `pagedown` is
  invalid → `pgdn`); `/root/doslowsype.py "<text>" <cps>` (10 cps = no drops, 30 cps drops keys);
  `/root/screen.sh` (80×25 text; it is a **bash** script); `/root/ks.py <key>` — **delivery-checked**
  key sender (retries 3×, reports DELIVERED/dropped); `/tmp/vdump.py 0xB800` — reads the video page
  as text (see gotcha 6).
- **Snapshot / revert:** state dir `~/Library/Application Support/com.apple.container/containers/dosbox-test/`,
  key file `rootfs.ext4`. **Snapshot:** stop container → `cp -c …/rootfs.ext4 <local-backup>/` (instant,
  same APFS volume, **never Dropbox**). **Revert:** `container stop` → `rm` + `cp -c` back →
  `container start` → start the stack only if the GUI is needed. Snapshots: `~/markit-dos33-snapshot/`
  (clean baseline, no toolchain) and **`~/markit-dos33-devready/` (use this for normal reverts)** —
  baseline + FPC cross-compiler + mtools + helpers. Both predate recent work: **always re-stage
  sources from the repo after a revert.**

51. **SURVIVING IS NOT SAFE.** For this fault family the outcome is decided by build/heap layout:
    the *same* logical construct has died in one build and completed every pass in another. Never
    report a probe or a patch as promising because it survived - only the four validation gates
    count. The most expensive lesson in the project; it cost two false "fix found" claims.
52. **Run known-fatal probes LAST, or in their own boot.** A fatal probe can *hang* the guest
    (BIOS tick at `0040:006C` frozen) instead of exiting, which blocks every later line of
    `AUTOEXEC.BAT` and silently loses the rest of the batch. It cost a whole boot.
53. **`container exec` without `-i` does not forward stdin** - `container exec <c> bash -s
    <<'EOF'` runs *nothing* and looks like a silent no-op. Always use `-i`, or write the script to
    a file in the container and `container exec <c> bash /path/to.sh`.
54. **The REST API needs `Authorization: Bearer $TOKEN` as a header** (plus `-H "Host: localhost"`).
    Passing the token as a `?token=` query parameter returns `Unauthorized`.
55. **FPC is case-insensitive: rename BOTH sides of an identifier in one pass, then `grep` to
    confirm.** `const NKEEP` vs `var nkeep` fails with `Duplicate identifier "NKEEP"`, and a
    half-rename (declaration fixed, use-site missed) fails as `Identifier not found` - three
    rebuild cycles lost to this after gotcha 48 was already written down.
56. **`FileSize(f)` returns `Int64` on i8086 and costs ~377 B of runtime** (`FILESIZE` + `do_FileSize`
    + `do_FilePos` + `do_Seek` appear in the map). Prefer a running `LongInt` total in the read loop -
    measured: removing one `FileSize` call took 550 B off the binary.
57. **32-bit (`LongInt`) arithmetic is emulated on the 8086 and is not free.** Where a `LongInt` bound
    proves the 16-bit counters cannot overflow, keep them `Integer`: measured +64 B for making two loop
    counters `LongInt` that provably did not need it. Use `LongInt` only where it prevents an overflow.
58. **Type ONE line into the guest and read it back before Enter - and never fire two `doslowsype`
    bursts back to back.** Two queued lines collided into `mount c ... -chs 64,2,40boot -l c` and the
    guest answered `Unknown option: -l`; the keyboard-buffer head advanced for both Enters, so the
    delivery check reported success for a command that never ran correctly. Read the echoed line first.
59. **`python3 /root/vread.py [seg] [len]` (in `dosbox-test`) prints the guest text screen from guest
    memory** - 4000 B from `0xB800`, every even byte. It works while the app runs, where `/video/text`
    shows nothing (gotcha 6), and it is how the app's status line is read with **zero keystrokes**:
    put `C:\MARKIT.EXE C:\SOME.MD` in C:'s `AUTOEXEC.BAT`, boot, and read the status line.

### Gotchas won while fixing T1 (2026-12-01) - these cost real time
60. **The probe was destroying its own batch.** `pexp5` phase 2 caught the exception, logged it, then
    **fell through to `finally p.Destroy`** - the wedge pexp3 had already measured. So one faulting
    input silently wiped every log after it, and "D03/D05-D10/T51 produced no logs" was read as "those
    inputs also fail". They do not. **`pexp6` Halts from inside every handler and never reaches the
    teardown: one boot now reports all 13 inputs.** A probe that falls through to a teardown after a
    caught exception is lying about everything after its first failure.
61. **`C:`'s FAT16 root directory FILLS UP**, and mtools then says `No directory slots` while `mcopy`
    keeps cheerfully printing `Copying ...` for the files that did fit - a half-staged batch that looks
    staged. Two boots lost. **`mdel -i /tmp/cpart.img "::*.LOG" "::*.HTM" "::PEX*.EXE"` before
    staging**, and **write the cleaned `cpart.img` BACK to `322-raw.img`**: a run script that opens with
    `dd if=$IMG of=$P` re-extracts the full directory over your cleanup otherwise.
62. **`mdir` prints name and extension separated by SPACES, not `name.ext`**, so `grep '\.LOG'` finds
    nothing and `mdir ::/*.LOG` reports 0 matches. Grep for `" LOG "`, delete with `mdel -i img "::*.LOG"`.
63. **`sb.sh` takes the optimisation flags as ARGUMENTS.** `bash /root/sb.sh <dir>` builds
    **unoptimised** (197,074 B) and is not comparable to the ledger. Always `bash /root/sb.sh <dir>
    -O2 -Os`. It also needed `chmod +x` once.
64. **The definitive test for "the engine emits no managed bookkeeping" is the link map, not a probe
    surviving.** Build an engine-only driver (no TUI, no app dynamic arrays) against old and new engine
    and `comm` the two helper lists - `/root/engonly/engonly.pas` and both builds are in `dosbox-test`.
    Stage-2 = 77 helpers / 144,716 B; stage-3c = 64 / 136,636 B. This is what finally distinguishes
    "removed the mechanism" from "re-rolled the layout dice".
65. **A `Halt(0)` from inside the app leaves the screen in text mode**, so later `ECHO` markers print
    *over* the last editor frame. Cosmetic - read the log files, not the screen.
66. **FPC string literals may not contain literal newlines** (`Fatal: String exceeds line`) - use
    `+ #10 +`.
67. **`edit_file_tool` refuses a file it has not read this session, and `sed` invalidates that read.**
    After any shell edit of a file, `read_file_lines` it again before the next `edit_file_tool`.
68. **Never chain a doc update to a generator script with a bare newline** - if the script asserts, the
    `git commit` on the next line still runs and commits a partial edit under a message describing the
    whole thing. Use `&&`, and re-`grep` the file after committing.
69. **⛔ NEVER run `mformat -C` against an existing image.** `-C` means *create*: run as a harmless-looking
    "does mtools even work here" probe it **truncated `markit35.DSK` to 0 bytes** - the user's hand-test
    deploy floppy. Recovered byte-identical from a backup taken minutes earlier; the Dropbox original was
    never touched because it was the container copy that was open. Two rules follow: (a) take a
    timestamped backup **before** any host-side write to a disk image; (b) never use a destructive-looking
    tool as a capability probe - `mdir -i` is the probe.
70. **`container exec <c> cat <binary> > hostfile` now yields a 0-byte file** (gotcha 43 says it works; it
    no longer does for binary content - text still comes through). Pull binaries with
    `container exec <c> base64 <file> > f.b64` then `base64 -D -i f.b64 -o out`; round-trip verified
    byte-identical twice.

### Gotchas won on the size pass (2026-12-01, items 1-3/5/6/8)
71. **Pascal `+` is ALREADY left-associative - parentheses cannot change concat codegen.** T9's premise
    was false: `(a+b)+c` and `a+b+c` produce **byte-identical objects** (24,508 B each, measured). Only
    `s := a+b; s := s+c;` (separate assignment statements) uses the 2-operand helper. Do not re-propose
    parenthesising anything; the only real route to unlinking `fpc_ansistr_concat_multi` is rewriting
    every multi-way concat as sequential appends, at all 14 referencing members or nothing.
72. **`AX=7303h` (Get Free Clusters, the RTL's extended call) returns CF-clear with ALL-ZERO fields on
    MS-DOS 3.3** - it does not set CF for "unsupported". Treat "success" with zero geometry as
    unsupported, or the pre-flight sees a 0-byte-free disk and refuses every export.
73. **Answering an "Abort, Retry, Fail?" prompt with a keystroke leaks that key into the next TUI the
    batch file launches.** Never let a probe raise INT 24h. Use `AX=19h` (Get Current Disk) instead of
    enumerating drives - a query on an absent A:/B: is what raises the prompt.
74. **`pgrep -x dosbox` matches ZOMBIES.** The container keeps dozens of reaped `dosbox` zombies, so
    "is it running?" is always yes. Guard with `ps -o stat= -C dosbox | grep -qv Z`.
75. **A FAT16 directory entry's size stays 0 until the file is CLOSED.** A 0-byte log file while a
    program runs is NOT evidence of a hang - this mis-read cost a whole boot cycle. Confirm liveness
    with the BIOS tick at `0040:006C` (memory read endpoint) or by watching the screen change.
    **STRENGTHENED 2026-12-02 - closing the file is NOT sufficient; the EMULATOR has to exit
    gracefully too.** Measured on one run of `tests/psprobe.pas`, same file, three reads:
    guest still running -> **0 bytes**; after `pkill -9 -x dosbox` -> **0 bytes**; after
    `pkill -TERM -x dosbox` -> **1,064 bytes, complete content**. DOSBox buffers the guest's
    disk writes inside its own process and flushes them on a graceful exit, so **SIGKILL
    destroys the data and leaves the directory entry sitting at size 0**.
    **Rule: to read a file a guest wrote, send SIGTERM and wait - never SIGKILL first.**
    Corollary, and this is the expensive part: **a 0-byte probe file is not evidence that the
    probe crashed.** A previous session recorded a control probe as having "created a 0-byte
    file and died before flushing, cause NOT established" - it never died, the SIGKILL ate its
    output (reproduced here with the same probe, completing cleanly and printing its own
    verdict). Any past conclusion that rests on a 0-byte guest-written file should be re-run
    with SIGTERM before it is believed. Belt-and-braces: have probes print their verdict to the
    screen as well, which needs no flush at all - that is now built into `psprobe.pas`. [MEAS 2026-12-02]
75b. **⚠ `mlabel` with no volume-label argument goes INTERACTIVE and, on EOF, WRITES AN EMPTY LABEL - it silently damages a deploy image.** During the build-22 deploy, `mlabel -i /dos/markit35.DSK ::` (intended as a *read*) prompted `Enter the new volume label :`, got EOF, and cleared the label: the image md5 went from `f9151bb4…` to `8b61b5a3…` and `mdir -f` then reported *"Volume in drive : has no label"*. Caught only because the md5 was re-checked after every command against the image. **Rules: (a) never use `mlabel` to *read* a label - `mdir -i IMG ::` prints it on the `Volume in drive` line; (b) re-md5 the image after ANY command that touches it, before building on the assumption it is untouched; (c) if it does change, discard and re-copy from the known-good original rather than trying to repair the label in place.** `[MEAS 2026-12-02]`
76. **`object` + `New(p, Create(args))` + `Dispose(p)` compiles for i8086**, but field/method access
    through the typed pointer needs an explicit `^` (`p^.Parse`). `class`→`object` silently turns a
    `p: TParser` into a **stack record**, so EVERY declaration needs `^` - miss one and it still compiles.
77. **`X.Destroy` does NOT free the instance** - only `Free`/`Dispose` do. The old
    `p := TParser.Create` / `p.Destroy` pair leaked the whole parser on every export (fixed in `56716d9`).
78. **FPC folds `'abc'#195#133'def'` into ONE string constant** at compile time - no runtime concat, no
    `fpc_ansistr_concat` in the map. This is what lets the entity blob hold raw UTF-8 bytes while the
    `.inc` file stays pure ASCII. (Verified: `56716d9`→`4c98b0c` map diff.)
79. **mawk (the container's awk) has no `strtonum`, no `and`, no gawk extensions; no statement
    continuation** (a `return` split across lines is a syntax error); and `{ … }` is NOT a comment
    inside an action block - use `#`. Run generators with `LC_ALL=C`.
80. **dosbox-automation auth:** `Authorization: Bearer <token>` with the token read via
    `tr -d "\n" < /root/.config/dosbox-automation/webserver/api_token`; query-param and `X-Api-Token`
    both 401. Requests must also carry `Host: localhost`. `/api/v1/video/frame` returns **JPEG**.
    **The token file is DELETED on a clean shutdown** and only reappears when DOSBox restarts - a missing
    token file means "not running", not "auth broken".
81. **`Ord(AnsiChar)` is SIGNED** - hashing bytes needs `Ord(S[k]) and $FF` or a native `-Cr` build
    RTEs 201 on a byte ≥ 0x80.
82. **`-Cr` range-checks a `LongWord` hash multiply.** `h := (h * 33) + LongWord(n)` promotes to `Int64`
    and the *assignment back to* `LongWord` is range-checked, so a wrapping FNV-style hash RTEs 201 under
    `-Cr` no matter what the code under test does. Put `{$R-}` in the **probe** (it affects only that
    unit; separately-compiled units keep `-Cr`). **This exact artifact was mistaken for a latent
    range-check fault in the new case-fold path and nearly blocked the session's verification - the
    pre-change engine RTEs identically, and `CaseFold`/`CodePointToUtf8` are clean under `-Cr -Co -Ci`.**
83. **`ppcross8086 -oNAME.EXE` (no colon).** `-o:NAME.EXE` silently produces a file literally named
    `:NAME.EXE`. Also: `ppcross8086` needs the RTL `-Fu$RTL/rtl -Fu$RTL/rtl-console` on every
    command line - without them it dies with `Fatal: Can't find unit system`.
84. **Keystrokes at a guest `C>` prompt are NOT reliable even through the delivery-checked `ks.py`.**
    Two commands merged into `DFCHECK > DFLOG.TXTCFDUMP > CFLOG.TXT` while every key reported
    `DELIVERED` (the head advanced - gotcha 58 again). **For anything that must run, put it in
    `AUTOEXEC.BAT` and boot.** Keystrokes *into the running app* (menu navigation, browser) worked
    first-try throughout, so the flakiness is at the COMMAND.COM line-edit level specifically.

85. **In the LARGE model a typed pointer is NEAR: `pw := Ptr(seg,ofs); pw^ := x` writes DS (DGROUP), not
    the segment named.** A stack-canary probe did exactly this - it "filled the stack" and instead
    overwrote the low 16 KB of the data segment, and the export then failed with an engine exception that
    looked like a product bug. Use `Mem[seg:ofs]` / `MemW[seg:ofs]` for absolute addresses (note the
    **colon** - `MemW[seg,ofs]` is a syntax error), or a `{$F+}` far pointer type. Signature of this
    class of bug: the program survives, and a later feature that reads a table dies.
86. **A stack canary must cover offset 0, and interrupts make the reading conservative.**
    `while ofs >= 2 do ... Dec(ofs,2)` never writes offset 0, so a scan starting at 0 reported "16,294 of
    16,384 bytes used" - pure artifact. Start the scan at 2. Interrupt frames land just below SP, i.e.
    shallower than the app's deepest frame, so they can only over-estimate. And the probe's own logging
    call is ~380 B deep: subtract that floor, do not report it as app stack usage.
87. **`mdel` prompts before deleting and reads the answers from the piped script**, swallowing every
    later line - a staging script silently did nothing after the `mdel`. Always `mdel ... </dev/null`.
    Same failure family as gotcha 68.
88. **`mcopy` refuses to overwrite an existing file and prints nothing** (AUTOEXEC.BAT was left at 1 byte
    twice, and the run looked staged). Use `mcopy -o`. And **every** mtools command needs `-i <image>`;
    without it the failure is `Drive '::' not supported`.
89. **There is no `MEM.COM` on the guest C:, and `CHKDSK` on the 32 MB FAT16 image takes over 60 s** - it
    ate a whole boot cycle sitting in `AUTOEXEC.BAT`. Get RAM size from the BIOS word `0040:0013` via the
    memory-read API (no code needed; it reads 640 KB) and free memory from `MemAvail` inside the program.
    Never put `CHKDSK` in a batch file that other steps depend on.
90. **Native heap introspection is a dead end for "did the RTL copy this string"** - `heaptrc`'s
    `GetFPCHeapStatus` has different field names than expected, its leak report prints nothing for a
    string finalised at unit exit, and `GetHeapStatus` will not compile. **Measure on the target
    instead**: build one source twice, the second time with the table's initializer emptied
    (`ENT_DATA: string = '';`), and diff `MemAvail` at the first line of `main`. That isolates the copy
    exactly, including allocator overhead, for one boot. This A/B is the reusable pattern for any
    "is this table being copied at startup?" question.
91. **`-al` (asm listing) does not work in this container** - it fails with `Util wlib not found`, and
    installing binutils is not permitted. Read the **map** instead: a typed-const `string` appears as a
    4-byte pointer symbol plus a separate `_$UNIT$_LdN$strlab` RODATA blob of the literal's size, which
    is the fingerprint of the startup copy. Also `-oNAME.EXE` takes no space (gotcha 83).
92. **Do not write a patcher that string-patches another patcher.** Three edits silently did nothing
    because the inner file stores `\'` escapes the outer search string did not contain, and an assert
    that fired *before* the write left the old source in place - so the rebuild "succeeded" and changed
    nothing. Verify the generated file (grep for the new text), never the patcher's exit code. Two
    off-by-one bugs in the same instrument (a fill loop that skipped offset 0, and `Copy(s,4,..)` on a
    `/EX=name` switch whose value starts at 5) each cost a full boot cycle for the same reason: the
    probe reported a plausible number instead of the intended one.

93. **⛔ A control that changes two things measures nothing. This is how a wrong "18.6 KB" finding got
    published.** The claim "the entity blob is copied to the heap at start-up" was "proved" by building
    the same source with the initializer emptied and diffing `MemAvail` (+18,608 B). But emptying the
    initializer ALSO deletes the 18,604-byte static literal from the image, and a smaller load block
    raises `MemAvail` by exactly that much - so the control measured the image shrink, not the copy. The
    correct control keeps the bytes and changes only the mechanism (`string` -> `PChar`): that moved
    `MemAvail` by **48 B**. Before recording any "X costs N bytes" figure, ask *what else did the control
    change?* and check the arithmetic against the map (see gotcha 94).
94. **A typed-const `string` in FPC is stored as a COMPLETE AnsiString in RODATA - header, chars and NUL
    - with the 4-byte symbol pointing straight at it. There is no start-up copy.** The test is arithmetic:
    if the RODATA blob's size equals `Length(S) + 9` (8-byte refcount+length header, +1 NUL), the image
    already IS the AnsiString. For `ENT_DATA`: 18,595 + 9 = 18,604 = the map's blob exactly. Do not read
    "4-byte symbol + separate RODATA blob" as evidence of a copy - that is what a *zero-copy* typed const
    looks like in a map.
95. **`tools/gen_entities.awk` only parses `ENT_DATA: string`.** Changing that declaration to `PChar`
    makes it print `gen_entities: expected exactly one ENT_DATA line, saw 0` and take the entity
    decode-parity harness with it - which is the gate that proves 2,125 entities survive a regeneration.
    Any change to that declaration MUST come with a generator fix, or the data's safety net is gone.
96. **Splitting a multi-statement expression across lines inside a single-statement `if`/`else` silently
    changes control flow.** Turning `else if cond then a := b + c + d;` into four bare statements makes
    three of them run **unconditionally** - the compiler says nothing. Caught by re-reading, not by the
    build. Always wrap a multi-statement replacement in `begin..end`. This is how the sequential-appends
    pass nearly shipped `NormPath`/`GoIntoDir`/`Fix83Name`/`CloseBrowser` running on every call.
97. **`grep "Example 210" tests/spec.txt` finds nothing - `spec.txt` carries no `Example NNN` markers.**
    Example numbers are **positional in `tests/spec_data.inc`**, so any to-do that says "must pass example
    N" cannot be checked by grepping. Look it up by position, or gate on the 652/652 suite instead.
98. **`label` is a reserved word in FPC** - a `const label: string` parameter fails with `Syntax error,
    "identifier" expected but "LABEL" found`. Use `ALabel` (the codebase already does: `FindRef(ALabel)`).
99. **The map is the only proof that a helper unlinked; source greps are not sufficient.** Rewriting
    `a + b + c` as appends does not work if any intermediate is still multi-operand - `s := s + ' tp' +
    TenthStr(x)` still calls `concat_multi`. Gate on `grep -c "fpc_ansistr_concat_multi" MARKIT.map` == 0.
    Same test proved `READBUF` and `TRYLINKREFDEF` gone (3 references -> 0 in both cases).
100. **A line-number-based `sed`/`awk` splice is only valid against the file as it was read.** After any
    earlier splice in the same file the numbers are wrong and a later splice silently eats a neighbouring
    function's header. Recompute ranges per splice, print the seam lines before writing, and diff the
    function inventory (`grep -oE "^function T[A-Za-z]+\.[A-Za-z]+" | sort`) before and after.
101. **652/652 is not proof of identical behaviour - it is proof of spec conformance, which is a subset.**
    Two independent copies of a grammar can disagree everywhere the spec has no example and stay green.
    The link-reference parsers drifted exactly there (bare-destination parentheses). The gate that caught
    it was a differential corpus: render N synthetic cases through the engine and compare the whole output
    byte-for-byte against a saved golden file. **Extend the corpus before refactoring, never after** -
    adding the CDATA-in-label cases before the HTML-grammar merge is what made that merge checkable.

102. **Green native gates are not evidence that the target is fine - and a "broken" guest file from a
    previous session is not evidence that it is broken.** A whole session chased an "entity-table
    corruption on target" that **did not exist**: the file that looked corrupted was a
    **stale-cluster readback** (gotcha 22), and the reference it was compared against was itself wrong
    (missing a trailing newline). The engine blob is byte-identical native↔i8086 and a cross-arch
    probe prints byte-identical output on both. **Protocol before believing any target corruption:
    extract again under a FRESH filename, re-run, and only then compare.** The same session then
    found a bug that *was* real and *did* ship - so the lesson is *verify in both directions*, not
    "the guest is always lying".
103. **`MaxAvail` on i8086 lies.** It printed **negative** at application start-up, and LongInt values
    collapsed non-monotonically as chunks were taken. Use it for a **trend**, never as the truth about
    free memory; get the truth from `MemAvail` at a fixed point and from whether `GetMem` returned nil.
104. **A cliff at a count near 2ⁿ is an allocation-shape signature, not a data signature.** The T28
    bug appeared between 2,049 and 2,050 *lines* in documents whose byte size was irrelevant - which is
    exactly what a geometric x2 grower asking for one contiguous 24,576-byte block looks like. When a
    threshold is suspiciously close to a power of two, look at the growable arrays before you look at
    the parser.
105. **`container exec` cannot untar macOS-made archives** (gotcha 1 again, hit again): GNU tar in the
    container fails on Apple xattrs with `Cannot open: Function not implemented`. **Push files
    individually** with `container exec -i <c> bash -c "cat > /abs/path" < file`.
106. **A skill's known-bad list can itself be the thing carrying the error.** Two of the three wrong
    claims found in the retrocomputing skills on 2026-12-02 sat inside their *"do not repeat these
    errors"* sections, phrased as verified corrections **with citations** - and one (the
    `pc-video-adapters` attribute byte) contradicted RBIL Table 00014 **vendored in that same skill's
    own `data/` folder**. The third was tagged `[MEAS]` on a probe that had simply been miscalculated
    (INT 21h/36h). **A citation inside a skill is a claim, not a verification.** Before acting on a
    bit layout, register field or interrupt identity: find a **second independent source** or
    **measure**, and check whether the skill's own data files already disagree with its prose. When
    correcting, keep the bad string quoted inside an explicit "WRONG - never use this" frame, so the
    guard survives the fix.
    **Update same day: two more wrong claims were found, and the error class is wider than known-bad
    lists.** They sat in `msdos-programming`'s **pre-digested INT 21h table** (4Eh "AL=attributes"
    - the mask is CX; "1Ah Set DTA (ES:BX)" - Set takes DS:DX, ES:BX is only the 2Fh return). So the
    risk is **any summary prose, and a table row most of all**: a table row is exactly what an agent
    copies verbatim without reading the caveats above it, and it is too short to carry its own
    qualifiers. Both were caught only because the code being checked against them disagreed - which is
    the general rule: **when a skill and working measured code disagree, trust the measurement and go
    re-read the primary source**, because the disagreement is the signal either way.
107. **The container cannot inject MODIFIER keys - only plain text.** `POST /api/v1/input/key` returns
    **404** on this DOSBox-X build (tested with `f10`, `F10`, `tab`, `shift+tab`, `lshift+tab`); the only
    working input channel is `/input/type` (what `/root/dostype.py` uses), which delivers literal
    characters and nothing else. **Consequence: no keyboard behaviour that needs Alt, Ctrl, Shift or a
    named key can be verified in the container at all** - that includes Shift+Tab, every `Alt+<letter>`,
    F10, and Ctrl-C. Do not conclude "the fix does not work" from a container test that appears to do
    nothing; the keystroke never arrived. Plain-text typing DOES work and is a good smoke test that the
    app consumes input and is not wedged. Anything needing a modifier belongs on the Batch 9 hardware
    pass. `[MEAS 2026-12-02]`
108. **`pkill -f dosbox` inside `container exec dosbox-test ...` kills your own shell** (exit 143): the
    pattern matches the `container exec` command line itself, which contains the container name. Kill by
    PID from `ps -eo pid,stat,comm`, and remember that the old `Z`-state dosbox/x11vnc entries are
    harmless zombies from earlier sessions - only `S`/`R` rows are live. `[MEAS 2026-12-02]`
109. **Never build a floppy image with `mkfs.fat` defaults - DOS 3.3 cannot read it.** `mkfs.fat 4.2`
    on a 1,474,560 B image defaults to **sectors/cluster 2, root entries 32, FAT size 5**, which is
    *legal* FAT12 and which **mtools reads back perfectly** - so every host-side check passes - but real
    DOS 3.3 mis-reads the file data and COMMAND.COM reports **"Error in EXE file"**. The user hit this on
    a real VM. **Always format to the blessed geometry that `markit35.DSK` uses and DIFF the BPB against
    it: `bps 512 · spc 1 · reserved 1 · nfats 2 · rootent 224 · totsec 2880 · media 0xF0 · secsperfat 9
    · spt 18 · heads 2 · hidden 0`**, i.e. `mkfs.fat -F 12 -s 1 -r 224`. (`-S 2` is a trap: it means
    "sector size as a power of two", so it aborts with `Bad logical sector size : 2` and leaves a
    **zeroed** image behind - check the BPB is not all zeros.) **The verification standard for any disk
    image is: boot DOS and RUN the program off it.** An mtools round-trip only proves mtools agrees with
    itself. `[MEAS 2026-12-02: bad image md5 a3d7d287…, fixed image md5 84238238…, runs from A:]`
110. **The tool pipeline redacts shell command substitutions that read the DOSBox API token file** -
    `$(cat …/api_token)` and `$(tr -d "\n" < …/api_token)` both arrive in the container as `***`, so the
    script dies with `syntax error near unexpected token ')'`. **Read the token from inside a Python
    helper instead** (`/root/b1scr.py` pattern: `open(path).read().strip()`), which passes through
    untouched. `[MEAS 2026-12-02]`
111. **An out-of-memory RAISE CANNOT BE DELIVERED on an exhausted heap, so no `except` can save an
    export from it.** Raising allocates the exception object and its message; when the heap is gone that
    allocation fails too, and the process ends **without running any `except`, any `finally`, or any
    cleanup of ours**. Proved in-guest, not reasoned: `ExportHtml` had a net around the parse and the
    hook had its own `on E: TObject` net on top of it, and a 2,050-line export still died with neither
    handler running (the probe log stayed at `L`, the `finally` never wrote its `E`). Two consequences
    that must shape every future fix: **(a)** never rely on catching OOM - the design must not need
    cleanup after it (this is why `ExportHtml` now **parses before it creates** the output file: nothing
    to erase, nothing to truncate); **(b)** the real cure is always *lowering the peak*, i.e. Batch 4.
    `[MEAS 2026-12-02]`
112. **`MaxAvail` is useless as a pre-flight on this target - it under-reports wildly and goes negative.**
    It reported **7,924 B free on a heap that then satisfied a 22,539-byte allocation**, and **-18,508**
    while exporting a 30 KB document. So a `MaxAvail`-based refusal would reject documents that export
    fine. Do not add one; do not trust it for anything except a rough trend, and never print it as if it
    were a limit (it is the same instrument that gotcha 103 already flagged). `[MEAS 2026-12-02]`
113. **A probe build moves the memory cliff it is measuring.** Adding `on E: Exception`/`on E: TObject`
    to a test hook pulls in the exception family (~3.8 KB), which is 3.8 KB less heap, and the
    2,048-line document that exports fine in the shipped shape **died** in that probe. Keep diagnostic
    hooks to the smallest possible footprint (bare `except`, no class names), and re-measure the cliff
    with the leanest probe before believing a boundary. Also: **DOS 3.3's `COMMAND.COM` has no
    `%ERRORLEVEL%`** - it expands to nothing, so `ECHO RC=%ERRORLEVEL%` in `AUTOEXEC.BAT` records
    nothing; use the exit-code channel another way or not at all. `[MEAS 2026-12-02]`
114. **A contiguous text buffer makes every keystroke O(document) - measured 63x slower than
    `array of string` on the target.** Inserting one character at the start of a 2,000-line / 20 KB
    document cost **11.0 ms** with `Lines[]` and **691.7 ms** with the flat buffer + offset index, on the
    same boot, same hook, alternating builds. The cost is `SetLength` + tail `Move` + a scan of every
    index entry after the edit, and it is inherent to the layout, not to the implementation. **Editing
    latency must be measured on a mid-document insert, not only at the end of the document** - the same
    refactor was *faster* at end-of-document insert (5.5 ms vs 13.7 ms) and a benchmark placed there would
    have passed and shipped a 63x regression. Repaint cost is the one thing a flat buffer genuinely
    helps: full `DrawTextArea` was unchanged (192.2 ms vs 189.4 ms), because zero-copy rendering was
    already achieved through `LinePtr`/`LineLen`. `[MEAS 2026-12-02]`
115. **`mcopy` silently refuses to overwrite an existing guest file without `-o`.** Restoring
    `AUTOEXEC.BAT` after a ladder run appeared to succeed and left the 1,753-byte ladder version in place;
    only the missing `echo` after `&&` revealed it. Always pass `-o` and then **verify the byte count**
    with `mdir` - the guest boots either way, so a stale ladder `AUTOEXEC.BAT` is invisible until it
    corrupts the next measurement. `[MEAS 2026-12-02]`
116. **A 16-bit SIGNED `Integer` compared against a constant above 32,767 is the recurring bug family on
    this target, and the i8086 build log names every instance of it for free.** Three found so far, all
    invisible natively (native `Integer` is 32-bit): `IsPunctOrSymbolCP(cp: Integer)` - 177 of 334 ranges
    compiled away, 4,453 code points answering wrong (FIXED, Batch 7a); `WaitTick`'s `i > 60000` - the
    anti-hang bound was ALWAYS FALSE, so a stuck timer-0 counter spun forever, contradicting its own
    comment (FIXED, 0 bytes); and the T5 case-fold table literals silently wrapping. **The detector is
    the warning `Comparison might be always false due to range of constant and expression`: grep for it
    on every i8086 build and keep the count at ZERO.** It went 307 → 1 → 0 across Batch 7a and the
    `WaitTick` fix, and that count is better evidence than any probe. Corollary: **never suppress a
    warning in this project** - the log is an instrument, not noise. Which is why the nested-comment
    warnings in `cmarkutil.pas` and `cmark.pas` were worth fixing for 0 bytes each. **Current state of
    the i8086 app build (2026-12-02): `Comparison might be always false` = 0, `Comment level` = 0, total
    warnings = 3**, all three being `use extended syntax of NEW and DISPOSE for instances of objects`.
    Those 3 are LEFT DELIBERATELY: hand-managed `New`/`Dispose` is what keeps managed bookkeeping off
    the document path, which is the thing that fixed T1 - converting them is a behaviour change on the
    fault path in exchange for a style suggestion. Both comment-level warnings were regex quantifiers
    (`{1,31}`, `{0,61}`) written with literal braces inside brace-delimited comments; if you ever want
    to write a quantifier in a comment, write it in words. `[MEAS 2026-12-02]`
117. **When the compiler says a correct program is BIGGER, check whether the data wants to be a table
    before paying.** The +9,120 B price tag on T25 was accepted as "the cost of correctness" for a day
    and was actually the cost of one *shape*: widening a parameter re-materialises ~668 comparisons the
    optimiser had deleted. Re-encoding the same 334 ranges as a sorted table + binary search cost
    **−108 B app** instead, and is ~35x fewer comparisons per call. The general form: a long generated
    comparison chain is data pretending to be code; on a 16-bit target that trade usually runs the other
    way. **But note the trade it does make** - the table is 2,004 B of RODATA and **RODATA is in DGROUP**,
    so it bought binary size with conventional RAM (+2,004 B DGROUP). Price both columns. `[MEAS 2026-12-02]`
    **FOLLOW-ON, 2026-12-02 (Batch 7c) - and this is the sharper lesson: before you ACCEPT a trade between
    the two columns, check whether the trade is even real.** The +2,004 B DGROUP was priced as the
    unavoidable price of the table shape. It was not unavoidable; it was the price of a **lazy encoding**.
    The starts were `LongInt` because the values are code points, but the highest is 129,940 and **no range
    straddles U+10000**, so a `Word` plus a page bias holds every one of them. Re-encoding as page-biased
    Words took **648 B off the binary AND 664 B off DGROUP** - both columns down, no trade at all, and the
    hot loop got *faster* because a start now loads in one instruction instead of two. So when you have
    decided "correctness costs N bytes of DGROUP", ask a second question: **does the data actually need the
    width I gave it, or is it wide because the natural Pascal type is wide?** Two rules that came out of
    it: (a) bound the data before choosing the type - let the generator PROVE the bound and refuse to write
    if it breaks (`tools/gen_punctsym.awk` asserts no straddle, page-1-is-a-tail, and every biased start
    fits a Word); (b) do not chase the last few hundred bytes into bit-packing - the 8086 has **no barrel
    shifter**, so unpacking a shifted field is a multi-iteration loop in the hot path, which is how you
    save 300 B and lose more than you saved in wall-clock time.
118. **⛔ REDUCING THE ENTITY SET BELOW 2,125 IS NOT AVAILABLE, AND 652/652 CANNOT BE USED AS EVIDENCE
    ABOUT IT.** CommonMark §2.5 defines the valid entity set by reference: "`&` + any of the valid HTML5
    entity names + `;` … `html.spec.whatwg.org/entities.json` is used as an authoritative source". Ship a
    subset and a valid entity renders as literal text where the spec requires the character - a
    conformance failure, not a tradeoff, and "CommonMark only" is a locked decision. **The trap: our whole
    suite exercises only 17 entity names, of which 4 are output-side auto-escapes and 2 are negative
    cases, so 11 real input entities are tested out of 2,125. We could delete 2,114 of them and stay
    652/652 green.** The 11 we do test are deliberately exotic (`&HilbertSpace;`,
    `&ClockwiseContourIntegral;`, `&DifferentialD;`, `&ngE;`), so a "keep the common ones" subset would
    have to be curated backwards from the spec examples to keep the gate green. **User decision
    2026-12-02: keep all 2,125 permanently; do not re-propose a subset.** `[MEAS 2026-12-02]`
119. **⛔ THE KEYSTROKE "RELIABLE CEILING" WAS NEVER A CEILING - THREE UNRELATED BUGS WERE WEARING ONE
    COSTUME, AND THE FIX IS "USE key code", NOT "TYPE SLOWER".** This project spent sessions typing at
    0.25 s (4 cps) on a number that measured exactly two points and misattributed the cause. Re-measured
    2026-12-02 on the 4.77 MHz floor with `tools/vmprobes/keyrate.pas`, scored by **byte-diffing the file
    the guest itself wrote** (never by reading hex off a screenshot - that is how wrong conclusions survive):
    per-character **`key code`** delivered **264/264 and 132/132 bytes exactly at ~54 cps**, and 35/35
    byte-exact at 0.25, 0.15, 0.10, 0.05, 0.02 and **zero** delay. The probe's backlog flag was **0 in
    every burst** and late arrivals **0** - **the 16-deep BIOS ring never filled, so "the 8088 keyboard
    ring overflows and drops silently" was simply false.** The three real causes: **(a)** one `keystroke`
    call carrying a whole string loses ~70 % of it **at any rate** (15→7, 42→12) - that was `tygsys`, and
    it looked rate-related only because the surviving tests were the per-character ones; **(b)** `keystroke`
    on a digit or `.` emits a **keypad** key, which with NumLock off is an extended key, so INT 16h AH=00h
    returns **ASCII `$00`** - a translation fault, identical at 0.25 s and 0.10 s; **(c)** a harness bug -
    Ctrl-Z is **key code 6**, and 44 is **`/`**, so the "stop key" had been Ctrl-`/` and ended nothing.
    **The general lesson: when a limit is attributed to the slowest hardware, measure the hardware before
    accepting it.** The probe distinguishes the failure modes directly - backlog > 0 means the guest fell
    behind (fix the consumer), backlog = 0 with a short count means the host never delivered (fix the
    sender). Opposite fixes; the old single number could not tell them apart. `[MEAS 2026-12-02]`
120. **A probe that exits after one measurement makes a sweep cost N launches, and that hides the result
    in the harness budget.** The first KEYRATE consumed one burst and quit; a 10-point rate sweep would
    have spent most of its wall time on 14 s floppy launches, so the sweep would have been cut short and
    the "ceiling" would again have been an under-measurement. v2 stays resident: **Ctrl-Z ends a burst and
    reports it, Ctrl-] summarises and quits**, so a whole sweep is one launch and the result fits on one
    screen. Related trap: sending the stop key **three times** for reliability appends two spurious empty
    bursts - harmless for counts, but it means the record separator `$00` is ambiguous when a burst also
    contains `$00` (which the digit fault produces), so parse bursts by *count*, not by splitting on `$00`.
    `[MEAS 2026-12-02]`


1. **GNU `tar` is broken under Rosetta-in-container** (ENOSYS) — extract with Python `tarfile`
   (`filter="fully_trusted"`) or on the host. `apt`/coreutils/Python are fine.
2. **Webserver binds `127.0.0.1`** — set `webserver_bind_address = 0.0.0.0` **and**
   `webserver_allow_remote = on` in `[webserver]`. **Requests must carry `Host: localhost`** (the
   container IP or `127.0.0.1:8386` returns `Forbidden`), and **the API token is regenerated on every
   DOSBox start** — re-read it after restarting.
3. **`container commit`/`container export` are BROKEN** here (exporter chokes on the sparse 550 GB
   `rootfs.ext4`) — use the COW-clone file swap.
4. **Stale X11 locks persist** across stops; `start-stack.sh` clears `/tmp/.X99-lock` and
   `/tmp/.X11-unix/X99` first. After `container start` only `sleep infinity` runs — start the GUI
   stack explicitly. `start-stack.sh` can falsely report "already running" when only **zombies**
   remain (PID 1 is `sleep`, which never reaps): check
   `ps -eo pid,stat,comm | grep -w dosbox | grep -v Z`; if none are live, start DOSBox directly.
   **Never two DOSBox instances** (symptoms: `Unauthorized`, empty API replies). Clean up with
   `pkill -9 -x dosbox` — **never `-f`**, which kills your own exec session. A `kill -9`'d dead
   DOSBox leaves an unreaped ZOMBIE that still shows high `%CPU`; it is harmless but looks like a
   second instance, so expect zombie rows.
5. **Boot can stall at "Booting from drive C…"** on the first try after a fresh stack start: clean
   shutdown → start-stack → mount → boot. Confirm with the PNG frame.
6. **Read app state from guest memory, not screenshots.** `GET /api/v1/video/frame` returns **JPEG**
   (starts `FF D8 FF E0`), not PNG — save it as `.jpg` and upscale that (the old "strip to `\x89PNG`"
   recipe produced a 1-byte file). `GET /api/v1/video/text` (and `screen.sh`) **show nothing while the
   app runs** — the app writes directly to video memory. Better: `GET /api/v1/memory/<seg>/<ofs>/<len>`
   returns **raw bytes**, accepts hex or decimal — read 4000 bytes from `0xB800` (colour) or `0xB000`
   (mono) and take every even byte. That is a text terminal with no GPU and no vision calls.
   Frame is 720×400; `?mode=raw` gives the native framebuffer. `/video/text` can lag the frame by 1–2 s.
7. **This DOSBox does not reproduce real adapter rendering faithfully — unreliable for display work;
   the real 86Box VM is ground truth.** Measured: mode 3 renders attribute nibbles swapped vs the
   standard convention on the default machine type but both swapped and unswapped identically under
   `machine=cga`; mode-7 reverse video renders on `svga_s3` but not on `machine=hercules`.
   **Never "fix" display attributes to look right in this DOSBox** — that has broken real hardware.
   Adapter switching for the emulator: append `[dos] machine=cga|hercules|svga_s3` to the conf (back it
   up first — `/root/dosbox-conf-backup.txt`). This is the **container's** DOSBox conf, never an 86Box config.
8. **Test binaries need 8.3 names** on DOS 3.3. DOS 3.3 has **no `MEM` command**; `dir /p` and `more`
   swallow injected keystrokes — use plain `dir`. **A program that prints and exits beats one that
   waits for a key.**
9. **The input API lies: it returns `200 {"events_scheduled":N}` and silently drops the keystroke**
   (~50% drop rate even 2–3 s apart; an `alt+<letter>` combo reliably wedges it into persistent **409**).
   `POST /api/v1/input/*` also returns 409 while a previous burst drains, and a rejected keystroke is
   lost. **Never assume a key landed** — verify by reading the **BIOS keyboard-buffer head at
   `0040:001A`** before and after; if it did not advance the guest never received it. Use `/root/ks.py`.
10. **`0040:001A` head/tail is also the hang detector.** head advanced + tail caught up → consumed.
    **head frozen across retries → the guest is wedged** (a hung app never services the keyboard
    controller). This is how the export hang was confirmed, and it beats reading the screen.
    **A wedged guest swallows typed commands into the hung app, not `COMMAND.COM`** — a "successful"
    relaunch may just be the old frozen screen. **Reboot before every test run.**
11. **Injected keys DO reach a running app** (re-tested: `esc` exited cleanly and the text API then
    showed `A>`). Two earlier "keys ignored" reports were the app frozen inside a test-only probe.
    So the container is a valid fast loop for the TUI **with delivery-checked keystrokes**.
    **A pager left open swallows your next typed command** — send a key to clear it, then re-issue.
    `doskey.py` alone cannot tell a dropped key from an ignored one; `dostype.py` appends Enter and
    can execute the highlighted menu item. **Shift+Tab reverse-walk does not work here** (arrives as
    an extended code and is ignored); Tab-forward works.
12. **Headless DOSBox's CON device fails.** A program that `WriteLn`s to stdout dies after ~a dozen
    lines with `General Failure error reading device CON` / `Abort, Retry, Ignore, Fail?` and waits for
    a key. **Probe programs must log to a FILE on C:** (`Rewrite`/`Append` + `WriteLn` + `Close` per
    line) — reliable, and readable host-side with `mtype`. "stdout of a short-lived .EXE is visible at
    the prompt" is **only true for short output**.
13. **⚠ Do NOT hand-roll INT 21h AH=36H (free disk space) via `Intr()` — the numbers come back wrong.**
    Measured on a 360 KB disk with 8,192 B free: `CX=512 BX=2790 DX=2847`, product **−228,084,736**; for
    a non-existent D: it returned A:'s values instead of `AX=FFFF`. The RTL's **`DiskFree`** (system
    unit, no SysUtils) measured it correctly. Two traps: `DiskFree` takes a **Byte drive NUMBER where
    0 = default, 1 = A:, 2 = B:** (our internal 0-based number is `d + 1`) and returns **−1** for an
    unknown drive. Generalise: on 16-bit, prefer the RTL over hand-rolled register arithmetic, and
    never trust a product of three 16-bit registers.
14. **A full disk on DOS 3.3 produces DOS's own `Abort, Retry, Fail?` drawn over the app, then the app
    waits for a key.** The app installs **no INT 24h handler** (the only hook in the app is the INT 1Bh
    break guard - see the interrupt-hooking constraint under *Decisions (locked)*) —
    which is exactly why export **pre-flights free space**: DOS 3.3 has no "disk full" INT 21h error to
    catch (MS-DOS 3.3 PG Table 1.15 lists 1..35, 36..49 Reserved; code 39 is DOS 4.0+ extended-error only).
15. **A: is fine for READING but writes are ERRATIC, not reliably write-protected** — a probe write once
    landed on the mounted image and survived onto the user's hand-test floppy. Never write to A: in tests.
16. **`POST /api/v1/drive/swap {"drive":"A","image":"/abs/path"}` swaps A:'s image at RUNTIME** — put
    throwaway binaries on a fresh 1.44 MB image and swap it in, which removes the whole
    shutdown→`dd`/`mcopy`→`dd`→restart cycle (~90 s/run). Only the image being swapped in must not be open.
    **An empty B: with A: unmounted causes an infinite "Insert diskette… strike any key" loop**, only
    recoverable by rebooting DOSBox — never switch to an absent drive in a script.
17. **Frame captures via `container exec … cat f.png > local.png` get banner junk prepended** — strip
    everything before the magic bytes.
18. **An empty filename binds a `TextFile` to CON, with NO error.** `Assign(f,'')` + `Rewrite` succeeds
    (`IoResult=0`) and writes to the screen; `Reset` succeeds and the first `ReadLn`/`Eof` **blocks
    forever on the keyboard**. `{$I-}` does not help — there is no error to read. This fakes a "hang"
    and eats injected keystrokes as file input. **Reject an empty path before `Assign`.** (Was written
    up under *OPEN BUG*; that write-up was pruned as irrelevant to T1 - the landmine itself stands.)
19. **`dosbox-p2`** — the isolated second container (API on host **8387**). See the dedicated
    *Second container `dosbox-p2`* section for everything: layout, the C: staging dance, and the
    zero-typing run loop. (Historical note: it was cloned before `ks.py`/`doskey.py`/`doslowsype.py`
    existed, so those had to be copied over from `dosbox-test`; they are there now.)
20. **`printf` MANGLES batch files - this manufactured a fake bug.** `printf "b:\u1.md"` reads `\u1` as
    a Unicode escape and emits `b:^A.md`, so the program got a garbage path, `ReadFileAll` failed
    ("Open failed"), and the app exported an **empty** document - which a previous session recorded as a
    size-dependent engine crash in ordered lists. **Write `.BAT` files with a heredoc + `sed 's/$/\r/'`
    (or base64), never `printf`.** Always confirm the argument arrived: log `curfile=` and `nlines=`.
21. **A crashed process LOSES ITS OWN LOG WRITES.** Append+close-per-line survives, but a hard death
    truncates the file and you draw false conclusions from it. **Detect the fault and `Halt(0)`
    explicitly** so the log flushes - that is what finally made the trace trustworthy.
22. **Reading an EXISTING file out of a mounted image returns a STALE snapshot** - mtools sees old
    clusters even after a clean emulator shutdown. **Write each run's trace to a FRESH filename** (new
    files read back correctly); `copy tr.log t1.log` after each run works.
23. **`GET /api/v1/memory/...` and `/video/text` can return data from a PREVIOUS boot.** A supposedly
    "crash-surviving BDA trace channel" read this way reported identical values across boots, and the
    screen showed a batch that had already exited. Treat memory/video reads as untrusted; **files are the
    only reliable channel.** `GET /api/v1/memory/0x40/0x6C/2` (BIOS tick) does read live - use it to tell
    "wedged" from "still running" (18.2 ticks/s).
24. **Unquoted heredocs silently eat `$`-prefixed trace codes** (`$49` -> empty), corrupting instrumented
    sources. Always `<<'EOF'`. `container exec -i dosbox-p2 bash -s <<'OUTER'` with an inner `<<'PY'`
    works, but `exec -i` itself is flaky (once returned exit 7 having run nothing) - prefer `bash -lc`
    with a **base64** payload for anything containing backslashes or `$`.
25. **DOS 3.3 has no `%ERRORLEVEL%`** (DOS 4+); use `IF ERRORLEVEL n`. For typing into the guest,
    `doslowsype.py "text" 8` + `doskey.py enter` is reliable where `dostype.py` intermittently returns
    `HTTP 409` and silently drops the whole command - and a dropped command looks exactly like a program
    that produced no output, so **always confirm the run actually happened** via a fresh marker file.
26. **The `/dos/tl*.DSK` floppies read back `General Failure error reading drive B` in-guest** even
    though their BPBs are byte-identical to a known-good image and mtools reads them fine. **Do not
    debug the floppy - stage probes on C:** (the `322-raw.img` dd dance). The `catch` probe lost a whole
    run this way because it still read `b:\t01.md`; retargeting it to `c:\t` is what finally produced data.
27. **`dosbox-p2` boots with zero keystrokes** - its DOSBox conf `[autoexec]` mounts C:/B: and runs
    `boot -l c`; wait ~24 s and check `/video/text` for `C>`. Conf backup:
    `/root/dosbox-conf-backup.txt`. Full run loop: *Second container `dosbox-p2`* section.
28. **A `.BAT` invoked with arguments gives the program an empty `ParamStr(1)`**; `Assign` then binds the
    file to **CON** and `Reset` blocks forever (see gotcha 18). Also: **FPC's runtime-error text goes to
    the console, not stderr - `2>` captures nothing.**
29. **DOS 3.3 honours only ONE redirection per command**: `prog > f 2> g` silently drops the first.
30. **Exceptions DO work on i8086, but only if `SysUtils` is linked** - a bare `try` fails with
36. **`run_python`'s sandbox cannot run host compilers** — it is an in-memory filesystem with no host
    access, so `subprocess` on `/opt/homebrew/bin/fpc` can never work. Use it for **text patching
    only** (it is excellent at that, and it structurally cannot corrupt the repo); do build/test loops
    in `shell_command`. Wasting three round-trips rediscovering this is a recorded loss.
37. **Never hand-quote `sed -i` through `container exec bash -lc '…'`.** The nested quoting silently
    ate `$V` and the backslashes and produced `LOGNAME = 'c:\.log'` — a wrong log path, silently.
    **Write the commands to a file and pipe them in**: `container exec -i dosbox-p2 bash -s <
    script.sh`, using a **quoted** heredoc inside. Inner `python3 - <<'PY'` heredocs work fine at that
    level, and are the reliable way to edit a file inside the container.
38. **`/video/text` goes blank or returns garbage while a probe runs** — it showed only `C>E` long
    after the batch had moved on, and once returned mojibake. **Log files are the only trustworthy
    channel.** Use the screen solely for the `ECHO RAN En` markers; read the logs after a graceful
    shutdown (gotcha 22). **`mdel` the log names on C: before every staging pass** or you read the
    previous run's file.
39. **Probe observer effect is severe here.** Adding health checks *inside* `Parse`'s loop moved the
    failure (E5 failed at k=16; E6, four checks deeper, hung at k=8) because the checks and their
    locals change the stack frame and the allocation order. **Prefer semantic no-op ablations over
    added instrumentation**, keep the instrumentation's static arrays small, and always re-run the
    unmodified control build in the same boot.
40. **Guard every 16-bit pointer trick with `{$ifdef CPU16}` or the native Mac smoke-test dies.**
    `Move(p, fr, 4)` on a far pointer reads 4 of 8 pointer bytes on aarch64 and then dereferences
    garbage → `Runtime error 216` inside `Parse`, which looks exactly like a real engine bug. Guard the
    **body**, keep the `Length()` recording, and the native build stays runnable as a 652/652 check.
41. **`fpc` native has no `MemAvail`/`MaxAvail`** — a probe that calls them is DOS-only; stub them
    under `{$ifndef CPU16}` if you want the driver to syntax-check on the Mac.
42. **Probe statics eat DGROUP fast.** Five `array[0..51] of packed record … array[0..15] of Char
    end` arrays busted DGROUP by **2,176 B**. `PBM=34` with a 12-byte payload fit at 55,504.
    Compute record-size × count × array-count before compiling, and check `bytes data` in the summary.
43. **There is no `container cp`.** Push with `container exec -i <c> bash -c "cat > /abs/path" <
    localfile` (**the `-i` is mandatory** or the file is empty) and pull with
    `container exec <c> cat /abs/path > localfile`. `mktemp -d` directories on the host are not
    reachable from the container, so stage into a fixed host dir.
44. **A probe that hard-hangs leaves the batch stuck at its `ECHO` marker** — that IS the result (the
    clean control E0 hangs, so the fault reproduces as a hang, not only an exception). Don't wait for
    a completion marker: poll twice, then shut down and read the partial log.
    "Identifier not found". Adding `SysUtils` to a probe can bust the 64 KB DGROUP ceiling, so check
    `bytes data` in the compile summary after adding it.
31. **`mkfs.vfat -s` is sectors-per-cluster, not sectors-per-track.** `mformat -f 1440` needs the file
    to be **exactly 1440 KiB**.
32. **The i8086 long-string header is 4 bytes** (`refcount` Int16 at `data-4`, `length` Int16 at
    `data-2`) - **not the 12 bytes assumed on 32-bit.** Measure offsets before reasoning about
    "one block past the end" arithmetic; a whole prior investigation was misdirected by this.
33. **Never do file I/O inside a `SetMemoryManager` hook.** Two guard-allocator attempts were rendered
    useless because the memory manager logged to a file, and the logging itself allocated - so the
    instrument perturbed the very heap it was watching. Keep the trace ring buffer in **static memory**
    and dump **exactly once at exit**.
34. **A header word that reads as ASCII is document text, not corruption.** On this bug every
    "corrupted header" reading (`$6F64`="do", `$6961`="ai") decoded to bytes of the source line. Before
    theorising about a smash, **print the bytes and check whether they are text** - and make test inputs
    **distinct per line** so a bad pointer names the line it came from. Identical filler lines make the
    fault undiagnosable.
35. **`edit_file_tool` can fail to match a string that plainly exists** (seen with a backtick+quote
    sequence). Don't burn tokens retrying: rewrite the surrounding text to remove the offending span, or
    delete the line by number with `sed -i '' 'Nd'` after taking a scratchpad backup. **Never recover by
    writing the whole file** - a full-file write once wiped `rules.md`.

45. **⚠ Boot in `dosbox-p2` takes ~30 s and a probe's own run time is not negligible.** Killing the
    guest at ~25 s truncates the probe *mid-write*, which looks **exactly** like a hang: a
    created-but-empty log file, no `ECHO` marker, high CPU. This produced a completely false
    "the guard allocator hangs" conclusion, undone only by running a control. **Poll for the batch's
    `ECHO …DONE` marker with 10 s polls for at least 6 polls (~60 s after the stack starts) before
    calling anything a hang, and never conclude a hang without a control build in the same boot.**
46. **To find where a probe dies, write ONE FRESH FILE PER STEP** (`Rewrite` only, never `Append`):
    `C:\A1.LOG`, `A2.LOG`, … `mdir` alone then shows how far it got, and the result does not depend on
    `Append` working. A multi-line append log cannot distinguish "died here" from "killed mid-write".
47. **Call the REST API from INSIDE the container with `-H "Host: localhost"`** (gotcha 2) — the
    host-published port did not answer for me at all. **`/video/text` can start returning
    `{"error":"Internal server error"}` while the guest is wedged; `/video/frame` keeps working**, so
    fall back to the frame and read it with your own vision.
48. **FPC is case-insensitive:** `function B(b: Boolean)` fails with `Duplicate identifier "b"`, and a
    procedure named `S` collides with a `string` var named `s` — the latter is nastier because it
    parses as a string index and reports `Syntax error, ";" expected but "(" found`.
49. **`GetMemoryManager` hangs on i8086 and `SetMemoryManager` kills the program** — see *A
    user-installed memory manager is impossible on this target* under T1. Never propose a custom
    allocator. `MemAvail` for a small probe in this guest is ~485–492 KB.
50. **`-FU<dir>` (capital) sets the unit *output* dir and fails with `Can't create archive file` if the
    dir does not exist; `-Fu<dir>` (lowercase) is the unit *search* path.** They differ by one letter.

### ~~Second container `dosbox-p2`~~ - DELETED 2026-12-01 (user order); `dosbox-test` is the only one
`dosbox-p2` no longer exists. **Everything of value was salvaged into `dosbox-test`** and verified:
`/root/t1` (clean engine, md5-identical to repo `core/` + `dos/markit.pas`), `/root/x/src/` (the T1
probe sources `heapcan`, `heapcan2`, `rbis`, `mbis`, `w2bis`, `w3bis` .pas), `/root/sizes/inputs/` (**14
of the 51** numbered inputs - `t01,t02,t04,t06,t08,t10,t12,t16,t20,t24,t32,t40,t48,t51`; regenerate the
rest), `/root/p2salvage/p2src2.tgz` (1,002 files - the whole probe corpus, 6.4 MB gz), and the size rig
`/root/p2/{build,dg,syms,who,graph,netdiff}.{sh,py}` - **the rig was always in `dosbox-test`, never in
the p2 container, which is why its path reads `/root/p2/`.** A second copy of the corpus is in the
session scratchpad. The run-loop method below still applies to `dosbox-test` unchanged, **except** that
`dosbox-test`'s DOSBox does *not* auto-boot C: - use the mount + `boot -l c` sequence from the
*Container + DOSBox* section. **`/root/sb.sh <dir> [flags]` is the session's build script: fresh dir,
`-O2 -Os -Xm`, prints `exit=`, `size=` and `dgroup=` in one line - use it for every size measurement.**

*(Historical, kept for the method:)*
- APFS clone of the devready image. **API on host port 8387** (in-container still 8386); token
  `/root/.config/dosbox-automation/webserver/api_token`. Helpers present: `/root/doslowsype.py`,
  `/root/doskey.py`, `/root/ks.py`, `/root/start-stack.sh`.
- **⛔ never sync `dosbox-p2`'s `/dos/markit35.DSK` back to Dropbox - it is stale.**
- **Layout:** `/root/t1` = clean md5-verified engine sources (**always build from here**);
  `/root/b19` = fresh build 19 (188,454 B); `/root/sizes/inputs/t01..t51.md` = the numbered 60k inputs;
  probe sources mirrored in scratchpad `q1/probe/`. `/dos/` holds ~30 leftover `.DSK` scratch images -
  harmless clutter, not pruned.
- **C: staging dance** (mtools cannot auto-detect the FAT16 partition in `322-raw.img`):
  `dd if=/dos/322-raw.img of=/tmp/cpart.img bs=512 skip=40 count=65480` → mtools on `/tmp/cpart.img` →
  `dd if=/tmp/cpart.img of=/dos/322-raw.img bs=512 seek=40 conv=notrunc`.
  **⛔ Never write to an image while the emulator is live** - shut DOSBox down first.
- **Zero-typing run loop (the method that stopped us losing whole runs to dropped keystrokes):**
  `pkill -9 -x dosbox` → do host/mtools writes → put the probe on C: and its name in the C: image's
  `AUTOEXEC.BAT` → `rm -f /tmp/.X99-lock /tmp/.X11-unix/X99; nohup /root/start-stack.sh &` → ~30 s →
  read `/video/text` for the `ECHO … DONE` marker → `POST /control/shutdown` → sleep 8 →
  `pkill -9 -x dosbox` → **only then** `mtype`/`mdir` (reading while live returns stale data, gotcha 22).
  Write `.BAT` files with a **quoted** heredoc + `sed 's/$/\r/'`. **Restore `AUTOEXEC.BAT` to a single
  `\r` byte when finished**, or every later boot re-runs the probe.
- **Native conformance check needs no container:** copy `core/*.pas`, `core/*.inc`,
  `tests/cm_test.pas`, `tests/spec_data.inc` into a **fresh** `/tmp` dir and run
  `/opt/homebrew/bin/fpc -Cr -Co -Ci -FU. cm_test.pas && ./cm_test` → expect `Pass: 652 Fail: 0`.
  A stale `cmark.ppu` in any `-Fu` dir silently compiles the old unit.

## Disk image hygiene (USER ORDER, 2026-11-30)
**Wipe and reformat a disk image every time a new build goes on it** - applies to BOTH disk images.
Do not accumulate old binaries on a scratch disk: build a fresh 1.44 MB FAT12 image rather than deleting
files off a nearly-full one. Deploys still require the user's explicit word.

### The four per-VM agent test disks (2026-12-02) - and how to get data to a VM
`mktest-A/B/C/D.DSK` in the repo root, one per agent VM, 1,474,560 B FAT12 (`mformat -t 80 -h 2 -s 18`),
labels `MKTEST_A`..`MKTEST_D`, 7 files each: `MARKIT.EXE` (build 22, 155,708 B, md5 `093b439d…`),
`SAMPLE.MD`, `SAMPLE2.MD`, `GFMREF.MD`, `ENT3.MD`, `README.TXT`, `KEYRATE.EXE`. **The only difference
between them is the volume label** - contents are identical, so which one sits in which VM does not matter
functionally; identify a VM by its **window title**, not by the disk label. Gitignored (binaries, not source).
**`mktest.DSK` (the old shared disk) is superseded - it still carries the Batch 3 build. Leave it alone.**
- **⛔ The floppy image CANNOT be hot-swapped while its VM runs** (86Box caches the directory at open).
  **The workflow the user confirmed: `kill -9` the VM → rewrite the image → start the VM, and it picks the
  changes up automatically.** This is the way to get files and instructions into a test system, and the way
  a guest writes (`KEYRATE`'s `KR.TXT`) get back out. Never `mcopy` into an image a VM has open.
- **A guest write changes the host image file**, so after a run the image md5 no longer matches its siblings
  - that is expected, not corruption. Identify which image a VM used by its **mtime**, then read it.
- **Host has no mtools**: all image work happens in the container, then `container cp`/base64 out.
  **When piping a file INTO the container with `container exec -i`, the `< file` redirect is mandatory** -
  omitting it produced a 0-byte image and a misleading `could not read boot sector` once already.
- **`mktest.DSK` is CURRENT and GUEST-VERIFIED as of 2026-12-02 (Batch 3)** (user order "put the batch 3
  build on the test floppy first" - **this is NOT a deploy**). Image md5
  **`a0d995979e8ea186623e057cd93b4922`**, identical in container and repo; 1,474,560 B FAT12, label
  **`MKTEST`**, **wiped and reformatted from zeros** with the blessed geometry (`mkfs.fat -F 12 -s 1 -r 224
  -h 0` → 512 B/sec, 512 B/cluster, 1 reserved, 2 FATs, 9 sec/FAT, 224 root entries, 18 spt, 2 heads, 0
  hidden, 2880 sectors - verified field-by-field against the previous good image with `fsck.fat -v`),
  **exactly 2 files, no strays**: `MARKIT.EXE` **157,742 B** md5 `281eaf16feb8086de83482c5a4a108bd`
  (HEAD = Batch 1 + Batch 2 + Batch 3, built `-O2 -Os` in a fresh dir) + `SAMPLE.MD` 5,408 B md5
  `30182a275c03b807f205c69e8d18e229` (the repo's own sample).
  **Verified by booting MS-DOS 3.3 and running `A:\MARKIT.EXE`** - the UI renders (title `Untitled`, menu
  bar, cursor `00001:001`); the guest's own `DIR A:` confirmed 157,742 B before the run; the image md5 was
  **unchanged after running the app** (it writes no config, so launching is a pure read).
  **Superseded records:** the Batch 1 floppy (md5 `8423823831eb81556f62479fb26a69c6`, `MARKIT.EXE` 156,328 B)
  and the Batch 2 build (never put on a floppy) are gone from it.
  **The Batch 1 + Batch 2 + Batch 3 floppy is what to hand-test**: it carries the keyboard fix (Shift+Tab
  and AT-class `Alt+letter` have never been pressed by anyone - the container cannot inject modifiers), the
  volume-label / save-free-space / quit-path fixes, and the export-safety work. What hand-testing can add
  beyond the container: real modifier keys, real video, and a >= 2,050-line export (which should now die
  without freezing the machine and leave **no** output file - see the Batch 3 ladder in BUG T28).
  ⚠ **THE FIRST ATTEMPT AT THIS IMAGE WAS BROKEN AND THE USER CAUGHT IT FIRST** - see gotcha 109. The
  bad image (md5 `a3d7d287d793b749ce550b1be42db364`, `mkfs.fat` defaults) gave **"Error in EXE file"** on
  a real DOS 3.3 VM. **That md5 is dead - if you see it, the image is the broken one.**
  ⚠ **`markit35.DSK` was not touched** - never written, md5 verified unchanged at
  `f9151bb4e83eb951fc9dd9ff3336eaa7` in both repo and container, matching the build 21 record.
  ⚠ **The build-number trap:** this binary still reports **build 21** in About, because `APP_BUILD` is
  only incremented on a deploy. It is **not** build 21 - it is build 21 + Batches 1, 2 and 3.
  About cannot tell any of them apart, so identify the test floppy by its **`MKTEST` label** and its
  `MARKIT.EXE` size **157,742 B** (deployed build 21 is 163,978 B). If hand-testing needs an unambiguous
  About string, bump `APP_BUILD` on request - do not do it silently.
  ⚠ **Batch 1's keyboard fix is on this disk but is NOT behaviour-verified** - the container cannot
  inject modifier keys (gotcha 107), so Shift+Tab and AT-class `Alt+letter` have never actually been
  pressed. Hand-testing this floppy is the first chance anyone will get to see them work.
  **`mktest.DSK` is gitignored** (`.gitignore:21`) like every `.DSK`, so there is no commit for it; the
  record above is its provenance.


## 86Box agent loop — THE TESTED PROCEDURE (follow verbatim; do NOT re-derive)
**No VM names are recorded here on purpose.** Never assume a VM name, CPU class, RAM, guest DOS
version, adapter, or which drive holds the scratch floppy: **ask**, then confirm drive letters in-guest.
Config lives at `~/Library/Application Support/86Box/Virtual Machines/<name>/86box.cfg` — **read-only, never edit.**
- **Relaunch (MUST include `--nohook`):**
  `open -n -a 86Box --args --vmpath "$HOME/Library/Application Support/86Box/Virtual Machines/<vm>" --vmname <vm> --nohook --noconfirm`
  then `sleep 8; pgrep -fl "vmname <vm>"` → `<vmpid>`; prompt appears ~25–40 s later.
  **`--nohook` is mandatory** — without it the window lives on another Space and cannot be captured.
- **Step 2 — window rectangle (no special permission):** compile `rect.swift` (uses
  `CGWindowListCopyWindowInfo`, works from any process) into the **scratchpad** once per session, then
  `./rect <vmpid>`. **`onscreen=true` is the pre-check for everything** — if false, the window is not
  on the active Space and **no capture can show live content**: say so and stop rather than trying
  capture tricks.
- **Step 3 — read the screen:** `screencapture -x -R<x,y,w,h> shot.png` (**always `-R`, never `-l`**),
  then upscale **4× nearest-neighbour** before reading (`run_python` + PIL `Image.NEAREST`; quick
  alternative `sips -z h*4 w*4`). Verified readable at the user's current window size (a full `dir a:`
  listing read correctly off a 4× upscale) — **do not ask the user to resize, move, or focus the window.**
  ⛔ **`screencapture -l<windowID>` is BANNED** — it returns a stale frozen frame whenever the window
  is off-Space or covered and produced byte-identical "screenshots" while the guest was typing.
  `CGWindowListCreateImage` is always nil on this macOS; ScreenCaptureKit is unreachable from a snippet
  runner. There is **no occlusion-proof capture path.** When in doubt read the window **title bar** —
  the user's own VM windows can sit exactly on top of ours. `sips -c` silently does nothing if the crop
  touches the bottom edge — re-check `pixelHeight`. **Never compare frames by md5 to detect change** —
  the blinking cursor rewrites the frame constantly; view the PNG.
- **Step 4 — typing: System Events, process frontmost, ONE KEY CODE AT A TIME.**
  `tell application "System Events" → tell (first process whose unix id is <vmpid>) → set frontmost to
  true → delay 0.5` then one `key code <n>` per character, then `key code 36` (Enter). Re-issue
  `set frontmost to true` at the start of each burst. Enter = `key code 36`; wait 1.5–3 s after Enter
  before capturing. Arrows 123–126, Alt = `keystroke "f" using option down`.

  **⛔ THE "0.25 s / 4 cps RELIABLE CEILING" IS REFUTED — DO NOT TYPE AT 0.25 s, AND DO NOT BELIEVE
  THE RING-OVERFLOW STORY.** Measured 2026-12-02 on the slowest machine (8088 @ 4.77 MHz, DOS 6.22) with
  `tools/vmprobes/keyrate.pas`, scored by byte-diff of the file the guest itself wrote, not by eye:

  | injection method | sent | received |
  |---|---|---|
  | `key code` per char, 0.25 / 0.15 / 0.10 / 0.05 / 0.02 / **0 s** | 35 | **35, byte-exact, every run** |
  | `key code` per char, zero delay | 132 | **132 exact** (~57 cps) |
  | `key code` per char, zero delay | 264 | **264 exact** (~54 cps) |
  | `keystroke` per char | 35 | 35 arrive, but `1 2 3 .` come through as `$00` |
  | **`keystroke` BULK** (whole string, one call) | 15 | **7** (`tyg·sys`) |
  | **`keystroke` BULK** | 42 | **12** (`the jr  dog `) |

  The probe's backlog flag (another key still queued in the BIOS ring) was **0 in every burst**, and late
  arrivals were **0**. **The 16-deep keyboard ring never came close to filling.** So the old
  "the 8088 keyboard ring overflows and drops silently" explanation is **wrong** — nothing overflowed.
  Three unrelated things were merged into one fake "rate ceiling":
  1. **`keystroke` carrying a whole string loses ~70 % of it, at ANY rate.** That is what `tygsys` was.
     It is a System Events bulk-delivery fault, NOT timing, which is exactly why "0.25 s fixes it" looked
     true: the fast tests that survived were the per-character ones. Reproduced at will, at zero delay.
  2. **`keystroke` with a DIGIT or `.` is silently wrong** — it arrives as a **keypad** key, which with
     NumLock off is an extended key, so INT 16h AH=00h hands back **ASCII `$00`** (measured directly,
     confirming the old keypad theory's mechanism) and the guest reads End/PgDn instead of the character
     (`mk16p sample.md` landed as **`mkrp samplemd`**). Fixed by explicit key codes, which are 100 % clean.
  3. **A harness bug, not a guest limit:** Ctrl-Z is **`key code 6`** (Z). `key code 44` is **`/`**, so
     "Ctrl-Z" built from 44 was Ctrl-`/` and ended nothing — it looked like dropped input.

  **USE THIS TABLE (verified, `tools/vmprobes/ty.sh`):** letters
  `a`=0 `b`=11 `c`=8 `d`=2 `e`=14 `f`=3 `g`=5 `h`=4 `i`=34 `j`=38 `k`=40 `l`=37 `m`=46 `n`=45 `o`=31
  `p`=35 `q`=12 `r`=15 `s`=1 `t`=17 `u`=32 `v`=9 `w`=13 `x`=7 `y`=16 `z`=**6**; digits
  `0`=29 `1`=18 `2`=19 `3`=20 `4`=21 `5`=23 `6`=22 `7`=26 `8`=28 `9`=25; `space`=49 `.`=47 `,`=43 `/`=44
  `-`=27 `=`=24 `;`=41 (so `:` = 41+shift) `'`=39 `[`=21 `]`=**30** (so Ctrl-] = 30+ctrl) `\`=42 `` ` ``=50
  `tab`=48 `enter`=36. Uppercase and `: _ ? "` = base code **using shift down**.
  **A backslash cannot be used as a bash `case` pattern** (the quoting is re-interpreted and it silently
  falls through to "no key code") — compare it with `[ "$1" = "$BS" ]` before the case.

  **STILL MANDATORY — and these are SAFETY rules, not rate rules.** Reliable fast injection does NOT
  relax them, because a keystroke the harness mis-targets lands in the user's editor or chat, not in the VM:
  **one line per burst**; type it *without* Enter, capture, confirm the echo **character-for-character**,
  **then** send Enter; if a keystroke does not appear send no more, re-activate and re-check. Typing into
  a VM **steals the user's keyboard** — get a hands-off window first. **Ctrl-C does not terminate a guest
  app.** **A bare Alt must be a HOLD** (`key down 58`, hold 1.2–1.5 s, `key up 58`); an instant
  `key code 58` lands only sporadically, which can misleadingly look like "the harness can't press Alt".
  **Overlapping VM windows make region capture lie:** `screencapture -R` grabs whatever is ON TOP of that
  screen region, so it returns a perfectly readable screenshot of the **wrong machine**. Make the intended
  VM frontmost immediately before capturing (the typer already does) and re-read the rect every time —
  86Box moves windows between launches.
  Working helpers, now committed: `tools/vmprobes/ty.sh <vmpid> ks|kc|ksbulk|ctrlz|ctrlq <delay> <text>
  enter|noenter` (`DRY=1` generates the AppleScript and exits without touching the keyboard — use it to
  catch a mapping bug instead of corrupting a prompt) and `tools/vmprobes/cap.sh <vmpid> <name>`.
- **Step 5 — DEAD ENDS, spend nothing on these (all re-tested 2026-11-30):**
  `AXUIElementPostKeyboardEvent` (including the Xcode `RunCodeSnippet` + `dlsym` recipe) **returns 0 and
  delivers nothing** — the earlier "proven (`echo hello` landed)" claim was a *delayed* System Events
  delivery from a previous test; `CGEvent.postToPid` does not deliver; a locally compiled AX helper gets
  `kAXErrorAPIDisabled` (-25202) because only Xcode's runner is Accessibility-trusted; `AXRaise` steals
  focus and still does not fix capture. **Xcode MCP is no longer part of this loop at all.**
  Swift + AX memory rule (this caused a SIGTRAP): bind the element first —
  `let app = AXUIElementCreateApplication(pid)` then `Unmanaged.passUnretained(app).toOpaque()`;
  inlining lets ARC release it and the next AX call traps in `_AXUIElementValidate`.
- **Step 6 — guest-side facts that cost time:** **`a:prog` does NOT change the default drive** — the
  letter applies to the program name only, so a relative file argument still resolves against C: (this
  produced a misleading `Runtime error 2`). Either send `a:` Enter first or pass a fully qualified path.
  Diagnostic programs live on the **scratch floppy**, so run them as `a:memprobe` from `C:\>` — and
  **`MEMPROBE.COM` on the current scratch floppy is a keyboard-ring diagnostic, NOT a RAM probe** (it
  prints `MEMPROBE2 keyboard ring pointers on 0040:`, swallows input ~5 s, and once supplied a bogus
  "free RAM" reading). **The floppy image CANNOT be hot-updated while a VM runs** (86Box caches the
  directory at open): always **kill VM → `mcopy` → relaunch**, and never `mcopy` into an image any VM
  has open, including the deploy image. **Never write or re-encode a VM disk** — a `qemu-img`
  raw→vpc round-trip once changed a disk's container geometry and 86Box refused the disk. **No VPC
  round-trips, ever.** Deliver test builds on the scratch floppy. If repairing a VM disk looks
  necessary, **stop and ask the user** — VM disks and their backups are the user's.
  A tiny standalone probe that reports through **BIOS teletype** is far faster than app-level guessing
  when display detection goes wrong — it is readable in any mode on any adapter, where direct
  framebuffer writes are invisible (`scratchpad/tu/vmdiag.pas`).
- **How to measure free RAM with the app loaded — SOLVED, use this.** DOS 3.3 is single-tasking, so put
  the probe **inside a test-only copy of the app**: capture `MemAvail`/`MaxAvail` into globals at the
  points of interest (first line of `main`, after load, at peak), then in `ExitApp` — after the video
  mode is restored and the cursor is at 1,1 — `WriteLn` them; the RTL prints them straight to the
  prompt, readable off a screenshot (build 16 reported `MKMEM 381836 381836 374176 368132`).
  ⚠ Two traps: `MemAvail` at exit measures *retained* memory, not peak — capture a peak separately; and
  **lazily-initialised structures never run** — the entity table is built on first entity lookup and
  `sample.md` contains no named entities, so loading it moves only ~7.7 KB. Force the path (parse a
  string containing `&amp;`) or the measurement proves nothing.
- **Timing expectations (upper bounds to poll in 10 s increments, never a licence to sleep):**
  relaunch → prompt ~30 s; **launch app from floppy ~14 s** (don't screenshot before ~12 s or you'll
  conclude it hung); a `/B` bench run ~60 s.
- **What this loop has proven:** the CGA black screen (fixed, verified), bare-Alt menu behaviour
  (verified at build 16), plain Save writing correct bytes to B:, clean exit restoring a normal prompt,
  correct rendering on CGA/EGA/mono, and that the harness — not the app — caused two earlier "bugs"
  (bare Alt, keypad digits).

## Symbolising a DOS crash address (PROVEN — use this instead of guessing)
1. Rebuild the **exact** crashing binary with **`-Xm`** and verify the output size matches byte-for-byte
   (that proves the map belongs to that binary).
2. Parse the map's symbol table (`SEG:OFF name` lines after the section table). Map segments are
   link-time; the loader relocates by **whole paragraphs**, so **the offset inside a segment is
   preserved** and only the segment number shifts by a constant.
3. The trace gives two segments; find the map-segment pair whose difference matches, which fixes the
   delta and identifies both unambiguously.
4. Worked example (build 16, `Runtime error 217 at $2820:2AEF`): the only pair with the right delta was
   `18B1`/`1120` → `SYSTEM_$$_DOUNHANDLEDEXCEPTION` (+0x85) ← `fpc_reraise` (+0x20) ← `_main` (+0x5E2),
   i.e. an exception escaping `main`. **217 = unhandled exception; `try..finally` does NOT catch.**
For deeper map work (per-unit totals, reference graph, symbol diffs) see
[`docs/size-audit.md`](docs/size-audit.md) → *Methodology (pass 2)* — including the three parsing traps.

## Binary composition (MEASURED, build 16 — use this instead of guessing)
Reproduce (~40 s, no guest): compile with **`-Xm`**, then aggregate by unit/segment. In the map, CODE
sections list size/owner on the *following* line while RODATA/DATA/BSS put them on the *same* line.

| unit | CODE | DATA(+RODATA) | BSS | STACK |
|---|---|---|---|---|
| `cmark.pas` (engine) | **59,482** | **34,370** | 13 | — |
| `markit.pas` (TUI app) | **30,603** | 3,016 | 12,340 | 16,384 |
| `cmarkutil.pas` | 8,762 | 11,642 | — | — |
| FPC `system.a` (RTL) | **38,945** | 874 | 1,990 | — |
| `dos.a` / `objpas` / `strings` | 1,703 | — | 22 | — |
| **totals** | **139,495** | **49,902** | 14,365 | 16,384 |

- The engine is 43% of code and the RTL 28% — **the runtime is bigger than the whole TUI app.** The RTL
  mass is long-string handling, the heap manager and exception tables, driven by using `string`
  everywhere plus `try/except`. That, not features, is the main lever left.
- **92% of the data segment (46,012 of 49,902 B) is the engine's constant tables** — the price of
  652/652. The user explicitly chose to **keep** them (−42 KB available, declined).
- **Static RAM ≈ 220 KB** (code+data+BSS+16 KB stack) plus heap and document buffer; the **16 KB stack
  is 7%** of the resident image.
- **⚠ DGROUP has a hard 64 KB ceiling and this app is close to it:** build 16 = 64,342/65,536
  (headroom 1,194), build 17 = 59,006, build 19 = **59,980 (headroom 5,556)**. Failure looks like
  `Data segment "DGROUP" too large (exceeds 64k by N bytes)`. **Check headroom after any change that
  adds static data.**
- Cost of the `/P` telemetry + `/B` bench: 2,514 B (1.3%) — cheap enough to keep, and **not** the cause
  of the growth. Largest app functions: `_main` 1,515 · `DrawStatusBar` 1,398 · `RenderAll` 1,394 ·
  `ListBrowserDir` 1,262 · `DrawBrowser` 1,054 · `LoadFile` 879 · `ExportHTML` 793 · `RunBench` 705.
- **Bench (build 16, agent VM, ms):** `tp11.3 ch135.4 fs67.2 cpu2475 fu217.8 ta197.7 bt2746`
  (`tp` typing path, `ch` full chrome redraw, `fs` full-screen write, `fu` worst case, `ta` all visible
  rows rebuilt, `bt` boot→first paint, `cpu` fixed 50k-add loop). Hot spots: `ch` 135 ms, `ta` 198 ms.
- **⚠ Tick-based timings are machine-relative** — the bench counts the emulated timer, so it is immune
  to host slowdown but only comparable to other runs on the same machine. **Never divide one machine's
  figure by an *assumed* figure for another to conclude "N× slower"** (the `cpu` baseline comment in
  `RunBench` is an unverified guess; no baseline has ever been measured on real hardware here). The
  user reports build 16 feels much less laggy than build 9.

## Compile recipes (PROVEN — use exactly these)
**Full DOS build (LARGE model):**
```
cd /root/tui   # markit.pas + cmark.pas + cmarkutil.pas + entities.inc + casefold.inc + punctsym.inc
rm -f cmark.ppu cmark.a cmarkutil.ppu cmarkutil.a markit.a markit-large.exe
/root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl-console \
  -Fu/root/tui -o/root/tui/markit-large.exe /root/tui/markit.pas
echo "COMPILE_EXIT=${PIPESTATUS[0]}"   # MUST verify 0 — `tail` in a pipe hides the real exit code
```
- **`-WmLarge` is LOCKED** (small model overflows the 64 KB code limit). `-CX -XX` smartlink required.
- **Stack size now comes from the SOURCE**: `{$M $2000,$0}` in `dos/markit.pas` sets the 8 KB stack, so
  the stock recipe needs no `-Cs` flag and a build cannot silently revert to the RTL's 16 KB default.
  Verify with `grep '^ STACK||STACK' MARKIT.map` -> `0x2000`.
- **`-O2 -Os` = −8,296 B** and is in the current *test* binary (user-approved), but **has never been
  VM-validated** — until it is, the shipped recipe is exactly the block above. **⚠ 2026-12-01: build 20
  was deployed built WITH `-O2 -Os` anyway** - see the deviation note in the *build 20 deploy record*.
  `-O3 -Os` −8,312;
  `-Os` alone −32; `-Xs` = 0 (no symbol table in a DOS EXE).
- **⚠ Compile every variant in a FRESH directory.** Reusing a directory with `.ppu`/`.o` silently links
  units built with different options and produces fake numbers (a bogus −7,256 B happened twice). Proof
  of a real rebuild: the log shows `Compiling …/cmark.pas` and ~8,100 lines.
- **Always re-stage the source before compiling:**
  `container exec -i dosbox-test bash -c 'cat > /root/tui/FILE' < <local file>` (`-i` required).
  **Re-stage + recompile + redeploy to C: before every guest test** — stale binaries caused misdiagnosis.
  `/root/tui/` holds leftover diagnostic programs — harmless clutter.
**Native CommonMark conformance (fastest check, on the Mac):**
```
mkdir /tmp/cm_check && cd /tmp/cm_check
fpc -Fu<abs-core> -Fu<abs-tests> -FE/tmp/cm_check <abs>/tests/cm_test.pas && ./cm_test   # expect 100% (652/652)
```
**A stale `cmark.ppu` in any `-Fu` dir is silently picked up and compiles against the OLD unit, faking
failures.** Clean scratch dir + absolute paths avoids it. Harness: `tests/cm_test.pas` +
`spec_data.inc` + `spec.txt` (652 cases); `build/fail_baseline.txt` = the original 147-failure baseline.

## Deploy workflow (PROVEN) — ONLY on the user's explicit word
1. Increment `APP_BUILD` in the app source. 2. Rebuild with the recipe above.
3. Graceful-shutdown DOSBox so the image flushes: `POST /api/v1/control/shutdown`, wait for exit.
4. `mcopy -ov -i /dos/markit35.DSK /root/tui/markit-large.exe ::/MARKIT.EXE`; verify with `mdir -i`.
5. Restart the stack, mount C: + A:, `boot -l c`, **run the app and confirm About shows the new build**.
6. Sync back: `container exec dosbox-test base64 /dos/markit35.DSK > /tmp/img.b64` then
   `base64 -D -i /tmp/img.b64 -o <workingdir>/markit35.DSK`; verify md5. (**Do not use `cat` for this -
   it now returns 0 bytes for binary content; gotcha 70.**)

### Build 22 deploy record (2026-12-02) — MECHANICALLY COMPLETE + LOADED ON REAL DOS 3.3, ABOUT-SCREEN AND HARDWARE OUTSTANDING
Ordered by the user: *"Deploy to floppy image."* Done and verified:
* `APP_BUILD` 21 -> **22** in `dos/markit.pas` with a build-22 changelog block; `APP_VERSION` unchanged at `v0.1.0`. Committed (`f5b4bcf`) **before** the image write, as the workflow requires.
* **Source<->binary proof, not an assumption:** the six working-tree sources (`dos/markit.pas`, `core/cmark.pas`, `core/cmarkutil.pas`, `core/casefold.inc`, `core/entities.inc`, `core/punctsym.inc`) were pushed to `/root/st_b22` and **md5-matched individually against the working tree** before building. Built `-Tmsdos -WmLarge -CX -XX -Xm -O2 -Os` in a **fresh** dir (`/root/b_b22`): **155,708 B / DGROUP 37,534** (headroom 27,998), 0 errors, `always false` warnings **0**, total warnings **3** (the deliberate NEW/DISPOSE trio). Binary md5 **`093b439da1a5768dd7b805c5a914f63d`**.
* `markit35.DSK`: `MARKIT.EXE` 163,978 -> **155,708**, `SAMPLE.MD` 5,408 unchanged, label **MARKIT**, serial **0B2F-07BD**, **no strays** (`mdir -i` before and after). **The binary written into the image was extracted back out and re-md5'd: `093b439d…`, identical to the build**, so the floppy provably carries exactly the committed source. Deployed image md5 **`f2ff7ad569ea7a95462745316d9c76b0`**, identical in the container and in the repo (synced with `base64`, per gotcha 70).
* **Pre-deploy backup** `~/markit-dos33-snapshot/markit35.DSK.pre-build22` (md5 `f9151bb4…`, = the build-21 image).
* **Loaded on target:** MS-DOS 3.3 booted from `C:`, deployed `markit35.DSK` mounted as `A:`, `DIR` on A: reads `MARKIT EXE 155708`, and **`MARKIT` launched from A: and came up normally** - menu bar and window frame drawn, `Untitled` notch present. **The deployed image's md5 is byte-identical AFTER the guest ran from it, so the guest wrote nothing to the hand-test floppy.**
* ⚠ **NOT verified: the About screen does not visually confirm 'build 22'.** About is reached only via Help -> About, which needs Alt/F10 plus arrow navigation, and **the container cannot inject modifiers or arrow keys** (gotcha 107 - the `input/type` endpoint is text-only and `input/key` is not available). What was established instead is the **md5 chain**: image `MARKIT.EXE` == `/root/b_b22/MARKIT.EXE` == built from six sources whose md5s match the working tree == working tree at `f5b4bcf`, which is the commit that sets `APP_BUILD = 22`. That chain proves the whole binary rather than one rendered constant, so it is stronger evidence than the About string, but it is **different** evidence and the on-screen string is still owed a human glance. **Carried into the user's hand-test and the Batch 9 pass.**
* **Recipe deviation carried forward:** built WITH `-O2 -Os`, same as builds 20 and 21 - **still never validated on the user's physical hardware.** See **T21**.
* **Outstanding:** two-VM full-feature checklist, the user's two physical machines (including the 64 MB DOS 6.22 box whose reported hang was never reproduced outside the container), and now also the About-screen build-number read.

### Build 21 deploy record (2026-12-01) — MECHANICALLY COMPLETE + GUEST-VERIFIED, HARDWARE OUTSTANDING
Ordered by the user: *"Deploy as a new build and make sure we're committed obvs."* Done and verified:
* `APP_BUILD` 20 -> **21** in `dos/markit.pas` with a build-21 changelog block; `APP_VERSION` unchanged at `v0.1.0`. Committed **before** the image write.
* All six sources pushed to `/root/stage` and **md5-matched against the working tree** before building; built `-Tmsdos -WmLarge -CX -XX -Xm -O2 -Os` in a **fresh** dir (`/root/sb/b21`): **163,978 B / DGROUP 42,508**, 0 errors, 3 units genuinely recompiled. Binary md5 `f14663e80cb6d1225db8312c018e6d0f`.
* **Source↔binary proof:** `MARKIT.EXE` extracted back out of the deployed image has md5 `f14663e8…` — **identical to the build**, so the floppy carries exactly the committed source.
* `markit35.DSK`: `MARKIT.EXE` 163,978 + `SAMPLE.MD` 5,408 (unchanged, md5 `30182a275c03b807f205c69e8d18e229`), label `MARKIT`, serial `0B2F-07BD`, **exactly 2 files, no strays** (`mdir -i` before and after). Image md5 `f9151bb4e83eb951fc9dd9ff3336eaa7`, **identical in the container and in the repo** after the base64 sync-back.
* **Booted MS-DOS 3.3 and ran the app from A: — About reads `v0.1.0 build 21`**, clean exit to a normal `C>` prompt. Floppy re-verified **unchanged afterwards** (the app writes no config, so launching is a pure read).
* Export on this exact binary was already verified this session: `C:\SAMPLE.HTM` 5,993 B, status line `Exported SAMPLE.htm`, **byte-identical to build 20's output minus the 170-byte `<style>` block**.
* Pre-deploy backup `~/markit-dos33-snapshot/markit35.DSK.pre-build21` (md5 `3bd1fa46…`).
* **Recipe deviation carried forward:** built WITH `-O2 -Os` (same as build 20) — still **never VM-validated on the user's hardware**. See **T21**.
* **Outstanding:** the two-VM full-feature checklist and the user's two physical machines, including the 64 MB DOS 6.22 box whose reported hang has never been reproduced outside the container.

### Build 20 deploy record (2026-12-01) — MECHANICALLY COMPLETE, VALIDATION OUTSTANDING
Ordered by the user: *"commit and deploy as build 20"*. Done and **independently re-verified**:
* `APP_BUILD` 19 -> **20** in `dos/markit.pas` (+ a build-20 changelog in the version comment); `APP_VERSION` unchanged at `v0.1.0`.
* Built `-Tmsdos -WmLarge -CX -XX -Xm -O2 -Os` in a fresh dir: **185,304 B / DGROUP 58,084**, md5 `034cb2c506b0185ca72d9fe1c1ef49b5`.
* **Source↔binary proof, not an assumption:** the six working-tree sources were pushed to `/root/stage`, md5-matched, and rebuilt - the output is **byte-identical** to the `MARKIT.EXE` extracted back out of the deployed image. The floppy therefore carries exactly the committed source.
* `markit35.DSK`: `MARKIT.EXE` 185,304 + `SAMPLE.MD` 5,408 (unchanged, md5 `30182a275c03b807f205c69e8d18e229`), label MARKIT, serial 0B2F-07BD, **no strays** (`mdir -i` before and after). Image md5 `3bd1fa46ad167e100ad4a7dcf7f385dd`, identical in the container and in the repo. Unchanged after running the app from A: (the app writes no config file, so launching is a pure read).
* **Booted MS-DOS 3.3 from the deployed floppy: About reads `v0.1.0 build 20`**, launched from A:, clean Esc exit to `C>`.
* **Live menu-driven export on the deployed binary** produced `C:\SAMPLE.HTM` 6,163 B, status line "Exported SAMPLE.htm", app alive afterwards - the first end-to-end HTML export ever to work.
* Pre-deploy backup: `~/markit-dos33-snapshot/markit35.DSK.pre-build20` (md5 `5fffa3d7…`).
**NOT done - this deploy is NOT closed:** the mandatory **two-VM full-feature checklist** (DOS 3.3 *and* DOS 6.22 agent VMs). Blocked on the user naming the current VMs and granting a hands-off keyboard window. The user's **physical DOS 3.3 machine and the 64 MB DOS 6.22 machine** are also untested - the 6.22 hang has only ever been reproduced in the container. See **T21**.
* ⚠ **Deviation recorded:** the *shipped recipe* block above omits `-O2 -Os`, and build 20 was deployed **with** `-O2 -Os`. Deliberate: that is the exact binary the export fix was validated in, and this fault family is layout-dependent, so shipping the un-`-O2` layout would have shipped something never tested at all. **The "`-O2 -Os` has never been VM-validated" caveat is therefore now carried by the shipped floppy**, which makes the T6 VM pass overdue rather than merely useful.
- **⛔ A DEPLOY IS NOT COMPLETE UNTIL THE FULL FEATURE SET IS EXERCISED IN TWO AGENT VMS.** A compile
  is not a deploy and a container pass is not validation. Run the whole checklist in **a DOS 3.3 agent
  VM *and* a DOS 6.22 agent VM** (ask which names are current — never assume), to catch the bug in the
  version where it *speaks*: 6.22 prints `Runtime error N at $SSSS:OOOO` where 3.3 freezes silently.
  **Checklist, both VMs, every deploy:** launch · typing with no dropped keys · bare-Alt arms the menu
  bar · `Alt+F`/`Alt+H` · browser + drive switching · open `SAMPLE.MD` · PgDn and thumb scroll · Save ·
  **Save As** · **Export HTML** · clean exit restoring a normal prompt · correct render on that VM's
  adapter. Anything that fails is a bug report, not a pass.
- **Floppy hygiene:** `mdir -i` BEFORE and AFTER — the deploy must leave **exactly** `MARKIT.EXE` +
  `SAMPLE.MD`; `mdel -i` any stray test file (a write-probe leftover once survived onto the user's disk).
- **Get a test binary onto C: (NOT a deploy):** `322-raw.img` has an MBR and mtools cannot auto-detect
  the FAT16 partition (**LBA 40, 65,480 sectors**). Shut DOSBox down →
  `dd if=/dos/322-raw.img of=/tmp/cpart.img bs=512 skip=40 count=65480` →
  `mcopy -ov -i /tmp/cpart.img /root/tui/markit-large.exe ::/MARKIT.EXE` →
  `dd if=/tmp/cpart.img of=/dos/322-raw.img bs=512 seek=40 conv=notrunc` → restart, mount, `boot -l c`,
  run `c:markit`. **Why mtools not in-guest COPY:** `MOUNT` is a DOSBox-level command unavailable in
  the guest, Z: isn't visible from the guest, and `boot -l c` drops pre-boot mounts.
- **Versioning:** v0.1.0 build N, one increment per deploy; **v1.0.0** = first public release of core +
  DOS. Win9x builds on the same core line. Version string is embedded and shown in About.
- **Browser keys:** Tab walks focus 0=name, 1=files, 2=dirs, 3=OK, 4=cancel, 5=help; drive switching via
  the `~C~` entries; **with focus in the name field a letter types into the name, so to accept: Tab once
  then `O`** (or Tab×3 to OK, then Enter). Send single keys with the **delivery-checked**
  `python3 /root/ks.py <key>`.
- **Packaging target (later):** app + extras on **at most two 360 KB 5.25" images** (disk 1 app, disk 2
  dictionaries). Revisit at packaging time.

## 🧭 MASTER TO-DO — the one work list
Merges size-audit items 1–8, size passes 1 and 2, and the open bug/verification items into one
sequence. The full measurement record is in
[`docs/size-audit.md`](docs/size-audit.md#size-programme--measurement-record-2026-11-30-passes-1-and-2).
**Sizes do NOT add up linearly** — each change removes code another change would have shrunk — so every
bundle is re-measured as a whole, never summed. Baseline **build 19 = 188,308 B, DGROUP 59,980**.
**Work one item at a time, each with its own approval.**

**Ordering logic:** (1) unblock export, because it gates verification and measurement, not just
features; (2) bank the engine-only free wins in **one** build so a **single** VM pass also retires the
outstanding `-O2 -Os` / builds 17–19 hardware debt; (3) then data-format work, which needs a working
export to measure; (4) then mechanical dedup; (5) then RAM; (6) conditional and declined last, so
nothing is paid for twice.

## 📦 Batch plan v2 (2026-12-02) — THE ACTIVE PLAN, supersedes the 2026-12-01 plan below
**Starting point: HEAD 156,312 B / DGROUP 36,042 / headroom 29,494.** Every batch re-measures both
numbers on its own build; deltas are never summed.
**Rules for this plan:** (1) batches are grouped by **what a change costs to validate**; (2) **one
container verification pass per batch**, native 652/652 + 187-case corpus on every batch that touches
the engine; (3) **everything needing a VM or real hardware is Batch 9, the last batch, one pass**; (4)
size-moving and behaviour-changing work never share a batch, so a delta is always attributable; (5) if a
batch invalidates a later one's premise, the later batch is **re-assessed before it is started** (user
order), not executed as written.

**Re-assessment after Batch 2 (2026-12-02): Batches 3-9 all still needed - none was invalidated.** Line
numbers refreshed and three new sub-items folded into the rows below (marked **RE-ASSESSED**).

**Re-assessment after Batch 3 (2026-12-02) - Batches 4-9 all still needed; nothing was invalidated, but
the centre of gravity moved.**
* **Batch 4 is now the cure for the 2,050-line bug, not an optimisation**, and it carries a new
  **contingency**: the export's peak is *dominated by the editor's own document storage*, which Batch 4
  does not touch. For the 2,050-line document that dies: **22,539 B of text** + the pointer array
  (**2,050 × 4 B = 8,200 B**) + the per-line `string` header that **T14 measured at 16-20 B per line
  (~33-41 KB)** = roughly **65-70 KB held for a 22.5 KB document**. Batch 4's engine-side wins (kill the
  24,576-byte doubling request, stop making a second whole copy of the document) are worth ~47 KB of peak,
  which is *probably* enough - but if the ladder still dies at 2,050 after Batch 4, **the next lever is the
  `Lines` storage shape, which is today a Batch 6 item and should be pulled forward**. Record that as
  expected, not as failure.
* **Batch 4 must be measured on the same six-row ladder** (2,047/2,048/2,049/2,050 lines, the 30 KB/501-line
  doc, the 30,189-byte doc, plus the over-limit `/Y` case). The pass condition is now precise: **2,050 lines
  must export, byte-identical to what 2,049 produces for the same content**, and 2,048-line output must stay
  md5 `3d5cede5d9a7381f00562848f872da2e`.
**Re-assessment after Batch 4 (2026-12-02) - T28 is CLOSED; Batches 5-9 all still needed, nothing invalidated.**
* **The contingency did not fire.** The post-Batch-3 note predicted that if 2,050 lines still died, the
  `Lines` storage shape (Batch 6) would have to be pulled forward. **It did not die** - 2,050 lines exports
  - so **`Lines` stays in Batch 6**. It is still the next lever for the *bigger* document: 2,555 lines /
  30,189 B still dies, and that is now the standing reproduction case for Batch 6's storage work.
* **Batch 4 grew by +624 B, not down.** Every item was a peak-reduction and correctness change, and the
  pre-count passes plus the borrow bookkeeping cost more code than the doubling logic they replaced. The
  win is **peak memory, not image size** - which is what the batch was for, and the ladder proves the peak
  really moved (the same document that killed the control now exports). Do not describe Batch 4 as a size
  reduction in front of the user; it is not one.
* **Batch 5's `LineAt()` item got BIGGER, not smaller.** `TryRefDefAt`'s ~50 `LineAt()` calls each build a
  heap string per character test; Batch 4's `AddLineSlice` borrow did nothing for them, because they copy
  unconditionally. Still the hottest remaining allocation churn in the engine.
* **Batch 5 keeps its `BufAppendChar`/`BufAppend` `CmarkOOM`-hoist note** (see the Batch 3 note above) -
  unchanged, still applies.
* **Batch 6 gains a concrete acceptance test it did not have**: make the **2,555-line / 30,189 B** document
  (`ENT3.MD`, in container `/root/entfix/`) export. That is the document that still dies, and it is now the
  only known failing size case.
* **Batch 9**: the three post-Batch-3 checks are unchanged (>= 2,050-line export on real hardware, the two
  new messages fitting the 80-column status line, judging the parse-before-report delay at 4.77 MHz). The
  first one is now *more* worth checking, because that row is the one Batch 4 fixed.

* **Batch 5 gains one small item from Batch 3**: `BufAppendChar`/`BufAppend` now test `CmarkOOM` after
  every `BufNeed` call (needed for safety - a failed grow leaves the old, too-small buffer in place).
  That is a global read per character in the inline scanner; if Batch 5 touches that loop, hoist the test
  out of the per-character path rather than deleting it.
* **Batch 6 gains the contingency above** (the `Lines` storage shape) on top of its own size case.
* **Batches 7 and 8 are untouched by any of this.**
* **Batch 9 gains three items** (see its row): the no-wedge / no-garbage behaviour on the user's real 8088
  and 64 MB DOS 6.22 machines, the two new export messages in the 80-column status line, and judging the
  new "bad path is reported after the parse" delay at 4.77 MHz.

| # | batch | items | gate | size expectation |
|---|---|---|---|---|
| ~~**1**~~ **DONE 2026-12-02 (+16 B: 156,328 / DGROUP 36,042 unchanged)** | **Keyboard input correctness** | `KeyFlags := reg.CH` is **always 0** ([dos/markit.pas:910](<dos/markit.pas:910>)) - INT 16h AH=00h returns AH=scan/AL=ASCII only and **preserves CX**, so the flag byte never arrives. Consequences: the AT-class Alt+letter path is **dead** and **Shift+Tab can never reverse-walk**. Fix = take the flag byte from **BDA `0040:0017`** (or INT 16h AH=11h) instead of CX. Plus the wrong Shift mask `KeyFlags and $0A` → **`$03`** ([dos/markit.pas:3409](<dos/markit.pas:3409>)), and the wrong bit names in the `KeyFlags` comment at [dos/markit.pas:315](<dos/markit.pas:315>) (BIOS: bit0 right-shift, bit1 left-shift, bit2 ctrl, bit3 alt). `AltHeld`'s `$08` is already correct. **LANDED:** `KeyFlags := PByte(Ptr($0040,$0017))^` sampled with the keystroke; mask fixed to `$03`; three stale comments corrected (including the DOSBox `CH=0` "evidence", which was an artifact of this bug, not a measurement). **Verified on real MS-DOS 3.3:** BDA `0040:0017` == INT 16h AH=02h AL, and CX survives INT 16h (`23130` in, `23130` out), which proves the old read could only ever have been 0. **Still unverified: the resulting behaviour** (Shift+Tab walking backwards, Alt+letter on AT-class) - the container cannot inject modifier keys, see gotcha 107, so it is a Batch 9 item. | container guest keystroke pass | ~+30 B (a memory read, no new unit) |
| ~~**2**~~ **DONE 2026-12-02 (+508 B: 156,836 / DGROUP 36,118)** | **Engine correctness one-liners** | **LANDED, all five:** (a) volume label no longer listed as a file - mask `$3F`→**`$37`** plus a defensive attribute-bit skip; **proved on real MS-DOS 3.3** by a probe running the app's own `4Eh` sequence: on a labelled floppy `$3F` returns 3 entries including `attr=$08 VOLUME LABEL`, `$37` returns 2 without it. (b) `Assign(f,'')`→CON guarded in **both** `ReadFileAll` and `WriteFileAll`. (c) **Save now pre-flights free space** (`FreeBytesOn` + the target's own size, because an overwrite reuses its clusters - without that allowance a small edit to a big file on a nearly-full floppy would be wrongly refused; `FreeBytesOn = -1` skips the check, as export does). (d) **The quit path no longer exits after a failed save** - it stays in the editor with `Save failed - still in editor: …`, closing the silent-data-loss hole. (e) **`IsSpace`/`IsSpaceAt` DELETED as dead code.** ⚠ **The review's IsSpace claim was wrong in its details:** `IsSpaceAt` has **no callers**, so the `#146` defect was unreachable and had no user-visible effect; and the *live* whitespace test is `TInlineParser.IsSpaceCh`, which is **already correct** and does include VT and FF - so "omits VT/FF" described a function nobody calls while the real one was fine. Deleting it saved **0 B** (smart linking had already dropped it). | native 652/652 + corpus md5 + container guest pass | ≈ 0, may be slightly negative |
| ~~**3**~~ **DONE 2026-12-02 (+906 B: 157,742 / DGROUP 36,208)** | **Export cannot crash: allocation-failure handling** *(the 2,050-line bug, stage 1)* | **All seven engine `GetMem` sites unchecked** - [core/cmark.pas:249](<core/cmark.pas:249>), 393, 418, 461, **462** (same statement, second alloc), 2907, 2944. In LARGE a nil from `GetMem` means the next write lands at **`0000:0000` = the IVT**. Nil-check all seven + one OOM flag + clean "not enough memory" + **erase the file it created**. Plus `ExportHtml`'s `total: Integer` (16-bit) overflow and the missing `MaxDocBytes` guard. **RE-ASSESSED after Batch 2 (2026-12-02) - HOLDS; the seven sites above were re-verified as the current lines.** The app's only other `GetMem` ([dos/markit.pas:1652](<dos/markit.pas:1652>)) **is** checked, so seven is the whole set. `ExportHtml` is now at [dos/markit.pas:2049](<dos/markit.pas:2049>) with `total: Integer` at 2054 and **no** `MaxDocBytes` reference. Two findings reshape the work: the **erase-the-file contract already exists** (2172-2181) and a bare `except` already wraps the parse - but neither can catch this failure, because a nil `GetMem` result written in LARGE is a **write to `0000:0000`, not an exception**, which is exactly why >=2,050 lines wedges instead of reporting. So the nil-checks are the only net that works, and `ExportFailMsg` needs a new **`EXP_MEM`** kind (it has none today). **LANDED, and the gate ran in-guest on MS-DOS 3.3 (six-row ladder, one boot, `/X` hook):** the wedge is **gone** (2,050-line and 30,189-byte documents now kill the process instead of freezing the machine), the **0-byte file is gone** (`ExportHtml` now **parses before it creates** the file, so a parse-time death touches no file at all - and an existing file survives untouched), the `total` overflow is gone with a `MaxDocBytes` pre-flight that reports **"document too large"**, and `EXP_MEM`/"not enough memory" exists. **What it did NOT buy: the death at >= 2,050 lines is still there**, because **an out-of-memory raise cannot be delivered on an exhausted heap** (gotcha 111) - proved by a probe net that never ran. That is Batch 4's job. Free win taken along the way: the document copy is released **before** the render, one whole copy off the peak. Regression check: the 2,048-line export is **byte-identical** to the pre-batch build. | container ladder 2,048/2,049/2,050/30 KB + a genuinely-OOM run | **+906 B measured** (estimate was +200…400; buys correctness, not size) |
| ~~**4**~~ **DONE 2026-12-02 (+624 B: 158,366 / DGROUP 36,208) - CLOSED T28** | **Allocation peak + the quadratic joins** *(the 2,050-line bug, stage 2)* | `DoSplit` pre-count + one exactly-sized `SetLength(FLines)` (kills the 24,576 B request; O(n²)→O(n); moves the T1 threshold k=16→k=32) · content slices point into the `DoSplit` pool copy instead of the second copy at [core/cmark.pas:561](<core/cmark.pas:561>) · de-quadratic [core/cmark.pas:2175](<core/cmark.pas:2175>) · `SaveFile`'s quadratic `data := data + Lines[i]` ([dos/markit.pas:1918](<dos/markit.pas:1918>)) · `AddLine` grows two arrays **one element at a time** ([dos/markit.pas:1227](<dos/markit.pas:1227>)) · pre-size `LoadFile` ([dos/markit.pas:1676](<dos/markit.pas:1676>)). **NOW THE CURE, NOT AN OPTIMISATION (post-Batch-3):** the >= 2,050-line export still dies, and gotcha 111 proves it cannot be caught - lowering the peak is the ONLY way that document ever exports. Measured cliff to beat: **2,049 lines / 22,528 B exports, 2,050 lines / 22,539 B dies**, with the editor holding ~57 KB for 2,050 short lines and the export adding a second full copy. **RE-ASSESSED after Batch 2 (2026-12-02) - HOLDS; every item is still present. Line numbers refreshed (the earlier 1853/1218 refs were stale) and three additions:** `DoSplit` still doubles `FLines` (`SliceArrAppend` at [core/cmark.pas:1549](<core/cmark.pas:1549>), 1558); copy #4 still at [core/cmark.pas:561](<core/cmark.pas:561>); the quadratic join has a **heading twin at [core/cmark.pas:2185](<core/cmark.pas:2185>) - fix both**; **a second insert path repeats `AddLine`'s one-element growth at [dos/markit.pas:1302](<dos/markit.pas:1302>)-1303**; **the browser's `BFiles`/`BDirs` grow one element at a time too** (2347, 2352, 2363, 2370) - same growth family, cold path, take it while the pattern is being removed elsewhere. | container ladder + heap/`MaxAvail` row + corpus | **expect a real reduction here** (this batch exists to cut peak, and the ~40 KB export fragmentation is measured) |
| ~~**5**~~ **DONE 2026-12-02 (−1,918 B: 156,448 / DGROUP 36,194)** | **Hot-path line access + micro-savings** | **LANDED.** `TryRefDefAt`'s single `LineAt(l): string` helper was called at **50 sites** and built a fresh heap string copying a whole line on every call - so every character test in a link-reference hunt allocated and freed a full line. Replaced with pooled-byte accessors `LineBase`/`LineLen` plus `CurLen`/`CurCh(o)` (o = offset from curPos); **47 of 50 sites became direct reads**, the 2 blank-line tests keep `LineAt`. `CurCh` is bounds-checked deliberately: every site is already guarded and `-Cr` proves none ever went out of range, but the old form failed loudly with `ERangeError` where a raw pointer form would read through a **Nil pool pointer into the IVT** - the T1 fault family. Four per-character builders made single-allocation: `DecodeUrlOrTitle` (was `res := res + 1 byte` per character; now a `Length(S)+8` buffer that `Put` grows only if crossed), `PercentEncodeUrl` (two passes, new `HrefEscLen` shared by the length pass and the fill pass so they cannot disagree - deliberately **not** a fixed multiplier, because a normal URL is all unreserved characters where output length == input length and a 6× guess would allocate six times what is needed), `IntToStrLocal` (fixed digit buffer, one reversed copy into an exact result), `CodePointToUtf8` (sequence length decided first). **NOT taken:** the note to hoist the `CmarkOutOfMemory` test out of `BufAppendChar` - at its one call site it runs exactly once per loop iteration, so hoisting saves nothing while deleting a guard against writing into a buffer whose grow failed. **Verified on target:** 2,050-line export still `6d4ed0ed…`/22,655 B (byte-identical to Batch 4), 2,048-line still the golden `3d5cede5…`, 2,049 and 30 KB rows OK. | native 652/652 + corpus + container ladder | **−1,918 B measured** |
| ~~**6**~~ **CLOSED 2026-12-02 - both halves finished: 6b built, measured and REJECTED; 6a DISMISSED by the user. Nothing left in this batch.** | **Structural size: the two RTL families** — **RE-SCOPED 2026-12-02, NOT landed. Both items are bigger than the plan claimed; findings below are the reason.** | **Finding 1 - the Block I/O item cannot be done by swapping entry points.** The plan assumed replacing `BlockRead`/`BlockWrite` with a cheaper RTL call would drop the Int64 chain. **`FileRead`/`FileWrite` do not exist in the FPC 3.2.2 i8086 RTL** - built as an experiment, the compiler rejects all three sites with `Identifier not found "FileRead"`. The chain is confirmed present in the map (`BLOCKREAD$file$formal$LONGINT` + `BLOCKREAD$file$formal$INT64` + `fpc_mul_int64` + `fpc_mul_qword`), so the only remaining route is **raw INT 21h AH=3Fh/40h**, which needs the DOS file handle out of FPC's file variable - and **the RTL sources are not in the container** (only `.ppu`/`.a`), so the `TFileRec` field layout cannot be verified here. Guessing a handle offset means writing through a bad pointer, which is the one thing this project never does. **Either verify the layout empirically with a guest probe (dump the file-record bytes after `Reset` and identify the handle by its value) or replace the whole file layer with raw interrupts including its own error mapping.** |
| | | **Finding 2 - the dynarray item is much bigger than "17 referrers", and `Lines` cannot become a fixed array.** Re-measured on the current source: **`Lines` has 74 referrers, `LineDirty` 22, `BFiles`/`BDirs` 27, and there are 27 `SetLength` sites** - not 17. The family is 4 helpers (`fpc_dynarray_clear`, `_high`, `_incr_ref`, `_setlength`) and is **all-or-nothing**: converting some arrays saves exactly 0 B while any one remains. And a fixed array is not available for `Lines`: the document cap is 32,767 B, so the line count can itself reach ~32,767, and a fixed array of string pointers that size is **~131 KB - impossible in DGROUP**. So `Lines` must become **hand-grown heap storage holding managed strings**, which is precisely the T1 fault family (managed types in hand-grown arrays). It needs its own pass, done with the same pooling discipline that fixed T1, and it must keep the 2,555-line/30,189 B document as its acceptance test. |
| | | **Recommendation: split Batch 6 into 6a (Block I/O, ~775 B, needs the handle-layout probe first) and 6b (the storage shape, ~1,633 B + the 30 KB document fix, its own pass).** Bundling them with Batch 5 - which is what this pass tried - does not reduce the work, it only hides which delta belongs to which change. **RE-ASSESSED 2026-12-02 - 6b IS DONE AND REJECTED.** The storage shape was designed, built, tested 61/61, and measured on target: size-neutral, acceptance case still failing, and a **63x keystroke regression** (see the block under *Current state*). **6b is CLOSED - do not re-attempt a contiguous buffer.** The only shape that could give both O(line) edits and cheap whole-document reads is chunked (gap buffer / piece table), which is a materially bigger pass and is NOT scheduled. The line-count ceiling now lives in the engine's per-line arrays, so capacity work moves to **Batch 7 territory (`core/cmark.pas`)**, priced per the pathological-document caveat above. 6a (Block I/O) was **DISMISSED by the user 2026-12-02** - the handle-layout probe was never worth the risk of writing through a guessed offset. **BATCH 6 IS NOW ENTIRELY CLOSED: 6a dismissed, 6b done-and-rejected. There is no Batch 6 work left, and neither half is to be re-proposed.** |
| **7** | **The tables** — **CLOSED 2026-12-02. 7a DONE (−108 B app / +2,004 B DGROUP): `IsPunctOrSymbolCP` is now a generated sorted range table, which FIXES T25/BUG N1. 7b DROPPED by the user. 7c DONE (−648 B app / −664 B DGROUP): the table's starts re-encoded as page-biased Words, which gave back most of 7a's DGROUP for free.** | **DONE (7c, 2026-12-02):** the user asked whether 7a's DGROUP could be bought back by paying app size. **No trade was needed.** The starts were `LongInt` (334 x (4+2) = 2,004 B) purely because they are code points, but the highest is 129,940 and **no range straddles U+10000** (page 0 ends at U+FFFD, the astral half starts at U+10100), so each start fits a `Word` with the astral half biased by −65536 and one `PSSymPage0` constant marking where the bias starts. 334 x 4 = 1,336 B, and the search loop is **faster** on the 8088 (a start loads in one instruction, not two). Measured with one file differing and the control rebuilt in a second fresh dir: **156,356 → 155,708 B app, DGROUP 38,198 → 37,534** - both columns down. The generator now **asserts** the three facts the encoding depends on (no straddle, page 1 is a contiguous tail, every biased start fits a Word) and refuses to write if any breaks. Deliberately NOT bit-packed: no barrel shifter on the 8086. **`tests/punctsym_ref.inc` came out bit-identical**, so the differential still proves against independent ground truth. Proven on target where native cannot see this class of bug: `tests/psprobe.pas` now carries the reference chain **inside the i8086 binary** and sweeps all 1,336 range edges plus a dense sweep of the page-boundary window and the top of the table - **1,850 checks, 0 fails on MS-DOS 3.3**. Native gates unchanged and green: 1,114,112 code points / 0 mismatches / 4,453 above the wall still live, 652/652, corpus byte-identical. Generator input is now the frozen `tools/punctsym_chain.inc` (the original predicate), because `core/punctsym.inc` has been generated output since v2. **DONE (7a):** `IsPunctOrSymbolCP` 2,335 B of comparison chain → 334-entry sorted range table + binary search (`tools/gen_punctsym.awk`, `tests/punct_test.pas`, `tests/punctsym_ref.inc`, `tests/psprobe.pas`). Warnings 307 → 0. See *BUG N1* for the proof and the "make it a table, don't widen the parameter" lesson. **STILL OPEN in Batch 7:** entity blob **16,480 B = 81 % of RODATA**, the largest single object in the binary · case-fold tables 2,416 B. **What is actually left in the entity blob, MEASURED 2026-12-02 (do not re-derive these):** 18,595 B = name suffixes **10,254** + replacement bytes **6,216** + one header byte per entity **2,125**; full names + replacements would be 20,220 B, so v3's prefix sharing is already below the raw text. **Both encoding levers have now been priced by measurement, and both are smaller than first estimated - the earlier "~1 KB" and "~2 KB" figures in this row were arithmetic, and measurement beat them:** (i) **ALIASES - measured net 614 B, not ~1 KB.** 614 of 2,125 entries (29 %) repeat an earlier replacement; 1,511 distinct replacements occupy 4,374 of the 6,216 replacement bytes. A back-reference needs 11 bits (2 B), and only 561 of the 614 duplicates have a replacement long enough (≥ 3 B) for a 2-byte pointer to pay, so the net is **614 B**. Factoring the distinct replacements into a separate table instead is **a net LOSS** (2,125 x 2 B of indices + 4,374 B = 8,624 B vs 6,216 B today). The only encoding that works is a **negative byte distance** ("the replacement is D bytes before here"), resolvable during a scan with one pointer subtraction. (ii) **6-BIT NAME PACKING - measured ~1.1–1.9 KB, not 2,563 B.** 2,563 B is the global bit-pack ideal; byte-aligning each record's name field costs ~664 B of padding (avg suffix 4.8 chars, so up to 5 wasted bits per record x 2,125 records), and the true stored base is 10,254 B not the 7,728 B a naive common-prefix model predicts, because the generator **forces prefix = 0 at every ENT_BLOCK_SIZE-th entry** so block starts are byte-addressable for the binary search. Keeping that byte-addressability is what caps the saving near 1.9 KB. **DROPPED BY USER 2026-12-02** (on this measurement; the recommendation was to drop it). **RECOMMENDATION 2026-12-02: DROP BATCH 7b.** ~614 B (low risk) and ~1.1–1.9 KB (a bit-level reader on the correctness-critical entity path, in a project already bitten twice by narrow-intermediate arithmetic bugs) is not a trade worth making when the whole remaining prize is ~1.5 KB. Re-open only if a future size cliff demands it. ⚠ **Nothing in 7a touches the entity blob.** | differential proofs + size | **7a: −108 B measured.** 7b: **DROPPED** (measured ceiling ~1.5-1.9 KB, never built). **7c: −648 B app AND −664 B DGROUP, measured.** |
| ~~**8**~~ **DONE 2026-12-02 (+16 B: 156,356 / DGROUP 38,198 unchanged)** | **VGA / mono groundwork (written now, verified in Batch 9)** | **LANDED.** (a) **The four duplicated attribute triples in `InitVideo` are now one `SetTextPalette(mono: Boolean)`** placed immediately before `InitVideo` - the duplication was how two mono paths could silently drift apart while looking identical in review. (b) **`AT_DIM = $04` is now DOCUMENTED truth, not "unverified":** IBM's mono table decodes only four fg/bg patterns (Non-Display, Underline = fg `001`, white-on-black = fg `111`, Reverse = bg `111`+fg `000`), so `$07` and `$70` sit on documented ground and **`$04` (fg = 100) is not one of them**. IBM claims unlisted codes give white-on-white; real hardware says ordinary white-on-black. **Either way: MDA HAS NO DIM** - a below-normal foreground exists only inside reverse video, so a mono `AT_DIM` is necessarily a substitute. Verified against IBM OA2 (Apr-84) + two independent hardware write-ups; the `pc-video-adapters` skill carried a wrong "`$04` = dim (MDA fg=010)" line, now corrected there. (c) **`AT_DIM := $04` KEPT on mono, by design** - Batch 8's own rule says do not change current-adapter behaviour before Batch 9; the swap is a **one-constant edit in `SetTextPalette`**, scheduled as a Batch 9 item. (d) Recorded for the future VGA path: the **EGA/VGA 40/80-column buffer-relocation constraint**, and that **AH=00h does NOT clear the screen on EGA+ when AL bit 7 is set** ($83 = mode 3, no clear). **+16 B app, DGROUP unchanged.** The single-call-site variant that would have saved those 16 B changes behaviour in the "BIOS refused both mode 3 and mode 7" edge case, so it was not taken. Smoke-tested on MS-DOS 3.3 in **both** the colour and `/M` mono paths. | compile + native + container smoke; real-MDA verification deferred to Batch 9 | **+16 B measured** (≈ 0 as expected) |
| **9** | **⛔ THE SINGLE VM + HARDWARE PASS - LAST, and the only VM batch** | **T21** two-VM full-feature checklist (needs the user to name the VMs + grant a hands-off keyboard window) and the user's two physical machines, **including the 64 MB DOS 6.22 box whose reported hang has never been reproduced outside the container** · **T29** the INT 11h / INT 10h AX=1A00 adapter measurements per adapter type · Batch 1's keyboard fixes on real hardware · **Batch 8's mono `AT_DIM` decision on real MDA/Hercules glass** - the one remaining unknown is which substitute to ship, because **MDA has no dim at all** (IBM decodes only four fg/bg patterns; `$04` is not one of them, and real hardware renders it as ordinary white-on-black, identical to `$07`). Decide between **`$07`** (degrade dim to normal text) and **`$01`** (underline - but IBM warns underline shows as **blue** on CGA, so it diverges across adapters). **It is a ONE-CONSTANT edit in `SetTextPalette`**, and while on that glass also confirm `$07`/`$70` render as expected in mono and eyeball the EGA `AT_DIM` question · **Save As** end-to-end (never tested) · the browser path (fixed in `afbb011`, never exercised in-guest) · `MARKIT B:SAMPLE.MD` `CurFile` empty · **Ctrl-C does not exit** (implement it or fix the wrong "escape hatch" comment) · **Alt+<letter> on AT-class BIOS: CONFIRMED WORKING by the user on real hardware 2026-12-02 - RETIRED.** · **Still open: verify Shift+Tab reverse-walks the browser focus** - Batch 1 made it reachable but nobody has pressed it; the container cannot inject modifiers (gotcha 107). · **Also open from Batch 2: exercise in-guest the browser list (no volume label), a save to a full disk (should refuse cleanly and leave the old file intact), and the quit-with-failed-save path (should stay in the editor)** - all three are browser/save flows that need modifier keys, so none could be driven in the container. · retires the `-O2 -Os` / builds 17-21 hardware debt (**T6**). · **NEW from Batch 3 (2026-12-02): on the user's real machines, confirm that a >= 2,050-line export no longer WEDGES the machine and leaves NO output file** - the container showed the wedge become a dead process and the 0-byte file disappear, but the container is a proxy and the wedge family is exactly what the real 8088 and the 64 MB DOS 6.22 box disagree about. · **NEW: read the two new export messages on real video** - 'Export failed: not enough memory' (37 cols) and 'Export failed: document too large' (33 cols) must fit the 80-column status line alongside the rest of it. · **NEW: judge the UX cost Batch 3 introduced** - a bad output path / write-protected disk is now reported only AFTER the parse, which at 4.77 MHz is a long wait before 'cannot create file'; if it feels wrong, the fix is a cheap path validation before the parse (not a revert). | one VM + hardware pass | final size + DGROUP + `MemAvail`/`MaxAvail` row |

**Deliberately NOT in any batch** (parked, touch only on an explicit order): **Batch 6a Block I/O (DISMISSED 2026-12-02, user) and 6b line storage (built, measured, REJECTED - see the 63x regression above)** ·
**PERF — MARKIT vs `EDIT.COM` snappiness at the floor: PARKED 2026-12-02 by user order.** The enabling
question is already settled, so this is parked as *ready*, not blocked: keystroke injection is reliable at
~54 cps using per-character `key code` (`tools/vmprobes/ty.sh`); the old 0.25 s / 4 cps ceiling was refuted,
see *86Box agent loop* Step 4. To resume: on the DOS 6.22 EGA VM (4.77 MHz 8088), drive the **identical**
burst into MARKIT and into `EDIT.COM` from the same harness and compare wall time from first key sent to
last character on screen. MARKIT repaints per keystroke, which is the suspected gap. **Never started** —
`EDIT.COM` has not been run in any session, and no perf baseline for MARKIT exists. Do not re-derive the
injection question; it is answered. ·
**T22** options menu ·
**T17** hand-rolled command line · **T20** export progress · **T4** telemetry behind a switch · **T23**
housekeeping · ~~**T25**~~ (**FIXED 2026-12-02 by Batch 7a** - it was never the money call it was
priced as; see BUG N1) · the `Shadow`/`RealBuf` BSS buffers (do not
touch without an 8088 MMIO measurement) · **T5** `bothfull` (⛔ invalid on target) · **T15**, **T18**,
**T24** (closed/refuted).
**PARKED 2026-12-02 - return AFTER the rules.md overhaul:** (1) `tools/vmprobes/hwprobe.pas` is
uncommitted (real `LongInt` overflow fix + two Intel-timing/BDA corrections); undecided whether to commit
as-is or re-run on the floor first so it lands with measured numbers. (2) `tools/vmprobes/rect` is an
untracked binary built during forensics; undecided gitignore vs delete.

## 📦 Batch plan (2026-12-01, SUPERSEDED by v2 above - kept for the measurement history)
**The batching principle: group by what a change costs to VALIDATE, not by what it touches.** Editing
source is nearly free here; a guest boot plus a verification pass is not, and a deploy is the most
expensive thing on the list. Every batch below is designed to cost **exactly one verification pass**.
**Never bundle Batch C with Batch D** - they move the same size numbers and you lose the ability to
attribute a delta, which is the failure mode this project has hit repeatedly.

| batch | contents | why together | cost | gate |
|---|---|---|---|---|
| ~~**A — measure only, ship nothing**~~ **DONE 2026-12-01** | T24 · **T27** (the three BSS buffers - this plan's original "T3" label was wrong: T3 is `blobtags`, which landed) · T13 · T2 | all four are **measurement, zero code change**, and their results *decide* whether Batches C and D are worth doing and in what order. | **done: 1 container session, no image writes, no deploy** | **met - numbers under *Current state*** |
| **B — correctness + the debt build 21 already owes** | T25 `IsPunctOrSymbolCP` 16-bit param (**+9,120 B**, your money call) · T26 root-cause the U+A600 native-vs-i8086 fold divergence · T21 the two-VM + physical-hardware checklist | these are the bugs the **native 652/652 gate structurally cannot see** (native `Integer` is 32-bit). They share one hardware/VM validation pass, and T21 is owed by build 21 regardless - folding it in makes the pass free. **Needs you to name the VMs and grant a hands-off keyboard window.** | 1 VM + hardware pass | flanking tests, fold parity native↔i8086, full-feature checklist |
| ~~**C — data/RAM format**~~ **PARTLY DONE** | ~~T24~~ **REFUTED - no duplicate copy exists** (see T24) · **T13 LANDED: stack 16 KB → 8 KB = +8,192 B RAM** · **T27 `ReadBuf` LANDED (`d1e1bdd`): 4,096 B off DGROUP onto the heap, DGROUP 42,518 → 38,422, cost +208 B** · T8 bit-pack the 12-bit entity header (~−1,062 B - now the *only* prize left in the entity file) · T27's remaining buffers `Shadow` + `RealBuf` (8,000 B, see T27's warning about `RealBuf` - **do not touch without an 8088 measurement**) | all of it changes **DGROUP or the startup heap**, so all of it is validated by the same DGROUP + MemAvail-at-start measurement and the same entity and case-fold differential proofs. One rebuild, one guest pass. | 1 guest pass + 1 deploy if you want it | DGROUP delta, **MemAvail-at-start delta**, 2,125-entity decode parity, fold parity |
| ~~**D — pure code dedup**~~ **DONE 2026-12-02** | **All three landed: −5,590 B.** Sequential appends (`36f7c95`, −1,798) · raw-HTML grammar unified (`8a3108d`, −1,760) · link reference definitions one parser (`8611753`, −2,032). T15's de-class half was already landed; closed below. ⚠ **Not purely zero-behaviour-change**: the ref-def merge deliberately fixed the unbalanced-parenthesis bug the two copies had drifted on (user order: "make it spec correct"), which is 3 corpus diffs on junk URLs and 0 spec-example changes. | no behaviour change by construction EXCEPT the deliberate paren fix, so **652/652 native + the 187-case differential corpus** was the gate and no VM pass was needed. | **done: 3 builds, native + corpus gates, plus one guest pass for the RAM row** | 652/652 with `-Cr -Co -Ci` **+ corpus md5** |
| **E — parked** | T4 telemetry behind a switch (**you deferred it**) · T22 options menu · T17 hand-rolled cmdline · T20 export progress · T23 housekeeping | conditional, declined or user-deferred. Touch only on an explicit order. | — | — |

**Was A → B → C → D. A, D and most of C are DONE, so the only thing left is B.**
* **D is DONE (2026-12-02, −5,590 B)** and **C's remaining RAM item landed with it** (`ReadBuf` → heap,
  −4,096 B DGROUP). What is left in C is **T8** (~1 KB) and the two screen buffers, which stay alone
  until someone measures an 8088 MMIO path.
* **B is the only batch with real work left** - correctness, not size; it needs the user to name VMs and
  grant a hands-off keyboard window. The user's own 86Box run of build 21 (loads and exports correctly on
  DOS 6.22) has lowered, without removing, its urgency. C and D must still never be merged.

### Phase 0 — unblock (gates everything downstream)
* ~~**T1. Fix the 16-bit defect that kills HTML export of anything but a tiny document.**~~
  **FIXED 2026-12-01** by the pooling project (B1 = T14, stages 3a/3b/3c) - all four validation
  gates met, including the real app's `ExportHtml` on MS-DOS 3.3. See **BUG T1 - FIXED** above for
  the evidence and for what is still outstanding (the user's two physical machines, and the
  two-VM deploy checklist). **T2, T20 and T21 are now unblocked.**
  ⛔ Do **not** re-try: guard allocators / a custom memory manager, `NewBlock`/`FreeBlock` or
  `TInline` record reshaping, pre-sized arrays, `-Oo*`/codegen flags, stack resizing,
  memory-supply theories, or any "it survived, therefore it is fixed" claim.
* **T2. Resident footprint MEASURED 2026-12-01** (container, bare MS-DOS 3.3, 640 KB per `0040:0013`,
  **no CONFIG.SYS on the guest** - so these are clean bare-DOS figures). `MemAvail` at the first line of
  `main` = **409,116 B** for the instrumented build (166,986 B = shipping +3,008 B, so the shipping
  figure is about 412 KB). Loading and parsing `SAMPLE.MD` (5,408 B) costs **7,684 B of heap = 1.42x the
  file size**. After a full export `MemAvail` is 391,408 B but `MaxAvail` only 351,028 B - **~40 KB
  fragmented by the export**, the first hard evidence that the export's allocation pattern fragments the
  heap (relevant to T20 and to any "document too large" work). Static footprint from the map: loadable
  image 156,746 B + BSS 15,218 B + stack 16,384 B = **~187 KB** before the heap grows. **Still open: the
  two-VM checklist and the user's machines (T21)** - though the user has since run build 21 successfully
  on a 4.77 MHz 8088 / 640 KB / DOS 6.22 86Box VM, and `MEM` does not exist on the guest C: (gotcha 89).

### Phase 1 — bank the free engine wins (one build, one VM pass)
All three are engine-only, already **652/652**, no behaviour change on any input.
* **T3. `blobtags` — −890 B, DGROUP −778 B.** `IsBlockTagName` 62-entry `array of string` →
  `|`-blob + `Pos`. Overturns size-audit item 6.
* **T4. `htmlbt` — −288 B.** `HtmlBlockType` type-6 open/close branches → one scan.
* **T5. `bothfull` — ⛔ INVALID ON THE TARGET, DO NOT BANK (measured 2026-12-01).** The
  −8,696 B was real but is bought with corrupted data. `szbothfull/log` contains **16
  `range check error while evaluating constants`** from `casefold_ranges.inc` — literals
  such as `35267`, `−35332`, `−42280`, `−42319` do not fit the 16-bit element type and
  **silently wrap**. The "exhaustively proven over all 131,072 code points" proof was run
  **natively**, where the constants fit in 32 bits; on i8086 the table is wrong, so case
  folding of the affected code points is wrong. The P/S half on its own (`szpsfull`, full
  astral coverage) is **188,312 B = +4 B** — free and correct, but worth nothing on size.
  `szpsr` (−1,300 B) trims astral coverage, which stays declined. **T5 must be rebuilt on a
  `LongWord` table before any size credit is taken for it.**
* **T3 + T4: LANDED 2026-12-01**, ported onto the pooled engine and re-measured as ONE
  build: **189,562 B / DGROUP 59,382 = −1,162 B / −778 B**, 652/652 native with
  `-Cr -Co -Ci`. The earlier −890 / −288 figures were measured against the pre-pooling
  engine and do not add up; the bundle figure is the number.
* **T6. CLOSED - folded into T21.** T3+T4 landed as one build (−1,162 B / −778 B DGROUP, the bundle
  figure is the number), T5 is invalid on the target (above), and everything that VM pass would have
  covered is now carried by build 21's outstanding **T21** pass - which also retires the `-O2 -Os` /
  builds 17-21 never-run-on-hardware debt.


### Phase 2 — data-format work (needs T1/T2 to measure)
* ~~**T7. Entity blob hex → raw bytes**~~ **LANDED 2026-12-01 (`4c98b0c`): −6,328 B app, −6,216 B
  DGROUP** (blob 24,811 → 18,595 B), all 2,125 entities kept, length-driven walk replaces sentinel
  scanning. Measured better than the estimate. **Format is now v2** (`FORMAT: v2` marker in
  `core/entities.inc`): the separator byte `LENCHAR` encodes the replacement length as
  `-(ENT_PREFIX_OF[c]+1)`, which is what allows raw UTF-8 bytes instead of hex; prefix-char set changed
  (dropped `#` 0x23, added `<` 0x3C); the `.inc` source escapes `#ddd` (exactly 3 digits) for ≥ 0x80 and
  for `'`, `#`, `;` and control bytes. ⚠ **`;` still cannot be a separator** — `&semi;` contains `0x3B`.
  **Proof:** `tools/gen_entities.awk` reads v0/v1/v2 and `MODE=decode` prints the canonical `name;HEX;`
  stream — decode(v2) == decode(v1) for all 2,125 entries and v2→v2 re-encode is idempotent; a
  differential render of all 2,125 entities (old blob vs new, `-Cr -Co -Ci`) is **byte-identical,
  38,127 B**.
* ~~**T8. Bit-pack the 12-bit per-entry header (~−1,062 B)**~~ **LANDED 2026-12-01 (`3789a4f`) and it
  beat the estimate: −2,332 B app / −2,380 B DGROUP.** Format is now **v3** - one header byte per
  entry, `header = 0x80 + (prefix << 3) + (len - 1)`, then `REPLBYTES NAMESUFFIX`. Because name bytes
  are `[A-Za-z0-9]` and therefore always < 0x80, a byte >= 0x80 can only ever be a header: the name
  needs no terminator and the replacement needs no length scan. **The 256-byte `ENT_PREFIX_OF` decode
  table went too**, which is most of the DGROUP win - the classification is a bit test now. Proof
  gate: `tools/gen_entities.awk` `MODE=decode` prints the canonical `name;HEX;` stream and v3 == v2
  for all 2,125 entities, plus a differential render of all 2,125 through old and new blob.


### Phase 3 — mechanical zero-behaviour-change dedup
* **T9. `concat_multi` −1,167 B — ⛔ AS SPECIFIED, INVALID (measured 2026-12-01, gotcha 71).** The
  premise is false: Pascal `+` is **already left-associative**, so `a + b + c` and `(a + b) + c` compile
  to **byte-identical objects** (24,508 B both, measured). Parenthesising buys exactly nothing. **The
  re-scoped version is real but different:** rewrite each multi-way concat as **sequential appends**
  (`s := a + b; s := s + c;`), which is what actually routes through the 2-operand helper. Costs
  **−1,167 B and is all-or-nothing across 14 referencing members** (not "~12": re-counted) — if any one
  site still emits the multi-operand helper, it stays linked. Mechanical but broad.
  **LANDED 2026-12-02 (`36f7c95`): −1,798 B, all 14 sites, and
  `fpc_ansistr_concat_multi` is UNLINKED (map: 0 occurrences, was 14 referencing members).** Two traps
  found doing it: (1) splitting a multi-statement expression across lines inside a single-statement
  `if`/`else` **silently changes control flow** - the first pass made three statements run unconditionally
  (`NormPath`, `GoIntoDir`, `Fix83Name`, `CloseBrowser`); always wrap replacements in `begin..end`. (2)
  One split is not enough - `s := s + ' tp' + TenthStr(x)` is still 3-operand and still calls the multi
  helper, so **verify against the map, never the source**. `fpc_shortstr_concat_multi` stays linked but
  only because the RTL's own `system0s64.o` references it; our last referrer is `OemToUtf8`.
* ~~**T10. `TryRefDefAt` unification −2,064 B**~~ **LANDED 2026-12-02 (`8611753`): −2,032 B, and it
  fixed a real bug on the way in.** There were two copies of the link-reference-definition grammar: the
  multi-line one (`TryRefDefAt`, used when a definition starts a block) and a single-line one
  (`TryLinkRefDef`, used by `OpenNewBlocks` when it holds a **container-stripped fragment** - the content
  of a newly opened list item, a blockquote opener). Written separately they had drifted on **bare-destination
  parentheses**: the multi-line one implements the spec rule (a bare destination must not contain
  unbalanced parentheses - `tests/spec.txt:7655-7670`), the single-line one ignored parentheses entirely.
  So `[foo]: b)c` parsed as a definition on one line and not at all when wrapped. `TryLinkRefDef` is
  deleted; `TryRefDefAt` takes a `singleLine` flag (which sets the line budget to 0 - every
  line-crossing guard already tests `curLine < maxL`, so `LineAt` can never fetch a continuation line).
  **The single-line mode is load-bearing, not a leftover**: fragment callers cannot scan forward, because
  the text they hold is not a whole line. User order was "make it spec correct", so the merge took the
  multi-line rule; 652/652 stayed green (no spec example depended on the lenient path) and the corpus
  moved on exactly 3 synthetic junk-URL cases. ⚠ The old note's "must pass spec example 210" was
  **unverifiable as written - `spec.txt` has no `Example NNN` markers**; examples are numbered by
  position in `tests/spec_data.inc` (gotcha 97).
* ~~**T11. HTML grammar pairs ≈ −1,700 and ≈ −1,900**~~ **LANDED 2026-12-02 (`8a3108d`): −1,760 B.**
  The raw inline-HTML grammar (comment / CDATA / declaration / PI / tag) existed **verbatim twice** -
  `ParseRawHtml` 1,993 B and `ScanHtmlEnd` 1,578 B - and both copies *are* linked, so unlike `FindRef`
  this was a real duplication. Now one `ScanRawHtmlEnd` (1,459 B) plus two thin callers (223 + 150 B).
  ⚠ **The `i+1` / `i` / `i+2` trap was real and is the reason this item was dangerous:** the two copies
  disagreed - `ParseRawHtml` returned `i+1` with `i` = index **of** the terminating `>` in every branch,
  while `ScanHtmlEnd` returned "one past" in every branch **except CDATA**, where it returned the index
  **of** the `>`. The unified scanner uses index-of-`>` everywhere and `ScanHtmlEnd` adds the 1. That is
  safe only because its sole caller `ScanLabelEnd` advances with `if h > 0 then q := h else Inc(q)` and
  reacts only to `\ `, `[`, `]`, `!` and `<`, so re-reading the `>` as ordinary text cannot change what it
  finds - proven by 16 CDATA-in-link-label corpus cases added **before** the refactor precisely so this
  drift would be visible. **Extend the corpus before the next refactor that touches a shared scanner.**
* ~~**T12. De-class `TParser`/`TInlineParser` → `object`**~~ **LANDED 2026-12-01 (`56716d9`)** as part
  of the INT 21h find item. The −588 B estimate was measured *alone*; bundled with the find change the
  pair was **−5,248 B**. 652/652 native. **Stack usage did change** (the inline parser is now a stack
  object on a recursive path) — so **T13's high-water probe must be re-run before `-Cs8192`**, exactly as
  this item warned. See gotcha 76 for the `^` trap.

### Correctness findings from the 2026-12-01 size pass (**T25 FIXED 2026-12-02 by Batch 7a**; T26 FIXED)
Both were found by reading the **i8086 build log** and by cross-arch testing, not by the conformance
test. **Neither is reachable by the native gate** — the native `Integer` is 32-bit, so native is clean
and 652/652 stays green while the target is wrong. Both are **pre-existing**: neither is caused by any
commit in this session (proved below).

**BUG N1 — `IsPunctOrSymbolCP` takes a 16-bit `Integer`, so most of the Unicode P/S table is dead code
on the target.** `core/punctsym.inc` declares `function IsPunctOrSymbolCP(cp: Integer)` while its twin
`IsSpaceCP` correctly takes `LongInt`. On i8086 `Integer` is **16-bit signed (max 32,767)**, but the
table's constants run to **129,994** (rules.md said 94,178 for a while - that was understated; the
real maximum, measured off the source by `tools/gen_punctsym.awk`, is 129,994 = U+1FBCA, in the
symbol-tail ranges), and callers pass `beforeCP`/`afterCP` declared `LongInt`
(`core/cmark.pas` ~3445). The i8086 build log says so explicitly: **307 lines of "Comparison might be
always false/true due to range of constant and expression"** (`punctsym.inc` 73-74 onward). Consequence:
**emphasis/bold/italic flanking decisions are wrong for every code point above U+7FFF** — the comparisons
that should fire are compiled away. The native conformance suite cannot see this at all.
**Measured cost of the one-word fix** (`cp: Integer` → `cp: LongInt`, in both the interface line and the
`.inc` implementation): **163,978 → 173,098 B = +9,120 B**, DGROUP unchanged (42,508), warnings 307 → 1.
The cost is the newly-alive comparisons, which were previously optimised away as constants. A `LongWord`
(16-bit unsigned) parameter costs the identical **+9,120 B** and also clears the warnings.

**T25 IS FIXED (2026-12-02, Batch 7a) - and the "there is no cheap version" conclusion above was WRONG.**
There was a cheap version; it was a different SHAPE, not a different type. The 334-comparison chain was
replaced by a generated **sorted range table + one binary search** (`tools/gen_punctsym.awk`), which is
correct for every code point and costs **−108 B of app and +2,004 B of DGROUP** instead of +9,120 B of
app. The reason the naive fix is so expensive is that widening the parameter makes ~668 comparisons the
compiler had DELETED come back as live machine code - the binary was partly small BECAUSE it was broken.
The table moves the same information into 334 x 6 B of RODATA and ~35x fewer comparisons per call.
**SUPERSEDED ON SIZE BY BATCH 7c (2026-12-02): the starts are now page-biased `Word`s, so the table is
334 x 4 B = 1,336 B, not 2,004 B, and the row went to −648 B app / −664 B DGROUP.** The correctness
argument above is unchanged; only the "and it costs 2,004 B of DGROUP" part was over-priced, because the
encoding was wider than the data. See gotcha 117's follow-on.
**Lesson: when the compiler offers to make a program bigger in order to make it correct, check whether
the data wants to be a table before paying for the code.**
Proof: `tests/punct_test.pas` compares the new function against the ORIGINAL chain (kept as
`tests/punctsym_ref.inc`, widened to `LongInt`, and deliberately outside `core/` so the app can never
link it and it costs 0 bytes) for **all 1,114,112 code points - 0 mismatches**; and `tests/psprobe.pas`
proves it **on MS-DOS 3.3** (12/12, including the above-wall cases), because a native pass is not
competent evidence about this bug. **4,453** code points that must answer TRUE were answering FALSE on
the target before this - that number is what the bug was worth, and `punct_test` fails if it ever
drops to 0.

**BUG N2 — case folding genuinely differs between native and i8086 from U+A600 upward; it is NOT the
range-table rewrite.** The full-range hash dump (per-8192-code-point FNV over `CaseFold(CodePointToUtf8(cp))`,
U+0000..U+1FFFF, sources md5-identical on both sides) agrees for blocks 0-4 (U+0000..U+9FFF) and diverges
from block 5 up; a finer per-256 dump puts the **first differing block at cp 42496..42751 = U+A600..U+A6FF**.
The `edge` cases (ASCII, astral copy-through, invalid bytes, 1→2 and 1→3 cp folds) match exactly.
**Item 8 is exonerated, by a test on the target itself:** the same driver was built twice for i8086,
once against the pre-`c1c142b` `cmarkutil` (md5 `424f3aa5…`) and once against the current one
(md5 `d1388fb6…`), and the two guest logs are **byte-identical** — so the range table behaves exactly
like the table it replaced *on the target*. Both also agree natively. **The difference is therefore in
code both versions share** — `DecodeUtf8CharP` / `CodePointToUtf8`, i.e. 3-byte UTF-8 assembly and
re-encode on a 16-bit target — and it is present in **deployed build 20**.
**Not root-caused yet.** A native `utf8probe` (round-trips U+0FFF/U+1FFF/U+2000/U+7FFF/U+8000/U+A000/
U+A600/U+FFFF through `CodePointToUtf8`→`DecodeUtf8Char`) is **clean on native** and is staged at
`<scratchpad>/utf8probe.pas`, ready to build for i8086 — **run that first**, it isolates decode vs encode
in one boot. The prime suspect is the intermediate in `LongInt((b and $0F) shl 12)` being computed in a
narrower signed type on i8086, but that is a **hypothesis, not a measurement** — do not fix to it.
**Impact is narrow but real:** it is above the BMP-ASCII range, it does not affect `sample.md`, and the
guest export of `sample.md` is byte-identical to build 20. Tracked as **T26**.

### Phase 4 — RAM (the real constraint)
* ~~**T24. `ENT_DATA` is a typed-const `string`, so the entity table is paid for twice.**~~
  **REFUTED 2026-12-01 - there is no second copy. Closed; do not re-open.** The claim came from a
  confounded A/B (gotcha 93). Disproof, two independent lines: **(1)** `Length(ENT_DATA)` = 18,595, and
  8 (AnsiString header) + 18,595 + 1 (NUL) = **18,604 = the exact size of the RODATA blob** in the map,
  so the blob is already a fully-formed AnsiString image in DGROUP and the 4-byte `ENT_DATA` symbol is a
  pointer straight to it - there is nothing to copy at start-up. **(2)** Built for real with the storage
  changed to `PChar` (no header, no possible copy): free memory at start-up moved **+48 B**, and binary
  163,978 -> 163,940, DGROUP 42,508 -> 42,502. That was measured on MS-DOS 3.3 against a same-source
  control. The `PChar` change was **reverted** rather than kept for 38 B, because it also broke
  `tools/gen_entities.awk`, which only parses `ENT_DATA: string` (gotcha 95) - so the entity decode
  parity harness stopped working against the regenerated file. Remaining real prize in this file:
  **T8** (~1 KB), not 18.6 KB.
* **T27. (NEW, 2026-12-01, measured by Batch A) The three big BSS buffers are 12,096 B of the 15,218 B
  BSS** - `dos/markit.pas` lines 205-206 and 312: `Shadow: array[0..CELLS-1] of TCell` (4,000 B, the
  frame we want on screen), `RealBuf: array[0..CELLS-1] of TCell` (4,000 B, the mirror of what is
  actually in video memory that the differential `FlushVideo` diffs against) and `ReadBuf:
  array[0..4095] of Byte` (4,096 B). Cheapest by far: **`ReadBuf` is transient** - live only inside
  `ReadFileAll`/`WriteFileAll` - so taking it from the heap for the duration of a file operation returns
  **4,096 B of DGROUP permanently** for one allocation on a cold path. **`RealBuf` is the one to leave
  alone**: removing it means reading MMIO per cell at `$B800`/`$B000`, and the code comment records that
  the 8088 MMIO path is exactly what made typing crawl - do not "optimise" it without measuring on an
  8088. Price all of this in DGROUP, and note a mono adapter needs both buffers.
* **T27 `ReadBuf` → heap: LANDED 2026-12-02 (`d1e1bdd`), −4,096 B DGROUP for +208 B app.** The user
  overrode the "not recommended now" note below ("err on the side of freeing that drawer space, since we
  are not nearly done with feature work, as long as you can do it without breaking functionality"), and
  it is now guest-verified on MS-DOS 3.3: two-chunk load of `SAMPLE.MD`, byte-identical Save round-trip,
  byte-identical HTML export. `Shadow` and `RealBuf` are **not** touched - see the `RealBuf` warning
  below, which stands.
* ~~**T25. (NEW, 2026-12-01) Fix BUG N1 - `IsPunctOrSymbolCP` 16-bit `Integer` parameter. Costs +9,120 B.**~~
  **FIXED 2026-12-02 (Batch 7a, `bfb9635`) for −108 B app / +2,004 B DGROUP, not +9,120 B.** The recorded
  "**there is no cheap version**" was true only of *widening the parameter*; the cheap version was a
  different **shape** - a generated sorted range table plus one binary search. Real target-only
  correctness bug (emphasis flanking wrong above U+7FFF; 307 compiler warnings proved the dead
  comparisons; **4,453** code points answered FALSE that must answer TRUE). Now proven over all
  1,114,112 code points natively AND on MS-DOS 3.3. See *BUG N1* above for the method and the lesson.
* ~~**T26. Root-cause BUG N2 - native-vs-i8086 case-fold divergence from U+A600.**~~ **FIXED
  2026-12-01 (`203264b`), and the prime suspect was right: an uncast shift in the UTF-8 decoder.**
  `DecodeUtf8Char` assembled multi-byte sequences by shifting a narrow **signed** intermediate, so
  **every code point >= U+8000 decoded wrong on the target** while native (`Integer` = 32-bit) was
  clean - which is precisely why 652/652 could not see it. Fix: **cast before the shift**, +48 B.
  This also closed the divergence Batch B was going to hunt: the per-code-point fold dump now agrees
  native↔i8086 across U+0000..U+1FFFF. **Deployed build 21 already contains the fix; build 20 does
  not** - one more reason the next deploy is worth having.


### Phase 5 — conditional, deferred, declined
* ~~**T15. `dcne` −3,590 B — CONDITIONAL, do not take yet.**~~ **CLOSED 2026-12-02 - both halves are
  already landed, there is nothing left to take.** Verified rather than assumed: no `on E: TObject` anywhere
  in `core/*.pas` or `dos/markit.pas` (the export handler is a bare `except` with a comment at
  `dos/markit.pas:2077` explaining why), and `VMT_TOBJECT` is **0 occurrences in the current link map**.
  The cost - losing the exception class name in `Export failed: <ClassName>` - was paid when T1 closed,
  and the RTL prints the class name itself for unhandled exceptions. Do not re-open.
* **T16. Unmeasured engine ideas:** per-char `s := s + c` → fixed buffers (`CodePointToUtf8` 773,
  `DecodeUrlOrTitle` 641, `PercentEncodeUrl` 602, `ParseEmphDelim`, `IntToStrLocal` 385); collapse
  repeated set-expressions and the "skip ≤3 leading spaces" idiom; table-drive the rest of
  `HtmlBlockType`; dynamic arrays → fixed/linked (~1.7 KB, but changes RAM behaviour — own decision).
* **T17. Hand-rolled command line (~1.25 KB) — DECLINE for now.** `SETUP_ARGUMENTS` 961 +
  `SETUP_ENVIRONMENT` 289 are pulled only by `ParamCount`/`ParamStr`, but it changes quoting semantics
  and needs the PSP format from a primary source, never from memory.
* **T18. Closed / dead — do not re-open:** size-audit item 7 (`cmem`, UTF-16 machinery,
  `NormPath`/`Fix83Name`, `-Xs`) and the flag sweep (`-G*` fail on i8086; `-Cr- -Co- -Ci-` only −128 B
  and removes checking we need while T1 is open). Item 8 speculative: `DrawStatusBar`/`FormatPos`
  table-driven is a guess; **UPX declined** (distribution-only, RAM unchanged, unverified for 16-bit MZ/EXE).
* **T19. Bug-list verifications (no size work — batch into a VM pass):** **Save As** end-to-end (never
  tested) · `MARKIT B:SAMPLE.MD` from a cold prompt — the file loads and renders but `CurFile` came back
  empty; the browser bare-name `X:`-strip fix (committed `afbb011`) is aimed squarely at this failure
  mode (it stops `CloseBrowser` composing `B:\b:sample.html`), so **re-test it before treating it as
  live** · ~~**Enter in the browser "File Name:" field is a silent no-op**~~ — **fixed**, committed
  `afbb011`; **still unverified in-guest** - the 2026-12-01 guest run used a plain File->Save on a
  named document, which never opens the browser, so the browser path is still unexercised ·
  **Ctrl-C does not exit** — either implement a
  working path or fix the wrong "escape hatch" comment · **Shift+Tab reverse-walk** is ignored under
  DOSBox (Tab-forward works) — revisit only if users complain.
  · ~~**`WriteFileAll` reports success on a truncated write**~~ and ~~**`Integer` counters make any
  document over 32,767 B save as an EMPTY file reporting success, and cannot be opened at all**~~ —
  **BOTH FIXED 2026-12-01** (`e04c7cf`), verified on MS-DOS 3.3; see *File I/O - FIXED 2026-12-01* ·
  **NEW (2026-12-01, found, deliberately NOT fixed — user's call): the quit path calls `SaveFile` and
  ignores the result**, so a failed save on exit is still silent · **NEW: `Save` has no free-space
  pre-flight** while export has one · **NEW: `Assign(f,'')` still binds CON inside `ReadFileAll`/
  `WriteFileAll`** (gotcha 18) — three lines to guard, not done ·
  **NEW candidate (not a fix): `DoSplit` pre-count + single `SetLength(FLines)`** — 652/652 native,
  O(n²)→O(n), and it moves T1's threshold from k=16 to k=32. Land only with approval, on its own
  merits.
* **T20. Export progress indicator — approved in principle, gated on T1.** A `StatusMsg := 'Exporting…'`
  plus flush is nearly free; build a real bar **only** if measurement after T1 shows a multi-second
  phase. (Assessed: export is one pass over a document that already fits in conventional RAM, and
  there is no measured slow phase.)
* **T21. Deploy validation — build 21 is now the shipped build; VALIDATION STILL OPEN.** Build 20 was
  deployed 2026-12-01 and **build 21 superseded it the same day** (see the *build 21 deploy record* —
  guest-verified on MS-DOS 3.3, About reads build 21, export byte-identical to build 20). What remains
  has not changed and now applies to build 21: the **two-VM full-feature
  checklist** (needs the user to name the current agent VMs and grant a hands-off keyboard window), and
  the user's two physical machines - **including the 64 MB DOS 6.22 box, whose reported hang is the
  symptom never once reproduced outside the container.** Take this VM pass before further size work:
  it also retires the `-O2 -Os` / builds 17-21 hardware debt (T6).
* **T22. Options menu — user-deferred** (colour schemes, WYSIWYG view, undo/redo, find/replace) until
  the bug list is clear; undo/redo depth needs a per-step RAM/perf measurement first.
* **T23. Housekeeping:** bind `dosbox-test`'s published port 8386 to `127.0.0.1` only · add a
  reproducible in-repo Dockerfile baseline (the COW-clone is an ad-hoc checkpoint) · copy the size-rig
  scripts out of the throwaway container (`/root/p2/`) if the size programme continues ·
  backlog scratch: Windows release-notes "Y2K compliant" joke.
* **T29. DEFERRED to the VM / real-hardware phase (user order 2026-12-02): the two INT 11h equipment-word
  adapter tests poke bits that are not the video field, and cannot be fixed in DOSBox.** Found by the
  2026-12-02 skills review. **The documented truth** - PS/2 & PC BIOS Interface TR Apr87 (pp. 2-45 and
  3-3, BDA 40:10), Phoenix *System BIOS for IBM PC/XT/AT*, o3one DOSREF, and the standard BDA reference
  all agree: initial video mode is **word bits 5,4 = `AL and $30`**, encoded 00 = reserved / EGA-PGA-VGA,
  01 = 40x25 color, 10 = 80x25 color, 11 = 80x25 mono, and **there is no "EGA present" bit anywhere in
  the equipment word**. Our tests are elsewhere: `MonoAdapter` ([dos/markit.pas:365](<dos/markit.pas:365>))
  tests `AH and $30` = **word bits 12-13** (reserved / internal-modem / game), and `EgaPlusAdapter`
  ([dos/markit.pas:529](<dos/markit.pas:529>)) tests `AH and $08` = **word bit 11**, the RS-232 adapter
  **count** MSB. **Why it has never bitten, and why a blind "fix" is dangerous:** both bits are 0 on every
  machine measured so far, so both tests return False and detection actually rides on the *other* signals
  (the `IBM RUNTIME CONFIG` ROM signature at F000:AA55 and the CGA CRTC `$3DA` probe) - these two are
  documented in-code as tie-breakers only. The comments also record a **real measurement**: build 8 asked
  a real 86Box CGA card for mode 7 (black screen) because of a bit-3 test, on a BIOS returning `AX=$006D`
  - so the current bit choices are a deliberate scar, not carelessness. Note the in-code comment's stated
  reason ("the parallel-printer count bits live in AL") is **itself wrong** - printer count is word bits
  14-15 = `AH and $C0`; bit 3 is "not used" on the original PC and "serial printer attached" on the PCjr,
  which is probably what build 8 actually hit. **Also: `AL and $30` cannot identify EGA at all** (00 means
  EGA *or* PGA *or* VGA *or* nothing), so switching to the documented field would not by itself make
  `EgaPlusAdapter` meaningful - it would need INT 10h AX=1A00, which real CGA BIOSes answer as
  "unsupported" and DOSBox-X implements on every machine type (already recorded in the code comment as
  the reason it was rejected). **Do not change either test blind.** Action for the VM/hardware phase:
  read and record `AX` from INT 11h plus INT 10h AX=1A00 on each real adapter type (MDA/Hercules, CGA,
  EGA, VGA) and on each 86Box machine type, then rewrite the tests against the measurements. Until then
  `/M` and `/C` remain the documented escape hatch. **No code change made.**

**The trajectory projection is obsolete and beaten: the plan projected ~172-176 KB and ~13 KB of
DGROUP headroom; HEAD is 156,312 B with 29,494 B of headroom.** What is left is no longer a size
programme: **T28** (export capacity), **T21** (the VM + physical-hardware pass build 21 owes, and **T29**
- the INT 11h adapter-bit measurements - should ride along on that same pass, since neither can be
settled in DOSBox), and **T25** (+9,120 B of correctness, user's call). New items found by the 2026-12-02 skills review are
in that review's report and get folded in here once the user has chosen which to do.


## Permissions Log
- 2026-11-25: **User** installed **Apple `container` 1.7.1** (signed `.pkg`, admin password);
  `container system kernel set --recommended` auto-downloaded the Kata arm64 kernel.
- 2026-11-25: **User** installed **FPC 3.2.2 arm64 native** via Homebrew for the native conformance
  test on the Mac. Permitted.
- Container-internal packages (Xvfb, xz-utils, python3, curl, **mtools**, the
  **FPC x86_64→i8086-msdos cross-compiler** at `/root/fpc-dos/`) were installed inside the disposable
  VM — not on the Mac.
- 2026-11-28: **User** pointed the agent at the **Xcode MCP** route for 86Box window/screen access
  (per-session approval via the Xcode dialog). **No longer used** — see the 86Box loop dead ends.
- 2026-11-29: **User** granted use of 86Box agent VMs (a specific set was named then; **the user has
  since changed the VM set — old names are stale, ask for current ones**). Only agent-designated VMs
  are ours; the 86Box app and the user's own VMs are off-limits.
- 2026-11-29: **User** order — **never modify VM configuration**. Absolute, no exceptions.
- 2026-11-30: **User** order — MS-DOS/retro technical reference material is removed from this file and
  must not be reconstructed from memory.
- 2026-11-30: **User** approved a **local Git repository** in the working dir (branch `main`, no
  remote, nothing pushed) and confirmed the repo may live inside Dropbox.
- 2026-11-30: **User** order — the VM set has changed; every specific 86Box VM identity, guest disk and
  drive mapping has been deleted from this file. **Ask which VMs are available** before any VM work.
  VM configs and disks remain read-only/untouched.
- 2026-11-30: **User** order — keep exactly one to-do list (the master one); trim stale archaeology
  from `rules.md` to save context, keeping knowledge won.
- 2026-12-01: **User** order — `dosbox-test` is the working container and **`dosbox-p2` was deleted**
  after everything of value was salvaged into `dosbox-test` (no parallel agent any more). Test writes
  went to the container's own C: (`322-raw.img`); `markit35.DSK` was never mounted during this session
  and was not touched.
- 2026-12-01: **User** decision — the FPC **3.3.1 trunk snapshot is rejected** for shipping (unstable);
  the export fix proceeds as the document-buffer pooling project (B1 = T14).
- 2026-12-01: **User** order — commit each checked-off item and keep a running size ledger in
  `rules.md` for the session (table under *Current state (2026-12-01)*).

- 2026-12-01: **User** reports that **another agent created and installed four retrocomputing
  skills** - `msdos-programming`, `realmode-pc`, `pc-video-adapters`, `fpc-dos` - and directs this
  agent to use them for codebase review. Installed under `~/.lmstudio/skills/` by that route; this
  agent installed nothing. See the caveat in *What this file deliberately does NOT contain*: the
  `msdos-programming` skill's known-bad #5 is superseded by our own re-measurement.
- 2026-12-02: **User** order - verify three suspect skill claims against external sources and delete
  the bad information so it cannot be reused. **This agent modified two installed global skills**,
  `pc-video-adapters` and `msdos-programming`, staged in the session scratchpad and applied with
  `skill.install` (**nothing under `~/.lmstudio/` was written with file tools or shell**). Corrected:
  the text-mode attribute byte (CGA/EGA/VGA **and** MDA), the INT 1Bh / INT 19h identities, and the
  INT 21h/36h vs RTL `DiskFree` claim; new IBM/RBIL sources were added to each skill's
  `data/sources.md`. **None of the three produced a source-code change** - the app's attribute bytes,
  its INT 1Bh hook and its raw free-space call were all already correct. See gotcha 106.
- 2026-12-02: **User** order - same treatment for two further errors found in the same skill ("as with
  the other skill errors, verify with multiple external sources and record whatever's true in the skill
  and remove incorrect info"). **This agent reinstalled `msdos-programming` a second time**, staged in
  the session scratchpad and applied with `skill.install` (**nothing under `~/.lmstudio/` was written
  with file tools or shell**). Corrected: INT 21h AH=4Eh takes the attribute mask in **CX** (not AL, and
  the DTA gets the FindFirst data block, not an FCB) and AH=1Ah Set DTA takes **DS:DX** (ES:BX is only
  the 2Fh Get return); known-bad #11 and #12 added, both table rows rewritten, `data/sources.md` gained
  the `[MSDOS-SRC]` key (Microsoft's released MS-DOS source) and a fuller `[DOSREF]` citation. **No
  source-code change - our `FindFirstCls()` was already correct on both counts**, so the binary is
  unchanged at 156,312 B / DGROUP 36,042.
- 2026-12-02: **User** order - "put an updated build on the test floppy". **This agent rewrote
  `mktest.DSK`** (the test floppy) in the container and synced it back to the repo, wiping and
  reformatting a fresh FAT12 image per the disk-hygiene rule rather than updating the stale one in
  place. **`markit35.DSK` (the hand-test/deploy floppy) was NOT written** - it was never mounted during
  this operation and its md5 was verified unchanged afterwards in both locations. No deploy occurred and
  `APP_BUILD` was not incremented; build 21 remains the deployed build.
