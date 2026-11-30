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

## Current state (2026-11-30)
- **Compiled: build 19 = 188,308 B (`-O2 -Os`), DGROUP 59,980/65,536 (headroom 5,556).**
  **NOT deployed — the hand-test floppy still holds build 9.** Build number advances per *compile*,
  so "build N" ≠ "deployed".
- **Size history:** deployed 9 = 192,440 · baseline 16 = 198,240 · 17 = 184,256 (entity-table repack
  + `-O2 -Os`, −13,984) · 18 = 185,442 (streaming HTML export, +1,186) · **19 = 188,308** (export UX,
  +2,866). Every user-visible behaviour costs ~1–3 KB; that is the honest rate.
- **Parser core: CommonMark 0.31.2, 100% — 652/652 spec examples, zero regressions.** Engine =
  `core/cmark.pas` (~3,950 lines, SysUtils-free) + `core/cmarkutil.pas` + `entities.inc`,
  `casefold.inc`, `punctsym.inc`. `entities.inc` is **generated** by `tools/gen_entities.awk` —
  never hand-edit; regenerate and re-diff with `-v MODE=decode`. Re-verify 652 after any engine change.
- **Build 19 verified in the container (DOS 3.3):** export opens the browser **pre-filled** with
  `sample.html` on the document's own drive/directory; exporting to a 360 KB disk with **8,192 B
  free** reports `Export failed: not enough space on disk`, the **app survives and stays usable**,
  and **no file is created** (verified host-side with `mdir`).
- **⚠ Validation debt:** `-O2 -Os` has been in the binary since build 17 but **has never run on real
  hardware**; nothing in builds 17–19 has run on a VM. Until it does, the *shipped* recipe stays
  exactly `-Tmsdos -WmLarge -CX -XX` (see Compile recipes). Retiring this debt is master to-do **T6**.
- **Verified working** (DOSBox + a real 86Box agent VM, at build ≤16): launch, typing with no dropped
  keys, `Alt+F`/`Alt+H`, **bare Alt arms the menu bar**, browser drive switching, empty/missing drive
  shows an empty list, `SAMPLE.MD` load (5,408 B / 130 lines), PgDn + thumb movement, **plain Save
  end-to-end** (correct byte count, UTF-8 intact), clean exit restoring a normal prompt, correct
  render on CGA / EGA / mono.
- **Not yet verified:** any export that completes (blocked by the bug below) · **Save As** (never
  tested) · `MARKIT B:SAMPLE.MD` after the build-16 path fix · the Ctrl-C exit path · everything in
  builds 17–19 on real hardware.
- **Git: local only, branch `main`, NO remote — never push, never rewrite history, never revert
  changes you did not make.** No branch unless asked (prefix new branches `bionic/`). Commit after
  each verified change, naming the build and what was verified. Destructive commands
  (`reset --hard`, `checkout --`, `clean -fd`) remain banned. `.gitignore` excludes emulator disks
  (`*.vhd *.DSK *.img`) and build artefacts (`*.ppu *.o *.a *.exe *.map`); `git add -f markit35.DSK`
  if a deploy snapshot must be versioned. The repo lives inside Dropbox (user-approved) — do not move it.
- **Floppy state:** `markit35.DSK` (deploy) = **build 9**, exactly `MARKIT.EXE` 192,440 + `SAMPLE.MD`
  5,408, md5 `5fffa3d7b57e41b610131067f0ff3def`, Dropbox and container `/dos/` in sync.
  `mktest.DSK` = VM **scratch** (never the deploy image), nearly full (~26 KB free) — put new test
  binaries on a fresh 1.44 MB image instead of deleting anything.
- **Repo layout:** `core/` shared engine · `dos/markit.pas` DOS front-end · `win/` planned ·
  `tests/` conformance harness · `build/fail_baseline.txt` (original 147-failure baseline) · `tools/` ·
  `docs/` · `sample.md` (ships as `SAMPLE.MD`) · user-managed `.vhd` VM disks (list the dir; names change) ·
  `markit35.DSK` deploy · `mktest.DSK` scratch · `rules.md`.

## ⛔ OPEN BUG — HTML export freezes the app (16-bit ENGINE bug)
**Behaviour:** MS-DOS 6.22 → `Runtime error 217 at $2820:2AEF` + stack trace; MS-DOS 3.3 → silent freeze.

**⚠ RETRACTED — this is NOT memory exhaustion, and O(n²) concatenation is NOT the cause.** Both were
written before the bug was measured. Measured, in the headless container:
- A standalone 16-bit probe (`mkprobe.pas`, engine only) **hangs inside `Parse` with 434,252 B free**.
- Marker-file probe: logs `doexport → enter → joined → opened`, streams the whole `<head>`, stops
  **before `parsed`** — inside `p.Parse(body)`. `SAMPLE.HTM` is created at **0 bytes**, so `Rewrite`
  succeeded and nothing was written.
- Prefix probe localises it: parsing line prefixes 1…7 of `sample.md` each log `TRY n`/`OK n`, then it
  hangs on **the very next heap allocation**. **The parse/teardown of a 7-line document corrupts the
  heap** and the next allocation wedges. **That 7-line prefix is the minimal reproducer — keep it.**
- The same engine **64-bit native** passes 652/652 and renders `sample.md` clean under `-Cr -Co -Ci`.
  **The defect is specific to the 16-bit DOS build.** Usual suspects: 16-bit `Integer` truncating
  lengths/offsets, pointer arithmetic that only wraps the 16-bit offset, `SizeOf(Pointer)` assumptions.
  **Do not "fix" it by shrinking buffers or adding memory** — that chases a retracted diagnosis.
- The freeze **predates** the streaming-export rewrite (build 16 froze identically).
- Still true and in the tree: `RenderBlockToStream` used to call its write proc **once per escaped
  character** (5,231 calls / 16.1 MB copied to produce 5,883 B of HTML); `dos/markit.pas` now streams
  through a 512-byte fixed buffer, O(n) and zero heap traffic. A real win, just not this fix.
- `ExportHtml` uses **`try..except`** (`on E: TObject` — the app is SysUtils-free so `Exception` is
  not in scope). **`try..finally` does not catch**; that was a genuine structural defect.
  `Runtime error 217` = unhandled exception; a trace ending `_main` means an exception escaped main,
  consistent with heap corruption (raising allocates).
- **Next step = master to-do T1:** rebuild the probe with **`-CRh`** (heap termination check) and/or
  `heaptrc`, bisect `core/cmark.pas` from the 7-line prefix. **Log to a FILE on C:, never stdout**
  (gotcha 12). Probes: `scratchpad/tu/mkprobe*.pas`.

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
- **`-O2 -Os` = −8,296 B** and is in the current *test* binary (user-approved), but **has never been
  VM-validated** — until it is, the shipped recipe is exactly the block above. `-O3 -Os` −8,312;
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
6. Sync back: `container exec dosbox-test cat /dos/markit35.DSK > <workingdir>/markit35.DSK`; verify md5.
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

### Phase 0 — unblock (gates everything downstream)
* **T1. Fix the 16-bit export heap corruption.** Method in *OPEN BUG*: `-CRh`, bisect `core/cmark.pas`
  from the **7-line prefix of `sample.md`**, log to a **file on C:**. Not memory, not concatenation.
* **T2. Immediately after T1:** export happy path end-to-end on a VM, and **measure the entity-repack
  RAM win** banked arithmetically in build 17 (~101 KB, still unmeasured) plus the in-guest resident
  footprint. **Record the VM's `CONFIG.SYS` with every RAM number.**

### Phase 1 — bank the free engine wins (one build, one VM pass)
All three are engine-only, already **652/652**, no behaviour change on any input.
* **T3. `blobtags` — −890 B, DGROUP −778 B.** `IsBlockTagName` 62-entry `array of string` →
  `|`-blob + `Pos`. Overturns size-audit item 6.
* **T4. `htmlbt` — −288 B.** `HtmlBlockType` type-6 open/close branches → one scan.
* **T5. `bothfull` — −8,696 B, DGROUP 52,740.** Case-fold → arithmetic ranges (exhaustively proven
  over all 131,072 code points) + full-coverage P/S range table. **Astral coverage is free — do not trim it.**
* **T6. Bundle T3+T4+T5 as one build, then ONE VM validation pass** covering all three **and** the
  standing debt (`-O2 -Os` never run on real hardware; builds 17–19 never run on a VM). This is the
  highest-leverage VM pass available — it retires ~10 KB of change *and* ~19 KB of unvalidated
  optimisation at once. Measure the bundle; do not quote the sum.

### Phase 2 — data-format work (needs T1/T2 to measure)
* **T7. Entity blob hex → raw bytes: −6,216 B**, all 2,125 entities kept, length-driven walk replaces
  sentinel scanning. ⚠ **`;` cannot be a separator** — `&semi;` contains `0x3B`.
* **T8. Bit-pack the 12-bit per-entry header: ~−1,062 B** — same file, only if T7 lands cleanly.

### Phase 3 — mechanical zero-behaviour-change dedup
* **T9. `concat_multi` −1,167 B.** `a + b + c` → `(a + b) + c` (identical semantics; the parenthesised
  form calls the 2-operand helper). **All ~12 sites in one change or nothing unlinks** — `RenderBlock`
  + nine `markit` members. By hand; the automated rewrite is unsafe. Check whether `fpc_unicodestr_*`
  drops out as a side-effect (size-audit item 7 called it unreachable — re-test, don't assume).
* **T10. `TryRefDefAt` unification −2,064 B** — needs a single-line mode **and** plumbing the
  consumed-line count back to `Parse`. **Must pass spec example 210**, which the naive version fails.
* **T11. HTML grammar pairs ≈ −1,700 and ≈ −1,900** — both copies of each *are* linked, so unlike
  `FindRef` these are real. ⚠ `ScanHtmlEnd` returns i+1 / i / i+2 depending on branch; unify deliberately.
* **T12. De-class `TParser`/`TInlineParser` → `object`: −588 B**, 652/652. Small, and it **changes
  stack usage** (the inline parser becomes a stack variable in a recursive path) — decide it **before** T13.

### Phase 4 — RAM (the real constraint)
* **T13. Stack high-water probe, then `-Cs8192` / `{$M}`: ~+8 KB conventional RAM** (size-audit item 3).
  After T12. The engine recurses and keeps fixed stacks (`array[0..200]`) — find the high-water mark, don't guess.
* **T14. Document-buffer pooling** (size-audit item 4) — one heap string per line is ~16–20 B/line of
  pure overhead and is what caps document size on 640 KB. Biggest RAM win, biggest effort, **own project**.

### Phase 5 — conditional, deferred, declined
* **T15. `dcne` −3,590 B — CONDITIONAL, do not take yet.** De-class **plus** dropping the
  `on E: TObject` clause; each half alone is worth almost nothing (−588 / −386) because `VMT_TOBJECT`
  keeps the other's machinery alive. The catch-all still works (verified). **Cost: `Export failed:
  <ClassName>` can no longer name the class — our live diagnostic for T1.** Revisit only after T1 closes.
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
  tested) · `MARKIT B:SAMPLE.MD` from a cold prompt · **Ctrl-C does not exit** — either implement a
  working path or fix the wrong "escape hatch" comment · **Shift+Tab reverse-walk** is ignored under
  DOSBox (Tab-forward works) — revisit only if users complain.
* **T20. Export progress indicator — approved in principle, gated on T1.** A `StatusMsg := 'Exporting…'`
  plus flush is nearly free; build a real bar **only** if measurement after T1 shows a multi-second
  phase. (Assessed: export is one pass over a document that already fits in conventional RAM, and
  there is no measured slow phase.)
* **T21. Deploy — awaiting the user's explicit word** (compiled 19, floppy holds 9). Needs the two-VM
  full-feature checklist, which T1 also gates.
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
