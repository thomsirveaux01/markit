# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ THIS FIRST after every compaction.** Single source of truth; the Dropbox copy is the only
> one (no scratchpad copies — they desync). Update it when the user says so.
> **The only to-do list in this project is the *Current state & MASTER TO-DO* section below.**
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
  adapter registers, real-mode minutiae. **Do not re-add any of it from memory.** When a task needs it,
  read the installed global skills (every fact cited to a primary source):
  - **`msdos-programming`** — MS-DOS INT 21h (DOS kernel), cited to MS-DOS 3.3/5.0/6.x references.
  - **`realmode-pc`** — 8088/real-mode + original IBM PC BIOS (segment:offset, IVT, BDA,
    INT 11/12/13/16/1A/1B), cited to the 1981 PC TR & Intel 8086 manual.
  - **`pc-video-adapters`** — MDA/CGA/EGA/VGA (INT 10h, video memory, modes, CRTC ports, attribute
    bytes), cited to IBM OA2 1984 & RBIL.
  - **`fpc-dos`** — Free Pascal i8086/msdos (DOS unit, memory models, interrupt directive, Mem/Port,
    managed types), cited to FPC 3.2.2 docs/source.
  - **⚠ A skill citation is not a verification.** Errors have been found inside skills — including
    inside their own "do not repeat these errors" lists, phrased as verified corrections with citations,
    and inside pre-digested INT 21h **table rows**, the highest-risk place of all because a table row is
    exactly what gets copied without reading the prose around it. Before acting on any bit-layout,
    register or interrupt claim: get a **second independent source, or measure**. Any
    correction goes back **at source**, staged in the scratchpad and applied with `skill.install`.
- **INT 21h/36h: keep the raw call, never the RTL `DiskFree`** — the RTL drags in the 7303h CD-ROM
  probe. **Free bytes = AX × BX × CX**; DX is the *total* cluster count and is not part of the product.
  Recorded in the `fpc-dos` and `msdos-programming` skills.

- **DOS command-line usage** (navigation, wildcards, switches, batch, `CONFIG.SYS`) → the
  **`msdos-command-line` skill**.
- **Which 86Box VMs exist** and their disks/drives/hardware — the user owns and changes the set. **Ask
  which VMs are available** and confirm drive letters in-guest. The *method* is recorded; the *targets* are not.
- **Implementation detail and the reasoning behind code choices** → comments in `dos/markit.pas` and
  `core/*.pas`. The code is the source of truth. If behaviour looks wrong: read the code, then check
  a primary source before changing it.
- **Harness mechanics** (container, DOSBox-automation, mtools, 86Box, capture, keystroke injection) →
  `docs/harness-dosbox.md` and `docs/harness-86box.md`, read when doing that kind of work. They were 57 KB
  of this file and were paid for on every read; do not re-add them here.
- **Claims about what real hardware does.** Anything here describing an outcome ("renders correctly
  on CGA", "verified on the VM") is a test result, not a hardware explanation.

## Project
- **"Time to Mark It!"** (availability checked 2026-11-24) — minimalist-but-modern Markdown editors for
  *actual retro hardware*. One shared portable FPC engine, thin per-platform adapters; prefer
  battle-tested code, hand-roll only where nothing fits, document why.
- **Min specs — DOS:** MS-DOS/PC-DOS/FreeDOS 3.3+, 8088, 640 KB, 80×25 text (80×50 / 16-colour are runtime
  enhancements), app ≤ **512 KB**, one 1.44 MB floppy. **Windows:** Win95 OSR2.5+, 386, 8 MB, 800×600
  (stretch 98/2000/XP + modern 64-bit). **Win3.x** stretch (DOS is the fallback for that class); stretch
  ports classic Mac OS, PPC Mac OS X.
- **Core features (both platforms where possible):** open `.md` from other apps; plain + WYSIWYG views;
  `.txt`/`.html` import/export; `.doc`/`.rtf` import (optional); autosave; persisted user flavour;
  native-feel keyboard **and** mouse; persistent working directory.
- **Usable DOS RAM (~580–600 KB on a loaded system) is the #1 constraint;** 512 KB app ceiling is hard.

## Decisions (locked)
- **Engine:** FPC, one codebase → DOS + Win32 (+ retro ports); DOS build framework-free (no LCL),
  smartlinked. Fallbacks if FPC/DOS fails: Open Watcom (V2 fork), TCC, NASM.
- **Memory model: LARGE — LOCKED** (SMALL overflows the 64 KB code limit).
  Don't "simplify" back without re-measuring.
- **Display:** adapter-aware, hardware-truth first — detect at runtime, verify the mode after setting it,
  restore it on exit; `/M` `/C` force either path. **All adapters white-on-black** (user, 2026-11-29);
  alternate palettes belong to a future Options menu, unopened until the bug list is clear.
- **Interrupt hooking: exactly ONE hook — the INT 1Bh break guard** (`CtrlBreakHook`
  [dos/markit.pas:1049](<dos/markit.pas:1049>)): `SetVideoMode(OrigMode)`, then chain by restoring the
  saved vector with `SetIntVec` and re-issuing `Intr()` (a real `INT`), never a hand-rolled far call.
  Nothing else hooked: INT 24h → DOS, so `Abort, Retry, Fail?` works (DOS 3.3 has no "disk full" error
code to catch — hence the pre-flight); INT 23h = the wedged-app escape hatch. A past **INT 9** hook wedged input entirely; a bad chain reads as "renders
  fine, ignores all input". **New hooks need explicit user approval.**
- **Menu contract (EDIT-style):** bare **Alt arms the menu bar**; ←/→ move; ↓ or Enter opens; Esc backs
  out; Alt disarms; `Alt+F`/`Alt+H` open; `Alt+<hotkey>` executes; `F10` fallback.
- **Export contract (build 19):** export **always** asks where to write — browser opens on the document's
  own drive/directory, derived name pre-filled and editable. Extension **`.htm`** (8.3), **no `<style>`
  block** (user orders). Pre-flight free space (`need = 2 × document + 2048`) and refuse with a clear
  message; **any** failure → **erase the created file**; the message names the reason (codes: see
  `ExportHtml`).
- **Markdown 1.0 = CommonMark only;** GFM, Gruber, MultiMarkdown, Pandoc later as user flavours.
- **Windows binary:** single 32-bit Win32 ANSI, Win95 API subset (95/98/ME/2000/XP, modern 64-bit via
  WOW64); Unicode path optional later.
- **Config:** `.ini` on both platforms (portable, no registry): working dir, flavour, shortcuts.
- **Encoding:** UTF-8 internally and on disk, no BOM, no editor fingerprints; convert to the platform code
  page only at the display/input boundary. **Line endings:** detect on open, keep the dominant style on
  save, new files LF, `.ini` override.
- **Spellcheck:** one shared FPC compact-dictionary engine (hash flag + Levenshtein), **ESDB** data
  (github.com/en-wl/wordlist) as a **separate file**; skip Hunspell. DOS = on-demand small dictionary,
  Windows = live debounced squiggles. Sizes 35/50/**60 default**/70; dialects A=US B=GB-ise Z=GB-ize
  C=CA D=AU; build tooling (Python+SQLite) must **not** ship.
- **Max doc size:** dynamic, sized to available RAM, graceful "too large", allocation failures caught;
  ~256 KB (DOS) / ~4–8 MB (Win) are expectations, not caps.
- **License: MIT;** bundled components keep their own licences (ESDB MIT-like, attribution). DOS TUI is
  **clean-room** — FreeDOS EDIT (GPL-2.0) reference only; TDE 5.1v is **Public Domain**, a legitimate
  reference for the allocator/DGROUP work.

## 🧭 Current state & MASTER TO-DO (2026-12-02)

**Deployed: build 22** (`APP_BUILD`, `dos/markit.pas`), user-confirmed loading and exporting HTML on the
4.77 MHz 8088 / DOS 6.22 VM. Fixed-bug archaeology and tracker IDs live in `git log` and comments, never
here. **Sizes do not add up linearly:** re-measure whole, never sum deltas. One item at a time, each
approved separately.

### Batch 9 — the one VM / real-hardware pass (last; the only batch needing hardware)
* **T21 deploy validation** — two-VM full-feature checklist + the user's two physical machines, **including
  the 64 MB DOS 6.22 box whose reported hang has never been reproduced outside a container.** EGA and mono
  adapters have never been exercised.
* **T29 INT 11h equipment-word adapter tests** — `MonoAdapter` reads word bits 12–13, `EgaPlusAdapter` bit
  11 (RS-232 count MSB): **neither is the video field**, so both always return False (real detection =
  `IBM RUNTIME CONFIG` at F000:AA55 + CGA CRTC `$3DA`). Action: record `AX` from INT 11h and INT 10h
  AX=1A00 per adapter and per 86Box machine type, then rewrite to match. `/M` `/C` stay the escape hatch;
  **never change either test blind.**
* **T19 remaining verifications** — Save As end-to-end (never tested) · `MARKIT B:SAMPLE.MD` from a cold
  prompt (`CurFile` came back empty once; the browser bare-name `X:`-strip fix targets that) · the browser
  path generally (never exercised: guest runs were File→Save on a named document) · Shift+Tab reverse-walk
  · Ctrl-C does not exit: implement a path or fix the comment calling it an escape hatch.

### Parked — ready, no work without an order
* **MARKIT-vs-`EDIT.COM` snappiness** — ready, not blocked: injection is reliable at ~54 cps per character
  (`tools/vmprobes/ty.sh`, *86Box agent loop*); nobody has run `EDIT.COM` here.

### Deferred — needs a fresh decision before any work
* **T22 options menu** (colour schemes, WYSIWYG view, undo/redo, find/replace) until the bug list is clear;
  undo/redo depth needs a per-step RAM/perf measurement first.
* **T20 export progress** — one pass over a document that already fits conventional RAM, no measured slow
  phase: a progress bar is not justified.
* **T16 unmeasured engine ideas** — fixed buffers for the remaining per-char appends, table-driving
  `HtmlBlockType`, collapsing repeated set expressions, dynamic→fixed/linked arrays (~1.7 KB, but it
  changes RAM behaviour, so it is its own decision).
* **Document ceiling** — `MaxDocBytes` is 32,767 bytes on the 16-bit build (`TODO(buffer-pooling)`,
  `dos/markit.pas`); deferred as unlikely to block an alpha/beta and may fall out of feature work. The real
  ceiling is the engine's **per-line arrays**, not the front-end's storage.

### DECLINED or CLOSED — do not re-open
**T17** hand-rolled command line (quoting changes; PSP format needs a primary source) · **T15** `dcne`
(landed) · **T18** closed size-audit items, `-G*` (fails on i8086), UPX (RAM unchanged, unverified for
16-bit MZ) · **T24** · **T5** `bothfull` (invalid on target) · **T6** `-O2 -Os` hardware debt (retired) ·
**T25** (fixed by Batch 7a) · **Batch 6a** block I/O · **Batch 7b** aliases · shrinking the
**2,125-entity** table (CommonMark §2.5 defines the set by reference to HTML5 entities and the suite
exercises 17 of the 2,125 names, so a subset stays 652/652 green while failing conformance; user order:
it stays) · **Batch 6b** flat line storage — **rejected on target: a
63× keystroke regression** (11.0 → 691.7 ms); a mid-document edit is O(document bytes) and undo/redo gets
no cheaper (inverse edit O(line) with `Lines[]`, O(document) flat). `core/linestore.pas` is dormant,
tested, unused, on branch `bionic/linestore-switch` — do not land as-is.

### Housekeeping (T23)
Bind `dosbox-test`'s port 8386 to `127.0.0.1` only · in-repo Dockerfile baseline (the container is an
ad-hoc COW checkpoint) · copy the size-rig scripts out of the container if the size programme continues ·
resolve `tools/vmprobes/hwprobe.pas` (uncommitted: real `LongInt` overflow fix, timing/BDA corrections) and
the untracked `tools/vmprobes/rect` binary, both in the VM phase.

## Fault families: do not re-litigate (all measured, all negative)

**The export-death bug (T1) was a FPC 3.2.x i8086 codegen/RTL regression:** the compiler's automatic
managed-type bookkeeping on heap records. `New` + a grow-in-record `array of string` + `Dispose` is clean
on FPC 3.0.4 and dies on 3.2.2; `GetMem` + `FillChar 0` + hand-finalise is clean on both. The FPC heap
manager was rewritten in 3.2.0, the same window. Fixed by **removing the mechanism** (pooling), never by
dodging one instance of it. **Reporting it upstream is still open**.
**⛔ SURVIVING IS NOT SAFE for this family.** The outcome was decided by build/heap **layout**, not by
data shape: the same logical shape died in one build and completed every pass in another, and the
fields × records-alive-at-once matrix was **non-monotonic in both axes**. Record-reshaping re-rolls the
dice; only the **link map** distinguishes "removed the mechanism" from "re-rolled the layout".
**⛔ DO NOT RE-TEST:** memory supply at any scale · stack overflow (`-Ct` raised no RTE 202 at any size) ·
guard allocators and **any** custom memory manager (`GetMemoryManager` hangs, `SetMemoryManager` kills the
program — a user-installed manager is impossible on this target) · `Copy`/concatenation and string
temporaries · raw `GetMem`/`FreeMem` churn · class-instance managed fields · `try..except` frames ·
pointer arrays · `NewBlock`/`FreeBlock` or any record reshaping as a fix · pre-sized or grown arrays as a
fix · upgrading inside FPC 3.2.x (3.2.0 dies exactly like 3.2.2) · every `-O*` codegen differential ·
`ParamStr`/global-AnsiString · range checking at any scope · file logging inside `ExportHtml` (it does
**not** crash).
**Two facts that keep saving time:** the i8086 long-string header is **4 bytes** (refcount Int16 at
`data-4`, length Int16 at `data-2`), **not the 12 of 32-bit targets**; and **a header word that reads as ASCII is
document text, not corruption** — so test inputs must be **distinct per line** or a bad pointer names
nothing.
**16-bit signed `Integer` against a constant above 32,767** is a recurring family — three found (the
punctuation range table, `WaitTick`'s anti-hang bound, the T5 case-fold literals), all invisible natively
where `Integer` is 32-bit. The i8086 log names every instance for free: **keep `Comparison might be always
false due to range of constant and expression` at ZERO and never suppress a warning** — the log is an
instrument, not noise. Current app build: comparison 0, comment-level 0, total warnings 3, all three the
deliberate `NEW`/`DISPOSE`-for-objects hints (hand-managed `New`/`Dispose` is what keeps managed
bookkeeping off the document path, which is what fixed T1).
**An out-of-memory RAISE CANNOT BE DELIVERED on an exhausted heap.** Raising allocates the exception object
and its message; when the heap is gone that allocation fails too and the process ends without running any
`except`, any `finally`, or any cleanup of ours (proved in-guest with two nested handler nets on the export
path). So never rely on catching OOM — the design must not need cleanup after it (why `ExportHtml` parses
**before** it creates the output file) — and the cure is always a lower peak.
**A cliff at a count near 2ⁿ is an allocation-shape signature, not a data signature:** the T28 bug appeared
between 2,049 and 2,050 *lines* in documents whose byte size was irrelevant — exactly what a geometric ×2
grower asking for one contiguous 24,576-byte block looks like. Suspect the growable arrays before the parser.
**Route B2 (a different compiler) is CLOSED:** FPC 3.0.4 is clean on the fatal construct but the app will
not link on it (`SYSTEM_TEXT` over 64k by 1,182 B, `DGROUP` over by 11,476 B, probes +26 % size). Nothing
newer than 3.2.2 exists for i8086, and the 3.3.1 trunk snapshot is **rejected by the user** as too
unstable — do not re-propose it. See *Toolchain facts* for the download-server record.

### TOOLCHAIN FACTS - FPC versions available for i8086/msdos (measured on the download server)
`ppcross8086 -iV` in the container is **3.2.2 [2021-05-17]**, and Homebrew's native `fpc` is also
**3.2.2**. That is the **newest published i8086 cross-compiler**: `dist/` stops at 3.2.2 and neither
`beta/3.2.4-rc1` nor `beta/3.2.4-rc2` contains a `cross.i8086-msdos` package — **3.2.4 has no i8086
build at all**, so "upgrade the DOS compiler" is not available. Published i8086 cross-packages exist for
**3.0.4**, **3.2.0** and **3.2.2** only.
* **3.0.4 cannot build this app**: the i8086 port predates FPC's internal assembler/linker and needs
  **`nasm`** (Debian `nasm_2.16.01` deb works) plus Watcom **`wlib`**, and no current Open Watcom Linux
  URL resolves — every 3.0.4 build dies with `Error: Util wlib not found`. Its published x86_64
  cross-package is also **corrupt upstream**, failing xz decode at `units/msdos/8086-large`; units are
  host-independent, so `ppcross8086` from the intact archive plus `8086-large` units from the **i386**
  package extracts cleanly.
* **The container has DNS but no outbound HTTPS** (`curl` -> `000`), so `apt` cannot be used; download
  on the Mac and push in with `container exec -i … bash -c "cat > /abs/path"`.

## Verification and harnesses

### Harnesses
Zero-typing runs (`AUTOEXEC.BAT` + boot), the size-ladder inputs and the harness inventory are in
**[docs/harness-dosbox.md](docs/harness-dosbox.md)**.


### Validation bar for ANY change to the engine or the export path
1. native conformance **652/652** with `-Cr -Co -Ci`; 2. the **187-case corpus** byte-identical to the
golden; 3. an **on-target** export byte-identical to the native reference; 4. for capacity work, the
**line-count ladder** (T28) at 2,048 / 2,049 / 2,050 / 30 KB / the 2,125-entity document.
**Surviving is NOT passing** — gates 1 and 2 can both be green while a target-only bug ships. **652/652
proves spec conformance, not identical behaviour**: extend the differential corpus *before* refactoring,
never after. Before believing any target corruption, **re-extract under a fresh filename and re-run** —
stale-cluster readbacks have manufactured whole sessions. A deploy needs the user's explicit word.


## Harnesses — read the doc before the job
- **Container work** (compile, size, link maps, conformance, corpus, guest logic, disk images) →
  **[docs/harness-dosbox.md](docs/harness-dosbox.md)**: runtime, REST API, helpers, snapshots, mtools and
  image geometry, build recipes, probe hygiene, host/agent tooling, harness inventory.
- **VM work** (86Box: performance, real adapters, BIOS keyboard, pre-deploy validation) →
  **[docs/harness-86box.md](docs/harness-86box.md)**: the tested loop, capture rules, measured injection
  rates and key codes, test disks, RAM-with-app method. **The HARD CONSTRAINTS above always apply and
  outrank it.**
- **Default to the container** for logic questions; a real VM for machine questions (timing, adapter
  rendering, BIOS input, real memory map) and for validation immediately before a deploy. **Neither** when
  possible: a native Mac `fpc -Cr -Co -Ci` build is the fastest engine check. VM cost: ~30 s to a prompt,
  ~14 s to launch from floppy, and it holds the user's keyboard for the whole burst.
- **The container cannot inject modifier keys** (`/input/key` is 404; only literal `/input/type` works), so
  Shift+Tab, every `Alt+<letter>`, F10 and Ctrl-C **cannot be verified there at all** — a container test
  that appears to do nothing proves nothing. Anything needing a modifier is a hardware-pass item (Batch 9).
- **Never call something a hang without a control build in the same boot**, and never believe a 0-byte
  guest-written file: DOSBox flushes guest writes only on a graceful exit (**SIGTERM, never SIGKILL
  first**).
- **Never "fix" display attributes to look right in DOSBox** — it does not reproduce adapter rendering, and
  doing that has broken real hardware. Ground truth for display is a real 86Box VM.
- **Never build a floppy image with `mkfs.fat` defaults** — real DOS 3.3 reports "Error in EXE file" while
  every host-side check passes. The blessed geometry and the verification standard are in the dosbox doc.
## Symbolising a DOS crash address (PROVEN — use this instead of guessing)
1. Rebuild the **exact** crashing binary with **`-Xm`** and verify the output size matches byte-for-byte
   (that proves the map belongs to that binary).
2. Parse the map's symbol table (`SEG:OFF name` lines after the section table). Map segments are
   link-time; the loader relocates by **whole paragraphs**, so **the offset inside a segment is
   preserved** and only the segment number shifts by a constant.
3. The trace gives two segments; find the map-segment pair whose difference matches, which fixes the
   delta and identifies both unambiguously.
4. Worked example (`Runtime error 217 at $2820:2AEF`): the only pair with the right delta was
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
overwhelming majority of the data segment is the engine's constant tables — the price of 652/652
(−42 KB available if dropped; declined).

**Rules:**
* **Fresh directory per build.** A reused directory with stale `.ppu`/`.o` makes FPC silently link units
  built with different options. Proof of a real rebuild: the log shows `Compiling …/cmark.pas` and
  ~8,048 lines compiled.
* **Report NET, not gross** — de-classing looked like −4,756 B gross and was **−267 B net** (constructors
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
* **A control that changes two things measures nothing.** Emptying a typed-const initializer also deletes
  its static literal, and a smaller load block raises `MemAvail` by exactly that much — which is what a
  published "+18.6 KB startup copy" actually measured. Change one thing; check the arithmetic against the
  map. A typed-const `string` is already an AnsiString in RODATA (blob = `Length(S) + 9`), so a 4-byte
  symbol pointing at a RODATA blob is **zero copy**, not evidence of a startup copy.
* **Price both columns** — app size *and* DGROUP (`RODATA` is in DGROUP) — and before accepting a trade,
  check the encoding width: page-biased `Word`s took 648 B off the binary **and** 664 B off DGROUP where a
  `LongInt` table had been priced as unavoidable. Let the generator prove the bound and refuse to write if
  it breaks. Don't bit-pack a hot path: the 8086 has **no barrel shifter**, so unpacking is a loop.
* **Gate a helper's removal on the map, not a source grep** (`fpc_ansistr_concat_multi` count in
  `MARKIT.map` = 0): one intermediate that is still multi-operand keeps the call alive.
* **Measure edit latency on a mid-document insert**, not at the end of the document: the refactor that was
  faster at end-of-document was **63× slower** mid-document.
**Sources:** [Size Matters](https://wiki.freepascal.org/Size_Matters) ·
[FPC §$M and string memory](https://www.freepascal.org/daily/doc/prog/progsu104.html) ·
[TSystemCodePage = Word](https://www.freepascal.org/docs-html/rtl/system/tsystemcodepage.html) ·
[FPC `fixes_3_2` rtl/inc](https://gitlab.com/freepascal.org/fpc/source/-/tree/fixes_3_2/rtl/inc) ·
[TDE 5.1v (PD) on the FreeDOS mirror](https://ibiblio.org/pub/micro/pc-stuff/freedos/files/edit/tde/5.1v/)
— PD ⇒ no clean-room restriction, unlike GPL FreeDOS EDIT / Blocek.

## Compile recipes
The DOS build recipe, the native conformance recipe and every flag live in
**[docs/harness-dosbox.md](docs/harness-dosbox.md)** ("Building"). Non-negotiables: **`-WmLarge` LOCKED**,
`-CX -XX` smartlink, stack from `{$M $2000,$0}` in the source (no `-Cs`), **fresh directory per variant**,
**re-stage before every compile**, `sb.sh` takes its optimisation flags as arguments, and the i8086 log
stays warning-clean by the gate under *Fault families*.
## Deploy workflow (PROVEN) — ONLY on the user's explicit word
1. Increment `APP_BUILD` in the app source. 2. Rebuild with the container recipe
(`docs/harness-dosbox.md`).
3. Graceful-shutdown DOSBox so the image flushes: `POST /api/v1/control/shutdown`, wait for exit.
4. `mcopy -ov -i /dos/markit35.DSK /root/tui/markit-large.exe ::/MARKIT.EXE`; verify with `mdir -i`.
5. Restart the stack, mount C: + A:, `boot -l c`, **run the app and confirm About shows the new build**.
6. Sync back: `container exec dosbox-test base64 /dos/markit35.DSK > /tmp/img.b64` then
   `base64 -D -i /tmp/img.b64 -o <workingdir>/markit35.DSK`; verify md5. (**`cat` returns 0 bytes for
   binary content — use `base64`.**)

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
**Counting basis:** full-line `{ }` comment lines only; a trailing comment is part of its code line and
is not counted (the bible's own measure).

## Permissions Log
- 2026-11-25: **User** installed **Apple `container` 1.7.1** (signed `.pkg`, admin password) and
  **FPC 3.2.2 arm64 native** via Homebrew for the native conformance test on the Mac. Permitted.
- Container-internal packages (Xvfb, xz-utils, python3, curl, **mtools**, the **FPC x86_64→i8086-msdos
  cross-compiler** at `/root/fpc-dos/`) live inside the disposable VM — not on the Mac.
- 2026-11-29: **User** granted use of 86Box agent VMs (**the set changes; old names are stale — ask**).
  Only agent-designated VMs are ours; the 86Box app and the user's own VMs are off-limits.
- 2026-11-29: **User** order — **never modify VM configuration**. Absolute, no exceptions.
- 2026-11-30: **User** order — MS-DOS/retro technical reference material is not in this file and must not
  be reconstructed from memory.
- 2026-11-30: **User** approved a **local Git repository** in the working dir (branch `main`, no remote,
  nothing pushed), inside Dropbox.
- 2026-11-30: **User** order — every specific 86Box VM identity, guest disk and drive mapping is deleted
  from this file; **ask which VMs are available** before any VM work. VM configs and disks stay
  read-only/untouched.
- 2026-11-30: **User** order — keep exactly one to-do list (the master one); trim stale archaeology from
  this file to save context, keeping knowledge won.
- 2026-12-01: **User** order — `dosbox-test` is the working container; test writes go to its own C:
  (`322-raw.img`); `markit35.DSK` is never mounted for tests.
- 2026-12-01: **User** order — commit each checked-off item as it lands.
- 2026-12-01: **User** installed four retrocomputing skills (`msdos-programming`, `realmode-pc`,
  `pc-video-adapters`, `fpc-dos`) under `~/.lmstudio/skills/` and directed their use for codebase review.
- 2026-12-02: **User** order — verify suspect skill claims against external sources and delete the bad
  information at source. **Four skills reinstalled via `skill.install`** (`fpc-dos`, `msdos-programming`,
  `msdos-command-line`, `realmode-pc`), staged in the session scratchpad; nothing under `~/.lmstudio/`
  was written with file tools or shell. Every added fact carries a citation; two existing skill claims
  were found wrong and corrected at source (typed-const `string` is zero-copy, not startup-copied;
  `0040:001A` is the keyboard ring HEAD, not the tail). No correction required a source-code change.
- 2026-12-02: **User** order — updated builds may be written to the test floppies (`mktest*.DSK`) in the
  container and synced back. **`markit35.DSK` has never been written by the agent**; no deploy and no
  `APP_BUILD` increment without the explicit word.
