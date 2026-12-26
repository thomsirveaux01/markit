# DOSBox container harness — `dosbox-test` (DOS 3.30) and `dos622-test` (DOS 6.22)

**Read before container work.** FPC/i8086 language facts → `fpc-dos` skill; MS-DOS kernel →
`msdos-programming`; command line → `msdos-command-line`. Project law, gates and the work list → `rules.md`.

## Runtime
Apple `container` CLI v1.7.1 — **not** Docker/Colima/OrbStack. Ubuntu 26.04, amd64 under Rosetta 2,
4 CPU / 1 GB, host port 8386. Main process `sleep infinity`; drive it with `container exec`. No
`container ps` — use `container list`; `container stop` prints a spurious `options.json` error but works. Stop it when not needed; GUI-stack
shutdown procedure is in `rules.md`.
- **`container exec` drops stdin unless you pass `-i`.** `container exec <c> bash -c 'cat > /root/f' <
  localfile` writes a **zero-byte file and exits 0** — no error, and the empty file then fails in ways
  that look like a broken guest (measured 2026-12-24: an emptied driver made every run report "never
  reached a clean exit" for 20 minutes while the container was fine). Always `container exec -i` when
  piping a file in, and **verify with `wc -c` after staging**. For runs longer than a minute use
  `container exec -d`; a `nohup … &` inside a plain exec is not reliably left alive.
- **Two containers.** `dosbox-test` (host port 8386) = MS-DOS 3.30 (`/dos/dos33.img`), the long-standing
  build/test box. `dos622-test` = MS-DOS **6.22** (`/dos/dos622.img`); it carries EDIT.COM / QBASIC /
  EDIT.HLP, so it is the only place EDIT can be run as a reference. No port published — every helper runs
  through `container exec`. **Both are shared with other agents**: never build from the shared
  `/root/stage` (see Building).
- **Both guests come from the repo's `disks/*.vhd` base images** (`322-base-mouse.vhd`,
  `622-base-mouse.vhd`), converted to raw with `qemu-img` (see *Files and disk images*). Both ship
  **Microsoft Mouse Driver 9.01** at `C:\MOUSE\`, with a `MOUSE.INI` of `MouseType=SERIAL1`,
  `PhysicalButtons=2`, `ActiveAccelerationProfile=4` (Unaccelerated). `C:\CONFIG.SYS` has **no** mouse
  device line. **`dosbox-test`'s `AUTOEXEC.BAT` was found truncated to 2 bytes** (no driver at all, the
  cause of every "no mouse in this boot" reading) and now carries one line, `C:\CTMOUSE /O`
  (2026-12-09, boot-verified: `CuteMouse v2.1 beta4 / Installed at PS/2 port (wheel present)`, no hang,
  app reads `M <col>,<row>` not `M none`, wheel scrolls). **CuteMouse is a standalone TSR -- it takes over
  INT 33h and does NOT need `MOUSE.EXE` underneath**; `/O` is what enables PS/2 + BIOS-USB wheel detection
  (its own option list: "might hang", not observed here), and without it `AX=0011` answers `CX=0`. The old
  `MOUSE /Q` + `CTMOUSE /O` pair is no longer needed. **`dos622-test` was not touched -- check its own
  `AUTOEXEC.BAT` before trusting a mouse reading there.**
- **Cloning a container:** `container create` takes the image **positionally** with `--name` and defaults
  to **arm64** — pass `-a amd64` or the copied amd64 binaries will not run. Rootfs files are all the same
  sparse 550,829,555,712 B size, so swaps are size-compatible:
  `rm <new>/rootfs.ext4 && cp -c dosbox-test.bak/rootfs.ext4 <new>/rootfs.ext4`. Do **not** copy
  `rootfs.json` (it points at the source container's path). A `.bak` clone is an older snapshot and is
  **missing newer helper scripts** — copy `ks.py doskey.py dostype.py doslowsype.py vread.py screen.sh
  start-stack.sh` in from the live container.
- **Emulator:** dosbox-automation 0.85.1 at `/root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/`, headless
  under Xvfb `:99`.
- **REST API** `http://localhost:8386`; token `/root/.config/dosbox-automation/webserver/api_token`.
  Auth = `Authorization: Bearer <token>` **plus** `-H "Host: localhost"`; `?token=` and `X-Api-Token` 401.
  Call from inside the container — the host-published port may not answer. Needs
  `webserver_bind_address = 0.0.0.0` **and** `webserver_allow_remote = on` in `[webserver]`.
  `GET /api/v1/video/text` · `/video/frame` (**JPEG**, `FF D8 FF E0`, 720×400; `?mode=raw` = native
  framebuffer) · `GET|PUT /api/v1/memory/<seg>/<ofs>/<len>` (raw bytes, hex or decimal) ·
  `POST /api/v1/input/type|/sequence` · `/drive/swap` · `/control/shutdown`. Swagger `/api.html`, and the
  full endpoint list is at **`/openapi.json` at the ROOT** — `/api/v1/openapi.json` is 404. `GET /api/v1/status`
  is the cheap liveness call (`running`, `is_booted`, `is_shell`); `/api/v1/cpu/cycles` reports the cycles in
  force, which **must be recorded with any timing figure** because tick timings are machine-relative
  (`dosbox-test` is `mode=modern`, `real_mode=3000`). **The port is 8386 inside the container** — 8080 answers
  nothing. `POST /api/v1/script/load` + `/script/start` run Lua (`dosbox.type(...)`) if typed keys misbehave.
  **Token regenerated on every DOSBox start, deleted on clean shutdown** — missing token file = "not
  running", not "auth broken". The tool pipeline redacts `$(cat …/api_token)` to `***`; read it inside a
  Python helper (`open(path).read().strip()`).
- **Guests:** both images are **83,993,600 B raw**, single partition **active `0x80` at LBA 17**, and
  **`-chs 965,10,17` is exact for both** (965 × 10 × 17 × 512 = 83,993,600). mtools offset `@@8704`.
  Boot sectors read `MSDOS3.3` / `MSDOS5.0`, `hidden=17`. Mounted `-t hdd -fs none`; both confirmed
  booting to `C:\>` (6.22 also launches EDIT.COM, by readback).
- **Boot is done by the conf's `[autoexec]`, not by a script.** Both containers' confs carry
  `imgmount 2 /dos/<image> -t hdd -fs none -chs 965,10,17` then `boot -l c`, so `start-stack.sh` alone
  boots straight to `C:\>` — **there is no `Z:` prompt to catch**. The old `boot*.sh` scripts waited for
  `Z:`, never saw it, and then typed `mount` lines as keystrokes into whatever was in the foreground
  (measured 2026-12-02 against a running MARKIT — it looks exactly like a startup-paint bug and is not
  one); they are **deleted** (2026-12-19 cleanup) — do not recreate them. **Never mount a floppy at
  boot** (see the A: bullet: boot-time `imgmount 1` gives an unreadable A:; swap it in at runtime instead).
- **Reboot cycle:** `POST /control/shutdown` → ~8 s → confirm no non-`Z` dosbox row →
  `container exec -d <c> /root/start-stack.sh` → token reappears in 10–40 s → guest is at `C:\>` within
  ~20 s. It can stall at "Booting from drive C…" on the first try after a fresh stack: shut down cleanly
  and repeat.
- **Helpers:** `/root/dostype.py "cmd"` (types + Enter; never hand-roll curl JSON) ·
  `/root/doskey.py <key>…` (raw keys, **no Enter** — the tool for menus; unknown names exit silently
  sending nothing; `pagedown` invalid → `pgdn`) ·
  `/root/screen.sh` (80×25, **bash**) · `python3 /root/vread.py [seg] [len]` (text screen from `0xB800`,
  every even byte — works while the app runs) · `/root/start-stack.sh` (idempotent; only when the GUI is
  needed).
  ⚠ **`doslowsype.py` and `ks.py` are NOT installed** in `dosbox-test:/root` (checked 2026-12-24) — they
  are in `tools/container/` only. Copy them to `/root/` before calling them: `doslowsype.py "<text>"
  <cps>` (10 cps no drops, 30 cps drops) and `ks.py <key>` (**delivery-checked**, 3 retries,
  DELIVERED/dropped). `ks.py` is additionally documented broken elsewhere in this file — read that
  before trusting its DELIVERED.
- **The screen gates live in `tools/gates/`**, not in `/root/`: `run_gates.sh` runs them from
  `/root/tools/gates/`, and that directory is the canonical copy. `tools/container/` still holds older
  standalone versions of `menugate.py`, `themegate.py`, `fxopen.py` and `wrapgate.py` — those back up the
  dead `/root/*.py` copies and are **not** what the matrix executes. They predate `gatelib` and still
  snapshot the bearer token at import, so do not run one and assume you ran a gate.
- **`tools/container/` is the backup of the harness scripts** (consolidated 2026-12-19: obsolete boot
  scripts and superseded per-iteration loops deleted, current gates and drivers synced from the live
  containers; pruned again 2026-12-24, now 34 files). They run from the container's `/root/` and nowhere
  else, so **restore = copy them back to `/root/`** and run with `bash` / `python3` (several are not
  executable). Most are from `dosbox-test`;
  `gen_shells.py` / `compile_shells.sh` / `run_rmdiff2.py` (the RM-block differential gate drivers) come
  from `dos622-test`. Beyond the helpers above it holds **`gapi.sh`** (API wrapper: status/mem/key/type/
  frame/shutdown — the graceful-shutdown route), **`h.py`** (shared API helper library the drivers exec),
  **`functest.py`**, the bench drivers **`b61run.py`** + **`b6p4loop.sh`** (the loop
  pattern; one variant per run) + **`raben.sh`/`rarun2.py`** (RM-block A/B bench), and the size rig
  **`mapagg.py`** · **`symsize.py`** · **`symsize2.py`** · **`symdiff.py`**. **Losing a container only
  costs these if the dir is stale — copy back any fix you make in `/root/`.**
- **Snapshots:** stop → `cp -c …/containers/dosbox-test/rootfs.ext4 <local>` (**never Dropbox**); revert =
  stop → `rm` + `cp -c` back → start. **Those run on the Mac** — `-c` is BSD `cp` clonefile; the container's
  GNU `cp` has no `-c` (`invalid option`, measured 2026-12-02), so an in-container image backup is plain
  `cp`. Revert to **`~/markit-dos33-devready/`** (baseline + FPC cross-compiler + mtools + helpers);
  `~/markit-dos33-snapshot/` = bare baseline. Both predate recent work:
  **re-stage sources from the repo after any revert.** `container commit`/`container export` are broken
  (exporter chokes on the sparse 550 GB rootfs) — the file swap is the only route. GNU tar cannot untar
  macOS-made archives here (xattrs → `Cannot open: Function not implemented`): push files individually.
- Stale X11 locks survive a stop; `start-stack.sh` clears `/tmp/.X99-lock` and `/tmp/.X11-unix/X99` first.
  After `container start` only `sleep infinity` runs — start the GUI stack explicitly. `start-stack.sh` can
  report "already running" with only **zombies** left (PID 1 is `sleep`, never reaps): check
  `ps -eo pid,stat,comm | grep -w dosbox | grep -v Z`. **Never two DOSBox instances** (`Unauthorized`,
  empty API replies). `pgrep -x dosbox` matches zombies, so "is it running?" always says yes — filter `Z`.
  `pkill -f dosbox` inside `container exec dosbox-test …` **kills your own shell** (exit 143: pattern
  matches the exec command line) — kill by PID from `ps -eo pid,stat,comm`.

## Reading the guest
- `/video/text` **does** work while the app runs — re-measured 2026-12-02: it returned MARKIT's full text
  area and its `/P` telemetry status row correctly, twice, with the app live. The old flat claim that it
  "shows nothing while the app runs" was an over-generalisation of the real failure modes, which are
  intermittent: it can lag 1–2 s, go blank, return garbage, 500 while wedged, or return a **previous boot**'s
  data. `screen.sh` shares those modes. Treat both as unreliable-but-useful for a quick look; **files remain
  the only channel to trust for a measurement**, and `vread.py` (memory read of `0xB800`) is the fallback
  when the text endpoint is being sulky.
  `GET /api/v1/memory/0x40/0x6C/2` (BIOS tick, 18.2 ticks/s) reads live — the hang detector.
- **The `0xB800` memory API is unreliable for MARKIT specifically** `[MEAS 2026-12-05]`: it returned
  stale command-line data, not the live screen, and in-place file overwrites read back stale/0-byte.
  Verify save bytes via **fresh-filename Save As + re-open detection** (or a real VM), never the
  `0xB800` dump or an in-place `mtype`.
- Better than vision: read 4000 B from `0xB800` (colour) or `0xB000` (mono) over the memory API, take every
  even byte — no GPU, no vision calls. Frame pulls via `container exec … cat f.png > local` get banner junk
  prepended: strip to the magic bytes.
- **Scrollbar rows read back as `°` (`$B0`) in text readback, with invisible arrows** `[MEAS 2026-12-04]`:
  the track is light shading (`$B0`, which prints as `°`) and the arrows are `$1B`/`$1A` — ESC/SUB control
  characters that `vread.py` prints as nothing — so the h-scrollbar row looks like `³°°°…°³` and the thumb
  (a space) is indistinguishable from track gaps in a text readback. Verify scrollbar geometry from the
  attribute plane (odd bytes of the `0xB800` dump: track `$B0:aBody`, thumb `20:iBody`, arrows `$1B`/`$1A`),
  never from the text.
- **For an attribute question, scan for runs of one attribute rather than reading text.** A ~15-line script
  over `GET /memory/0xB800/0/4000` that prints every maximal run of a given attr inside a cell range —
  `aread.py` prints `char:attr` for a rectangle; the run variant prints
  `row N cols a-b (n cells) 'text'` and prints `clean` when there are none — names the exact cells, catches
  stale shading that a screenshot hides, and works while the app runs. This is how selection rendering
  (`$70` = `AT_INV` inside the text area only, so chrome's own `$70` cannot fake a result) was verified.
  `[MEAS 2026-12-02]`
- **⚠ `machine=` lives in the `[dosbox]` section, NOT `[dos]`.** A `[dos] machine=cga` line is **silently
  ignored** — measured 2026-12-03: with it in `[dos]`, `EGAID` output was **byte-identical** to the `svga_s3`
  run (still `AX=1A00 => VGA-class`); moved to `[dosbox]` it took effect at once (`AX=1A00` echoes, no `C000`
  video ROM, `40:63` still `$3D4`). **So every "measured under `machine=cga`/`hercules`" claim in this file that
  predates 2026-12-03 was taken with the switch ignored, i.e. on the default machine — re-measure before
  repeating any of them**, including "mode 3 renders attribute nibbles swapped" and "mode-7 reverse video
  renders on `svga_s3`, not `machine=hercules`". Correct switching: prepend
  `[dosbox]` newline `machine=cga|hercules|svga_s3` to the **container's**
  `.config/dosbox-automation/dosbox-automation.conf` (back up first), then full stack restart — a conf edit
  needs DOSBox to restart, not just a guest reboot. This DOSBox still does not reproduce adapter *rendering*
  (see *Harnesses & validation* in `rules.md`); use a VM for how an attribute looks.
- **DOSBox does implement INT 10h `AH=12h BL=10h`** (the EGA info call) — `tools/vmprobes/egaid.pas`,
  `[MEAS 2026-12-03]`: default machine answers `BH=00 BL=03 CH=00 CL=09`; `machine=cga` leaves the sentinels
  alone (`BH=FF BL=10`) and echoes `AX=1A00`, i.e. **a correct CGA negative**. So the EGA-vs-CGA ladder IS
  partly container-checkable — the CGA half proves the test does not lie the other way. **The positive was
  measured on the EGA 86Box VM** `[MEAS 2026-12-03]`: MarkIt's About line reads `[EGA]` there (agreement with
  86Box's EGA BIOS; the VMs are the project's hardware stand-in — there are no physical machines). An earlier
  note here claimed DOSBox did not implement the call at all;
  that was measured with the selector in `AL` and `BL=$EE`, an undefined subfunction, so it was measuring a
  call that was never made — see *Video detection* in `docs/harness-86box.md`. Same probe, still true: DOSBox's `F000` has no
  `'IBM RUNTIME CONFIG'` anywhere in the segment (full-segment scan), and on the default machine its `C000`
  video ROM is 32,768 B with `C000:001E=49` (absent entirely under `machine=cga`).

## Input
- `POST /api/v1/input/*` returns `200 {"events_scheduled":N}` and **silently drops** keystrokes (~50% even
  2–3 s apart); a rejected keystroke is lost. **Never assume a key landed** — read the BIOS keyboard-buffer
  head `0040:001A` before and after: head advanced and tail caught up = consumed; **head frozen across
  retries = guest wedged**. A wedged guest swallows typed commands into the hung app, so a "successful"
  relaunch may be the old frozen screen — **reboot before every test run**.
- Injected keys **do** reach a running app (`esc` exits cleanly): a valid fast TUI loop with
  delivery-checked keys. A pager left open swallows the next command — clear it, re-issue. `dostype.py`
  appends Enter and can execute the highlighted menu item; `doskey.py` alone cannot tell a dropped key from
  an ignored one. Tab works; Shift+Tab is untested, not a known failure (see the next two bullets).
- **Named keys work — via `/input/sequence`, not `/input/key`.** `POST /api/v1/input/key` is **404**
  (re-measured 2026-12-02 with `KBD_tab`), but `POST /api/v1/input/sequence` answers
  `200 {"events_scheduled":N,"status":"ok"}` and takes explicit press/release events named `KBD_*` — which
  is exactly what `ks.py` / `doskey.py` send. So **`esc tab back del end home up down left right pgup pgdn
  ins f1 f2 f10`, letters and digits are all expressible, and they do land**: `a tab b`, `back`, `del`,
  `home`, `end` and `f1` were each confirmed by rendered effect in EDIT.COM, not just by the API reply.
  The old line "only `/input/type` works, so F10 / Tab / Backspace cannot be verified at all" was wrong
  about the endpoint and is deleted. `[MEAS 2026-12-02, dos622-test]`
- **Modifiers work, and `Alt+<letter>` does NOT wedge DOSBox — the old claim was false.** Measured
  2026-12-02 with `tools/vmprobes/keydump.pas` (`dosbox-test`, DOS 3.30), 21 sent / 20 logged: `Shift+Tab`
  = `AL $00`, scan `$0F`, `f17 $02` · Shift+arrows/Home/End = `AL $00`, scans `48/50/4B/4D/47/4F` ·
  Ctrl+Z/Y/X/C/V = `$1A/$19/$18/$03/$16`, `f17 $04` · `Alt+letter` = `AL $00` + letter scan, `f17 $08`,
  **7/7 delivered**. **13 Alt sends, every one HTTP 200, MARKIT alive throughout.** So selection keys, the
  clipboard/undo bindings and the menu contract are all **container-testable**; VM-only is re-confirming the
  encodings on a real BIOS. ⚠ `Ctrl+Ins` read `f17 $84` *before* `Intr()` and `$02` *after*, so an extended
  key that carries a modifier can lose it if sampled after — keep `Ctrl+Ins`/`Shift+Del` as secondary
  aliases. Fallback if injection ever does fail: poke `0040:17` and write `(AL,scan)` pairs into the BIOS
  ring at `0040:1E`, bumping the tail at `0040:1C`. **⚠ `[MEAS 2026-12-04]` this fallback is NOT usable in
  the container for MARKIT:** a direct ring write desyncs DOSBox's keyboard state and MARKIT replays
  buffered keys into a runaway (rock-stable when the ring is left alone), and it reads a stuffed entry as
  `[char,scan]`, not `[scan,char]`. Ring-stuffing is a VM-only technique here.
- **`Shift+<arrow>` IS container-testable — the old "VM-block hand test" claim was FALSE (2026-12-09).**
  The cause of every earlier negative result: `doskey.py` combos fire shift-make/arrow/arrow-break/shift-break
  as one **burst**, so the ISR has cleared `0040:17` before the app samples it. **Timed injection works:**
  `/root/holdsel.py` (shift press → 0.5 s pause → arrow → pause → release) forms a real 28-byte selection
  and `Ctrl+C` reports `Copied`. A/B proof: burst-after-reset gives `Selected 0 bytes`; held gives the span.
  **Rule: for any modifier-held test, never trust a burst — separate the make from the use with a pause.**
- **`/api/v1/input/type` schedules a replay chain (~`delay_ms` per char); a key event fired mid-chain
  returns HTTP 409 "Replay already in progress".** Wait proportional to the text length
  (~0.15 s/char + margin) before sending the next event. `[MEAS 2026-12-10]`
- **`ks.py` "DELIVERED" does NOT mean the key did anything.** The check is the BIOS keyboard-buffer
  head/tail, so it proves only that a scan code entered the buffer and left it — not that the app acted.
  Measured in EDIT: `f2`, and `f10` followed by `enter`, each reported `DELIVERED (head 20->22, tail 22)`
  and produced **no visible effect**, while `f1` opened `HELP: Survival Guide`. Function keys therefore do
  reach the guest, and a silent function key is a real outcome rather than a dropped key. Discriminate
  with rendered text, never with the delivery line. `[MEAS 2026-12-02]`
- **⚠ The converse bites: when the expected result is ABSENCE, a dropped key looks exactly like a pass.**
  Measured 2026-12-02 driving MARKIT's selection keys — a `doskey.py` pair of `shift+up` delivered one of
  two, and the screen still showed a selection, which read as a bug until the readback showed the second key
  never arrived. So: for an assertion of the form *"the highlight is gone"*, send with `ks.py` (delivery-
  checked) and read the screen anyway; for *"N cells are highlighted"*, a `doskey.py` batch is safe and
  fast, because the observed span length proves how many keys landed. `[MEAS 2026-12-02]`
- **Menu navigation without Alt** has been driven in MARKIT in-container (prior agent, **not re-verified
  here**): `f10` → `right` → `enter` → `down` → `enter` reached Help → About. `vread.py` reads characters
  only, so menu *focus* is an attribute and invisible in the readback — confirm from what appears next.
  The same `f10`/`enter` pair produced no dropdown in EDIT.COM, so do not assume the two apps agree.
- **`alt` via the API is flaky; `f10` is the reliable menu-bar route.** `alt` often reports `dropped`
  yet lands with a delayed head update — and a big head jump on the NEXT key means the `alt`+key pair
  was enqueued together, both landing. Drive the menu bar with `f10` (the code's own XT fallback) and
  discriminate with rendered text. `[MEAS 2026-12-04, dosbox-test]`
- Keystrokes at a `C>` prompt are unreliable even through `ks.py`: two commands merged into
  `DFCHECK > DFLOG.TXTCFDUMP > CFLOG.TXT` with every key reporting DELIVERED (the head advances for both
  Enters, so the delivery check lies). **Anything that must run goes in `AUTOEXEC.BAT` and boot** — zero
  keystrokes, `ECHO … DONE` confirms completion, restore `AUTOEXEC.BAT` to a single `\r` afterwards. Never
  fire two `doslowsype` bursts back to back (they collided into `mount c …boot -l c`).
- **Key-injection batches > ~9 keys can hang the shell call** `[MEAS 2026-12-04]`: a 25-key `doskey.py`
  batch timed out the `container exec` and two agents then looped re-running it. Keep batches ≤ ~9 keys;
  after any timeout, read the screen (`python3 /root/vread.py`) before sending more keys — the guest may
  have consumed part of the batch.
- **Even a "fully dispatched" batch can be dropped in-guest** `[MEAS 2026-12-09, dos622-test]`: an
  18-key `doskey.py` batch (34 events, API reported all dispatched, replay log "chain complete")
  delivered only the FIRST key to MARKIT — the Find dialog opened, every later key was lost. The BIOS
  keyboard ring is 16 bytes (8 entries) and MARKIT's dialog loop repaints per key, so it cannot drain
  the ring faster than the replay feeds it. Keep batches ≤ ~6 keys while the app is in a per-key
  repaint loop (dialog, browser), and read the screen after each batch; a silent no-op that looks like
  a bug is usually a dropped key.
- **Test binaries need 8.3 names** on DOS 3.3. `dir /p` and `more` swallow injected keystrokes — use plain
  `dir`. **A program that prints and exits beats one that waits for a key.**
- Headless DOSBox's CON device fails: a `WriteLn` program dies after ~a dozen lines with `General Failure
  error reading device CON` + `Abort, Retry, Ignore, Fail?`, then waits for a key. **Probes log to a FILE
  on C:** (`Rewrite`/`Append` + `WriteLn` + `Close` per line), read host-side with `mtype`. Short prompt
  output is fine; long output is not.

## Mouse

**The container is a full mouse + wheel testbed.** Both injection paths deliver motion, button presses
and wheel deltas to a guest driver, so mouse *logic* is developed and verified here; only adapter/
feel questions need a VM.

- **Measured A/B `[MEAS 2026-12-03]`, three `MPROBE` runs in one boot** (CTMOUSE 2.1b4 + `/O` over MS
  Mouse 9.01): XTEST path, 48 relative moves + 2 clicks + 5 wheel steps →
  `moved=Y x=104..632 y=24..192 presses=2/0 maxwhl=1`. REST path (below) →
  `moved=Y x=104..632 y=24..192 presses=4/0 maxwhl=3`. **Control, no injection →
  `moved=N x=104..104 y=24..24 presses=0/0 maxwhl=0`** (1644 samples). Press counts equal the number of
  clicks sent, which is what makes it a measurement and not noise.
- **Driver stack.** MS Mouse Driver 9.01 on COM1 answers INT 33h (`AX00` → `FFFF BX=2`,
  `AX24 ver=09.01 type=02 irq=04`, `AX26 maxx=027F maxy=00C7` ⇒ **8×8 px cells** = `(max+1)/80`,
  `(max+1)/25` — derive the cell size from `AX=0026`, never assume it). `CTMOUSE` 2.1b4 layers over it
  (*Installed at PS/2 port (wheel present)*, `AX24 ver=07.05 type=04 irq=00`) and adds the wheel:
  `AX=0011` → `AX=574D` (`'WM'`), `CX` bit 0 = wheel attached; `AX=0003` then returns `BH` = signed wheel
  delta. `CTMOUSE /U` removes it and restores the driver underneath — no `AUTOEXEC.BAT` edit to A/B them.
- **⚠ `CTMOUSE /O` is required for the wheel.** Plain `CTMOUSE` answers `AX=0011` with `CX=0` — no wheel
  device — and wheel events produce nothing (`maxwhl=0`). With `/O`: `CX=1` and both injection paths
  produce real deltas. `CTMOUSE` is GPL-2.0: the published `WHEELAPI.TXT` is the interface contract, no
  code is copied (clean-room, same rule as FreeDOS EDIT).
- **REST `/input/sequence` mouse events work** (`tools/container/rmouse.py` → `/root/rmouse.py`,
  `move|click|wheel`). Schema is in `/openapi.json`: `{"events":[…]}` of
  `{"type":"mouse_move","x_rel":N,"y_rel":N}` — **relative only, there is no absolute positioning** —
  `{"type":"mouse_button","button":"left|right|middle","pressed":bool}` (**only those three names**; a
  `wheelup` button name is a 400; wheel is `{"type":"mouse_wheel","delta":N}`), each optionally with `t`
  (ms, scheduled on the PIC timer). A **409 Conflict** means a sequence is still in flight — space POSTs
  out, do not treat it as "mouse unsupported".
- **XTEST also works** — `libXtst` via Python `ctypes`, no installs:
  `tools/container/xmouse.py` (`move dx dy n` / `abs x y` / `click btn n` / `down btn` / `up btn` /
  `keys "text"` / `query`) on `DISPLAY=:99`. **X buttons 4/5 are wheel up/down.** Use it when the REST API
  is busy. `down`/`up` hold a button, which is the only way to make a drag: `down 1`, `move`, `up 1`.
- **`abs` does NOT move the guest pointer** `[MEAS 2026-12-03]` — an XTEST absolute warp leaves the driver
  reading `80,25` unchanged, because a DOS driver integrates **relative** mickeys and never learns where the
  X cursor is. Only `move` walks it, so a scripted drag must **dead-reckon from where the pointer already
  is**. Over-clamping parks it at cell `80,25`, off the text area, where the app correctly ignores every
  click — which reads as "the mouse is dead" and is not.
- **⚠ CALIBRATE THE POINTER EVERY BOOT — the X-px-per-cell ratio is not stable.** Measure it against the
  app's own `/P` telemetry (`M col,row …` on the menu row) rather than trusting a recorded figure: move a
  known amount, read the cell, divide. Two boots, same container, same conf: **4 X-px per column and 8 per
  row** on one, **8 per column and 16 per row** on another `[MEAS 2026-12-03, both]` — exactly 2×, which is
  a window-scale difference, not a driver difference. Dead-reckon from the cell the telemetry reports,
  never from where the last script assumed the pointer was.
- **The wheel reaches the app, not just a probe** `[MEAS 2026-12-03]` (CTMOUSE `/O`, MARKIT `/P`):
  XTEST buttons 4/5 and REST `mouse_wheel` both scroll the view and raise the `/P` wake counter. Under
  MS MOUSE alone the app stays **inert** to the wheel (`wheelapi=N wheeldev=N` measured) — no phantom scroll.
- **⚠⚠ THE PROBE TRAP.** `INT 33h AX=0000` is **Reset Mouse System**: it zeroes the motion counters,
  recentres the cursor **and restores the default cursor range**, so a probe that calls it can neither see
  prior motion nor observe a range some earlier program set. `AX=000C` **writes** the position.
  **`AX=0007` and `AX=0008` are WRITES too** — DEFINE horizontal/vertical cursor range (RBIL `M-330007`/
  `08`; Microsoft Mouse Programmer's Reference functions 7/8; CTMOUSE's dispatch table `hrange_07`/
  `vrange_08`). `tools/vmprobes/mchk7.pas` called both with `CX=DX=0`, believing they read the range: it
  clamps the driver cursor to the single point `(0,0)` on every run and can never see motion. **Every
  "no injected motion reaches the guest" reading ever taken with `mchk7` (or `mchk1`–`mchk6`) is void** —
  that clamp is exactly the signature those runs reported. **`tools/vmprobes/mprobe.pas` is the
  instrument**: `MPROBE [logfile] [N]`, and `N` mode writes *nothing* at all (no `AX=0000`, no `AX=0001`).
  Read-only evidence = `AX=0003` (position / buttons / wheel), `AX=000B` (mickeys), `AX=0005`/`0006`
  (press / release counts), `AX=0026` (max virtual coords), `AX=0011` (wheel capability — unassigned in
  RBIL, so a driver that lacks it echoes `AX` back and is unharmed). **A change in a mutable field is not
  evidence of motion unless the probe provably did not write it.**
- **Cell size is 8×8 on BOTH drivers here** `[MEAS 2026-12-03]`, measured in `N` mode so nothing was
  written: MS MOUSE 9.01 and CTMOUSE 2.1b4 both answer `AX=0026` with `maxx=027F maxy=00C7` → 8×8. Do **not**
  write down "the MS driver gives 8×16": that claim was made and is wrong. Deriving the cell from `AX=0026`
  is still mandatory — it is what makes the app correct on a driver that answers differently — but the
  container cannot exercise that case, only confirm the two drivers it has.
- **`AX=000B` mickeys are not dependable evidence of motion** — they read 0 on MS Mouse 9.01 while the
  position was changing. Position and the press counters are the evidence.
- **A driver that is installed and answering is NOT evidence a mouse works** — every driver here answered
  `AX=0000` with `FFFF` long before any packet arrived. Check the BIOS tick (`0040:006C`) or a moving
  sample count to separate "no motion" from "stale readback".
- **Settings that matter.** `[serial] serial1 = mouse` enables the COM1 mouse; `[mouse] com_mouse_model`
  sets the serial model (`2button` = Microsoft); `[mouse] mouse_capture = onstart` captures at startup
  (`onclick` is the default and a headless Xvfb never clicks). **`dos_mouse_driver` is the deprecated
  name — it silently does nothing;** the live name is **`builtin_dos_mouse_driver`**. Setting it `true`
  leaves no other driver to blame, so use it to test the built-in path and nothing else.
- **⚠ The built-in DOS mouse driver cannot be used here.** Per the DOSBox Staging manual it **is
  auto-disabled when booting real MS-DOS**, which is exactly what `boot -l c` does. Measured: with
  `builtin_dos_mouse_driver = true` and `MOUSE.EXE` removed from `AUTOEXEC.BAT`, the guest has **no
  driver at all** — INT 33h vector `0019:40D2`, `AX=0000` → `AX=0`. The log still prints
  `MOUSE (DOS): Built-in driver is simulating a 2 buttons model`, which means nothing. **A real DOS
  driver must be loaded** (`MOUSE.EXE`, or `CTMOUSE.EXE`, which auto-detects and installs at the PS/2
  port). `[MEAS 2026-12-03]`
- **Reading one line back out of a probe log without a shutdown:** `find "SUMMARY" C:\X.LOG` prints it to
  CON (a few lines is under the CON failure limit) and `vread.py` reads it off screen — no graceful-shutdown
  /`mtype` cycle. DOS FIND **requires the quotes**, and they do not survive nesting through
  `container exec bash -c '…'`: use `/root/q.sh <string> <file>` (`tools/container/q.sh`), which quotes them
  through `dostype.py` intact. Unquoted → `FIND: Syntax error`.
- **⚠ Probe program names must be 8.3.** `MOUSECHK2` (9 chars) is silently **not run** by DOS 6.22, and
  the failure looks exactly like "the probe printed nothing". Also `mtype`/`sed` pipelines that build
  `AUTOEXEC.BAT` **must** `test -s` the file before `mcopy`: a failed `sed` once wrote a **0-byte
  `AUTOEXEC.BAT`** to the guest image.

## Files and disk images
- **`container cp` WORKS — both directions, binaries included, and it creates missing destination
  directories** `[MEAS 2026-12-09, CLI 1.7.1]`: a 233,174 B `.EXE` came back md5-identical and a text file
  went both ways into a directory that did not exist yet. It needs a **running** container: stopped, it fails
  `invalidState: "container dosbox-test is not running"`, which is what made this read as "no `container cp`".
  `container start dosbox-test` first.
  Fallbacks, all still valid: push `container exec -i <c> bash -c "cat > /abs/path" < local` (**`-i` is
  mandatory** — without it stdin is not forwarded: destination empty, and `bash -s <<'EOF'` runs *nothing*
  while looking like a no-op; the destination directory must already exist), pull binaries via
  `container exec <c> base64 <file>` then `base64 -D` (`cat` yields 0 bytes for binary; text is fine).
  **Pushing a binary through `cat >` is NOT safe either** — measured 2026-12-24: a 325,410-byte EXE
  landed as 323,584 B and a second as 320,512 B, no error, exit 0. Push binaries as base64 text
  (`base64` out of the build container, `cat >` the `.b64`, `base64 -d` in the run container) and
  **md5-verify both ends** — the two runs that would have been compared against those files were
  already queued. Text (`.pas`, `.py`, `.sh`) pushes fine through `cat >`.
  Host `mktemp -d` is unreachable from the container — stage into a fixed host dir. **Host has no mtools**:
  do image work in the container, base64 out.
- **Wipe and reformat a disk image every time a new build goes on it** (both images); never accumulate
  binaries on a scratch disk. Deploys still need the user's explicit word.
- **⛔ Never `mformat -C` an existing image** — `-C` means *create*, and as a "does mtools work here" probe
  it **truncated the hand-test deploy floppy to 0 bytes**. Never use a destructive-looking tool as a capability
  probe (`mdir -i` is the probe). No image backups — the deploy floppy is disposable (user, 2026-12-10);
  a wrecked image is rebuilt from source.
- **`mlabel` with no volume-label argument goes INTERACTIVE and on EOF WRITES AN EMPTY LABEL.** Read a label
  with `mdir -i IMG ::` (the `Volume in drive` line); re-md5 after **any** command that touches the image;
  if it changed, discard and re-copy from the known-good original rather than repairing it.
- **`MTOOLSRC` is mtools' CONFIG-file variable, NOT the image**: pointing it at an image makes every
  mtools command die with a config-parse "Syntax error … unrecognized keyword". Pass `-i <image>` per
  command (`mlabel -i IMG ::LABEL`, `mcopy -i IMG …`, `mdir -i IMG ::`). And `dosfstools` (mkfs.fat)
  does not survive a container recreate — reinstall it in any fresh box. `[MEAS 2026-12-10]`
- **`mkfs.fat` defaults are unreadable by DOS 3.3**: `mkfs.fat 4.2` on a 1,474,560 B image
  defaults to spc 2 / rootent 32 / FAT 5, which mtools reads perfectly while real DOS 3.3 reports
  **"Error in EXE file"** and every host-side check passes. Use the blessed
  `markit35.DSK` geometry and DIFF the BPB: `bps 512 · spc 1 · reserved 1 · nfats 2 · rootent 224 ·
  totsec 2880 · media 0xF0 · secsperfat 9 · spt 18 · heads 2 · hidden 0`, i.e.
  `mkfs.fat -F 12 -s 1 -r 224` (verify `fsck.fat -v`). `-S 2` is a trap: "sector size as a power of two",
  aborts `Bad logical sector size : 2` and **leaves a zeroed image** — check the BPB isn't all zeros.
  `mkfs.vfat -s` is sectors-per-cluster, not per-track; `mformat -f 1440` needs the file **exactly**
  1440 KiB. **Verification standard for any image: boot DOS and RUN the program off it** — an mtools
  round-trip only proves mtools agrees with itself.
- **⚠ `mcopy -o` over an EXISTING file can leave the EXE FRAGMENTED — check
  cluster chains after any in-place refresh `[MEAS 2026-12-03]`.** Refreshing a
  test floppy by overwriting `MARKIT.EXE`/`EGAID.EXE` with a **larger** build
  left both non-contiguous (the new tail spilled into clusters already claimed by
  other files), which every host-side check passes happily. **Rebuild the image
  instead of overwriting it:** extract all files, `dd` a fresh 1,474,560 B image,
  `mkfs.fat -F 12 -s 1 -r 224 -i 4028609E -n MKTEST_A`, then `mcopy` the files in
  — on a fresh volume mtools allocates from the first free cluster, so every file
  lands contiguous. Verify by walking the FAT12 chain per directory entry and
  asserting each chain ascends by exactly 1 (root dir at sector
  `reserved + nfats*secsperfat`; a cluster is 12 bits packed 2-per-3-bytes, odd
  entries take the high nibble). **`mkfs.fat`'s volume-id flag wants bare hex —
  `-i 4028609E`, not `-i 4028-609E`, which dies with `Volume ID must be a
  hexadecimal number`.** Then `fsck.fat -v`, md5 every file back out of the image,
  and diff the BPB against the blessed `markit35.DSK`.
- **⚠ `mcopy -ma ::/*` silently TRUNCATES binaries when extracting** `[MEAS 2026-12-03]`: the `.MD` fixtures
  came out at the right size but every `.EXE` came out at a fraction of it (MARKIT 17,825 B of 175,668 B),
  with no error and no warning. **Extract one file at a time** (`mcopy -i IMG ::NAME NAME`) and check each
  size against `mdir` — that returned every file byte-identical. Do not conclude from a wildcard extract that
  a disk is corrupt; it was the extraction, not the disk.
- **mtools:** every command needs `-i <image>` (else `Drive '::' not supported`). `mcopy` silently refuses to
  overwrite without `-o` — pass `-o` **and verify the byte count** with `mdir`. `mdel` prompts and reads
  answers from the piped script, swallowing every later line: `mdel … </dev/null`. `mdir` separates name
  and extension with **spaces**, so `grep '\.LOG'` finds nothing — grep `" LOG "`.
- **⚠ A file destined for a DOS 3.3 guest needs an 8.3 name and mtools will NOT stop you:** `mcopy` of a
  10-character name writes an LFN entry plus an `ATTRSW~1` alias, `mdir` shows it happily, and real DOS 3.3
  answers **`Bad command or file name`** `[MEAS 2026-12-03]`. Check the base name is ≤ 8 characters before
  staging (`SWATCH.EXE`, not `ATTRSWATCH.EXE`).
- **Stage into a FRESH filename and check the byte count before `mcopy`:** a `/tmp/ae2.bat` left over from
  another agent's session (20 B of an old probe batch) silently beat a `|| printf "\r\n"` fallback, so the
  "restored" `AUTOEXEC.BAT` was 20 B and looked fine in `mdir` until its size was read. The container's
  `/tmp` is shared and full of other agents' files. `[MEAS 2026-12-02]`
- **Pull an image with `base64` as the ONLY output of its own `container exec`** — piping `mdir`/`od` lines
  down the same stream produced a decode 27 bytes short that still "worked"; verify the decoded **byte
  count** and **md5** against the container's `md5sum` before writing anything back. `[MEAS 2026-12-02]`
- **`C:`'s FAT16 root directory fills up**: mtools says `No directory slots` while `mcopy` keeps printing
  `Copying …` for what fit — a half-staged batch that looks staged. `mdel -i /tmp/cpart.img "::*.LOG"
  "::*.HTM" "::PEX*.EXE"` before staging, and **write the cleaned `cpart.img` back to `322-raw.img`** (a run
  script opening with `dd if=$IMG of=$P` re-extracts the old directory over your cleanup).
- Reading an **existing** file from a mounted image can return a **stale snapshot** (old clusters, even after
  a clean shutdown) — **write each run's trace to a fresh filename**; new files read back correctly.
  **To prove a guest rewrite of an existing file landed, read the directory entry's time stamp** (`mdir -i
  IMG ::` before and after): an advanced stamp is what makes a byte comparison of a rewritten file mean
  something rather than a re-read of the old bytes. `[MEAS 2026-12-02]`
- **A FAT16 directory entry's size stays 0 until the file is CLOSED**, and **DOSBox buffers guest writes
  inside its own process**: same file, three reads — guest running → 0 B; after `pkill -9 -x dosbox` → 0 B;
  after `pkill -TERM -x dosbox` → 1,064 B, complete. So **a 0-byte probe file is not evidence the probe
  crashed** — re-run anything resting on one. Have probes also print their verdict to the screen (no flush
  needed) — built into `tests/psprobe.pas`. `[MEAS 2026-12-02]`
- **A: reads fine, writes are ERRATIC** (a probe write once landed on the user's hand-test floppy). Never
  write to A:. **⚠ A floppy `imgmount`ed at BOOT is unreadable: `imgmount 1 /dos/x.DSK -t floppy` in
  `[autoexec]` booted DOS 3.3 to an A: where every read died with `General Failure` — the same image
  swapped in at runtime read clean and ran `A:\MARKIT.EXE` fine (measured 2026-12-03). To boot-test a
  staged floppy: boot C: normally, `drive/swap` it in, run it from `C:\>`.**
  `POST /api/v1/drive/swap {"drive":"A","image":"/abs/path"}` swaps A: at runtime — put
  throwaway binaries on a fresh 1.44 MB image and swap it in, skipping the ~90 s
  shutdown→`mcopy`→restart cycle; only the image swapped in must not be open. **An empty B: with A:
  unmounted loops "Insert diskette… strike any key" forever** (reboot-only) — never switch to an absent
  drive in a script. The `/dos/tl*.DSK` floppies read back `General Failure error reading drive B` in-guest
  despite byte-identical BPBs: **don't debug the floppy, stage probes on C:**.
- **To test cross-drive behaviour (document on `A:` while the current drive is `C:`):** put the test
  doc on a fresh 1,474,560 B `mkfs.fat -F 12 -s 1 -r 224` image under `/dos`, boot C: normally, and
  `drive/swap` it in — **never `imgmount 1` at boot** (unreadable, above) and **never
  `/dos/markit35.DSK`**, that is the hand-test deploy floppy. Launch the app with an `A:\` path.
  Reads from A: are reliable once swapped in at runtime (re-measured 2026-12-03: full 13-file listing +
  MARKIT loaded and painted off a rebuilt mktest image). **`ASSIGN A: C:` is NOT a substitute** —
  MARKIT loaded nothing and sat at "Untitled" with **no error message**, so a drive-redirect trick is not a
  stand-in for a real second drive, and a silent no-load is itself worth knowing.
- **VHD → DOSBox-usable raw:** `qemu-img` is already installed in the container (10.2.1) —
  `qemu-img convert -O raw in.vhd out.img`. The `disks/*.vhd` base images are **dynamic** VPC (`cxsparse`,
  80.1 MiB virtual); convert, then `imgmount` the **whole disk** with `-fs none` and `-chs 965,10,17` or
  DOSBox will not find the partition (partition at LBA 17 → mtools offset `@@8704`). Put `imgmount` +
  `boot -l c` in the conf's **`[autoexec]`**, never in typed keys — typing at the `Z:` prompt is
  unreliable. Conf backups in each container: `dosbox-automation.conf.orig` and
  `dosbox-automation.conf.pre-mouse.bak`.
- **`POST /api/v1/drive/swap` is gated by `mount_allowed_bases` / `mount_allowed_image_roots`** — both are
  `/dos` in these confs, so **a swap image must live under `/dos`** or you get `Blocked by mount policy`.
  **⚠ A runtime swap of a drive the guest has touched wedged DOS 6.22 outright** (BIOS tick at `0040:6C`
  frozen, screen frozen on the last frame, keys still reporting DELIVERED). Two swaps in quick succession
  was enough. **Stage probes on C: with mtools while DOSBox is down** — that is both safer and faster than
  the swap cycle. `[MEAS 2026-12-03]`
- No `MEM.COM` on the guest C:, and `CHKDSK` on the 32 MB FAT16 image takes >60 s (it ate a whole boot in
  `AUTOEXEC.BAT`) — never put `CHKDSK` in a batch other steps depend on. RAM size: BIOS word `0040:0013`
  via the memory API (reads 640 KB, no code). Free memory: `MemAvail` inside the program.

## Building
**Use `tools/build_dos.sh`** (`--repo <root> --out <dir> [--gh] [--bench]`): it prints
EXE size, DGROUP and md5 per flavour, builds each flavour in its own directory, refuses to run if a
`.ppu` sits in the source tree, and reproduces the deployed binary byte-for-byte (verified
2026-12-23 against build 73: MARKIT 260,828 B / DGROUP 43,994 / md5 `d1e7209b…`, MARKITGH 277,996 B
/ 44,594 / `3bf94fd7…`). The hand-rolled command below is kept as the reference for what the script
actually invokes.

**The bench build (`MARKITBK.EXE`) always carries `-dINVARIANT`** — there is no flag to turn it off,
and stock flavours never get it. It checks that all seven per-line arrays match the document at every
shape change and every paint, and the bench log ends with `shadow checks=… failing=…` plus a named
line per array. **A bench log without `failing=0` prints `BENCH INVALID` and is not evidence:** a
mis-sized array makes a guard skip its work silently, so the timings describe a document no real
load produces.

**Full DOS build (LARGE model):**
```
cd /root/tui   # markit.pas + mdstate.pas + cmark.pas + cmarkutil.pas + undotape.pas + mdspan.pas
               # + entities.inc + casefold.inc + punctsym.inc
rm -f cmark.ppu cmark.a cmarkutil.ppu cmarkutil.a markit.a markit-large.exe
/root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Xm \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl \
  -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl-console \
  -Fu/root/tui -o/root/tui/markit-large.exe /root/tui/markit.pas
echo "COMPILE_EXIT=${PIPESTATUS[0]}"   # MUST verify 0 — `tail` in a pipe hides the real exit code
```

**DGROUP tracking — every build, both flavours:** add `-FM` to the command above and sum the
map's DGROUP-group segment sizes:
`python3 -c "import sys;print(sum(int(l.split()[4],16) for l in open('m.map',errors='ignore') if len(l.split())==5 and l.split()[2]=='DGROUP'))"`
DGROUP is a HARD 65,536 B ceiling: over it the link is a fatal `Data segment "DGROUP" too large`,
not a warning. **`-WmLarge` is LARGE: far code AND far data** (corrected 2026-12-23 -- this line
used to say "far code, near data", which is COMPACT, and is wrong: the generated assembly loads
every global as a dword and sets `es` from it). DGROUP is still one 64 KB segment because the
linker groups the *static* data, not because the model addresses it near. Record DGROUP beside the
EXE size for each flavour; headroom = 65,536 - DGROUP.
[MEAS 2026-12-13] main @ F3: CM EXE 241,746 / DGROUP 52,268 (headroom 13,268); GH EXE 258,914 /
DGROUP 52,868 (headroom 12,668). Pre-F3 (9d77f33): CM 235,312 / 51,780; GH 252,496 / 52,380 —
F3 costs +488 B DGROUP and ~+6.4 KB EXE per flavour. The F2 spellcheck branch overflows:
67,586 B.

**GH flavour:** same command plus `-dGFM -Sg`, in its OWN fresh directory. `-Sg` is mandatory on the
i8086 cross for the GFM unit's goto/label: `ppcross8086` rejects it by default while native fpc accepts
it, so the native battery never surfaces the missing flag. One directory per flavour — a stale `.ppu`
from the other flavour in a shared dir silently yields a wrong binary (a fake GH, +38 B); at minimum
`rm -f *.ppu *.o *.a` between flavours, fresh dirs is the discipline. `[MEAS 2026-12-10]`
- **To answer a codegen question without a VM:** compile a small probe with the app's own flags plus
  `-a -s` — `-a` keeps the generated assembler, `-s` stops before assembling/linking (which also dodges
  `Util wlib not found`: a lone probe unit needs `wlib` to build its `.a` and it is not installed, though the
  full markit link works). The `.s` files land in `<outdir>/<unit>.sl/`. Reading that disassembly settled
  `fpc-dos` known-bad 5 on 2026-12-03 with no guest run and no screenshot.
- **⚠ Every probe needs `{$mode objfpc}{$H+}` on its first lines** (or `-Mobjfpc`). `ppcross8086` compiles a
  bare file in a mode where **`Result` does not exist**: the identical file gives `Error: Identifier not found
  "Result"` by default and compiles clean with the switch (measured 2026-12-03, three-way differential:
  default / `-Mtp` / `-Mobjfpc`). `markit.pas` carries the switch at line 7, which is why the app never shows
  this and a probe appears broken — it cost two bisection rounds on `tools/vmprobes/egaid.pas`. **A probe
  PROGRAM links fine without `wlib`** (measured: `egaid.exe` 31,480 B, `t4.exe` 23,126 B, both clean links);
  the `Util wlib not found` limit is **units** only, so do not conclude a standalone probe cannot be built.
- **Proving a rendering refactor is pixel-identical, without a screenshot:** run both binaries on the guest
  with `/C` (so the mono/colour choice is pinned and the two are comparable), and pull the video page with
  `GET /api/v1/memory/0xB800/0/4000` — the reply is the raw interleaved page, so `raw[0::2]` is characters and
  **`raw[1::2]` is the attribute plane**. `cmp` the two dumps. This is strictly better than a screenshot: it
  compares attributes exactly, needs no vision call, and works while the app runs. `/root/vread.py` is the
  text-only version of the same call. Stage both builds in a fresh guest dir (`mmd` + `mcopy -o`, `mrmdir`
  after) and never into an image DOSBox has open.
- **`-WmLarge` LOCKED** (small model overflows the 64 KB code limit); `-CX -XX` smartlink required.
- **Flag changes already priced -- do not re-measure:** range/overflow checks are OFF and expensive
to turn on (`-Cr+` alone costs **+49,216 B**: 310,044 vs 260,828, measured 2026-12-23), and `-Os` on
top of `-O2` buys only **48 B**. Both are settled; the size levers are elsewhere.
- **Stack comes from the SOURCE:** `{$M $2000,$0}` in `dos/markit.pas` (8 KB) — these build steps need no `-Cs`
  and a build cannot silently revert to the RTL's 16 KB default. Verify
  `grep '^ STACK||STACK' MARKIT.map` → `0x2000`.
- **`-O2 -Os` belongs in EVERY build, shipped and test** (user-approved; the T6 hardware debt is retired —
  deployed builds 20 and 22 carried them and the user has run those on the 8088 VMs without issue). Omitting
  them ships a binary ~9 KB larger for nothing. Measured on the 2026-12-02 source, one fresh dir each:
  **with = 171,822 B / DGROUP `0x9868` = 39,016 B** (26,520 B headroom); **without = 181,214 B / DGROUP
  `0x9798` = 38,808 B** — **−9,392 B EXE / +208 B DGROUP**. `-O3 -Os` is no better than `-O2 -Os`, `-Os` alone
  does almost nothing, and `-Xs` = 0 (no symbol table in a DOS EXE).
- **`-Xm` is byte-neutral** — the map build and the non-map build are `cmp`-identical, so always pass it: a
  deploy without a map leaves no way to symbolise a crash address on that exact binary.
- **Compile every variant in a FRESH directory** — a reused one with `.ppu`/`.o` silently links units built
  with different options and produces fake numbers. Proof of a real rebuild: `Compiling …/cmark.pas` and
  ~8,100 lines in the log.
- **Always re-stage before compiling** (`container exec -i dosbox-test bash -c 'cat > /root/tui/FILE' <
  <local>`), and re-stage + rebuild + redeploy to C: before **every** guest test — stale binaries cause
  misdiagnosis. `/root/tui/` holds leftover diagnostic programs (harmless clutter).
- **⛔ `/root` itself is a unit-search trap:** FPC searches the **current directory**, and `/root` is
  littered with stale `.ppu` files from older project layouts (`clipboard.ppu`, `editor.ppu`, …). A build
  run with cwd `/root` silently resolves units from them; a build in a private dir then fails on a unit
  the stage copy never had (`undotape`), revealing the fake. **Always `cd` into the fresh build dir, pass
  the COMPLETE unit set the `uses` clauses name (grep them — the shared stage is stale and misses
  `undotape.pas`), and treat a unit-resolution difference between two runs as a red flag, not noise.**
- **⛔ Never build from the shared `/root/stage`.** Another agent works in the same container and
  `/root/stage/cmark.pas` has changed mid-session under one (a GFM `TFlavor` variant, 126,526 B,
  md5 `39cd66d1…` vs the repo's `c7c0480e…`), breaking a build. Build in a **private fresh directory** and
  **md5-verify every staged file against the repo** before compiling (`md5sum` in the container vs `md5`
  on the Mac). A stale `.ppu` in a reused dir also **suppresses warnings and fakes the warning count** —
  that is how the project's #1 gate nearly got reported broken. `rm -rf` + `mkdir` the build dir every
  time; proof of a real rebuild is `8320 lines compiled` in the log.
- **Size comparisons are only valid within one flag set**, and absolute sizes are only valid for the source
  they were measured on — re-measure both arms in fresh dirs rather than reusing a remembered number.
- `/root/sb.sh <name> -O2 -Os` builds and prints size + DGROUP. **Flags are ARGUMENTS**: without them you
  get an unoptimised build (197,074 B) comparable to nothing.
- **The i8086 log is an instrument: keep `Comparison might be always false` = 0 and `Comment level` = 0.
  Never suppress a warning** (16-bit comparison bug family: `rules.md`).
**Native CommonMark conformance (fastest check, on the Mac):**
```
mkdir /tmp/cm_check && cd /tmp/cm_check
fpc -Fu<abs-core> -Fu<abs-tests> -FE/tmp/cm_check <abs>/tests/cm_test.pas && ./cm_test   # expect 652/652
```
**A stale `cmark.ppu` in any `-Fu` dir is silently picked up and compiles against the OLD unit, faking
failures** — clean scratch dir + absolute paths.

- **Toolchain versions (measured on the download server):** `ppcross8086 -iV` is **3.2.2 [2021-05-17]**, as is
  Homebrew's native `fpc` — the **newest published i8086 cross-compiler**: `dist/` stops at 3.2.2 and neither
  `beta/3.2.4-rc1` nor `beta/3.2.4-rc2` has a `cross.i8086-msdos` package, so **3.2.4 has no i8086 build** and
  "upgrade the DOS compiler" is unavailable. Cross-packages exist for **3.0.4**, **3.2.0**, **3.2.2** only.
- **3.0.4 cannot build this app:** its i8086 port predates FPC's internal assembler/linker and needs **`nasm`**
  (Debian `nasm_2.16.01` deb works) plus Watcom **`wlib`**, and no current Open Watcom Linux URL resolves —
  every 3.0.4 build dies with `Error: Util wlib not found`. Its published x86_64 cross-package is **corrupt
  upstream** (xz decode fails at `units/msdos/8086-large`); units are host-independent, so `ppcross8086` from
  the intact archive plus `8086-large` units from the **i386** package extracts cleanly. **The container has
  DNS but no outbound HTTPS** (`curl` → `000`), so `apt` cannot be used: download on the Mac, push in with
  `container exec -i … bash -c "cat > /abs/path"`.

## Size and DGROUP measurement (PROVEN — use this instead of guessing)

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
* **The runtime DGROUP is NOT at the map's link-time addresses** — the image loads at a different base,
  so a map address read through the memory API is wrong. Find the runtime base: `POST /api/v1/memory/search`
  (ONE integer `value`, `width` 1/2/4, physical `start`/`end`, 16 MB max span) for a distinctive data
  constant — e.g. a table's tail dword — and subtract its known offset inside DGROUP. Current build:
  `256A:XXXX = DGROUP + 0x0020 + 0xXXXX`, code physical = link-time physical + image base (0x12EE0).
  `GET /api/v1/dos/internals` gives `dosSwappableArea` / `firstShell`; `/api/v1/cpu/register` is PUT-only
  (CS cannot be read). `[MEAS 2026-12-04, dosbox-test]`

**Sources:** [Size Matters](https://wiki.freepascal.org/Size_Matters) ·
[FPC §$M and string memory](https://www.freepascal.org/daily/doc/prog/progsu104.html) ·
[TSystemCodePage = Word](https://www.freepascal.org/docs-html/rtl/system/tsystemcodepage.html) ·
[FPC `fixes_3_2` rtl/inc](https://gitlab.com/freepascal.org/fpc/source/-/tree/fixes_3_2/rtl/inc) ·
[TDE 5.1v (PD) on the FreeDOS mirror](https://ibiblio.org/pub/micro/pc-stuff/freedos/files/edit/tde/5.1v/)
— PD ⇒ no clean-room restriction, unlike GPL FreeDOS EDIT / Blocek.

## Symbolising a crash address (PROVEN — use this instead of guessing)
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

## Deploy workflow (PROVEN) — ONLY on the user's explicit word
The floppy is **wiped and rebuilt every deploy, never refreshed in place** (user order: in-place
`mcopy -o` over an EXE can fragment it, and nothing on a test floppy is precious):
1. Increment `APP_BUILD`. No floppy backup: the deploy image is disposable (user, 2026-12-10) and every deployed state is rebuildable from committed source.
2. Rebuild fresh in a new container dir with the build steps above (md5-verify sources both sides).
3. `dd if=/dev/zero` a fresh 1,474,560 B image → `mkfs.fat -F 12 -s 1 -r 224 -i 8B5248A9` (blessed
   geometry; `mkfs.fat` needs the file to EXIST first) → `mlabel -i IMG ::MARKIT` → `mcopy -oi` the payload in
   (currently MARKIT.EXE + MARKITGH.EXE + SAMPLE.MD — KEYDUMP.EXE removed 2026-12-10). `fsck.fat -v`,
   `mdir`, then extract each file back
   out and md5-compare.
4. Boot C: (`/root/bootc-only.sh`), swap A: in at RUNTIME (`POST /api/v1/drive/swap` — boot-time A:
   imgmount is the unreadable path), run the app, **confirm the welcome box/About shows the new build**.
5. Exit the app cleanly, `POST /api/v1/control/shutdown` so the image flushes, then sync back:
   `container exec dosbox-test base64 /dos/markit35.DSK > /tmp/img.b64` →
   `base64 -D -i /tmp/img.b64 -o <workingdir>/markit35.DSK`; md5 both sides. (**`cat` returns 0 bytes for
   binary — use `base64`.**)

## Probing safely
- **Run known-fatal probes LAST, or in their own boot:** a fatal probe can *hang* the guest (BIOS tick at
  `0040:006C` frozen) instead of exiting, blocking every later `AUTOEXEC.BAT` line and silently losing the
  rest of the batch.
- **Boot ~30 s + probe runtime is not negligible.** Killing the guest at ~25 s truncates a probe mid-write,
  which looks **exactly** like a hang (created-but-empty log, no `ECHO` marker, high CPU). **Poll for the
  batch's `ECHO …DONE` marker with 10 s polls, ≥6 of them, and never conclude a hang without a control
  build in the same boot.** A hard hang leaves the batch stuck at its `ECHO` marker — that IS the result:
  poll twice, shut down, read the partial log.
- **A crashed process loses its own log writes.** Append+close-per-line survives; a hard death truncates —
  **detect the fault and `Halt(0)` explicitly** so the log flushes. To find where a probe dies, write **one
  fresh file per step** (`Rewrite` only, never `Append`): `mdir` alone then shows how far it got.
- **A probe that falls through to teardown after a caught exception lies about everything after its first
  failure** (`finally p.Destroy` silently wiped every later log). **Halt from inside every handler.**
- **Observer effect is severe:** health checks inside `Parse`'s loop moved the failure (E5 at k=16; E6 four
  checks deeper hung at k=8) — checks and their locals change the stack frame and allocation order. Prefer
  semantic no-op removals over added instrumentation, keep instrumentation statics small (five
  `array[0..51] of packed record … array[0..15] of Char end` busted DGROUP by **2,176 B**), and always
  re-run the unmodified control in the same boot.
- **A probe build moves the cliff it measures:** `on E: Exception`/`on E: TObject` pulls in the exception
  family (~3.8 KB = 3.8 KB less heap), and a 2,048-line document that exports fine in the shipped shape
  **died** in that probe. Keep hooks minimal (bare `except`, no class names); re-measure boundaries with the
  leanest probe.
- A probe that exits after one measurement makes a sweep cost N launches (~14 s each) — keep it resident
  (Ctrl-Z ends a burst and reports, Ctrl-] summarises and quits). Sending the stop key three times appends
  two spurious empty bursts: parse bursts **by count**, not by splitting on `$00` (the digit fault also
  produces `$00`).
- **A stack canary must cover offset 0:** `while ofs >= 2 do … Dec(ofs,2)` never writes offset 0, so a scan
  from 0 reported "16,294 of 16,384 used" — artifact; start at 2. Interrupt frames land just below SP, so
  they can only over-estimate. The probe's own logging call is ~380 B deep: subtract the floor, don't
  report it as app stack usage.
- Never do file I/O inside a `SetMemoryManager` hook — the logging allocates and perturbs the heap being
  watched; keep the trace ring buffer static, dump once at exit. (Custom managers are off the table
  entirely: `rules.md`.)
- **Native heap introspection is a dead end** (`GetFPCHeapStatus` field names differ; its leak report prints
  nothing for a string finalised at unit exit; `GetHeapStatus` won't compile). Measure on the target — and
  **a control that changes two things measures nothing**: emptying a typed-const initializer also deleted
  the 18,604-byte static literal, and a smaller load block raises `MemAvail` by exactly that much, which is
  what the published "+18.6 KB startup copy" actually measured. Keep the bytes, change only the mechanism
  (`string` → `PChar`): `MemAvail` moved **48 B**. Check the arithmetic against the map.
- **The definitive "the engine emits no managed bookkeeping" test is the link map, not a probe surviving:**
  build an engine-only driver (no TUI, no app dynamic arrays) against old and new engine and `comm` the two
  helper lists (`/root/engonly/engonly.pas` and both builds are in the container).
- A `Halt(0)` from inside the app leaves the screen in text mode, so later `ECHO` markers print over the last
  editor frame. Cosmetic — read the log files, not the screen.
- **Timing-window probes: size the window in ticks, and make the probe one-shot.** The `0040:006C` tick is
  ~18.2 Hz, so a 25-s capture window needs ~450 ticks. The reliable container route is a one-shot pattern —
  paint markers / log, wait on the tick, exit, no key-advance; the key-advance `ROWPROBE` wedged
  `[MEAS 2026-12-05, tools/vmprobes/rowtrans.pas]`.

## Reference: MS-DOS EDIT.COM behaviour (measured in `dos622-test`, 2026-12-02)

Typed characters **do** reach EDIT — the earlier report that they do not was wrong (wedged guest, not a
harness limit). `a` `TAB` `b` renders `a       b` with the cursor at col 10, so **EDIT's tab stop is 8**.
Backspace on a tab is **conditional, and not fully characterised**. Every row below starts from a
verified-clean line (End → col 1) and reads the state back with End + column:

| buffer            | 1 Backspace | End after                          |
| ----------------- | ----------- | ---------------------------------- |
| TAB alone         | → col 1     | col 1 — **whole tab gone**          |
| TAB TAB alone     | → col 1     | col 1 — **both tabs gone**          |
| a TAB             | → col 8     | col 8 — one column                  |
| 8 chars then TAB  | → col 16    | col 16 — one column                 |
| TAB then b, BS×2 | → col 8     | col 8 — one column                  |

The last row is the sting: once the `b` is deleted the buffer is a lone TAB with the cursor at col 9,
**identical** to row 1, yet there Backspace removes only one column. So the outcome is not a function of
the buffer state alone — EDIT carries cursor history (a soft/desired column) that the column readout
cannot see. **Do not attempt to replicate EDIT's tab/Backspace behaviour from these numbers**: it would
mean reverse-engineering the soft column, which is not worth the cost. The "tab stop is 8" number, by
contrast, is solid and reproduced on every case.

Readback caveats, all of which cost a wasted run: a tab renders as spaces, so the screen cannot tell a
tab from spaces and the **column readout is the only instrument**; a leftover leading tab silently
contaminated the first attempt; and **EDIT's first launch shows a "Welcome to the MS-DOS Editor" dialog
that swallows every keystroke** until dismissed (Enter on it opens the Help viewer, Esc closes that) —
keys report DELIVERED throughout and nothing happens. `MARKIT` itself: one Backspace deletes a whole TAB
byte, always, because `DoBackspace` deletes one character and a TAB is one character — so our behaviour
needs nothing from EDIT.

**Always verify the starting state with `End` + column, never by looking at the line.**

**EDIT's scrollbar, read out of its video RAM at `0xB800`** (`dos622-test`, 2026-12-03, on a 200-line ×
248-column file so both bars are live). **Page indices, 0-based.** Vertical, col 79: row 1 `$BF` `$17` ·
row 2 `$18` `$70` ↑ · row 3 **space `$07` = the thumb, ONE cell** · rows 4–21 `$B0` `$70` = track · row 22
`$19` `$70` ↓ · row 23 `$B3` `$17`. Horizontal, row 23: col 0 `$B3` `$17` · col 1 `$1B` `$70` ← · col 2
**space `$07` = the thumb** · cols 3–77 `$B0` `$70` · col 78 `$1A` `$70` → · col 79 `$B3` `$17`. So the track
is `$B0` LIGHT SHADING, the thumb is a **space carrying the inverted attribute** (there is no thumb glyph),
one cell, marking position and not extent, sitting at the track head at document start — and EDIT's arrows
are the **thin `$18/$19/$1A/$1B`**, not the solid triangles.

## Host and agent tooling
- `run_python`'s sandbox is an in-memory filesystem with no host access: it **cannot run host compilers**
  (`subprocess` on `/opt/homebrew/bin/fpc` can never work). Text patching only — it structurally cannot
  corrupt the repo — build/test loops in `shell_command`.
- **The file-write tools are exactly two: `edit_file_tool` (exact-string edits) and `replace_file`
  (full contents).** There is **no `create_file` tool** — calling it is a malformed/bad tool call, and
  that is the source of the recurring "bad tool call" errors. To CREATE a new file, use `replace_file`
  with the full contents (it creates the path); never invent a `create_file`/`write_file` name.
- `edit_file_tool` refuses a file it hasn't read this session, and **any shell edit invalidates that read**:
  re-`read_file_lines` first. It can also fail to match a string that plainly exists (seen with a
  backtick+quote span) — rewrite the surrounding text, or delete by line number after a scratchpad backup.
  **Never recover by writing the whole file**: a full-file write once wiped `rules.md`.
- Never chain a doc update to a generator script with a bare newline — if the script asserts, the
  `git commit` on the next line still runs and commits a partial edit under a message describing the whole
  thing. Use `&&`, and re-`grep` after committing.
- A line-number `sed`/`awk` splice is only valid against the file **as it was read**: after an earlier
  splice the numbers are wrong and a later splice silently eats a neighbouring header. Recompute ranges per
  splice, print the seam lines before writing, and diff the function inventory
  (`grep -oE "^function T[A-Za-z]+\.[A-Za-z]+" | sort`) before/after.
- **Don't write a patcher that string-patches another patcher:** three edits silently did nothing because
  the inner file stored `\'` escapes the outer search string didn't contain, and an assert that fired
  *before* the write left the old source in place, so the rebuild "succeeded" and changed nothing. Verify
  the generated file, never the patcher's exit code.
- **`printf` MANGLES batch files:** `printf "b:\u1.md"` reads `\u1` as a Unicode escape and emits
  `b:^A.md` — garbage path, failed read, empty export, once recorded as a size-dependent engine bug. **Write
  `.BAT` with a heredoc + `sed 's/$/\r/'` (or base64), never `printf`**, and log `curfile=`/`nlines=` to
  confirm the argument arrived.
- **Never hand-quote `sed -i` through `container exec bash -lc '…'`** — nested quoting silently ate `$V` and
  the backslashes and produced `LOGNAME = 'c:\.log'`. Write commands to a file and pipe them in
  (`container exec -i <c> bash -s < script.sh`) with a **quoted** heredoc inside: unquoted heredocs eat
  `$`-prefixed trace codes (`$49` → empty), corrupting instrumented sources. Inner `python3 - <<'PY'`
  heredocs work fine at that level and are the reliable way to edit a file inside the container; for
  anything with backslashes or `$`, prefer a **base64** payload. `exec -i` is occasionally flaky (once
  returned exit 7 having run nothing).
- **mawk** (the container's awk): no `strtonum`, no `and`, no gawk extensions, no statement continuation (a
  `return` split across lines is a syntax error), and `{ … }` is **not** a comment inside an action block —
  use `#`. Run generators with `LC_ALL=C`. Host BSD awk: no `strtonum`, and `/* … */` in a script file is a
  syntax error.

## Test harnesses
- `tests/cm_test.pas` + `spec_data.inc` + `spec.txt` = 652 CommonMark cases;
  `build/fail_baseline.txt` = the original 147-failure baseline. **`spec.txt` carries no `Example NNN`
  markers** — numbers are **positional in `spec_data.inc`**, so "must pass example N" cannot be grepped:
  look it up by position or gate on the suite.
- `tests/corpus_test.pas` is the no-behaviour-change gate (golden `tests/corpus_golden.txt`). **652/652
  proves spec conformance, not identical behaviour** — two independent copies of a grammar can disagree
  everywhere the spec has no example and stay green (the link-reference parsers drifted exactly there, on
  bare-destination parentheses). **Extend the corpus before refactoring, never after** (the CDATA-in-label
  cases added before the HTML-grammar merge are what made that merge checkable).
- **Size ladder** (regression gate; inputs `t01..t51.md`): k **distinct** 59-char lines, each suffixed
  `..agaNN`, each file **`60 × k` bytes** (t51 = 3,060 B — 60 **times** the line count, not 60 kilobytes),
  expected HTML exactly **`60 × k + 7`**. Distinct lines make a bad pointer *nameable*. `END` = clean;
  `**WRONG** html=N want=M` = corruption, N is a number to bisect against. Only 14 of the 51 survive in
  `dosbox-test:/root/sizes/inputs/`
  (`t01,t02,t04,t06,t08,t10,t12,t16,t20,t24,t32,t40,t48,t51`) — regenerate the rest. Nothing in the ladder
  reaches 2,000 lines yet: the gap T28 must close.

### Bench session (PROVEN — the only way to quote a bench number)
- `tools/gates/benchrun.py <disk> [exe-bytes]`: waits for the prompt, swaps A:, and with the byte count
  given it types `dir a:` and **refuses to launch unless that size is on screen**, then runs
  `A:\MARKIT.EXE /B /P` and exits through the menu.
- `benchsession.sh <disk> <exe-bytes> <out-log>` (container `/root`, source `tools/gates/`) wraps the whole
  session: stack down → `mdel` `C:\MARKITBK.LOG` (only while the stack is DOWN — a live FAT cache ignores
  it) → boot → `benchrun.py` → stack down → pull the log → print its **md5** and the `shadow checks=` line.
- Both guards exist because each has already produced a false result: a `/drive/swap` can answer
  `{"status":"ok"}` and never reach the guest, and a log pull can silently re-read the previous run's file
  (2026-12-23: a "new" bench log came back byte-identical, md5 included, to a different binary's run).
  **A bench number without a size proof and a fresh log md5 is not a measurement.**
