# Time to Mark It! — Project Handoff (SOURCE OF TRUTH)

> **READ THIS FIRST after every compaction.** Single source of truth. A fresh agent should be able to pick up from this file alone.
> **This file (in the working dir / Dropbox) is the ONLY handoff copy.** No scratchpad copies — they desync. Update ONLY when the user says so.

## ⛔ HARD CONSTRAINTS (do NOT violate)
- **Do NOT install ANY software on the local Mac without explicit permission** (compilers, emulators, package managers, Homebrew/pip/uv, SDKs). Ask first. Log every grant in the **Permissions Log** at the bottom.
- **No Python scripts on the host Mac without asking.** No one-off helper binaries scattered around either — use the sanctioned Xcode MCP route for window/screen work (see the 86Box loop).
- **Test-env snapshots live LOCALLY, never in Dropbox** — don't sync a 550 GB sparse container disk.
- **GPU is the user's #1 concern** (not CPU). The container must be **STOPPED when not needed**. Starting it briefly for a compile only (just `sleep infinity`, **no DOSBox/VNC stack**) is fine.
- **Do NOT touch the hand-test floppy (`markit35.DSK`) — no in-guest writes, no host-side `mcopy`, no remount experiments — unless the user gives an EXPLICIT deploy order.** A: writes in the test DOSBox are erratic (they sometimes land on the mounted image), so never write to A: in guest tests; verify on **C:** instead.
- **A "deploy order" means EXACTLY TWO things:** (1) increment `APP_BUILD` in the app source, (2) copy the current binary to the floppy image. Nothing else. **Deploying happens ONLY on the user's explicit word.** Updating an app for testing is NOT a deploy.
- **⛔ NEVER TOUCH ANY 86Box VM CONFIGURATION — EVER.** No edits to `86box.cfg` or to anything under `~/Library/Application Support/86Box/Virtual Machines/`: no `sed`, no "just reverting it", no command-line overrides, no experiments with renderer/CPU/clock settings, **even temporarily to test a hypothesis**. A past session edited a config while the VM was running and corrupted it (86Box rewrites that file itself), nearly destroying the VM. The answer to "can we try a config change?" is NO — if one looks necessary, say so and let the user do it in the 86Box UI.
- **Never quit the 86Box application itself, and never touch the user's own VMs.** Only VMs the user explicitly designates for the agent are ours — **the VM set changes; ask, never assume**. The 86Box manager process must stay alive.
- **Read screenshots with your own vision.** Do not ask the user to read a screen you have already captured.
- **⚠ Scope discipline:** when the user approves ONE change, make that one change. Do not bundle in extra "improvements" or "corrections" found nearby, and do not act beyond what was asked. Report anything else you noticed and let the user decide.
- The user is **impatient with long operations** — short timeouts, batch your work, concise replies, no needless pausing. If an approach fails twice, stop, re-read this file, and change strategy rather than looping.
- **⏱ Wait protocol for MS-DOS commands (USER-DEFINED, 2026-11-30 — the user had to ask twice).** Never block for minutes on a DOS command, an injected keystroke, or an emulator/API call. **Use 10-second waits**, and if the command hasn't visibly completed, **retry twice more (3 × 10 s, 30 s total) and then report the state with a screenshot** — do NOT escalate to 30/45/60/120 s sleeps. Applies to the container REST API, the 86Box System Events loop, and the Xcode MCP bridge. A long `sleep` inside a bridge pipe blocks the whole call for that duration and just looks hung (a `sleep 50` bridge call got cancelled this way). Pattern: start the call in the background writing to a file, then poll that file every 10 s, max 3 polls.
- **Do not edit anything under `~/.lmstudio/` with file tools** — it is protected and the refusal cannot be worked around; don't route around it with shell writes. Global skills are managed with `bionic_tool(name="skill.install", args=["--skill-folder-path", "<staged folder in the scratchpad>"])`, which validates, overwrites, and asks the user to approve.

## What this file deliberately does NOT contain
- **No MS-DOS / retro-hardware programming reference** — no interrupt tables, BIOS Data Area offsets, adapter registers, real-mode minutiae. That material was removed on 2026-11-30 because it could not be trusted to be free of errors. **Do not re-add any of it from memory.** When a task genuinely needs it, look it up in a primary source and cite it.
- **DOS command-line usage** (navigation, wildcards, switches, batch scripting, `CONFIG.SYS`/`AUTOEXEC.BAT`) lives in the **`msdos-command-line` skill**, built from vetted sources.
- **Which 86Box VMs exist, and their names, guest disks, drive mappings and hardware specs** — the user owns and changes the VM set, so the previously recorded identities were deleted on 2026-11-30 and would now be wrong. **Ask the user which VMs are available for a test** and confirm drive letters in-guest rather than reading them off this file. The *method* of driving a VM (below) is recorded; the *targets* are not.
- **Implementation detail and the reasoning behind specific code choices** lives in the comments in `dos/markit.pas` and `core/*.pas`. The code is the source of truth for how the app works. If a behaviour looks wrong, read the code, then verify against a primary source before changing it.
- **Claims about what real hardware does.** Anything here describing an outcome ("renders correctly on CGA", "verified on the real VM") is a test result, not a hardware explanation.

## Screenshot preference (USER-DEFINED — follow EXACTLY; the user has had to ask repeatedly)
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

## Current state (2026-11-30, end of session)
- **Source: `dos/markit.pas` at `APP_BUILD = 17` — NOT deployed. The hand-test floppy still holds build 9.** The build number advances per *compile*, so "build N" ≠ "deployed".
- **Build 17 = build 16 + entity-table repack (block index) + `-O2 -Os`: 184,256 B (was 198,240, −13,984 B / −7.1%).** Resident image 220,811 → **206,895 B** (−13,920 B reserved at load); DGROUP 64,342 → **59,006**. Verified: decode(new)==decode(old) for all 2,125 entities, names byte-wise sorted, **CommonMark 652/652**, and a byte-identical 279,839 B differential render vs the build-16 engine. **Not yet run on a VM** (blocked — see *Open harness questions*).
- **Entity table is now AUTO-GENERATED:** `tools/gen_entities.awk` writes `core/entities.inc` (blob 24,811 B, `ENT_BLOCK_SIZE = 16`, `ENT_BLOCK_OF[0..132]`, `ENT_PREFIX_OF[AnsiChar]`, `ENT_SEP`). Lookup is an in-place binary probe over blocks (`EntDecodeName`/`EntCmp`/`EntTakeRepl`/`EntityLookup` in `core/cmark.pas` ~1931–2088); `InitEntities`/`FindEntity` and the ~4,250 heap strings are gone (≈103,856 B of conventional RAM that is no longer allocated — **arithmetic from measured constants, not yet measured in-guest**). Never hand-edit `entities.inc`; regenerate and re-diff with `-v MODE=decode`.
- **Working tree at the time of writing:** entity repack + block index + `APP_BUILD=17` committed-or-to-be-committed on `main`; test binaries `MARKIT16.EXE` (md5 `eca35bdf…`) and `MARKIT17.EXE` (md5 `bbe89fbc…`) live on the **scratch** floppy `mktest.DSK` only — the deploy image `markit35.DSK` is untouched.
- **Nothing is running at the end of this session:** container `dosbox-test` **stopped**, our agent VM **killed**, the 86Box manager and the user's own VM (`8088-622-base`, running build 16) left alone.
- **Parser core: CommonMark 0.31.2, 100% compliant — 652/652 spec examples pass**, zero regressions. Engine = `core/cmark.pas` (~3,860 lines, SysUtils-free) + `core/cmarkutil.pas` (405 lines) + `core/entities.inc`, `core/casefold.inc`, `core/punctsym.inc`. The engine is untouched by the TUI work; re-verify after any engine change.
- **DOS TUI:** FreeDOS-EDIT-style, **clean-room** (FreeDOS EDIT is GPL-2.0 — reference only, no code copied; the app stays MIT). 80×25, adapter-aware video (mono and colour paths, both white-on-black text with black-on-white reverse chrome), differential video flush, EDIT-style scrollbars on all four edges, full file/dir browser with drive switching, opens/saves UTF-8 `.md` (no BOM), exports HTML through the engine. Menus: File (New/Open…/Save/Save As…/Export HTML…/Exit) + Help (Help/About…).
- **Verified working** (DOSBox and a real 86Box agent VM): launch, typing with no dropped keys, `Alt+F`/`Alt+H` menus, **bare Alt arms the menu bar EDIT-style** (verified on the real VM at build 16), browser drive switching, empty/missing drive shows an empty list instead of crashing, `SAMPLE.MD` load (5,408 B / 130 lines), PgDn and thumb movement, **plain Save verified end-to-end** (confirm dialog rendered; wrote to B: with the exact byte count and UTF-8 intact), clean exit restoring a normal-sized prompt, correct rendering on CGA / EGA / mono adapters.
- **NOT yet verified end-to-end:** **Save As** and **Export HTML**; `MARKIT B:SAMPLE.MD` after the build-16 path fix; the Ctrl-C exit path; **everything in build 17 on real hardware** (the entity repack and `-O2 -Os` are verified only by the native conformance + differential tests so far).
- **Sizes:** deployed build 9 = **192,440 B** · git baseline build 16 = **198,240 B** (code 139,495 + data 49,902) · **build 17 = 184,256 B**. Full breakdown in *Binary composition + performance*.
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
20. **This DOSBox does not reproduce real adapter rendering faithfully — treat it as unreliable for display work and trust the real 86Box VM as ground truth.** Measured here: colour mode 3 renders attribute nibbles swapped vs. the standard convention under the default machine type, but rendered both swapped *and* unswapped bytes identically under `machine=cga`; mode-7 reverse video renders on `svga_s3` but not on `machine=hercules`. **Never "fix" display attributes to look right in this DOSBox** — that has broken real hardware before. Frame is 720×400; `?mode=raw` gives the native framebuffer, `rendered` the post-shader image.

### Snapshot / revert (PROVEN)
- State dir: `~/Library/Application Support/com.apple.container/containers/dosbox-test/`, key file **`rootfs.ext4`**.
- **Snapshot:** stop the container, then `cp -c …/rootfs.ext4 <local-backup>/rootfs.ext4` (instant; same APFS volume; **never Dropbox**).
- **Revert:** `container stop` → `rm` + `cp -c` the snapshot back → `container start` → start the stack only if the GUI is needed.
- **Snapshots:** `~/markit-dos33-snapshot/` (clean baseline, no toolchain) and `~/markit-dos33-devready/` (**use this for normal reverts** — baseline + FPC cross-compiler + mtools + helper scripts). **Both predate recent work:** reverting loses the current `/root/tui` sources and helpers — always re-stage sources from the repo after a revert.
- A reproducible in-repo Dockerfile baseline is still worth adding; the COW-clone is the quick ad-hoc checkpoint.

## 86Box real-hardware agent loop (PROVEN — the sanctioned way, via Xcode MCP)
**The VM set belongs to the user and gets changed — no current VM names are recorded here on purpose.** Never assume a VM name, CPU class, RAM size, guest DOS version, display adapter, or which guest drive letter holds the scratch floppy: **ask the user which VMs are available for the task**, then confirm the drive letters in-guest (`dir b:` etc.) before relying on them. Config lives at `~/Library/Application Support/86Box/Virtual Machines/<name>/86box.cfg` — **read-only, never edit** (see the ban at the top).
- **Relaunch (MUST include `--nohook`; substitute the VM the user names for you):**
  `open -n -a 86Box --args --vmpath "/Users/andrew/Library/Application Support/86Box/Virtual Machines/<vmname>" --vmname <vmname> --nohook --noconfirm`
- **`--nohook` is mandatory for the loop:** without it the VM window lives on another Space and cannot be captured. With it the window is on the active Space while the user is on that Space, which is what makes *capture* possible. Input no longer depends on it — see *Input* below. (The old "System Events reaches DOS without stealing focus" claim was wrong: System Events needs the process frontmost, which **does** activate 86Box.)
- **Kill only our VM:** `kill -9 <vmpid>` (SIGTERM is ignored). Find it with `pgrep -fl "vmname <vmname>"` (list first, confirm it is one of ours, then kill that pid). The 86Box manager process must stay alive, and the user's other VMs must not be touched.
- **Xcode MCP (the sanctioned route for window discovery — do not write helper binaries):** `xcrun mcpbridge` is a stdio JSON-RPC bridge to Xcode's `xcode-tools` server. Xcode must be running. **Approval flow (2026-11-30, this is what blocks a fresh session):** call **`XcodeOpenWorkspace`** with the argument named **`path`** (NOT `workspacePath` — wrong names fail with a misleading "can't be put in front of the user for approval") pointing at the throwaway snippet host, and use the **real** path `/private/tmp/mcpbench/mcpbench.xcodeproj` (`/tmp/...` is rejected as not a plain absolute path). It pops an Xcode dialog the user must allow, then returns `workspaceIdentifier` (e.g. `workspace-pDlqjMrele`) which **changes every Xcode session**. **`RunCodeSnippet` REQUIRES `workspaceIdentifier` on this Xcode** (omitting it fails — the old "it is optional" note was wrong). If the agent is not approved, `RunCodeSnippet` answers "This agent isn't approved to use Xcode's tools yet. Call XcodeOpenWorkspace…" — re-run the open call. Batch many requests per bridge session.
  - **⚠ The bridge must be a DIRECT child of the shell command.** Piping into `xcrun mcpbridge` from inside a helper `.sh` script broke agent identity mid-session ("This agent isn't approved to use Xcode's tools yet") while the identical inline pipeline worked seconds later. Keep the bridge invocation inline in the shell command; a helper script may hold the *Swift* file, not the bridge call.
  - **Snippet build quirks (each cost a round trip):** the runner builds with a pre-14 deployment target (`if #available(macOS 14.0, *)` guards are required for newer APIs) · `NSWorkspace` needs `import AppKit` · it is `CGEventFlags.maskShift`, not `.shift` · `SCRunningApplication.applicationName` (no `processName`/`localizedName`) · `@_silgen_name` is rejected (top-level code is function scope) — use `dlsym`. **`xcrun swiftc -typecheck <file>` on the host before sending** catches most of these for free and saves a ~12 s bridge round trip.
  - **Timing:** one bridge call ≈ 10 s wall (≈4 s of it is the pipe needing a reader alive while Xcode builds and runs the snippet). Keep each call to one command + its keys; `sleep` in the pipe, never minutes (see the wait protocol at the top).
- **Screen capture — the trap: `screencapture -l<windowID>` returns a STALE, frozen frame whenever the 86Box window is not on the active Space or is covered by another window** (86Box renders to a surface WindowServer does not keep a live snapshot of). Three captures in a row returned byte-identical PNGs while the guest was typing, and the same frame differed from a live region capture of the same moment. **Never conclude "the app hung" from a `-l` capture.**
  - **Freshness test:** `CGWindowListCopyWindowInfo(.optionOnScreenOnly, …)` — if our window number is absent, the window is off the active Space and *any* capture of it is stale. (Full-screen apps like Slack put the whole desktop away.) Also sanity-check by md5: identical bytes across a command that must have changed the screen = stale, not idle.
  - **Live capture only works when the window is visible on the active Space:** capture the *screen region* at the window bounds — `screencapture -x -R<x,y,w,h> out.png` (points, from `CGWindowListCopyWindowInfo` or the AX window `kAXPosition`/`kAXSize`). A freshly launched VM window is frontmost, so capture early in a run. If the user's own VM window sits on top, the region capture shows *their* VM — check the title bar in the image before believing anything.
  - **`CGWindowListCreateImage` is dead on this macOS (always nil). ScreenCaptureKit (`SCScreenshotManager`) is not reachable from `RunCodeSnippet`** (its deployment target is < 14; wrapping in `if #available(macOS 14)` compiles but `SCShareableContent` returned nothing) — do not spend more time on it until someone proves it.
  - **Crop geometry (verified 2026-11-30, 960×683 pt window → 1920×1366 px capture):** the DOS screen is the full width at **y = 144, height = 1066** (25 lines × 42.6 px). The previously-recorded offset 180 **cut the top text line in half and included the status bar**. `sips -c <h> <w> --cropOffset <y> <x>` **silently does nothing if the crop region touches the bottom edge** of the image — shrink it and re-check `pixelHeight`.
  - Write captures to the scratchpad, not `/tmp` (`view_images` has no access to `/tmp`).
- **Input — PROVEN 2026-11-30: keystrokes do NOT need the window focused or even on the current Space.**
  **Primary route (focus-free): `AXUIElementPostKeyboardEvent` targeted at the VM's pid**, run as an Xcode `RunCodeSnippet`. It is deprecated since 10.9 and therefore *unavailable in Swift*, so resolve it at runtime:
  ```swift
  typealias PostFn = @convention(c) (UnsafeRawPointer?, UInt16, UInt16, UInt8) -> Int32
  let axf = unsafeBitCast(dlsym(dlopen(nil, RTLD_LAZY), "AXUIElementPostKeyboardEvent")!, to: PostFn.self)
  let raw = Unmanaged.passUnretained(AXUIElementCreateApplication(pid)).toOpaque()
  axf(raw, /*keyChar*/ 104, /*Mac virtual key*/ 4, true);  usleep(60_000)
  axf(raw, 104, 4, false)
  ```
  `0` return = delivered. Verified: `echo hello` + Enter executed in the guest while the frontmost app was something else. ~200–250 ms per key is safe on the 8088.
  **Limitations:** the API takes **no modifier flags**. Plain letters/digits/space/Enter/arrows/F-keys work. `:` `>` `<` `_` `"` `|` `~` and capitals need Shift — holding Shift with extra AX down/up posts is **not yet proven**, and System Events `keystroke ":"` arrives as `;`. Until that is settled, commands that need `:` (every drive switch, `a:`) or `>` (every redirection) are the risky ones. See *Open harness questions*.
  - **System Events fallback** (works, but **activates 86Box = steals focus** — do not use it casually):
    ```applescript
    tell application "System Events"
      tell (first process whose unix id is <vmpid>)
        set frontmost to true
        keystroke "markit"
        key code 36                -- Enter
      end tell
    end tell
    ```
    Must be inside `tell (process…)`; `keystroke "x" to process` is a syntax error. **Without `set frontmost to true`, System Events keystrokes go to whatever app is frontmost and never reach the guest** (verified: they silently vanished / landed elsewhere).
  - **`CGEvent.postToPid` is NOT a working input path here** (re-confirmed 2026-11-30: a whole `echo hi > out.txt` burst produced no file and no screen change). Do not build on it.
  - **`AXRaise` / raising the window is NOT a capture trick:** it returns 0 but **activates the app and steals focus**. Use it never.
  - **⚠ Every keystroke call must target OUR VM's pid.** 86Box runs each VM as its own process and the user's own VMs are separate pids (e.g. a `8088-622-base` process was running alongside during this session). Confirm the target by reading the window title first (`AXUIElementCopyAttributeValue(app, kAXWindowsAttribute)` → `kAXTitleAttribute`, e.g. `"8088-dos3-cga-agent - 86Box 6.0 [build 9001]"`) — the pid list changes every session.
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

### Open harness questions (settled before the next VM run, not during it)
1. **Shifted characters through the focus-free AX path.** Needed for `:` (drive switches), `>` (redirection), `_`, and capitals. Options, in order of preference: (a) AX Shift-down + key + Shift-up — **untested**, the one test that would have answered it failed to compile; (b) prove it blind with a **file oracle**: type `echo hi > a:out1.txt` + Enter, `kill -9` our VM (flushes the floppy image), then `mdir`/`mtype` the image on the host — if `OUT1.TXT` appears, shift works; if `A;OUT1.TXT`-ish garbage appears, it does not; (c) fall back to one short System Events burst per command (focus flash, then restore).
2. **A capture path that survives the window being off-Space.** Today there is none: `screencapture -l` freezes, `CGWindowListCreateImage` is nil, ScreenCaptureKit is unreachable from the snippet runner. Until one exists, **a VM run needs the agent VM window visible on the user's active Space** — say so up front rather than discovering it mid-run (2026-11-30: a whole session's measurement run was blocked because the user was in full-screen Slack on another Space and their own `8088-622-base` VM window sat on top of ours).
3. **MEMPROBE output goes to the screen, not to a handle** (BIOS teletype), so `memprobe > file` captures nothing — a RAM probe that *writes a file* is needed for any blind/headless RAM measurement.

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

## Open / deferred (not blockers)
1. **Undo/redo depth** — measure per-step RAM/perf, then decide.
2. **Packaging** — candidate sysreq: app + extras fit on **at most two 360 KB 5.25" images** (disk 1 app, disk 2 dictionaries). Revisit at packaging time.
3. **Host port binding** — `dosbox-test` publishes `8386`; prefer binding to `127.0.0.1` only.
4. **Shift+Tab reverse-walk** doesn't work under DOSBox (arrives as an extended code and is ignored); Tab-forward works. Revisit only if users complain.

## Next steps (for a fresh agent)
**Done:** MS-DOS 3.30 guest · container + snapshot/revert proven · DOS cross-compiler · CommonMark core 652/652 · DOS TUI through build 9 **deployed** and verified on real CGA/EGA/mono VMs · build 16 built with the bare-Alt fix, path fix, and perf work.

**Paused 2026-11-30.** Open items in priority order:
0. **Deploy build 16 — awaiting the user's word** (deploy happens only on the user's explicit instruction). It carries the verified bare-Alt fix, the drive-relative path fix, the performance work, and the `/P` `/B` diagnostics.
0a. **Size/RAM reduction list: [`docs/size-audit.md`](docs/size-audit.md) — work down it ONE OR TWO items at a time, each with its own approval (user's explicit instruction).** ✅ Item 1 (entity table) and item 2 (`-O2 -Os`) are implemented in build 17. Next candidates, in the audit's order: stack high-water probe then `-Cs8192`/`{$M}` (item 3), document-buffer line pooling (item 4, biggest RAM win, its own project). Item 5 (try/except, −336 B) — keep the blocks, not worth it. Tier 2 (Raw HTML, link-ref defs, case-folding tables) = the CommonMark spec itself, don't.
0b. **Finish the build 16 vs build 17 VM comparison** (user's ask): app size + RAM in `8088-dos3-cga-agent`. Sizes are known (198,240 vs 184,256, both confirmed in the floppy image the VM boots); what is still missing is an in-guest run of build 17 (does `-O2 -Os` + the new entity code boot and render on the 8088/CGA) and a `MEMPROBE` before/after. **Needs the agent VM window on the user's active Space** — see *Open harness questions*.
1. **Verify Save As and Export HTML end-to-end** — never tested. Do it on **C:**, never A:. In the browser, Tab walks focus 0=name, 1=files, 2=dirs, 3=OK, 4=cancel; drive switching is via the `~C~` entries. Use `doskey.py` for single keys — never `dostype.py`, which appends Enter and can execute the highlighted item.
2. **Re-test `MARKIT B:SAMPLE.MD`** from a cold prompt (fixed in build 16, not yet re-verified).
3. **Ctrl-C does not exit the app** (verified: keystrokes went to the document instead). The "escape hatch" comment in the source is wrong — either implement a working path or fix the comment.
4. **Measure the resident conventional-RAM footprint in-guest** — still never done. The static figure is known (~220 KB); free-RAM-after-launch and free-with-SAMPLE.MD-open have not been measured. **Always record the VM's `CONFIG.SYS` alongside the number** — which drivers load low determines available conventional memory far more than the app does, so the measurement is meaningless without it.
5. **8088-class startup latency** — ~14 s from launch to first paint when loading from the floppy, of which the media read is only part. Profile the same build from hard disk vs floppy to separate media time from init/paint time. Perceived input lag has never been measured properly (agent keystroke injection is far slower than a human).
6. **Options menu — explicitly deferred by the user** (colour schemes, and the other deferred features: WYSIWYG view, undo/redo, find/replace). Not to be started until the bug list is clear.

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
