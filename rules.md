# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ THIS FIRST after every compaction.** Single source of truth; the Dropbox copy is the only
> one (no scratchpad copies — they desync). Update it when the user says so.
> **The only to-do list in this project is [🧭 MASTER TO-DO](#-master-to-do--the-one-work-list) below.**
> There are deliberately no other checklists; if you find one, it is stale — fold it in or delete it.

## ⛔ HARD CONSTRAINTS (do NOT violate)
- **Host:** no installs, host Python scripts, or one-off binaries without asking (compilers, emulators,
  package managers, Homebrew/pip/uv, SDKs). Log grants in the **Permissions Log**. Never edit under
  `~/.lmstudio/` with file tools — protected, no shell route-around; skills via
  `bionic_tool(name="skill.install", args=["--skill-folder-path", <scratchpad folder>])`.
- **⛔ NEVER TOUCH 86Box VM CONFIGURATION — EVER.** Nothing under
  `~/Library/Application Support/86Box/Virtual Machines/` (incl. `86box.cfg`): no edits, `sed`, reverts,
  CLI overrides, or renderer/CPU/clock experiments, **not even temporarily**. Have the user do it in the
  86Box UI.
- **⛔ Desktop scope is the agent VMs and NOTHING ELSE.** Never quit the 86Box app. Only user-designated
  agent VMs are ours (**the set changes; ask, never assume**); kill only our own VM process
  (`kill -9 <vmpid>` from `pgrep -fl "vmname <vm>"`; SIGTERM ignored). No Finder, other apps, or
  window/file/automation work outside the VMs; `set frontmost` on an agent 86Box process is allowed.
  Never move windows to fix an occluded capture; verify the frame.
- **⛔ Typing into a VM STEALS THE USER'S KEYBOARD.** **Never batch a multi-command run:** type one short
  line, screenshot, **read back the echoed command BEFORE Enter.** Never type while the user might be.
  **Prefer the headless container** (no keyboard, no focus); ask for a hands-off window if unavoidable.
- **⛔ Never write to the hand-test floppy (`markit35.DSK`)** — no in-guest write, host `mcopy`, or
  remount experiment — **without an EXPLICIT deploy order**; guest A: writes are erratic. Verify on
  **C:** instead. A **deploy** = increment `APP_BUILD` + copy the binary to the floppy image, **only on
  the user's explicit word**; a test update is NOT a deploy.
- **No invented policy about `rules.md` in either direction:** do exactly what the user says about this
  file, each time; never generalise an instruction into a standing rule or prohibition.
- **Container:** stop it when not needed (brief compile-only start is fine: `sleep infinity`, no
  DOSBox/VNC). **Shut the GUI stack down when a job finishes:** `POST /control/shutdown`, wait,
  then `pkill -9 -x` dosbox/Xvfb/x11vnc (`-x`, never `-f`; zombie rows normal). Test-env snapshots:
  LOCALLY, never Dropbox.
- **⚠ Scope discipline:** one approved change = that change only; no bundled "improvements". Report
  anything else noticed.
- **⏱ Keep waits and `timeout_ms` SHORT.** Never block for minutes on a DOS command, keystroke, or API
  call: **use 10 s waits, retry twice (3 × 10 s), then report state with a screenshot. Never escalate to
  30/45/60/120 s** (a long `sleep` in a bridge pipe blocks the call). Batch work, reply concisely, don't
  pause needlessly; if an approach fails twice, stop, re-read this file, change strategy.
- **Reporting:** read your own screenshots; never make the user read one. Verify claims against a primary
  source before recording; never present an inference as a measurement. Never call a reference
  implementation or known-good output "the oracle"; say *reference*, *baseline*, *check*.
- **Read the existing docs instead of writing new docs or helper scripts for a tooling problem.** If they
  genuinely don't cover it, **pause and report** rather than improvising.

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

**Deployed: build 22** (`APP_BUILD = 22` in `dos/markit.pas`) — **155,708 B**, **DGROUP 37,534**, headroom
**27,998 B**. Confirmed by the user on a real 86Box VM (4.77 MHz 8088, 640 KB, DOS 6.22): it loads, it
exports HTML, and `Alt+F` works. `Shift+Tab` is still unverified in-guest.
**The HTML export bug is closed** (it wrote a 0-byte file on DOS 3.3 and hung on 6.22). Export emits **no
`<style>` block** and the extension is **`.htm`** — both user orders, both recorded in code comments.
**Batches 1–8 are closed**; their records are in `git log`, not here. **Batch 7b was dropped by the user**
(6-bit letter aliases) and the **2,125-entity table is permanent** — do not re-propose shrinking it.
**Batch 6a (block I/O) dismissed. Batch 6b (flat line storage) was built, measured on target and
REJECTED:** a 63× keystroke regression (11.0 ms → 691.7 ms), because a mid-document edit is
O(document bytes) by construction. `core/linestore.pas` is dormant, tested, unused infrastructure on
branch `bionic/linestore-switch`, not to be landed as-is. Undo/redo does **not** get cheaper with a flat
buffer: an inverse edit is O(line) with `Lines[]` and O(document) with a flat buffer.
**The remaining capacity ceiling is the engine's per-line arrays, not the front-end's storage.**
**Open: Batch 9, the single VM / real-hardware pass** — everything that cannot be settled in DOSBox (see
the master to-do).
**Parked, do not start without an order:** MARKIT-vs-`EDIT.COM` snappiness — the enabling question is
already answered (keystroke injection is reliable at ~54 cps with per-character `key code`,
`tools/vmprobes/ty.sh`; see *86Box agent loop*), so this is parked as *ready*, not blocked, and nobody
has ever run `EDIT.COM` here. `tools/vmprobes/hwprobe.pas` is uncommitted (a real `LongInt` overflow fix
plus timing/BDA corrections) and `tools/vmprobes/rect` is an untracked binary: both get resolved in the
VM phase.
**The comment/rules overhaul (this pass):** every code comment now complies with
[docs/comment-practices.md](docs/comment-practices.md); fixed-bug archaeology lives in comments and
`git log`, not in this file. Tracker IDs were removed from comments and put in commit messages, so
`git log --grep=T28` is the issue tracker.

## Fault families: do not re-litigate (all measured, all negative)

**The export-death bug (T1) was a FPC 3.2.x i8086 codegen/RTL regression:** the compiler's automatic
managed-type bookkeeping on heap records. `New` + a grow-in-record `array of string` + `Dispose` is clean
on FPC 3.0.4 and dies on 3.2.2; `GetMem` + `FillChar 0` + hand-finalise is clean on both. The FPC heap
manager was rewritten in 3.2.0, the same window. Fixed by **removing the mechanism** (pooling), never by
dodging one instance of it. **Reporting it upstream is still open**, and the A/B table above is what a
report needs.
**⛔ SURVIVING IS NOT SAFE for this family.** The outcome was decided by build/heap **layout**, not by
data shape: the same logical shape died in one build and completed every pass in another, and the
fields × records-alive-at-once matrix was **non-monotonic in both axes**. Record-reshaping re-rolls the
dice; only the **link map** distinguishes "removed the mechanism" from "re-rolled the layout". Two false
"fix found" claims is the recorded cost of forgetting this.
**⛔ DO NOT RE-TEST:** memory supply at any scale · stack overflow (`-Ct` raised no RTE 202 at any size) ·
guard allocators and **any** custom memory manager (`GetMemoryManager` hangs, `SetMemoryManager` kills the
program — a user-installed manager is impossible on this target) · `Copy`/concatenation and string
temporaries · raw `GetMem`/`FreeMem` churn · class-instance managed fields · `try..except` frames ·
pointer arrays · `NewBlock`/`FreeBlock` or any record reshaping as a fix · pre-sized or grown arrays as a
fix · upgrading inside FPC 3.2.x (3.2.0 dies exactly like 3.2.2) · every `-O*` codegen differential ·
`ParamStr`/global-AnsiString · range checking at any scope · file logging inside `ExportHtml` (it does
**not** crash — an earlier claim that it did was wrong).
**Two facts that keep saving time:** the i8086 long-string header is **4 bytes** (refcount Int16 at
`data-4`, length Int16 at `data-2`), **not the 12 of 32-bit targets**, so every "one block past the end"
argument built on a 12-byte header used the wrong offsets; and **a header word that reads as ASCII is
document text, not corruption** — so test inputs must be **distinct per line** or a bad pointer names
nothing.
**Route B2 (a different compiler) is CLOSED:** FPC 3.0.4 is clean on the fatal construct but the app will
not link on it (`SYSTEM_TEXT` over 64k by 1,182 B, `DGROUP` over by 11,476 B, probes +26 % size). Nothing
newer than 3.2.2 exists for i8086, and the 3.3.1 trunk snapshot is **rejected by the user** as too
unstable — do not re-propose it. See *Toolchain facts* for the download-server record.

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

## Verification and harnesses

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


## Size/RAM measurement method (PROVEN — use this instead of guessing)

**DGROUP has a hard 64 KB ceiling and this app lives close to it.** Failure is a link error,
`Data segment "DGROUP" too large (exceeds 64k by N bytes)`. RODATA/DATA/BSS growth can break the link
even when the `.EXE` would still have fit, so **check headroom after any change that adds static
data.** DGROUP = `_NULL`+`_AFTERNULL`+`DATA`+`RODATA`+`BSS`; read it from the `-Xm` map's `Segments
list`. The entity blob is the only large shrinkable DGROUP consumer we own.

**Measured i8086 / LARGE-model constants** (probe program + map — docs give 32/64-bit values):
`SizeInt` = **2** · `Pointer`/`PtrInt` = **4** (far) · AnsiString header `TAnsiRec` = **8**, not 12 (the
FPC wiki's "3 pointerfuls / 24 B" is a 32/64-bit statement). The linked heap manager is the **tiny
heap** (map has `REGISTERTINYHEAPBLOCK`, no `GrowHeap`), so a string of length L costs
**`align(L + 13, 8)`** per allocation.

**Binary composition:** compile with `-Xm` (~40 s, no guest) and aggregate the map by unit/segment.
CODE sections list size/owner on the *following* line, RODATA/DATA/BSS on the *same* line; symbol size =
next symbol's address − its own within a segment. The reference graph is in the **`Removing
unreferenced sections`** block (`Keeping … N references` / `References …`), *not* in `Archive member
included because of file`. Symbol case is mixed — compare case-insensitively. Structurally: the engine
is ~43% of code and the FPC RTL ~28% (long strings + heap + exception tables, not features), and the
overwhelming majority of the data segment is the engine's constant tables — the price of 652/652, which
the user chose to keep (−42 KB available, declined).

**Rules, each bought with a wrong number:**
* **Fresh directory per build.** A reused directory with stale `.ppu`/`.o` makes FPC silently link units
  built with different options — it produced a bogus −7,256 B result twice. Proof of a real rebuild: the
  log shows `Compiling …/cmark.pas` and ~8,048 lines compiled.
* **Report NET, not gross.** De-classing looked like −4,756 B gross and was **−267 B net** (constructors
  reappear under mangled names).
* **An unreachable duplicate is already free** — smartlinking drops it (`TParser.FindRef` never appears
  in the map). Test before estimating any "duplicated code" saving.
* `-Xm` takes **no filename** (writes `<output>.map`); `-vmm` is not a valid option here.
* **⚠ Tick-based timings are machine-relative** — the bench counts the emulated timer, so it is immune to
  host slowdown but only comparable to runs on the same machine. **Never divide one machine's figure by
  an *assumed* figure for another to conclude "N× slower".**
* Type sizes: measure with a probe + map, never from documentation.
* Host BSD `awk`: no `strtonum`, and `/* … */` comments in a script file are a syntax error — use `#`.
* `container exec … bash -lc '…'` still expands `$M`, `$1` inside single quotes — quote or escape Pascal
  directives like `{$M}`.
* Entity blob format: `&semi;` contains `0x3B`, so `;` can never be a name/value separator.
* try/except size is the **`except` clause**, not the `try` block (all five sites measured −336 B).

**Sources:** [Size Matters](https://wiki.freepascal.org/Size_Matters) ·
[FPC §$M and string memory](https://www.freepascal.org/daily/doc/prog/progsu104.html) ·
[TSystemCodePage = Word](https://www.freepascal.org/docs-html/rtl/system/tsystemcodepage.html) ·
[FPC `fixes_3_2` rtl/inc](https://gitlab.com/freepascal.org/fpc/source/-/tree/fixes_3_2/rtl/inc) ·
[TDE 5.1v (PD) on the FreeDOS mirror](https://ibiblio.org/pub/micro/pc-stuff/freedos/files/edit/tde/5.1v/)
— PD ⇒ no clean-room restriction, unlike GPL FreeDOS EDIT / Blocek.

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

## 🧭 MASTER TO-DO — the one work list (2026-12-02)

**Sizes do NOT add up linearly** — each change removes code another change would have shrunk — so every
change is re-measured whole and deltas are never summed. Batches 1–8 are closed and their records are in
`git log`; everything still open is below. One item at a time, each with its own approval.

### Batch 9 — the one VM / real-hardware pass (last, and the only batch that needs hardware)
* **T21 deploy validation** — the two-VM full-feature checklist, and the user's two physical machines,
  **including the 64 MB DOS 6.22 box whose reported hang has never once been reproduced outside a
  container.**
* **T29 INT 11h equipment-word adapter tests** — `MonoAdapter` tests word bits 12–13 and `EgaPlusAdapter`
  tests word bit 11 (the RS-232 adapter count MSB); **neither is the video field.** Detection actually
  rides on the `IBM RUNTIME CONFIG` ROM signature at F000:AA55 and the CGA CRTC `$3DA` probe, so both
  tests are tie-breakers that currently always return False. Action: read and record `AX` from INT 11h
  and INT 10h AX=1A00 on each real adapter type (MDA/Hercules, CGA, EGA, VGA) and each 86Box machine
  type, then rewrite the tests against the measurements. `/M` and `/C` stay the documented escape hatch.
  **Do not change either test blind.**
* **T19 remaining verifications** — Save As end-to-end (never tested) · `MARKIT B:SAMPLE.MD` from a cold
  prompt (`CurFile` came back empty once, and the browser bare-name `X:`-strip fix is aimed exactly at
  that failure mode) · the browser path in general (every guest run so far used a plain File→Save on a
  named document, which never opens the browser) · Shift+Tab reverse-walk · Ctrl-C does not exit: either
  implement a working path or fix the comment that calls it an escape hatch.
* **EGA and mono adapters have never been exercised** — all hardware testing so far was CGA/VGA or mono
  only, and the EGA clock was wrong until 2026-12-02.

### Deferred — needs a fresh decision before any work
* **T22 options menu** (colour schemes, WYSIWYG view, undo/redo, find/replace) until the bug list is
  clear; undo/redo depth needs a per-step RAM/perf measurement first.
* **T20 export progress** — export is one pass over a document that already fits in conventional RAM and
  there is no measured slow phase, so a progress bar is not justified.
* **T16 unmeasured engine ideas** — fixed buffers for the remaining per-char appends, table-driving
  `HtmlBlockType`, collapsing repeated set expressions, dynamic→fixed/linked arrays (~1.7 KB, but it
  changes RAM behaviour, so it is its own decision).
* **The document ceiling** — `MaxDocBytes` is 32,767 bytes on the 16-bit build (`TODO(buffer-pooling)` in
  `dos/markit.pas`); deferred by the user as unlikely to block an alpha/beta, and it may fall out of other
  feature work.

### DECLINED or CLOSED — do not re-open
**T17** hand-rolled command line (~1.25 KB; changes quoting semantics and needs the PSP format from a
primary source, never from memory) · **T15** `dcne` (both halves already landed; `VMT_TOBJECT` is 0
occurrences in the link map) · **T18** closed size-audit items, the `-G*` flag sweep (`-G*` fails on
i8086; `-Cr- -Co- -Ci-` buys 128 B and removes checking we use) and UPX (distribution-only, RAM
unchanged, unverified for 16-bit MZ/EXE) · **T24**, **T5** `bothfull` (invalid on target) · **T6** the
`-O2 -Os` hardware debt (retired) · **Batch 6a** block I/O (dismissed) · **Batch 6b** flat line storage
(rejected, 63× keystroke regression) · shrinking the **2,125-entity** table (user order: it stays) ·
**T25** (fixed by Batch 7a — it was never the money call it was priced as) · **Batch 7b** aliases.

### Housekeeping (T23)
Bind `dosbox-test`'s published port 8386 to `127.0.0.1` only · add a reproducible in-repo Dockerfile
baseline (the current container is an ad-hoc COW checkpoint) · copy the size-rig scripts out of the
container if the size programme continues.

### Gotchas
The two *Gotchas won* sections above are the live list, kept in full on purpose. Tending them is the next
pass after this overhaul.

## Comment standard (house law)

[docs/comment-practices.md](docs/comment-practices.md) is the bible for every comment in this repo: one
sentence or a fragment, **at most two lines**, never a comment that duplicates the code, explain
apparently-redundant code so nobody "simplifies" it away, link copied code and external references,
measurable `TODO(scope):` markers, decorative dividers always cut.
**Kept on purpose as multi-line:** binary-format and grammar specs — the generated `.inc` headers, the
HTML tag grammar, the line-store layout — and the header of each test harness (its WHY, its invariants
and its build/run recipe). Those are specs and test-design notes, not prose.
**Tracker IDs live in commit messages, not comments:** `git log --grep=T28` is the issue tracker. Fixed
bugs are git history; a comment states the rule the code still has to obey, not the story of how it got
there.
**Counting basis for every comment number quoted in a commit message:** full-line `{ }` comment lines
only; a trailing comment is part of its code line and is not counted (the bible's own measure). The
earliest comment-pass commits on 2026-12-02 counted trailing comments too, so their numbers run ~100
higher on the same file and are not comparable with later ones.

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
