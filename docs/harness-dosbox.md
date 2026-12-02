# DOSBox container harness — `dosbox-test`

**Read before container work.** FPC/i8086 language facts → `fpc-dos` skill; MS-DOS kernel →
`msdos-programming`; command line → `msdos-command-line`. Project law, gates and the work list → `rules.md`.

## Runtime
Apple `container` CLI v1.7.1 — **not** Docker/Colima/OrbStack. Ubuntu 26.04, amd64 under Rosetta 2,
4 CPU / 1 GB, host port 8386. Main process `sleep infinity`; drive it with `container exec`. No
`container ps` — use `container list`; `container stop` prints a spurious `options.json` error but works. Stop it when not needed; GUI-stack
shutdown procedure is in `rules.md`.
- **Emulator:** dosbox-automation 0.85.1 at `/root/dosbox-automation-0.85.1-7567ec4-linux-x86_64/`, headless
  under Xvfb `:99`.
- **REST API** `http://localhost:8386`; token `/root/.config/dosbox-automation/webserver/api_token`.
  Auth = `Authorization: Bearer <token>` **plus** `-H "Host: localhost"`; `?token=` and `X-Api-Token` 401.
  Call from inside the container — the host-published port may not answer. Needs
  `webserver_bind_address = 0.0.0.0` **and** `webserver_allow_remote = on` in `[webserver]`.
  `GET /api/v1/video/text` · `/video/frame` (**JPEG**, `FF D8 FF E0`, 720×400; `?mode=raw` = native
  framebuffer) · `GET|PUT /api/v1/memory/<seg>/<ofs>/<len>` (raw bytes, hex or decimal) ·
  `POST /api/v1/input/type|/sequence` · `/drive/swap` · `/control/shutdown`. Swagger `/api.html`.
  **Token regenerated on every DOSBox start, deleted on clean shutdown** — missing token file = "not
  running", not "auth broken". The tool pipeline redacts `$(cat …/api_token)` to `***`; read it inside a
  Python helper (`open(path).read().strip()`).
- **Guest:** MS-DOS 3.30 on C: (`/dos/322-raw.img`), mounted `-t hdd -fs none -chs 64,2,40`, `boot -l c`.
  Source media `~/Downloads/Microsoft MS-DOS 3.30 (5.25)/`.
- **Boot:** start stack → mount c → mount a → `boot -l c` → ~25 s → confirm with the **PNG frame**, not
  `/video/text`. Reboot: shutdown endpoint → ~8 s → `container exec -d dosbox-test /root/start-stack.sh` →
  token reappears in 10–40 s → re-mount → boot. Can stall at "Booting from drive C…" on the first try after
  a fresh stack: shut down cleanly, repeat.
- **Helpers:** `/root/dostype.py "cmd"` (types + Enter; never hand-roll curl JSON) ·
  `/root/doskey.py <key>…` (raw keys, **no Enter** — the tool for menus; unknown names exit silently
  sending nothing; `pagedown` invalid → `pgdn`) · `/root/doslowsype.py "<text>" <cps>` (10 cps no drops,
  30 cps drops) · `/root/ks.py <key>` (**delivery-checked**, 3 retries, DELIVERED/dropped) ·
  `/root/screen.sh` (80×25, **bash**) · `python3 /root/vread.py [seg] [len]` (text screen from `0xB800`,
  every even byte — works while the app runs) · `/root/start-stack.sh` (idempotent; only when the GUI is
  needed).
- **Snapshots:** stop → `cp -c …/containers/dosbox-test/rootfs.ext4 <local>` (**never Dropbox**); revert =
  stop → `rm` + `cp -c` back → start. Revert to **`~/markit-dos33-devready/`** (baseline + FPC
  cross-compiler + mtools + helpers); `~/markit-dos33-snapshot/` = bare baseline. Both predate recent work:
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
- `/video/text` and `screen.sh` **show nothing while the app runs** (it writes video memory directly); they
  can lag 1–2 s, go blank, return garbage, 500 while wedged, or return a **previous boot**'s data. Memory
  and video reads are untrusted; **files are the only reliable channel.**
  `GET /api/v1/memory/0x40/0x6C/2` (BIOS tick, 18.2 ticks/s) reads live — the hang detector.
- Better than vision: read 4000 B from `0xB800` (colour) or `0xB000` (mono) over the memory API, take every
  even byte — no GPU, no vision calls. Frame pulls via `container exec … cat f.png > local` get banner junk
  prepended: strip to the magic bytes.
- **This DOSBox does not reproduce adapter rendering** (see `rules.md`). Mode 3 renders attribute nibbles
  swapped vs the standard convention on the default machine type (swapped and unswapped identically under
  `machine=cga`); mode-7 reverse video renders on `svga_s3`, not `machine=hercules`. Adapter switching:
  append `[dos] machine=cga|hercules|svga_s3` to the **container's** DOSBox conf (back up first,
  `/root/dosbox-conf-backup.txt`).

## Input
- `POST /api/v1/input/*` returns `200 {"events_scheduled":N}` and **silently drops** keystrokes (~50% even
  2–3 s apart); an `alt+<letter>` combo reliably wedges it into persistent **409**; a rejected keystroke is
  lost. **Never assume a key landed** — read the BIOS keyboard-buffer head `0040:001A` before and after:
  head advanced and tail caught up = consumed; **head frozen across retries = guest wedged**. A wedged guest
  swallows typed commands into the hung app, so a "successful" relaunch may be the old frozen screen —
  **reboot before every test run**.
- Injected keys **do** reach a running app (`esc` exits cleanly): a valid fast TUI loop with
  delivery-checked keys. A pager left open swallows the next command — clear it, re-issue. `dostype.py`
  appends Enter and can execute the highlighted menu item; `doskey.py` alone cannot tell a dropped key from
  an ignored one. Shift+Tab arrives as an extended code (does not work); Tab does.
- **No MODIFIER keys** — `POST /api/v1/input/key` is **404** here (`f10`, `F10`, `tab`, `shift+tab`,
  `lshift+tab` tested); only `/input/type` works, so Shift+Tab / `Alt+<letter>` / F10 / Ctrl-C cannot be
  verified at all and a test that appears to do nothing proves nothing (see `rules.md`). Plain-text typing is
  a good "is it wedged" smoke test. `[MEAS 2026-12-02]`
- Keystrokes at a `C>` prompt are unreliable even through `ks.py`: two commands merged into
  `DFCHECK > DFLOG.TXTCFDUMP > CFLOG.TXT` with every key reporting DELIVERED (the head advances for both
  Enters, so the delivery check lies). **Anything that must run goes in `AUTOEXEC.BAT` and boot** — zero
  keystrokes, `ECHO … DONE` confirms completion, restore `AUTOEXEC.BAT` to a single `\r` afterwards. Never
  fire two `doslowsype` bursts back to back (they collided into `mount c …boot -l c`).
- **Test binaries need 8.3 names** on DOS 3.3. `dir /p` and `more` swallow injected keystrokes — use plain
  `dir`. **A program that prints and exits beats one that waits for a key.**
- Headless DOSBox's CON device fails: a `WriteLn` program dies after ~a dozen lines with `General Failure
  error reading device CON` + `Abort, Retry, Ignore, Fail?`, then waits for a key. **Probes log to a FILE
  on C:** (`Rewrite`/`Append` + `WriteLn` + `Close` per line), read host-side with `mtype`. Short prompt
  output is fine; long output is not.

## Files and disk images
- **No `container cp`.** Push: `container exec -i <c> bash -c "cat > /abs/path" < local` — **`-i` is
  mandatory** (without it stdin is not forwarded: destination empty, and `bash -s <<'EOF'` runs *nothing*
  while looking like a no-op). Pull binaries via `container exec <c> base64 <file>` then `base64 -D` (`cat`
  yields 0 bytes for binary; text is fine). Host `mktemp -d` is unreachable from the container — stage into
  a fixed host dir. **Host has no mtools**: do image work in the container, base64 out.
- **Wipe and reformat a disk image every time a new build goes on it** (both images); never accumulate
  binaries on a scratch disk. Deploys still need the user's explicit word.
- **⛔ Never `mformat -C` an existing image** — `-C` means *create*, and as a "does mtools work here" probe
  it **truncated the hand-test deploy floppy to 0 bytes**. Timestamped backup **before** any host-side image
  write; never use a destructive-looking tool as a capability probe (`mdir -i` is the probe).
- **`mlabel` with no volume-label argument goes INTERACTIVE and on EOF WRITES AN EMPTY LABEL.** Read a label
  with `mdir -i IMG ::` (the `Volume in drive` line); re-md5 after **any** command that touches the image;
  if it changed, discard and re-copy from the known-good original rather than repairing it.
- **`mkfs.fat` defaults are unreadable by DOS 3.3** (see `rules.md`): `mkfs.fat 4.2` on a 1,474,560 B image
  defaults to spc 2 / rootent 32 / FAT 5, which mtools reads perfectly. Use the blessed
  `markit35.DSK` geometry and DIFF the BPB: `bps 512 · spc 1 · reserved 1 · nfats 2 · rootent 224 ·
  totsec 2880 · media 0xF0 · secsperfat 9 · spt 18 · heads 2 · hidden 0`, i.e.
  `mkfs.fat -F 12 -s 1 -r 224` (verify `fsck.fat -v`). `-S 2` is a trap: "sector size as a power of two",
  aborts `Bad logical sector size : 2` and **leaves a zeroed image** — check the BPB isn't all zeros.
  `mkfs.vfat -s` is sectors-per-cluster, not per-track; `mformat -f 1440` needs the file **exactly**
  1440 KiB. **Verification standard for any image: boot DOS and RUN the program off it** — an mtools
  round-trip only proves mtools agrees with itself.
- **mtools:** every command needs `-i <image>` (else `Drive '::' not supported`). `mcopy` silently refuses to
  overwrite without `-o` — pass `-o` **and verify the byte count** with `mdir`. `mdel` prompts and reads
  answers from the piped script, swallowing every later line: `mdel … </dev/null`. `mdir` separates name
  and extension with **spaces**, so `grep '\.LOG'` finds nothing — grep `" LOG "`.
- **`C:`'s FAT16 root directory fills up**: mtools says `No directory slots` while `mcopy` keeps printing
  `Copying …` for what fit — a half-staged batch that looks staged. `mdel -i /tmp/cpart.img "::*.LOG"
  "::*.HTM" "::PEX*.EXE"` before staging, and **write the cleaned `cpart.img` back to `322-raw.img`** (a run
  script opening with `dd if=$IMG of=$P` re-extracts the old directory over your cleanup).
- Reading an **existing** file from a mounted image can return a **stale snapshot** (old clusters, even after
  a clean shutdown) — **write each run's trace to a fresh filename**; new files read back correctly.
- **A FAT16 directory entry's size stays 0 until the file is CLOSED**, and **DOSBox buffers guest writes
  inside its own process**: same file, three reads — guest running → 0 B; after `pkill -9 -x dosbox` → 0 B;
  after `pkill -TERM -x dosbox` → 1,064 B, complete. So **a 0-byte probe file is not evidence the probe
  crashed** — re-run anything resting on one. Have probes also print their verdict to the screen (no flush
  needed) — built into `tests/psprobe.pas`. `[MEAS 2026-12-02]`
- **A: reads fine, writes are ERRATIC** (a probe write once landed on the user's hand-test floppy). Never
  write to A:. `POST /api/v1/drive/swap {"drive":"A","image":"/abs/path"}` swaps A: at runtime — put
  throwaway binaries on a fresh 1.44 MB image and swap it in, skipping the ~90 s
  shutdown→`mcopy`→restart cycle; only the image swapped in must not be open. **An empty B: with A:
  unmounted loops "Insert diskette… strike any key" forever** (reboot-only) — never switch to an absent
  drive in a script. The `/dos/tl*.DSK` floppies read back `General Failure error reading drive B` in-guest
  despite byte-identical BPBs: **don't debug the floppy, stage probes on C:**.
- No `MEM.COM` on the guest C:, and `CHKDSK` on the 32 MB FAT16 image takes >60 s (it ate a whole boot in
  `AUTOEXEC.BAT`) — never put `CHKDSK` in a batch other steps depend on. RAM size: BIOS word `0040:0013`
  via the memory API (reads 640 KB, no code). Free memory: `MemAvail` inside the program.

## Building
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
- **`-WmLarge` LOCKED** (small model overflows the 64 KB code limit); `-CX -XX` smartlink required.
- **Stack comes from the SOURCE:** `{$M $2000,$0}` in `dos/markit.pas` (8 KB) — the recipe needs no `-Cs`
  and a build cannot silently revert to the RTL's 16 KB default. Verify
  `grep '^ STACK||STACK' MARKIT.map` → `0x2000`.
- **`-O2 -Os` = −8,296 B**, user-approved and in the current *test* binary, but **never VM-validated** —
  until it is, the shipped recipe is exactly the block above. `-O3 -Os` −8,312; `-Os` alone −32; `-Xs` = 0
  (no symbol table in a DOS EXE).
- **Compile every variant in a FRESH directory** — a reused one with `.ppu`/`.o` silently links units built
  with different options and produces fake numbers. Proof of a real rebuild: `Compiling …/cmark.pas` and
  ~8,100 lines in the log.
- **Always re-stage before compiling** (`container exec -i dosbox-test bash -c 'cat > /root/tui/FILE' <
  <local>`), and re-stage + rebuild + redeploy to C: before **every** guest test — stale binaries cause
  misdiagnosis. `/root/tui/` holds leftover diagnostic programs (harmless clutter).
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
  semantic no-op ablations over added instrumentation, keep instrumentation statics small (five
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

## Host and agent tooling
- `run_python`'s sandbox is an in-memory filesystem with no host access: it **cannot run host compilers**
  (`subprocess` on `/opt/homebrew/bin/fpc` can never work). Text patching only — it structurally cannot
  corrupt the repo — build/test loops in `shell_command`.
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
