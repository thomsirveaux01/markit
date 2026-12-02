{ Stack size: 8 KB, deliberately. Measured on MS-DOS 3.3 with a stack canary
  (rules.md T13): the deepest path we have - load a document and export it to
  HTML - uses 1,404 B of the 16 KB the RTL reserved by default, and the engine
  recurses only on block/inline nesting. 8 KB is ~5.8x that, and the 8 KB saved
  is 8 KB more of conventional RAM for the document. Set in the SOURCE rather
  than with -Cs8192 so a build cannot silently forget it. Do not go below 8 KB
  without re-measuring on a deeply nested document. }
{$M $2000,$0}
program markit;
{ Time to Mark It! - DOS TUI front-end (clean-room, MIT).
  Direct-video + shadow-buffer renderer (no teletype), FreeDOS-EDIT-style
  chrome (mono mode 7 on MDA/Herc/EGA/VGA; color mode 3 on CGA-class). Links the shared CommonMark engine (unit cmark) for
  HTML export. Source is ASCII-only; CP437 glyphs are #$xx literals. }
{$mode objfpc}{$H+}

uses Dos, cmark;

const
  { Version. A "deploy" = increment APP_BUILD, rebuild, copy binary to the
    floppy image (rules.md). v0.1.0 build 1 = HELLO.EXE era; build 2 was
    compiled but never deployed; build 3 = first MARKIT.EXE deploy;
    build 4 = blink fix (AT_INV $87->$70) + MDA mode fallback;
    build 5 = Alt menus, differential flush, EDIT scrollbars, adapter-aware
    video (CGA fix + AH=0Fh exit restore), BIOS drive probe;
    build 6 = UTF-8 display/input conversion (em dash was shown as CP437
    mojibake), 8088 render speed (Word-compare flush, no per-cell multiply),
    EDIT-style menu bar (Alt highlights, arrows move, Down/Enter opens),
    EDIT window frame (borders + filename notch), CGA cursor fixes + /M /C
    video override switches;
    build 7 = INT 9 hook for bare Alt (XT-class BIOSes never deliver it via
    INT 16h) + per-line dirty redraw (8088 typing: ~2100 rebuilt cells ->
    ~80) + conditional SetCursor/ShowCursor;
    build 8 = hardware-truth adapter detection (ROM signature + CRTC port
    probes + post-set mode verify) fixing the real-CGA black screen; fixed
    INT 9 hook far-call (LES - old DWORD PTR call jumped to garbage); fixed
    malformed UTF-8 in SAMPLE.MD; Ctrl-Break screen guard.
    (MsDos-for-Intr conversion was attempted here and REVERTED: FPC 3.2.2
    16-bit MsDos() hangs inside SetVideoMode on DOS 3.3 - Intr stays.);
    build 9 = REAL 86Box 8088/CGA verification. INT 11h video bits read from
    AH, not AL (AL bit 3 is a printer-count bit: the XT BIOS here returns
    AX=$006D, so build 8 saw a phantom EGA and asked CGA for mode 7 = pure
    black); CRTC presence probes now sample for ~40 ms instead of twice 214 us
    apart (they missed the ~45 us retrace window and reported no card at all);
    INT 9 hook REMOVED (its `call WORD PTR ES:[BX]` chain is a NEAR call and
    hung the app on the first keystroke) - bare Alt is now detected by polling
    the BIOS Alt flag byte 0040:17 on the down edge; CGA color attributes
    un-swapped ($07 text / $70 reverse - they had been inverted, hidden by the
    test DOSBox's nibble swap); Ctrl-Break chains by restoring the vector and
    re-issuing INT 1Bh instead of a hand-rolled far call.;
    build 10 = em dash now renders as '-' (it mapped to the CP437 box glyph
    $C4, which read as a stray character in running text); drive-prefixed
    command-line paths normalized ("MARKIT B:FILE" is drive-RELATIVE and
    failed to open on the real VM - now rewritten to "B:\FILE"); bare-Alt
    menu arming hardened (Alt flag also sampled on loop entry so a press
    during a repaint is not lost, and a dedicated sentinel key code instead
    of $0F, which collided with Shift+Tab); /P perf overlay = PIT-timed
    per-frame breakdown + boot time in the status line; the O(document)
    longest-line scan behind the horizontal scrollbar thumb is cached;
    build 14 = BIOS DATA AREA READS FIXED. Every 0040: access now goes through
    Ptr(seg,ofs)^ instead of the Mem[]/MemW[]/MemL[] intrinsics: on the real
    86Box 8088/CGA VM the /P overlay reported a key queued (q=1) permanently
    while the app sat idle and the Alt flag stuck at 00 even though a
    SMALL-model program watching the same bytes saw it change - which is what
    made bare Alt dead and the wait loop skip its Alt polling. The /P overlay
    now prints each byte both ways plus 0040:0049 as a known-value control
    (must be $03 on CGA). Also: full-screen video flush writes ONE far word per
    cell instead of two far bytes (VColorW/VMonoW), and the longest-line cache
    is updated incrementally instead of rescanning the document per keystroke;
    /P telemetry shows head/tail ring offsets and an Alt-flag-seen counter.;
    build 15 = THE ACTUAL CAUSE, found with MEMPROBE.COM on the real VM (the
    build-14 diagnosis was only half right - Mem[] and Ptr()^ were proven to
    agree on every byte, including the 0040:0049=$03 control, so the intrinsics
    were never the problem). KeyQueued compared 0040:1C against 0040:1E, but on
    this BIOS 0040:1E is the video rows/columns word ($3062, constant) - not the
    ring tail - so KeyQueued was PERMANENTLY TRUE: NextKey never entered its
    wait loop (never polling the Alt flag) and blocked inside INT 16h AH=00,
    which a bare Alt can never wake. That is the whole "Alt does nothing, only
    Alt+F works" bug, and the /P `q=1` while idle. Correct pair: 0040:1A tail,
    0040:1C head (proven: 1C moved $0034->$0038 as keys arrived, 1E never did).
    MEMPROBE also proved the harness CAN deliver a bare Alt (ALT DOWN/UP with
    0040:17 $00->$08->$00), so the earlier "harness cannot press Alt" conclusion
    was wrong and bare Alt is testable end to end.
    build 11 = 8088 RENDER PERF. Measured on the real 86Box CGA VM with the
    /P overlay: a plain keystroke cost ~50 ms of CPU (chrome ~34 ms, video
    diff ~17 ms). Two structural fixes: (a) FlushVideo now diffs only the rows
    written since the last flush (DirtyTop/DirtyBot window maintained by every
    Shadow writer: a keystroke is ~160 cells instead of 2000, and a frame that
    changed nothing does no video work at all), and (b) the chrome layers -
    menu bar, title, frame, borders, scrollbars, status line - are redrawn
    only when their inputs change instead of every frame. The perf clock moved
    from the PIT latch read to INT 1Ah (the PIT numbers did not add up); the
    PIT value is still displayed as 'pit' to cross-check it.
    build 20 = HTML EXPORT FIXED, and the engine de-managed. The 16-bit export
    defect (rules.md T1: silent death exporting any document beyond a tiny one,
    a hang on DOS 6.22 and a 0-byte file on DOS 3.3) is gone. Root cause was
    the FPC i8086 compiler's automatic managed-type bookkeeping on heap
    records; the fix removes the mechanism rather than dodging an instance of
    it, by taking EVERY managed field off the document path. TBlock and TInline
    lost theirs in the earlier pooling stages; this build finishes the job -
    the link-reference table, TParser.FLines, Parse's per-line path array, two
    dead fields on TInlineParser (FDelims/FDelimCount: written on every
    delimiter run, never read by anything), and finally TInlineParser's own
    FSource/FBuf, which were two `string` fields in a heap-allocated class the
    parser creates and destroys once per LINE. The engine now has no dynamic
    array and no managed field, and an engine-only link shows 64 runtime
    helpers instead of 77: fpc_dynarray_setlength, fpc_dynarray_high,
    FPC_DYNARRAY_ASSIGN, FPC_COPY, FPC_INITIALIZE, FPC_ADDREF and fpc_finalize
    no longer link at all. Verified on MS-DOS 3.3: 13 inputs byte-exact against
    the native reference across two consecutive boots, and the real ExportHtml
    returning OK with the app still alive for every document tested.
    Export now offers a .HTM extension, not .HTML (8.3 names). Also banked:
    the block-tag and HTML-block-type table compaction. 185,304 B, DGROUP
    58,084 (build 19 was 188,308 / 59,980). Built -Tmsdos -WmLarge -CX -XX
    -O2 -Os. }
  { build 21 = the size pass: -21,326 B off the app and -15,576 B off DGROUP,
    with the export byte-identical to build 20 on real MS-DOS 3.3. Four
    changes, each committed and re-measured separately, all 652/652 native
    under -Cr -Co -Ci at every step:
      - the exported HTML no longer carries a <style> block. The body is pure
        semantic HTML, so it renders in the viewer's own styles, and old or
        minimal viewers simply ignore it.
      - the file browser calls classic INT 21h FindFirst/FindNext (AX=4E00h/
        4F00h) directly instead of the RTL SearchRec machinery, and
        TParser/TInlineParser became objects rather than classes (no VMT).
      - the export free-space pre-flight calls INT 21h/36h itself instead of
        pulling in the RTL DiskFree path, which on this target also drags the
        7303h CD-ROM probe. Verified in-guest against the RTL: identical value.
      - the two big Unicode tables got new formats. Entities now store raw
        UTF-8 bytes instead of hex, with the replacement length encoded in the
        separator byte so the walk needs no sentinel scan (24,811 -> 18,595 B,
        all 2,125 entities kept, decode proven identical to the old blob).
        Case folding is now a 302-record range table instead of a 1,559-entry
        per-code-point table (11,622 -> 2,887 B); the generator refuses to
        emit unless it agrees with the old table for every code point
        U+0000..U+1FFFF, and old vs new were confirmed byte-identical on the
        i8086 target itself.
    Note DGROUP holds the read-only data, so these tables were 63% of DGROUP;
    that is why the two data items moved RAM far more than the code items.
    163,978 B, DGROUP 42,508 (headroom 23,028, was 7,452). Built -Tmsdos
    -WmLarge -CX -XX -Xm -O2 -Os. }
  { build 22 = correctness first, and the size work continued. -8,270 B off the
    app and -4,974 B off DGROUP since build 21, with the export of SAMPLE.MD
    still byte-identical to the build-20 reference output. The user-visible
    fixes:
      - EMPHASIS FLANKING WAS WRONG FOR EVERY NON-ASCII CODE POINT ABOVE
        U+7FFF. The Unicode punctuation/symbol predicate took a 16-bit SIGNED
        Integer while its table runs to 129,994, so the compiler proved 177 of
        its 334 ranges unreachable and deleted them: 4,453 code points answered
        "not punctuation" on this target, which is why asterisk and underscore
        emphasis came out wrong around astral and high-BMP characters. Invisible
        natively, where Integer is 32-bit. Replaced the whole predicate with a
        generated sorted range table plus one binary search, proven over all
        1,114,112 code points against the original chain and re-proven on the
        i8086 target itself. The same class of bug also made WaitTick's
        anti-hang bound always-false, so a stuck timer counter spun forever;
        fixed. The i8086 build now reports ZERO "comparison might be always
        false" warnings, down from 307, and that count is a standing gate.
      - A LARGE EXPORT CAN NO LONGER CRASH OR WEDGE THE MACHINE. All seven
        engine allocation sites are checked; out-of-memory is reported as
        'Export failed: not enough memory' and an oversized document as
        'Export failed: document too large' instead of writing through a nil
        pointer at 0000:0000. The parse now runs BEFORE the output file is
        created, so a failed export leaves no 0-byte file behind.
      - KEYBOARD: the modifier flag byte was read from a register that INT 16h
        never fills, so it was always zero and Alt+letter and Shift+Tab could
        never work. It now comes from the BIOS data area keyboard flags.
        Alt+letter confirmed working by the user on real AT-class hardware.
      - FILE BROWSER: a volume label is no longer listed as if it were a file.
      - SAVE AND QUIT: free space is checked before writing, a failed save no
        longer quits the editor, and the exported name uses .HTM, not .HTML,
        because 8.3 filenames are the contract here.
      - ADAPTER PALETTE: the four duplicated attribute triples are now defined
        once. Documented while doing it: MDA decodes only four foreground
        patterns and has NO dim at all, so the mono dim attribute is a
        placeholder pending real-MDA verification, not a dim colour.
    Memory work, none of it user-visible but all of it headroom: allocation
    peaks cut (exact-sized splits, +25% growth instead of doubling, content
    slices borrow the pool), hot-path per-character allocations removed, the
    4 KB file buffer moved off DGROUP onto the heap, and the default stack
    halved to 8 KB, which is +8,240 B of free conventional memory at start-up.
    155,708 B, DGROUP 37,534 (headroom 27,998, was 23,028). Built -Tmsdos
    -WmLarge -CX -XX -Xm -O2 -Os. } 
  APP_VERSION = 'v0.1.0';
  APP_BUILD   = 22;

  COLS = 80;
  ROWS = 25;
  CELLS = COLS * ROWS;

  { layout (1-based, EDIT-style window frame):
    row 1  menu bar
    row 2  top border + filename notch (up arrow at the scrollbar top)
    rows 3..22  text, between left/right border columns
    row 23 bottom border (down arrow at the scrollbar bottom)
    row 24 horizontal scrollbar (left/right arrows at the ends)
    row 25 status line }
  MENU_ROW    = 1;
  TITLE_ROW   = 2;
  EDIT_TOP    = 3;
  EDIT_BOTTOM = 22;
  BORDER_ROW  = 23;
  HSCROLL_ROW = 24;
  STATUS_ROW  = 25;
  VSCROLL_COL = 80;
  FRAME_LCOL  = 1;
  FRAME_RCOL  = 79;
  EDIT_LEFT   = 2;
  EDIT_RIGHT  = 78;

  { Attributes: AT_BG is constant; AT_TEXT/AT_INV/AT_DIM are runtime vars
    set by InitVideo per adapter class (mono mode 7 vs color mode 3).
    Blink bit 7 must stay CLEAR in every attribute ($87-era chrome blinked
    on real MDA/VGA hardware). }
  AT_BG   = $00;  { black on black, empty dark cell (both modes) }

  { CP437 glyphs }
  G_NW  = $DA; G_NE = $BF; G_SE = $D9; G_SW = $C0;
  G_H   = $C4; G_V  = $B3;
  G_LT  = $C3; G_RT = $B4;
  G_BLK = $FF;
  { Arrows: CP437 $1E up-triangle, $1F down-triangle, $10 left-triangle,
    $0F right-triangle. Scrollbar track = $B2 light shade (crosshatch),
    thumb = $DB full block - the MS-DOS EDIT scrollbar look. }
  G_UP  = $1E; G_DN = $1F; G_LF = $10; G_RR = $0F;
  G_TRACK = $B2; G_THUMB = $DB;

  { Synthetic key records produced by NextKey itself. They must be values INT
    16h can never return, so no real key can collide with them. Build 9 used
    $0F for the bare-Alt arm - that is exactly what Shift+Tab arrives as. } 
  KEY_ALTARM = $FF;   { bare Alt pressed: toggle the menu bar }

type
  { NOT packed: on an 8088, packed-record field access costs shift/mask
    sequences, which made the 4000-cell FlushVideo diff loop crawl. Two Byte
    fields in a plain record are still exactly 2 bytes. }
  TCell = record
    Ch:   Byte;
    Attr: Byte;
  end;

var
  { ---- video ---- }
  VColor: array[0..CELLS*2-1] of Byte absolute $B800:$0000;
  VMono:  array[0..CELLS*2-1] of Byte absolute $B000:$0000;
  { Word aliases of the same two apertures. A text-mode cell is char+attr, and
    little-endian makes it exactly one Word (low byte = char, high byte = attr),
    so the flush can push ONE far word store per cell instead of two far byte
    stores. On an 8088 in the LARGE model every far access reloads the segment,
    which is why the byte-wise full-screen flush measured 94.7 ms (24 us/byte).
    The byte arrays stay for the byte-wise paths. }
  VColorW: array[0..CELLS-1] of Word absolute $B800:$0000;
  VMonoW:  array[0..CELLS-1] of Word absolute $B000:$0000;
  IsMono: Boolean;
  OrigMode: Byte;   { video mode to restore on exit }
  Shadow:  array[0..CELLS-1] of TCell;  { what we want on screen }
  RealBuf: array[0..CELLS-1] of TCell;  { what is actually in video memory }
  { Word aliases: the diff loop compares one Word per cell, not two fields }
  ShadowW:  array[0..CELLS-1] of Word absolute Shadow;
  RealBufW: array[0..CELLS-1] of Word absolute RealBuf;
  FullRedraw: Boolean;  { True => next FlushVideo repaints every cell }
  ParamForceMono, ParamForceColor: Boolean;  { /M /C command-line overrides }

  { runtime attributes, set by InitVideo per adapter class (see there) }
  AT_TEXT, AT_INV, AT_DIM: Byte;

  { ---- document ---- }
  Lines:   array of string;
  CurLine, CurCol: Integer;
  VScroll, HScroll: Integer;
  Modified: Boolean;
  CurFile:  string;
  UseCRLF:  Boolean;

  { ---- menu state ---- }
  InMenu:    Boolean;  { dropdown open }
  InMenuBar: Boolean;  { menu bar active, no dropdown (EDIT-style Alt state) }
  MenuSel:  Integer;   { 0 = File, 1 = Help }
  MenuItem: Integer;

  { ---- browser state ---- }
  InBrowser: Boolean;
  BrowserMode: Byte;   { 1 = open, 2 = save as, 3 = export html }
  BDrive:    Byte;
  BPath:     string;
  BFiles:    array of string;
  BDirs:     array of string;
  BFileSel, BDirSel: Integer;
  BFocus:    Byte;     { 0 name, 1 files, 2 dirs, 3 ok, 4 cancel, 5 help }
  BName:     string;
  BResult:   string;
  BResultOk: Boolean;

  { ---- dialogs ---- }
  InHelp:  Boolean;
  InAbout: Boolean;

  { ---- perf: dirty tracking (8088) ---- }
  LineDirty:   array of Boolean;  { parallel to Lines: row must be rebuilt }
  LastVScroll, LastHScroll: Integer;
  LastCurC, LastCurR: Integer;    { hardware cursor position, -1 = unknown }
  PrevInMenu, PrevOverlay: Boolean;

  { Video dirty rows (1-based). Every Shadow writer marks its row; FlushVideo
    diffs ONLY the marked rows. A bounding box (DirtyTop..DirtyBot) was not
    enough: a keystroke dirties a text row AND the status line, and the box
    between them was 23 of 25 rows - almost the whole screen. }
  RowDirty: array[1..ROWS] of Boolean;
  DirtyAny: Boolean;

  { ---- chrome caching: static layers are redrawn only when their inputs
    change (menu bar, title, frame, borders, scrollbars, status line) ---- }
  ChromeStaticOk: Boolean;   { frame + bottom border already drawn }
  LastMenuSig:    LongInt;
  LastTitleFile:  string;
  LastVSRow, LastVSCount: Integer;
  LastHSRow, LastHSMax:   Integer;
  LastStLine, LastStCol, LastStItem: Integer;
  LastStBar, LastStMenu: Boolean;
  LastStMsg: string;

  { ---- bare Alt: detected by polling the BIOS keyboard flag byte (no hook) ---- }
  AltLastDown: Boolean;   { edge state for the 0040:17 bit-3 watch in NextKey }
  AltWasHeld: Boolean;    { latch so AltSeen counts presses, not polls }
  AltSeen:    LongInt;    { Alt presses seen by any poll (proof the read works) }
  OldInt1B: Pointer;      { saved Ctrl-Break vector (INT 1Bh) }
  BreakGuardOn: Boolean;

  { ---- perf overlay (/P): PIT counter 0 timing, for 8088 field profiling ---- }
  PerfOn: Boolean;
  PerfPhases: Boolean;  { live per-frame timing - OFF while benching }
  PerfTA, PerfChrome, PerfFlush, PerfFrame, PerfPit, BootMs: LongInt;  { ticks }
  { tick-based benchmark results, in TENTHS of a millisecond per iteration }
  BenchType, BenchFull, BenchIdle, BenchFlush, BenchChrome, BenchText: LongInt;
  BenchCpu: LongInt;      { ms for the CPU baseline loop (VM speed check) }
  CpuSink: LongInt;       { keeps the baseline loop from being optimised out }
  { ---- /P live keyboard telemetry: is the BIOS even seeing Alt? ---- }
  ParamBench: Boolean;    { /B = run the startup benchmark (slow) }
  KeyCount: LongInt;      { keystrokes consumed by NextKey }
  TelTick: LongInt;       { last BIOS tick the /P telemetry line was redrawn on }
  LastKeyCh: Byte;        { last INT 16h record, for the telemetry line }
  LastKeyScan: Byte;

  { ---- horizontal scrollbar: longest line, cached incrementally ---- }
  DocRev:      LongInt;   { bumped by every mutation of Lines[] }
  MaxLenRev:   LongInt;   { revision MaxLenCache was computed at }
  MaxLenCache: Integer;   { -1 = unknown, must rescan }
  { Which line the last DocRev bump edited, and how long it was before. Lets
    MaxLineLen keep the cached maximum without rescanning the document on every
    keystroke (-1 = structural change / unknown => rescan). }
  EditIdx:     Integer;
  EditOldLen:  Integer;

  { ---- misc ---- }
  StatusMsg: string;
  KeyCh:   Char;
  KeyScan: Byte;
  KeyFlags: Byte;   { BIOS shift/Ctrl/Alt flag byte (0040:0017) at keystroke time:
                        bit0 right shift, bit1 left shift, bit2 Ctrl, bit3 Alt }
  ExportErrKind: Byte;    { which EXP_* below describes the last failure }
  ExportErrCode: Integer; { raw IOResult code, when the failure was an I/O error }
  FileErrKind: Byte;    { why the last Open/Save failed - one of the FIO_* below }
  FileErrCode: Integer; { raw IOResult code, when the failure was an I/O error }

const
  FileItems: array[0..5] of string =
    ('New', 'Open...', 'Save', 'Save As...', 'Export HTML...', 'Exit');
  FileDescs: array[0..5] of string =
    ('Removes currently loaded file from memory',
     'Opens an existing file',
     'Saves the current file',
     'Saves the current file under a new name',
     'Exports the document as an HTML file',
     'Exits the program');
  FileHots: array[0..5] of Char = ('N','O','S','A','E','X');
  HelpItems: array[0..1] of string = ('Help', 'About...');
  HelpDescs: array[0..1] of string = ('Shows the help screen', 'About this program');
  HelpHots:  array[0..1] of Char = ('H','A');

{ ============================ video ============================ }

function GetVideoMode: Byte;
var reg: Registers;
begin
  { INT 10h AH=0Fh (Return Video Mode) is supported by every PC video BIOS
    including MDA/Hercules and returns the real INT 10h mode number.
    (The old INT 1Ah AX=1A00 probe was wrong on CGA-era BIOSes: it returns
    a display CODE there, not a mode - and where INT 1Ah is an IRET stub,
    AL stayed 0 -> OrigMode 0 -> exit dropped the machine into 40-column
    mode 0, the "huge DOS prompt on exit" bug.) }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $0F;
  Intr($10, reg);
  Result := reg.AL;
end;

function MonoAdapter: Boolean;
var reg: Registers;
begin
  { BIOS equipment word (INT 11h) AH bits 5+4 = initial video mode:
    $30 = 80x25 MONO primary (MDA/Hercules), $20 = 80x25 color, $10 = 40x25
    color. These bits live in AH (equipment word bits 13-12) - NOT in AL.
    (Testing AL instead reads the parallel-printer count bits, which made
    build 8 see a "mono"/"EGA" adapter on the real 86Box CGA VM, whose
    BIOS returns AX=$006D.) Many BIOSes leave these bits zero, so this is
    only a tie-breaker, never the primary signal. }
  FillChar(reg, SizeOf(reg), 0);
  Intr($11, reg);
  Result := (reg.AH and $30) = $30;
end;

function EgaVgaRom: Boolean;
const Sig: array[0..17] of Char = 'IBM RUNTIME CONFIG';
var p: PChar; q: PChar; i: Integer;
begin
  { IdSoftware classic: EGA and VGA BIOS ROMs carry the signature
    'IBM RUNTIME CONFIG' at F000:AA55. CGA and MDA/Hercules ROMs do not. }
  p := Ptr($F000, $AA55);
  Result := True;
  q := p;
  for i := 0 to 17 do
  begin
    if q^ <> Sig[i] then begin Result := False; Break; end;
    Inc(q);
  end;
end;

procedure WaitTick;
var t0, t: Byte; i: Integer;
begin
  { Wait for the timer-0 counter low byte (port $40) to change once = one
    8254 tick / 214 us, bounded so a stuck counter can never hang startup.

    THE BOUND IS 30000, NOT 60000, and that is not a rounding choice. `i` is an
    Integer, which on i8086 is 16-bit SIGNED (max 32,767), so the previous
    `i > 60000` was ALWAYS FALSE - the compiler said so ("Comparison might be
    always false due to range of constant and expression") and the promise in
    the sentence above was simply untrue: a stuck timer-0 counter spun here
    forever. This is the same 16-bit-signed-comparison family as the punctsym.inc
    bug, found the same way - by reading the i8086 build log. 30,000 iterations
    of a port read is already vastly longer than the one 214 us tick this waits
    for, so the bound is generous and now actually reachable. If it ever has to
    exceed 32,767, widen `i` to LongInt instead of just raising the constant. }
  t0 := Port[$40];
  i := 0;
  repeat
    t := Port[$40];
    Inc(i);
  until (t <> t0) or (i > 30000);
end;

{ Sample a 6845 status port continuously for ~40 ms (about 2.5 complete
  60 Hz refresh cycles) and report whether ANY bit changed. The bits that
  move are the per-scanline display-enable bit (~64 us period) and the
  vertical-retrace bit, which is only set for ~45 us of each 16.6 ms frame:
  a two-sample test spaced one timer tick (214 us) apart therefore misses
  them ~99% of the time and reported "no CGA, no MDA" on the real 86Box CGA
  VM. A card-less slot / un-decoded address reads constant, so absence still
  tests false. Cost when a card is absent: ~40 ms (once at startup). }
{ NOTE: the parameter must NOT be named "port" - FPC is case-insensitive and
  a local named Port/port shadows the Port[] intrinsic ("Illegal qualifier"). }
function CrtcToggles(crtcAddr: Word): Boolean;
var s: Byte; i: Integer;
begin
  s := Port[crtcAddr];
  i := 0;
  repeat
    if Port[crtcAddr] <> s then begin CrtcToggles := True; Exit; end;
    Inc(i);
    if (i and $3F) = 0 then WaitTick;   { pace: ~214 us per 64 samples }
  until i > 12288;                      { ~192 ticks ~ 41 ms }
  CrtcToggles := False;
end;

function CgaPortPresent: Boolean;
begin
  { CGA/EGA/VGA CRTC status port $3DA (also readable as $3DC). }
  Result := CrtcToggles($3DA);
end;

function MdaPortPresent: Boolean;
begin
  { MDA/Hercules CRTC status port $3BA. }
  Result := CrtcToggles($3BA);
end;

{ Write one row's cells that differ between Shadow and video memory. Kept as
  a separate procedure so FlushVideo can call it per dirty row.
  8088: ONE Word store per changed cell (see the VColorW/VMonoW note). }
procedure FlushRows(lo, hi: Integer);
var k: Integer;
begin
  if IsMono then
  begin
    for k := lo to hi do
      if ShadowW[k] <> RealBufW[k] then
      begin
        RealBufW[k] := ShadowW[k];
        VMonoW[k]   := RealBufW[k];
      end;
  end
  else
  begin
    for k := lo to hi do
      if ShadowW[k] <> RealBufW[k] then
      begin
        RealBufW[k] := ShadowW[k];
        VColorW[k]  := RealBufW[k];
      end;
  end;
end;

procedure FlushVideo;
var k, r: Integer;
begin
  { Differential update: write only cells that changed since the last flush
    (RealBuf mirrors what is actually in video memory). Writing all 4000
    video bytes on every keystroke is what made typing crawl on 8088/8086 -
    MMIO writes serialize against the CRT refresh. }
  if FullRedraw then
  begin
    { NOTE: plain element loops, NOT Move() - in the LARGE model a Move
      to the absolute $B000/$B800 arrays did not land in video memory
      (stale screen content survived the initial repaint on CGA), while
      direct element writes to the same arrays are proven to work. }
    if IsMono then
      for k := 0 to CELLS-1 do
        VMonoW[k] := ShadowW[k]
    else
      for k := 0 to CELLS-1 do
        VColorW[k] := ShadowW[k];
    Move(Shadow, RealBuf, SizeOf(RealBuf));  { DGROUP->DGROUP: fine }
    FullRedraw := False;
    for r := 1 to ROWS do RowDirty[r] := False;   { everything matches video }
    DirtyAny := False;
    Exit;
  end;
  { Per-row diff: a keystroke marks one text row + the status line, so this
    touches ~160 cells instead of the 2000 the full-screen diff walked. }
  if not DirtyAny then Exit;      { nothing changed at all: zero work }
  for r := 1 to ROWS do
    if RowDirty[r] then
    begin
      FlushRows((r-1)*COLS, (r-1)*COLS + COLS - 1);
      RowDirty[r] := False;
    end;
  DirtyAny := False;
end;

procedure ClearShadow(attr: Byte);
var i: Integer;
begin
  for i := 0 to CELLS-1 do
  begin
    Shadow[i].Ch   := 32;
    Shadow[i].Attr := attr;
  end;
  for i := 1 to ROWS do RowDirty[i] := True;
  DirtyAny := True;
end;

procedure SetVideoMode(m: Byte);
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $0000; reg.AL := m;
  Intr($10, reg);
  FullRedraw := True;  { mode change wipes video memory: force a full repaint }
  ChromeStaticOk := False;  { ...and every chrome layer must be redrawn }
end;

function EgaPlusAdapter: Boolean;
var reg: Registers;
begin
  { BIOS equipment word (INT 11h) AH bit 3 (equipment word bit 11): set only
    when an EGA/MCGA/VGA adapter is attached. CGA-class (and PCjr/Tandy) and
    MDA/Hercules test false. The bit is in AH, NOT AL - AL bit 3 is a
    parallel-printer count bit (that false positive is what made build 8 ask
    a CGA card for mode 7). (An INT 1Ah AX=1A00 probe was tried first - real
    CGA BIOSes implement it as "unsupported", but DOSBox-X implements INT 1A
    on EVERY machine type, so it falsely reports EGA+ under machine=cga.) }
  FillChar(reg, SizeOf(reg), 0);
  Intr($11, reg);
  Result := (reg.AH and $08) <> 0;
end;

{ The complete adapter text palette: which video buffer the painter writes, and
  the three attribute bytes the whole UI uses.  Defined ONCE here.  InitVideo
  used to repeat both triples across four branches, which is how two mono paths
  could silently drift apart while looking identical in review.

  WHAT THE MONO VALUES ARE ACTUALLY WORTH ON REAL MDA/HERCULES - verified
  2026-12-02 against IBM's own attribute table and two independent hardware
  write-ups.  The note here used to call $04 "dim"; dim is not something an MDA
  can do at all.

  IBM decodes only FOUR foreground/background patterns on mono, and the blink
  and intensity bits merely give each of them four values:
      bg 000 + fg 000 -> Non-Display      ($00 $08 $80 $88)
      bg 000 + fg 001 -> Underline        ($01 $09 $81 $89)
      bg 000 + fg 111 -> White on black   ($07 $0F $87 $8F)
      bg 111 + fg 000 -> Reverse video    ($70 $78 $F0 $F8)
  AT_TEXT = $07 and AT_INV = $70 are BOTH in that table, so the two colours the
  mono UI actually lives on are on documented ground.

  AT_DIM = $04 (fg = 100) is NOT in the table.  IBM's manual claims unlisted
  codes produce "white characters on a white background" (invisible); real
  hardware reports say they render as ordinary white on black.  Either way the
  conclusion is the same and it is not a crash risk: **mono has no dim**.  The
  only foreground variations an MDA offers are normal, brighter (intensity bit
  3), underline and reverse - a below-normal foreground intensity is reachable
  only inside reverse video.  So a mono AT_DIM is necessarily a SUBSTITUTE, not
  a colour, and picking it is a decision for real MDA/Hercules glass, not for an
  emulator (emulators are documented to decode MDA attributes inconsistently).
  Both candidates are IBM-documented: $07 degrades "dim" to ordinary text, $01
  underlines it (distinct, but visually loud).
  NOT CHANGED in Batch 8 - the standing rule is that behaviour on current
  adapters must not change until the Batch 9 hardware pass.  When it happens it
  is a one-constant edit, HERE, and both mono branches share it from now on.

  COLOUR PATH: $07 white on black, $70 black on white, $08 dark gray on black
  (fg = intensity bit only = gray).  All three are ordinary 16-colour CGA/EGA/
  VGA attributes; $70 and the nibble order are verified on the real CGA VM.

  THE REAL CONSTRAINT ON ANY FUTURE EGA/VGA PATH is not the attributes, it is
  that the frame buffers are COMPILE-TIME absolutes - VColor at $B800 and VMono
  at $B000 (see their declarations).  MDA and CGA always answer at those
  addresses, but an EGA buffer is CONFIGURABLE: A0000 (64K or 128K), B0000 (32K)
  or B8000 (32K).  An EGA strap-relocated off the default would have us painting
  into memory the card is not displaying.  So before any EGA/VGA mode work,
  either resolve the buffer address at run time (INT 10h AX=1A00h returns a
  display COMBINATION CODE - 01h MDA, 02h CGA, 04h EGA/color, 05h EGA/mono, 07h
  VGA/mono-analog, 08h VGA/color-analog, FFh unknown - plus the EGA sequencer
  and misc registers for the actual mapping), or declare "default mapping only"
  as a supported-configuration limit.  Two more traps for that pass: AH=0Fh
  reports AL=03h/07h on EGA+ even in extended-row modes, so a row count cannot
  be inferred from the mode number; and AH=00h does NOT clear the screen on EGA+
  when AL bit 7 is set ($83 = mode 3, no clear). }
procedure SetTextPalette(mono: Boolean);
begin
  IsMono := mono;
  if mono then
  begin
    AT_TEXT := $07;  { IBM-documented: white character, black background }
    AT_INV  := $70;  { IBM-documented: reverse video, blink bit CLEAR }
    AT_DIM  := $04;  { NOT documented - see above; mono has no dim }
  end
  else
  begin
    AT_TEXT := $07;  { white on black }
    AT_INV  := $70;  { black on white }
    AT_DIM  := $08;  { dark gray on black (foreground = intensity bit only) }
  end;
end;

procedure InitVideo;
var useColor: Boolean;
begin
  { Adapter-aware setup: mode 7 monochrome text at $B000 on MDA/Hercules
    and EGA+ (the guaranteed mono EDIT look); color text mode 3 at $B800
    on CGA-class (which has no mode 7 and no $B000 - forcing mode 7 there
    was the CGA black screen). Original mode is restored on exit.
    /M forces mono mode 7, /C forces color mode 3 (escape hatch for
    adapters the INT 11h bits misclassify, e.g. CGA+mono combo cards). }
  OrigMode := GetVideoMode;
  { Adapter class decision, in order of trust:
    1. INT 11h AH bit 3 (EGA/MCGA/VGA present) - and an EGA strap-configured
       for a mono panel genuinely wants mode 7.
    2. NOT EGA + EGA/VGA ROM signature present -> treat as EGA-class mono.
    3. CGA CRTC port $3DA live -> color mode 3.  (The case that fixes the
       real-CGA black screen: XT-class BIOSes misreport the equipment word
       (the 86Box genxt/CGA VM returns AX=$006D), so only a live CRTC tells
       the truth. The old INT 11h-only logic forced mode 7 + $B000 into a
       board that has neither = pure black.)
    4. MDA CRTC port $3BA live -> mono mode 7.
    5. Nothing answered: trust the INT 11h AH video bits, else color. }
  if EgaPlusAdapter then
    useColor := False
  else if EgaVgaRom then
    useColor := False
  else if CgaPortPresent then
    useColor := True
  else if MdaPortPresent then
    useColor := False
  else
    useColor := not MonoAdapter;
  if ParamForceColor then useColor := True
  else if ParamForceMono then useColor := False;
  if useColor then
  begin
    { CGA-class color text mode. Attribute byte = (blink<<7)|(bg<<4)|fg, so
      $07 = white on black (text) and $70 = black on white (reverse chrome) -
      the same visual mapping the mono path uses. (Builds 5-8 had these two
      SWAPPED, which on real CGA rendered body text black-on-white and the
      menu bar white-on-black - verified on the 86Box CGA VM. The test DOSBox
      swaps the nibbles, which is what hid it: rules.md "nibble-swap" quirk.) }
    SetVideoMode(3);
    if GetVideoMode = 3 then
    begin
      SetTextPalette(False);
    end
    else
    begin
      { BIOS refused mode 3 (a mono adapter misdetected as color): fall
        back to monochrome instead of painting into nonexistent memory. }
      SetVideoMode(7);
      SetTextPalette(True);
    end;
  end
  else
  begin
    SetVideoMode(7);
    if GetVideoMode = 3 then
    begin
      { BIOS refused mode 7 (CGA despite what the probes said): paint color. }
      SetTextPalette(False);
    end
    else
    begin
      SetTextPalette(True);
    end;
  end;
  ClearShadow($00);
  FlushVideo;
end;

procedure PutCell(c, r: Integer; ch: Byte; attr: Byte);
var i: Integer;
begin
  if (c < 1) or (c > COLS) or (r < 1) or (r > ROWS) then Exit;
  i := (r-1)*COLS + (c-1);
  Shadow[i].Ch   := ch;
  Shadow[i].Attr := attr;
  RowDirty[r] := True; DirtyAny := True;
end;

{ 8088 note: PutCell per character costs a 16-bit multiply per cell
  ((r-1)*COLS). PutStr/FillRect compute the row base ONCE per row and write
  Shadow directly - a typing redraw drops from ~2000 multiplies to ~25. }
procedure PutStr(c, r: Integer; const s: string; attr: Byte);
var i, base: Integer;
begin
  if (r < 1) or (r > ROWS) then Exit;
  RowDirty[r] := True; DirtyAny := True;
  base := (r-1)*COLS;
  for i := 1 to Length(s) do
    if (c+i-1 >= 1) and (c+i-1 <= COLS) then
    begin
      Shadow[base + c+i-2].Ch   := Ord(s[i]);
      Shadow[base + c+i-2].Attr := attr;
    end;
end;

procedure FillRect(c1, r1, c2, r2: Integer; ch: Byte; attr: Byte);
var c, r, base: Integer;
begin
  if c1 < 1 then c1 := 1;
  if r1 < 1 then r1 := 1;
  if c2 > COLS then c2 := COLS;
  if r2 > ROWS then r2 := ROWS;
  if (c2 < c1) or (r2 < r1) then Exit;
  for r := r1 to r2 do RowDirty[r] := True;
  DirtyAny := True;
  for r := r1 to r2 do
  begin
    base := (r-1)*COLS;
    for c := c1 to c2 do
    begin
      Shadow[base + c - 1].Ch   := ch;
      Shadow[base + c - 1].Attr := attr;
    end;
  end;
end;

procedure DrawBox(c1, r1, c2, r2: Integer; attr: Byte);
var c, r: Integer;
begin
  PutCell(c1, r1, G_NW, attr); PutCell(c2, r1, G_NE, attr);
  PutCell(c1, r2, G_SW, attr); PutCell(c2, r2, G_SE, attr);
  for c := c1+1 to c2-1 do
  begin
    PutCell(c, r1, G_H, attr);
    PutCell(c, r2, G_H, attr);
  end;
  for r := r1+1 to r2-1 do
  begin
    PutCell(c1, r, G_V, attr);
    PutCell(c2, r, G_V, attr);
  end;
end;

procedure SetCursor(c, r: Integer);
var reg: Registers;
begin
  if c < 1 then c := 1;
  if c > COLS then c := COLS;
  if r < 1 then r := 1;
  if r > ROWS then r := ROWS;
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $02; reg.DH := r-1; reg.DL := c-1; reg.BH := 0;
  Intr($10, reg);
end;

procedure ShowCursor;
var reg: Registers;
begin
  { INT 10h AH=01 CH=$06 CL=$07: block cursor on 8-line (MDA/CGA) AND
    16-line (EGA/VGA) fonts. The old CL=14 is out of range for CGA/MDA
    character cells. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $01; reg.CH := $06; reg.CL := $07;
  Intr($10, reg);
end;

procedure HideCursor;
var reg: Registers;
begin
  { INT 10h AH=01 CH=$30 CL=$00 hides the cursor universally: the 6845 stores
    only 5 bits of CH, so CGA/MDA see start=16 > end=0 (invalid shape =
    cursor off); VGA/BIOS honors start>end too. The old AH=$20 is
    AT-class+ only - on CGA, AX=$2000
    means "disable cursor emulation" and AH=01 never re-enables it. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $01; reg.CH := $30; reg.CL := $00;
  Intr($10, reg);
end;

{ ============================ drive probe ============================ }

{ BIOS disk reset + drive parameters (INT 13h) NEVER raise the DOS critical
  error (INT 24h) and never hang - unlike DOS disk calls on a missing or
  empty drive, which prompt "Abort, Retry, Fail?" and kill the app on
  Abort. The browser calls this before FindFirst on a floppy drive so ~B~
  on a one-drive machine (or an empty real B:) shows an empty list instead
  of a crash. (An INT 24h "Fail" handler was tried first and removed: it
  could not be exercised in the test environment - DOSBox-X never raised
  INT 24 there - and RBIL warns FAIL gets converted to ABORT when not
  allowed, which silently kills the app. Revisit against real hardware.) }
function DrivePresent(d: Byte): Boolean;
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $0000; reg.DL := d;   { reset drive }
  Intr($13, reg);
  if (reg.Flags and fCARRY) <> 0 then
  begin
    Result := False;
    Exit;
  end;
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $0800; reg.DL := d;   { drive parameters }
  Intr($13, reg);
  Result := (reg.Flags and fCARRY) = 0;
end;

{ ============================ BIOS data area ============================
  EVERY read of the BIOS data area goes through an explicit far pointer built
  by Ptr(), never through the Mem[]/MemW[]/MemL[] intrinsics.

  Why: on the real 86Box 8088/CGA VM the /P telemetry read `q=1` ("a key is
  queued") continuously while the app sat idle in NextKey - which cannot happen
  if 0040:1C/0040:1E are being read correctly (an empty ring has equal
  head/tail) - and `alt=00/00` even when a bare Alt was pressed, while the
  SMALL-model diagnostic program watching the same bytes saw $00 -> $08. Both
  symptoms are exactly "the intrinsic is not reading the address we asked for".
  Ptr(seg,ofs)^ is the documented, unambiguous form and is proven correct in
  this codebase (the video shadow uses the same addressing). MEMPROBE.COM
  (memprobe.pas) is the control test: 0040:0049 must read $03 on this machine.

  Head/tail semantics do not matter for the empty test - equal = empty either
  way - but for the record the BIOS convention is 0040:1A = tail (INT 16h
  AH=00 reads there), 0040:1C = head (INT 9 writes there), and 0040:1E is the
  video rows/columns word, NOT part of the ring. }

{ A key is sitting in the BIOS typeahead ring.
  ⚠ THE PAIR IS 0040:1A (tail = next slot INT 16h AH=00 reads) and 0040:1C
  (head = next slot INT 9 writes). Equal = empty.
  Build 9-13 compared 001E against 001C and that is NOT the tail: on the real
  86Box genxt/XT BIOS 0040:1E holds $3062 and never changes, so KeyQueued was
  PERMANENTLY TRUE. Consequences, all measured on the VM: NextKey skipped its
  whole wait loop (so the bare-Alt polling inside it never ran) and blocked
  inside INT 16h AH=00 instead - and a bare Alt press never wakes INT 16h, so
  Alt looked dead. The /P overlay showed the same thing as `q=1` while idle.
  MEMPROBE.COM proved it: 0040:1C moved $0034 -> $0038 as two keys arrived
  while 0040:1E sat unchanged at $3062, and 0040:0049 (video mode) read $03
  through both Mem[] and Ptr(), which also cleared the intrinsics of suspicion.
  Two far word reads - far cheaper than an INT 16h AH=01h poll. }
function KeyQueued: Boolean;
begin
  KeyQueued := PWord(Ptr($0040, $001A))^ <> PWord(Ptr($0040, $001C))^;
end;

{ Ring tail/head as displayed by the /P telemetry (raw offsets inside segment
  40; the buffer itself is normally $001E..$003D). }
function KbTail: Word;
begin
  KbTail := PWord(Ptr($0040, $001A))^;
end;

function KbHead: Word;
begin
  KbHead := PWord(Ptr($0040, $001C))^;
end;

{ 0040:1E - kept ONLY so the telemetry can show that it is not the tail. }
function Bda1E: Word;
begin
  Bda1E := PWord(Ptr($0040, $001E))^;
end;

{ ---- /P A-B controls: the SAME address read both ways -------------------
  If Mem[] and Ptr()^ ever disagree, the intrinsic is not addressing the byte
  we asked for. 0040:0049 is the control that settles it without any input:
  it holds the current video mode and MUST read $03 on a CGA machine in mode 3
  ($07 on mono). The telemetry prints it as m49=ptr[mem]. }
function Bda17Mem: Byte; begin Bda17Mem := Mem[$0040:$0017]; end;
function Bda17Ptr: Byte; begin Bda17Ptr := PByte(Ptr($0040, $0017))^; end;
function Bda18Mem: Byte; begin Bda18Mem := Mem[$0040:$0018]; end;
function Bda18Ptr: Byte; begin Bda18Ptr := PByte(Ptr($0040, $0018))^; end;
function Bda49Mem: Byte; begin Bda49Mem := Mem[$0040:$0049]; end;
function Bda49Ptr: Byte; begin Bda49Ptr := PByte(Ptr($0040, $0049))^; end;

{ Left or right Alt currently held down, per the BIOS keyboard flag bytes
  (0040:17 bit 3 = left Alt, 0040:18 bit 3 = right Alt / extended). Every
  poll that sees the bit set bumps AltSeen, so "can this build read the Alt
  flag at all?" is answerable with an Alt+letter keystroke (which the agent
  harness CAN deliver reliably) instead of needing a bare-Alt press. }
function AltHeldNow: Boolean;
var now: Boolean;
begin
  now := ((PByte(Ptr($0040, $0017))^ and $08) <> 0) or
         ((PByte(Ptr($0040, $0018))^ and $08) <> 0);
  if now then
  begin
    if not AltWasHeld then Inc(AltSeen);   { count presses, not polls }
    AltWasHeld := True;
  end
  else
    AltWasHeld := False;
  Result := now;
end;

procedure DrawStatusBar; forward;   { /P telemetry repaint from inside NextKey }
function BiosTicks: LongInt; forward; { defined with the perf helpers below }

procedure NextKey;
var reg: Registers;

  { Arming the menu bar is delivered as a synthetic key record, so the whole
    menu layer stays a plain key dispatcher (nested: declarations must precede
    `begin` in FPC). }
  procedure ArmMenuBar;
  begin
    AltLastDown := True;
    KeyCh    := #0;
    KeyScan  := KEY_ALTARM;
    KeyFlags := 0;
  end;

begin
  { Wait for a key. While waiting, watch the BIOS Alt flag for a DOWN EDGE
    and synthesise KEY_ALTARM - the code the menu layer treats as "toggle the
    menu bar" (EDIT behaviour: Alt arms the bar, Alt again disarms it).

    Edge-triggered on the press (not the release) because the release is not
    always observable: the 86Box agent harness delivers an Alt press whose
    break never arrives, and a level-triggered "wait until Alt is up" test
    would then never fire. Alt+letter still works: the bar arms on the Alt
    press and the Alt+letter code that follows opens/executes the menu item.

    Why polling instead of an INT 9 hook: hooking INT 9 to watch raw scan
    codes hung the app on the real 86Box 8088/CGA VM on the FIRST keypress
    (the chain to the old vector used `call WORD PTR ES:[BX]`, which is a
    NEAR call - it jumped into our own code segment at the BIOS handler's
    offset). The BIOS flag bytes are maintained by every BIOS class (verified
    on the 86Box XT BIOS: 0040:17 goes $00 -> $08 while Alt is held), so
    polling needs no hook at all and cannot wedge the keyboard. }

  { Sample the Alt flag on ENTRY as well as while idle: a press that happens
    while we are still repainting the previous key would otherwise be missed
    entirely (the ring is non-empty, so the wait loop below never runs). }
  if AltHeldNow then
  begin
    if not AltLastDown then
    begin
      ArmMenuBar;
      Exit;
    end;
  end
  else
    AltLastDown := False;
  while not KeyQueued do
  begin
    if AltHeldNow then
    begin
      if not AltLastDown then
      begin
        ArmMenuBar;
        Exit;
      end;
    end
    else
      AltLastDown := False;
    { /P: keep the telemetry line alive while idle. Nothing else repaints while
      we wait for a key, and the whole point of the telemetry is to watch the
      Alt flag change between keys. One status-line row per BIOS tick (~110 ms)
      is invisible overhead on a real machine and only happens in /P mode. }
    if PerfOn and (BiosTicks <> TelTick) then
    begin
      TelTick := BiosTicks;
      DrawStatusBar;
      FlushVideo;
    end;
  end;
  { Zero the record: FPC's Intr loads ALL registers from it, and INT 16h
    preserves CX, so an uninitialized CH would be garbage, not the flag byte. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $0000;
  Intr($16, reg);
  KeyCh    := Chr(reg.AL);
  KeyScan  := reg.AH;
  { The shift/Ctrl/Alt state must be read from the BIOS flag byte, NEVER from a
    register: INT 16h AH=00h returns only AH=scan / AL=ASCII and preserves CX,
    so the previous `KeyFlags := reg.CH` was ALWAYS 0 - which silently killed
    every AT-class Alt+letter path and made Shift+Tab unreachable. 0040:0017 is
    the same byte AltHeldNow polls above, and is maintained by every BIOS class
    (verified on the 86Box XT BIOS). Sampled immediately after the blocking
    read, while the modifier is still physically down. }
  KeyFlags := PByte(Ptr($0040, $0017))^;
  Inc(KeyCount);
  LastKeyCh := Ord(KeyCh);
  LastKeyScan := KeyScan;
  { Keep the edge state honest while keys are flowing: Alt+letter arrives with
    Alt still held, and that press must not be reported as a fresh bare-Alt. }
  AltLastDown := AltHeldNow;
end;

function IsExtKey: Boolean;
begin
  Result := (KeyCh = #0) or (KeyCh = #$E0);
end;

function AltHeld: Boolean;
begin
  { BIOS keyboard flag byte (0040:0017, sampled with the keystroke): bit 3 = Alt.
    Bit 6 is CapsLock - must NOT be included. Right Alt lives in the second
    flag byte (0040:0018) which this deliberately does not consult; left Alt is
    what EDIT checks, and AltHeldNow is what watches both for menu arming. }
  Result := (KeyFlags and $08) <> 0;
end;

{ ============================ UTF-8 <-> CP437 ============================
  The document buffer and files on disk are UTF-8 (rules.md); the screen is
  CP437. Display converts per visible character (ASCII fast path), the
  keyboard converts CP437 extended keys to UTF-8 before insertion, and save
  / HTML export write the buffer unchanged. CurCol/HScroll stay BYTE offsets
  into the line; movement functions keep them on character boundaries. }
const
  { Unicode value of CP437 bytes $80..$FF (IBM set). }
  CpuTbl: array[0..127] of Word = (
    $00C7,$00FC,$00E9,$00E2,$00E4,$00E0,$00E5,$00E7,
    $00EA,$00EB,$00E8,$00EF,$00EE,$00EC,$00C4,$00C5,
    $00C9,$00E6,$00C6,$00F4,$00F6,$00F2,$00FB,$00F9,
    $00FF,$00D6,$00DC,$00A2,$00A3,$00A5,$20A7,$0192,
    $00E1,$00ED,$00F3,$00FA,$00F1,$00D1,$00AA,$00BA,
    $00BF,$2310,$00AC,$00BD,$00BC,$00A1,$00AB,$00BB,
    $2591,$2592,$2593,$2502,$2524,$2561,$2562,$2556,
    $2555,$2563,$2551,$2557,$255D,$255C,$255B,$2510,
    $2514,$2534,$252C,$251C,$2500,$253C,$255E,$255F,
    $255A,$2554,$2569,$2566,$2560,$2550,$256C,$2567,
    $2568,$2564,$2565,$2559,$2558,$2552,$2553,$256B,
    $256A,$2518,$250C,$2588,$2584,$258C,$2590,$2580,
    $03B1,$00DF,$0393,$03C0,$03A3,$03C3,$00B5,$03C4,
    $03A6,$0398,$03A9,$03B4,$221E,$03C6,$03B5,$2229,
    $2261,$00B1,$2265,$2264,$2320,$2321,$00F7,$2248,
    $00B0,$2219,$00B7,$221A,$207F,$00B2,$25A0,$00A0);
  { Common Unicode punctuation with no CP437 glyph -> best display-only
    approximation (the buffer keeps the original UTF-8; saving is lossless).
    All dash variants map to plain '-': mapping the em dash to the CP437
    box-drawing horizontal $C4 rendered a stray-looking bar segment in the
    middle of running text (user report 2026-11-28). }
  AliasCp:  array[0..15] of Word = (
    $00AD,$2010,$2011,$2012,$2013,$2014,$2018,$2019,
    $201A,$201B,$201C,$201D,$201E,$201F,$2026,$2032);
  AliasOem: array[0..15] of Byte = (
    $2D,$2D,$2D,$2D,$2D,$2D,$27,$27,$27,$27,$22,$22,$22,$22,$2E,$27);

function IsCont(b: Byte): Boolean;
begin
  Result := (b >= $80) and (b <= $BF);  { UTF-8 continuation byte }
end;

function Utf8CharLen(b: Byte): Integer;
begin
  if b < $80 then Result := 1
  else if (b and $E0) = $C0 then Result := 2
  else if (b and $F0) = $E0 then Result := 3
  else if (b and $F8) = $F0 then Result := 4
  else Result := 1;  { stray continuation/invalid byte: treat as one byte }
end;

{ Decode the UTF-8 sequence starting at 1-based position i of s. }
function Utf8CpAt(const s: string; i: Integer): Word;
var n, k: Integer; b: Byte;
begin
  b := Ord(s[i]);
  if b < $80 then begin Result := b; Exit; end;
  n := Utf8CharLen(b);
  if n = 1 then begin Result := Ord('?'); Exit; end;
  case n of
    2: Result := Word(b and $1F);
    3: Result := Word(b and $0F);
  else Result := Word(b and $07);
  end;
  for k := 1 to n-1 do
    if (i+k <= Length(s)) and IsCont(Ord(s[i+k])) then
      Result := (Result shl 6) or (Ord(s[i+k]) and $3F);
end;

{ Unicode codepoint -> CP437 display byte ($00 never returned; unknown
  codepoints display as '?'). }
function OemFromCp(cp: Word): Byte;
var i: Integer;
begin
  if cp < $80 then begin Result := Byte(cp); Exit; end;
  for i := 0 to High(AliasCp) do
    if AliasCp[i] = cp then begin Result := AliasOem[i]; Exit; end;
  for i := 0 to 127 do
    if CpuTbl[i] = cp then begin Result := Byte($80 + i); Exit; end;
  Result := Ord('?');
end;

{ CP437 byte from the keyboard -> UTF-8 text to insert into the buffer. }
function OemToUtf8(b: Byte): string;
var cp: Word;
begin
  if b < $80 then begin Result := Chr(b); Exit; end;
  cp := CpuTbl[b - $80];
  if cp < $80 then Result := Chr(cp)
  else if cp < $800 then
    Result := Chr($C0 or (cp shr 6)) + Chr($80 or (cp and $3F))
  else
    Result := Chr($E0 or (cp shr 12)) + Chr($80 or ((cp shr 6) and $3F)) +
              Chr($80 or (cp and $3F));
end;

{ Count characters (not bytes) in s[1..upto]; safe at any byte offset. }
function CharCount(const s: string; upto: Integer): Integer;
var b: Integer;
begin
  Result := 0; b := 1;
  while (b <= upto) and (b <= Length(s)) do
  begin
    Inc(Result);
    Inc(b, Utf8CharLen(Ord(s[b])));
  end;
end;

{ ============================ Ctrl-Break guard (INT 1Bh) ====================
  (Bare Alt used to be detected here with an INT 9 hook; it is now detected by
  polling the BIOS keyboard flag bytes in NextKey - see the comment there.)

  Default BIOS Ctrl-Break kills the app WITHOUT running our teardown: video
  mode never restored -> the "huge prompt"/garbage-screen exit. Our hook
  restores the screen, then chains to the BIOS handler so the default
  terminate still happens. Ctrl-C (INT 23h) is intentionally left as the
  escape hatch for a wedged app (it kills without restore - better than being
  stuck). }
procedure CtrlBreakHook; interrupt;
var reg: Registers;
begin
  SetVideoMode(OrigMode);
  { Chain by putting the original vector back and re-issuing INT 1Bh: Intr()
    emits a real INT instruction, so no hand-rolled far call through a saved
    vector is needed (that pattern is what wedged the INT 9 hook). }
  if OldInt1B <> nil then SetIntVec($1B, OldInt1B);
  BreakGuardOn := False;
  FillChar(reg, SizeOf(reg), 0);
  Intr($1B, reg);
end;

procedure InstallBreakGuard;
begin
  BreakGuardOn := False;
  OldInt1B := nil;
  GetIntVec($1B, OldInt1B);
  SetIntVec($1B, @CtrlBreakHook);
  BreakGuardOn := True;
end;

procedure RemoveBreakGuard;
begin
  if BreakGuardOn and (OldInt1B <> nil) then SetIntVec($1B, OldInt1B);
  BreakGuardOn := False;
end;

function IntToStr(n: Integer): string;
var s: string; neg: Boolean;
begin
  neg := n < 0; if neg then n := -n;
  if n = 0 then s := '0'
  else begin s := ''; while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end; end;
  if neg then s := '-' + s;
  Result := s;
end;

{ ============================ perf instrumentation (/P) ====================
  PIT counter 0 counts DOWN at 1.193182 MHz from 65536 and reloads every
  54.9 ms. Latch-and-read gives 0.84 us resolution, which is the right scale
  for per-frame render costs on an 8 MHz 8088. TicksBetween unwraps one
  reload, so a phase longer than 54.9 ms under-reports by that much - fine
  for what we measure (and the boot timer uses the free-running INT 1Ah
  counter instead, which does not wrap on that scale). All of this is inert
  unless /P is on the command line. }
function PitTicks: LongInt;
var lo, hi: Byte;
begin
  Port[$43] := $00;              { latch counter 0, binary }
  lo := Port[$40];
  hi := Port[$40];
  PitTicks := lo + (LongInt(hi) shl 8);
end;

function TicksBetween(t0, t1: LongInt): LongInt;
var d: LongInt;
begin
  d := t0 - t1;                  { the counter counts DOWN }
  if d < 0 then Inc(d, 65536);
  TicksBetween := d;
end;

{ BIOS timer tick counter (INT 1Ah, 1.193182 MHz, 32-bit CX:DX).
  ⚠ DOES NOT WORK ON THIS BIOS: the real 86Box genxt/XTIDE machine returns
  CX=DX=0 from INT 1Ah AH=00 (measured with the /P overlay: every INT 1Ah
  derived number read 0.0). Kept only because it is the portable way to get
  sub-millisecond time on machines that do implement it - do NOT use it as a
  measurement source here; use the BIOS tick word at 0040:6C (18.2065 Hz) for
  anything aggregate, and the bench below for per-frame costs. }
function ClockTicks: LongInt;
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $0000;
  Intr($1A, reg);
  ClockTicks := (LongInt(reg.CX) shl 16) or reg.DX;
end;

{ ticks -> tenths of a millisecond (PIT counter 0: 1193.182 ticks per ms) }
function PitToMs10(t: LongInt): LongInt;
begin
  if t < 0 then t := 0;
  PitToMs10 := (t * 1000 + 596) div 1193;
end;

{ ticks -> "ms.tenths" without ever overflowing a LongInt }
function MsStr(t: LongInt): string;
var ms, tenth: LongInt;
begin
  if t < 0 then t := 0;
  ms    := t div 1193;
  tenth := ((t mod 1193) * 10) div 1193;
  Result := IntToStr(ms);
  Result := Result + '.';
  Result := Result + Chr(48 + tenth);
end;

{ BIOS tick word (0040:6C), incremented by IRQ0 at 18.2065 Hz - 54.925 ms per
  tick. Too coarse to time one frame, but it is the one clock on this BIOS
  that is known to advance, so every number we quote is derived from it by
  timing MANY iterations and dividing. }
function BiosTicks: LongInt;
begin
  BiosTicks := PDWord(Ptr($0040, $006C))^;
end;

{ elapsed BIOS ticks -> tenths of a millisecond per iteration }
function TicksToMs10Per(dt, iters: LongInt): LongInt;
begin
  if (iters <= 0) or (dt < 0) then Exit(0);
  TicksToMs10Per := (dt * 549250) div (iters * 1000);
end;

function TenthStr(t10: LongInt): string;
begin
  Result := IntToStr(t10 div 10);
  Result := Result + '.';
  Result := Result + Chr(48 + (t10 mod 10));
end;

{ Longest line in the document, in bytes. Drives the horizontal scrollbar
  thumb.
  8088: the cache used to be invalidated by DocRev, which every keystroke
  bumps - so a plain character insertion paid a full O(document) scan of every
  line. Now the mutator reports which line it edited and how long that line was
  beforehand (EditIdx/EditOldLen), which is enough to update the maximum
  exactly:
    new length > cached max  -> the max IS the new length
    old length < cached max  -> this line was not the longest, max unchanged
    otherwise                -> cannot tell, rescan
  Structural changes (add/delete/split line) set EditIdx := -1 and rescan. }
function MaxLineLen: Integer;
var j, n: Integer;
begin
  if MaxLenRev <> DocRev then
  begin
    if (MaxLenCache >= 0) and (EditIdx >= 0) and (EditIdx < Length(Lines)) then
    begin
      n := Length(Lines[EditIdx]);
      if n > MaxLenCache then
        MaxLenCache := n
      else if EditOldLen < MaxLenCache then
        { unchanged - keep the cache }
      else
        MaxLenCache := -1;   { this line held the max and shrank }
    end
    else
      MaxLenCache := -1;
    if MaxLenCache < 0 then
    begin
      MaxLenCache := 0;
      for j := 0 to High(Lines) do
      begin
        n := Length(Lines[j]);
        if n > MaxLenCache then MaxLenCache := n;
      end;
    end;
    MaxLenRev := DocRev;
  end;
  MaxLineLen := MaxLenCache;
end;

{ ============================ document ============================ }

procedure AddLine(const s: string);
begin
  EditIdx := -1;
  Inc(DocRev);
  SetLength(Lines, Length(Lines)+1);
  SetLength(LineDirty, Length(LineDirty)+1);
  LineDirty[High(LineDirty)] := True;
  Lines[High(Lines)] := s;
end;

procedure DeleteLine(idx: Integer);
var i: Integer;
begin
  if (idx < 0) or (idx >= Length(Lines)) then Exit;
  EditIdx := -1;
  Inc(DocRev);
  for i := idx to High(Lines)-1 do
    Lines[i] := Lines[i+1];
  SetLength(Lines, Length(Lines)-1);
  if Length(Lines) = 0 then
  begin
    SetLength(Lines, 1);
    Lines[0] := '';
  end;
  { everything from idx down now displays a different line }
  SetLength(LineDirty, Length(Lines));
  for i := idx to High(LineDirty) do LineDirty[i] := True;
end;

procedure MarkAllDirty;
var i: Integer;
begin
  for i := 0 to High(LineDirty) do LineDirty[i] := True;
end;

procedure NewDoc;
begin
  EditIdx := -1;
  MaxLenCache := -1;
  Inc(DocRev);
  SetLength(Lines, 1);
  SetLength(LineDirty, 1);
  LineDirty[0] := True;
  Lines[0] := '';
  CurLine := 0; CurCol := 0;
  VScroll := 0; HScroll := 0;
  Modified := False;
  CurFile  := '';
  UseCRLF  := False;
end;

{ s may be a multi-byte UTF-8 sequence (from OemToUtf8); CurCol is a byte
  offset and stays on a character boundary. }
procedure InsertChar(const c: string);
var line: string;
begin
  line := Lines[CurLine];
  if CurCol > Length(line) then CurCol := Length(line);
  EditIdx := CurLine;
  EditOldLen := Length(line);
  line := Copy(line, 1, CurCol);
  line := line + c;
  line := line + Copy(Lines[CurLine], CurCol+1, MaxInt);
  Lines[CurLine] := line;
  Inc(CurCol, Length(c));
  Inc(DocRev);
  LineDirty[CurLine] := True;
  Modified := True;
end;

procedure InsertNewline;
var line, rest: string;
  i: Integer;
begin
  EditIdx := -1;   { line list changed shape }
  line := Lines[CurLine];
  rest := Copy(line, CurCol+1, MaxInt);
  Lines[CurLine] := Copy(line, 1, CurCol);
  Inc(DocRev);
  SetLength(Lines, Length(Lines)+1);
  SetLength(LineDirty, Length(LineDirty)+1);
  for i := High(Lines) downto CurLine+1 do
    Lines[i] := Lines[i-1];
  Lines[CurLine+1] := rest;
  { the split line and every line pushed down must be redrawn }
  for i := CurLine to High(LineDirty) do LineDirty[i] := True;
  Inc(CurLine);
  CurCol := 0;
  Modified := True;
end;

procedure DoBackspace;
var line, prev: string;
  start: Integer;
begin
  if CurCol > 0 then
  begin
    line := Lines[CurLine];
    { delete the WHOLE character before the cursor, including every
      continuation byte of a multi-byte UTF-8 sequence }
    start := CurCol;
    while (start > 1) and IsCont(Ord(line[start])) do Dec(start);
    EditIdx := CurLine;
    EditOldLen := Length(line);
    Lines[CurLine] := Copy(line, 1, start-1) + Copy(line, CurCol+1, MaxInt);
    CurCol := start-1;
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end
  else if CurLine > 0 then
  begin
    prev := Lines[CurLine-1];
    Lines[CurLine-1] := prev + Lines[CurLine];
    CurCol := Length(prev);
    Dec(CurLine);
    DeleteLine(CurLine+1);
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end;
  Modified := True;
end;

procedure DoDelete;
var line: string;
  n: Integer;
begin
  line := Lines[CurLine];
  if CurCol < Length(line) then
  begin
    { delete the WHOLE character at the cursor (full UTF-8 sequence) }
    n := Utf8CharLen(Ord(line[CurCol+1]));
    if CurCol + n > Length(line) then n := Length(line) - CurCol;
    EditIdx := CurLine;
    EditOldLen := Length(line);
    Lines[CurLine] := Copy(line, 1, CurCol) + Copy(line, CurCol+n+1, MaxInt);
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end
  else if CurLine < High(Lines) then
  begin
    EditIdx := -1;
    Lines[CurLine] := line + Lines[CurLine+1];
    DeleteLine(CurLine+1);
    LineDirty[CurLine] := True;
  end;
  Modified := True;
end;

procedure MoveUp;
begin
  if CurLine > 0 then
  begin
    Dec(CurLine);
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

procedure MoveDown;
begin
  if CurLine < High(Lines) then
  begin
    Inc(CurLine);
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

procedure MoveLeft;
var line: string;
  b: Integer;
begin
  if CurCol > 0 then
  begin
    { step back over a whole character: skip continuation bytes }
    line := Lines[CurLine];
    b := CurCol;
    while (b > 1) and IsCont(Ord(line[b])) do Dec(b);
    CurCol := b - 1;
  end
  else if CurLine > 0 then
  begin
    Dec(CurLine);
    CurCol := Length(Lines[CurLine]);
  end;
end;

procedure MoveRight;
var line: string;
  n: Integer;
begin
  line := Lines[CurLine];
  if CurCol < Length(line) then
  begin
    if IsCont(Ord(line[CurCol+1])) then Inc(CurCol)
    else
    begin
      Inc(CurCol, Utf8CharLen(Ord(line[CurCol+1])));
      if CurCol > Length(line) then CurCol := Length(line);
    end;
  end
  else if CurLine < High(Lines) then
  begin
    Inc(CurLine);
    CurCol := 0;
  end;
end;

procedure MoveHome; begin CurCol := 0; end;
procedure MoveEnd;  begin CurCol := Length(Lines[CurLine]); end;

procedure MovePgUp;
var visH: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  if CurLine >= visH then
    Dec(CurLine, visH)
  else
    CurLine := 0;
  if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
end;

procedure MovePgDn;
var visH: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  Inc(CurLine, visH);
  if CurLine > High(Lines) then CurLine := High(Lines);
  if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
end;

procedure UpdateScroll;
var visH, visW: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  visW := EDIT_RIGHT - EDIT_LEFT + 1;
  if CurLine < VScroll then VScroll := CurLine;
  if CurLine >= VScroll + visH then VScroll := CurLine - visH + 1;
  if VScroll < 0 then VScroll := 0;
  if VScroll > High(Lines) then VScroll := High(Lines);
  if VScroll < 0 then VScroll := 0;
  if CurCol < HScroll then HScroll := CurCol;
  if CurCol >= HScroll + visW then HScroll := CurCol - visW + 1;
  if HScroll < 0 then HScroll := 0;
  { a scroll change re-exposes different lines: everything must be rebuilt }
  if (VScroll <> LastVScroll) or (HScroll <> LastHScroll) then
  begin
    LastVScroll := VScroll;
    LastHScroll := HScroll;
    MarkAllDirty;
  end;
end;

{ ============================ file i/o ============================ }

function GetDrive: Byte;
var reg: Registers;
begin
  { AH=$19 Get Current Disk: AL = drive, 0-based (A=0, B=1, C=2). }
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $1900;
  Intr($21, reg);
  Result := reg.AL;
end;

{ Drive number of a path ('B:\X\Y' -> 1); the current drive if it has no
  drive letter. } 
function PathDrive(const path: string): Byte;
begin
  if (Length(path) >= 2) and (path[2] = ':') and
     (UpCase(path[1]) >= 'A') and (UpCase(path[1]) <= 'Z') then
    PathDrive := Byte(Ord(UpCase(path[1])) - 65)
  else
    PathDrive := GetDrive;
end;

{ Free bytes on a drive (0=A), or -1 if it cannot be queried.
  Hand-rolled INT 21h AH=36H. MS-DOS 3.3 Programmer's Reference, function 36H
  (RBIL documents the same call): DL = drive number (0 = default, 1 = A); on
  return AX = sectors per cluster ($FFFF = invalid drive), BX = available
  clusters, CX = bytes per sector, DX = clusters per drive, so free = AX*BX*CX.

  Why NOT the RTL's DiskFree: it is a wrapper around Do_DiskData, which links
  THREE handlers because the choice between them is made at run time - the link
  map pulls dos.a members dos0s28..dos0s32 (DISKFREE, DO_DISKDATA,
  DISKDATA_CDROM, DISKDATA_7303, DISKDATA_36), measured at -1,144 B by ablation.
  Two of the three are dead on the DOS 3.3-6.22 FAT12/FAT16 machines we target,
  and AX=7303H answers "unimplemented" by returning CARRY CLEAR with every
  field zero (measured in the guest on MS-DOS 3.3, all drives): a "successful"
  query reporting zero free space, which would refuse every export on old DOS.

  Measured here (probe DFP, MS-DOS 3.3 in the container, real FAT16 volume):
  the raw call agrees with the RTL's DiskFree byte for byte - drive 3 returned
  AX=4 BX=15844 CX=512 DX=16329, product 32,448,512, RTL DiskFree 32,448,512 -
  and returns AX=$FFFF for an absent A:/B: with no INT 24h prompt.

  Correction for the record: an earlier revision of this function said the raw
  call "does not add up" (CX=512 BX=2790 DX=2847, product -228,084,736) and
  concluded "prefer the RTL call over hand-rolling the interrupt". That probe
  multiplied BX*CX*DX and OMITTED AX, and it ran against a directory-mounted
  DOSBox drive, which reports invented geometry. Both halves of that lesson are
  wrong; do not re-derive them.

  A zero AX or CX is impossible geometry (the 7303H zero response looks like
  that), so it is reported as -1 = unknown and the pre-flight is skipped rather
  than falsely refusing every export. BX=0 is a genuinely full disk and must
  still come back as 0 so the pre-flight can refuse it. } 
function FreeBytesOn(d: Byte): LongInt;
var
  r: Registers;
  spc, bytesec, freeclus: LongInt;
begin
  { DL takes a drive NUMBER where 0 = default drive, 1 = A:, 2 = B:, 
    so our 0-based drive number is d + 1. } 
  Result := -1;
  if d > 25 then Exit;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3600;
  r.DL := Byte(d + 1);
  Intr($21, r);
  if r.AX = $FFFF then Exit;              { invalid drive }
  spc := r.AX;
  bytesec := r.CX;
  freeclus := r.BX;
  if (spc <= 0) or (bytesec <= 0) then Exit;  { impossible geometry }
  Result := spc * bytesec * freeclus;
end;

{ Normalize a path the user gave us (command line or browser name field).
  "B:FILE" is a DRIVE-RELATIVE path: DOS resolves it against that drive's
  current directory, which we never set for a drive we never selected, and
  the RTL does not insert the separator for us - so `MARKIT B:SAMPLE.MD`
  opened nothing and reported "Open failed" (real 86Box 8088/CGA VM, build 9).
  Rewrite it to the absolute root form "B:\FILE", which is what typing a
  drive letter means at the prompt, and a bare "B:" to "B:\". Anything else
  (already-absolute "B:\DIR\FILE", plain "FILE") is returned unchanged. }
function NormPath(const path: string): string;
var
  s: string;
begin
  Result := path;
  if (Length(Result) >= 2) and (Result[2] = ':') and
     (UpCase(Result[1]) >= 'A') and (UpCase(Result[1]) <= 'Z') then
  begin
    if Length(Result) = 2 then Result := Result + '\'
    else if Result[3] <> '\' then
    begin
      { sequential appends, never a 3-operand `+` chain (rules.md T9) } 
      s := Copy(Result, 1, 2);
      s := s + '\';
      s := s + Copy(Result, 3, Length(Result) - 2);
      Result := s;
    end;
  end;
end;

{ ---- whole-file read / write ------------------------------------------------
  Why an Open or Save failed, so the status line can name the reason instead of
  just saying "failed". As with the export writer there is deliberately no
  "disk full" detection after the write: MS-DOS 3.3 (our minimum spec) has no
  such INT 21h error code, so a full disk reaches us as an I/O error code. }
const
  FIO_OK     = 0;
  FIO_NOFILE = 1;   { could not open, or could not create, the file }
  FIO_TOOBIG = 2;   { document does not fit in one string on this target }
  FIO_IO     = 3;   { a read, write or close failed; FileErrCode has the code }
  FIO_MEM    = 4;   { the buffer could not be allocated }
  FIO_NOSPACE = 5;  { the target volume cannot hold the document }

  { Chunk size for reading and writing a document. This is all that is left of
    the old 4,096-byte global read buffer: the bytes now come from the heap for
    the duration of one file operation (see ReadFileAll) instead of living in
    DGROUP permanently. } 
  IOBUF = 4096;

{ Largest document this target can hold in ONE string. On a 16-bit target a
  long string's length is stored in a signed Int16 (the header is 4 bytes:
  refcount at data-4, length at data-2 - see rules.md), so a document past
  32767 bytes ends up with a Length() that reads NEGATIVE. That is what made
  both of these functions lie: the writer's loop condition was false on the
  first test, so it wrote an EMPTY file and returned success, and the reader
  could not represent such a file at all. Refuse over-size documents here,
  with a clear message, rather than truncating silently. Supporting documents
  larger than one string is the buffer-pooling project, not this function. }
const
  {$ifdef CPU16}
  MaxDocBytes = 32767;
  {$else}
  MaxDocBytes = MaxInt;
  {$endif}

function ReadFileAll(const path: string; var data: string): Boolean;
var
  f: file of Byte;
  n, err: LongInt;
  buf: PByte;
begin
  data := '';
  Result := False;
  FileErrKind := FIO_OK;
  FileErrCode := 0;
  { An empty path must be refused here: Assign(f, '') binds the file variable
    to CON, so Reset would "succeed" by opening the console and the read would
    return garbage instead of failing. (gotcha 18) }
  if path = '' then
  begin
    FileErrKind := FIO_NOFILE; FileErrCode := 0;
    Exit;
  end;
  { I/O checking is off for the whole routine: every failure has to be
    reported to the user, so the code must be captured, not raised. }
  {$I-}
  try
    Assign(f, NormPath(path));
    Reset(f);
    err := IoResult;
    if err <> 0 then
    begin
      FileErrKind := FIO_NOFILE; FileErrCode := err;
      Exit;
    end;
    { The over-size test is the running total in the loop below, checked after
      every chunk. Deliberately NOT FileSize(): on this target it returns Int64
      and costs ~377 B of runtime (FILESIZE + do_FileSize + do_FilePos +
      do_Seek) to learn what the loop finds out anyway. }
    { The read buffer is taken from the heap here and handed straight back in
      the finally below. It used to be a 4,096-byte global array, which meant
      DGROUP - the 64 KB near-data segment, the scarcest space in this program -
      carried it permanently even though it is only ever live inside this
      function. Open and Save are cold paths, so one transient 4 KB heap
      allocation is a cheap trade. }
    GetMem(buf, IOBUF);
    if buf = Nil then
    begin
      FileErrKind := FIO_MEM;
      Close(f); IoResult;
      Exit;
    end;
    try
      repeat
        BlockRead(f, buf^, IOBUF, n);
        err := IoResult;
        if err <> 0 then
        begin
          FileErrKind := FIO_IO; FileErrCode := err;
          Close(f); IoResult;
          Exit;
        end;
        if n = 0 then Break;
        if Length(data) + n > MaxDocBytes then
        begin
          FileErrKind := FIO_TOOBIG;
          Close(f); IoResult;
          Exit;
        end;
        SetLength(data, Length(data) + n);
        Move(buf^, data[Length(data)-n+1], n);
      until n = 0;
    finally
      FreeMem(buf, IOBUF);
    end;
    Close(f);
    err := IoResult;
    if err <> 0 then
    begin
      FileErrKind := FIO_IO; FileErrCode := err;
      Exit;
    end;
    Result := True;
  except
    { allocation failure on the document buffer }
    FileErrKind := FIO_MEM;
    Result := False;
  end;
  {$I+}
end;

function WriteFileAll(const path, data: string): Boolean;
var
  f: file of Byte;
  { i and want stay Integer ON PURPOSE: the Length(data) < 0 guard below proves
    the length is 0..32767, so the loop counter cannot pass 32768 and 16-bit
    arithmetic is both correct and far cheaper on an 8086 than the emulated
    32-bit kind. n must be LongInt - it is BlockWrite's record-count out-param. }
  i, want: Integer;
  n, err: LongInt;
begin
  Result := False;
  FileErrKind := FIO_OK;
  FileErrCode := 0;
  { An empty path must be refused here: Assign(f, '') binds the file variable to
    CON, so Rewrite would appear to succeed while writing to the console - the
    document would be echoed to the screen and reported as saved, and the file
    the user meant would never be written. (gotcha 18) }
  if path = '' then
  begin
    FileErrKind := FIO_NOFILE; FileErrCode := 0;
    Exit;
  end;
  { A Length() that has gone negative means the caller handed us a document
    this target cannot hold. Writing it would produce an empty file. }
  if Length(data) < 0 then
  begin
    FileErrKind := FIO_TOOBIG;
    Exit;
  end;
  {$I-}
  try
    Assign(f, NormPath(path));
    Rewrite(f);
    err := IoResult;
    if err <> 0 then
    begin
      FileErrKind := FIO_NOFILE; FileErrCode := err;
      Exit;
    end;
    i := 1;
    while i <= Length(data) do
    begin
      want := Length(data) - i + 1;
      if want > IOBUF then want := IOBUF;
      { The 4th parameter is how many records were ACTUALLY written. MS-DOS
        reports a partial write as "no error" (INT 21h/AH=40h returns carry
        clear with AX < CX), so comparing it is the only way to notice a
        truncated file - the same check OutFlush does for export. Ignoring it
        is what let a short write be reported to the user as a successful Save. }
      BlockWrite(f, data[i], want, n);
      err := IoResult;
      if (n <> want) or (err <> 0) then
      begin
        FileErrKind := FIO_IO; FileErrCode := err;
        Close(f); IoResult;
        Exit;
      end;
      Inc(i, want);
    end;
    Close(f);
    err := IoResult;
    if err <> 0 then
    begin
      FileErrKind := FIO_IO; FileErrCode := err;
      Exit;
    end;
    Result := True;
  except
    FileErrKind := FIO_MEM;
    Result := False;
  end;
  {$I+}
end;

{ Names why the last Open/Save failed. `what` is the caller's own phrase, so
  the status line reads "Save failed: document too large ...". }
function FileFailMsg(const what: string): string;
begin
  case FileErrKind of
    FIO_NOFILE: Result := what + ': cannot open file';
    FIO_TOOBIG: Result := what + ': document too large';
    FIO_IO:
      begin
        Result := what + ': error ';
        Result := Result + IntToStr(FileErrCode);
      end;
    FIO_MEM:    Result := what + ': not enough memory';
    FIO_NOSPACE: Result := what + ': not enough space on disk';
  else
    Result := what;
  end;
end;

procedure RenderAll; forward;

procedure LoadFile(const path: string);
var
  data: string;
  i, start: Integer;
  crlf, lfcount: Integer;
  nlines, li: Integer;
begin
  if not ReadFileAll(path, data) then
  begin
    StatusMsg := FileFailMsg('Open failed');
    RenderAll;
    Exit;
  end;
  EditIdx := -1;
  MaxLenCache := -1;
  { Count the lines FIRST, then size both arrays once. The loop below always
    produces exactly (line breaks + 1) lines - the segment after the last break
    becomes a line even when it is empty - so nlines is exact, not a guess, and
    it is always >= 1, which is why the old "if Length(Lines) = 0 then make one
    empty line" repair is gone: it had become unreachable.
    Growing with SetLength(+1) per line asked the heap for a new array and
    copied every pointer already in it, once PER LINE: O(n^2) pointer traffic,
    and each growth held the old and the new array at the same time. On a
    2,050-line document that churn was part of what pushed the export path over
    the cliff. AddLine itself also bumped DocRev and EditIdx per line; the
    equivalent is done once below. }
  nlines := 1;
  i := 1;
  while i <= Length(data) do
  begin
    if (data[i] = #13) or (data[i] = #10) then
    begin
      Inc(nlines);
      if (data[i] = #13) and (i < Length(data)) and (data[i+1] = #10) then
        Inc(i, 2)
      else
        Inc(i);
    end
    else
      Inc(i);
  end;
  SetLength(Lines, nlines);
  SetLength(LineDirty, nlines);
  li := 0;
  start := 1;
  i := 1;
  crlf := 0; lfcount := 0;
  while i <= Length(data) do
  begin
    if (data[i] = #13) or (data[i] = #10) then
    begin
      if (data[i] = #13) and (i < Length(data)) and (data[i+1] = #10) then
      begin
        Lines[li] := Copy(data, start, i - start);
        Inc(crlf);
        Inc(i, 2);
      end
      else
      begin
        Lines[li] := Copy(data, start, i - start);
        Inc(lfcount);
        Inc(i);
      end;
      LineDirty[li] := True;
      Inc(li);
      start := i;
    end
    else
      Inc(i);
  end;
  Lines[li] := Copy(data, start, Length(data) - start + 1);
  LineDirty[li] := True;
  { Same net effect AddLine had per line: one revision bump per line. }
  Inc(DocRev, nlines);
  UseCRLF := (crlf >= lfcount);
  CurFile := path;
  CurLine := 0; CurCol := 0;
  VScroll := 0; HScroll := 0;
  Modified := False;
  StatusMsg := 'Loaded ' + IntToStr(Length(data));
  StatusMsg := StatusMsg + 'B ';
  StatusMsg := StatusMsg + IntToStr(Length(Lines));
  StatusMsg := StatusMsg + 'L';
  RenderAll;
end;

{ FindFirstCls lives below with the browser; the pre-flight below needs it, so
  forward-declare it rather than move code. }
function FindFirstCls(var sr: SearchRec; attr: Word;
  const spec: string): Boolean; forward;

{ Size of an existing file, or -1 if it is absent or cannot be queried.
  The free-space pre-flight needs this because an OVERWRITE reuses the clusters
  the target already holds, so its current size counts towards the space
  available for the new copy. Without that allowance a small edit to a large
  file on a nearly-full floppy would be refused wrongly. }
function ExistingFileSize(const path: string): LongInt;
var sr: SearchRec;
begin
  Result := -1;
  if path = '' then Exit;
  if FindFirstCls(sr, $37, path) then Result := sr.Size;
end;

function SaveFile(const path: string): Boolean;
var
  data: string;
  eol: string;
  i: Integer;
  need, have, extra: LongInt;
  pos, ll, elen: Integer;
begin
  Result := False;
  eol := #10;
  if UseCRLF then eol := #13#10;
  { Size pre-flight, in LongInt arithmetic, BEFORE the document is assembled.
    On the 16-bit build a document larger than one string can hold produced a
    concatenation whose Length() read negative, and the writer then created an
    EMPTY file (truncating whatever was there) and reported success. Refusing
    here means the existing file is left untouched. }
  need := 0;
  for i := 0 to High(Lines) do
  begin
    need := need + Length(Lines[i]);
    if i < High(Lines) then need := need + Length(eol);
  end;
  if need > MaxDocBytes then
  begin
    FileErrKind := FIO_TOOBIG;
    FileErrCode := 0;
    Exit;
  end;
  { Free-space pre-flight. Export has had one since build 19; Save did not, so
    saving to a full disk went straight through DOS's own Abort, Retry, Fail?
    (there is no INT 24h handler - gotcha 14) and, worse, Rewrite truncates the
    target at OPEN, so a write that then failed could leave an EMPTY file where
    the document used to be. Refusing before opening keeps the old file intact.
    FreeBytesOn returns -1 when the geometry is unusable (old DOS, absent
    drive): skip the check rather than refuse everything, as export does. }
  have := FreeBytesOn(PathDrive(path));
  if have >= 0 then
  begin
    extra := ExistingFileSize(path);
    if extra > 0 then have := have + extra;
    if have < need + 2048 then
    begin
      FileErrKind := FIO_NOSPACE;
      FileErrCode := 0;
      Exit;
    end;
  end;
  { Build the file image at EXACTLY the length the pre-flight just computed,
    instead of `data := data + Lines[i]`: that concatenation reallocated and
    copied the whole document for every line (O(n^2) - 23 MB of copying for a
    2,050-line document) and, because the copy is made BEFORE the old string is
    released, it needed nearly twice the document size at the worst possible
    moment. `need` is already the exact total, so this is one allocation. }
  SetLength(data, need);
  if need > 0 then
  begin
    pos := 1;
    elen := Length(eol);
    for i := 0 to High(Lines) do
    begin
      ll := Length(Lines[i]);
      if ll > 0 then
      begin
        Move(Lines[i][1], data[pos], ll);
        Inc(pos, ll);
      end;
      if i < High(Lines) then
      begin
        Move(eol[1], data[pos], elen);
        Inc(pos, elen);
      end;
    end;
  end;
  Result := WriteFileAll(path, data);
  if Result then
  begin
    CurFile  := path;
    Modified := False;
  end;
end;

{ ============================ html export ============================ }

{ ---- streaming HTML writer -------------------------------------------------
  RenderBlockToStream calls its write proc ONCE PER ESCAPED CHARACTER (see the
  &/</> escaping in the inline renderer), so accumulating its output into a
  string is QUADRATIC. Measured on sample.md: 5,231 calls and 16,102,968 bytes
  copied by the concatenation to produce 5,883 bytes of HTML; at 4x the document
  it is 249 MB and 20,924 heap reallocs. On an 8088 that reads as a frozen app,
  and the churn fragments the heap until a realloc fails and raises
  EOutOfMemory - which is why export died on DOS 6.22 and hung on 3.3.
  Writing into a small fixed buffer and flushing it to the file is O(n) and
  touches the heap zero times. }
const
  HtmlBufSize = 512;
  { Why an export failed. There is deliberately NO "disk full" detection after
    the write: MS-DOS 3.3 (our min spec) has no such INT 21h error code - the
    MS-DOS 3.3 Programmer's Guide Table 1.15 lists codes 1..35 and marks 36..49
    "Reserved", and "insufficient disk space" (39) exists only as a DOS 4.0+
    extended-error code. Disk-full is therefore caught BEFORE anything is
    created, by the free-space pre-flight in ExportHtml; code 39 is still
    recognised for DOS 4.0+ if a write fails that way anyway. }
  EXP_OK        = 0;
  EXP_NOFILE    = 1;   { could not create the file }
  EXP_DISKFULL  = 2;   { free-space pre-flight refused (or IOResult 39) }
  EXP_WRITE     = 3;   { a write or the close failed }
  EXP_EXCEPTION = 4;   { the engine raised }
  EXP_MEM       = 5;   { an engine allocation failed (CmarkOutOfMemory) }
  EXP_TOOBIG    = 6;   { document too large for one 16-bit string to hold }
var
  OutFile: file of Byte;
  OutOpen, OutFailed: Boolean;
  OutBuf: array[0..HtmlBufSize - 1] of Byte;
  OutLen: Integer;

procedure OutFlush;
var
  n, err: LongInt;
begin
  if (OutLen = 0) or not OutOpen then Exit;
  { I/O checking is switched OFF around the write below on purpose: under the
    default (checking ON) a write error RAISES, and this final flush happens
    outside the try..except around parse/render, so a full or unreadable disk
    would kill the editor instead of reporting "Export failed". Capture the
    code and let the caller decide. }
  {$I-}
  BlockWrite(OutFile, OutBuf, OutLen, n);
  err := IoResult;
  {$I+}
  if (n <> OutLen) or (err <> 0) then
  begin
    OutFailed := True;
    if ExportErrCode = 0 then ExportErrCode := err;
  end;
  OutLen := 0;
end;

procedure OutRaw(const s: string);
var
  i, n, left: Integer;
begin
  if not OutOpen or OutFailed then Exit;
  i := 1;
  left := Length(s);
  while left > 0 do
  begin
    n := HtmlBufSize - OutLen;
    if n > left then n := left;
    Move(s[i], OutBuf[OutLen], n);
    Inc(OutLen, n);
    Inc(i, n);
    Dec(left, n);
    if OutLen = HtmlBufSize then OutFlush;
  end;
end;

{ The write proc handed to RenderBlockToStream. } 
procedure HtmlAppend(const s: string);
begin
  OutRaw(s);
end;

function EscapeHtml(const s: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(s) do
  begin
    c := s[i];
    case c of
      '<':  Result := Result + '&lt;';
      '>':  Result := Result + '&gt;';
      '&':  Result := Result + '&amp;';
      '"':  Result := Result + '&quot;';
    else
      Result := Result + c;
    end;
  end;
end;

function ExtractFileName(const path: string): string;
var i: Integer;
begin
  i := Length(path);
  while (i > 0) and (path[i] <> '\') and (path[i] <> '/') do Dec(i);
  Result := Copy(path, i+1, Length(path) - i);
end;

function ChangeExt(const path, ext: string): string;
var i: Integer;
begin
  Result := path;
  i := Length(path);
  while (i > 0) and (path[i] <> '.') and (path[i] <> '\') and (path[i] <> '/') do
    Dec(i);
  if (i > 0) and (path[i] = '.') then
    Result := Copy(path, 1, i-1) + ext
  else
    Result := path + ext;
end;

function ExportHtml(const path: string): Boolean;
var
  p: PParser;
  root: PBlock;
  body, title, outpath: string;
  i, pos, ln, err: Integer;
  total, free, need: LongInt;   { total is NOT an Integer: see the guard below }
begin
  Result := False;
  ExportErrKind := EXP_OK;
  ExportErrCode := 0;
  OutFailed := False;
  OutOpen := False;

  total := 0;
  for i := 0 to High(Lines) do Inc(total, Length(Lines[i]) + 1);

  { The export joins the whole document into ONE string before parsing it, and a
    16-bit string cannot hold more than MaxDocBytes. `total` used to be an
    Integer, so on a large document this sum wrapped through zero: the wrap then
    sized the join with a negative length and asked for `total * 2 + 2048` bytes
    of disk. Refuse here, BEFORE anything is created or truncated. } 
  if total > MaxDocBytes then
  begin
    ExportErrKind := EXP_TOOBIG;
    Exit;
  end;

  { Space pre-flight, BEFORE anything is created or truncated. A full disk has
    no reliable error code on DOS 3.3 (see the EXP_* comment above), so this is
    the only place it can be reported honestly - and checking first means a
    failed export never leaves a 0-byte or half-written file behind. The
    estimate is deliberately generous: HTML is always larger than the Markdown
    it came from (tags, plus & escaping), and a document that has to fit in
    conventional RAM is small enough that 2x plus slack is never a false alarm
    on a disk with room for it. } 
  need := LongInt(total) * 2 + 2048;
  free := FreeBytesOn(PathDrive(path));
  if (free >= 0) and (free < need) then
  begin
    ExportErrKind := EXP_DISKFULL;
    Exit;
  end;

  { Join the lines ONCE, at the exact final size. "body := body + line" in a
    loop is the same quadratic trap the output buffer fell into. }
  { NET 1 - before anything is created. This copy of the whole document is the
    largest allocation the export makes, and unlike the engine's raw GetMem calls
    a string allocation the heap cannot satisfy RAISES. Nothing here has touched
    the disk yet, so a failure can simply be reported and return: no file, no
    cleanup, editor intact. The escaped title and the normalised output path are
    inside this net for the same reason - they allocate too. }
  try
    SetLength(body, Integer(total));   { <= MaxDocBytes, checked above }
    pos := 1;
    for i := 0 to High(Lines) do
    begin
      ln := Length(Lines[i]);
      if ln > 0 then
      begin
        Move(Lines[i][1], body[pos], ln);
        Inc(pos, ln);
      end;
      if i < High(Lines) then
      begin
        body[pos] := #10;
        Inc(pos);
      end;
    end;
    SetLength(body, pos - 1);

    if CurFile = '' then
      title := 'Untitled'
    else
      title := EscapeHtml(ExtractFileName(CurFile));
    outpath := NormPath(path);
  except
    ExportErrKind := EXP_MEM;
    Exit;               { nothing was created, so nothing to clean up }
  end;

  { ---- 1. PARSE. The output file does not exist yet, and that is deliberate.

    Rewrite is what CREATES the file and truncates any earlier version of it, and
    on a big document it is the PARSE that fails. Worse, on this target an
    out-of-memory RAISE CANNOT BE DELIVERED: raising allocates the exception
    object and its message, and on an exhausted heap that allocation fails too -
    so no except, no finally and no cleanup of ours ever runs, and the process
    simply ends. That is not fixable from inside the process. What CAN be fixed is
    what it leaves behind: parse before creating and a failure at that point
    touches no file at all, and the document the user already had survives
    untouched instead of being replaced by a 0-byte "export".
    Measured on MS-DOS 3.3 with a 2,050-line document: create-first gave a dead
    process AND a 0-byte file; parse-first gives a dead process and no file at
    all. The dead process is the 2,050-line bug itself, and its cure is lowering
    the export's memory peak, which is the next batch. What this batch fixes is
    the machine-wedging - the engine no longer writes through a failed
    allocation - and the garbage it used to leave behind.
    The cost of this order: a bad output path or a write-protected disk is now
    reported after the parse instead of before it. The free-space pre-flight
    above still catches the common disk-full case early. } 
  New(p, Create);
  try
    try
      root := p^.Parse(body);
      { A failed engine allocation is NOT an exception - the engine marks it and
        goes inert - so it has to be looked for by hand, right here where the
        engine does its allocating. }
      if CmarkOutOfMemory then ExportErrKind := EXP_MEM;
    except
      { Bare except, deliberately. Naming the class needs an `on E: TObject`
        clause, and that clause is what pulls the whole TObject family into the
        link - VMT, Dispatch, DispatchStr, NewInstance, Create, RTTI - 3,628 B
        of it in the build-20 map. See rules.md T15. }
      ExportErrKind := EXP_EXCEPTION;
    end;

    { ---- 2. CREATE. Only now, with a converted document in hand, is a file
      justified. TParser is an object, not a class: New/Dispose, no VMT, no
      TObject family. Note the pair this replaces - `p := TParser.Create` with
      `p.Destroy` - ran the destructor but never freed the instance, so every
      export leaked one parser record. Dispose frees it. }
    if ExportErrKind = EXP_OK then
    begin
      Assign(OutFile, outpath);
      {$I-}
      Rewrite(OutFile);
      err := IoResult;      { read it ONCE - a second read returns 0 }
      {$I+}
      if err <> 0 then
      begin
        ExportErrKind := EXP_NOFILE;
        ExportErrCode := err;
      end
      else
      begin
        OutOpen := True;
        OutLen := 0;
      end;
    end;

    { ---- 3. RENDER. NET 2 covers everything from here on, because from here on
      there IS a file to clean up. The tail below always runs: it closes, reports
      the reason, and ERASES what it wrote. }
    if ExportErrKind = EXP_OK then
    try
      body := '';   { the parse keeps its own pooled copy, so the document copy
                      is dead weight from here: releasing it before the render
                      takes one whole copy of the document off the peak }
      OutRaw('<!DOCTYPE html>'#10'<html>'#10'<head>'#10'<meta charset="utf-8">'#10'<title>');
      OutRaw(title);
      { No <style> block: the body is pure semantic HTML, so the export renders in
        the browser's own styles and carries no opinion about how it should look.
        Also the most compatible output - a <style> element is ignored by the old
        and minimal viewers this file may end up in. }
      OutRaw('</title>'#10'</head>'#10'<body>'#10);
      RenderBlockToStream(root, @HtmlAppend);
      OutRaw(#10'</body>'#10'</html>'#10);
      OutFlush;
    except
      { The heap refused something - a temporary in the renderer, anything - with
        the output file already open. EXP_EXCEPTION is for the engine raising for
        some other reason; here the honest word is memory. }
      if ExportErrKind = EXP_OK then ExportErrKind := EXP_MEM;
    end;
    p^.FreeTree;   { the tree owns the pooled text: hand it back }
  finally
    Dispose(p);
  end;

  if not OutOpen then
    Exit;          { never got as far as creating the file: nothing to close, and
                    - the whole reward of parsing before creating - nothing to
                    erase either, because there is no file to be ashamed of }
  {$I-}
  Close(OutFile);
  err := IoResult;
  {$I+}
  if err <> 0 then
  begin
    OutFailed := True;
    if ExportErrCode = 0 then ExportErrCode := err;
  end;

  if OutFailed and (ExportErrKind = EXP_OK) then
    if ExportErrCode = 39 then ExportErrKind := EXP_DISKFULL
    else ExportErrKind := EXP_WRITE;

  if ExportErrKind <> EXP_OK then
  begin
    { Never leave a 0-byte or truncated file behind - the user keeps whatever
      was there instead of a corrupt "export". (The file was already truncated
      by Rewrite, so deleting it is the honest outcome of a failed write.) }
    {$I-}
    Erase(OutFile);
    {$I+}
    Exit;
  end;
  Result := True;
end;

{ Human-readable reason for a failed export, built from what ExportHtml
  recorded. Status line is 80 columns; the longest of these is ~40. }
function ExportFailMsg: string;
begin
  case ExportErrKind of
    EXP_NOFILE:    ExportFailMsg := 'Export failed: cannot create file';
    EXP_DISKFULL:  ExportFailMsg := 'Export failed: not enough space on disk';
    EXP_WRITE:     ExportFailMsg := 'Export failed: write error ' +
                                    IntToStr(ExportErrCode);
    EXP_EXCEPTION: ExportFailMsg := 'Export failed: error converting doc';
    EXP_MEM:       ExportFailMsg := 'Export failed: not enough memory';
    EXP_TOOBIG:    ExportFailMsg := 'Export failed: document too large';
  else
    ExportFailMsg := 'Export failed';
  end;
end;

{ ============================ browser ============================ }

procedure GoIntoDir(const name: string);
begin
  if BPath = '\' then
    BPath := '\' + name
  else
  begin
    { sequential appends, never a 3-operand `+` chain (rules.md T9) } 
    BPath := BPath + '\';
    BPath := BPath + name;
  end;
end;

procedure GoUp;
var i: Integer;
begin
  if BPath = '\' then Exit;
  i := Length(BPath);
  while (i > 1) and (BPath[i] <> '\') do Dec(i);
  BPath := Copy(BPath, 1, i-1);
  if BPath = '' then BPath := '\';
end;

{ The LFN API returns pure-8.3 entries (files without an LFN) with the
  dot replaced by an underscore ("SAMPLE_MD"). Restore the dot so the name
  can be used to open the file. The separator is the rightmost underscore
  whose left part is <=8 chars and right part is <=3 chars. Directories are
  never converted (an 8-char dir name may legitimately contain an _). }
function Fix83Name(const n: string): string;
var
  u, total: Integer;
begin
  Result := n;
  if Pos('.', n) > 0 then Exit;
  total := Length(n);
  u := total;
  while (u > 1) and (n[u] <> '_') do Dec(u);
  if n[u] <> '_' then Exit;
  if (u - 1 <= 8) and (total - u <= 3) then
  begin
    { sequential appends, never a 3-operand `+` chain (rules.md T9) } 
    Result := Copy(n, 1, u-1);
    Result := Result + '.';
    Result := Result + Copy(n, u+1, total-u);
  end;
end;

{ ---- classic INT 21h directory search ------------------------------------
  The RTL's FindFirst asks the DOS whether long-file-name support exists
  (INT 21h AX=7100h), and because that test happens at run time it links the
  whole LFN wrapper set - LFNFindFirst, LFNFindNext, LFNFindClose,
  LFNSearchRec2Dos, plus FindFirst/FindNext/FindClose themselves - about 1.1 KB
  of code that can never execute on the DOS 3.3 to 6.22 machines we target.
  The Dos unit's own classic entry point (DosFindFirst) is not in its
  interface, so the three calls are made here instead.
  Sequence: set the DTA (AH=1Ah) to our own SearchRec, then Find First
  (AH=4Eh, CX = attribute mask, DS:DX = ASCIZ filespec) or Find Next (AH=4Fh);
  CF is set on error with AX = the DOS error code. A SearchRec is laid out as
  the FindFirst data block, so DOS fills it in place - only the ASCIZ name at
  offset 30 has to be turned back into a length-prefixed string, which is what
  the RTL's own DosSearchRec2SearchRec does.
  Refs: Ralf Brown's Interrupt List, INT 21h/AH=1Ah (set DTA), AH=4Eh
  (FindFirst), AH=4Fh (FindNext). } 
procedure SetSrName(var sr: SearchRec);
var
  len: Integer;
begin
  len := StrLen(@sr.Name);
  if len > 255 then len := 255;
  Move(sr.Name[0], sr.Name[1], len);
  sr.Name[0] := Chr(len);
end;

function FindFirstCls(var sr: SearchRec; attr: Word;
  const spec: string): Boolean;
var
  r: Registers;
  p: PChar;
begin
  p := PChar(spec);
  FillChar(r, SizeOf(r), 0);
  r.dx := Ofs(sr); r.ds := Seg(sr); r.ah := $1A;   { set DTA to our record }
  MsDos(r);
  r.cx := attr;
  r.dx := Ofs(p^); r.ds := Seg(p^); r.ah := $4E;
  MsDos(r);
  FindFirstCls := (r.flags and fcarry) = 0;
  if FindFirstCls then SetSrName(sr);
end;

function FindNextCls(var sr: SearchRec): Boolean;
var
  r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.dx := Ofs(sr); r.ds := Seg(sr); r.ah := $1A;
  MsDos(r);
  r.ah := $4F;
  MsDos(r);
  FindNextCls := (r.flags and fcarry) = 0;
  if FindNextCls then SetSrName(sr);
end;

procedure ListBrowserDir;
var
  name: string;
  d: Byte;
  fullpath: string;
  sr: searchrec;
  ok: Boolean;
begin
  { List via the classic INT 21h search above, with a FULL path
    (drive:dir+pattern). The drive COLON is required: C\*.* without it parses as
    a relative directory named C and fails with error 3 (path not found). }
  fullpath := Chr(65+BDrive) + ':';
  fullpath := fullpath + BPath;
  fullpath := fullpath + '*.*';
  SetLength(BFiles, 0);
  SetLength(BDirs, 0);
  { Floppy drives that the BIOS cannot see/reset (missing or empty B:) are
    skipped: FindFirst on them raises INT 24h which, unanswered, kills the
    app. Fixed drives are listed directly (a missing fixed drive returns a
    plain error, no critical prompt). }
  if (BDrive <= 1) and not DrivePresent(BDrive) then
    ok := False
  else
    { $37, NOT $3F: bit 3 is the volume-label attribute, and asking for it makes
      DOS return the disk's volume label as if it were a file - it then landed
      in BFiles as a zero-length entry the user could try to open. The 3.3 PR
      gives the recipe directly: "to search all directory entries except the
      volume label, set the attribute byte to 16H"; $37 is the same set with our
      own directory bit kept. RBIL notes mask bits 0 and 5 are ignored, so $37
      and $16 behave identically here. }
    ok := FindFirstCls(sr, $37, fullpath);
  if ok then
  begin
    repeat
      name := sr.Name;
      { Belt and braces: never list a volume-label entry even if a DOS variant
        hands one back. (DR DOS 3.41/5.0 are recorded as reporting the label
        with the DIRECTORY attribute, which this cannot catch and which is
        outside our MS-DOS 3.3/6.22 target - noted, not fixed.) }
      if ((sr.Attr and $08) = 0) and (name <> '.') and (name <> '..') then
      begin
        if (sr.Attr and $10) <> 0 then
        begin
          SetLength(BDirs, Length(BDirs)+1);
          BDirs[High(BDirs)] := name;
        end
        else
        begin
          SetLength(BFiles, Length(BFiles)+1);
          BFiles[High(BFiles)] := Fix83Name(name);
        end;
      end;
    until not FindNextCls(sr);
    { no FindClose: the classic INT 21h 4Eh/4Fh search keeps no handle - that
      call exists only to end an LFN search. }
  end;
  if BPath <> '\' then
  begin
    { prepend ".." }
    SetLength(BDirs, Length(BDirs)+1);
    for d := High(BDirs) downto 1 do
      BDirs[d] := BDirs[d-1];
    BDirs[0] := '..';
  end;
  for d := 0 to 3 do
  begin
    SetLength(BDirs, Length(BDirs)+1);
    name := '~' + Chr(65+d);
    BDirs[High(BDirs)] := name + '~';
  end;
end;

{ Opens the file browser. seedFile is optional: when given, it is a full path
  (or a bare name) used to pre-fill the drive, the directory and the File Name
  field, so a "save a copy as..." dialog opens where the user already is with
  the obvious name in place. FreeDOS-EDIT behaviour. The name is clipped to
  what the field can draw (columns 23..68). }
procedure BeginBrowser(mode: Byte; const seedFile: string = '');
var
  d, i: Integer;
  dir: string;
begin
  InBrowser   := True;
  BrowserMode := mode;
  BDrive      := GetDrive;
  BPath       := '\';
  BName       := '';
  if seedFile <> '' then
  begin
    if (Length(seedFile) >= 2) and (seedFile[2] = ':') and
       (UpCase(seedFile[1]) >= 'A') and (UpCase(seedFile[1]) <= 'Z') then
    begin
      d := Ord(UpCase(seedFile[1])) - 65;
      if (d >= 0) and (d <= 25) then BDrive := Byte(d);
    end;
    i := Length(seedFile);
    while (i > 0) and (seedFile[i] <> '\') and (seedFile[i] <> '/') do Dec(i);
    if i > 0 then
    begin
      dir := Copy(seedFile, 1, i - 1);
      if Length(dir) >= 2 then
        if dir[2] = ':' then Delete(dir, 1, 2);   { keep just the directory }
      if (dir = '') or (dir[1] <> '\') then dir := '\' + dir;
      BPath := dir;
      BName := Copy(seedFile, i + 1, Length(seedFile) - i);
    end
    else
    begin
      { Bare name (no directory separator). A leading "X:" was already applied
        to BDrive above, so it MUST be stripped here: leaving it in BName makes
        CloseBrowser compose "B:\" + "b:sample.html" = B:\b:sample.html, which
        is not a valid path and made export of any drive-relative document (e.g.
        one opened as `markit b:sample.md`) fail with "cannot create file". }
      if (Length(seedFile) >= 2) and (seedFile[2] = ':') and
         (UpCase(seedFile[1]) >= 'A') and (UpCase(seedFile[1]) <= 'Z') then
        BName := Copy(seedFile, 3, Length(seedFile) - 2)
      else
        BName := seedFile;   { current drive and root are kept }
    end;
    if Length(BName) > 46 then SetLength(BName, 46);
  end;
  BFileSel    := 0;
  BDirSel     := 0;
  BFocus      := 0;   { open with focus in the File Name field (FreeDOS-EDIT style) }
  BResultOk   := False;
  ListBrowserDir;
end;

procedure CloseBrowser(ok: Boolean);
begin
  InBrowser := False;
  BResultOk := ok;
  if ok then
  begin
    BResult := Chr(65+BDrive) + ':';
    BResult := BResult + BPath;
    if BName <> '' then
    begin
      if BPath = '\' then
        BResult := BResult + BName
      else
      begin
        { sequential appends, never a 3-operand `+` chain (rules.md T9) } 
        BResult := BResult + '\';
        BResult := BResult + BName;
      end;
    end;
  end;
end;

procedure BrowserNextFocus;
begin
  Inc(BFocus);
  if BFocus > 5 then BFocus := 0;
end;

procedure BrowserPrevFocus;
begin
  { BFocus is a Byte: Dec would wrap 0->255, so handle the wrap explicitly. }
  if BFocus = 0 then
    BFocus := 5
  else
    Dec(BFocus);
end;

procedure BrowserUp;
begin
  if BFocus = 1 then
    if BFileSel > 0 then Dec(BFileSel);
  if BFocus = 2 then
    if BDirSel > 0 then Dec(BDirSel);
end;

procedure BrowserDown;
begin
  if BFocus = 1 then
    if BFileSel < Length(BFiles)-1 then Inc(BFileSel);
  if BFocus = 2 then
    if BDirSel < Length(BDirs)-1 then Inc(BDirSel);
end;

procedure BrowserDirEnter;
var name: string;
begin
  if BDirSel >= Length(BDirs) then Exit;
  name := BDirs[BDirSel];
  if name = '..' then
    GoUp
  else if (Length(name) >= 3) and (name[1] = '~') and (name[Length(name)] = '~') then
  begin
    BDrive := Ord(name[2]) - 65;
    BPath  := '\';
  end
  else
    GoIntoDir(name);
  ListBrowserDir;
  BDirSel := 0;
end;

procedure BrowserFileEnter;
begin
  if BFileSel >= Length(BFiles) then Exit;
  BName := BFiles[BFileSel];
  if BrowserMode = 1 then
    CloseBrowser(True)
  else
    BFocus := 0;
end;

procedure BrowserEnter;
begin
  case BFocus of
    { Focus opens in the File Name field (BFocus = 0) and that is where the user
      has just typed the target, so Enter must accept. It previously had no case
      here, making Enter a silent no-op: the dialog gave no feedback and the only
      way to accept was Tab to < OK >. }
    0: CloseBrowser(True);
    1: BrowserFileEnter;
    2: BrowserDirEnter;
    3: CloseBrowser(True);
    4: CloseBrowser(False);
  end;
end;

procedure DoSave;
begin
  if CurFile = '' then
    BeginBrowser(2)
  else
  begin
    if SaveFile(CurFile) then
      StatusMsg := 'Saved'
    else
      StatusMsg := FileFailMsg('Save failed');
  end;
end;

{ Export ALWAYS asks where to write. It used to silently write file.html next
  to a named document with no say for the user; now it opens the browser on the
  document's own drive and directory with the derived name already in the File
  Name field, which can be edited or replaced. The export itself runs in the
  browser's completion handler (BrowserMode 3).
  The derived extension is .HTM, not .HTML (user order 2026-12-01): the minimum
  spec is MS-DOS 3.3, which has 8.3 names only and silently truncates a
  four-character extension to three - so the name the app offered and the name
  that actually reached the directory were different things. } 
procedure DoExport;
begin
  if CurFile = '' then
    BeginBrowser(3, 'UNTITLED.HTM')
  else
    BeginBrowser(3, ChangeExt(CurFile, '.htm'));
end;

{ ============================ drawing ============================ }

procedure DrawMenuBar;
begin
  FillRect(1, MENU_ROW, COLS, MENU_ROW, 32, AT_INV);
  if (InMenu or InMenuBar) and (MenuSel = 0) then
    PutStr(1, MENU_ROW, ' File ', AT_TEXT)
  else
    PutStr(1, MENU_ROW, ' File ', AT_INV);
  if (InMenu or InMenuBar) and (MenuSel = 1) then
    PutStr(COLS-6, MENU_ROW, ' Help ', AT_TEXT)
  else
    PutStr(COLS-6, MENU_ROW, ' Help ', AT_INV);
end;

procedure DrawTitleBar;
var
  title: string;
  boxW, left, c: Integer;
begin
  { EDIT-style top border: ┌───...───┐ with the filename set into the line
    as a reverse-video notch; the vertical scrollbar's up arrow sits at the
    right edge of this row. }
  FillRect(1, TITLE_ROW, COLS, TITLE_ROW, 32, AT_BG);
  PutCell(1, TITLE_ROW, G_NW, AT_TEXT);
  for c := 2 to FRAME_RCOL-1 do PutCell(c, TITLE_ROW, G_H, AT_TEXT);
  PutCell(FRAME_RCOL, TITLE_ROW, G_NE, AT_TEXT);
  if CurFile = '' then
    title := 'Untitled'
  else
    title := ExtractFileName(CurFile);
  boxW := Length(title) + 2;
  left := (COLS - boxW) div 2 + 1;
  FillRect(left, TITLE_ROW, left+boxW-1, TITLE_ROW, 32, AT_INV);
  PutStr(left+1, TITLE_ROW, title, AT_INV);
  PutCell(VSCROLL_COL, TITLE_ROW, G_UP, AT_TEXT);
end;

procedure DrawBottomBorder;
var c: Integer;
begin
  { EDIT-style bottom border: └───...───┘; the down arrow sits at the
    right edge on the scrollbar column. }
  FillRect(1, BORDER_ROW, COLS, BORDER_ROW, 32, AT_BG);
  PutCell(1, BORDER_ROW, G_SW, AT_TEXT);
  for c := 2 to FRAME_RCOL-1 do PutCell(c, BORDER_ROW, G_H, AT_TEXT);
  PutCell(FRAME_RCOL, BORDER_ROW, G_SE, AT_TEXT);
  PutCell(VSCROLL_COL, BORDER_ROW, G_DN, AT_TEXT);
end;

procedure DrawFrame;
var r: Integer;
begin
  { EDIT-style left/right border columns around the text area }
  for r := EDIT_TOP to EDIT_BOTTOM do
  begin
    PutCell(FRAME_LCOL, r, G_V, AT_TEXT);
    PutCell(FRAME_RCOL, r, G_V, AT_TEXT);
  end;
end;

procedure DrawTextArea;
var
  i, j, b, cell, base, n: Integer;
  line: string;
  visH, visW: Integer;
  ch, oem: Byte;
begin
  { The buffer is UTF-8; each character (1-4 bytes) occupies ONE screen
    cell holding its CP437 glyph (ASCII takes the fast path). HScroll is a
    byte offset snapped back to a character start per line.
    8088 perf: only DIRTY rows are cleared and rebuilt. Typing one character
    dirties one row (~80 cells) instead of the whole 20-row area (~1540). }
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  visW := EDIT_RIGHT - EDIT_LEFT + 1;
  for i := 0 to visH-1 do
  begin
    j := VScroll + i;
    if j >= Length(LineDirty) then Continue;
    if not LineDirty[j] then Continue;
    LineDirty[j] := False;
    base := (EDIT_TOP + i - 1) * COLS + EDIT_LEFT - 1;
    RowDirty[EDIT_TOP + i] := True; DirtyAny := True;
    for cell := 0 to visW-1 do
    begin
      Shadow[base + cell].Ch   := 32;
      Shadow[base + cell].Attr := AT_BG;
    end;
    if j < Length(Lines) then
    begin
      line := Lines[j];
      b := HScroll + 1;
      while (b > 1) and (b <= Length(line)) and IsCont(Ord(line[b])) do Dec(b);
      cell := 0;
      while (b <= Length(line)) and (cell < visW) do
      begin
        ch := Ord(line[b]);
        if ch < $80 then
        begin oem := ch; n := 1; end
        else
        begin oem := OemFromCp(Utf8CpAt(line, b)); n := Utf8CharLen(ch); end;
        Shadow[base + cell].Ch   := oem;
        Shadow[base + cell].Attr := AT_TEXT;
        Inc(cell);
        Inc(b, n);
      end;
    end;
  end;
end;

procedure DrawVScrollBar;
var
  r, i: Integer;
  visH, total: Integer;
  thumbTop, thumbLen: Integer;
begin
  { EDIT look: shaded crosshatch track ($B2) + solid proportional thumb
    ($DB) in the scrollbar column; the up/down arrows live on the border
    rows (DrawTitleBar / DrawBottomBorder), EDIT-style. }
  visH  := EDIT_BOTTOM - EDIT_TOP + 1;
  total := Length(Lines);
  thumbTop := 0;
  thumbLen := visH;                   { content fits: full-height thumb }
  if total > visH then
  begin
    thumbLen := visH * visH div total;
    if thumbLen < 1 then thumbLen := 1;
    thumbTop := VScroll * (visH - thumbLen) div (total - visH);
  end;
  for r := EDIT_TOP to EDIT_BOTTOM do
  begin
    i := r - EDIT_TOP;
    if (i >= thumbTop) and (i < thumbTop+thumbLen) then
      PutCell(VSCROLL_COL, r, G_THUMB, AT_TEXT)
    else
      PutCell(VSCROLL_COL, r, G_TRACK, AT_TEXT);
  end;
end;

procedure DrawHScrollBar;
var
  c, i, j: Integer;
  visW, trackW, total: Integer;
  thumbLeft, thumbLen: Integer;
begin
  { EDIT look: full-width row under the bottom border, arrows at both
    ends, shaded track + proportional thumb. }
  FillRect(1, HSCROLL_ROW, COLS, HSCROLL_ROW, 32, AT_BG);
  PutCell(1,             HSCROLL_ROW, G_LF, AT_TEXT);
  PutCell(VSCROLL_COL,   HSCROLL_ROW, G_RR, AT_TEXT);
  visW   := EDIT_RIGHT - EDIT_LEFT + 1;
  trackW := COLS - 2;
  total := MaxLineLen;   { cached; was an O(document) scan every frame }
  thumbLeft := 0;
  thumbLen := trackW;                   { content fits: full-width thumb }
  if total > visW then
  begin
    thumbLen := trackW * visW div total;
    if thumbLen < 1 then thumbLen := 1;
    thumbLeft := HScroll * (trackW - thumbLen) div (total - visW);
  end;
  for c := 2 to COLS-1 do
  begin
    i := c - 2;
    if (i >= thumbLeft) and (i < thumbLeft+thumbLen) then
      PutCell(c, HSCROLL_ROW, G_THUMB, AT_TEXT)
    else
      PutCell(c, HSCROLL_ROW, G_TRACK, AT_TEXT);
  end;
end;

function PadLeft(const s: string; len: Integer): string;
begin
  if Length(s) >= len then Exit(s);
  { one allocation, not one per pad character (this ran twice per frame) }
  Result := StringOfChar('0', len - Length(s)) + s;
end;

{ two-digit uppercase hex, for the telemetry line }
function HexB(b: Byte): string;
const D: array[0..15] of Char = '0123456789ABCDEF';
begin
  Result := D[b shr 4] + D[b and $0F];
end;

{ four-digit uppercase hex (keyboard ring offsets), for the telemetry line }
function HexW(w: Word): string;
begin
  HexW := HexB(Hi(w)) + HexB(Lo(w));
end;

function FormatPos: string;
var s: string;
  v, i: LongInt;
begin
  { Build the fixed "NNNNN:NNN" field digit by digit. The old version went
    through IntToStr + PadLeft, which allocated and copied a new string per
    digit - measurable on an 8088, and this runs on every keystroke. }
  SetLength(s, 9);
  v := CurLine + 1;
  for i := 5 downto 1 do
  begin s[i] := Chr(48 + (v mod 10)); v := v div 10; end;
  s[6] := ':';
  v := CharCount(Lines[CurLine], CurCol) + 1;
  for i := 9 downto 7 do
  begin s[i] := Chr(48 + (v mod 10)); v := v div 10; end;
  FormatPos := s;
end;

procedure DrawStatusBar;
var
  left, center, right, desc: string;
  c: Integer;
begin
  FillRect(1, STATUS_ROW, COLS, STATUS_ROW, 32, AT_INV);
  if InMenu then
  begin
    { EDIT behavior: the status line describes the highlighted item }
    if MenuSel = 0 then desc := FileDescs[MenuItem]
    else desc := HelpDescs[MenuItem];
    PutStr(2, STATUS_ROW, desc, AT_INV);
    right := FormatPos;
    PutStr(COLS - Length(right) + 1, STATUS_ROW, right, AT_INV);
    Exit;
  end;
  if InMenuBar then
    left := 'F1=Help  Enter=Display Menu  Esc=Cancel  Arrow=Next Item'
  else
    left := 'F1=Help  Alt=Menu';
  if PerfOn then
  begin
    { Left-aligned and SHORT: the status row is 80 columns and the line:col
      field lives at column 72, so the whole readout must fit in ~68 chars.
      (Build 15's version printed each byte twice - far-pointer value and the
      Mem[] value in brackets - plus 0040:1E, which were the diagnostic that
      proved Mem[] == Ptr()^ and that 1E is not the ring tail. Both questions
      are answered, so those fields are gone; Bda17Mem/Bda18Mem/Bda49*/Bda1E
      are kept as the controls if this ever needs re-proving.)
      bt  = boot: first instruction to first full paint, ms
      tp  = typing path (one dirty row + flush + chrome checks), ms
      ch  = full chrome redraw, ms        fs = full-screen video write, ms
      cpu = 50k-add loop, ms. MODELLED from the disassembly of this very loop
            (objdump -b binary -mi8086 of the built EXE: 21 instructions /
            60 bytes, fetch-bound at 60 x 4 = 240 clocks/iteration, so
            ~2,514 ms at 4.77 MHz). MEASURED 3,789.8 ms on the 8088 @
            4.77 MHz VM = 362 clocks/iter; the 1.5x excess over the model is
            DRAM-refresh DMA steals. An earlier "~190 ms on a real 8 MHz
            8088" note here was wrong by ~20x - do not reintroduce a
            baseline that has not been derived or measured.
      k17 = BIOS keyboard flags, q = key queued, a = Alt presses seen,
      n   = keys consumed by NextKey }
    { Sequential appends throughout. A 22-operand `+` chain compiled to one
      _fpc_ansistr_concat_multi_ call; that helper is 1,167 B and unlinks only
      when NO multi-way concat is left anywhere in the program (rules.md T9). } 
    center := 'bt';
    center := center + IntToStr(BootMs div 10);
    center := center + ' tp';
    center := center + TenthStr(BenchType);
    center := center + ' ch';
    center := center + TenthStr(BenchChrome);
    center := center + ' fs';
    center := center + TenthStr(BenchFlush);
    center := center + ' cpu';
    center := center + TenthStr(BenchCpu);
    center := center + ' fu';
    center := center + TenthStr(BenchFull);
    center := center + ' ta';
    center := center + TenthStr(BenchText);
    center := center + ' k17=';
    center := center + HexB(Bda17Ptr);
    center := center + ' q=';
    center := center + Chr(48 + Ord(KeyQueued));
    center := center + ' a';
    center := center + IntToStr(AltSeen);
    center := center + ' n=';
    center := center + IntToStr(KeyCount);
    left := '';
  end
  else if InMenuBar then
    center := ''          { the hint line owns the whole bar (EDIT) }
  else
    center := StatusMsg;
  right  := FormatPos;
  PutStr(1, STATUS_ROW, left, AT_INV);
  PutStr(COLS - Length(right) + 1, STATUS_ROW, right, AT_INV);
  if center <> '' then
  begin
    if PerfOn then c := 1   { telemetry needs the whole row, left-aligned }
    else c := (COLS - Length(center)) div 2 + 1;
    if c < 1 then c := 1;
    PutStr(c, STATUS_ROW, center, AT_INV);
  end;
end;

procedure DrawPopdown;
var
  items: array of string;
  left, top: Integer;
  w, h: Integer;
  i: Integer;
begin
  if MenuSel = 0 then
  begin
    SetLength(items, 6);
    for i := 0 to 5 do items[i] := FileItems[i];
    left := 1;
  end
  else
  begin
    SetLength(items, 2);
    items[0] := HelpItems[0];
    items[1] := HelpItems[1];
    left := COLS - 18;
  end;
  top := MENU_ROW + 1;
  w := 18;
  h := Length(items) + 2;
  FillRect(left, top, left+w-1, top+h-1, 32, AT_INV);
  DrawBox(left, top, left+w-1, top+h-1, AT_INV);
  for i := 0 to High(items) do
  begin
    if i = MenuItem then
      PutStr(left+2, top+1+i, items[i], AT_TEXT)
    else
      PutStr(left+2, top+1+i, items[i], AT_INV);
  end;
end;

procedure DrawButton(c, r: Integer; const cap: string; active: Boolean);
var
  s: string;
  a: Byte;
begin
  { one PutStr and two appends instead of a 3-operand concat duplicated across
    both branches (rules.md T9) } 
  if active then a := AT_TEXT else a := AT_INV;
  s := '< ';
  s := s + cap;
  s := s + ' >';
  PutStr(c, r, s, a);
end;

procedure DrawBrowser;
var
  title, driveStr: string;
  i, c: Integer;
begin
  FillRect(6, 3, 74, 21, 32, AT_INV);
  DrawBox(6, 3, 74, 21, AT_INV);
  if BrowserMode = 1 then
    title := 'Open'
  else if BrowserMode = 2 then
    title := 'Save As'
  else
    title := 'Export HTML';
  c := (COLS - Length(title)) div 2 + 1;
  PutStr(c, 4, title, AT_INV);
  PutStr(10, 6, 'File Name:', AT_INV);
  FillRect(22, 6, 68, 6, 32, AT_TEXT);
  PutStr(23, 6, BName, AT_TEXT);
  driveStr := Chr(65+BDrive) + ':';
  driveStr := driveStr + BPath;
  PutStr(10, 8, driveStr, AT_INV);
  PutStr(25, 10, 'Files', AT_INV);
  PutStr(55, 10, 'Dirs/Drives', AT_INV);
  DrawBox(10, 11, 48, 17, AT_INV);
  for i := 0 to 6 do
    if i < Length(BFiles) then
    begin
      if (BFocus = 1) and (i = BFileSel) then
        PutStr(11, 11+i, BFiles[i], AT_TEXT)
      else
        PutStr(11, 11+i, BFiles[i], AT_INV);
    end;
  DrawBox(52, 11, 70, 17, AT_INV);
  for i := 0 to 6 do
    if i < Length(BDirs) then
    begin
      if (BFocus = 2) and (i = BDirSel) then
        PutStr(53, 11+i, BDirs[i], AT_TEXT)
      else
        PutStr(53, 11+i, BDirs[i], AT_INV);
    end;
  DrawButton(14, 19, 'OK',     BFocus = 3);
  DrawButton(34, 19, 'Cancel', BFocus = 4);
  DrawButton(56, 19, 'Help',   BFocus = 5);
end;

procedure DrawHelp;
var r: Integer;
const
  txt: array[0..12] of string = (
    'Time to Mark It!',
    '',
    'A Markdown editor for DOS.',
    '',
    '  F10 / Alt   activate the menu bar',
    '  Alt+F/H     File / Help menu',
    '  F1          this help',
    '  Arrows      move the cursor',
    '  PgUp/PgDn   scroll a page',
    '  Home/End    line start / end',
    '  Enter       new line',
    '  Backspace   delete left',
    '  Del         delete right');
begin
  FillRect(12, 4, 68, 20, 32, AT_INV);
  DrawBox(12, 4, 68, 20, AT_INV);
  for r := 0 to High(txt) do
    PutStr(16, 6+r, txt[r], AT_INV);
  PutStr(30, 19, '< Press any key >', AT_TEXT);
end;

procedure DrawAbout;
var r: Integer;
  vs: string;
const
  txt: array[0..5] of string = (
    'Time to Mark It!',
    '',                          { version line, filled below from constants }
    '',
    'A Markdown editor for DOS.',
    'MIT licensed.',
    '');
begin
  FillRect(20, 8, 60, 16, 32, AT_INV);
  DrawBox(20, 8, 60, 16, AT_INV);
  for r := 0 to High(txt) do
    PutStr(24, 10+r, txt[r], AT_INV);
  { IntToStr, not Str(): this was the only Str() call in the program, and
    Str() pulls the RTL value-to-string machinery. Two appends, never a
    3-operand `+` chain (rules.md T9). } 
  vs := APP_VERSION + ' build ';
  vs := vs + IntToStr(APP_BUILD);
  PutStr(24, 11, vs, AT_INV);
  PutStr(32, 15, '< Press any key >', AT_TEXT);
end;

procedure RenderAll;
var
  c, r, b, m: Integer;
  line: string;
  Overlay, ForceChrome: Boolean;
  sig: LongInt;
  t0, t1, t2, t3, t4, p0: LongInt;
begin
  { overlays and menu popdowns paint over text rows: when they open or
    close, every visible row must be rebuilt afterwards }
  Overlay := InBrowser or InHelp or InAbout;
  if (Overlay <> PrevOverlay) or (InMenu <> PrevInMenu) then MarkAllDirty;
  { Chrome caching (8088): the menu bar, title, frame, borders, scrollbars and
    status line are static unless one of their inputs changes, and typing
    changes none of them. While an overlay or a popdown is open they are
    redrawn every frame anyway (cheap insurance against anything painted over
    them). This is what took a plain keystroke from ~50 ms to a few ms. }
  ForceChrome := Overlay or InMenu or (Overlay <> PrevOverlay) or
                 (InMenu <> PrevInMenu) or not ChromeStaticOk;
  PrevOverlay := Overlay;
  PrevInMenu  := InMenu;
  if PerfOn and PerfPhases then begin t0 := PitTicks; p0 := t0; end;

  sig := LongInt(Ord(InMenu)) + LongInt(Ord(InMenuBar)) * 2 + LongInt(MenuSel) * 4;
  if ForceChrome or (sig <> LastMenuSig) then
  begin DrawMenuBar; LastMenuSig := sig; end;

  if ForceChrome or (CurFile <> LastTitleFile) then
  begin DrawTitleBar; LastTitleFile := CurFile; end;

  if PerfOn and PerfPhases then t1 := PitTicks;
  DrawTextArea;
  if PerfOn and PerfPhases then t2 := PitTicks;

  if ForceChrome then
  begin DrawFrame; DrawBottomBorder; ChromeStaticOk := True; end;

  if ForceChrome or (VScroll <> LastVSRow) or (Length(Lines) <> LastVSCount) then
  begin DrawVScrollBar; LastVSRow := VScroll; LastVSCount := Length(Lines); end;

  m := MaxLineLen;
  if ForceChrome or (HScroll <> LastHSRow) or (m <> LastHSMax) then
  begin DrawHScrollBar; LastHSRow := HScroll; LastHSMax := m; end;

  if ForceChrome or PerfOn or (CurLine <> LastStLine) or (CurCol <> LastStCol) or
     (MenuItem <> LastStItem) or (InMenuBar <> LastStBar) or
     (InMenu <> LastStMenu) or (StatusMsg <> LastStMsg) then
  begin
    DrawStatusBar;
    LastStLine := CurLine; LastStCol := CurCol; LastStItem := MenuItem;
    LastStBar := InMenuBar; LastStMenu := InMenu; LastStMsg := StatusMsg;
  end;

  if InMenu then
    DrawPopdown;
  if InBrowser then
    DrawBrowser;
  if InHelp then
    DrawHelp;
  if InAbout then
    DrawAbout;
  if PerfOn and PerfPhases then t3 := PitTicks;
  FlushVideo;
  { position hardware cursor - only when the position actually changed
    (saves an INT 10h per keystroke on the 8088) }
  if InBrowser then
  begin
    if BFocus = 0 then
    begin
      c := 23 + Length(BName);
      if c > 68 then c := 68;
      r := 6;
    end
    else
    begin c := 1; r := STATUS_ROW; end;
  end
  else if (InHelp or InAbout or InMenuBar) then
  begin c := 1; r := STATUS_ROW; end
  else
  begin
    { cursor cell counts CHARACTERS (UTF-8), not bytes, from the first
      visible character to the cursor }
    line := Lines[CurLine];
    b := HScroll + 1;
    while (b > 1) and (b <= Length(line)) and IsCont(Ord(line[b])) do Dec(b);
    c := EDIT_LEFT + (CharCount(line, CurCol) - CharCount(line, b - 1));
    r := EDIT_TOP + (CurLine - VScroll);
    if c < EDIT_LEFT then c := EDIT_LEFT;
    if c > EDIT_RIGHT then c := EDIT_RIGHT;
    if r < EDIT_TOP then r := EDIT_TOP;
    if r > EDIT_BOTTOM then r := EDIT_BOTTOM;
  end;
  if (c <> LastCurC) or (r <> LastCurR) then
  begin
    SetCursor(c, r);
    LastCurC := c;
    LastCurR := r;
  end;
  if PerfOn and PerfPhases then
  begin
    t4         := PitTicks;
    PerfTA     := TicksBetween(t1, t2);   { text rows                     }
    PerfChrome := TicksBetween(t2, t3);   { borders, scrollbars, popups   }
    PerfFlush  := TicksBetween(t3, t4);   { video diff + writes           }
    PerfFrame  := TicksBetween(t0, t4);   { whole RenderAll               }
    PerfPit    := TicksBetween(p0, t4);   { same span: must equal PerfFrame }
  end;
end;

{ /P only: times whole render paths over many iterations with the BIOS tick
  word (0040:6C) - the only clock on this BIOS that provably advances (INT 1Ah
  returns 0 here, and the PIT latch read gave internally inconsistent phase
  numbers). Results are tenths of a millisecond per iteration, shown in the
  status line as tp (typing path) / fu (full repaint). A few seconds on an
  8 MHz 8088; that delay IS the measurement. }
procedure RunBench;
var i: Integer; j: LongInt; t0, dt: LongInt;
begin
  { The measurement must be of the SHIPPING path: PerfOn itself forces the
    status line to redraw every frame and the perf readout builds ~60 strings,
    which is why build 11/12 measured 170 ms for a keystroke. Off during the
    benches, back on to display them. }
  PerfOn := False;
  PerfPhases := False;
  { CPU baseline: 50,000 adds. The loop as compiled is 21 instructions /
    60 bytes and FETCH-bound (60 x 4 = 240 clocks/iteration on the 8088), so
    50,000 iterations is ~12M clocks = ~2,514 ms at 4.77 MHz. Measured
    3,789.8 ms on the 8088 @ 4.77 MHz VM (362 clocks/iter; refresh DMA steals
    plus queue re-init on the taken jump). A previous "~125 ms on a real 8 MHz
    8088" note here disagreed with the other one and was wrong by ~20x. }
  t0 := BiosTicks;
  CpuSink := 0;
  for j := 1 to 50000 do CpuSink := CpuSink + j;
  dt := BiosTicks - t0;
  BenchCpu := TicksToMs10Per(dt, 1);
  { 1. the typing path: one text row dirty + dirty-row flush + chrome checks }
  t0 := BiosTicks;
  for i := 1 to 150 do
  begin
    if CurLine < Length(LineDirty) then LineDirty[CurLine] := True;
    RenderAll;
  end;
  dt := BiosTicks - t0;
  BenchType := TicksToMs10Per(dt, 150);
  { 2. every visible row rebuilt (scroll / file-load path) }
  t0 := BiosTicks;
  for i := 1 to 40 do
  begin
    MarkAllDirty;
    RenderAll;
  end;
  dt := BiosTicks - t0;
  BenchText := TicksToMs10Per(dt, 40);
  { 3. chrome only: menu bar, title, frame, borders, both scrollbars, status }
  t0 := BiosTicks;
  for i := 1 to 60 do
  begin
    ChromeStaticOk := False;
    RenderAll;
  end;
  dt := BiosTicks - t0;
  BenchChrome := TicksToMs10Per(dt, 60);
  { 4. pure video write: all 2000 cells pushed to the adapter, no drawing }
  t0 := BiosTicks;
  for i := 1 to 40 do
  begin
    FullRedraw := True;
    FlushVideo;
  end;
  dt := BiosTicks - t0;
  BenchFlush := TicksToMs10Per(dt, 40);
  { 5. worst case: rebuild everything AND force-write everything }
  t0 := BiosTicks;
  for i := 1 to 30 do
  begin
    FullRedraw := True;
    MarkAllDirty;
    RenderAll;
  end;
  dt := BiosTicks - t0;
  BenchFull := TicksToMs10Per(dt, 30);
  { 6. idle frame: nothing dirty anywhere (should be ~0 since build 11) }
  t0 := BiosTicks;
  for i := 1 to 400 do RenderAll;
  dt := BiosTicks - t0;
  BenchIdle := TicksToMs10Per(dt, 400);

  PerfOn := True;
  PerfPhases := True;
  { leave the screen in a known-good state }
  FullRedraw := True;
  MarkAllDirty;
  RenderAll;
end;

{ ============================ actions ============================ }
function MenuHotKey(sel, idx: Integer): Char;
begin
  if sel = 0 then
    Result := FileHots[idx]
  else
    Result := HelpHots[idx];
end;

procedure HandleEsc; forward;
procedure ExecuteMenuItem; forward;

{ Alt+letter can arrive in two BIOS encodings:
  AT+ class : printable char + Alt bit in KeyFlags (0040:0017 bit 3)
  PC/XT class and DOSBox: null char + the letter's scan code, no Alt bit
  (probed in the test DOSBox: Alt+F -> AL=0 AH=$21, and CH read 0 there - but
   that CH=0 was meaningless, not evidence: INT 16h preserves CX and KeyFlags
   was wrongly sourced from CX until 2026-12-02, so it was 0 on every machine.)
  Bare Alt arrives as (0,$0F) on AT-class BIOSes; on PC/XT it is invisible
  (F10 remains the fallback there). }
function LetterFromScan(s: Byte): Char;
begin
  case s of
    $10: Result := 'Q'; $11: Result := 'W'; $12: Result := 'E'; $13: Result := 'R';
    $14: Result := 'T'; $15: Result := 'Y'; $16: Result := 'U'; $17: Result := 'I';
    $18: Result := 'O'; $19: Result := 'P';
    $1E: Result := 'A'; $1F: Result := 'S'; $20: Result := 'D'; $21: Result := 'F';
    $22: Result := 'G'; $23: Result := 'H'; $24: Result := 'J'; $25: Result := 'K';
    $26: Result := 'L';
    $2C: Result := 'Z'; $2D: Result := 'X'; $2E: Result := 'C'; $2F: Result := 'V';
    $30: Result := 'B'; $31: Result := 'N'; $32: Result := 'M';
  else Result := #0;
  end;
end;

{ EDIT-style Alt+letter from the editor: Alt+F/Alt+H open a menu;
  Alt+<File hotkey> executes that item directly. }
procedure DoAltLetter(c: Char);
var
  i: Integer;
begin
  case UpCase(c) of
    'F': begin InMenu := True; MenuSel := 0; MenuItem := 0; end;
    'H': begin InMenu := True; MenuSel := 1; MenuItem := 0; end;
  else
    for i := 0 to High(FileHots) do
      if UpCase(c) = FileHots[i] then
      begin
        MenuSel  := 0;
        MenuItem := i;
        ExecuteMenuItem;
        Break;
      end;
  end;
end;

{ Alt+letter while the menu bar is active: F/H switch menus, other
  letters execute the matching hotkey in the current menu. }
procedure DoMenuAltLetter(c: Char);
var
  i, n: Integer;
begin
  if MenuSel = 0 then n := 6 else n := 2;
  if UpCase(c) = 'F' then
  begin MenuSel := 0; MenuItem := 0; end
  else if UpCase(c) = 'H' then
  begin MenuSel := 1; MenuItem := 0; end
  else
    for i := 0 to n-1 do
      if UpCase(c) = MenuHotKey(MenuSel, i) then
      begin
        MenuItem := i;
        ExecuteMenuItem;
        Break;
      end;
end;

procedure ExecuteMenuItem;
begin
  InMenu := False;
  InMenuBar := False;
  StatusMsg := '';
  if MenuSel = 0 then
  begin
    case MenuItem of
      0: NewDoc;
      1: BeginBrowser(1);
      2: DoSave;
      3: BeginBrowser(2);
      4: DoExport;
      5: HandleEsc;
    end;
  end
  else
  begin
    case MenuItem of
      0: InHelp  := True;
      1: InAbout := True;
    end;
  end;
end;

function ConfirmExit: Char;
begin
  FillRect(25, 10, 55, 14, 32, AT_INV);
  DrawBox(25, 10, 55, 14, AT_INV);
  PutStr(28, 11, 'Save changes?', AT_INV);
  PutStr(30, 13, '< Y >  < N >  < C >', AT_INV);
  FlushVideo;
  repeat
    NextKey;
    if IsExtKey then
    begin
      if KeyScan = $01 then begin Result := 'C'; Exit; end;
    end
    else
    begin
      case UpCase(KeyCh) of
        'Y': begin Result := 'Y'; Exit; end;
        'N': begin Result := 'N'; Exit; end;
        'C': begin Result := 'C'; Exit; end;
      end;
    end;
  until False;
end;

procedure ExitApp;
begin
  RemoveBreakGuard;
  { Restore the original video mode, then clear the screen with a visible
    attribute ($07) so the BIOS prints the C:\> prompt visibly. }
  HideCursor;
  SetVideoMode(OrigMode);
  case OrigMode of
    6, 7, 8: IsMono := True;
  else IsMono := False;
  end;
  ClearShadow($07);
  FlushVideo;
  SetCursor(1, 1);
  ShowCursor;
  Halt;
end;

procedure HandleEsc;
var answer: Char;
begin
  if not Modified then
  begin
    ExitApp;
    Exit;
  end;
  answer := ConfirmExit;
  if answer = 'Y' then
  begin
    if CurFile = '' then
      BeginBrowser(2)
    else
    begin
      { A failed save must NOT quit. The user chose "save then exit"; if the
        write failed and we exit anyway the document is gone and nothing ever
        said so - silent data loss, on the one path that exists to protect an
        unsaved buffer. Stay in the editor with the reason on the status line,
        so they can free space, save somewhere else, or quit and discard
        deliberately. }
      if SaveFile(CurFile) then
        ExitApp
      else
        StatusMsg := FileFailMsg('Save failed - still in editor');
    end;
  end
  else if answer = 'N' then
    ExitApp;
end;

procedure HandleEditKey;
var
  c: Char;
begin
  if IsExtKey then
  begin
    case KeyScan of
      $48: MoveUp;
      $50: MoveDown;
      $4B: MoveLeft;
      $4D: MoveRight;
      $47: MoveHome;
      $4F: MoveEnd;
      $49: MovePgUp;
      $51: MovePgDn;
      $53: DoDelete;
      $44: begin InMenuBar := True; MenuSel := 0; end;  { F10 }
      KEY_ALTARM: begin InMenuBar := True; MenuSel := 0; end;  { bare Alt (EDIT) }
      $3B: InHelp := True;
    else
      { Alt+letter as null-char + letter-scan (PC/XT BIOS, DOSBox) }
      c := LetterFromScan(KeyScan);
      if c <> #0 then DoAltLetter(c);
    end;
  end
  else if AltHeld then
  begin
    { Alt+letter as printable char + Alt flag (AT-class BIOS) }
    if (KeyCh >= #32) and (KeyCh <= #126) then
      DoAltLetter(KeyCh);
  end
  else
  begin
    case KeyCh of
      #$1B: HandleEsc;        { Esc: DOS returns AL=$1B, not #1 }
      #13: InsertNewline;
      #8:  DoBackspace;
      #9:  InsertChar('    ');
    else
      if (KeyCh >= #32) and (KeyCh <> #127) then
      begin
        if KeyCh < #128 then InsertChar(KeyCh)
        else InsertChar(OemToUtf8(Ord(KeyCh)));  { CP437 extended key -> UTF-8 }
      end;
    end;
  end;
end;

procedure HandleMenuKey;
var
  numItems: Integer;
  i: Integer;
  c: Char;
begin
  if MenuSel = 0 then numItems := 6 else numItems := 2;
  if IsExtKey then
  begin
    case KeyScan of
      $48: begin Dec(MenuItem); if MenuItem < 0 then MenuItem := numItems-1; end;
      $50: begin Inc(MenuItem); if MenuItem >= numItems then MenuItem := 0; end;
      $4B: begin Dec(MenuSel); if MenuSel < 0 then MenuSel := 1; MenuItem := 0; end;
      $4D: begin Inc(MenuSel); if MenuSel > 1 then MenuSel := 0; MenuItem := 0; end;
      $44, KEY_ALTARM: begin InMenu := False; InMenuBar := True; end;  { Alt / F10: back to the bar }
    else
      begin
        c := LetterFromScan(KeyScan);
        if c <> #0 then DoMenuAltLetter(c);
      end;
    end;
  end
  else
  begin
    case KeyCh of
      #$1B: begin InMenu := False; InMenuBar := True; end;  { Esc: back to the menu bar, EDIT-style }
      #13: ExecuteMenuItem;   { Enter }
    else
      if (KeyCh >= #32) and (KeyCh <= #126) then
      begin
        if AltHeld then
          DoMenuAltLetter(KeyCh)  { AT-class Alt+letter }
        else
          for i := 0 to numItems-1 do
            if UpCase(KeyCh) = MenuHotKey(MenuSel, i) then
            begin
              MenuItem := i;
              ExecuteMenuItem;
              Break;
            end;
      end;
    end;
  end;
end;

{ Menu bar active, no dropdown (EDIT's Alt state): Left/Right move between
  menus, Down/Enter opens the highlighted menu, Esc/F10/Alt leaves the bar,
  Alt+letter opens or executes as usual. } 
procedure HandleMenuBarKey;
var c: Char;
begin
  if IsExtKey then
  begin
    case KeyScan of
      $4B: begin Dec(MenuSel); if MenuSel < 0 then MenuSel := 1; end;
      $4D: begin Inc(MenuSel); if MenuSel > 1 then MenuSel := 0; end;
      $48, $50: begin InMenu := True; MenuItem := 0; end;  { Up/Down opens }
      $44, KEY_ALTARM: InMenuBar := False;   { bare Alt / F10 toggles the bar off }
      $3B: begin InMenuBar := False; InHelp := True; end;
    else
      begin
        c := LetterFromScan(KeyScan);
        if c <> #0 then DoAltLetter(c);   { Alt+letter from the bar }
      end;
    end;
  end
  else if AltHeld and (KeyCh >= #32) and (KeyCh <= #126) then
    DoAltLetter(KeyCh)   { AT-class Alt+letter }
  else
    case KeyCh of
      #$1B: InMenuBar := False;
      #13:  begin InMenu := True; MenuItem := 0; end;   { Enter opens }
    end;
end;

procedure HandleBrowserKey;
begin
  if IsExtKey then
  begin
    case KeyScan of
      $48: BrowserUp;
      $50: BrowserDown;
    end;
  end
  else
  begin
    case KeyCh of
      #$1B: CloseBrowser(False); { Esc: DOS returns AL=$1B, not #1 }
      #8:  if (BFocus = 0) and (Length(BName) > 0) then
             SetLength(BName, Length(BName)-1);  { Backspace }
      #9:  if (KeyFlags and $03) <> 0 then BrowserPrevFocus
           else BrowserNextFocus; { Tab / Shift+Tab: shift = bits 1+0 ($03) }
      #13: BrowserEnter;          { Enter }
    else
      if BFocus = 0 then
      begin
        if AltHeld then Exit;  { Alt combos must not type into the name field }
        if (KeyCh >= #32) and (KeyCh <= #126) then
          BName := BName + KeyCh;
      end
      else if (KeyCh >= #32) and (KeyCh <= #126) then
      begin
        case UpCase(KeyCh) of
          'O': CloseBrowser(True);
          'C': CloseBrowser(False);
        end;
      end;
    end;
  end;
end;

procedure HandleDialogKey;
begin
  { any key closes help/about }
  InHelp  := False;
  InAbout := False;
end;

{ ============================ main ============================ }

var
  i: Integer;
  r: Integer;
  BootTicks: LongInt;
  IsFileArg: Boolean;
begin
  { First act of the program: start the boot timer, using the BIOS tick word
    (54.9 ms resolution - INT 1Ah does not work on this BIOS). Everything the
    user perceives as "the app takes forever to start" that is NOT the floppy
    read (which happens before we get control) is measured here: RTL init,
    InitVideo probes, the first full paint. Shown with /P. }
  BootTicks := BiosTicks;
  { Video override switches: MARKIT [/M | /C] [/P] [FILE]
    /M force mono mode 7, /C force color mode 3 - escape hatch for adapters
    the INT 11h equipment bits misclassify (CGA+mono combo cards etc.).
    /P perf overlay: per-frame PIT timing in the status line + boot time. }
  for i := 1 to ParamCount do
    if (ParamStr(i) = '/M') or (ParamStr(i) = '/m') then
      ParamForceMono := True
    else if (ParamStr(i) = '/C') or (ParamStr(i) = '/c') then
      ParamForceColor := True
    else if (ParamStr(i) = '/P') or (ParamStr(i) = '/p') then
      PerfOn := True
    else if (ParamStr(i) = '/B') or (ParamStr(i) = '/b') then
      ParamBench := True;
  PerfPhases := True;   { live phase timing on; RunBench turns it off itself }
  LastVScroll := -1;
  LastHScroll := -1;
  LastCurC := -1;
  LastCurR := -1;
  AltLastDown := False;
  AltWasHeld := False;
  AltSeen := 0;
  MaxLenCache := -1;   { -1 = longest line not yet measured }
  MaxLenRev   := -1;
  EditIdx     := -1;
  EditOldLen  := 0;
  { first frame: nothing has been drawn and everything must be }
  for i := 1 to ROWS do RowDirty[i] := True;
  DirtyAny := True;
  ChromeStaticOk := False;
  LastMenuSig := -1; LastVSRow := -1; LastVSCount := -1;
  LastHSRow := -1;   LastHSMax := -1;
  LastStLine := -1;  LastStCol := -1; LastStItem := -1;
  InitVideo;
  InstallBreakGuard;
  ShowCursor;   { once; RenderAll only repositions, never re-shows }
  NewDoc;
  RenderAll;
  { Open a file given on the command line: first non-switch parameter }
  for i := 1 to ParamCount do
  begin
    IsFileArg := not ((ParamStr(i) = '/M') or (ParamStr(i) = '/m') or
                      (ParamStr(i) = '/C') or (ParamStr(i) = '/c') or
                      (ParamStr(i) = '/P') or (ParamStr(i) = '/p') or
                      (ParamStr(i) = '/B') or (ParamStr(i) = '/b'));
    if IsFileArg then
    begin
      LoadFile(ParamStr(i));
      Break;
    end;
  end;
  if PerfOn then
  begin
    BootMs := TicksToMs10Per(BiosTicks - BootTicks, 1);
    StatusMsg := 'boot ' + TenthStr(BootMs);
    StatusMsg := StatusMsg + 'ms';
    RenderAll;
    if ParamBench then RunBench;  { /B only: takes ~a minute on an 8088 }
  end;
  repeat
    NextKey;
    if InBrowser then
    begin
      HandleBrowserKey;
      if not InBrowser and BResultOk then
      begin
        case BrowserMode of
          1: LoadFile(BResult);
          2: begin
               if SaveFile(BResult) then StatusMsg := 'Saved'
               else StatusMsg := FileFailMsg('Save failed');
             end;
          3: begin
               if ExportHtml(BResult) then
                 StatusMsg := 'Exported ' + ExtractFileName(BResult)
               else
                 StatusMsg := ExportFailMsg;
             end;
        end;
      end;
    end
    else if InHelp or InAbout then
      HandleDialogKey
    else if InMenu then
      HandleMenuKey
    else if InMenuBar then
      HandleMenuBarKey
    else
      HandleEditKey;
    UpdateScroll;
    RenderAll;
  until False;
end.
