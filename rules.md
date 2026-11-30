# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ THIS FIRST after every compaction.** Single source of truth. A fresh agent should be able to pick up from this file alone.
> **This file (in the working dir / Dropbox) is the ONLY handoff copy.** No scratchpad copies — they desync. Update ONLY when the user says so.

## ⛔ HARD CONSTRAINTS (do NOT violate)
- **Do NOT install ANY software on the local Mac without explicit permission** (compilers, emulators, package managers, Homebrew/pip/uv, SDKs). Ask first. Log every grant in the **Permissions Log** at the bottom.
- **No Python scripts on the host Mac without asking.** No one-off helper binaries scattered around either. **Window/screen work on 86Box VMs has a fixed procedure — see "86Box agent loop — THE TESTED PROCEDURE" below and use it as written.** It needs no Xcode and no new permissions (the only local tool is the ~15-line window-rect helper, built into the scratchpad).
- **Test-env snapshots live LOCALLY, never in Dropbox** — don't sync a 550 GB sparse container disk.
- **GPU is the user's #1 concern** (not CPU). The container must be **STOPPED when not needed**. Starting it briefly for a compile only (just `sleep infinity`, **no DOSBox/VNC stack**) is fine.
- **Do NOT touch the hand-test floppy (`markit35.DSK`) — no in-guest writes, no host-side `mcopy`, no remount experiments — unless the user gives an EXPLICIT deploy order.** A: writes in the test DOSBox are erratic (they sometimes land on the mounted image), so never write to A: in guest tests; verify on **C:** instead.
- **A "deploy order" means EXACTLY TWO things:** (1) increment `APP_BUILD` in the app source, (2) copy the current binary to the floppy image. Nothing else. **Deploying happens ONLY on the user's explicit word.** Updating an app for testing is NOT a deploy.
- **⛔ NEVER TOUCH ANY 86Box VM CONFIGURATION — EVER.** No edits to `86box.cfg` or to anything under `~/Library/Application Support/86Box/Virtual Machines/`: no `sed`, no "just reverting it", no command-line overrides, no experiments with renderer/CPU/clock settings, **even temporarily to test a hypothesis**. A past session edited a config while the VM was running and corrupted it (86Box rewrites that file itself), nearly destroying the VM. The answer to "can we try a config change?" is NO — if one looks necessary, say so and let the user do it in the 86Box UI.
- **Never quit the 86Box application itself, and never touch the user's own VMs.** Only VMs the user explicitly designates for the agent are ours — **the VM set changes; ask, never assume**. The 86Box manager process must stay alive.
- **Read screenshots with your own vision.** Do not ask the user to read a screen you have already captured.
- **⚠ Scope discipline:** when the user approves ONE change, make that one change. Do not bundle in extra "improvements" or "corrections" found nearby, and do not act beyond what was asked. Report anything else you noticed and let the user decide.
- The user is **impatient with long operations** — short timeouts, batch your work, concise replies, no needless pausing. If an approach fails twice, stop, re-read this file, and change strategy rather than looping.
- **⏱ Wait protocol for MS-DOS commands (USER-DEFINED, 2026-11-30 — the user had to ask twice).** Never block for minutes on a DOS command, an injected keystroke, or an emulator/API call. **Use 10-second waits**, and if the command hasn't visibly completed, **retry twice more (3 × 10 s, 30 s total) and then report the state with a screenshot** — do NOT escalate to 30/45/60/120 s sleeps. Applies to the container REST API and the 86Box System Events loop. A long `sleep` inside a bridge pipe blocks the whole call for that duration and just looks hung (a `sleep 50` bridge call got cancelled this way). Pattern: start the call in the background writing to a file, then poll that file every 10 s, max 3 polls.
- **Do not edit anything under `~/.lmstudio/` with file tools** — it is protected and the refusal cannot be worked around; don't route around it with shell writes. Global skills are managed with `bionic_tool(name="skill.install", args=["--skill-folder-path", "<staged folder in the scratchpad>"])`, which validates, overwrites, and asks the user to approve.
- **⛔ Typing into an 86Box VM STEALS THE USER'S KEYBOARD — the user has complained repeatedly.** The only working input path activates 86Box for the whole burst, and when the activation does not stick, the keystrokes land in whatever window the user has focused (their editor, their chat). Consequences, all learned by hurting the user: **never batch a multi-command run**; type at most one short line, screenshot it, **read back the echoed command line and confirm it is correct BEFORE sending Enter**, then continue. Never type while the user might be typing. **Prefer the headless DOSBox container for everything that does not need real hardware** (see "Choosing the harness" below) — it needs no keyboard and no focus at all. If a VM run is unavoidable, say so in advance and ask for a hands-off window.

## What this file deliberately does NOT contain
- **No MS-DOS / retro-hardware programming reference** — no interrupt tables, BIOS Data Area offsets, adapter registers, real-mode minutiae. That material was removed on 2026-11-30 because it could not be trusted to be free of errors. **Do not re-add any of it from memory.** When a task genuinely needs it, look it up in a primary source and cite it.
- **DOS command-line usage** (navigation, wildcards, switches, batch scripting, `CONFIG.SYS`/`AUTOEXEC.BAT`) lives in the **`msdos-command-line` skill**, built from vetted sources.
- **Which 86Box VMs exist, and their names, guest disks, drive mappings and hardware specs** — the user owns and changes the VM set, so the previously recorded identities were deleted on 2026-11-30 and would now be wrong. **Ask the user which VMs are available for a test** and confirm drive letters in-guest rather than reading them off this file. The *method* of driving a VM (below) is recorded; the *targets* are not.
- **Implementation detail and the reasoning behind specific code choices** lives in the comments in `dos/markit.pas` and `core/*.pas`. The code is the source of truth for how the app works. If a behaviour looks wrong, read the code, then verify against a primary source before changing it.
- **Claims about what real hardware does.** Anything here describing an outcome ("renders correctly on CGA", "verified on the real VM") is a test result, not a hardware explanation.

## Choosing the harness: DOSBox container vs 86Box VM (USER-DEFINED, 2026-11-30)
**Default to the container.** It is faster, it is cycle-inaccurate and display-unreliable, and it costs the user nothing. Reach for the VM only for the things it is the only witness to.

**Use the DOSBox container (`dosbox-test`) when the question is about *logic*, not hardware:**
- compiling / cross-compiling, size measurement, link maps, `-Xm` symbolisation;
- CommonMark conformance runs, parser/renderer logic, differential output checks;
- file I/O behaviour, path handling, browser/dialog logic;
- any repeatable measurement you will take many times;
- reading the guest screen as **text** (`POST`/`GET` REST, `bash /root/screen.sh`) — no screenshots at all.
Container caveats: **never** trust it for display/attribute fidelity (see gotcha 20); it is a 386+ class machine, so **never** take timing or memory numbers from it; **in-app keyboard interaction works but is unreliable — the input API drops keystrokes silently and modifier combos wedge it** (see gotchas 24–27). Drive the TUI only through the delivery-checked sender, and prefer a probe program that needs no keyboard at all.

**Use a real 86Box agent VM when the question is about *the machine*:**
- performance and latency (typing feel, boot time, redraw cost) — only a cycle-accurate 8088 tells the truth;
- real adapter rendering: CGA / EGA / mono, mode setting and restore;
- keyboard behaviour the BIOS owns (bare Alt, extended scancodes, the ring buffer);
- **validation immediately before a deploy** — nothing goes on the hand-test floppy that has not run here;
- conventional-RAM numbers under the real memory map.
VM cost, stated plainly: **~30 s to a prompt, ~14 s to launch the app from floppy, and it takes the user's keyboard for the duration of every burst.**

**Neither, when possible:** a native build on the Mac (`fpc`, already permitted) is the fastest way to test engine logic — build it with `-Cr -Co -Ci` (range, overflow, IOResult checking) to catch latent bugs the DOS build never checks. That is how the engine was cleared as a suspect in the export crash.

## Screenshot preference (USER-DEFINED — follow EXACTLY; the user has had to ask repeatedly)
**For an 86Box VM use Step 3 of the agent loop below** (region capture + 4× nearest-neighbour upscale). That is readable at the user's current window size — **do not ask the user to resize, move, or focus the window.** The numbered steps below are the DOSBox-container path.
When asked for a screenshot of the DOS screen:
1. Capture the PNG frame — via the container REST `GET /api/v1/video/frame`, or `screencapture` for an 86Box window.
2. Copy it to the session scratchpad.
3. **Upscale 3× with nearest-neighbour** (`run_python` + PIL: `img.resize((w*3, h*3), Image.NEAREST)`). The DOSBox live frame is **720×400** (9×16 px per cell, *not* 640×400) → 2160×1200.
4. **The step that keeps getting botched:** call `attach_file` with the upscaled path — it returns `![alt](bionic-attached://<hash>.png?w=…&h=…)`. Then, in a **following message that is plain text only** (no tool calls), **paste that exact `bionic-attached://…` markdown link into the message body**. Bionic renders the image from the inline link, not from the `attach_file` call alone. **Attach without the inline link = the user sees nothing.** Verify the upscaled file exists before attaching.
5. `GET /api/v1/video/text` can lag or show stale content; the PNG frame is closer to ground truth. If they disagree, wait 1–2 s and re-capture before showing the user.

## Project
- **Goal:** minimalist-but-modern Markdown editors for *actual retro hardware*.
- **Name:** "Time to Mark It!" (availability checked 2026-11-24).
- **Targets:** (1) **DOS** — MS-DOS 3.3+ (PC-DOS/FreeDOS); (2) **Windows** — Win95 OSR2.5+ minimum, stretch Win98/2000/XP and modern 64-bit; (3) **Win3.x** — stretch (the DOS version is the fallback for that class).
- **One shared FPC engine** + thin per-platform front-ends. Stretch ports: classic Mac OS, PPC Mac OS X.
- **Min specs — DOS:** MS-DOS 3.3+, 8088, 640 KB RAM, 80×25 text (colour / 80×50 / 16-colour are runtime-detected enhancements), app ≤ **512 KB**, fits one 1.44 MB floppy.
- **Min specs — Windows:** Win95 OSR2.5+, 386, **8 MB RAM**, 800×600 minimum.
- **Core features (both platforms where possible):** open `.md` from other apps; plain + WYSIWYG views; `.txt`/`.html` import/export; `.doc`/`.rtf` import (optional); autosave; user-selectable persisted Markdown flavour; native-feel keyboard **and** mouse; persistent working directory.
- **Principles:** prefer battle-tested code over hand-rolling; hand-roll only where nothing fits and document why. Keep the core unified and portable; platform code in thin adapters.

## ⛔ OPEN BUG — HTML export freezes the app: 16-bit ENGINE bug (2026-11-30; blocks the RAM work)
**User-visible behaviour:** MS-DOS 6.22 → `Runtime error 217 at $2820:2AEF` + stack trace; MS-DOS 3.3 → silent freeze, no message.

### ⚠ RETRACTED, same day — this is NOT memory exhaustion, and the O(n²) concatenation is NOT the cause of the freeze
Both of those were written here *before the bug had been measured*. Measured evidence, all in the headless container:
- **A standalone 16-bit DOS probe hangs with 434 KB free.** `mkprobe.pas` (test-only: engine only — no TUI, no keyboard, no export code) reads `C:\SAMPLE.MD` and calls `TParser.Parse`; it stops inside `Parse` reporting **`MemAvail = 434,252`**. Memory is not the constraint.
- **Marker-file probe inside the app:** export logs `doexport → enter → joined → opened`, streams the entire `<head>` (`h1`…`h7`), then stops **before `parsed`** — i.e. inside `p.Parse(body)`. `SAMPLE.HTM` is created at **0 bytes**, so `Rewrite` succeeded and nothing was ever written.
- **Prefix probe (`mkprobe3.pas`) localises it:** parsing line prefixes 1…7 of `sample.md` each log `TRY n`/`OK n`, and it then hangs on **the very next heap allocation** (the following log write, before `TRY 8`). Signature: **the parse/teardown of a 7-line document corrupts the heap**, and the next allocation wedges. That 7-line prefix is a minimal reproducer — keep it.
- **The same engine compiled 64-bit native** passes 652/652 and renders `sample.md` clean under `-Cr -Co -Ci`. **The defect is specific to the 16-bit DOS build.** Usual suspects: `Integer` being 16-bit (silent truncation of lengths/offsets), pointer arithmetic that only wraps the 16-bit offset, and `SizeOf(Pointer)` assumptions. Do **not** "fix" this by shrinking buffers or adding memory — that chases a retracted diagnosis.
- **The freeze predates the streaming-export rewrite** (build 16 froze identically), so the refactor neither caused nor fixed it.

### What is still true, and is in the tree
- `RenderBlockToStream` calls its write proc **once per escaped character** (measured: 5,231 calls / 16,102,968 B copied to produce 5,883 B of HTML; at 4× the document, 249 MB / 20,924 reallocs). The old `GHtmlBuf := GHtmlBuf + S` really was quadratic. `dos/markit.pas` now **streams through a 512-byte fixed buffer** (`OutFile`/`OutBuf`/`OutFlush`/`OutRaw`/`HtmlAppend`) — O(n), zero heap traffic, and the `body` join is pre-sized. A genuine size/RAM win, just not the fix for this bug. Cost: **+1,186 B** (build 17 184,256 → build 18 185,442, `-O2 -Os`).
- `ExportHtml` now uses **`try..except`** (`on E: TObject` — the app is SysUtils-free, so `Exception` is not in scope) and `DoExport` reports `'Export failed: <ClassName>'`. `try..finally` does not catch; that was a real structural defect.
- The trace `DoUnhandledException ← fpc_reraise ← _main` still means an exception escaped `main` — consistent with heap corruption, since raising allocates.
- **Why it still blocks the size programme:** export is the **only** caller of the entity table, so the ~101 KB entity-repack RAM saving cannot be measured until export runs.

### Next diagnostic step
Build the DOS probe with heap checking — **`-CRh`** (check heap termination on dispose) and/or the `heaptrc` unit if it builds for msdos/8086 — then bisect `core/cmark.pas` starting from the 7-line prefix. **Log to a FILE on C:, never stdout** (headless DOSBox's CON device fails — container gotcha 25). Probe sources: `scratchpad/tu/patch/mkprobe*.pas`.

## Current state (2026-11-30, end of session)
- **Source: `dos/markit.pas` at `APP_BUILD = 19` — NOT deployed. The hand-test floppy still holds build 9.** The build number advances per *compile*, so "build N" ≠ "deployed".
- **Build 18 = build 17 + streaming HTML export + `try..except` around parse/render + `GHtmlBuf` removed: 185,442 B (`-O2 -Os`; +1,186 B vs build 17).** Unoptimised variant: 193,802 B. **It does NOT fix the export hang** — the hang is in the engine (*OPEN BUG*), and it predates this refactor.
- **Build 19 = build 18 + export UX (always ask for the target; free-space pre-flight; erase the partial file on failure; specific failure messages): 188,308 B (`-O2 -Os`; +2,866 B vs build 17, +1,186 of it build 18's streaming writer).** Compiles clean — **311 warnings, byte-identical warning set to build 18** (verified by diffing the normalised logs). **Verified in the container (DOS 3.3):** ① Export now opens the browser **pre-filled** — `File Name: sample.html`, location `B:\`, i.e. the document's own drive/directory (read off the video page); ② exporting to a 360 KB disk with **8,192 B free** reports **`Export failed: not enough space on disk`**, the **app survives and stays usable**, and **no file is created** (verified host-side with `mdir` — free space unchanged). *Not* yet run on a real VM, and the happy path beyond the dialog is still blocked by the engine bug.
- **Build 17 = build 16 + entity-table repack (block index) + `-O2 -Os`: 184,256 B (was 198,240, −13,984 B / −7.1%).** Resident image 220,811 → **206,895 B** (−13,920 B reserved at load); DGROUP 64,342 → **59,006**. Verified: decode(new)==decode(old) for all 2,125 entities, names byte-wise sorted, **CommonMark 652/652**, and a byte-identical 279,839 B differential render vs the build-16 engine. **Not yet run on a VM** (blocked — see *Open harness questions*).
- **Entity table is now AUTO-GENERATED:** `tools/gen_entities.awk` writes `core/entities.inc` (blob 24,811 B, `ENT_BLOCK_SIZE = 16`, `ENT_BLOCK_OF[0..132]`, `ENT_PREFIX_OF[AnsiChar]`, `ENT_SEP`). Lookup is an in-place binary probe over blocks (`EntDecodeName`/`EntCmp`/`EntTakeRepl`/`EntityLookup` in `core/cmark.pas` ~1931–2088); `InitEntities`/`FindEntity` and the ~4,250 heap strings are gone (≈103,856 B of conventional RAM that is no longer allocated — **arithmetic from measured constants, not yet measured in-guest**). Never hand-edit `entities.inc`; regenerate and re-diff with `-v MODE=decode`.
- **Git is CLEAN at the end of this session** (builds 18 and 19 committed on `main`, no remote, nothing pushed). Test binaries live on throwaway container images (`/dos/diag5.DSK` holds the build-19 `MARKIT.EXE` + `SAMPLE.MD`; `diag7.DSK` is a **deliberately near-full 360 KB disk** used to test the disk-full path — keep it, it is the only disk-full rig that exists) and on the **scratch** floppy `mktest.DSK`. **The deploy image `markit35.DSK` is untouched (still build 9).**
- **Nothing is running at the end of this session:** container `dosbox-test` **stopped** (DOSBox shut down first — GPU is the user's #1 concern), no agent VM started, the 86Box manager and the user's own VMs untouched.
- **Parser core: CommonMark 0.31.2, 100% compliant — 652/652 spec examples pass**, zero regressions. Engine = `core/cmark.pas` (~3,860 lines, SysUtils-free) + `core/cmarkutil.pas` (405 lines) + `core/entities.inc`, `core/casefold.inc`, `core/punctsym.inc`. The engine is untouched by the TUI work; re-verify after any engine change.
- **DOS TUI:** FreeDOS-EDIT-style, **clean-room** (FreeDOS EDIT is GPL-2.0 — reference only, no code copied; the app stays MIT). 80×25, adapter-aware video (mono and colour paths, both white-on-black text with black-on-white reverse chrome), differential video flush, EDIT-style scrollbars on all four edges, full file/dir browser with drive switching, opens/saves UTF-8 `.md` (no BOM), exports HTML through the engine. Menus: File (New/Open…/Save/Save As…/Export HTML…/Exit) + Help (Help/About…).
- **Verified working** (DOSBox and a real 86Box agent VM): launch, typing with no dropped keys, `Alt+F`/`Alt+H` menus, **bare Alt arms the menu bar EDIT-style** (verified on the real VM at build 16), browser drive switching, empty/missing drive shows an empty list instead of crashing, `SAMPLE.MD` load (5,408 B / 130 lines), PgDn and thumb movement, **plain Save verified end-to-end** (confirm dialog rendered; wrote to B: with the exact byte count and UTF-8 intact), clean exit restoring a normal-sized prompt, correct rendering on CGA / EGA / mono adapters.
- **NOT yet verified end-to-end:** **an export that actually completes** (blocked by the engine bug — everything up to and including the dialog, and the disk-full refusal, IS verified); **Save As** (never tested); `MARKIT B:SAMPLE.MD` after the build-16 path fix; the Ctrl-C exit path; **everything in builds 17–19 on real hardware** (verified only in the container and by native conformance/differential tests).
- **Sizes:** deployed build 9 = **192,440 B** · git baseline build 16 = **198,240 B** (code 139,495 + data 49,902) · build 17 = 184,256 B · build 18 = 185,442 B · **build 19 = 188,308 B** (all `-O2 -Os`). Hard ceiling 512 KB; fits one floppy. Full breakdown in *Binary composition + performance*.
- **Why the app grows:** every user-visible behaviour costs ~1–3 KB. The export UX in build 19 cost **+2,866 B** (of which +1,032 is the RTL `DiskFree` path). This is the honest rate; the size programme's job is to pay for features out of reductions like build 17's −13,984 B.
- **Floppy state:** `markit35.DSK` = **build 9** — exactly `MARKIT.EXE` (192,440 B) + `SAMPLE.MD` (5,408 B), md5 `5fffa3d7b57e41b610131067f0ff3def`, Dropbox and container `/dos/` in sync. `mktest.DSK` = the VM **scratch** floppy (never the deploy image): `MARKIT.EXE` 198,240 · `SAMPLE.MD` 5,408 · `MARKIT16.EXE` 198,240 · `MARKIT17.EXE` 184,256 · `MEMPROBE.COM`, `TICKWAIT.COM`, `CPUSPEED.COM` diagnostics · 798,208 B free.
- **Repo:** **local Git repository** (added 2026-11-30, branch `main`, **no remote — nothing is pushed**). First commit `c3e3359` = source state at build 16. See *Version control* below.
- **Working rules for every agent here:** verify a claim against a primary source before recording it; never present an assumed baseline or an unverified inference as a measurement; change only what was approved; never touch VM or emulator configuration.

## Repo layout
`core/` shared FPC engine (platform-agnostic) · `dos/` DOS front-end (`dos/markit.pas`) · `win/` (planned) · `tests/` CommonMark conformance harness · `build/` (`fail_baseline.txt` = original 147-failure baseline) · `tools/` · `docs/` · `sample.md` the test document (ships on the floppy as `SAMPLE.MD`) · user-managed VM disks (`.vhd`) — **list the working dir for the current set; names change, don't assume one** · `markit35.DSK` deploy floppy · `mktest.DSK` scratch floppy · `rules.md` this file.

## Version control (Git — added 2026-11-30, USER-APPROVED)
- **Local only. Branch `main`, no remote configured — never `push`, never rewrite history, never revert changes you did not make.** No branch unless the user asks (prefix new branches `bionic/`).
- **Commit after each verified change** — a fix confirmed in a VM, a deploy, a `rules.md` rewrite — so every step has a rollback point. Name the build number and what was verified in the message.
- **`.gitignore` deliberately excludes:** emulator disk images (`*.vhd`, `*.DSK`, `*.img` — ~7 MB; VM disks are the user's and change outside the repo, the `.DSK` images are produced by the deploy workflow) and build artefacts (`*.ppu *.o *.a *.exe *.map *.compiled`, all reproducible from the compile recipe). If the user ever wants a deploy snapshot versioned: `git add -f markit35.DSK`.
- The repo lives **inside Dropbox — the user approved this**; expect brief sync churn after commits. Do not move it.
- There is **no history before 2026-11-30**; commit `c3e3359` is the only record of the pre-Git state.
- Destructive commands (`reset --hard`, `checkout --`, `clean -fd`) remain banned, same as VM configs — the worktree may hold changes you did not make.

## Deploy workflow + versioning (USER-DEFINED; PROVEN)
- **Hand-test floppy:** `markit35.DSK`, a 1.44 MB 3.5" HD image — how the USER hand-tests the app in their own VMs. Canonical copy in the working dir; working copy in the container at `/dos/markit35.DSK`.
- **A deploy = exactly this (use mtools, NOT in-guest COPY):**
  1. Increment `APP_BUILD` in the app source.
  2. Rebuild with the proven recipe below.
  3. Graceful-shutdown DOSBox so the image is flushed: `POST /api/v1/control/shutdown`, wait for exit.
  4. `mcopy -ov -i /dos/markit35.DSK /root/tui/markit-large.exe ::/MARKIT.EXE`; verify with `mdir -i /dos/markit35.DSK`.
  5. Restart the stack, mount C: + A:, `boot -l c`, **run the app and confirm the About dialog shows the new build number**.
  6. Sync back: `container exec dosbox-test cat /dos/markit35.DSK > <workingdir>/markit35.DSK`; verify md5 matches.
- **⛔ A DEPLOY IS NOT COMPLETE UNTIL THE FULL FEATURE SET IS EXERCISED IN TWO AGENT VMS (USER-DEFINED, 2026-11-30).**
  A compile is not a deploy, and a container pass is not deploy validation. Before the binary goes on the hand-test floppy, run the whole feature list in **a DOS 3.3 agent VM *and* a DOS 6.22 agent VM** (the user maintains both; **ask which VM names are current** — never assume). The point is to catch the bug in the version where it *speaks*: 6.22 prints `Runtime error N at $SSSS:OOOO` where 3.3 freezes silently.
  **Checklist (both VMs, every deploy):** launch · typing with no dropped keys · bare-Alt arms the menu bar · `Alt+F` / `Alt+H` · browser + drive switching · open `SAMPLE.MD` · PgDn and thumb scroll · Save · **Save As** · **Export HTML** · clean exit restoring a normal-sized prompt · correct render on that VM's adapter. Anything that fails is a bug report, not a pass.
  **VM identities are never recorded here as permanent fact** — the user renames and re-provisions VMs; confirm the set and the in-guest drive letters each time.
- **Floppy hygiene:** `mdir -i` BEFORE and AFTER — the deploy must leave **exactly** `MARKIT.EXE` + `SAMPLE.MD`. `mdel -i` any stray test files (a write-probe leftover once survived onto the user's hand-test floppy).
- **Get a test binary onto C: (use this for ALL test runs — it is NOT a deploy):** `322-raw.img` has an MBR; the FAT16 partition is **LBA 40, 65,480 sectors** and mtools cannot auto-detect it. Shut down DOSBox → `dd if=/dos/322-raw.img of=/tmp/cpart.img bs=512 skip=40 count=65480` → `mcopy -ov -i /tmp/cpart.img /root/tui/markit-large.exe ::/MARKIT.EXE` → `dd if=/tmp/cpart.img of=/dos/322-raw.img bs=512 seek=40 conv=notrunc` → restart stack, mount, `boot -l c`, run `c:markit`.
- **Why mtools and not in-guest COPY:** `MOUNT` is a DOSBox-level command unavailable inside the guest, the Z: drive isn't visible from the guest, and `boot -l c` drops any pre-boot mounts. Editing FAT images on the Linux side while DOSBox is shut down is deterministic and safe.
- **Versioning:** v0.1.0 build N. Every deploy increments N. **v1.0.0** = first public release of core + DOS version. Win9x builds on the same core line. Version string is embedded in the app and shown in About.
- **Build history (deployed = bold):** 1 first binary · 3 first MARKIT.EXE deploy · 4 display fix · 5 menus + differential flush + scrollbars + adapter-aware video · 6 UTF-8 + speed + browser frame + `/M` `/C` · 7 per-line redraw · 8 adapter detection + Ctrl-Break guard · **9 real-adapter colour/render fixes (current on the floppy)** · 10–16 compiled **not deployed**: bare-Alt fix, drive-relative path fix, incremental longest-line cache, word-at-a-time video flush, `/P` telemetry + `/B` bench.

## Test environment — container + DOSBox (BUILT 2026-11-25)
- **Runtime:** Apple's native **`container`** CLI v1.7.1 — **not** Colima/OrbStack/Docker. Each container is a lightweight Linux VM via Virtualization.framework. Kernel set with `container system kernel set --recommended` (the interactive prompt can't be answered non-interactively).
- **Container:** `dosbox-test` — Ubuntu 26.04, **amd64 under Rosetta 2** (`--rosetta --platform linux/amd64`), 4 CPU / 1 GB, publishes host port `8386`. Main process is `sleep infinity`; drive it with `container exec dosbox-test …`.
- **Emulator:** **dosbox-automation 0.85.1** (x86_64 tarball → runs under Rosetta) at `/root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/`, headless under Xvfb `:99`. Conf: `/root/.config/dosbox-automation/dosbox-automation.conf`.
- **REST API:** `http://localhost:8386`, bearer token in `/root/.config/dosbox-automation/webserver/api_token`. `GET /api/v1/video/text`, `GET /api/v1/video/frame`, `POST /api/v1/input/type`, `POST /api/v1/input/sequence`, `POST /api/v1/drive/swap`, `POST /api/v1/control/shutdown`, `GET|PUT /api/v1/memory/<seg>/<ofs>/<len>` (guest memory read/write — a good live debugger). Swagger at `/api.html`.
- **Guest DOS:** MS-DOS 3.30 on C: (`/dos/322-raw.img`, converted from the user's `322.vhd`), mounted `-t hdd -fs none -chs 64,2,40` then `boot -l c`. Source media: `/Users/andrew/Downloads/Microsoft MS-DOS 3.30 (5.25)/`.
- **Standard boot sequence:** start stack → `dostype "mount c /dos/322-raw.img -t hdd -fs none -chs 64,2,40"` → `dostype "mount a /dos/markit35.DSK -t floppy"` → `dostype "boot -l c"` → wait ~25 s → confirm with the **PNG frame**, not `/video/text`.
- **Reboot cycle:** shutdown endpoint → wait ~8 s → `container exec -d dosbox-test /root/start-stack.sh` → wait for the token to reappear (10–40 s) → re-mount → boot.

### Helper scripts (in the container, part of the dev-ready snapshot)
- `/root/start-stack.sh` — idempotent: clears stale X11 locks, starts Xvfb + dosbox-automation + x11vnc. Run **only when the DOS GUI stack is needed** (GPU).
- `/root/dostype.py "cmd"` — types a line **and appends Enter** via REST. Never hand-roll curl JSON with backslashes (invalid JSON is silently dropped).
- `/root/doskey.py <key>…` — raw key events, **no Enter** — the tool for menus and hotkeys. Names: `enter esc tab up down left right back del ins home end pgup pgdn f1 f2 f10 a-z 0-9 . \ / - _`, combos `shift+tab ctrl+c alt+f`. **Unknown names exit silently sending nothing** (`pagedown` is invalid — use `pgdn`).
- `/root/doslowsype.py "<text>" <cps>` — controlled typing rate (10 cps = no drops; 30 cps drops keys).
- `/root/screen.sh` — current 80×25 screen text.

### Container / DOSBox gotchas (all hit and worked around)
1. **GNU `tar` is broken under Rosetta-in-container** (ENOSYS). Extract with Python `tarfile` (`filter="fully_trusted"`) or on the host. `apt`/coreutils/Python are fine.
2. **Webserver binds `127.0.0.1`** by default → set `webserver_bind_address = 0.0.0.0` **and** `webserver_allow_remote = on` in `[webserver]`.
3. **`container commit`/`container export` are BROKEN** here (the exporter chokes on the sparse 550 GB `rootfs.ext4`). Use the COW-clone file swap instead.
4. **REST requests must carry `Host: localhost`** — the container IP, name, or `127.0.0.1:8386` returns `Forbidden`.
5. **The API token is regenerated on every DOSBox start** — re-read it after restarting.
6. **Stale X11 locks persist** in `/tmp` across container stops; `start-stack.sh` clears `/tmp/.X99-lock` and `/tmp/.X11-unix/X99` first.
7. **After `container start` only `sleep infinity` runs** — start the GUI stack explicitly, and only when needed.
   - `start-stack.sh` can falsely report "stack already running" when only **zombie** dosbox processes remain (PID 1 is `sleep`, which never reaps). Check `ps -eo pid,stat,comm | grep -w dosbox | grep -v Z`; if none are live, start DOSBox directly. **Never two DOSBox instances** (symptoms: `Unauthorized`, empty API replies). Clean up with `pkill -9 -x dosbox` — **never `-f`**, which kills your own exec session.
8. **`container stop` prints a spurious `options.json` error** but does stop; verify with `container list`. There is **no `container ps`/`status`** subcommand.
9. **`container exec -i` is REQUIRED when piping a file in**, or the destination comes out empty.
10. **Frame captures via `container exec … cat f.png > local.png` get banner junk prepended** — strip everything before the `\x89PNG` magic bytes.
11. **Boot can stall at "Booting from drive C…"** on the first try after a fresh stack start; clean shutdown → start-stack → mount → boot fixes it. Confirm with the PNG frame.
12. **Test binaries need 8.3 names** on DOS 3.3; use ≤8-char stems or the exact `~1` short name.
13. **Input API returns HTTP 409** if input is sent too soon after the previous input — `sleep 1` between calls or retry.
14. **`dostype.py` always appends Enter**, which is dangerous in menus (the Enter executes the highlighted item — default "New" wipes the document). Use `doskey.py` for single keys.
15. **A pager left open swallows your next typed command** (e.g. after a help command). If a command looks "eaten", it never ran — send a key to clear the pager, then re-issue it.
16. **A: is fine for READING but writes are ERRATIC, not reliably write-protected** — a probe write once landed on the mounted image and survived onto the user's hand-test floppy. Never write to A: in tests; use C:.
17. **`POST /api/v1/drive/swap {"drive":"A","image":"/abs/path"}` mounts or swaps a drive image** without a reboot.
18. **An empty B: with A: unmounted causes an infinite "Insert diskette… strike any key" loop** — only recoverable by rebooting DOSBox. Never switch to an absent drive in a script.
19. **Adapter switching for the emulator:** append a `[dos]` section with `machine=cga|hercules|svga_s3` to the conf (no `[dos]` section exists by default — back it up first, restore when done). Backup at `/root/dosbox-conf-backup.txt`. This is the **container's** DOSBox conf, not any 86Box VM's config.
21. **`GET /api/v1/video/frame` returns JPEG, not PNG** (starts `FF D8 FF E0` JFIF). The old "strip everything before the `\x89PNG` magic" recipe therefore produced a 1-byte file — save it as `.jpg` and upscale that instead.
22. **`GET /api/v1/video/text` (and `/root/screen.sh`) show nothing while the app is running** — the app writes directly to the video segment, so read the **frame** for in-app state and the text API only at the DOS prompt. `screen.sh` is a **bash** script: call it as `bash /root/screen.sh`.
23. **`POST /api/v1/input/*` returns 409 while a previous burst is still draining** — and a rejected keystroke is *silently lost*, which looks exactly like "the guest ignored my key". Wait 10 s, re-send, then confirm on screen that it landed.
24. **CORRECTION, same day — injected keys DO reach the running app.** Re-tested with plain `markit sample.md`: `esc` exited it cleanly and the text API then showed the `A>` prompt. The "Esc and F1 ignored" observation above was the app **frozen inside a test-only exit probe**, not input failing — the cause was the app, not the harness. **The container is a valid fast loop for driving the TUI** — *but only with delivery-checked keystrokes, see gotcha 26.* It also means the earlier `MT16`/`MT17` "no output" was the app hanging, not lost keystrokes.
25. **Headless DOSBox's CON device fails.** A program that `WriteLn`s to stdout dies after roughly a dozen lines with **`General Failure error reading device CON` / `Abort, Retry, Ignore, Fail?`** and then waits for a key. **Probe programs must log to a FILE on C:, not stdout** — `Rewrite`/`Append` + `WriteLn` + `Close` per line (append-mode, close every line) is reliable and readable host-side with `mtype`. This also means "stdout of a short-lived .EXE is visible at the prompt" is **only true for short output**.
26. **The input API lies: it returns `200 {"events_scheduled":N}` and silently drops the keystroke.** Observed ~50% drop rate even with 2–3 s between calls; a modifier combo (`alt+<letter>`) reliably wedges it into persistent **409**. **Never assume a key landed.** Verify delivery by reading the **BIOS keyboard-buffer head at `0040:001A`** before and after — if it did not advance, the guest never received the key. Working helper: `scratchpad/tu/ks.py` in the container (`python3 /root/ks.py <key>`, retries 3× and reports `DELIVERED`/`dropped`).
27. **`0040:001A` head/tail is also the hang detector.** head advanced + tail caught up → the app consumed the key. **head frozen across retries → the guest is wedged** (a hung app never services the keyboard controller, so the BIOS cannot enqueue anything new). This is how the export hang was confirmed, and it is far more reliable than reading the screen. **A wedged guest swallows typed commands into the hung app, not `COMMAND.COM`** — so a "successful" relaunch may just be the old frozen screen. Reboot before every test run.
28. **`GET /api/v1/memory/<seg>/<ofs>/<len>` returns RAW bytes and accepts hex (`0xB800/0/4000`) or decimal.** Reading the video page turns the container into a **text-mode terminal — no screenshots, no GPU, no vision calls**: read 4000 bytes from `0xB800` (colour) or `0xB000` (mono) and take every even byte. Working dumper: `scratchpad/tu/vdump.py` in the container (`python3 /tmp/vdump.py 0xB800`). This supersedes frame capture for reading app state; keep `screencapture` for the real VM.
29. **`POST /api/v1/drive/swap {"drive":"A","image":"/abs/path"}` swaps A:'s image at RUNTIME.** Put throwaway test binaries on a fresh 1.44 MB image and swap it in — that removes the whole shutdown → `dd`/`mcopy` → `dd` → restart cycle for probe iteration (which costs ~90 s per run). Only the *image being swapped in* must not be open in the emulator.
30. **`kill -9` on a dead DOSBox leaves an unreaped **ZOMBIE** (PID 1 is `sleep`, which never reaps) that still shows a high `%CPU` in `ps`.** It cannot be killed and is harmless, but it looks exactly like a second live instance. **Always check `ps -eo pid,stat,comm | grep -w dosbox | grep -v Z`** and expect zombie rows.
31. **⚠ Do NOT hand-roll INT 21h AH=36H (free disk space) through `Intr()` on this stack — the numbers come back wrong.** Measured (probe4, DOS 3.3): on a 360 KB disk with **8,192 B free** it returned `CX=512 BX=2790 DX=2847`, whose product is **−228,084,736**; for a non-existent D: it returned the same values as A: instead of `AX=FFFF`. A hand-rolled `LongInt(CX)*LongInt(BX)*LongInt(DX)` therefore produced a **negative** free-space count, which silently disabled the export free-space pre-flight (the guard skips the check when `free < 0`, the invalid-drive case) and the export ran into a full disk. **Use the RTL's `DiskFree` (system unit, no SysUtils) — it measured the tight disk correctly.** Two traps: `DiskFree` takes a **Byte drive NUMBER where 0 = default, 1 = A:, 2 = B:** (our internal 0-based number is `d + 1`), and it returns **−1** for an unknown drive. Generalise: on 16-bit, prefer the RTL over hand-rolled register arithmetic, and never trust a product of three 16-bit registers.
32. **A write that hits a full disk on DOS 3.3 produces DOS's own critical-error prompt — `Abort, Retry, Fail?` — drawn over the app's screen, and the app then waits for a key.** The app installs **no INT 24h handler** (and "no interrupt hooking in this app" is a locked decision), so this is exactly why the export must **pre-flight free space instead of handling the error afterwards**: DOS 3.3 has no "disk full" INT 21h error code to catch (MS-DOS 3.3 PG Table 1.15 lists 1..35, 36..49 "Reserved"; code 39 = insufficient disk space is DOS 4.0+ extended-error only).
20. **This DOSBox does not reproduce real adapter rendering faithfully — treat it as unreliable for display work and trust the real 86Box VM as ground truth.** Measured here: colour mode 3 renders attribute nibbles swapped vs. the standard convention under the default machine type, but rendered both swapped *and* unswapped bytes identically under `machine=cga`; mode-7 reverse video renders on `svga_s3` but not on `machine=hercules`. **Never "fix" display attributes to look right in this DOSBox** — that has broken real hardware before. Frame is 720×400; `?mode=raw` gives the native framebuffer, `rendered` the post-shader image.

### Snapshot / revert (PROVEN)
- State dir: `~/Library/Application Support/com.apple.container/containers/dosbox-test/`, key file **`rootfs.ext4`**.
- **Snapshot:** stop the container, then `cp -c …/rootfs.ext4 <local-backup>/rootfs.ext4` (instant; same APFS volume; **never Dropbox**).
- **Revert:** `container stop` → `rm` + `cp -c` the snapshot back → `container start` → start the stack only if the GUI is needed.
- **Snapshots:** `~/markit-dos33-snapshot/` (clean baseline, no toolchain) and `~/markit-dos33-devready/` (**use this for normal reverts** — baseline + FPC cross-compiler + mtools + helper scripts). **Both predate recent work:** reverting loses the current `/root/tui` sources and helpers — always re-stage sources from the repo after a revert.
- A reproducible in-repo Dockerfile baseline is still worth adding; the COW-clone is the quick ad-hoc checkpoint.

## 86Box agent loop — THE TESTED PROCEDURE (2026-11-30). Follow it verbatim; do NOT re-derive it.
**The VM set belongs to the user and gets changed — no current VM names are recorded here on purpose.** Never assume a VM name, CPU class, RAM size, guest DOS version, display adapter, or which guest drive letter holds the scratch floppy: **ask the user which VMs are available for the task**, then confirm the drive letters in-guest (`dir b:` etc.) before relying on them. Config lives at `~/Library/Application Support/86Box/Virtual Machines/<name>/86box.cfg` — **read-only, never edit** (see the ban at the top).
- **Relaunch (MUST include `--nohook`; substitute the VM the user names for you):**
  `open -n -a 86Box --args --vmpath "/Users/andrew/Library/Application Support/86Box/Virtual Machines/<vmname>" --vmname <vmname> --nohook --noconfirm`
- **`--nohook` is mandatory:** without it the VM window lives on another Space and cannot be captured at all. It has nothing to do with input — input always needs the process frontmost (Step 4).
- **Kill only our VM:** `kill -9 <vmpid>` (SIGTERM is ignored). Find it with `pgrep -fl "vmname <vmname>"` (list first, confirm it is one of ours, then kill that pid). The 86Box manager process must stay alive, and the user's other VMs must not be touched.
### Step 1 — start the VM and get its pid
```
open -n -a 86Box --args --vmpath "$HOME/Library/Application Support/86Box/Virtual Machines/<vm>" --vmname <vm> --nohook --noconfirm
sleep 8; pgrep -fl "vmname <vm>"          # -> <vmpid>; DOS prompt appears ~25-40 s after launch
```
- **Kill only our VM:** `kill -9 <vmpid>` (SIGTERM is ignored). `pgrep -fl "MacOS/86Box"` first — every VM is its own process and **the user's own VMs are in that same list**. Never kill the 86Box manager (the process with no `--vmpath`) and never a VM the user did not assign.

### Step 2 — find the window rectangle (no special permission needed)
`CGWindowListCopyWindowInfo` works from any process, so one tiny local tool is enough — compile it into the **scratchpad** once per session:
```swift
// rect.swift —  xcrun swiftc -O -o rect rect.swift   then:  ./rect <vmpid>
import CoreGraphics
import Foundation
let pid = Int(CommandLine.arguments[1]) ?? -1
let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
let live = Set((CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [])
    .compactMap { $0[kCGWindowNumber as String] as? Int })
var best = ""; var area = 0.0
for w in all where ((w[kCGWindowOwnerPID as String] as? Int) ?? -1) == pid {
    let b = (w[kCGWindowBounds as String] as? [String: Any]) ?? [:]
    let ww = (b["Width"] as? Double) ?? 0, hh = (b["Height"] as? Double) ?? 0
    if ww * hh > area && hh > 150 {
        area = ww * hh
        best = "RECT=\(Int((b["X"] as? Double) ?? 0)),\(Int((b["Y"] as? Double) ?? 0)),\(Int(ww)),\(Int(hh)) id=\((w[kCGWindowNumber as String] as? Int) ?? -1) onscreen=\(live.contains((w[kCGWindowNumber as String] as? Int) ?? -1))"
    }
}
print(best.isEmpty ? "NOWINDOW" : best)
```
- **`onscreen=true` is the pre-check for everything.** If it is `false`, the window is not on the active Space (the user is in a full-screen app) and **no capture can show live content** — say so and stop, instead of trying capture tricks.

### Step 3 — read the screen: region capture, then upscale 4×
```
screencapture -x -R<x,y,w,h> shot.png                     # LIVE capture. Always -R, never -l.
```
Then upscale before reading (this is the step that makes the text easy to read — do it, don't ask the user for a bigger window):
- best: `run_python` with `stage_files: [shot.png]`, `Image.open("/inputs/shot.png")`, crop the chrome (`top ≈ 0.185 × height`), `resize((w*4, h*4), Image.NEAREST)`, save to `/outputs/`.
- quick: `sips -z <h*4> <w*4> shot.png --out big.png` (bilinear — still readable).
- **Verified at the user's current window size** (320×283 pt window → 640×566 px capture, i.e. the emulator *downscales* 720→640): a 4× nearest-neighbour upscale is comfortably readable — a full `dir a:` listing (filenames, sizes, dates, `7 File(s)  798208 bytes free`) was read off it correctly. **Do not ask the user to resize or move the window.**
- ⛔ **`screencapture -l<windowID>` is BANNED.** It returns a **stale, frozen frame** whenever the window is off the active Space or covered — it produced byte-identical "screenshots" while the guest was actively typing, and cost most of two sessions. `CGWindowListCreateImage` is always nil on this macOS; ScreenCaptureKit is unreachable from a snippet runner. There is no occlusion-proof capture path.
- When in doubt, read the window **title bar** in the image: the user's own VM windows can sit exactly on top of ours, and a region capture then shows *their* VM.
- `sips -c h w --cropOffset y x` silently does nothing if the crop touches the image's bottom edge — re-check `pixelHeight`.

### Step 4 — type into the guest: System Events, process frontmost, ONE CHARACTER AT A TIME
```
osascript <<'EOF'
tell application "System Events"
  tell (first process whose unix id is <vmpid>)
    set frontmost to true
    delay 0.5
    repeat with c in (characters of "a:memprobe")
      keystroke (c as text)
      delay 0.25
    end repeat
    key code 36                    -- Enter
  end tell
end tell
EOF
```
- **This is the only input path that works.** It activates 86Box for the duration of the burst, so **tell the user not to type elsewhere while a run is in progress** and keep runs to a few minutes. Re-issue `set frontmost to true` at the start of each burst.
- **One character at a time, ~0.25 s apart.** A single `keystroke "type config.sys"` arrived as `tygsys` — the 8088 keyboard ring overflows and characters are silently dropped. Short strings (<10 chars) survive, which is why some tests appeared to work.
- **Shifted characters are fine here:** `keystroke "dir a:"` delivered the colon correctly and the command ran. (`>` for redirection is expected to behave the same but has not been re-confirmed since this was established.)
- Enter = `key code 36`; wait 1.5–3 s after Enter before capturing. Alt combos: `keystroke "f" using option down`; arrows 123–126; F-keys f1=122, f10=109.
- **⛔ `keystroke` with a DIGIT or `.` is silently wrong.** `keystroke "1"` arrives as a **keypad** key, which with NumLock off the guest reads as End/PgDn; the ring overflow then eats neighbouring characters too. Proven the hard way: `mk16p sample.md` landed as **`mkrp samplemd`**. Use explicit ANSI key codes for those characters and `keystroke` for everything else: `0`=29 `1`=18 `2`=19 `3`=20 `4`=21 `5`=23 `6`=22 `7`=26 `8`=28 `9`=25 `.`=47. (Working typer: `scratchpad/tu/ty.sh <vmpid> <text> enter|noenter`; Alt+letter: `altkey.sh <vmpid> <letter>`; capture: `cap.sh <vmpid> <out>`.)
- **Read before you write.** Type the line *without* Enter, capture, confirm the echo is character-for-character correct, **then** send Enter. A wrong line typed with Enter appended runs garbage in the guest and can write to a disk.
- **One line per burst.** Between bursts, look at the screen. If a keystroke does not appear, do not send more — re-activate and re-check, because the extras are going somewhere else on the user's machine.

### Step 5 — DEAD ENDS. Do not spend a single call on any of these (all re-tested 2026-11-30)
- **`AXUIElementPostKeyboardEvent`** — including the "focus-free keystrokes" recipe via Xcode `RunCodeSnippet` + `dlsym`: **returns 0 and delivers nothing.** The earlier note claiming it was "proven (`echo hello` landed)" was **wrong** — that keystroke was a *delayed* System Events delivery from an earlier test. Re-tested twice on a fresh VM: `SENT 7 errs=0`, screen unchanged, both with and without the VM frontmost.
- **`CGEvent.postToPid`** — does not deliver.
- **A locally compiled helper posting AX** — `kAXErrorAPIDisabled` (-25202): only Xcode's runner is Accessibility-trusted. (And the AX API does not work here anyway, above.)
- **`AXRaise` / raising the window** — activates the app (steals focus) and still does not fix capture.
- **Xcode MCP is no longer part of this loop at all** (capture is `screencapture`, rect is a local tool, input is System Events). If another task needs it: `XcodeOpenWorkspace`'s argument is `path`; `RunCodeSnippet` **requires** `workspaceIdentifier`; the bridge must be a **direct child of the shell command** (calling it from a helper script breaks agent approval); and its preview service dies intermittently (`Preview service no longer running`, `mcpbench crashed`) — never build the VM loop on it.
- **Swift + AX memory rule (this caused a SIGTRAP):** bind the element first — `let app = AXUIElementCreateApplication(pid)` then `Unmanaged.passUnretained(app).toOpaque()`. Inlining it lets ARC release the object and the next AX call traps in `_AXUIElementValidate`.
- **Do not compare frames by md5 to detect change** — the blinking cursor rewrites the frame. View the PNG.

### Step 6 — guest-side facts that cost time
- **`a:prog` does NOT change the default drive** — the drive letter applies to the program name only, so a relative file argument still resolves against C:. That produced a misleading `Runtime error 2` (file not found) in a probe that was otherwise fine. Either send `a:` Enter first, or pass a fully qualified path.
- Diagnostic programs (`MEMPROBE.COM`, `TICKWAIT.COM`, `CPUSPEED.COM`) live on the **scratch floppy**, so from `C:\>` they must be run as **`a:memprobe`** — bare `memprobe` gives `Bad command or file name`. Confirm contents with `dir a:` first. **`MEMPROBE.COM` on the current scratch floppy is a keyboard-ring diagnostic, NOT a RAM probe** — it prints `MEMPROBE2 keyboard ring pointers on 0040:` and then swallows input for ~5 s; it once supplied a bogus "free RAM" reading. Do not run it expecting memory numbers.
- **The scratch floppy `mktest.DSK` is nearly full (~26 KB free).** Put new test binaries on a **separate** 1.44 MB image instead of deleting anything: in the container, `dd if=/dev/zero of=/dos/mt.DSK bs=1474560 count=1 && mformat -i /dos/mt.DSK -f 1440 -v MTTEST ::` then `mcopy` onto it, and mount/swap that. `/dos/mt.DSK` already holds `MT16.EXE`/`MT17.EXE` + `SAMPLE.MD`.
- **A program that prints and exits is worth more than a program that waits for a key**: in the container, injected keys do not reach an app's own key loop, but stdout of a short-lived `.EXE` is visible at the prompt. Prefer probes that measure, print, and return.
- DOS 3.3 has **no `MEM` command**; `dir /p` and `more` swallow injected keystrokes — use plain `dir`.
- The floppy image **cannot be hot-updated while a VM is running**: kill VM → `mcopy` → relaunch. Never `mcopy` into an image a VM has open.

- **Harness input rules — do NOT chase these as app bugs:**
  - **Type slowly.** ~0.3 s per character and 1.5–2.5 s after Enter; instant injection floods the guest's small keyboard buffer and commands replay.
  - **A bare Alt must be a HOLD:** `key down 58`, hold ~1.2–1.5 s, `key up 58`. An instant `key code 58` lands only sporadically — which can misleadingly look like "the harness can't press Alt at all". It can. `keystroke "f" using option down` (Alt+F) is reliable; arrows (123–126) and Enter (36) arrive fine.
  - **`keystroke "1"`/`"3"` etc. arrive as KEYPAD keys** — with NumLock off the guest sees End/PgDn, not digits. Main-row digits need explicit `key code`s (1=`18`, 2=`19`, 3=`20`). This explains old "cursor jumping around" reports.
  - `Ctrl-C` does **not** terminate a guest app.
  - **Do not compare frames by md5 to detect change** — the blinking cursor rewrites the frame constantly. View the PNG instead.
- **Timing expectations:** VM relaunch → prompt ~30 s; **launching the app from the scratch floppy ~14 s** — don't screenshot before ~12 s or you'll conclude it hung. A `/B` benchmark run takes ~60 s. **These are upper bounds to poll against in 10 s increments (see the wait protocol at the top), never a licence to sleep for minutes.**
- **⚠ The floppy image CANNOT be hot-updated while a VM is running** — 86Box caches the directory at open, so a host-side `mcopy` is invisible in-guest. Always **kill the VM → mcopy → relaunch**, and never `mcopy` into an image any VM has open (including the deploy image).
- **Never write or re-encode a VM disk.** A `qemu-img` raw→vpc round-trip once changed a disk's container geometry and 86Box refused the disk. **No VPC round-trips, ever.** Deliver test builds on the **scratch floppy** (`mktest.DSK`, 1.44 MB FAT12: `mcopy` the fresh binary + `SAMPLE.MD` onto it) so no VM disk is ever touched. If repairing or replacing a VM disk ever looks necessary, **stop and ask the user** — VM disks and their backups are the user's to manage.
- **A tiny standalone probe program that reports through BIOS teletype output is far faster than app-level guessing** when display detection goes wrong — it is readable in any mode on any adapter, where direct framebuffer writes are invisible. Prototype kept at `scratchpad/tu/vmdiag.pas` (re-stage into the container, build small-model).
- **What this loop has proven:** the CGA black screen (fixed and verified), the bare-Alt menu behaviour (verified at build 16), plain Save writing correct bytes to B:, clean exit restoring a normal prompt, correct rendering on CGA/EGA/mono, and that the harness — not the app — was responsible for two earlier "bugs" (bare Alt, keypad digits).

### Still open (harness)
1. **How to measure free RAM with the app loaded — SOLVED, use this.** DOS 3.3 is single-tasking, so you cannot run a probe *beside* the app. Instead put the probe **inside a test-only copy of the app**: capture `MemAvail`/`MaxAvail` into globals at the points of interest (first line of `main`, after load, at peak), then in `ExitApp` — after the video mode is restored and the cursor is at 1,1 — `WriteLn` them. The RTL prints them straight to the prompt and they read fine off a screenshot. **Verified working**: build 16 reported `MKMEM 381836 381836 374176 368132` on the 8088/CGA VM. ⚠ Two traps: (a) `MemAvail` at exit measures *retained* memory, not peak — capture a peak value separately; (b) **lazily-initialised structures never run** — the entity table is built on the first entity lookup and `sample.md` contains no named entities, so loading it moves only ~7.7 KB. Force the path deliberately (parse a string containing `&amp;` etc.) or the measurement proves nothing.
2. **`>` redirection through the harness** is expected to work now that Shift is proven (Step 4) but has not been re-confirmed since.
3. **No occlusion-proof capture exists.** The only defence is the `onscreen=true` pre-check in Step 2 — use it *before* typing anything, and tell the user rather than working blind.

### Symbolising a DOS crash address (PROVEN 2026-11-30 — use this instead of guessing)
A DOS crash line is `Runtime error N at $SSSS:OOOO` plus a stack trace. To turn those into functions:
1. Rebuild the **exact** crashing binary with **`-Xm`** (verify the output size matches byte-for-byte — that proves the map belongs to that binary).
2. Parse the map's symbol table (`SEG:OFF  name` lines, after the section table). The map's segments are link-time; the loader relocates by **whole paragraphs**, so **the offset inside a segment is preserved** and only the segment number shifts by a constant.
3. The trace gives you two different segments; find the pair of map segments whose difference equals the difference of the two runtime segments — that fixes the delta and identifies both segments unambiguously.
4. Worked example (build 16, `Runtime error 217 at $2820:2AEF`): the only pair with the right delta was `18B1`/`1120`, resolving to `SYSTEM_$$_DOUNHANDLEDEXCEPTION` (+0x85) ← `fpc_reraise` (+0x20) ← `_main` (+0x5E2), i.e. **an exception escaping `main` uncaught** — which is what it turned out to be.
**Runtime error 217 = unhandled exception.** `try..finally` does NOT catch; only `try..except` does.

## Binary composition + performance (MEASURED 2026-11-29, build 16 — use this instead of guessing)
**Reproduce (no guest needed, ~40 s):** compile with **`-Xm`** to emit a link map, then aggregate by unit/segment. (`-vmm` is not a valid option on this compiler.) In the map, CODE sections list size/owner on the *following* line while RODATA/DATA/BSS put them on the *same* line — parse both or totals come out wrong.

| unit | CODE | DATA(+RODATA) | BSS | STACK |
|---|---|---|---|---|
| `cmark.pas` (engine) | **59,482** | **34,370** | 13 | — |
| `markit.pas` (TUI app) | **30,603** | 3,016 | 12,340 | 16,384 |
| `cmarkutil.pas` | 8,762 | 11,642 | — | — |
| FPC `system.a` (RTL) | **38,945** | 874 | 1,990 | — |
| FPC `dos.a` / `objpas` / `strings` | 1,703 | — | 22 | — |
| **segment totals** | **139,495** | **49,902** | 14,365 | 16,384 |

- **The engine is 43% of the code and the FPC RTL is 28% — the runtime is bigger than the entire TUI app.** The RTL mass is long-string handling, the heap manager, and exception tables, driven by our use of `string` everywhere and `try/except`. That, not features, is the main lever left.
- **92% of the data segment (46,012 of 49,902 B) is the engine's constant tables** (`entities.inc`, `casefold.inc`, `punctsym.inc`) — the price of 652/652 compliance. The user explicitly chose to **keep** them (−42 KB available, declined).
- **Static RAM footprint ≈ 220 KB** (code + data + BSS + 16 KB stack) plus heap and document buffer. The **16 KB stack is 7%** of the resident image and is shrinkable with `{$M}`.
- **Cost of the `/P` telemetry + `/B` bench diagnostics: 2,514 B** (measured: 198,240 → 195,726 with them stripped) — 1.3% of the file, cheap enough to keep, and **not** the cause of the growth.
- **Largest app functions:** `_main` 1,515 · `DrawStatusBar` 1,398 · `RenderAll` 1,394 · `ListBrowserDir` 1,262 · `DrawBrowser` 1,054 · `LoadFile` 879 · `ExportHTML` 793 · `RunBench` 705.
- **Bench on an agent VM (build 16, `/B`, ms; the VM set has since changed, so re-baseline on a current VM before comparing anything):** `tp11.3 ch135.4 fs67.2 cpu2475 fu217.8 ta197.7 bt2746` — `tp` typing path, `ch` full chrome redraw (menu open/close), `fs` full-screen video write, `fu` worst case, `ta` all visible rows rebuilt (scroll/load), `bt` boot→first paint, `cpu` a fixed 50k-add loop.
- **⚠ Tick-based timings are machine-relative.** The bench counts the emulated timer, so it measures what *that machine* costs and is immune to host slowdown. Compare figures **only** against other runs on the same machine. **Never divide one machine's figure by an *assumed* figure for another machine to conclude "N× slower"** — the `cpu` baseline comment in `RunBench` is an unverified guess and no baseline has ever been measured on real hardware here. The user reports build 16 feels much less laggy than build 9.
- Remaining hot spots: `ch` 135 ms and `ta` 198 ms on the agent VM; typing is 11.3 ms.

## Compile recipes (PROVEN — use exactly these)
**Full app DOS build (LARGE model):**
```
cd /root/tui   # markit.pas + cmark.pas + cmarkutil.pas + entities.inc + casefold.inc + punctsym.inc
rm -f cmark.ppu cmark.a cmarkutil.ppu cmarkutil.a markit.a markit-large.exe
/root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl-console \
  -Fu/root/tui -o/root/tui/markit-large.exe /root/tui/markit.pas
echo "COMPILE_EXIT=${PIPESTATUS[0]}"   # MUST verify 0 — `tail` in a pipe hides the real exit code
```
- **`-WmLarge` is locked** (small model overflows the 64 KB code limit). `-CX -XX` smartlink required.
- **Optimisation flags:** `-O2 -Os` = **−8,296 B** on build 16 (measured, fresh dir). It is **in the build 17 test binary** (user approved implementing that audit item) but **has NOT been validated in a VM yet** — until it is, the shipped/deployed recipe stays `-Tmsdos -WmLarge -CX -XX` exactly as above. `-O3 -Os` −8,312 B; `-Os` alone −32 B; `-Xs` = 0 (no symbol table in a DOS EXE).
- **⚠ Compile every variant in a FRESH directory.** Reusing a directory with `.ppu`/`.o` files silently links units built with different options and produces fake numbers (a bogus −7,256 B happened twice). Proof of a real rebuild: the log shows `Compiling …/cmark.pas` and ~8,100 lines.
- **⚠ DGROUP has a hard 64 KB ceiling** and this app is close to it: build 16 = **64,342/65,536** (headroom 1,194 B), build 17 = **59,006/65,536** (headroom 6,530 B). A data-segment growth fails as `Data segment "DGROUP" too large (exceeds 64k by N bytes)`. Check headroom after any change that adds static data. (TDE hits the same wall — its makefile documents it.)
- **Always re-stage the source before compiling:** `container exec -i dosbox-test bash -c 'cat > /root/tui/FILE' < <local file>` (the `-i` is required). **Re-stage + recompile + redeploy to C: before every guest test** — stale binaries have caused misdiagnosis.
- `/root/tui/` also holds leftover diagnostic programs from earlier debugging — harmless clutter, safe to delete.

**Native CommonMark compliance test (on the Mac, native FPC):** run from a **clean scratch dir with absolute paths**:
```
mkdir /tmp/cm_check && cd /tmp/cm_check
fpc -Fu<abs-core> -Fu<abs-tests> -FE/tmp/cm_check <abs>/tests/cm_test.pas && ./cm_test   # expect: Compliance: 100% (652/652)
```
- **A stale `cmark.ppu` in any `-Fu` dir is silently picked up and compiles against the OLD unit, faking failures.** Clean scratch dir + absolute paths avoids it.
- Harness: `tests/cm_test.pas` + `tests/spec_data.inc` + `tests/spec.txt` (652 cases). `build/fail_baseline.txt` = the original 147-failure baseline.

## Decisions (locked)
- **Engine:** Free Pascal, one codebase → DOS + Win32 (+ retro ports). DOS build is framework-free (no LCL) with smartlinking. Fallbacks if FPC/DOS becomes unworkable: Open Watcom (V2 fork), TCC, NASM.
- **Memory model: LARGE — LOCKED** (supersedes an earlier "MEDIUM"). Small is impossible (engine code exceeds the 64 KB limit). Don't "simplify" back without re-measuring and re-verifying.
- **Display strategy: adapter-aware, hardware-truth first, verified on real CGA / EGA / mono.** Detection is runtime, the mode is verified after being set, and the original mode is restored on exit. `/M` and `/C` force either path. **All adapters use the white-on-black look** — the user chose this on 2026-11-29; alternate palettes belong to a future Options menu, which the user will not open until the bug list is clear.
- **No interrupt hooking in this app.** A past attempt to hook a hardware interrupt wedged input entirely and was removed; a bad hook chain fails as "renders fine, ignores all input".
- **Menu contract (user-approved, EDIT-style, verified on real hardware):** bare **Alt arms the menu bar**; left/right move between menus; down/Enter opens; Esc backs out; Alt again disarms. `Alt+F`/`Alt+H` open menus, `Alt+<hotkey>` executes, `F10` remains a fallback.
- **Export contract (user-approved 2026-11-30, build 19):** export **always** asks where to write — the browser opens on the document's own drive/directory with the derived `.html` name pre-filled and editable (it used to silently write `file.html` next to a named document). Before creating anything it **pre-flights free space** (`need = 2 × document + 2048`) and refuses with a clear message; on **any** failure it **erases the file it created**, so a failed export never leaves a 0-byte or truncated file behind. Failure messages name the reason: cannot create file / not enough space on disk / write error <code> / the exception class name.
- **Markdown default for 1.0: CommonMark only.** Other flavours (GFM, Gruber, MultiMarkdown, Pandoc) come in later releases as user-selectable options.
- **Windows binary:** single 32-bit Win32 ANSI, Win95 API subset → runs 95/98/ME/2000/XP and modern 64-bit via WOW64; optional Unicode path later.
- **Config:** `.ini` on both platforms (portable, no registry) — working dir, flavour, shortcuts.
- **Encoding:** UTF-8 internally and on disk, no BOM, no editor fingerprints; convert to the platform code page only at the display/input boundary. **Line endings:** detect on open, preserve dominant style on save, new files LF, `.ini` override.
- **Spellcheck:** one shared FPC compact-dictionary engine (compact hash to flag + Levenshtein suggestions), data from **ESDB** (github.com/en-wl/wordlist), shipped as a **separate file**; DOS = on-demand small dictionary, Windows = live debounced squiggles. Skip Hunspell.
- **Features for v1:** undo/redo (depth TBD — measure per-step RAM/perf first), find/replace, multi-file/tabs (Win), soft/hard wrap.
- **Max doc size:** dynamic, sized to available RAM, with a graceful "too large" message and caught allocation failures. ~256 KB (DOS) / ~4–8 MB (Win) are expectations, not caps.
- **License:** MIT. Bundled components keep their own licences (ESDB MIT-like, attribution).
- **`rules.md` is the master handoff (the Dropbox copy is exclusive); compaction handoffs are ephemeral.**

## Key constraints & references
- **Usable DOS RAM is the #1 constraint** (~580–600 KB on a loaded system). [context](https://techdigestor.com/dos-development-in-the-early-days-what-it-was-actually-like-to-ship-software-on-640kb/)
- **App size ceiling: 512 KB hard**, must fit one 1.44 MB floppy. [FPC size guidance](https://wiki.freepascal.org/Size_Matters)
- **Toolchain:** DOS via `ppcross8086` inside the container (keeps the Mac clean); Windows via native FPC Win32. [FPC DOS](https://wiki.freepascal.org/DOS) · [dosbox-automation docs](https://www.dosbox-automation.org/0.85.1/automation/overview/index.html)
- **ESDB dictionary:** sizes 35/50/**60 (default, vetted)**/70; dialect codes A=US, B=GB-ise, Z=GB-ize, C=CA, D=AU. Build-time tooling is Python+SQLite but must **not** ship. [repo](https://github.com/en-wl/wordlist)
- **Novelty:** no full WYSIWYG Markdown editor exists for real DOS/Win95. Closest references: QBASDOWN (DOS converter, public domain), mdperfect (modern dual-view TUI — interaction reference).

## 📋 Approved, NOT yet implemented (green-lit — do these in this order, one at a time)
Things the user has said yes to but which must wait for their precondition. **Do not start one until its precondition is met, and do not bundle them with unrelated work.**
1. **Export progress indicator (a status "window" with a progress bar / percentage).** Approved in principle 2026-11-30, explicitly deferred until **HTML export actually works**. Cost/benefit already assessed: export is a single pass over a document that already fits in conventional RAM, there is **no measured slow phase**, and while the engine bug is live a progress bar would simply sit at 0% forever — so it was NOT built. **Minimum viable version: a `StatusMsg := 'Exporting…'` before the render and a flush, which is nearly free.** Build a real bar only if measurement shows a multi-second phase *after* the engine is fixed.
2. **Save-location / filename dialog for export** — ✅ **DONE in build 19** (kept here so the history is visible): export always opens the browser, pre-filled with the derived `.html` name on the document's own drive/directory.
3. **Disk-full / write-error handling** — ✅ **DONE in build 19**: free-space pre-flight before anything is created, specific messages, and the partial file is erased so a failed export never leaves a 0-byte or truncated file. **Known residual:** on DOS 3.3 a full disk that the pre-flight somehow misses surfaces as DOS's own `Abort, Retry, Fail?` prompt (the app installs no INT 24h handler). See gotcha 32 before deciding to add one — and remember "no interrupt hooking in this app".
4. **Options menu** (colour schemes and the other deferred features) — the user will not open it until the bug list is clear. CGA/EGA stay white-on-black until then.
5. Long-deferred product features live in *Open / deferred* and *Decisions* below (undo/redo, find/replace, WYSIWYG view, spellcheck, Windows port).

## Open / deferred (not blockers)
1. **Undo/redo depth** — measure per-step RAM/perf, then decide.
2. **Packaging** — candidate sysreq: app + extras fit on **at most two 360 KB 5.25" images** (disk 1 app, disk 2 dictionaries). Revisit at packaging time.
3. **Host port binding** — `dosbox-test` publishes `8386`; prefer binding to `127.0.0.1` only.
4. **Shift+Tab reverse-walk** doesn't work under DOSBox (arrives as an extended code and is ignored); Tab-forward works. Revisit only if users complain.

## Next steps (for a fresh agent)
> **➡ The single ordered work list is now [`## 🧭 MASTER TO-DO`](#-master-to-do--size--bugs-single-ordered-list-2026-11-30) below.** The numbered items in this section are kept for history and detail, but the *order of work* is the master list.
**Done:** MS-DOS 3.30 guest · container + snapshot/revert proven · DOS cross-compiler · CommonMark core 652/652 · DOS TUI through build 9 **deployed** and verified on real CGA/EGA/mono VMs · build 16 built with the bare-Alt fix, path fix, and perf work.

**Resumed 2026-11-30 (later the same day).** Open items in priority order:
**00. ⭐ FIX THE HTML EXPORT — this is THE blocker.** It is **not** memory and **not** the string concatenation (both retracted, evidence in *OPEN BUG*): the 16-bit build of the **engine** corrupts the heap during/after `TParser.Parse`, and the next allocation wedges. **Next concrete step:** rebuild the standalone probe with heap checking (`-CRh`, try `heaptrc`) and bisect `core/cmark.pas` from the **7-line prefix of `sample.md`**, which is a minimal reproducer. Work in the **container** (no keyboard needed — a probe that logs to a file on C: is the fastest loop here). **When export finally works, immediately: (i) run the export happy path end-to-end on a VM, (ii) measure the ~101 KB entity-repack RAM saving that export is the only caller of, then (iii) go back to the size list at item 3.**
0. **Deploy — awaiting the user's explicit word.** Current compiled build is **19**; the hand-test floppy still holds **9**. Nothing goes on the floppy without the user's word **and** the two-VM full-feature pass in *Deploy workflow*.
0a. **Size/RAM reduction list: [`docs/size-audit.md`](docs/size-audit.md) — "Items, ranked by strength of evidence". Work down it ONE OR TWO items at a time, each with its own approval (user's explicit instruction).** ✅ Item 1 (entity table) and item 2 (`-O2 -Os`) are done in build 17. **➡ RESUME AT ITEM 3 once the HTML export bug is fixed** (user's instruction, 2026-11-30): item 3 = stack — 16 KB reserved and never declared, so shrinking it is ~+8 KB conventional RAM; then item 4 (document-buffer line pooling — the biggest RAM win, its own project). Item 5 (try/except, −336 B) — keep the blocks, not worth it. Tier 2 (Raw HTML, link-ref defs, case-folding tables) = the CommonMark spec itself, don't.
0b. **Finish the build 16 vs 17/18/19 VM comparison** (user's ask): sizes are known (198,240 vs 184,256 / 185,442 / 188,308); what is missing is an **in-guest** run of builds 17–19 (does `-O2 -Os` + the new entity code boot and render on an 8088) and a RAM before/after using the in-app `MemAvail` technique in *Still open (harness)* — **not** `MEMPROBE.COM`, which is a keyboard-ring diagnostic. **Ask the user which agent VMs exist; never assume a name.** Needs the VM window on the user's active Space.
0c. **⭐ Size programme, second pass: ZERO-BEHAVIOUR-CHANGE engine rewrites (MEASURED — none implemented, none approved yet).** User's standing goal for this pass: *restructure and re-encode, do not remove features* — the same engine must serve the Win9x port, so anything that changes behaviour on any input is rejected by default. All numbers below are from `-Xm` link maps of real `-O2 -Os` DOS builds of the build-19 source in fresh directories **[M]**, plus the native 652-example harness. Baseline **build 19 = 188,308 B, DGROUP 59,980**.
   * **✅ MEASURED, ZERO behaviour change — take these two together: −8,696 B.**
     * **Case folding → arithmetic range encoding: −8,700 B [M]** (179,608 B). The 1,559-entry UAX#15 table is really **198 arithmetic ranges** (`folded = cp + delta`, stride 1 or 2; 186 BMP + 12 astral) **+ 104 exception folds** with raw-UTF-8 replacements: 11,622 B of tables → **2,505 B**. **Proven equivalent exhaustively: all 131,072 code points U+0000…U+1FFFF, 0 mismatches, 0 false-positive folds, ranges disjoint** (the old table's code-point field is only 17 bits, so U+1FFFF is the ceiling it can express anyway). **652/652 [M]**.
     * **Punctuation/symbol check → range table, FULL Unicode coverage: net −4 B [M]** (188,312 B). `IsPunctOrSymbolCP` is a 334-clause boolean expression costing **2,335 B of code**; as sorted `Word` (BMP, 199 ranges) + `LongWord` (astral, 135 ranges) range tables it is **1,876 B of data**. **Lesson: astral coverage is FREE once the data is a range table** — trimming the astral plane would buy only **1,304 B more** (178,308 B) and *would* change behaviour, so **it is rejected** (verified difference: `_a_`+U+1F600 renders `<em>a</em>😀` with full coverage, literal `_a_😀` without).
     * Combined variant = **179,612 B, DGROUP 52,740** → **−8,696 B file and ~7.2 KB of conventional RAM back** (DGROUP headroom 5,556 → 12,796). **652/652 [M]**. Not yet run on a VM (required before any deploy).
   * **✅ ZERO behaviour change, not yet built: entity blob hex → raw bytes: −6,216 B [A].** `ENT_DATA` stores replacements as **uppercase hex text** (12,432 chars for 6,216 raw bytes). Composition measured by decoding the blob: 2,125 prefix chars + 8,129 name-suffix chars + 2,125 `'<'` separators + 12,432 hex = 24,811. Raw bytes + a length byte per field = **18,198 B [A]**, all **2,125** entities kept, and the length-driven walk replaces the sentinel scanning in `EntDecodeName`/`EntTakeRepl` (code should shrink slightly too). Bit-packing the 12-bit per-entry header buys ~1,062 B more.
   * **✅ NONE INTENDED — the engine implements five grammars twice [M sizes, saving estimated]:** HTML tag+attributes `ScanCompleteHtmlTag`(+`ScanAttrName`/`ScanAttrValue`) 1,867 **vs** `TInlineParser.ScanHtmlTag` 1,775 → ~−1,700 · comment/CDATA/declaration/PI `ParseRawHtml` 2,424 **vs** `ScanHtmlEnd` 2,044 → ~−1,900 (⚠ the two have *different return conventions per branch* — `ScanHtmlEnd` returns i+1 for comments/declarations/tags but i for CDATA and i+2 for PIs; unify deliberately) · link-reference definition `TryLinkRefDef` 1,929 (single-line) **vs** `TryRefDefAt`+`ParseDest`+`ParseTitle`+`AtTitle` 5,117 (multi-line) → **measured −2,064 B but NOT drop-in, see pass-2 item 6** · ~~`FindRef` duplicated verbatim in `TParser` and `TInlineParser` 284+284 → −280~~ **CORRECTED [M]: this one costs nothing** — `TParser.FindRef` does not appear in the link map at all; smartlinking already discards the unreferenced copy. Apply the same test to *any* "duplicate code" claim: **if a copy is unreachable it is already free.** · `ParseCodeSpan` 753 / `ScanCodeSpanEnd` 243 → −240. **Total ≈ −5,700 B**, needs a 652/652 pass per step.
   * **⭐ PASS-2 RESULTS (same day, same rig — fresh-dir `-O2 -Os -Xm` DOS builds of build-19 source, baseline 188,308 / DGROUP 59,980; all verified native 652 unless noted).**
     * **6a. NEW, ZERO behaviour change — `IsBlockTagName`: 62-entry `array[0..61] of string` → one `|`-delimited blob + `Pos('|'+S+'|', Blob)`: −890 B, DGROUP 59,980 → 59,202 (−778 B). 652/652 [M].** The 62 far pointers (248 B) plus their per-`AnsiString` headers were pure overhead; `S` is already lowercased and only ever `[a-z0-9]`, so the delimiters make the match whole-word. Also kills the linear string-compare scan (perf win on 8088). **Best free win found in pass 2.**
     * **6b. NEW, ZERO behaviour change — `HtmlBlockType` (1,874 B, the 4th-largest engine function): merge the duplicated type-6 open/close branches into one scan (`i := 2; if t[2]='/' then i := 3`): −288 B. 652/652 [M].** Still table-drivable (the `<pre/<script/<style/<textarea` chain is four `Copy(t,1,N)='<x'` compares plus a second chain to recompute `tagLen`) — unmeasured.
     * **6c. DE-CLASSING IS WORTH ~0.3 KB, NOT 3.4–4.5 KB — the pass-1 probe number was an artifact [M].** `TParser`/`TInlineParser` `class` → `object` (drop `inherited Create`/`Destroy`, finalise the managed fields by hand, `x := T.Create` → `x.Create`) builds clean and is **652/652**, but saves only **−588 B file (net −267 B), DGROUP 59,712**. Reason: `VMT_$SYSTEM_$$_TOBJECT` is linked *anyway* — it is pulled by **`ExportHtml`'s `on E: TObject` / `E.ClassName`** — and that VMT itself references `Dispatch`, `DispatchStr`, `NewInstance`, `Destroy`, `CleanupInstance`, `InitInterfacePointers`, `ToString`, `Equals`, `GetHashCode`, `SafeCallException`, `AfterConstruction`, `BeforeDestruction`, `FreeInstance`. Those cannot unlink while the VMT is present. The 2-trivial-class probe had no exception handler, so it measured a tax the real app cannot avoid.
     * **6d. Drop the `on E: TObject` clause, keep a bare `except`: −386 B [M].** Unlinks `fpc_catches` + `TObject.ClassName`/`InheritsFrom`. **The catch still works** — verified natively that a bare `except` catches a runtime error (divide-by-zero → `TRUE`), and the raise/error path stays linked (`fpc_raiseexception` 244, `HANDLE_I8086_ERROR` 275, `PUSHEXCEPT*` 590, `FPC_RUNERROR` 88). Cost: `Export failed: <ClassName>` can no longer name the class, which the build-19 export contract promises.
     * **6e. Both together (`declass` + no-`TObject`-handler): 184,718 B → −3,590 B, DGROUP 59,590 [M].** That is the true size of the class tax, and it is only reclaimable by doing **both** halves — each one alone keeps the other's machinery alive (truly-unlinked 5,215 B − newly-linked 2,215 B = net 3,000 B). **Recommendation: DEFER.** The exception class name is the live diagnostic for the open export heap-corruption bug; take this after that bug is fixed. Not a feature loss in principle — the catch-all survives.
     * **6f. `TryLinkRefDef` → route `OpenNewBlocks` step 8 to `TryRefDefAt`: −2,064 B but FAILS spec example 210** (`[foo]: /url` + `"title" ok` → `<p>&quot;title&quot; ok</p>`) **[M]**. The two have **different line-consumption contracts**: `TryLinkRefDef` is single-line/`Boolean`, `TryRefDefAt` returns a next-line index, and `OpenNewBlocks` has no way to tell the `Parse` loop to skip lines. The unification is still available (and is the single biggest duplicate) but needs a single-line mode on `TryRefDefAt` **plus** plumbing the consumed-line count back to `Parse` — not a delete-one-call job. Same class of trap as the `ScanHtmlEnd` return-convention warning above.
     * **6g. `fpc_ansistr_concat_multi` 1,167 B (+ `fpc_shortstr_concat_multi` 482 B) — prize identified from the reference graph, not yet built [M-graph].** Sole referencers are our own objects: `cmark0s71.o` (`RenderBlock`) plus nine `markit` members; `shortstr_concat_multi` is *also* referenced by `dos0s30.o` and `system0s64.o`, so that one may be unreachable by us. The rewrite is **semantically identical** — `a + b + c` → `(a + b) + c` (FPC already binds `+` left-associatively; the parenthesised form calls the 2-operand helper). **All ~12 sites must change in one step or nothing unlinks.** Do it by hand from the site list — an automated rewrite was tried and is unsafe (it rewrites across statement boundaries).
     * **6h. The RTL is multi-source, so single-site kills are weak [M]:** of the 39.6 KB RTL, only **2,013 B** is referenced by exactly one of our objects. Biggest single helper is `SYSREALLOCMEM` 2,412 (heap manager). `SETUP_ARGUMENTS` 961 + `SETUP_ENVIRONMENT` 289 are pulled **only** by `ParamCount`/`ParamStr` in `_main` — a hand-rolled command-line parse could reclaim ~1.25 KB, but it changes quoting/`ParamStr(0)` semantics and would need the PSP command-line format looked up in a primary source (never from memory). Flagged, not recommended.
     * **🔬 STILL UNMEASURED ideas:** rewrite per-char `s := s + c` loops into fixed buffers (`CodePointToUtf8` 773, `DecodeUrlOrTitle` 641, `PercentEncodeUrl` 602, `ParseEmphDelim`'s run builder, `IntToStrLocal` 385); collapse repeated set-expressions (`['a'..'z','A'..'Z','0'..'9','-']` and friends) and the repeated "skip ≤3 leading spaces" idiom into shared helpers; table-drive the rest of `HtmlBlockType`; the two HTML grammar pairs (`ScanCompleteHtmlTag` vs `ScanHtmlTag`, `ParseRawHtml` vs `ScanHtmlEnd`) — both copies of each *are* linked, so those remain live candidates; engine dynamic arrays (`content: array of string`, `FLines`, `FRefs`, `FRefLabels`, `FDelims`) → fixed/linked structures to unlink the `fpc_dynarray_*` family (~1.7 KB), which would also change RAM behaviour, so it needs its own decision.
     * **🔬 METHODOLOGY (cost an hour — record so nobody repeats it):** the map's *reference graph* lives in the **`Removing unreferenced sections`** block (`Keeping <obj>(<section>) N references` then `References <SYM> in <archive>(<member>)(<seg>)`), **not** in the `Archive member included because of file (symbol)` list — parsing the latter attributes every reference to one member and gives nonsense. Symbol names appear in **mixed case** for the same symbol, so compare case-insensitively. And always report the **net** (truly-unlinked minus newly-linked): `declass` looked like −4,756 B gross but is −267 B net, because constructors re-appear under a different mangled name. Rig: container `/root/p2/` — `build.sh <variant>` (fresh dir, prints size+DGROUP), `dg.py`, `syms.py`, `graph.py` (single-source RTL), `who.py` (reverse refs), `netdiff.py` (case-insensitive net symbol diff).
   * **📉 PRICE LIST — what each *feature cut* costs, measured by ablation builds (native 652 harness), so nobody re-derives it:** case folding → ASCII-only: **2 examples** (206 Greek `[ΑΓΩ]`/`[αγω]`, 540 `[ẞ]`/`[SS]`) · punct-or-symbol → ASCII-only: **1** (354, `*£*`/`*€*`) · drop *named* entities (numeric still work): **7** (25, 32, 33, 34, 41, 503, 506) · drop all entities: **13** · drop URL `%%`-encoding: 16 · drop inline raw HTML: 27 · drop HTML blocks: 46 · drop all HTML: 72 · drop link reference definitions: 77. Context: **only 14 of 652 examples contain any non-ASCII byte**, and the spec uses just **12 real named entities** (`ouml quot nbsp amp copy AElig Dcaron frac34 HilbertSpace DifferentialD ClockwiseContourIntegral ngE`) — the exotic four exist only to probe the tail of the table. **None of these cuts is in the plan.**
   * **🚫 NOT ours to cut [M]:** the RTL's Unicode/widestring machinery (2,801 B) and the text-output family (`fpc_writeln_end`, `FPC_WRITEBUFFER`, `INT_STR`) are pulled by the RTL's own startup and its runtime-error printer — our sources contain **no `WriteLn`, no `SetCodePage`, no `UTF8Encode`, no `UnicodeString`**. The only RTL item we do pull is untyped-file I/O (`Assign`/`Reset`/`Rewrite`/`BlockRead`/`BlockWrite` + `DO_OPEN` ≈ 1,800 B); `FileOpen`/`FileRead`/`FileWrite` *might* reclaim part — unmeasured, check gotcha 31 before recommending.
   * **Reproduce:** build the baseline and each variant in a **fresh** container dir with the locked recipe + `-Xm`; regenerate the tables from `core/casefold.inc` / `core/punctsym.inc` (range-grouping: greedy over code-points in sorted order, stride 1 or 2, constant delta — which is what makes the ranges disjoint and the binary search valid) and re-run the exhaustive 0…U+1FFFF equivalence check plus the 652 harness. **Working files are stashed at `~/markit-size-2026-11-30/` (local, deliberately NOT in Dropbox) — `variants/<name>/` holds a complete buildable source tree for each variant, `ablations/` the feature-cut ablations, `tables/` the generated `.inc` files, `generators/` the replacement Pascal routines, `logs/` the build-19 `-Xm` map. See its `README.txt` for which variant is which. Recommended variant = `bothfull`.**
1. **Verify Save As end-to-end** (never tested). Export HTML is now verified up to the dialog and for the disk-full refusal; the completing export is blocked by the engine bug. Do file tests on **C:** or a throwaway image, never A: of the deploy image. In the browser, Tab walks focus 0=name, 1=files, 2=dirs, 3=OK, 4=cancel, 5=help; drive switching is via the `~C~` entries; **with focus in the name field a letter types into the name, so to accept: Tab once then `O`** (or Tab×3 to the OK button, then Enter). Send single keys with the **delivery-checked** sender `python3 /root/ks.py <key>` (gotcha 26) — `doskey.py` alone cannot tell a dropped key from an ignored one, and `dostype.py` appends Enter and can execute the highlighted menu item.
2. **Re-test `MARKIT B:SAMPLE.MD`** from a cold prompt (fixed in build 16, not yet re-verified).
3. **Ctrl-C does not exit the app** (verified: keystrokes went to the document instead). The "escape hatch" comment in the source is wrong — either implement a working path or fix the comment.
4. **Measure the resident conventional-RAM footprint in-guest** — still never done. The static figure is known (~220 KB); free-RAM-after-launch and free-with-SAMPLE.MD-open have not been measured. **Always record the VM's `CONFIG.SYS` alongside the number** — which drivers load low determines available conventional memory far more than the app does, so the measurement is meaningless without it.
5. **8088-class startup latency** — ~14 s from launch to first paint when loading from the floppy, of which the media read is only part. Profile the same build from hard disk vs floppy to separate media time from init/paint time. Perceived input lag has never been measured properly (agent keystroke injection is far slower than a human).
6. **Options menu — explicitly deferred by the user** (colour schemes, and the other deferred features: WYSIWYG view, undo/redo, find/replace). Not to be started until the bug list is clear.

## 🧭 MASTER TO-DO — size + bugs, single ordered list (2026-11-30)
Merges **size-audit items 1–8** ([`docs/size-audit.md`](docs/size-audit.md#items-ranked-by-strength-of-evidence)), **pass 1** and **pass 2** (item 0c), and the **open bug/verification list** (Next steps 00–6) into one sequence. **Sizes do NOT add up linearly** — each change removes code another change would have shrunk — so every bundle below gets re-measured as a whole, never summed. Baseline = **build 19, 188,308 B, DGROUP 59,980** (headroom 5,556).

**Ordering logic:** (1) unblock export, because it gates verification and measurement, not just features; (2) bank the engine-only free wins in **one** build so a **single** VM pass also retires the outstanding `-O2 -Os` / builds 17–19 hardware debt; (3) then data-format work, which needs a working export to measure; (4) then mechanical dedup; (5) then RAM; (6) conditional and declined items last, so nothing is paid for twice.

### Phase 0 — unblock (gates everything downstream)
* **T1. Fix the 16-bit export heap corruption** *(the open bug; Next steps 00)*. Method already written: `-CRh` heap-termination checking, bisect `core/cmark.pas` from the **7-line prefix of `sample.md`**, log to a **file on C:**. Not memory, not concatenation — both retracted.
* **T2. Immediately after T1:** run the export happy path end-to-end on a VM, and **measure the entity-repack RAM win** banked arithmetically in build 17 (~101 KB, still unmeasured) plus the in-guest resident footprint (Next steps 4, size-audit *Must measure*). **Record the VM's `CONFIG.SYS` with every RAM number.**

### Phase 1 — bank the free engine wins (one build, one VM pass)
All three are engine-only, already **652/652**, and no behaviour change on any input.
* **T3. `blobtags` — −890 B, DGROUP −778 B [M]**. `IsBlockTagName` 62-entry `array of string` → `|`-blob + `Pos`. **Overturns size-audit item 6** ("a few hundred bytes… low value").
* **T4. `htmlbt` — −288 B [M]**. `HtmlBlockType` type-6 open/close branches → one scan.
* **T5. `bothfull` — −8,696 B, DGROUP 52,740 [M]**. Case-fold → arithmetic ranges (exhaustively proven over all 131,072 code points) + full-coverage P/S range table. **Astral coverage is free** — do not trim it.
* **T6. Bundle T3+T4+T5 as one build, then ONE VM validation pass** covering all three **and** the standing debt: `-O2 -Os` has **never been validated on real hardware** (builds 17–19 never ran on a VM = Next steps 0b). This is the highest-leverage VM pass we can buy — it retires ~10 KB of change *and* ~19 KB of unvalidated optimisation at once. Measure the bundle; do not quote the sum.

### Phase 2 — data-format work (needs T1/T2 to measure)
* **T7. Entity blob hex → raw bytes: −6,216 B [A]**, all 2,125 entities kept, length-driven walk replaces sentinel scanning. ⚠ size-audit item 1 caveat still applies: **`;` cannot be a separator** — `&semi;` contains `0x3B`.
* **T8. Bit-pack the 12-bit per-entry header: ~−1,062 B [A]** — same file, only if T7 lands cleanly.

### Phase 3 — mechanical zero-behaviour-change dedup
* **T9. `concat_multi` −1,167 B [M-graph]**. `a + b + c` → `(a + b) + c` (identical semantics; the parenthesised form calls the 2-operand helper). **All ~12 sites in one change or nothing unlinks** — `RenderBlock` + nine `markit` members. By hand; the automated rewrite is unsafe. Check whether `fpc_unicodestr_*` drops out as a side-effect (size-audit item 7 called it unreachable — re-test rather than assume).
* **T10. `TryRefDefAt` unification −2,064 B [M]** — needs a single-line mode **and** plumbing the consumed-line count back to `Parse`. **Must pass spec example 210**, which the naive version fails.
* **T11. HTML grammar pairs ≈ −1,700 and ≈ −1,900 [estimated]** — both copies of each *are* linked, so unlike `FindRef` these are real. ⚠ `ScanHtmlEnd` returns i+1 / i / i+2 depending on branch; unify deliberately.
* **T12. De-class `TParser`/`TInlineParser` → `object`: −588 B [M]**, 652/652. Small, and it **changes stack usage** (the inline parser becomes a stack variable in a recursive path) — so it must be decided **before** T13, not after.

### Phase 4 — RAM (the real constraint)
* **T13. Stack high-water probe, then `-Cs8192` / `{$M}`: ~+8 KB conventional RAM** *(size-audit item 3)*. Do after T12. The engine recurses and keeps fixed stacks (`array[0..200]`) — find the high-water mark, do not guess.
* **T14. Document-buffer pooling** *(size-audit item 4)* — one heap string per line is ~16–20 B/line of pure overhead and is what caps document size on 640 KB. Biggest RAM win, biggest effort, **its own project**.

### Phase 5 — conditional, deferred, declined
* **T15. `dcne` −3,590 B [M] — CONDITIONAL, do not take yet.** De-class **plus** dropping the `on E: TObject` clause; each half alone is worth almost nothing (−588 / −386) because `VMT_TOBJECT` keeps the other's machinery alive. The catch-all still works (verified). **Cost: `Export failed: <ClassName>` can no longer name the class — which is our live diagnostic for T1.** Revisit only after T1 is closed. Amends size-audit item 5, whose "keep the try blocks" verdict still stands (all five stay).
* **T16. Unmeasured engine ideas:** per-char `s := s + c` → fixed buffers (`CodePointToUtf8` 773, `DecodeUrlOrTitle` 641, `PercentEncodeUrl` 602, `ParseEmphDelim`, `IntToStrLocal` 385); collapse repeated set-expressions and the "skip ≤3 leading spaces" idiom; table-drive the rest of `HtmlBlockType`; dynamic arrays → fixed/linked (~1.7 KB, but changes RAM behaviour — needs its own decision).
* **T17. Hand-rolled command line (~1.25 KB) — DECLINE for now.** `SETUP_ARGUMENTS` 961 + `SETUP_ENVIRONMENT` 289 are pulled only by `ParamCount`/`ParamStr`, but it changes quoting semantics and needs the PSP format from a primary source, never from memory.
* **T18. Closed / dead — do not re-open:** size-audit item 7 (`cmem`, UTF-16 machinery, `NormPath`/`Fix83Name`, `-Xs`) and the flag sweep (`-G*` fail on i8086; `-Cr- -Co- -Ci-` only −128 B and removes the checking we need while T1 is open). Item 8 speculative: `DrawStatusBar`/`FormatPos` table-driven is a guess; **UPX declined** (distribution-only, RAM unchanged, unverified for 16-bit MZ/EXE).
* **T19. Bug-list verifications (no size work, batch into a VM pass):** **Save As** end-to-end (never tested) · `MARKIT B:SAMPLE.MD` from a cold prompt · **Ctrl-C** does not exit — either implement it or fix the wrong comment.
* **T20. Deploy — awaiting the user's explicit word** (compiled build 19, floppy still holds 9). Requires the two-VM (DOS 3.3 + 6.22) full-feature checklist, which T1 also gates.
* **T21. Options menu — user-deferred** until the bug list is clear.

**Realistic trajectory if Phases 1–3 land: 188,308 → ~172–176 KB** (measured, not summed), DGROUP headroom **5,556 → ~13 KB**, plus T13's +8 KB and T14 as the next RAM project. T15 would take it toward ~164 KB at the cost named above.

## Backlog / ideas
- Windows release-notes joke: "Y2K compliant" (retro nod). — 2026-11-24.

## Permissions Log
- 2026-11-25: **User** installed **Apple `container` 1.7.1** (signed `.pkg`, admin password).
- 2026-11-25: `container system kernel set --recommended` auto-downloaded the Kata arm64 kernel via the container tool.
- 2026-11-25: **User** installed **FPC 3.2.2 arm64 native** via Homebrew — for the native compliance test on the Mac. Permitted.
- Container-internal packages (Xvfb, xz-utils, python3, curl, **mtools**, the **FPC x86_64→i8086-msdos cross-compiler** at `/root/fpc-dos/`, etc.) were installed inside the disposable VM — not on the Mac.
- 2026-11-28: **User** pointed the agent at the **Xcode MCP** route for window/screen access on 86Box VMs (see the Apple documentation for external agents). Approved per-session via the Xcode dialog.
- 2026-11-29: **User** granted use of 86Box agent VMs (a specific set was named then; **the user has since changed the VM set — the old names are stale, ask for the current ones**). Only agent-designated VMs are ours; the 86Box app and the user's own VMs are off-limits.
- 2026-11-29: **User** order — **never modify VM configuration**. Absolute, no exceptions.
- 2026-11-30: **User** order — MS-DOS/retro technical reference material is removed from this file and must not be reconstructed from memory.
- 2026-11-30: **User** approved a **local Git repository** in the working dir (branch `main`, no remote, nothing pushed) and confirmed the repo may live inside Dropbox.
- 2026-11-30: **User** order — the VM set has been changed by the user; every specific 86Box VM identity, guest disk and drive mapping has been deleted from this file. **Ask which VMs are available** before any VM work. VM configs and disks remain read-only/untouched as per the orders above.
