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
- **⛔ DO NOT BUMP `APP_BUILD` to 20 until T1 (the HTML export bug) is FIXED.** User order 2026-11-30.
  Build-number/size bookkeeping is **not** a prerequisite for T1 and must never be raised as a blocker
  for it again. Work against the current working-tree binary (188,454 B); settle the build-19 size
  record *after* the fix.
  **SATISFIED 2026-12-01** - T1 is fixed, the size record is settled, and `APP_BUILD` was bumped to 20
  and deployed **on the user's explicit word** ("commit and deploy as build 20").
- **Trimming `rules.md` is NOT a standing directive.** "Delete stale info" applied to that one pass.
  Do not optimise for net-smaller, do not report size deltas as an achievement, and **do not treat
  documentation work as progress** - only a fixed bug is progress.
- **Test-env snapshots live LOCALLY, never in Dropbox** (a 550 GB sparse container disk must not sync).
- **GPU is the user's #1 concern.** Stop the container when it is not needed; starting it briefly
  for a compile only (`sleep infinity`, no DOSBox/VNC stack) is fine. *Exception: this session the
  container `dosbox-test` must stay running — another agent shares it; keep work namespaced in your
  own directories and do not shut it down between jobs.*
- **⚠ Scope discipline:** when the user approves ONE change, make that one change. No bundled
  "improvements", nothing beyond what was asked. Report anything else you noticed; let the user decide.
- **⏱ Wait protocol (USER-DEFINED).** Never block for minutes on a DOS command, injected keystroke,
  or API call. **Use 10-second waits; if not visibly complete, retry twice more (3 × 10 s) and then
  report state with a screenshot.** Do not escalate to 30/45/60/120 s sleeps. A long `sleep` inside
  a bridge pipe blocks the whole call and looks hung (a `sleep 50` call got cancelled this way).
- **The user is impatient with long operations** — short timeouts, batch your work, concise replies,
  no needless pausing. If an approach fails twice, stop, re-read this file, change strategy.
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
  **Do not re-add any of it from memory.** When a task needs it, look it up and cite it.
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
- **No interrupt hooking in this app.** A past attempt wedged input entirely; a bad hook chain fails
  as "renders fine, ignores all input".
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

## Current state (2026-12-01)

**Two file-I/O bugs FIXED and verified on MS-DOS 3.3** - commit `afbb011` carries the previous
session's two browser fixes, commit `e04c7cf` the I/O fixes. Detail under **File I/O - FIXED
2026-12-01** below. **T1 (the HTML export bug) is FIXED** - the document-buffer pooling project
(B1 = T14, stages 3a/3b/3c) closed it; see **BUG T1** below. The 3.3.1 trunk snapshot was declined by
the user as too unstable to ship on, so it is not to be re-proposed.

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

**BATCH A (measure-only) DONE 2026-12-01 - and one of its headline findings was WRONG.** No code
changed; no image write; no deploy; guest stack shut down afterwards. What survived:

| measurement | result |
|---|---|
| `ENT_DATA` itself in DGROUP | **4 B** - a far pointer |
| entity blob literal in DGROUP (`_$CMARK$_Ld1$strlab`) | **18,604 B** = 8-byte AnsiString header + 18,595 chars + NUL |
| heap consumed at start-up by a copy of the entity blob | **ZERO - there is no copy** (see the retraction below and **T24**) |
| MemAvail at app start, bare DOS 3.3 / 640 KB (instrumented build) | **409,116 B** |
| MemAvail at app start with the stack halved to 8 KB | **417,356 B -> +8,240 B**, of which 8,192 is the stack |
| MemAvail after loading + parsing `SAMPLE.MD` (5,408 B, 130 lines) | **401,432 B** -> the document costs **7,684 B** (1.42x its file size) |
| MemAvail after a full HTML export | **391,424 B** with `MaxAvail` **351,028 B** -> ~40 KB fragmented during export |
| peak stack used (load + full export of `SAMPLE.MD`) | **1,404 B** of the 16,384 B then allocated |
| BSS total, and the three big buffers | **15,218 B**, of which `Shadow` 4,000 + `RealBuf` 4,000 + `ReadBuf` 4,096 = **12,096 B** |
| export produced by the harness | `C:\REF.HTM` **5,993 B**, no `<style>`, md5 `d14d5a27773a02e639e2567cc5b01188` - now committed as `sample-export.htm` |

**⛔ RETRACTED: "the entity table is paid for twice, 18,608 B of heap". It is not, and there is no
start-up copy.** The A/B that "proved" it was **confounded**: its control emptied the initializer, which
removed the 18,604-byte static literal from the image *as well as* the hypothesised copy, so the
measured +18,608 was simply the image getting smaller. A control has to change **only** the mechanism
under test. The correct control - keep the bytes, change only the storage - was built and measured in
Batch C: `ENT_DATA` as a `PChar` moved free memory at start-up by **+48 B**, not 18.6 KB. And the
arithmetic closes without any measurement at all: `Length(ENT_DATA)` is 18,595, and 8 + 18,595 + 1 =
**18,604, exactly the size of the RODATA blob** - i.e. the blob *is* a complete pre-built AnsiString
sitting in DGROUP and the 4-byte symbol merely points at it. Nothing to copy. See gotchas **93** and
**94**; **T24** is closed as refuted.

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

**BUILD 20 WAS DEPLOYED** (2026-12-01, on the user's explicit word). `APP_BUILD` 19 -> 20; the floppy
carries `MARKIT.EXE` 185,304 B (md5 `034cb2c506b0185ca72d9fe1c1ef49b5`); image md5
`3bd1fa46ad167e100ad4a7dcf7f385dd`. The rebuild from the committed source is **byte-identical** to the
binary on the floppy. **The two-VM full-feature checklist has NOT been run** - the deploy is
mechanically complete and only *partially* verified. See *Deploy workflow* and **T21**.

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

**Session 2026-12-01/02 total: 163,978 → 158,596 B = −5,382 B app; DGROUP 42,508 → 38,422 = −4,086 B.** 
The `+208` on the last row is the price of the `−4,096` DGROUP above it (GetMem/FreeMem/finally code) - 
it is a RAM purchase, not a size regression, which is why it is its own row and its own commit. The 
`+10` DGROUP on the appends row is alignment noise from the linker, recorded because it is real.

**Two gates, both green at every step of this session:** native conformance **652/652 with `-Cr -Co -Ci`**, 
and a **187-case differential corpus** (`tests/corpus_test.pas`, golden 
`tests/corpus_golden.txt` 17,606 B md5 `5880fa57ce42a715a01a9aa462a1537c`) that renders every case through the 
engine and compares the whole output byte-for-byte. 652/652 alone **cannot see behaviour drift in 
branches the spec never exercises** - it is exactly what the two link-reference parsers had drifted in, 
and the corpus is what priced and then gated that merge. **Committed 2026-12-02 as `tests/corpus_test.pas` and `tests/corpus_golden.txt`.** To run it: 
`fpc -Cr -Co -Ci -Fu$PWD/core -FE$D tests/corpus_test.pas && $D/corpus_test sample.md`, then `cmp` the
output against the golden. `sample.md` is argument 1 - case 156 renders it, so the golden is only
reproducible with it. The golden recorded here is the **post-paren-fix** behaviour: 3 cases intentionally
moved when the reference-definition parsers were unified (gotcha 101 records why 652/652 could not see
that drift).

**That last row moves no column in this table, which is the point:** the ledger tracks the binary and
DGROUP, and halving the stack changes neither - it returns **8,192 bytes of conventional RAM to the
document**, measured as MemAvail 409,116 → 417,356 B. Working-tree build (not deployed): binary md5
`f35ea137e5ae4dc36eb2f8a2b44869d8`, STACK segment `0x2000`. **Any RAM change must be recorded as a
MemAvail number, not as a row in this table** - the table cannot see it.

**Size-pass session total: 189,562 → 163,978 B = −25,584 B app; DGROUP 59,382 → 42,508 = −16,874 B
RAM.** Native conformance **652/652 with `-Cr -Co -Ci`** at every step. **The whole size pass shipped as
build 21**, deployed on the user's word 2026-12-01 - versus build 20 it is **−21,326 B app / −15,576 B
DGROUP**. **Headroom in this table is
always `65,536 − DGROUP`** (the DGROUP 64 KB ceiling) - the same definition every row uses, so the
headroom column, not the hand-off note, is the current number: **23,028 B**.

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

**Re-measured by the next agent (2026-12-01), same recipe:** the `reftab` row reproduces exactly
(`bash /root/sb.sh reftab -O2 -Os` → `size=188092 dgroup=59160`), with staged sources md5-matched to
the working tree (`cmark.pas` `e85f2aa1dee4cb2b04813180ee6a2f5b`). ⚠ `sb.sh` takes the optimisation
flags as **arguments** — `bash /root/sb.sh <dir>` with no flags builds **unoptimised** (197,074 B) and
is not comparable to the table. Always pass `-O2 -Os`.

**Stage 2 detail:** `TInline` is now fully unmanaged too, so `New`/`Dispose` of the engine's most
numerous record emits no bookkeeping. Delimiter-run text is built straight into the pool
(`PoolAddChar`) instead of `for k := 1 to num do s := s + ch` - the hottest string loop in the parser -
and shortening a delimiter run is now `Dec(slice.len)` instead of two `Copy` calls. The `url`-as-
delimiter-flag trick (`'1'`/`'0'`/two chars, and `Length(url)=2` as the delimiter test) is preserved
behaviour-for-behaviour. 652/652 native with `-Cr -Co -Ci`; guest smoke test still loads `sample.md`
(`Loaded 5408B 130L`). Note the TUI's plain view does **not** run the engine, so the guest pass proves
the app, not the renderer - the engine's gate is 652/652 plus the probes.

**What is still pinned, measured from the stage-2 link map** (`/root/sb/V3.txt`), i.e. the prize for
stage 3 and the size items:
`fpc_dynarray_setlength` **1,219** + `FPC_DYNARRAY_CLEAR` **257** - held alive only by the four
remaining dynamic arrays (`TParser.FLines/FRefs/FRefLabels`, `TInlineParser.FDelims` + its two
ref copies) ⇒ **stage 3 is worth ~1.5 KB and is the last piece of the pooling work**.
`fpc_ansistr_concat_multi` **1,167** is linked - exactly to-do **T9**'s quoted figure, so T9 is live.
Unicode-string machinery is also still linked (`fpc_unicodestr_concat` 524, `_setlength` 433,
`INITUNICODESTRINGMANAGER` 176 = 1,133 B) - recorded as an observation only; T18 already closed that
route, do not re-open it without new evidence.

Ablation split of the +1,200 B: **608 B is the checking code, 592 B is `FileFailMsg`** naming the reason (dropping it buys 592 B back, at the cost of bare "Save failed"). Same two builds without `-O2 -Os`: 196,948 -> 198,268 B, so `-O2 -Os` is worth **-8,494 B** on the current tree.

**Pooling project (T14 = the export fix) - progress.** Stage 1 landed: a **document byte pool** in
`core/cmark.pas` (bump allocator over 4 KB chunks, freed wholesale by `TParser.FreeTree`) plus
`TSlice = record p: PChar; len: Integer end`, and `TBlock.content: array of string` is now
`content: PSlice; contentCount, contentCap: Integer` with `info: TSlice`. **`TBlock` now has no
managed field at all**, so `New`/`Dispose` of it generates no refcounting. 652/652 native on the first
run with `-Cr -Co -Ci`. Cost **+1,098 B**, of which the pool/slice code itself is 992 B - and note
`FPC_DYNARRAY_SETLENGTH` merely swapped for `FPC_DYNARR_SETLENGTH` (a wash) because the parser's own
dynamic arrays still use `SetLength`. **No size win is expected until the LAST managed field is gone**,
when the long-string machinery can finally unlink. **This is NOT a fix yet** - the fatal construct still
exists in `TInline` (3 strings) and in the two parser classes' `array of string` fields. Remaining
stages: **2) `TInline.data/url/title`**, 3) `TParser.FLines/FRefs/FRefLabels` + `TInlineParser`'s two
arrays (this is what finally deletes the dynarr helper and the per-line string headers). All ~70 use
sites are inside `core/cmark.pas`; the app and `cmarkutil` touch none of them. Slice arrays are indexed
by byte offset (`SliceAt`/`SlicePut`) on purpose - a declared `array[0..N]` would cap lines-per-block
and would raise under the native `-Cr` conformance build.

**Build-19 size discrepancy RESOLVED (measured - no longer awaiting a decision).** The two figures
never conflicted: **188,308 B / DGROUP 59,980 is committed HEAD**, **188,454 B / 59,982 is HEAD plus
the two browser fixes**, both built in fresh directories with the same recipe. The gap is the browser
fixes (+146 B). `mktest.DSK` carries the 188,454 B binary, so its recorded md5 belongs to that source,
not to HEAD.

**Containers: `dosbox-p2` is DELETED** (user order 2026-12-01, the other agent finished). Everything
of value was salvaged into `dosbox-test` - see the *Second container* section, which now records where
everything lives.

## BUG T1: 16-bit export death - **FIXED 2026-12-01** (all four gates met; hardware pass outstanding)

**STATUS 2026-12-01: FIXED**, by the document-buffer pooling project (B1 = T14), completed as stages
3a/3b/3c. **All four validation gates are met for the first time in this bug's history**, including the
real app's `ExportHtml`. **NOT yet run on the user's physical machines** - see "What is NOT yet proven".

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
**What is NOT yet proven:** (1) the user's **physical** DOS 3.3 machine and the **64 MB DOS 6.22**
machine - the 6.22 hang was one of the two reported symptoms and has only ever been reproduced in the
container; (2) the full deploy checklist in two agent VMs. Both need the user to name the VMs. **No
deploy has happened: `APP_BUILD` is still 19 and `markit35.DSK` was verified byte-identical
(`5fffa3d7b57e41b610131067f0ff3def`) before and after this session.**
**Superseded shortly after it was written: build 20 HAS been deployed**, on the user's explicit word
(see the *build 20 deploy record* under **Deploy workflow**). `APP_BUILD` is 20 and `markit35.DSK` md5
is now `3bd1fa46ad167e100ad4a7dcf7f385dd`; the pre-deploy image is backed up at
`~/markit-dos33-snapshot/markit35.DSK.pre-build20` (md5 `5fffa3d7b57e41b610131067f0ff3def`). **Both
outstanding items above remain outstanding** - the floppy now ships a binary never run on real hardware.

### Superseded diagnosis (kept for the record - do not re-derive any of it)
**STATUS 2026-12-01: NOT FIXED.** The diagnosis has gone as far as black-box probing can take it.
Root cause is narrowed to a **fault family in the FPC i8086 compiler's automatic managed-type
bookkeeping** (`string` / `array of` fields inside heap records), which is **engine-free
reproducible and layout-dependent**. **No shape-level fix exists.** **Route B2 (use an older compiler) is CLOSED**: FPC 3.0.4 was made to build and
is **clean on the fatal construct**, but the app **does not fit** on its much less compact i8086
RTL (segment/group overruns; probes +26% size). What remains is **B1** = get automatic managed
bookkeeping off the document path - which **is to-do T14** - plus two cheap side options: try the
**3.3.1 trunk snapshot** (native-DOS compiler, test on the 30-line repro first) and **report the
defect upstream** (the V1/V3/V7 table is ready-made for it).
**DECISION 2026-12-01: B1 (= T14) IN PROGRESS.** The trunk-snapshot route was **declined by the user**
("unstable - don't ship on a snapshot"); do not re-propose it. Reporting upstream is still open.

### MEASURED 2026-12-01 (pooling stage 3a) - THE LINK-REFERENCE-DEFINITION CLASS IS FIXED; THE DEATH MOVED
Commit `HEAD` ("link-reference table de-managed"). The ref table was the last managed structure on the
document path that grew **only** when a document contained a link reference definition - and documents
containing one were exactly the documents that died. `TLinkRef.url/.title` are now `TSlice`, and
`TParser.FRefs`/`FRefLabels` are raw `GetMem` growable arrays (`RefArrAppend`/`RefArrFree`); the inline
parser **borrows** the table instead of deep-copying two long strings per reference per line.
* **Measured on MS-DOS 3.3 (probe `PEXP5`, engine = this tree):** the previously-fatal **62 B** unused-ref
  input and **105 B** full-ref input now render **byte-exact** and reach `END`. **`sample.md` (5,408 B) -
  the real gate - rendered `html=5883 chk=435881`, file 5,883 B, byte-exact vs the native reference.**
  First time the real document has ever rendered correctly in the probe.
* **But the batch then wedged:** the next input (`D02`, 65 B) died in **phase 2** (the buffered-file
  render) and everything after it logged nothing. **The death has moved, not gone. T1 stays OPEN.**
* Size **188,092 / DGROUP 59,160** (−1,470 B), 652/652 native with `-Cr -Co -Ci`.
* **Next: pooling stage 3b** - `TParser.FLines: array of string` and `TInlineParser.FDelims` are the
  **last two dynamic arrays in the engine**. Removing them is what finally unlinks
  `fpc_dynarray_setlength` (1,219 B) + `FPC_DYNARRAY_CLEAR` (257 B) ≈ **1.5 KB**, and it removes the last
  managed field (`FLines` is an `array of string`) from the document path. Do that before any further
  black-box probing.

### MEASURED 2026-12-01 (LATEST) - **THE SIZE CLIFF IS GONE; WHAT REMAINS IS A CONTENT TRIGGER INSIDE `Parse`**
Probe `pexp2`/`pexp3` (scratchpad `f4/probe/`, staged as `PEXP3.EXE` on guest C:,
zero keystrokes, one fresh file per step), built against the **stage-2** engine,
`-Tmsdos -WmLarge -CX -XX -O2 -Os`. Native reference on `sample.md`:
`mem html=5883 chk=435881`, `file bytes=5883`, `END`.
* **Every uniform input from 60 B to 5,760 B is now BYTE-EXACT on the target** -
  `html = 60 × k + 7` at k = 1,2,4,6,8,10,12,16,20,24,32,40,48,51,54,58,62,66,
  68,70,72,76,82,88,92,96 - and every one reaches `END` through **both** sinks
  (memory counter, and the app's 512-byte buffered `BlockWrite`). **The historic
  death point (k=16 / 960 B, and everything up to 3,060 B) is clean and correct.**
  Pooling stages 1+2 therefore did real work; they are just not the whole fix.
* **`sample.md` (5,408 B) still faults - and it is NOT size.** A 5,760-byte
  uniform document renders byte-exact while `sample.md` at 5,407 B of body does
  not. **The "over ~3 KB" framing that drove this bug for four sessions is
  obsolete: the trigger is CONTENT, and every probe ever run used uniform
  inputs, so "size" was only ever a proxy that happened to correlate.**
* **Where it dies:** the probe logs `a` (read), `b` (lines), `c` (body) and
  **`dx` - the bare `except` CATCHES - with `d` ("parsed") ABSENT.** So the
  fault is **inside `TParser.Parse`, before it returns**, and it is a
  **catchable exception**, not a silent machine death. First time this bug has
  produced any observable signal at all.
* **The recovery path wedges the machine.** After the handler logs, the probe
  falls through to `finally p.Destroy` (exactly what `ExportHtml` does) and the
  guest **hangs - BIOS tick `0040:006C` frozen at 18/123 across 3 s**. `pexp2`,
  which called `Halt` from inside the `except` and so never ran the teardown,
  exited cleanly instead. **That asymmetry is the user's two symptoms in one
  place**: hang on DOS 6.22, and on DOS 3.3 a dead editor plus the 0-byte file
  `Rewrite` had already created, which a hard death cannot go back and `Erase`.
* **Therefore the four gates are NOT met** (gates 1 and 2 pass at every uniform
  size; gate 4 fails). Do not call T1 fixed.
* **NEXT STEP, and it is now a content bisection, not a layout hunt:** ladder
  `sample.md` by prefix (first 8/16/24/... lines, and its individual sections)
  in ONE boot to name the construct that makes `Parse` raise. A content bug is
  fixable in engine source; the "layout lottery" conclusion was an artefact of
  only ever feeding probes uniform input. `E.ClassName` in the app's
  `on E: TObject` handler is still untested against this exception (the `cls`
  run never started, wedged behind the `bare` one) and remains a live suspect
  for why the *app* dies instead of reporting `Export failed: <class>`.

**WHERE TO PICK UP - read in this order, then act:**
1. **[Bisect results](#t1-bisect-results-2026-12-01-engine-free-repro-the-fault-is-a-layout-lottery)** - the current state of the diagnosis, and the two routes.
2. **[B1 vs the master to-do](#t1-and-the-master-to-do--overlap-and-re-sequencing)** - overlap and the recommended re-sequencing.
3. **Eliminated / exonerated** and **Source ablations** - what must NOT be re-tested. Most of this
   bug's history is re-deriving something already excluded; that list is the cheapest thing here.
4. **Harness** (zero-typing `AUTOEXEC.BAT` loop, 10 s polls, one fresh file per step) - how to run
   anything. Probes live in `q1/probe/`; always build from the clean engine in `/root/t1`.
5. Then do the route the user chose. **Do not start a new probe before reading 3.**

**THE ONE RULE THAT MATTERS MOST: for this fault family, SURVIVING IS NOT SAFE.** Layout decides
the outcome, so a build that passes proves nothing about the construct it tested. Four separate
times a measured-safe shape died in a different build. Say so before calling anything promising.

**Symptom (all one bug):** exporting a document whose paragraph text exceeds ~3 KB dies **silently** -
no `Runtime error`, nothing on stdout (verified: the redirected file is 0 bytes), and COMMAND.COM
continues the batch. Historically misread as a "freeze", as `Runtime error 217`, as "killed the
machine", and as a "279-byte empty export".

**USER TEST 2026-11-30 - more RAM is NOT a fix.** Build 19 was run on a **DOS 6.22 system with 64 MB of
RAM** specifically to test whether the failure was memory starvation. **It hung on the export.** This
kills heap exhaustion on real hardware, not just in DOSBox (where `MaxAvail` already showed ~350 KB
free at the failure point). Note the failure mode on the big-RAM machine is a **hang**, matching the
"dies silently, no `Runtime error`" description - the old "217 on 6.22" attribution remains a misread.
### MEASURED 2026-11-30 — probe series, COMPRESSED (method detail superseded; conclusions stand)
- **What actually goes wrong:** with a document over ~3 KB, one line's string block is handed to
  somebody else while the tree still points at it, so the renderer faithfully emits ~27 KB of
  document text read through the wrong pointer. The famous "bogus length 26977" is ASCII `"ai"`
  from the source line read as a length word - **a header read through a stolen block, not a
  smash**. The i8086 long-string header is **4 bytes** (refcount Int16 @`data-4`, length Int16
  @`data-2`), not the 12 of 32-bit targets: gotcha 32. Earlier theories built on a 12-byte header
  ("bad pointer = good + 72 = exactly one block") were computed at the wrong offsets and are void.
- **Facts that still stand:** the content *count* is always correct; the victim's block is
  byte-perfect at the instant `DoSplit` stores it and is re-written by the time `Parse` reads it
  (so `Copy`, `DoSplit`'s arithmetic and `AddLine` are innocent - the bad value is downstream);
  death is **silent** - no `Runtime error`, stdout redirect 0 bytes, `COMMAND.COM` continues the
  batch; `MaxAvail` ~350 KB free at the failure point, and the user's **DOS 6.22 / 64 MB machine
  hangs identically** → memory supply is not the cause.
- **`EOutOfMemory` was only ever a downstream symptom.** Pre-sizing the join (one `SetLength` +
  `Move` per line instead of `txt := txt + content[i]`) turned the crash into a deterministic
  wrong answer: `k=16 html=28215 want=967`, and 28215-967 = the garbage run. That restructure is a
  genuine O(n²)→O(n) size win, **not landed** - it is in T19 and it is *not* a T1 fix.
- **A user-installed memory manager is impossible on this target - the GUARD plan and any "ship
  our own allocator" idea are dead, permanently.** Three builds, one boot, one fresh file per
  step: the control with no guard code reached steps 1-8 (`memavail=492416`); both builds that
  installed a manager died at the first allocation afterwards, and `GetMemoryManager(mm)` itself
  hangs (measured twice, two positions). `heap.inc`: `GetMemoryManager` is `MemMgr :=
  MemoryManager`, and `MemoryManager` sits in a **`const` section** of the system unit - not a
  round-trippable global here, and the `Sys*` entry points are not the allocator this target uses.
  **Any instrument must live in engine source (pure reads) or outside the guest.**

### MEASURED 2026-12-01 — **IT IS A 3.2.0-ERA COMPILER REGRESSION (3.0.4 IS CLEAN)**
Unblocked FPC 3.0.4: the missing util was Watcom **`wlib`/`wlink`**, obtained from **Open
Watcom V2** GitHub releases — asset **`ow-snapshot.tar.xz`** on tag **`Current-build`**
(`.../open-watcom/open-watcom-v2/releases/download/Current-build/ow-snapshot.tar.xz`;
`owsnapshot.tar.xz` 404s). Extract only `./binl64/{wlib,wlink,wasm,wdis}`, put on `PATH`, set
`WATCOM=<root>`. No installer needed (confirmed by the OW maintainer). 3.0.4 then builds
normally with the usual recipe.
**Strict A/B — one source (`q1/probe/rbis.pas`), one boot, same flags**
(`-Tmsdos -WmLarge -CX -XX -O2 -Os`), logs `a*`=3.0.4 / `b*`=3.2.2:
| variant | FPC 3.0.4 | FPC 3.2.2 |
|---|---|---|
| V1 `New`+Integer+`Dispose` | 400/400 clean | 400/400 clean |
| **V3 `New`+grow in-record `array of string`+`Dispose`** | **400/400 clean** | **DIES in phase 2** |
| V7 `GetMem`+`FillChar 0`+hand-finalise+`FreeMem` | 400/400 clean | 400/400 clean |
⇒ **The fatal construct does not exist in 3.0.4 and does exist in 3.2.2** — a regression
introduced in the 3.2.x era (which is also when `heap.inc`'s fixed/var memchunk manager was
rewritten). Matches Mantis #38337 ("3.0.4 is all good") and the 3.2.0-vs-3.2.2 A/B already on
record. **T1 is a compiler/RTL regression on the i8086 target, not engine code.**
**BUT 3.0.4 IS NOT A SHIPPABLE OPTION — the app does not fit.** The clean engine + driver
**links fail** on 3.0.4: `E2021 size of segment SYSTEM_TEXT exceeds 64k by 1,182 B`,
`E2020 group AUTO exceeds 64k by 1,168 B`, `E2020 group dgroup exceeds 64k by 11,476 B`.
Its i8086 RTL is much less compact (the probe binaries are 121,360 B vs 96,238 B on 3.2.2,
+26%). Small probes link fine; anything pulling in the RTL we use does not. Do not re-propose
"downgrade to 3.0.4" as a fix without solving both ceilings first.
**Live options now:** (a) trunk snapshot **3.3.1** — an i8086 MS-DOS compiler *is* published
(`downloads.freepascal.org/fpc/snapshot/trunk/i8086-msdos/`, `fpc-3.3.1-WmLarge.msdos.zip`,
2026-08-23) but it is **native DOS only** (compile inside the guest); user is reluctant to ship
on a snapshot, and no Linux→i8086 **cross** snapshot was confirmed. Test it on the 30-line repro
before believing anything. (b) **report upstream** — the V1/V3/V7 table above is exactly what an
FPC bug report needs. (c) keep working around it in the engine (one trigger site found, one
workaround already measured negative).
**No release has an i8086 compiler newer than 3.2.2**: `downloads.freepascal.org/fpc/dist/`
holds only 2.2.2, 2.2.4, 3.0.4, 3.2.0, 3.2.2, and the official i8086/MS-DOS page lists only
3.2.2 cross-packages. **3.2.4 does not exist as a downloadable release for this target.**

### MEASURED 2026-11-30 — compiler-version A/B (result only)
Same driver, same clean engine, same inputs, different `ppcross8086`: **FPC 3.2.0 dies exactly
like 3.2.2** (died during k=10 vs k=6 - different size, same fault). **Not a 3.2.1/3.2.2
regression; no escape inside 3.2.x.** **3.0.4 has since been made to build and IS clean - but is not shippable**, see the section above. Worth
keeping straight: the FPC heap manager was **rewritten in 3.2.0**, so "3.0.4 is clean" for Mantis
#38337 is equally explained by the old heap manager as by that codegen ticket. And the engine patch
#38337 directly suggests - `NewBlock`→`GetMem`+`FillChar 0`, `FreeBlock`→hand-finalise+`FreeMem` -
measured **652/652 native** (patched unconditionally, so native really exercised it) but **died at
k=6 on target while the same-boot control reached k=8**. **Do not re-try it.**

### T1 BISECT RESULTS 2026-12-01 — ENGINE-FREE REPRO; THE FAULT IS A LAYOUT LOTTERY
Probes in `q1/probe/` (`heapcan.pas`, `heapcan2.pas`, `rbis.pas`, `mbis.pas`, `w2bis.pas`,
`w3bis.pas`), all `-Tmsdos -WmLarge -CX -XX -O2 -Os`, all run with zero keystrokes.
**The instrument that finally worked is an app-side heap canary:** blocks filled with a per-block
byte pattern and re-verified by pure reads, plus a far-pointer overlap test on every `GetMem`. It
needs **no memory manager**, so it sidesteps the `SetMemoryManager` dead end entirely - which is
why six source ablations and two guard allocators failed where this succeeded.

**MEASURED CLEAN - do not re-test:** raw `GetMem`/`FreeMem` churn (2,000 ops, 150 retained) at both
60 B and 600 B; the engine's own string pattern (3,153-byte string + growing `array of string`
filled by `Copy` + walk/concat); 1,000 string alloc/free churns with 40 live strings held; **a
class instance holding `array of string`, grown / read back / freed 400× with byte-exact content**
(the `TParser.FLines` shape - the E-series victim, now proven innocent); `try..except` frames;
pointer arrays grown to 400; `Copy`/concatenation.

**MEASURED FATAL - engine-free repros of T1's silent death:** `New`/`Dispose` of a heap record that
has managed fields, **in combination with** several such records alive at once. Minimal fatal
shape: `record a,b,c: string; next: P end`, 20 alive, **no concatenation anywhere**.

**THE DECISIVE NEGATIVE RESULT - there is no shape-level fix.** Fields × records-alive-at-once:

| shape | result | | shape | result |
|---|---|---|---|---|
| 3 fields × 1 live | complete | | 2 fields × 20 live | complete |
| 3 fields × 2 live | complete | | 2 fields × 50 live | **DIES** |
| 3 fields × **5** live | **DIES** | | 3 fields × 20 live | **DIES** |
| 3 fields × **10** live | complete | | | |

Non-monotonic in **both** axes - and the *same logical shape* died in one build and completed all
passes in another (`w2bis` X6 died; `w3bis` Y6, which does strictly more work, completed). So the
outcome is decided by **build/heap layout, not by the data shape**. Consequences:
* **Record-reshaping is not a fix route** - it re-rolls the dice. This is why the
  `NewBlock`/`FreeBlock` patch failed, and why "give `TInline` one managed field" must **not** be
  tried as a fix.
* **Further black-box bisecting cannot pin the mechanism:** the independent variable is memory
  layout, which any code edit changes. Two routes remain, and they are **decisions, not
  experiments**:
  * **B1 - remove automatic managed bookkeeping from the document path.** Plain fixed records plus
    a string arena: raw allocation, engine owns the bytes, no compiler-inserted refcounting
    anywhere on the hot path. The only route that removes the mechanism instead of dodging one
    instance of it. **This is the same project as to-do T14** and absorbs parts of T16 and T12 -
    see [B1 vs the master to-do](#t1-and-the-master-to-do--overlap-and-re-sequencing). It is also
    the largest size and RAM win available and it travels better to the Win9x port.
  * **B2 - an older/newer compiler: CLOSED for shipping.** FPC **3.0.4 is clean** on the fatal
    construct (see the 3.2.0-era regression section) but the **app will not link on it** - its
    i8086 RTL blows the code-segment and DGROUP ceilings, so it is unusable for anything that
    pulls in the RTL we use. Nothing newer than 3.2.2 is published for this target; the only
    untested artefact is the **3.3.1 trunk snapshot**, which is native-DOS-only and a snapshot the
    user is reluctant to ship on - worth 20 minutes on the small repro, nothing more.
    **Reporting the defect upstream is worthwhile regardless** - the V1/V3/V7 A/B table is exactly
    what FPC needs to accept it.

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

### File I/O - FIXED 2026-12-01 (measured)
**Both bugs below are fixed and verified on MS-DOS 3.3** (commit `e04c7cf`). The fix: `BlockWrite`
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
`dos/markit.pas` names it (32767 under `{$ifdef CPU16}`, `MaxInt` elsewhere). **Lifting the ceiling is
the pooling project (T14/B1), not this fix.**
**Found, deliberately NOT fixed (user's call, logged in T19):** `Assign(f,'')` still binds CON in these
same functions (gotcha 18) · the quit path calls `SaveFile` and **ignores the result** · `Save` has no
free-space pre-flight while export has one.

### ORIGINAL FINDINGS (L-WRITE audit — file I/O, independent of T1)
* **`WriteFileAll` (`dos/markit.pas`) silently reports success on a truncated write.** It calls
  `BlockWrite(f, data[i], n)` **without the `recordsWritten` out-parameter**, so a **partial** write —
  which MS-DOS `INT 21h/AH=40h` reports as **CF clear with `AX < CX`**, not an error (external lead
  10) — is accepted and the function returns `True`. The export path already checks this correctly
  (`OutFlush` compares `n <> OutLen`); the **Save path does not**. Fix: pass the out-parameter and
  compare, like `OutFlush`.
* **`WriteFileAll` writes an EMPTY file, reporting success, for any document over 32,767 bytes on
  the 16-bit build.** `i, n: Integer` — `i` goes negative past 32,767 while `Length(data)` (also a
  signed 16-bit `Integer` on target) reads negative, so the `while i <= Length(data)` loop never
  runs. `ReadFileAll` has the same cliff: `SetLength(data, Length(data) + n)` cannot represent a
  file over 32,767 B at all. Both need `LongInt` counters, and the 64 KB `string` ceiling needs an
  explicit "document too large" guard rather than silent truncation.
* The export path itself is **clean** — `OutFlush` checks `n <> OutLen` and `IoResult` together.

### HARNESS WIN - zero-typing runs (use this from now on)
`Enter` keystrokes are dropped intermittently even with the delivery-checked sender (gotchas 9/10/25),
which silently loses whole runs. **Put the probe in the C: drive's `AUTOEXEC.BAT` and boot** - zero
keystrokes, and `ECHO ... DONE` on screen confirms completion. **The full run loop is in
[Second container `dosbox-p2`](#second-container-dosbox-p2-isolated-workspace---use-when-a-parallel-agent-holds-dosbox-test).**
Restore `AUTOEXEC.BAT` to a single `\r` afterwards or every later boot re-runs the probe.

### Two surviving facts from the (void) "free-list corruption" pass
The old "wild write into a live heap block / elements 7 and 8 alias via +72" theory is dead - see the
12-byte-header correction under *MEASURED*. But two measurements from that pass still stand:
- A passive recorder (`/root/probe13`, which only *read* header words) showed the element is **already
  bad inside `AddLine`, immediately after the store** - the damage is not introduced downstream, which
  is why every downstream ablation failed.
- **Nothing in `cmark.pas` writes raw bytes on this path** (only the unreachable entity decoder does),
  and the RTL replica is clean - so any raw-byte writer is RTL/heap, not engine source.

### Minimal repro + pass/fail baseline (use this)
Container `dosbox-test` (was `dosbox-p2`, now deleted - the assets moved here). **Stage everything on C:** - the `/dos/tl*.DSK` floppies read back `General
Failure error reading drive B` in-guest (gotcha 26), and the old `/root/probe10` recipe read
`b:\r10.log` and silently lost a whole run that way. Build from **clean** engine sources (`/root/t1`)
with the documented `ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os` recipe, in a **fresh** directory.
- **Inputs:** `/root/sizes/inputs/t01..t51.md` - k distinct 59-char lines, each suffixed `..agaNN`,
  each file **`60 x k` bytes** - t51 is 3,060 B, so this is 60 *times the line count*, NOT 60
  kilobytes (the old "60k" notation read as 61,440 and misled a session) - and **expected HTML is
  exactly `60 x k + 7`**. Distinct lines are what made
  the bad pointer *nameable*; 51 identical lines die identically and tell you nothing.
- **Pass/fail:** `END` = clean; `**WRONG** html=N want=M` = the corruption, and **N is a measurable
  number to bisect against**. `26977` at `data-2` = the corruption signature.
- **Run it with zero keystrokes** via the C: `AUTOEXEC.BAT` method (see *HARNESS WIN* above).
- **Probes:** `/root/pb_catch2`, `pb_catch3` (tree dump), `pb_fix1` (**carries the `JoinContent`-patched
  `cmark.pas`**), `pb_c4/c5/c6`. Sources mirrored in scratchpad `q1/probe/`. All instrumentation is
  container scratch; **the repo engine has never been touched by it.**

### Source ablations tried - all six are DEAD, do not retry any of them
Each was a rebuilt probe; every one died at the identical point (after `read len=3060`, before
`parsed`), so none changed the outcome:
| variant | what it changed | hypothesis it killed |
|---|---|---|
| `privcopy` (`/root/probe12`) | `AddLine` stores a private copy (`SetLength`+`Move`) | borrowed reference / refcount sharing |
| `nilslot` | `FillChar` the grown slot to 0 before the managed `:=` | uninitialised-slot finalise |
| `hoist` | `TrimLeft` result into a named local, not a compiler temp | temporary lifetime |
| `staticpath` | `path: array[0..63] of PBlock`, no per-line `SetLength` | `path` churn |
| `rebuild` | `AddLine` builds a fresh local array and assigns it | dynamic-array **grow** path |
| `JoinContent` (`/root/pb_fix1`) | pre-sized join in `ParseInlinesInTree` | the concatenation that was throwing |
`rebuild` was the surprise - it removes `SetLength(content,n+1)` growth **entirely** and still dies
identically. **Conclusion: source-level fixes are not the route; the writer is not in engine source.**
**Keep as a side-benefit:** `staticpath` is ~150 B smaller and `JoinContent` is a real O(n²)→O(n) win -
both are worth landing on their own merits (each needs its own approval; neither is in the repo).

### Eliminated / exonerated - do NOT re-derive any of these
Everything below has been measured and disproved. Re-testing it is pure waste.
- **`Copy`, `DoSplit`'s arithmetic, and `AddLine` are EXONERATED as the source of the bad value**
  (E-series, 2026-11-30): `FLines[7]` is byte-for-byte correct at the instant `DoSplit` stores it and
  again at the end of the split. The bad pointer is the *downstream consequence* of a stolen block,
  not the fault itself. Do not re-litigate `AddLine`/`ParseInlinesInTree`/`Copy`.
- **`TryRefDefAt` and `TrimLeft` are EXONERATED** (E8, E9 — semantic no-ops for the probe input; both
  still fail). The per-statement health check flagged that window because it is where the freed block
  is **re-allocated**, not where it is freed. Do not "fix" either function for T1.
- **`L-OFS` (far-pointer header wrap, external leads 1–4) is ANSWERED — it is not the mechanism.**
  Every string data offset measured is `$000C` or `$0014`, i.e. exactly the tiny offsets those leads
  predict, yet healthy strings are perfectly fine; `Ofs() < 4` never occurred. Leads 1–4 stay
  interesting for the *heap*, not as T1's cause.
- **`L-CONST` is CLEAN.** All 56 `const … : string` sites in `core/cmark.pas` audited: no procedure
  assigns to a `const` string parameter, and no `function X: string` reads `Result` before assigning
  it. External leads 8 and 9 (premature free via `const`/function-result params) do not fire here.
- **`L-WRITE` is CLEAN for the export path** — `OutFlush` checks `n <> OutLen` *and* `IoResult`
  together, so external lead 10 cannot truncate an export. (It **does** bite the Save path — see
  *NEW BUGS FOUND THIS PASS*.)
- **`DoSplit`'s per-line `SetLength` is an aggravator, not the cause** — pre-counting makes
  k=16/20/24 exactly correct and moves the fault to k=32. Layout-dependence = wild reuse, so no
  specific engine statement "has" the bug.
- **Memory supply, at every scale:** `MaxAvail` ~350 KB free at the failure point in DOSBox, **and** the
  user's 64 MB DOS 6.22 machine hangs identically. Memory *exhaustion* is dead.
- **⚠ "Stack size eliminated" is REVISED - the old test was vacuous, not negative.** It only varied the
  MZ header `SP` (8/16/48 KB). In real mode SS is **always a full 64 KB segment**, and on overflow the
  8086 **wraps** (`SP 0x0000 → push → 0xFFFE`) rather than faulting - so the header value does not
  bound the damage and all three sizes fail the same way regardless. **Stack overflow is BACK on the
  list** as `L-STACK`; test it with `-Ct`/`{$S+}` (raises RTE 202) and stack-painting, not by resizing.
  Sources: OS/2 Museum *Does (E)IP Wrap Around in 16-bit Segments?* (8086 offsets always wrap; only the
  286+ faults), Stack Overflow 63541750 (real-mode wrap on `SS:SP=210A:0000`).
- **Optimiser:** no-opt / `-O1` / `-O2` / `-Os` all behave identically.
- **Engine logic:** native 64-bit is clean at 652/652 - this is strictly 16-bit.
- **The read path.** The only code moving large raw byte runs is the grow-then-`Move` reader
  (`SetLength(data, Length(data)+n); Move(buf[0], data[Length(data)-n+1], n)`) in
  `dos/markit.pas:ReadFileAll` and the probe driver. A **4096** single-chunk read (the app's size) gives
  the **identical** fault to the probe's 2048 two-chunk read. No cliff at 4096 (3,060 B clean, 4,090 B
  dies). `ReadFileAll` is cleared.
- **`ParamStr` / global-AnsiString** (`pc=1`, `ps1=[b:\s3107.md]`) - dead as a mechanism. "Empty path
  binds CON" remains a real landmine (gotcha 18) but is **not** T1.
- **RTL is clean:** 11,800-char `s := s + line` growth, 6,000 per-char growth, and the `BlockRead`/`Move`
  read replica all run to completion; so does `TrimLeft` + a growing `array of string` with the engine
  unlinked (51 stored, 0 bad).
- **Range checking is unavailable at every scope - do not re-test.** `{$R+}`/`-Cr` on `cmark.pas` busts
  the code segment (**+22,723 B** over 64 K) and `-Cr -Ci -Co` on a standalone probe also fails
  (`CMARK_TEXT exceeds 64k by 21624 bytes`). The "a *targeted* `{$R+}` bracket might fit" hope is dead.
- **File logging inside `ExportHtml` does NOT crash** (an earlier claim said it did) - append+close per
  line works throughout the export.
- **Ordered lists, the "36-byte repro" and the "279-byte empty body" are VOID** - that scratch build
  never loaded its file (`exp.log` said `curfile= nlines=1`) so it exported an **empty** document; a
  `printf`-mangled batch (gotcha 20). With a correct path `1. aaaa .. 4. dddd` exports fine (345 B).
- **Identical repro lines** - 51 identical 59-char lines die identically; use distinct lines instead.
**Updated 2026-12-01 - add these to the do-not-re-test list (all measured):** memory supply at
any scale (the 64 MB DOS 6.22 machine hangs identically); **stack overflow** (`-Ct` builds and
runs, no RTE 202 at any size - the old "vacuous test" caveat is now resolved as negative);
guard allocators and any custom memory manager (`SetMemoryManager` is unusable here);
`Copy`/concatenation and string temporaries; raw `GetMem`/`FreeMem` behaviour; class-instance
managed fields (`TParser.FLines` shape, 400/400 byte-exact); `try..except` frames; pointer arrays;
`NewBlock`/`FreeBlock` or `TInline` **record reshaping as a fix** (layout re-roll, not a fix);
pre-sized/grown arrays as a fix; upgrading inside FPC 3.2.x (3.2.0 fails like 3.2.2); and every
`-Oo*`/codegen differential (optimiser-independent).

### Validation bar for ANY fix - all four must hold
1. probe reports `END`, **and** 2. renders exactly `60 x k + 7` **at every size**, **and** 3. **652/652**
native conformance, **and** 4. an app-level `sample.md` export producing real HTML.
**Surviving is NOT passing** - an instrumented build once survived but silently rendered 3,057 B where
native renders 3,067. Deploy needs the user's explicit word (floppy holds build 9).

## T1 external leads — only the live ones (the rest are answered; see Eliminated)
| # | Lead | Source | Status |
|---|---|---|---|
| 10 | `INT 21h/AH=40h` returns **CF clear with `AX < CX`** on a partial write - carry is *not* set | *MS-DOS Programmer's Reference*; osFree wiki | **LIVE** - bites the Save path, see *NEW BUGS FOUND* |
| 12 | 16-bit per-procedure limit `Local variables size exceeds supported limit`; large fixed stack frames are a known hazard on this target | FPC i8086-msdos testsuite logs | LIVE for **T13** (the engine's fixed `array[0..200]` frames) |
| 14 | Published per-memory-model i8086-MSDOS **testsuite logs** upstream | `freepascal.org/~pierre/checks/trunk/` | **UNREAD - the one external source that could still say what B1 must avoid**: known-bad RTL/unit behaviour on our exact target |
Answered and closed, do not re-open: leads 1-4 (far-pointer / tiny-heap-offset arithmetic - real, and the heap *is* 16-bit-tight, but not the mechanism), 5-7 (stack: `-Ct` raised no RTE 202 at any size), 8-9 (`const`/function-result refcount audit came back clean, and the patch #38337 points at measured negative), 11 (we never poke `array of` headers), 13 (optimiser-independent, so `-OoNOREGVAR` and every codegen differential are moot).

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

### Container gotchas (all hit and worked around)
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
    waits for a key.** The app installs **no INT 24h handler** (and "no interrupt hooking" is locked) —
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
- **`mktest.DSK` rebuilt again 2026-12-01** (this supersedes the 2026-11-30 record, md5
  `8ca80ea3c6a09279d2302ed07e9d0ca2`, which held the 188,454 B binary): fresh FAT12, label MKTEST,
  serial `75AE-B251`, **exactly** `MARKIT.EXE` **190,724** (md5 `d44638b934f88e9ebe4b6e8fe7c3f4ff`,
  pooling stage 2, `-O2 -Os -Xm`) + `SAMPLE.MD` 5,408 (md5 `30182a275c03b807f205c69e8d18e229`).
  **Image md5 `66f423c61365f893cd1b6b5a31f958c4`** in all three places: Dropbox, container `/dos/`,
  container `/tmp/mktest_new.DSK`.
  **NOT a deploy** (user's words): `APP_BUILD` is still **19**, and the deploy image `markit35.DSK`
  (md5 `5fffa3d7b57e41b610131067f0ff3def`, still build 9) was verified byte-identical before and after.
  ⚠ Because this is not a deploy, the binary on the test floppy still reports **build 19** in About,
  so the version string does not distinguish it from the committed build-19 source - only its size
  (190,724) and the floppy it came on do.
- **Build-19 size discrepancy: RESOLVED by measurement 2026-12-01** - 188,308 B / DGROUP 59,980 is
  committed HEAD, 188,454 B / 59,982 is HEAD + the two browser fixes, same recipe, fresh directories.
  Table in *Current state (2026-12-01)*. (As of 2026-12-01 `mktest.DSK` carries the 190,724 B
  pooling-stage-2 binary; it previously carried the 188,454 B one - see *Disk image hygiene*.)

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
- **Step 4 — typing: System Events, process frontmost, ONE CHARACTER AT A TIME.**
  `tell application "System Events" → tell (first process whose unix id is <vmpid>) → set frontmost to
  true → delay 0.5 → repeat with c in (characters of "a:memprobe"): keystroke (c as text); delay 0.25`
  then `key code 36` (Enter). This is the **only** input path that works. Re-issue `set frontmost to
  true` at the start of each burst. **One char at a time, ~0.25 s apart** — a single
  `keystroke "type config.sys"` arrived as `tygsys` (the 8088 keyboard ring overflows and drops
  silently); strings under 10 chars survive. Shifted characters are fine (`dir a:` delivered the colon).
  Enter = `key code 36`; wait 1.5–3 s after Enter before capturing. Arrows 123–126, Alt =
  `keystroke "f" using option down`.
  **⛔ `keystroke` with a DIGIT or `.` is silently wrong** — it arrives as a **keypad** key, which with
  NumLock off the guest reads as End/PgDn, and the ring overflow then eats neighbouring characters
  (`mk16p sample.md` landed as **`mkrp samplemd`**). Use explicit ANSI key codes for those:
  `0`=29 `1`=18 `2`=19 `3`=20 `4`=21 `5`=23 `6`=22 `7`=26 `8`=28 `9`=25 `.`=47.
  **A bare Alt must be a HOLD** (`key down 58`, hold 1.2–1.5 s, `key up 58`); an instant
  `key code 58` lands only sporadically, which can misleadingly look like "the harness can't press Alt".
  **One line per burst.** Type it *without* Enter, capture, confirm the echo character-for-character,
  **then** send Enter. If a keystroke does not appear, send no more — re-activate and re-check, because
  the extras are landing somewhere else on the user's machine. **Ctrl-C does not terminate a guest app.**
  Working helpers: `scratchpad/tu/ty.sh <vmpid> <text> enter|noenter`, `altkey.sh`, `cap.sh`.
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

## 📦 Batch plan (2026-12-01, supersedes item-by-item ordering)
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

### T1 and the master to-do — overlap and re-sequencing
**The fix (B1) is not a new item - it IS T14.** Mapping, so nobody does this work twice:
| to-do | relationship to B1 |
|---|---|
| **T14 document-buffer pooling** | **The same project.** "One heap string per line = 16-20 B/line of overhead" and "get managed strings off the document path" are the same change: an arena/pool that owns the bytes. **Scope B1 as T14, not as a T1 patch** - T14 is the only item that removes the mechanism rather than dodging an instance of it. Biggest RAM win and a large code win; biggest effort. |
| **T16 unmeasured engine ideas** | **Direct overlap** on its "dynamic arrays → fixed/linked (~1.7 KB)" clause and the per-char `s := s + c` → fixed-buffer items (`CodePointToUtf8`, `DecodeUrlOrTitle`, `PercentEncodeUrl`, `ParseEmphDelim`, `IntToStrLocal`): both replace managed values in hot code. **Fold into B1**, do not build them separately. |
| **T12 de-class → `object`** | **Absorbed.** B1 restructures these same records anyway, so do not spend a build on T12. Also moot as a fix: class-instance managed fields are now measured innocent. Its "changes stack usage, decide before T13" caveat still applies to whatever replaces them. |
| **T15 `dcne` −3,590 B** | **Its main objection is retired.** The stated cost was "can no longer name the exception class - our live T1 diagnostic". The exception path turned out to be a dead end for T1, and the RTL prints the class name itself (a probe's unhandled `ERangeError` printed with its class name with no handler of ours). **T15 is now much more attractive.** |
| **T13 stack high-water** | **Decoupled from T1.** `-Ct` raised no RTE 202 at any size → stack overflow eliminated. T13 stays as a pure conventional-RAM item (+8 KB). Lead 12 (large fixed frames) is still worth checking while measuring it. |
| **T3 / T4 / T5 / T6** | **Independent, and now unblocked.** The old ordering premise was "unblock export first, then bank the free engine wins". T1 is no longer a quick patch, so that premise is gone. **Recommend banking T3+T4+T5 as one build and running the ONE VM pass (T6) now, in parallel with B1** - it retires the standing `-O2 -Os` / builds 17-19 never-run-on-hardware debt while B1 is being scoped. |
| **T19 bug list** | **Pull the two file-I/O bugs forward** - small, independent of T1, and one is silent data loss (any document over 32,767 B saves as an EMPTY file reporting success). `ReadFileAll`/`WriteFileAll` also pass document bytes through a managed `string`, so B1 will touch them: **fix them before B1, not during it.** |
| **T7 / T8** | Independent (entity data format only). Unaffected by B1. |
| **T20 / T21 / T2** | Remain gated on T1. **T20's premise must be re-measured after B1** - B1 changes the allocation pattern completely, so "is export slow?" has no current answer. |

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
* **T6. Bundle T3+T4+T5 as one build, then ONE VM validation pass** covering all three **and** the
  standing debt (`-O2 -Os` never run on real hardware; builds 17–19 never run on a VM). This is the
  highest-leverage VM pass available — it retires ~10 KB of change *and* ~19 KB of unvalidated
  optimisation at once. Measure the bundle; do not quote the sum.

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
* **T8. Bit-pack the 12-bit per-entry header: ~−1,062 B** — same file, **now on the v2 blob** (the
  estimate was taken against v1; re-measure before trusting it). Only worth doing because T7 landed.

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

### Correctness findings from the 2026-12-01 size pass (NEW, not yet fixed — user's call)
Both were found by reading the **i8086 build log** and by cross-arch testing, not by the conformance
test. **Neither is reachable by the native gate** — the native `Integer` is 32-bit, so native is clean
and 652/652 stays green while the target is wrong. Both are **pre-existing**: neither is caused by any
commit in this session (proved below).

**BUG N1 — `IsPunctOrSymbolCP` takes a 16-bit `Integer`, so most of the Unicode P/S table is dead code
on the target.** `core/punctsym.inc` declares `function IsPunctOrSymbolCP(cp: Integer)` while its twin
`IsSpaceCP` correctly takes `LongInt`. On i8086 `Integer` is **16-bit signed (max 32,767)**, but the
table's constants run to **94,178**, and callers pass `beforeCP`/`afterCP` declared `LongInt`
(`core/cmark.pas` ~3445). The i8086 build log says so explicitly: **307 lines of "Comparison might be
always false/true due to range of constant and expression"** (`punctsym.inc` 73-74 onward). Consequence:
**emphasis/bold/italic flanking decisions are wrong for every code point above U+7FFF** — the comparisons
that should fire are compiled away. The native conformance suite cannot see this at all.
**Measured cost of the one-word fix** (`cp: Integer` → `cp: LongInt`, in both the interface line and the
`.inc` implementation): **163,978 → 173,098 B = +9,120 B**, DGROUP unchanged (42,508), warnings 307 → 1.
The cost is the newly-alive comparisons, which were previously optimised away as constants. A `LongWord`
(16-bit unsigned) parameter costs the identical **+9,120 B** and also clears the warnings — so there is
**no cheap version**; buying this correctness costs ~9 KB. **Not applied** (scope discipline: this is a
new item, user's call). Tracked as **T25**.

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
* **T25. (NEW, 2026-12-01) Fix BUG N1 — `IsPunctOrSymbolCP` 16-bit `Integer` parameter. Costs +9,120 B.**
  Real target-only correctness bug (emphasis flanking wrong above U+7FFF; 307 compiler warnings prove
  the dead comparisons). **Measured: there is no cheap version** — both `LongInt` and `LongWord` cost
  +9,120 B. Purely a "do you want this correctness for 9 KB" decision for the user. See
  *Correctness findings from the 2026-12-01 size pass*.
* **T26. (NEW, 2026-12-01) Root-cause BUG N2 — native-vs-i8086 case-fold divergence from U+A600.**
  Pre-existing, ships in build 20, NOT caused by the range-table rewrite (proved on-target, old and new
  logs byte-identical). First step is already written: build `<scratchpad>/utf8probe.pas` for i8086 and
  run it — it separates decode from encode in one boot. Likely a 16-bit intermediate in the UTF-8
  assembly; **hypothesis only**. Size cost unknown until diagnosed.
* **T13. Stack high-water probe, then halve the stack — DONE AND LANDED 2026-12-01.** Measured
  high-water: **380 B** at start (the probe's own logging call - the floor), **838 B** after load+parse,
  **1,404 B** after a full HTML export of `SAMPLE.MD`, against the 16,384 B the RTL reserved. Halved to
  **8,192 B** via **`{$M $2000,$0}` in `dos/markit.pas`** - deliberately in the source, not `-Cs8192` on
  a command line, so a build cannot silently forget it (verified: the map's STACK segment is 0x2000 with
  the stock recipe). **Measured effect: MemAvail at start-up 409,116 -> 417,356 B (+8,240, of which
  8,192 is the stack).** Binary and DGROUP are unchanged (163,978 / 42,508) because **the stack is not
  inside DGROUP** - see the structural note under *Current state*. Margin is 5.8x on the deepest path
  measured; **do not go below 8 KB without re-measuring on a deeply nested document** (`ScanLabelEnd`
  keeps three `array[0..200]` frames in one activation, and block/inline nesting drives the depth).
* **T14. Document-buffer pooling** (size-audit item 4) — one heap string per line is ~16–20 B/line of
  pure overhead and is what caps document size on 640 KB. Biggest RAM win, biggest effort, **own
  project**. **COMPLETE 2026-12-01** - stages 1-3c landed; the engine emits no managed-type bookkeeping and no dynamic array — this is the export fix; see *Current state (2026-12-01)*.
  **⟸ THIS IS FIX ROUTE B1 FOR T1** - see
  [B1 vs the master to-do](#t1-and-the-master-to-do--overlap-and-re-sequencing); scope it as one project, not a patch.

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

**Realistic trajectory if Phases 1–3 land: 188,308 → ~172–176 KB** (measured, not summed), DGROUP
headroom **5,556 → ~13 KB**, plus T13's +8 KB and T14 as the next RAM project. T15 would reach ~164 KB
at the cost named above.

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
