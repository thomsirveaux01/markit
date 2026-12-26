# 86Box agent VMs — read before touching a VM

**The hard constraints in `rules.md` always apply and outrank this file:** never touch VM configuration
(nothing under `…/Virtual Machines/`, not even temporarily), agent-designated VMs only, never quit the
86Box app, typing into a VM steals the user's keyboard, never write the hand-test floppy `markit35.DSK`.
**No VM names live here on purpose** — never assume a name, CPU, RAM, guest DOS version, adapter or drive
letter: **ask**, then confirm drive letters in-guest.

## Choosing the harness
`rules.md` sets the default (container for logic, native `fpc -Cr -Co -Ci` when possible, VM cost). A real
86Box VM is for *machine* questions only: performance and latency (typing feel, boot time, redraw cost —
only a cycle-accurate 8088 tells the truth), real adapter rendering (CGA/EGA/mono, mode set and restore),
BIOS-owned keyboard behaviour, conventional-RAM numbers under the real memory map, and **validation
immediately before a deploy**.

## The loop — follow verbatim, do not re-derive
1. **Relaunch (MUST include `--nohook`):**
   `open -n -a 86Box --args --vmpath "$HOME/Library/Application Support/86Box/Virtual Machines/<vm>" --vmname <vm> --nohook --noconfirm`
   then `sleep 8; pgrep -fl "vmname <vm>"` → `<vmpid>`; prompt ~25–40 s later. **`--nohook` is mandatory** —
   without it the window lives on another Space and cannot be captured. Config `…/<vm>/86box.cfg` is
   **read-only, never edit**.
2. **Window rectangle** (no special permission): compile `tools/vmprobes/rect.swift`
   (`CGWindowListCopyWindowInfo`, works from any process) into the **scratchpad** once per session, then
   `./rect <vmpid>`. **`onscreen=true` is the pre-check for everything** — false ⇒ the window is not on the
   active Space and **no capture can show live content**: say so and stop rather than trying capture tricks.
3. **Read the screen:** `screencapture -x -R<x,y,w,h> shot.png` (**always `-R`, never `-l`**), then upscale
   **4× nearest-neighbour** before reading (`run_python` + PIL `Image.NEAREST`; quick alternative
   `sips -z h*4 w*4`). Verified readable at the user's current window size (a full `dir a:` listing off a 4×
   upscale) — **never ask the user to resize, move or focus the window.**
   ⛔ **`screencapture -l<windowID>` is BANNED**: it returns a stale frozen frame whenever the window is
   off-Space or covered (it produced byte-identical "screenshots" while the guest typed). There is **no
   occlusion-proof capture path**: `CGWindowListCreateImage` is always nil on this macOS, ScreenCaptureKit
   is unreachable from a snippet runner. `sips -c` silently does nothing if the crop touches the bottom edge
   (re-check `pixelHeight`). **Never compare frames by md5 to detect change** — the blinking cursor rewrites
   the frame constantly; view the PNG. When in doubt read the **window title bar**: the user's own VM
   windows can sit exactly on top of ours.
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
   ring never came close to filling, so a "ring overflow drops keys" story is wrong. Three real failure
   modes, needing opposite fixes:
   1. **`keystroke` carrying a whole string loses ~70 % at any rate** — a System Events bulk-delivery fault,
      not timing; reproducible at will at zero delay.
   2. **`keystroke` with a digit or `.` arrives as a keypad key** — NumLock off makes it an extended key, so
      INT 16h AH=00h returns ASCII `$00` and the guest reads End/PgDn instead of the character.
   3. **Ctrl-Z is `key code 6` (Z)**; `key code 44` is `/`, so a "Ctrl-Z" built from 44 is Ctrl-`/` and ends
      nothing.
   The probe tells them apart: backlog > 0 ⇒ the guest fell behind (fix the consumer); backlog = 0 with a
   short count ⇒ the host never delivered (fix the sender).
   **That byte-exact table was measured typing at the DOS prompt.** Typing into an in-app *text field*
   double-delivered once (`saved1.md` arrived as `saved1.mded1.md`), so read the field back on screen before
   submitting anything that writes a file.

   **Two keys this host cannot inject as themselves:** **`Ctrl+Ins`** vanishes or arrives as
   Ctrl+Backspace (`$08`/`$0E`) — fn+Delete+Ctrl is a macOS system combination. **`Ctrl-Break`** needs a
   Pause key this keyboard has not got. Anything needing those goes through the guest-side ring stuff
   (`0040:17` + `(AL,scan)` at `0040:1E`, bump `0040:1C`) or a hand session.
   **`Shift+<arrow>` was WRONGLY on that list (corrected 2026-12-09):** every earlier negative (`f17=$00` by
   both routes) came from burst injection — shift make/break fired in one burst, cleared before the app
   sampled. **Timed injection (press shift, pause, arrow, pause, release) delivers the bit** — container-proven
   with real selections forming (`/root/holdsel.py`). On a real keyboard the picture is machine-specific
   (KEYDUMP, DOS 6.22/VGA VM, 2026-12-09): **right shift+arrow carries `f17=$01` rock-solid but a CORRUPT
   char (`al='2'` on `sc=$50`)** — trust the scan, not the char (build 42 normalizes); **left shift+arrow
   never sets the bit at keystroke time on that machine (`00/00`, 12/12, while held)** though idle `k17`
   reads `02` and EDIT fails identically there — environmental, parked by the user.
   **And do not trust `f17` from burst injection:** `Ctrl+V` read `$04` on one machine and `$00` on
   the other, and two of three `Alt+letter` sends arrived with `f17=$00` — match on `AL`/scan.

   **Key codes (`tools/vmprobes/ty.sh`):** `a`=0 `b`=11 `c`=8 `d`=2 `e`=14 `f`=3 `g`=5 `h`=4 `i`=34 `j`=38
   `k`=40 `l`=37 `m`=46 `n`=45 `o`=31 `p`=35 `q`=12 `r`=15 `s`=1 `t`=17 `u`=32 `v`=9 `w`=13 `x`=7 `y`=16
   `z`=**6**; `0`=29 `1`=18 `2`=19 `3`=20 `4`=21 `5`=23 `6`=22 `7`=26 `8`=28 `9`=25; `space`=49 `.`=47
   `,`=43 `/`=44 `-`=27 `=`=24 `;`=41 (so `:` = 41+shift) `'`=39 `[`=21 `]`=**30** (so Ctrl-] = 30+ctrl)
   `\`=42 `` ` ``=50 `tab`=48 `enter`=36. Uppercase and `: _ ? " > < !` = base code **using shift down** (`>`=47+shift, `!`=18+shift, `<`=43+shift).
   **A backslash cannot be a bash `case` pattern** (quoting is re-interpreted and it silently falls through
   to "no key code") — compare with `[ "$1" = "$BS" ]` before the case. `ty.sh` **aborts before posting
   anything** when a character has no mapping (`>` `!` `<` were missing until 2026-12-03): the symptom is a
   burst that typed nothing at all and looks exactly like lost keystrokes, so `DRY=1` first on any command line
   with punctuation you have not sent before.
   Helpers: `tools/vmprobes/ty.sh <vmpid> ks|kc|ksbulk|ctrlz|ctrlq <delay> <text> enter|noenter`
   (`DRY=1` generates the AppleScript and exits without touching the keyboard — use it to catch a mapping bug
   instead of corrupting a prompt) and `tools/vmprobes/cap.sh <vmpid> <name>`.

   **These are SAFETY rules, not rate rules, and reliable fast injection does not relax them** — a
   mis-targeted keystroke lands in the user's editor or chat, not the VM: **one line per burst**; type it
   *without* Enter, capture, confirm the echo **character-for-character**, **then** send Enter; if a
   keystroke does not appear send no more, re-activate and re-check. Typing **steals the user's keyboard** —
   get a hands-off window first. **Ctrl-C does not terminate a guest app.** **A bare Alt must be a HOLD**
   (`key down 58`, hold 1.2–1.5 s, `key up 58`); an instant `key code 58` lands only sporadically and looks
   like "the harness can't press Alt". **Overlapping VM windows make region capture lie** — `-R` grabs
   whatever is ON TOP of the region, returning a perfectly readable screenshot of the **wrong machine**:
   make the intended VM frontmost immediately before capturing (the typer already does) and re-read the rect
   every time, because 86Box moves windows between launches.
5. **Dead ends — spend nothing on these (re-tested; do not retry):** `AXUIElementPostKeyboardEvent`
   (including the variant run through Xcode's `RunCodeSnippet` with `dlsym`) **returns 0 and delivers nothing**;
   `CGEvent.postToPid` does not deliver; a locally compiled AX helper gets `kAXErrorAPIDisabled` (-25202),
   because only Xcode's runner is Accessibility-trusted; `AXRaise` steals focus and still does not fix
   capture. **Xcode MCP is not part of this loop.** Swift + AX memory rule (violating it SIGTRAPs): bind the
   element first — `let app = AXUIElementCreateApplication(pid)`, then
   `Unmanaged.passUnretained(app).toOpaque()`; inlining lets ARC release it and the next AX call traps in
   `_AXUIElementValidate`.
   **Synthetic pointer events are a dead end too** `[MEAS 2026-12-03]`: a CGEvent move/click does reach
   86Box's **Qt chrome** (the Media-menu floppy swap above is driven that way) but **never the emulated
   mouse** — `MPROBE` on the DOS 6.22/VGA VM read `moved=N presses=0/0` in two runs, one with capture
   confirmed active, while keystroke injection in the same session worked. **Mouse logic is developed in
   the container** (`docs/harness-dosbox.md` §Mouse); on a VM the mouse is the **user's hand**.
6. **Guest-side facts:** **`a:prog` does NOT change the default drive** — the letter applies to the program
   name only, so a relative file argument still resolves against C: (it produced a misleading
   `Runtime error 2`). Send `a:` Enter first, or pass a fully qualified path. Diagnostic programs live on
   the **scratch floppy** — run them as `a:keyrate` / `a:hwprobe` from `C:\>`. `KEYRATE.EXE` is the
   injection-ceiling probe (consumes keys exactly as MARKIT does; writes `KR.TXT`, `KRSCAN.BIN`, `KRTIME.BIN`,
   `KRBLK.BIN` to A:; Ctrl-Z ends a burst, Ctrl-] summarizes, writes and quits). `HWPROBE.EXE` is the clock/BDA
   probe (counts CPU clocks per BIOS tick, to settle whether a VM is underclocked). **Neither is a RAM probe;
   there is no `MEMPROBE.COM` on these disks.** When display detection goes wrong,
   a tiny standalone probe reporting through **BIOS teletype** beats app-level guessing: readable in any mode
   on any adapter, where direct framebuffer writes are invisible.
7. **Timing (upper bounds to poll in 10 s increments, never a licence to sleep):** relaunch → prompt ~30 s;
   **app from floppy ~14 s** (don't screenshot before ~12 s or you'll conclude it hung); a `/B` bench run
   ~60 s. **The first painted frame is the pre-load screen — empty body, notch reading `Untitled`** — because
   `RenderAll` runs before the command-line `LoadFile`. Judge an open only from the status row
   (`Loaded 5408B 130L`) or the notch after the load lands; a frame showing `Untitled` is not a failed open.

8. **Enter is routinely swallowed in the moment after a menu item runs or a dialog opens** — on the mono VM two
   consecutive Enters accepting the export browser were both lost and the third worked. **Never fire-and-forget
   an accept:** send it, capture, and if the dialog is still there send it again (a verify loop closes it). A
   whole burst can also be lost even when it began with `set frontmost` — so **verify state after every burst,
   not just before it**.
   **⛔ Never answer a dialog you have not read.** `Save changes?` defaults to **Yes** (only `Overwrite …?`
   defaults to No), and one blind Enter on it saved a stray-newline buffer straight over the pristine
   `SAMPLE.MD` fixture on the test floppy. Read the dialog, then answer it.

## Image budget: the engine caps a request at 64 images

Every `view_images` result stays in the conversation for the rest of the session and is re-sent
on every request; deleting the PNGs frees nothing, and compaction is not known to drop them.
Hitting the cap kills the session mid-pass, so images are a budget -- count them with
`tools/vmprobes/imgbudget.sh` (log in the scratchpad, warns at 40 of 64).

* **Read a screen as TEXT, not pixels:** `ocr <big.png>` (`tools/vmprobes/ocr.swift`, Vision,
  language correction OFF -- with it on, Vision "corrects" DOS punctuation away).
* **OCR is NOT the pre-Enter echo check.** Measured on real captures: a full 10-file `dir a:`
  listing came back exact including the volume serial and the free-bytes line, but `C:\>ver`
  read as `C:\ver`, a staged `dir a:` echo read as `dir ai_`, and `SAMPLE2` as `SAMPLEZ`. It
  drops punctuation and cannot see the cursor, so it cannot prove a command line is exact.
* **Pack screens into one image:** `mont out.png label=path …` (`tools/vmprobes/mont.swift`).
  Four full 80×25 screens at 1100×760 cells read fine in a single view. View montages at
  quality medium/high -- `quality: "low"` thumbnails a canvas that size into grey blocks.
* **The loop that spends ~1 image per 4 commands:** stage the command on up to four VMs
  without Enter → capture each → `mont` the four prompt lines → view that ONE image and read
  all four echoes back → Enter → read the results with `ocr` (0 images).
* **Pixels stay mandatory** for what OCR cannot see: colour, intensity, inverse video, blink
  and cursor position -- i.e. every adapter/attribute rendering judgement, which is the whole
  point of the VM pass. Budget those views; spend nothing else on pixels.
* Rotate a **fresh session per VM-pass sub-phase** rather than one long session; the budget
  cannot be reclaimed inside a session.

## Measuring free RAM with the app loaded
DOS 3.3 is single-tasking, so put the probe **inside a test-only copy of the app**: capture
`MemAvail`/`MaxAvail` into globals at the points of interest (first line of `main`, after load, at peak),
then in `ExitApp` — after the video mode is restored, cursor at 1,1 — `WriteLn` them; the RTL prints them
straight to the prompt, readable off a screenshot. Two traps: `MemAvail` at exit measures *retained* memory,
not peak (capture a peak separately); and **lazily-initialised structures never run** — the entity table is
built on first entity lookup and `sample.md` contains no named entities, so loading it moves only ~7.7 KB.
Force the path (parse a string containing `&amp;`) or the measurement proves nothing.

## Test disks and getting data to a VM
`mktest-A/B/C/D.DSK` in **`disks/`**, one per agent VM, 1,474,560 B FAT12 (`mformat -t 80 -h 2 -s 18`), labels
`MKTEST_A`..`MKTEST_D`. **Only the volume label differs** — contents are identical, so which disk sits in which
VM doesn't matter; identify a VM by its **window title**, not the disk label.
**Manifest — what a freshly staged disk holds** (a spec, not a record of what a disk holds *now*: read the
image for that). `MARKIT.EXE` (built fresh from source at staging) · `README.TXT` (regenerated at every
staging) · probes `EGAID.EXE` / `KEYRATE.EXE` / `HWPROBE.EXE` from `tools/vmprobes/` · fixtures `SAMPLE.MD` /
`SAMPLE2.MD` / `GFMREF.MD` from the repo `sample.md` / `sample2.md` / `MarkdownTestReference-GFM.md` ·
`ENT3.MD` / `BIG.MD` / `U2049.MD` / `SEL.MD` (line 1 starts with a TAB, for selection work). **The last four
are not in git — their only copies live on the disk, so extract them before rebuilding an image and never
regenerate them from a guess.** Guest writes land on the disk that ran (`mktest-D.DSK` holds `SAMPLE.HTM` +
`U2049.HTM` + `SAVED1.MD` from the last export and Save As runs) — the expected mtime/md5 divergence below, not
corruption. A/B/C share one volume serial (they were copied from a single image) and `mktest-D` has its own, so
the serial identifies an image but does **not** prove contents match — compare `MARKIT.EXE` md5 for that.
**`EGAID.EXE` md5 `f03818ae…` is the correct-register probe** — any EGAID off an earlier disk asked the BIOS
the wrong question, so its answers are worthless whatever the disk says (see *Video detection*). Previous image
backups are kept locally in `~/markit-floppy-backup/`, never in Dropbox.
**Read an image with `mdir` in full**: piping it through `tail` once cut the label/serial header and
manufactured a "the volume label is gone" false alarm. Gitignored (binaries, not source): **the repo is the
record, the image is not.** Do not carry an image md5 or a `MARKIT.EXE` size forward as an inventory — it goes
stale at the next refresh. Hash what matters *after* staging, by extracting it back out of the image.
**`disks/` is the one home for disk images** — test floppies, utility floppies (`CTMOUSE.DSK`) and the VHD
images the containers boot. Only the deploy floppy `markit35.DSK` stays in the repo root. **Moving an image
breaks any VM that has it mounted by path** — re-pointing is the user's job in the 86Box UI, never ours.
**Identify a test floppy by volume label and `MARKIT.EXE` size, never by About** — `APP_BUILD` increments
only on a deploy, so several different binaries all report the same build number. Bump `APP_BUILD` on
request if hand-testing needs an unambiguous About string; never silently.
- **A DIFFERENT floppy image CAN be attached while the VM runs** `[MEAS 2026-12-03]`: Media → Floppy 1 →
  *Existing image…*, pick the file, and the running guest reads the new disk immediately (`dir a:` showed
  the new label, serial and files with no reboot). What must NOT happen is **rewriting an image file in
  place while a VM holds it** — that is the stale-directory-cache failure the old "cannot hot-swap" rule
  conflated with attaching. **Before writing any image, check nothing holds it: `lsof -c 86Box` names the
  `.DSK` each running VM has open** — it also reveals what is really in a VM's A: (one VM was found
  hand-testing from `markit35.DSK` while its "own" mktest disk sat unused, so never assume a VM↔disk
  pairing), and it is how an attach is confirmed (the fd path changes). The **`kill -9` → rewrite → start**
  workflow stays as the procedure for *rewrites* of an image file, and as the fallback if an attach misbehaves.
  Never `mcopy` into an image a VM has open, including the deploy image.
- **Scripting the attach (86Box 6.0):** the **Media** menu-bar item is native and AX-visible
  (`get name of every menu bar item of menu bar 1` lists it) but its items expose **no position/size**, so
  click it from an OCR bounding box of the menu-bar strip (`screencapture -x -R0,0,<W>,40`, px ÷ 2 = points;
  a scratchpad `ocrbox` + CGEvent `clicker` pair). The sub-popup below it is Qt-drawn and **invisible to AX**,
  so navigate it with the **keyboard, not the mouse**: with Media open, `↓` selects *Floppy 1*, `→` opens its
  submenu, and only then click the submenu row by OCR coordinates — **clicking the parent row dismisses the
  whole menu** (measured). The native **Open** panel IS AX-able (it appears in `name of windows`): `keystroke "g`
  using {command down, shift down}` → type the full image path → Enter → Enter. **Confirm with `lsof -p <vmpid>`
  and look for `disks/…`** — a `grep "\.DSK"` can find nothing because of lsof's column layout. Verified live on
  three attaches across two VMs, including back-to-back swaps.
- **A guest write changes the host image file**, so after a run its md5 no longer matches its siblings —
  expected, not corruption. Identify which image a VM used by **mtime**, then read it.
- **`General failure reading drive A` / `Abort, Retry, Fail?` is usually the stale directory cache of a
  running VM, not a damaged disk** — relaunching the VM cleared it in the one case seen. Never conclude an
  image is corrupt from a single A/R/F, and never leave a VM parked at that prompt: it swallows the next burst.
- **Never write or re-encode a VM disk.** A `qemu-img` raw→vpc round-trip once changed a disk's container
  geometry and 86Box refused the disk: **no VPC round-trips, ever.** Deliver test builds on the scratch
  floppy. If repairing a VM disk looks necessary, **stop and ask the user** — VM disks and their backups are
  the user's.

## T29: what the four agent machines actually report (measured 2026-12-02, `HWPROBE`)
| machine | INT 11h `AX` | INT 10h `AH=0Fh` | INT 10h `AX=1A00` | BDA `40:63` | clock ticks A / B | refresh |
|---|---|---|---|---|---|---|
| mono (MDA, DOS 3.30) | `447D` | mode `07` | `AL=1A00 BX=0000` (echoed) | `$3B4` | 100 / 122 | 49 Hz |
| CGA (DOS 3.30) | `446D` | mode `03` | `AL=1A00 BX=0000` (echoed) | `$3D4` | 100 / 121 | 60 Hz |
| EGA (DOS 6.22) | `446D` | mode `03` | `AL=1A00 BX=0000` (echoed) | `$3D4` | 99 / 116 | 60 Hz |
| VGA (DOS 6.22) | `446D` | mode `03` | **`AL=001A BX=0008`** (answered) | `$3D4` | 31 / 39 | 70 Hz |

* **The equipment word discriminates nothing here**: CGA, EGA and VGA all return `446D`, and the video field
  (AL bits 4–3) reads `11b` on all four including the colour ones. MDA differs only in bit 5 (`$10`), a
  reserved bit — keying on it would be wrong off these machines.
* `AH = $44` on all four, which is why `MonoAdapter` (`(AH and $30) = $30`) and `EgaPlusAdapter`
  (`(AH and $08)`) are **measured dead**, not merely suspect.
* What does discriminate, and the detection ladder built on it → *Video detection* below.
* **Not yet measured:** the `IBM RUNTIME CONFIG` @ `F000:AA55` signature `EgaVgaRom` relies on — `HWPROBE`
  never reads it. Measure it before rewriting either adapter test.
* `BDA 40:84` is a **BYTE**, and only some BIOSes maintain it: the DOS 6.22 pair reads `$18` (25 rows, with
  `40:85`=`$10` — the old "`0E18`/`1018`" was HWPROBE reading a **word**), while the DOS 3.3 machines read
  `$00`, so on a PC/XT-class BIOS it is dead space and reads as "1 row". `ROWS84.EXE` prints byte/neighbour/word
  side by side. Read the answer off a redirected file, not off the screen: OCR flipped `$00`/`$08` between two
  captures of the same frame.
* The `HWPROBE.EXE` on the four floppies predates the `0859401` fix: blank `Hz=` (the LongInt overflow) and
  the old field name `BDA_10_kbdlen`. The tick counts are still valid; rebuild and re-stage for Hz.

## Video detection: the display decides, not the card

* `InitVideo` picks mono/colour from **BDA `40:63`**
  (`$3B4` mono, `$3D4` colour — measured correct on all four machines), so a colour EGA or VGA gets **mode 3**
  rather than being forced into mono mode 7. The `F000:AA55` signature is present on EGA *and* VGA whatever
  monitor is attached, so a card-based chain is display-blind; it survives only as the fallback when `40:63`
  holds neither known port. INT 11h still discriminates nothing (`AX=446D` on CGA/EGA/VGA, `447D` on MDA,
  `AH=$44` and video field `11b` on all four), so `EgaPlusAdapter`/`MonoAdapter` are fallback-only.
  **`VideoKind`** (`vkMono/vkCga/vkEga/vkVga`) = `40:63` for the display, then **`AX=1A00` answered with
  `BX≠0`** ⇒ VGA-class (mono/CGA/EGA echo it as an IRET stub), then **`AH=12h BL=10h`** to split EGA from CGA.
  The kind prints on the About version line so a VM screenshot can confirm it. `/M` `/C` override everything.
* **⚠ `AH=12h` subfunctions are selected by `BL`, NOT `AL`** — IBM PS/2 & PC BIOS Interface TR p.2-32 and its
  Video Presence Test p.4-14, RBIL, Dyck/Dyck/Kliewer 2nd ed, Epson DBIOS ("subfunctions for function 12h are
  called by (BL) register values, and not (AL) register values as in other functions"). Returns **`BH` = video
  state** (00 colour /3Dx/, 01 mono /3Bx/) and **`BL` = installed memory** (00=64K 01=128K 02=192K 03=256K),
  `CH` feature connector, `CL` switch settings; presence = `BL≤3` and the `BH=$FF` sentinel moved. **Never test
  `AH` after the call** — the Tseng ET4000 BIOS v8.00n destroys it `[RBIL]`. The 04/05 "EGA colour/mono" codes
  are **Display Combination Codes from `AX=1A00` BX** (RBIL table 00039: 1 MDA, 2 CGA, 4 EGA colour, 5 EGA
  mono, 7 VGA mono, 8 VGA colour), *not* returns of `AH=12h`.
* **⚠ A `12h` call with the selector in `AL` is an unknown subfunction: the BIOS leaves the registers alone,
  so such a test can only ever answer "no EGA"** — a false negative that looks exactly like a working test, and
  the reason a wrong-register probe once "measured" that DOSBox does not implement this call at all.
  `EGAID.EXE` carries the correct call. The `F000:AA55` system-BIOS string is **not a card test**.
* **Measured adapter labels.** Container as CGA negative control `[MEAS 2026-12-03]`: with the correct call
  `machine=cga` gives `BH=FF BL=10` (sentinels survive ⇒ CGA) and `AX=1A00` echoes, while the default machine
  gives `BH=00 BL=03` with `AX=1A00` answering VGA first — so About reads **`[CGA]`** under `machine=cga` and
  **`[VGA]`** by default, making the CGA half of the ladder container-checkable. The **EGA positive** is
  `[MEAS 2026-12-03]` on the EGA VM: About reads **`[EGA]`** with Blue as its default theme. That is agreement
  with **86Box's EGA BIOS implementation**, not a measurement of a physical IBM EGA card. The label is
  **self-evidencing**: a wrong-register `12h` call leaves the registers untouched so the sentinel survives and
  the answer is always "no EGA", so `[EGA]` cannot have come from the pre-`9d52b17` code.
* **`VerifyBuffer`** write-reads one cell at startup (**8** attempts — CGA snow makes a single failed read-back
  meaningless) and follows whichever buffer is really there, because EGA can relocate its text buffer and a
  misdetected combo card otherwise paints perfectly into RAM nothing scans.

## Mono display truth — pixel-measured on the mono VM (sole source; do not re-state elsewhere)

* **Three levels only:** black `rgb(0,0,0)` · **mid green `rgb(11,188,43)`** (L=140) · **bright green
  `rgb(57,255,96)`** (L=201). Reachable cells: `$07` mid ink on black · **`$0F` bright ink on black** (44%
  above `$07` — a real second ink level, and one no theme uses yet) · `$70` black ink on the lit field ·
  `$78` mid ink on the lit field (a 31%-below-field dim, so `AT_DIM` is sound) · `$00`/`$08` black
  (**non-display = invisible text**).
* **One lit field, and the background has no intensity bit** (bit 7, where it would live, is BLINK) ⇒
  **a "dim green field" is unconstructible**, not merely unsupported — dithering cannot rescue it either,
  because black ink requires that cell's field to be lit and a dithered cell is not lit. **Hierarchy on mono
  comes from ink level vs field, never from two fields.** `$70` ≡ `$F0` and `$78` ≡ `$F8` (bit 7 buys nothing
  on a field, and **`$F0` does blink**, observed live — a static capture cannot show it). A lit field needs
  foreground RGB `000`: `$7F`/`$FF` fields are **BLACK**, and **`$77` is white on BLACK**, not white-on-white.
* **`$07` and `$70` are at DIFFERENT luminances — measure the pixels, do not read the IBM table.** A `$70`
  space (menu/status bar) is `rgb(13,193,46)`; a `$07` glyph or solid `█` (body text, scrollbars) is
  `rgb(3,148,22)` — **body text 23% dimmer than the UI field**, both 100%-coverage cells. IBM's four-decoding
  table and the `pc-video-adapters` skill both say 2/3 and 2/3, i.e. **equal — the table does not predict our
  accepted target.** Probe: `tools/vmprobes/attrswatch.pas` → `SWATCH.EXE` (8.3 name required), off a user
  capture, blink-disabled frame, grid calibrated on the probe's own bands and cross-checked against the `$01`
  underline landing on scanline 12.
* **In 80×25 text every adapter shows 16 colours at once.** CGA's are fixed RGBI; EGA picks 16 of 64 hardware
  colours (`[OA2]`, attribute controller `3C0h`); VGA's palette is redefinable. An EGA-vs-VGA split buys a
  *redefinable* palette and 43/50-row text, **never more simultaneous colours**.

## Key encodings on a real BIOS — sole source

Measured with `tools/vmprobes/keydump.pas` `[MEAS 2026-12-03]`, log written to the floppy and read back with
mtools — **never OCR'd**.

* Tab `AL=$09 sc=$0F` · Shift+Tab `AL=$00 sc=$0F f17=$02` · plain arrows/Home/End
  `sc 4B/4D/48/50/47/4F f17=$00` · `Ctrl+Z/Y/X/C/V` = `1A/19/18/03/16`, scans `2C/15/2D/2E/2F` · Alt+letter
  `AL=$00` + the letter's scan.
* **Ins and Shift+Ins are indistinguishable** (`AL=$00 sc=$53`, `f17=$00` for both) — the BIOS reports no
  shift for Ins, so a Shift+Ins binding cannot be distinguished from plain Ins by the record alone.
* **The `f17` flag byte is unreliable from injection, in both directions** (`Ctrl+V` read `$04` on one machine
  and `$00` on the other; `Alt+F`/`Alt+H` arrived with `$00` twice out of three sends yet `Alt+E` carried
  `$08`; `Ctrl+Z` has been seen with `$00`) — the **`AL`/scan pair is the only dependable half**, which is what
  the app matches on.
* **`0040:26` is inside the keyboard ring buffer** (`0040:1E..3F`), not a flag byte: `keydump`'s `f26` column
  merely tracked the last word written there, which is why "`0040:26` is unchanged by Ctrl-C" holds.

## What the loop can prove
Adapter rendering and mode set/restore on **all four adapters — CGA, VGA, EGA and MDA/mono** (mono was the
last: `markit a:sample.md` from a cold prompt; dialog, menu bar, borders and dithered mono scrollbar patterns
all clean), bare-Alt menu behaviour, `Alt+F`, Help→About, the Save As browser, plain Save writing correct
bytes to B:, Save As writing a file to A:, **opening a document from a drive other than the app's** (app on
`A:`, `markit b:sample.md`), clean exit restoring a normal prompt, and keyboard injection at measured rates.
**Focus position, selection and any other attribute-only state cannot be judged from OCR** — those still need
a pixel view (see *Image budget*).
