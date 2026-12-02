# 86Box agent VMs — read before touching a VM

**The hard constraints in `rules.md` always apply and outrank this file:** never touch VM configuration
(nothing under `…/Virtual Machines/`, not even temporarily), agent-designated VMs only, never quit the
86Box app, typing into a VM steals the user's keyboard, and never write the hand-test floppy
`markit35.DSK`. **No VM names live here on purpose** — never assume a name, CPU, RAM, guest DOS version,
adapter or drive letter: **ask**, then confirm drive letters in-guest.

## Choosing the harness
**Default to the container** (faster, cycle-inaccurate, display-unreliable, costs the user nothing).
*Logic* questions → container: compiling/cross-compiling, size measurement, link maps, `-Xm`, conformance
runs, parser/renderer logic, differential output, file I/O and path handling, browser/dialog logic, any
measurement you will repeat, and reading the guest screen **as text**.
*Machine* questions → a real 86Box VM: performance and latency (typing feel, boot time, redraw cost — only
a cycle-accurate 8088 tells the truth), real adapter rendering (CGA/EGA/mono, mode set and restore),
BIOS-owned keyboard behaviour, conventional-RAM numbers under the real memory map, and **validation
immediately before a deploy**. **Neither** when possible: a native Mac `fpc` build with `-Cr -Co -Ci` is
the fastest engine-logic check.
**VM cost, plainly: ~30 s to a prompt, ~14 s to launch the app from floppy, and it holds the user's
keyboard for the whole burst.**

## The loop — follow verbatim, do not re-derive
1. **Relaunch (MUST include `--nohook`):**
   `open -n -a 86Box --args --vmpath "$HOME/Library/Application Support/86Box/Virtual Machines/<vm>" --vmname <vm> --nohook --noconfirm`
   then `sleep 8; pgrep -fl "vmname <vm>"` → `<vmpid>`; prompt ~25–40 s later. **`--nohook` is mandatory** —
   without it the window lives on another Space and cannot be captured. Config `…/<vm>/86box.cfg` is
   **read-only, never edit**.
2. **Window rectangle (no special permission):** compile `tools/vmprobes/rect.swift` (uses
   `CGWindowListCopyWindowInfo`, works from any process) into the **scratchpad** once per session, then
   `./rect <vmpid>`. **`onscreen=true` is the pre-check for everything** — if it's false the window is not
   on the active Space and **no capture can show live content**: say so and stop rather than trying capture
   tricks.
3. **Read the screen:** `screencapture -x -R<x,y,w,h> shot.png` (**always `-R`, never `-l`**), then upscale
   **4× nearest-neighbour** before reading (`run_python` + PIL `Image.NEAREST`; quick alternative
   `sips -z h*4 w*4`). Verified readable at the user's current window size (a full `dir a:` listing read
   correctly off a 4× upscale) — **do not ask the user to resize, move or focus the window.**
   ⛔ **`screencapture -l<windowID>` is BANNED**: it returns a stale frozen frame whenever the window is
   off-Space or covered and produced byte-identical "screenshots" while the guest was typing.
   `CGWindowListCreateImage` is always nil on this macOS and ScreenCaptureKit is unreachable from a snippet
   runner — **there is no occlusion-proof capture path.** `sips -c` silently does nothing if the crop
   touches the bottom edge (re-check `pixelHeight`). **Never compare frames by md5 to detect change** — the
   blinking cursor rewrites the frame constantly; view the PNG. When in doubt read the **window title bar**:
   the user's own VM windows can sit exactly on top of ours.
4. **Type with System Events, process frontmost, ONE KEY CODE AT A TIME:**
   `tell application "System Events" → tell (first process whose unix id is <vmpid>) → set frontmost to
   true → delay 0.5`, then one `key code <n>` per character, then `key code 36` (Enter). Re-issue
   `set frontmost to true` at the start of each burst. Enter = 36; wait 1.5–3 s after Enter before
   capturing. Arrows 123–126; Alt = `keystroke "f" using option down`.

   **Injection rates (measured 2026-12-02, 8088 @ 4.77 MHz, DOS 6.22, `tools/vmprobes/keyrate.pas`, scored
   by byte-diff of the file the guest itself wrote — never by reading hex off a screenshot):**

   | injection method | sent | received |
   |---|---|---|
   | `key code` per char, 0.25 / 0.15 / 0.10 / 0.05 / 0.02 / **0 s** | 35 | **35, byte-exact, every run** |
   | `key code` per char, zero delay | 132 | **132 exact** (~57 cps) |
   | `key code` per char, zero delay | 264 | **264 exact** (~54 cps) |
   | `keystroke` per char | 35 | 35 arrive, but `1 2 3 .` come through as `$00` |
   | **`keystroke` BULK** (whole string, one call) | 15 | **7** |
   | **`keystroke` BULK** | 42 | **12** |

   **Type per-character `key code`s; there is no reliable slow-rate ceiling.** The probe's backlog flag
   (another key still queued in the BIOS ring) was 0 in every burst and late arrivals were 0 — the 16-deep
   keyboard ring never came close to filling, so a "ring overflow drops keys" story is wrong. The three
   real failure modes, which need opposite fixes:
   1. **`keystroke` carrying a whole string loses ~70 % of it at any rate** — a System Events
      bulk-delivery fault, not timing. Reproducible at will at zero delay.
   2. **`keystroke` with a digit or `.` arrives as a keypad key** — with NumLock off that is an extended
      key, so INT 16h AH=00h returns ASCII `$00` and the guest reads End/PgDn instead of the character.
   3. **Ctrl-Z is `key code 6` (Z)**; `key code 44` is `/`, so a "Ctrl-Z" built from 44 is Ctrl-`/` and
      ends nothing.
   The probe distinguishes them directly: backlog > 0 means the guest fell behind (fix the consumer);
   backlog = 0 with a short count means the host never delivered (fix the sender).

   **Key codes (`tools/vmprobes/ty.sh`):** `a`=0 `b`=11 `c`=8 `d`=2 `e`=14 `f`=3 `g`=5 `h`=4 `i`=34 `j`=38
   `k`=40 `l`=37 `m`=46 `n`=45 `o`=31 `p`=35 `q`=12 `r`=15 `s`=1 `t`=17 `u`=32 `v`=9 `w`=13 `x`=7 `y`=16
   `z`=**6**; `0`=29 `1`=18 `2`=19 `3`=20 `4`=21 `5`=23 `6`=22 `7`=26 `8`=28 `9`=25; `space`=49 `.`=47
   `,`=43 `/`=44 `-`=27 `=`=24 `;`=41 (so `:` = 41+shift) `'`=39 `[`=21 `]`=**30** (so Ctrl-] = 30+ctrl)
   `\`=42 `` ` ``=50 `tab`=48 `enter`=36. Uppercase and `: _ ? "` = base code **using shift down**.
   **A backslash cannot be used as a bash `case` pattern** (the quoting is re-interpreted and it silently
   falls through to "no key code") — compare with `[ "$1" = "$BS" ]` before the case.
   Helpers: `tools/vmprobes/ty.sh <vmpid> ks|kc|ksbulk|ctrlz|ctrlq <delay> <text> enter|noenter`
   (`DRY=1` generates the AppleScript and exits without touching the keyboard — use it to catch a mapping
   bug instead of corrupting a prompt) and `tools/vmprobes/cap.sh <vmpid> <name>`.

   **These are SAFETY rules, not rate rules, and reliable fast injection does not relax them** — a
   keystroke the harness mis-targets lands in the user's editor or chat, not in the VM: **one line per
   burst**; type it *without* Enter, capture, confirm the echo **character-for-character**, **then** send
   Enter; if a keystroke does not appear send no more, re-activate and re-check. Typing into a VM
   **steals the user's keyboard** — get a hands-off window first. **Ctrl-C does not terminate a guest
   app.** **A bare Alt must be a HOLD** (`key down 58`, hold 1.2–1.5 s, `key up 58`); an instant
   `key code 58` lands only sporadically and looks like "the harness can't press Alt".
   **Overlapping VM windows make region capture lie:** `-R` grabs whatever is ON TOP of that screen region,
   so it returns a perfectly readable screenshot of the **wrong machine**. Make the intended VM frontmost
   immediately before capturing (the typer already does) and re-read the rect every time — 86Box moves
   windows between launches.
5. **Dead ends — spend nothing on these (re-tested; do not retry):** `AXUIElementPostKeyboardEvent`
   (including the Xcode `RunCodeSnippet` + `dlsym` recipe) **returns 0 and delivers nothing**;
   `CGEvent.postToPid` does not deliver; a locally compiled AX helper gets `kAXErrorAPIDisabled` (-25202)
   because only Xcode's runner is Accessibility-trusted; `AXRaise` steals focus and still does not fix
   capture. **Xcode MCP is not part of this loop.** Swift + AX memory rule (this causes a SIGTRAP): bind
   the element first — `let app = AXUIElementCreateApplication(pid)` then
   `Unmanaged.passUnretained(app).toOpaque()`; inlining lets ARC release it and the next AX call traps in
   `_AXUIElementValidate`.
6. **Guest-side facts:** **`a:prog` does NOT change the default drive** — the letter applies to the program
   name only, so a relative file argument still resolves against C: (this produced a misleading
   `Runtime error 2`). Send `a:` Enter first, or pass a fully qualified path. Diagnostic programs live on
   the **scratch floppy** — run them as `a:memprobe` from `C:\>`. **`MEMPROBE.COM` on the current scratch
   floppy is a keyboard-ring diagnostic, NOT a RAM probe** (prints `MEMPROBE2 keyboard ring pointers on
   0040:`, swallows input ~5 s, and once supplied a bogus "free RAM" reading). When display detection goes
   wrong, a tiny standalone probe that reports through **BIOS teletype** beats app-level guessing: it is
   readable in any mode on any adapter, where direct framebuffer writes are invisible.
7. **Timing (upper bounds to poll in 10 s increments, never a licence to sleep):** relaunch → prompt ~30 s;
   **app from floppy ~14 s** (don't screenshot before ~12 s or you'll conclude it hung); a `/B` bench run
   ~60 s.

## Measuring free RAM with the app loaded
DOS 3.3 is single-tasking, so put the probe **inside a test-only copy of the app**: capture
`MemAvail`/`MaxAvail` into globals at the points of interest (first line of `main`, after load, at peak),
then in `ExitApp` — after the video mode is restored and the cursor is at 1,1 — `WriteLn` them; the RTL
prints them straight to the prompt, readable off a screenshot. Two traps: `MemAvail` at exit measures
*retained* memory, not peak (capture a peak separately); and **lazily-initialised structures never run** —
the entity table is built on first entity lookup and `sample.md` contains no named entities, so loading it
moves only ~7.7 KB. Force the path (parse a string containing `&amp;`) or the measurement proves nothing.

## Test disks and getting data to a VM
`mktest-A/B/C/D.DSK` in the repo root, one per agent VM, 1,474,560 B FAT12 (`mformat -t 80 -h 2 -s 18`),
labels `MKTEST_A`..`MKTEST_D`, 7 files each: `MARKIT.EXE` (the current build), `SAMPLE.MD`, `SAMPLE2.MD`,
`GFMREF.MD`, `ENT3.MD`, `README.TXT`, `KEYRATE.EXE`. **The only difference is the volume label** — contents
are identical, so which disk sits in which VM doesn't matter functionally; identify a VM by its **window
title**, not the disk label. Gitignored (binaries, not source).
`mktest.DSK` (the old shared disk) is superseded by the four — leave it alone. It is FAT12, **wiped and
reformatted from zeros** with the blessed geometry (`mkfs.fat -F 12 -s 1 -r 224 -h 0`; see
`docs/harness-dosbox.md` for the full BPB and the `mkfs.fat`-defaults trap). `.DSK` files are gitignored
(`.gitignore:21`), so an image is its own only record: keep its md5 and `MARKIT.EXE` size with each build.
**Identify a test floppy by its volume label and `MARKIT.EXE` size, never by About** — `APP_BUILD`
increments only on a deploy, so several different binaries all report the same build number. Bump
`APP_BUILD` on request if hand-testing needs an unambiguous About string; never silently.
- **⛔ The floppy image CANNOT be hot-swapped while its VM runs** (86Box caches the directory at open).
  **The workflow the user confirmed: `kill -9` the VM → rewrite the image → start the VM**, and it picks the
  changes up automatically. That is how files and instructions get into a test system, and how guest writes
  (`KEYRATE`'s `KR.TXT`) get back out. Never `mcopy` into an image a VM has open, including the deploy image.
- **A guest write changes the host image file**, so after a run its md5 no longer matches its siblings —
  expected, not corruption. Identify which image a VM used by **mtime**, then read it.
- **Never write or re-encode a VM disk.** A `qemu-img` raw→vpc round-trip once changed a disk's container
  geometry and 86Box refused the disk. **No VPC round-trips, ever.** Deliver test builds on the scratch
  floppy. If repairing a VM disk looks necessary, **stop and ask the user** — VM disks and their backups
  are the user's.

## What the loop can prove
Adapter rendering and mode set/restore (CGA and VGA so far — **EGA and mono have never been exercised**),
bare-Alt menu behaviour, plain Save writing correct bytes to B:, clean exit restoring a normal prompt, and
keyboard injection at measured rates.
