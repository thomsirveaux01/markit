{ 8 KB stack: the deepest measured path (load + export) uses 1,404 B. Set in source so a
  build cannot silently forget it; re-measure on a deeply nested document before lowering it. }
{$M $2000,$0}
program markit;
{ Time to Mark It! - DOS TUI front-end (clean-room, MIT): direct-video shadow-buffer
  renderer, EDIT-style chrome, HTML export via unit cmark. ASCII source; CP437 glyphs are #$xx. }
{$mode objfpc}{$H+}
{ HUGECODE: the i8086 linker caps ONE pascal module's code at 64 KB even in the
  LARGE model (fpc-dos skill, FPCWIKI DOS); this program is over that, so each
  procedure gets its own segment. Cost: a segment switch on every intra-unit call.
  Measured (`/P /B`, normalised by the CPU baseline): no measurable regression --
  per-keystroke render sits at the ~0.1 ms container floor either way. }
{$HUGECODE on}

uses Dos, cmark, cmarkutil, undotape, mdspan;

{ [RBIL] = Ralf Brown's Interrupt List, https://fd.lod.bz/rbil/ }

const
  { APP_BUILD moves only on a deploy (rules.md), never for a test build. }
  APP_VERSION = 'v0.8.1a';
  APP_BUILD   = 52;

  COLS    = 80;
  MAXROWS = 50;   { F7: static video buffers are sized to the tallest mode (80x50) }
  CELLS   = COLS * MAXROWS;
  ROWVALS: array[0..2] of Byte = (25, 43, 50);  { F7: the row choices, index 0..2 }

  { EDIT frame, measured off MS-DOS EDIT 6.22's screen cells: 1 menu, 2 top border,
    3..23 text, 24 h-scrollbar, 25 status. EDIT draws NO bottom border row and NO
    right border column -- the text runs straight into the scrollbar, which is what
    buys the extra row and column (21 x 78 where the bordered frame fitted 20 x 77).
    F7: the three bottom rows are DERIVED from the live ScreenRows (25/43/50) by
    SetupLayout -- STATUS_ROW=ScreenRows, HSCROLL_ROW=ScreenRows-1,
    EDIT_BOTTOM=ScreenRows-2 -- so the text area grows with the mode; MENU_ROW,
    TITLE_ROW and EDIT_TOP stay fixed at the top. }
  MENU_ROW    = 1;
  TITLE_ROW   = 2;
  EDIT_TOP    = 3;
  VSCROLL_COL = 80;
  FRAME_LCOL  = 1;
  FRAME_RCOL  = 79;   { last text column, and the last dash of the top border }
  EDIT_LEFT   = 2;
  EDIT_RIGHT  = 79;

  { List boxes draw their entries BETWEEN the borders; both lists outgrow the box, so each
    keeps a scroll offset into it. }
  BROW_TOP = 11;
  BROWS    = 7;

  { Tabs flyout width: ONE constant, because DrawTabFlyout paints the box and
     HandleMousePopdown has to hit-test exactly that box. }
  TAB_FLY_W = 14;

  { Default CP437 cells per TAB stop: 8 = the EDIT/terminal convention, measured on
    EDIT.COM (a TAB at col 1 lands the caret on col 9). CommonMark 0.31.2 s2.2 measures
    4 and CSS defaults to 8, so the width is a run-time setting, not a constant. The
    pick list includes 6, so the maths is a modulo, never an AND against stop-1. }
  TAB_STOP_DEFAULT = 8;

  { F1 soft wrap: the row map's coarse index stores one prefix sum per this many
    lines, so a mid-document edit touches only the coarse entries from its own chunk
    on -- never a full prefix recompute (the Batch 6b failure mode). 16 keeps the
    LineAt scan short and the coarse table at 2,048 entries x 4 B. }
  RM_CHUNK = 16;

  { Attribute bytes are never constants: RefreshTheme derives each from a per-surface
    ink pair, so a theme colours body, chrome, dialogs and status bar independently.
    No derivation ever sets bit 7, so no theme can make CGA/EGA/VGA blink. }

  { F3 role designs (user decisions 2026-12-07; per-theme expansion user
    2026-12-16): the final attribute per span role, per THEME, consumed through
    aRole (RefreshTheme is the only producer). RA_BODY = "use the body ink
    (aBody)" -- a sentinel RefreshTheme substitutes, never emitted. Rules
    inherited from the theme table: no entry may be $01 (never-underline) and
    none sets bit 7 (never-blink). An entry is a FULL attribute byte, so a
    field theme's rows carry that theme's bg nibble -- a bg-0 byte on a field
    page punches a black hole. Shared scheme: markers/plumbing (marker, link
    dest, html) sit quiet at fg 8; emphasis never shares a colour with another
    role; a field that cannot fit five hues lets code+links share one. Dark
    brightens tagged content to $0F (MDA has no dim below mid ink on a dark
    field); Terminal copies that MDA structure with a green-family accent
    ($0A over its $02 body -- user 2026-12-16). Order MUST match TThemes'
    table order -- same hazard as the lab mirror. Role order matches TSpanRole
    in core/mdspan.pas. }
  { Table indices, declared before RefreshTheme and DefaultThemeIndex read
    them. Named because the DEFAULT differs per display class -- those ask the
    table rather than trusting a position. }
  THEME_EDITBLUE = 0;
  THEME_DARK     = 1;

  RA_BODY = $FF;
  RoleDesign: array[0..7] of array[TSpanRole] of Byte = (
    { Edit Blue, bg $01 }
    (RA_BODY, $18, $1A, $1A, $1E, $1F, $1D, $1B, $18, $1B, $1B, $18),
    { Dark: the mono design, one bright accent, plumbing at body }
    (RA_BODY, RA_BODY, $0F, $0F, $0F, $0F, $0F, $0F, RA_BODY, $0F, $0F, RA_BODY),
    { Red, bg $04: code+links share cyan; emph green }
    (RA_BODY, $48, $4B, $4B, $4E, $4F, $4A, $4B, $48, $4B, $4B, $48),
    { Pink, bg $05: links $09 is the approved weak pair }
    (RA_BODY, $58, $5A, $5A, $5E, $5F, $5B, $59, $58, $59, $59, $58),
    { Terminal, bg $00: MDA structure, green accent }
    (RA_BODY, RA_BODY, $0A, $0A, $0A, $0A, $0A, $0A, RA_BODY, $0A, $0A, RA_BODY),
    { Spring, bg $02: light field; code+links share dark red }
    (RA_BODY, $28, $24, $24, $2C, $2F, $2D, $24, $28, $24, $24, $28),
    { Autumn, bg $06: light field; code+links share dark red }
    (RA_BODY, $68, $64, $64, $6C, $6F, $69, $64, $68, $64, $64, $68),
    { Winter, bg $03: light field; code+links share dark red }
    (RA_BODY, $38, $34, $34, $3E, $3F, $35, $34, $38, $34, $34, $38));

  { CP437 glyphs }
  G_NW  = $DA; G_NE = $BF; G_SE = $D9; G_SW = $C0;
  G_H   = $C4; G_V  = $B3;
  G_LT  = $C3; G_RT = $B4;
  G_BLK = $FF;
  { Scrollbar arrows: EDIT's THIN arrows, measured off its video RAM ($18 up, $19
    down, $1A right, $1B left); the solid triangles $1E/$1F/$11/$10 are the submenu
    pointer -- see G_PTR. }
  G_UP  = $18; G_DN = $19; G_LF = $1B; G_RR = $1A;
  { Submenu pointer in the Options flyout: the SOLID triangle, which is a different
    sign from a scrollbar arrow (it marks "this opens", not "scroll"). }
  G_PTR = $10;
  { Checked-menu mark: CP437 $FB radical -- the code page's only checkmark glyph
    ($18 is G_UP, a thin arrow). The mark is the screenshot's mark, per user. }
  G_CHECK = $FB;
  { Track = $B0 LIGHT SHADING (the sparse half-filled checkerboard), MEASURED off
    EDIT.COM's video RAM: its bar column is $B0 with the bar's normal attr, and its
    thumb is a single SPACE carrying the INVERTED attr -- a solid cell punched out of
    the dither, exactly one row (or one column) wide, marking position rather than
    extent. $B2 DARK SHADING is far too dense to read as a recessed track, and there
    is deliberately no G_THUMB glyph: the thumb is a SPACE + inverse attr. }
  G_TRACK = $B0;

  { Synthetic key records from NextKey itself: they must be values INT 16h can
    never return, or a real key collides ($0F arrived as Shift+Tab). }
  KEY_ALTARM = $FF;   { bare Alt pressed: toggle the menu bar }
  { Mouse activity. The details ride in the Mouse* globals, filled by PollMouse;
    same rule as KEY_ALTARM - a value INT 16h can never return. }
  KEY_MOUSE  = $FE;

type
  { NOT packed: packed-record field access costs shift/mask sequences on an 8088,
    which made the 4000-cell FlushVideo diff crawl; 2 Bytes are still 2 bytes. }
  TCell = record
    Ch:   Byte;
    Attr: Byte;
  end;

  { Measured adapter class (DetectVideoKind). Theming keys on it (TTheme.onKinds);
    IsMono separately picks the video buffer. }
  TVideoKind = (vkMono, vkCga, vkEga, vkVga);
  { The adapter classes a theme may be shown on. A SET rather than a boolean or a
    table split, because the shipped rows are not one mono set plus one colour
    set: a future theme may be legal on EGA+VGA only, or mono+VGA. The two rows
    out today happen to nest (Dark everywhere, Blue colour-only), but the
    mechanism must not be what forces the next theme into a prefix. }

  { A surface is a region a theme can colour independently. }
  TSurface = (sfBody, sfChrome, sfDialog, sfStatus);

  { fg and bg are attribute NIBBLES (bits 2-0 and 6-4), not whole bytes: bit 3 is
    foreground intensity, which is a colour on the colour adapters and NOT a
    colour on mono, and bit 7 is never produced. }
  TInk = record
    fg: Byte;
    bg: Byte;
  end;

  { One theme. A theme is the whole colour answer for one adapter class: the
    user picks a NAME and every surface follows, so no combination of surfaces
    can be selected that was never designed together.

    onKinds names the adapter classes this theme may appear on. The listable set
    is whatever that set says for the measured kind -- NOT a prefix of the table
    -- so anything walking the list must go through ThemeIndexAt, never a raw
    table index.

    dim is the ink for a disabled item; dimMono is its mono variant. Mono needs
    a separate one because mono can only dim INSIDE a bright field: $78 is
    reverse video + foreground intensity, the only below-normal level MDA has,
    and it is meaningless where the theme's field is already dark -- there $08
    would be non-display, i.e. invisible text, so dimMono degrades to normal. }
  TTheme = record
    Name: string[10];
    onKinds: set of TVideoKind;
    ink: array[TSurface] of TInk;
    dim: TInk;
    dimMono: TInk;
  end;

var
  VColor: array[0..CELLS*2-1] of Byte absolute $B800:$0000;
  VMono:  array[0..CELLS*2-1] of Byte absolute $B000:$0000;
  { A text cell is char+attr = one little-endian Word, so the flush can push one
    far word store per cell; every far access reloads the segment on an 8088. }
  VColorW: array[0..CELLS-1] of Word absolute $B800:$0000;
  VMonoW:  array[0..CELLS-1] of Word absolute $B000:$0000;
  IsMono: Boolean;
  VideoKind: TVideoKind;   { measured class, set by InitVideo; drives theming }
  OrigMode: Byte;   { video mode to restore on exit }
  { F7: live text-row count (25/43/50) and the adapter's ceiling (MDA/CGA 25, EGA 43,
    VGA 50). The three bottom layout rows are derived from ScreenRows by SetupLayout.
    1..ScreenRows is the visible span; the static buffers above are sized to MAXROWS. }
  ScreenRows:    Byte;
  MaxScreenRows: Byte;
  EDIT_BOTTOM:   Byte;   { = ScreenRows - 2 }
  HSCROLL_ROW:   Byte;   { = ScreenRows - 1 }
  STATUS_ROW:    Byte;   { = ScreenRows }
  Shadow:  array[0..CELLS-1] of TCell;  { what we want on screen }
  RealBuf: array[0..CELLS-1] of TCell;  { what is actually in video memory }
  { Word aliases: the diff loop compares one Word per cell, not two fields }
  ShadowW:  array[0..CELLS-1] of Word absolute Shadow;
  RealBufW: array[0..CELLS-1] of Word absolute RealBuf;
  FullRedraw: Boolean;  { True => next FlushVideo repaints every cell }
  ParamForceMono, ParamForceColor: Boolean;  { /M /C command-line overrides }

  { The theme. SetDefaultTheme and the picker write Ink; RefreshTheme is the ONLY
    writer of the derived bytes; the drawing code only reads them. That split keeps
    a theme atomic instead of a dozen globals that can drift apart. }
  Ink: array[TSurface] of TInk;
  DimInk: TInk;
  aBody,   iBody,   bBody  : Byte;  { document text, its selection, its erase }
  aChrome, iChrome         : Byte;  { menu bar / frame / scrollbars + inverse }
  aDialog, iDialog, aDim   : Byte;  { dialogs, popups, browser; dim = disabled }
  aStatus                  : Byte;  { its own surface, by user decision }
  { Accelerator (hot) letter, per surface: a*Hot on an unselected item, i*Hot on
    the selected one. Derived in RefreshTheme like the rest -- see there. }
  aChromeHot, iChromeHot   : Byte;
  aDialogHot, iDialogHot   : Byte;
  iChord                   : Byte;  { dim Ctrl chord on the selected inverse bar }
  ThemeIndex: Integer = 0;          { index into TThemes, set by ApplyTheme }

  { ---- F3: the role layer + scan state -------------------------------------
    aRole holds the FINAL attribute byte per span role, produced ONLY by
    RefreshTheme (same producer rule as the surface bytes above). With
    HighlightOn False every entry equals aBody, so the paint walk reads
    aRole[role] unconditionally and highlighting-off costs one table read.
    HighlightEnabled is the user's on/off (Options toggle, Step 5); default
    ON per the 2026-12-07 decision. }
  aRole: array[TSpanRole] of Byte;
  HighlightOn: Boolean;             { user toggle, set by RefreshTheme }
  HighlightEnabled: Boolean = True;

  { Spans for the line being painted: one reusable heap buffer (fixed cap; a
    line that needs more spans paints plain past the cap -- graceful).
    SpanIdx is the parallel-walk cursor, reset per dirty line; spans tile the
    line, so it only ever moves forward. }
  SpanBuf: PSpan;
  SpanCap: Integer = 0;
  SpanN:   Integer = 0;
  SpanIdx: Integer = 0;

  { Fence-state cache: MdScanLine carries fenced-code state across lines (the
    one cross-line concern), so painting line k needs the state ENTERING line
    k. One TFenceState per line, heap, parallel to Lines; FenceW is the
    watermark -- entries 0..FenceW hold the state entering their line, and
    entry 0 is the default state by construction (nothing precedes line 0;
    the chain below only writes entries above the watermark). }
  FenceCache: array of TFenceState;
  FenceW: Integer = 0;

  { TLines (undotape) so a patch applies to the very same thing the tape tests drive. }
  Lines:   TLines;
  CurLine, CurCol: Integer;
  { First visible DISPLAY row with wrap on, first visible LINE with wrap off.
    LongInt: a wrapped document's row count can reach ~13.7M (32,767 lines x 420
    rows), far past the 16-bit Integer. }
  VScroll: LongInt;
  HScroll: Integer;   { inert (0) while wrap is on }
  WrapOn: Boolean = True;   { F1: display-only soft wrap (Options > Display toggle);
                               wrap-off must reproduce the pre-wrap screen exactly,
                               which is why the legacy paint path is kept. }
  { F1 row map, HEAP-ONLY (never DGROUP): worst case 2 B x 32,767 lines = 64 KB plus
    the coarse table, against ~25.8 KB DGROUP headroom. RowCnt[i] = display rows line
    i occupies; RowChunk[c] = display row where line c*RM_CHUNK starts. Maintained by
    the RM* hooks at every edit site (section below MaxLineLen); RowTotal = last row. }
  RowCnt:   array of Word;
  RowChunk: array of LongInt;
  RowTotal: LongInt;
  { F1 paragraph merge (wrap mode): a paragraph -- a run of non-blank lines, a blank
    line being its own one-line paragraph -- displays as ONE continuous text, the lines
    joined by a single space (the CommonMark soft break), so a display row can span two
    source lines. LineCol[i] = the paragraph-relative column where line i's text starts
    (0 at a paragraph start; the join space takes the column between two lines).
    RowStartCol[r] = the paragraph-relative column where display row r starts (resets to
    0 at each paragraph start). ParaStartLine[p] = the first line of paragraph p. All
    heap, all sized to the document, all rebuilt by the RM* hooks. }
  LineCol:       array of LongInt;
  RowStartCol:   array of LongInt;
  ParaStartLine: array of Word;
  Modified: Boolean;
  CurFile:  string;
  UseCRLF:  Boolean;
  InsertFinalNL: Boolean;  { Edit > Insert Final Newline On Save; off = no trailing EOL }

  TabStop:   Word = TAB_STOP_DEFAULT;  { Options > Tabs; 0 = raw tabs, no expansion }

  InMenu:    Boolean;  { dropdown open }
  InMenuBar: Boolean;  { menu bar active, no dropdown (EDIT-style Alt state) }
  MenuSel:  Integer;   { index into MenuDefs: File, Edit, Paragraph, Format, Tools, Options, Help }
  MenuItem: Integer;
  SubOpen:  Boolean;   { submenu flyout open, to the right of MenuItem }
  SubItem:  Integer;   { cursor inside that flyout -- deliberately NOT the committed
                          value, so the list can be looked over without changing it }

  InBrowser: Boolean;
  BrowserMode: Byte;   { 1 = open, 2 = save as, 3 = export html }
  BDrive:    Byte;
  BPath:     string;
  BFiles:    array of string;
  BDirs:     array of string;
  BFileSel, BDirSel: Integer;   { absolute index into BFiles/BDirs }
  BFileTop, BDirTop: Integer;   { first visible index: the lists are longer than the box }
  BFocus:    Byte;     { 0 name, 1 files, 2 dirs, 3 ok, 4 cancel, 5 help }
  BName:     string;
  BNameCaret: Integer;   { 0..Length(BName): caret column in the name field }
  BResult:   string;
  BResultOk: Boolean;
  PendingExit: Boolean;  { Exit -> Yes on an untitled doc: finish quitting after Save As }

  InHelp:  Boolean;
  InAbout: Boolean;
  InWelcome: Boolean;  { the first-open intro box (name + version + "press ESC") }

  { Editing mode (user decisions 2026-12-10): False = insert (launch default),
    True = overwrite, bare INS toggles; underscore caret in insert, full block in
    overwrite (user, 2026-12-10); OVR indicator only in overwrite; overwrite
    replaces the WHOLE char under the caret, no-op at EOL. }
  Overwrite: Boolean;
  { The prompt's own cursor shape at launch (AH=03 shape + BDA 0087 ctl bits,
    captured in InitVideo): insert reproduces it so the app caret looks like
    the command prompt on whatever adapter (user, 2026-12-17); ExitApp
    restores it. }
  PromptCurStart, PromptCurEnd, PromptCurCtl: Byte;
  { Overwrite run buffer: a contiguous overwrite run is ONE undo patch, matching
    how a typed insert run coalesces (TapeRecord only coalesces pure inserts, so
    per-char records would peel an overwritten word letter by letter). The arena
    cannot grow two strings per record, so the run is buffered here and committed
    by FlushOvRun; every op that ends or moves the run calls FlushOvRun first. }
  OvRunOn: Boolean;
  OvRunLine, OvRunCol: Integer;
  OvRunRm, OvRunIn: string;
  LineDirty:   array of Boolean;  { parallel to Lines: row must be rebuilt }
  { LineDirty is sized to Lines, so it cannot reach viewport rows BELOW the last
    line: an overlay's pixels there, or a deleted last line, would never be
    cleared. This flag blanks that tail - T34. }
  TailDirty: Boolean = True;
  { Selection: an anchor (SelLine,SelCol) plus the cursor, drawn inverse, never a copy; offsets are
    BYTES, the unit CurCol uses. SelPaint* = rows shaded on screen, which is what SelRepaint un-shades. }
  SelOn: Boolean;
  SelLine, SelCol: Integer;
  SelPainted: Boolean;
  SelPaintLo, SelPaintHi: Integer;
  { Clipboard (T33): the text exactly as SpanText writes it, #10 = a line break, so a
    block survives New/Open and pastes back through the same patch path that cut it. } 
  ClipText: string;
  { Find/replace: the fields' text and the two option flags, session-
    persistent; a selection preempts the find field. Flags default off. }
  FindText:          string;
  ReplaceText:       string;
  FindWholeWord:     Boolean;
  FindCaseSensitive: Boolean;
  LastVScroll: LongInt;   { mirrors VScroll's units (display rows when wrapped) }
  LastHScroll: Integer;
  LastCurC, LastCurR: Integer;    { hardware cursor position, -1 = unknown }
  PrevInMenu, PrevOverlay: Boolean;
  PrevMenuSel: Integer;    { popdown footprint last frame: a moving popdown must erase }
  PrevSubOpen: Boolean;

  { Video dirty rows (1-based); every Shadow writer marks its row and FlushVideo
    diffs only those. A DirtyTop..DirtyBot box spanned 23 of 25 rows per key. }
  RowDirty: array[1..MAXROWS] of Boolean;
  DirtyAny: Boolean;

  { Static chrome layers are redrawn only when their inputs change. }
  ChromeStaticOk: Boolean;   { frame + bottom border already drawn }
  LastMenuSig:    LongInt;
  LastTitleFile:  string;
  LastVSRow: LongInt;   { VScroll at last v-bar paint (display rows when wrapped) }
  LastVSCount: Integer;
  LastRowTotal: LongInt;   { RowTotal at last v-bar paint: the tail and the thumb
                              move when a line's wrap count changes, not just its
                              line count }
  LastHSRow, LastHSMax:   Integer;
  LastStLine, LastStCol, LastStItem: Integer;
  LastStBar, LastStMenu: Boolean;
  LastStSel: Boolean;   { a same-length replace moves no caret: repaint on selection state }
  LastStOvr: Boolean;   { OVR indicator state at the last status paint }
  LastStMsg: string;

  { Bare Alt: polled from the BIOS keyboard flag byte, not hooked. }
  AltLastDown: Boolean;   { edge state for the 0040:17 bit-3 watch in NextKey }
  AltWasHeld: Boolean;    { latch so AltSeen counts presses, not polls }
  AltSeen:    LongInt;    { Alt presses seen by any poll (proof the read works) }
  OldInt1B: Pointer;      { saved Ctrl-Break vector (INT 1Bh) }
  BreakGuardOn: Boolean;
  OldInt24: Pointer;      { saved critical-error vector (INT 24h) }
  CritErrGuardOn: Boolean;

  { INT 33h state. Filled only by InitMouse/PollMouse: with no driver present
    MousePresent stays False and nothing else in this section ever runs. }
  MousePresent: Boolean;
  MouseBtnCount: Byte;    { AX=0000 BX: buttons the driver reports }
  MouseWheelApi: Boolean; { AX=0011 answered 574D (CuteMouse, VMMouse, 4DOS...) }
  MouseWheelDev: Boolean; { ...and CX bit 0: a wheel is physically attached }
  MouseCellW, MouseCellH: Word;  { pixels per text cell, from AX=0026 }
  MousePX, MousePY: Word;        { raw driver pixels }
  MouseCol, MouseRow: Integer;   { 1-based screen cell under the pointer }
  MouseBtn: Byte;                { button bits as of the last poll }
  MouseEvt: Byte;                { what the last poll detected (ME_*) }
  MouseMoved: Boolean;           { pointer moved while a button was held }
  MouseWheelAcc: Integer;        { wheel ticks not yet consumed by a handler }
  MouseShown: Boolean;           { driver cursor visibility, ONE boolean }
  MouseWake: LongInt;            { /P: wake-ups delivered (proof the poll runs) }
  MousePressTick: LongInt;       { last press, for double-click detection }
  MousePressCol, MousePressRow: Integer;

  PerfOn: Boolean;
  { boot time and benchmark results, in TENTHS of a millisecond per iteration }
  BootMs: LongInt;
  BenchType, BenchFull, BenchFlush, BenchChrome, BenchText: LongInt;
  BenchCpu: LongInt;      { ms for the CPU baseline loop (VM speed check) }
  CpuSink: LongInt;       { keeps the baseline loop from being optimised out }
  ParamBench: Boolean;    { /B = run the startup benchmark (slow) }
  KeyCount: LongInt;      { keystrokes consumed by NextKey }
  TelTick: LongInt;       { last BIOS tick the /P telemetry line was redrawn on }

  DocRev:      LongInt;   { bumped by every mutation of Lines[] }
  MaxLenRev:   LongInt;   { revision MaxLenCache was computed at }
  MaxLenCache: Integer;   { -1 = unknown, must rescan }
  { Last edited line and its previous length, so MaxLineLen can keep the cached
    maximum instead of rescanning per keystroke (-1 = unknown => rescan). }
  EditIdx:     Integer;
  EditOldLen:  Integer;

  StatusMsg: string;
  KeyCh:   Char;
  KeyScan: Byte;
  KeyFlags: Byte;   { BIOS shift/Ctrl/Alt flag byte (0040:0017) at keystroke time:
                        bit0 right shift, bit1 left shift, bit2 Ctrl, bit3 Alt }
  ExportErrKind: Byte;    { which EXP_* below describes the last failure }
  ExportErrCode: Integer; { raw IOResult code, when the failure was an I/O error }
  FileErrKind: Byte;    { why the last Open/Save failed - one of the FIO_* below }
  FileErrCode: Integer; { raw IOResult code, when the failure was an I/O error }

type
  { One row per top-level menu. Items live in the flat MenuTxt/MenuDescs/MenuHot tables at
    Start..Start+Count-1, so a new menu is table data, not another selector chain. Read these
    fields in place -- never copy the record, it owns a managed string. }
  TMenuDef = record
    Title: string;       { bar caption }
    Start: Integer;      { first item in the flat tables }
    Count: Integer;
    Width: Integer;      { popdown width in columns }
    RightAlign: Boolean; { pinned to the right edge of the bar (Help) }
  end;

const
  { Bar order is the user's: File Edit Paragraph Format Tools Options Help. A menu
    LETTER beats an item hotkey (Format opens on Alt+M; Alt+F is File's). }
  MENU_FILE = 0; MENU_EDIT = 1; MENU_PARAGRAPH = 2; MENU_FORMAT = 3;
  MENU_TOOLS = 4; MENU_OPTIONS = 5; MENU_HELP = 6;

  { Widths carry the right-aligned Ctrl chord (6 cols) with a 1-col gap on each side:
    an item WITH a chord needs label <= Width-11. File 25 (Export HTML... + Ctrl+E),
    Paragraph 26 (Increase Heading Level, the longest chordless label),
    Format 23 (Clear Format + Ctrl+\\). } 
  MenuDefs: array[0..6] of TMenuDef = (
    (Title: 'File';      Start: 0;  Count: 8;  Width: 25; RightAlign: False),
    (Title: 'Edit';      Start: 8;  Count: 11; Width: 32; RightAlign: False),
    (Title: 'Paragraph'; Start: 19; Count: 18; Width: 26; RightAlign: False),
    (Title: 'Format';    Start: 37; Count: 10; Width: 23; RightAlign: False),
    (Title: 'Tools';     Start: 47; Count: 1;  Width: 14; RightAlign: False),
    (Title: 'Options';   Start: 48; Count: 6;  Width: 28; RightAlign: False),
    (Title: 'Help';      Start: 54; Count: 2;  Width: 18; RightAlign: True));

  { The Alt letter each menu answers to -- the letter DrawMenuBar highlights. It
    must name the letter that ACTUALLY opens the menu (DoAltLetter): Format is M,
    not F, because Alt+F is File's. } 
  MenuLetter: array[0..6] of Char = ('F','E','P','M','T','O','H');

  { A DIVIDER is a menu row whose MenuTxt entry is the EMPTY STRING. It is a row in
    every sense -- it occupies a line and counts toward Count -- but it is never
    selectable, never fires, has no hotkey and no description. MenuIsDivider is the
    ONLY test for one; navigation skips it, DrawPopdown paints G_H across the row
    instead of a label, and MenuIsEnabled reports False so ExecuteMenuItem no-ops.
    Adding one is table data: insert an '' entry and bump that menu's Count. }
  MenuTxt: array[0..55] of string =
    ('New', 'Open...', 'Save', 'Save As...', '', 'Export HTML...', '', 'Exit',
     'Undo', 'Redo', '', 'Cut', 'Copy', 'Paste', '',
     'Find', 'Find and replace', '',
     'Line Endings',
     'Heading 1', 'Heading 2', 'Heading 3', 'Heading 4', 'Heading 5', 'Heading 6',
     'Increase Heading Level', 'Decrease Heading Level', 'Paragraph', '',
     'Quote', '',
     'Ordered List', 'Unordered List', 'Task List', 'List Indent', '',
     'Horizontal Line',
     'Strong', 'Emphasis', 'Underline', 'Strikethrough', 'Code', '',
     'Hyperlink', 'Insert Image', '', 'Clear Format',
     'Spell Check',
     'Display', 'Tabs', 'Wrap', 'Syntax highlighting', '', 'Save Settings',
     'Help', 'About...');
  MenuDescs: array[0..55] of string =
    ('Removes currently loaded file from memory',
     'Opens an existing file',
     'Saves the current file',
     'Saves the current file under a new name',
     '',
     'Exports the document as an HTML file',
     '',
     'Exits the program',
     'Undoes the last change',
     'Redoes the last undone change',
     '',
     'Deletes the selection and places it on the clipboard',
     'Copies the selection to the clipboard',
     'Inserts the clipboard at the cursor',
     '',
     'Finds the next occurrence of the text',
     'Finds and replaces occurrences of the text',
     '',
     'Sets the line-ending and final-newline save options',
     'Formats the line as a level 1 heading',
     'Formats the line as a level 2 heading',
     'Formats the line as a level 3 heading',
     'Formats the line as a level 4 heading',
     'Formats the line as a level 5 heading',
     'Formats the line as a level 6 heading',
     'Raises the heading level of the line',
     'Lowers the heading level of the line',
     'Formats the line as plain paragraph text',
     '',
     'Toggles a block quote on the selected lines',
     '',
     'Toggles an ordered list on the selected lines',
     'Toggles a bulleted list on the selected lines',
     'Toggles a task list on the selected lines',
     'Indents or outdents the list item',
     '',
     'Inserts a horizontal rule',
     'Toggles bold on the selection',
     'Toggles italics on the selection',
     'Toggles underline on the selection',
     'Toggles strikethrough on the selection',
     'Toggles inline code on the selection',
     '',
     'Turns the selection into a hyperlink',
     'Inserts an image tag',
     '',
     'Removes inline formatting from the selection',
     'Checks the document for spelling',
     'Chooses the color theme applied to the whole display',
     'Sets the tab stop used to display and insert tabs',
     'Turns word wrap on or off',
     'Turns syntax highlighting on or off',
     '',
     'Saves the remembered settings to MARKIT.INI',
     'Shows the help screen',
     'About this program');
  { Accelerators (the MS-Edit highlighted letter) are scoped to their own menu, so a
    letter may repeat across menus (T is Cut/Task/Strikethrough/Tabs) -- only the menu
    LETTERS are global. #0 = none. }
  MenuHot: array[0..55] of Char =
    ('N','O','S','A', #0,'E', #0,'X',
     'U','E', #0,'T','C','V', #0,'F','R', #0, 'L',
     '1','2','3','4','5','6', 'I','D','P', #0,
     'Q', #0,
     'O','U','T','L', #0,
     'H',
     'S','E','U','T','C', #0,
     'H','I', #0,'F',
     #0,
     'D','T','W', #0, #0,'S',
     'H','A');
  { The control chord each item actually binds, for the key handler. #0 = none; the
    popdown prints it right-aligned ("Ctrl+S" form). Increase/Decrease Heading and
    List Indent/Outdent have no chord: Ctrl+Plus collapses to $1D and Ctrl+[ is the
    Esc byte ($1B), both unbindable. }
  MenuChord: array[0..55] of Char =
    ('N','O','S',#0, #0,'E', #0,#0,
     'Z','Y', #0,'X','C','V', #0,'F',#0, #0,#0,
     #0,#0,#0,#0,#0,#0, #0,#0,#0, #0,
     #0, #0,
     #0,#0,#0,#0, #0,
     #0,
     'B','I','U',#0,#0, #0,
     'K',#0, #0,'\',
     #0,
     #0,#0,#0,#0, #0, #0,
     #0,#0);
  { FreeDOS Edit's list: raw tabs, then four widths. Name and value in one string so
    the flyout is one PutStr per row. 0 means no expansion: the tab draws as one cell
    holding the CP437 tab glyph, exactly as FreeDOS Edit shows it. }
  TabPick:      array[0..4] of Word   = (0, 2, 4, 6, 8);
  TabPickNames: array[0..4] of string =
    ('raw tabs 0', 'tab size 2', 'tab size 4', 'tab size 6', 'tab size 8');

function GetVideoMode: Byte;
var reg: Registers;
begin
  { INT 10h AH=0Fh returns the real mode on every PC video BIOS including MDA;
    INT 1Ah AX=1A00 returns a display code, not a mode, and can be an IRET stub. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $0F;
  Intr($10, reg);
  Result := reg.AL;
end;

function MonoAdapter: Boolean;
var reg: Registers;
begin
  { INT 11h initial video mode is word bits 5+4 = AL and $30 ($30 mono 80x25,
    $10/$20 colour) -- AH and $30 is the game-port/unused bits, not the mode. }
  FillChar(reg, SizeOf(reg), 0);
  Intr($11, reg);
  Result := (reg.AL and $30) = $30;
end;

{ INT 10h AH=12h, **BL=10h** = "Return EGA information" (EGA and later). The
  selector is BL, NOT AL: IBM "PS/2 and PC BIOS Interface Technical Reference"
  p.2-32 and its Video Presence Test p.4-14, RBIL and Dyck/Dyck/Kliewer 2nd ed
  all agree; Epson DBIOS puts it flatly -- "subfunctions for function 12h are
  called by (BL) register values, and not (AL) register values as in other
  functions". In AL the call is unknown, the BIOS leaves the registers alone, and
  the test can only answer "no EGA": a false negative that looks exactly like a
  working test. Returns BH = video state (00 colour /3Dx/, 01 mono /3Bx/) and
  BL = installed memory (0..3). Require the POSITIVE shape plus a moved BH
  sentinel: a BIOS that destroys registers on an unsupported call could otherwise
  fake a change. **Never test AH after this call** -- the Tseng ET4000 BIOS
  v8.00n destroys it [RBIL]. monoState carries BH, the only display-class signal
  this call makes available. A system-BIOS string is never a card test:
  'IBM RUNTIME CONFIG' at F000:AA55 measured FALSE on the EGA machine. }
function EgaBiosPresent(out monoState: Boolean): Boolean;
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $12;
  reg.BL := $10;
  reg.BH := $FF;          { RBIL's own presence sentinel: must not survive }
  Intr($10, reg);
  monoState := (reg.BH = 1);
  Result := (reg.BL <= 3) and (reg.BH <> $FF);
end;

procedure WaitTick;
var t0, t: Byte; i: Integer;
begin
  { The bound is 30000, not 60000: `i` is a 16-bit signed Integer on i8086, so `i > 60000`
  can never be true. If it must exceed 32767, widen `i` to LongInt. }
  t0 := Port[$40];
  i := 0;
  repeat
    t := Port[$40];
    Inc(i);
  until (t <> t0) or (i > 30000);
end;

  { Sample a 6845 status port for ~40 ms: display-enable and retrace bits are set
    for only ~45 us per frame, so a two-sample test misses them ~99% of the time. }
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

{ Writes one row's cells that differ between Shadow and video memory; separate
  so FlushVideo can call it per dirty row. ONE Word store per changed cell. }
{ Defined with the mouse section; a paint must not happen under the driver's
  own cursor, which it draws over the top of our cells. }
procedure MouseHideNow; forward;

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
  { Write only cells that changed since the last flush (RealBuf mirrors video
    memory): full 4000-byte writes serialize against the CRT refresh on 8088. }
  if FullRedraw then
  begin
    MouseHideNow;
    { Plain element loops, NOT Move(): in the LARGE model a Move to the absolute
      $B000/$B800 arrays did not land in video memory; direct writes do. }
    if IsMono then
      for k := 0 to ScreenRows*COLS-1 do
        VMonoW[k] := ShadowW[k]
    else
      for k := 0 to ScreenRows*COLS-1 do
        VColorW[k] := ShadowW[k];
    Move(Shadow, RealBuf, SizeOf(RealBuf));  { DGROUP->DGROUP: fine }
    FullRedraw := False;
    for r := 1 to ScreenRows do RowDirty[r] := False;   { everything matches video }
    DirtyAny := False;
    Exit;
  end;
  { Per-row diff: a keystroke marks one text row + the status line, so this
    touches ~160 cells instead of the 2000 the full-screen diff walked. }
  if not DirtyAny then Exit;      { nothing changed at all: zero work }
  MouseHideNow;                   { a no-op flush must not hide the pointer }
  for r := 1 to ScreenRows do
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
  for i := 1 to ScreenRows do RowDirty[i] := True;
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

{ Adapter taxonomy: the discriminators that actually work on target
  (per-machine table: docs/harness-86box.md). INT 11h discriminates NOTHING on
  these four machines -- AH=$44 on all of them -- so MonoAdapter is kept only
  as the last-resort tie-breaker below. }

{ BDA 0040:0063 = CRTC control-port address of the adapter the BIOS drives TEXT
  to: $3B4 mono, $3D4 colour. It reports the ATTACHED DISPLAY, which is what
  mono-vs-colour actually means; a ROM signature does not tell you that, and
  this is also the field that resolves an MDA+CGA combo card correctly.
  Two BYTE reads through Mem[seg:ofs]: the colon form is the measured-good
  absolute idiom and byte context leaves Mem[] no type to infer. A typed pointer
  is NOT wrong here -- every form emits a FAR access through ES, byte-identical
  to Mem[seg:ofs] (fpc-dos known-bad 5 claimed otherwise; disproved by
  disassembly). Mem[] is kept for consistency with the other BDA reads. }
function BdaCrtcPort: Word;
var lo, hi: Byte;
begin
  lo := Mem[$0040:$0063];
  hi := Mem[$0040:$0064];
  Result := Word(lo) or (Word(hi) shl 8);
end;

{ INT 10h AX=1A00: VGA answers (AL=$1A, BX=display code <> 0); MDA/CGA/EGA have
  an IRET stub there and echo AX back unchanged, leaving AL=$00. Measured on all
  four machines. It returns a display CODE, never a mode (pc-video-adapters
  known-bad 1) -- which is exactly why it is usable here and not as a mode. }
function VgaClass: Boolean;
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $1A00;
  Intr($10, reg);
  Result := (reg.AL = $1A) and (reg.BX <> 0);
end;

{ Mono/colour from 40:63, VGA-class from AX=1A00, then AH=12h/BL=10h to split EGA
  from CGA. vkEga therefore means "EGA with a COLOUR display": a mono display
  already returned vkMono above, which is the locked "the display decides" rule.
  fallbackMono inherits whatever the existing probe chain decided when 40:63 holds
  neither known port. Deliberately does NOT touch IsMono yet -- classification
  only. }
function DetectVideoKind(fallbackMono: Boolean): TVideoKind;
var port: Word; mono, egaMono: Boolean;
begin
  port := BdaCrtcPort;
  if port = $3B4 then mono := True
  else if port = $3D4 then mono := False
  else mono := fallbackMono;
  if mono then Result := vkMono
  else if VgaClass then Result := vkVga
  else if EgaBiosPresent(egaMono) then Result := vkEga
  else Result := vkCga;
end;

function VideoKindName: String;
begin
  case VideoKind of
    vkMono: Result := 'MDA';
    vkCga:  Result := 'CGA';
    vkEga:  Result := 'EGA';
  else      Result := 'VGA';
  end;
end;

{ Theme: the only place an attribute byte is ever produced.
  aX = normal text/fill on that surface.  iX = its inverse (selection, focused
  button, frame glyphs, armed menu caption).  bX = an invisible cell on it.
  bBody is DERIVED, never a hard $00 -- a black constant left holes wherever the
  background was not black -- and PER DISPLAY CLASS, not by one formula (see
  RefreshTheme). }
{ The inverse of an ink pair: ink and field swap places.  The nibble moving
  INTO the field position has bit 7 masked off, because bit 7 of the attribute
  byte is BLINK on every adapter, never brightness (measured on the mono VM:
  $F0 and $70 are pixel-identical apart from blinking, docs/harness-86box.md).
  A theme is therefore free to use a bright ink nibble for text -- a $0F chrome
  -- without its inverse turning into a blinking $F0; the mask lands on
  $70, black ink on a lit field, which is the highlight we want anyway.  That
  makes the "nothing ever blinks" rule structural, not table discipline. }
function InvOf(const k: TInk): Byte;
begin
  Result := Byte(((k.fg and $07) shl 4) or k.bg);
end;

procedure RefreshTheme;
var
  r: TSpanRole;
  design: array[TSpanRole] of Byte;
begin
  aBody   := Byte((Ink[sfBody].bg   shl 4) or Ink[sfBody].fg);
  iBody   := InvOf(Ink[sfBody]);
  aChrome := Byte((Ink[sfChrome].bg shl 4) or Ink[sfChrome].fg);
  iChrome := InvOf(Ink[sfChrome]);
  aDialog := Byte((Ink[sfDialog].bg shl 4) or Ink[sfDialog].fg);
  iDialog := InvOf(Ink[sfDialog]);
  aStatus := Byte((Ink[sfStatus].bg shl 4) or Ink[sfStatus].fg);
  aDim    := Byte((DimInk.bg        shl 4) or DimInk.fg);

  { Accelerator letter. On the SELECTED item it sits on the inverse field: BRIGHT
    ink on that field -- the "bright on black" of the Edit screenshots -- while the
    other letters keep the plain inverse (iX) and read dim against it. One formula
    for every display class. On an UNSELECTED item: mono has no white, so the
    letter takes the Edit cell -- the same bright-on-inverse byte, which on a dark
    field IS a black cell; colour spends a bright WHITE letter on the surface
    field instead, because a black cell there is the MDA trick and reads worse.
    Checked visible on all eight shipped themes. Mono degrades on the
    selected item to the bar byte itself -- degrade to normal, never to invisible. }
  iChromeHot := Byte(((Ink[sfChrome].fg and $07) shl 4) or ((Ink[sfChrome].bg and $07) or $08));
  iDialogHot := Byte(((Ink[sfDialog].fg and $07) shl 4) or ((Ink[sfDialog].bg and $07) or $08));
  if IsMono then
  begin
    aChromeHot := iChromeHot;
    aDialogHot := iDialogHot;
  end
  else
  begin
    aChromeHot := Byte((Ink[sfChrome].bg shl 4) or $0F);
    aDialogHot := Byte((Ink[sfDialog].bg shl 4) or $0F);
  end;

  { Dimmed Ctrl chord on the SELECTED inverse bar: the dim ink on the bar's field
    (the bar's bg is the dialog ink's fg, masked to kill blink). Mono has no dim on a
    dark field, so it degrades to the normal inverse -- never invisible. The plain
    field uses aDim directly, whose bg already matches the dialog field. } 
  if IsMono then
    iChord := iDialog
  else
    iChord := Byte(((Ink[sfDialog].fg and $07) shl 4) or DimInk.fg);

  { The erase byte, paired with Ch := 32 on every write (FillRect / ClearShadow),
    so its fg nibble never renders -- spent on the hardware cursor instead: the
    adapter paints the cursor block in the cell's fg colour, so fg := bg
    camouflages the caret on every blank cell. Colour: the theme body fg, so the
    caret matches the text (a bg-derived xor nibble decoded brown on Blue).
    Mono: the field lights only when ink is $00
    (else the striped-body bug), so bright body erases to $70; dark erases to
    $07, NOT $00 -- MDA paints the cursor band in the cell fg and fg=000 is
    non-display at any intensity, so a $00 erase is a black-on-black caret
    (2026-12-17 diagnosis; $07 + Ch=32 still renders blank). Never pair bBody
    with a glyph: its fg would show. Never $F0: same field, but it blinks. }
  if IsMono then
  begin
    if Ink[sfBody].bg = 7 then bBody := $70
    else bBody := $07;
  end
  else
    bBody := Byte((Ink[sfBody].bg shl 4) or Ink[sfBody].fg);

  { F3 role layer, produced HERE -- the only producer, same rule as the
    surface bytes -- so the paint walk never computes an attribute itself.
    HighlightOn = the user toggle alone: every theme carries its own design
    (user 2026-12-16), keyed by ThemeIndex in TThemes order. Out-of-range is a
    bug, not user input -- it falls back to Dark rather than reading past the
    table. Every entry is written on every call: with the gate False all
    entries are aBody, so the paint walk needs no gate test of its own. }
  HighlightOn := HighlightEnabled;
  if HighlightOn then
  begin
    if (ThemeIndex >= 0) and (ThemeIndex <= High(RoleDesign)) then
      design := RoleDesign[ThemeIndex]
    else
      design := RoleDesign[THEME_DARK];
    for r := Low(TSpanRole) to High(TSpanRole) do
      if design[r] = RA_BODY then aRole[r] := aBody
      else aRole[r] := design[r];
  end
  else
    for r := Low(TSpanRole) to High(TSpanRole) do aRole[r] := aBody;
end;

{ MarkAllDirty lives with the document code, far below; ApplyTheme needs it to
  repaint the text rows, whose OLD attribute bytes live in Shadow. }
procedure MarkAllDirty; forward;

{ The theme table. Surface order is TSurface's: body, chrome, dialog, status.

  Two rules every row here must obey, both from the attribute layout the four
  adapters share (pc-video-adapters):
  * nothing ever BLINKS.  bg nibbles stay 0..7, and InvOf() masks bit 7 off any
    bright ink nibble promoted into a field by inversion, so the rule holds
    however a row is written and no blink-disable is needed anywhere;
  * no theme may ever EMIT attribute $01: it is underline on MDA and blue on
    CGA, the divergence IBM warned about. (bg nibble $01 is a different thing --
    a blue FIELD, as in Blue below -- and is fine.)

  Each row names the classes it may appear on (onKinds), so TABLE ORDER IS FREE:
  the listable set is computed by ThemeIndexAt, not taken as a prefix. A theme
  hidden on this display leaves a gap in the table, never a hole in the list.

  ⚠ tools/themelab/index.html BUILTIN mirrors this table ROW FOR ROW, in this
  order, and its export is pasted back over the whole array: a row missing in
  the lab is a row DELETED here. Parse both sides and diff after editing either.
  The lab is a design aid, not a build input -- no gate covers it. }
const
  { Order is the picker's (user 2026-12-16): Edit Blue first on colour machines,
    Dark second. The Light row was REMOVED by the same order: MDA keeps one theme
    and no display options at all, and Light existed only for mono. }
  TThemes: array[0..7] of TTheme = (
    { Edit Blue: a blue page is not a mono theme -- on MDA a bg nibble of $01 is
      not reverse video, so it would decode as ordinary white-on-black. }
    (Name: 'Edit Blue'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$07; bg:$01), (fg:$00; bg:$07), (fg:$00; bg:$07), (fg:$00; bg:$03));
     dim: (fg:$08; bg:$07); dimMono: (fg:$08; bg:$07)),
    { Dark is the all-adapters white-on-black default: one value set that is
      correct on every adapter. }
    (Name: 'Dark'; onKinds: [vkMono, vkCga, vkEga, vkVga];
     ink: ((fg:$07; bg:$00), (fg:$00; bg:$07), (fg:$00; bg:$07), (fg:$00; bg:$07));
     dim: (fg:$08; bg:$07); dimMono: (fg:$08; bg:$07)),
    { The six colour-only themes below.
      All are [vkCga, vkEga, vkVga]: every one of them is a FIELD theme -- it says
      something by tinting the page -- and on MDA a bg nibble is only lit or dark,
      so each would decode as plain white-on-black and look broken rather than
      different.  None sets a bg nibble above $07, so nothing blinks on any of them.
      dimMono is recorded but never read, because ApplyTheme only takes it on a
      mono display and these rows are never listable there.
      Winter's inverse chrome/dialog/status byte is $71, i.e. foreground RGB 001 --
      underline on MDA, blue on colour -- so it must stay off mono for the same
      second, independent reason Edit Blue does (see the invariant note above). }
    (Name: 'Red'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$07; bg:$04), (fg:$00; bg:$07), (fg:$00; bg:$07), (fg:$00; bg:$05));
     dim: (fg:$08; bg:$07); dimMono: (fg:$08; bg:$07)),
    (Name: 'Pink'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$07; bg:$05), (fg:$00; bg:$07), (fg:$00; bg:$07), (fg:$07; bg:$04));
     dim: (fg:$08; bg:$07); dimMono: (fg:$08; bg:$07)),
    (Name: 'Terminal'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$02; bg:$00), (fg:$00; bg:$02), (fg:$00; bg:$02), (fg:$00; bg:$02));
     dim: (fg:$08; bg:$02); dimMono: (fg:$08; bg:$02)),
    (Name: 'Spring'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$00; bg:$02), (fg:$00; bg:$06), (fg:$00; bg:$06), (fg:$00; bg:$06));
     dim: (fg:$08; bg:$06); dimMono: (fg:$08; bg:$07)),
    (Name: 'Autumn'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$00; bg:$06), (fg:$07; bg:$04), (fg:$07; bg:$04), (fg:$07; bg:$04));
     dim: (fg:$08; bg:$04); dimMono: (fg:$08; bg:$04)),
    (Name: 'Winter'; onKinds: [vkCga, vkEga, vkVga];
     ink: ((fg:$00; bg:$03), (fg:$07; bg:$01), (fg:$07; bg:$01), (fg:$07; bg:$01));
     dim: (fg:$08; bg:$01); dimMono: (fg:$08; bg:$01)));

{ The listable theme set: keyed by the MEASURED kind, not by mono/colour.
  VideoKind must already be set before any of these is called (see InitVideo and
  SetTextPalette): it defaults to vkMono, and gating on a stale vkMono would hide
  the colour themes from a colour machine and clamp its default theme to Dark. }
function ThemeVisible(i: Integer): Boolean;
begin
  Result := (i >= 0) and (i <= High(TThemes)) and (VideoKind in TThemes[i].onKinds);
end;

{ How many themes this display can show. NOT a table bound -- indices are sparse
  once any theme is hidden, so never compare a theme index against this. }
function ThemeCount: Integer;
var i: Integer;
begin
  Result := 0;
  for i := 0 to High(TThemes) do
    if ThemeVisible(i) then Inc(Result);
end;

{ List position -> table index, or -1. The list is dense, the table is not. }
function ThemeIndexAt(slot: Integer): Integer;
var i, k: Integer;
begin
  Result := -1;
  k := 0;
  for i := 0 to High(TThemes) do
    if ThemeVisible(i) then
    begin
      if k = slot then Exit(i);
      Inc(k);
    end;
end;

{ Table index -> list position, or -1 if this theme is not listable here. }
function ThemeSlotOf(idx: Integer): Integer;
var i, k: Integer;
begin
  Result := -1;
  k := 0;
  for i := 0 to High(TThemes) do
    if ThemeVisible(i) then
    begin
      if i = idx then Exit(k);
      Inc(k);
    end;
end;

{ Move the picker cursor by one LIST row. Wraps. delta is +/-1. }
function ThemeStep(idx, delta: Integer): Integer;
var n, p: Integer;
begin
  n := ThemeCount;
  if n = 0 then Exit(0);
  p := ThemeSlotOf(idx);
  if p < 0 then p := 0;
  Inc(p, delta);
  if p < 0 then p := n - 1
  else if p >= n then p := 0;
  Result := ThemeIndexAt(p);
  if Result < 0 then Result := idx;
end;

function ThemeName(i: Integer): string;
begin
  if (i >= 0) and (i <= High(TThemes)) then ThemeName := TThemes[i].Name
  else ThemeName := '?';
end;

{ The only writer of Ink/DimInk, and the only way a theme changes at run time.
  An out-of-range index is a bug, not a user input, but a theme is a whole screen
  of colour so it degrades to Dark rather than reading past the table.

  Every attribute byte in the program changes at once, which makes BOTH the
  Shadow mirror and RealBuf stale: FullRedraw pushes the new Shadow, and
  MarkAllDirty is what puts the new attributes INTO Shadow for the text rows
  (ChromeStaticOk covers the chrome layers). Without MarkAllDirty the document
  keeps its old colours and only the frame changes. }
{ The theme a display gets before the user chooses one:
  Edit Blue on a colour display -- the one theme that actually spends the colour
  the hardware has instead of drawing a grey screen on a colour card -- and Dark
  on mono, the classic screen and the mono screen, full stop (Light is gone,
  MDA gets no display options). Declared BEFORE ApplyTheme because ApplyTheme
  falls back to it. Asks the table whether Edit Blue is listable here rather
  than testing IsMono, so the rule cannot drift from the onKinds sets; on mono
  it is not listable and this returns Dark. Dark is onKinds-complete, so the
  fallback can never land on a hidden theme. }
function DefaultThemeIndex: Integer;
begin
  if ThemeVisible(THEME_EDITBLUE) then DefaultThemeIndex := THEME_EDITBLUE
  else DefaultThemeIndex := THEME_DARK;
end;

{ Video-buffer class and theme are set together, by InitVideo, so the mono/colour
  path and the theme cannot drift apart. }
procedure ApplyTheme(i: Integer);
begin
  { A theme hidden on this display is as unusable as an out-of-range index, and
    ThemeCount is a COUNT, not a bound, so visibility is the only correct test. }
  if not ThemeVisible(i) then i := DefaultThemeIndex;
  ThemeIndex := i;
  Ink[sfBody]   := TThemes[i].ink[sfBody];
  Ink[sfChrome] := TThemes[i].ink[sfChrome];
  Ink[sfDialog] := TThemes[i].ink[sfDialog];
  Ink[sfStatus] := TThemes[i].ink[sfStatus];
  { Dim is dim ON A FIELD -- the only surface it is ever drawn on (a disabled
    menu item). $78 is reverse video + foreground intensity, a documented dim on
    mono (dark-on-bright) and dark-gray-on-gray on colour, and it is only valid
    where the field is bright; on a dark field mono has nothing below normal, so
    dimMono degrades to normal text. Documented and hardware-confirmed but still
    unmeasured on our mono VM: ATTRSWATCH, docs/harness-86box.md. }
  if IsMono then DimInk := TThemes[i].dimMono else DimInk := TThemes[i].dim;
  RefreshTheme;
  FullRedraw := True;
  ChromeStaticOk := False;
  MarkAllDirty;
end;

procedure SetTextPalette(mono: Boolean);
begin
  IsMono := mono;
  { Theme visibility is keyed by VideoKind, so VideoKind must be meaningful
    BEFORE the first ApplyTheme -- and this runs part-way through InitVideo,
    well before the measured kind is assigned. VideoKind defaults to vkMono, so
    without this a colour machine would gate on vkMono, lose the colour themes
    and have its default clamped to Dark. Set it from the mode actually chosen
    here; InitVideo refines it from the measurement afterwards. }
  if mono then VideoKind := vkMono
  else if VideoKind = vkMono then VideoKind := vkCga;
  { IsMono FIRST: the dim/dimMono choice and DefaultThemeIndex all read it. }
  ApplyTheme(DefaultThemeIndex);
end;

{ ---- F3: role scan + fence-state cache --------------------------------------
  MdScanLine (core/mdspan.pas) tiles one line with (start, finish, role)
  spans and carries fenced-code state across lines in a TFenceState. The cache
  below makes "the state entering line k" an O(1) lookup in the common case
  and a bounded forward chain otherwise; a structural edit invalidates from
  the edited line down, a fence flip invalidates from the flipping line down,
  and both are repaired lazily by the chain. }

procedure SyncFenceCache;
begin
  if Length(FenceCache) <> Length(Lines) then
  begin
    SetLength(FenceCache, Length(Lines));
    if FenceW > High(FenceCache) then FenceW := High(FenceCache);
  end;
end;

{ A structural edit at line j (insert/delete) shifts the lines whose entering
  states the cache holds: entries j and above are suspect, everything below is
  untouched. The chain recomputes them on demand. }
procedure FenceInvalidateFrom(j: Integer);
begin
  if j < 0 then j := 0;
  if j < FenceW then FenceW := j;
end;

{ The fence state entering line k. Past the watermark, chain forward from it:
  each line is scanned with a zero span cap (spans discarded -- only the state
  matters), which MdScanLine tolerates (EmitSpan guards the cap). }
function FenceStateAt(k: Integer): TFenceState;
var m: Integer; st: TFenceState;
begin
  SyncFenceCache;
  if k <= FenceW then Exit(FenceCache[k]);
  st := FenceCache[FenceW];
  for m := FenceW to k - 1 do
  begin
    MdScanLine(PChar(Lines[m]), Length(Lines[m]), st, nil, 0);
    FenceCache[m + 1] := st;
  end;
  FenceW := k;
  Result := FenceCache[k];
end;

{ Scan dirty line j into the span buffer for the paint walk, maintaining the
  cache. A flip -- the line's fence-ness changed under the edit -- invalidates
  the entries above it. Span overflow is graceful: MdScanLine stops at the cap
  and the paint walk falls back to body ink past the last span. }
procedure ScanLineForRoles(j: Integer; const line: string);
var st: TFenceState;
begin
  if SpanCap = 0 then
  begin
    GetMem(SpanBuf, 1024 * SizeOf(TSpan));
    SpanCap := 1024;
  end;
  st := FenceStateAt(j);
  SpanN := MdScanLine(PChar(line), Length(line), st, SpanBuf, SpanCap);
  if (j + 1 < Length(Lines)) and
     ((st.InFence <> FenceCache[j + 1].InFence) or
      (st.FenceChar <> FenceCache[j + 1].FenceChar) or
      (st.FenceLen <> FenceCache[j + 1].FenceLen)) then
    FenceInvalidateFrom(j);
end;

{ Teletype through the BIOS (INT 10h AH=0Eh), which reaches the screen through
  the BIOS whatever video buffer we can actually see -- the only way to report a
  video buffer that is not there. }
procedure BiosPrint(const s: String);
var reg: Registers; i: Integer;
begin
  for i := 1 to Length(s) do
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AH := $0E; reg.AL := Ord(s[i]); reg.BH := 0;
    Intr($10, reg);
  end;
end;

{ Real-hardware guard, run once: is the segment we are about to paint actually
  the buffer the CRT scans? EGA can relocate its 32K text buffer to B0000 or
  B8000, and a misdetected combo card points us at RAM nothing reads -- either
  way the app would draw perfectly into invisible memory. Write one cell, read
  it back; an unmapped buffer reads back garbage. Uses the absolute arrays (the
  proven fast path), so FlushRows is untouched and pays nothing.
  EIGHT attempts on purpose: reading video RAM while the CRTC fetches can return
  garbage (CGA snow), so one failed read-back proves nothing -- only eight
  consecutive ones do. A false negative here would refuse to start on real CGA,
  which is worse than the bug it guards. }
function BufferVisible(mono: Boolean): Boolean;
const Probe = $07DB;   { two DISTINCT bytes: char in the low byte, attr in the high.
                          Arbitrary on purpose -- it only has to differ from a blank. }
var saved, w: Word; i: Integer;
begin
  Result := False;
  for i := 1 to 8 do
  begin
    if mono then
    begin
      saved := VMonoW[0];  VMonoW[0] := Probe;  w := VMonoW[0];  VMonoW[0] := saved;
    end
    else
    begin
      saved := VColorW[0]; VColorW[0] := Probe; w := VColorW[0]; VColorW[0] := saved;
    end;
    if w = Probe then begin Result := True; Break; end;
  end;
end;

{ If the chosen buffer is invisible but the other one is not, the BIOS and the
  display disagree with our detection: follow the buffer that is really there,
  mode and all. If NEITHER is visible there is no screen to draw on, so say so
  through the BIOS and leave instead of running blind. }
procedure VerifyBuffer;
begin
  if BufferVisible(IsMono) then Exit;
  if BufferVisible(not IsMono) then
  begin
    SetVideoMode(3);
    if GetVideoMode = 3 then SetTextPalette(False)
    else begin SetVideoMode(7); SetTextPalette(True); end;
    Exit;
  end;
  BiosPrint(#13#10'MarkIt: no video buffer found at B000 or B800.'#13#10);
  BiosPrint('Try MARKIT /M or MARKIT /C.'#13#10);
  Halt(1);
end;

{ F7: derive the three bottom layout rows from the live ScreenRows. Must run after
  any ScreenRows change and before the next paint. }
procedure SetupLayout;
begin
  STATUS_ROW  := ScreenRows;
  HSCROLL_ROW := ScreenRows - 1;
  EDIT_BOTTOM := ScreenRows - 2;
end;

{ F7: the adapter's row ceiling, independent of the mono/colour display (row count
  is an adapter property, not a display one). MDA/CGA have a fixed ROM font (25);
  EGA is 350-scanline (43); VGA is 400-scanline (50, or 43 via the 350-scanline). }
function AdapterMaxRows: Byte;
var egaMono: Boolean;
begin
  if VgaClass then Result := 50
  else if EgaBiosPresent(egaMono) then Result := 43
  else Result := 25;
end;

{ Forward: defined with the mouse section below; SetScreenRows re-syncs the driver's
  screen geometry after a mode change. }
procedure MouseResync; forward;

{ F7: switch the live text-row count (25/43/50). Clamps to the adapter ceiling,
  and verifies the row count took effect via the BDA (0040:0084 = rows-1),
  falling back to 25. The row count is scanlines / font-height, so BOTH must be
  set, and the scanline choice is STICKY: per RBIL (AH=12h/BL=30h) it "takes
  effect on the next mode set", so it is stated explicitly in EVERY case BEFORE
  the mode set -- otherwise a transition inherits the previous count (43->50
  stays at 350 scanlines = 43 rows; 43->25 lands at 350/16 = 21 rows).
    25 = 400-scanline + the BIOS-default font the mode set restores;
    43 = 350-scanline + ROM 8x8 font (AX=1112h, the container-measured call);
    50 = 400-scanline + ROM 8x8 font.
  The scanline select (AH=12h/BL=30h) is a VGA function; EGA is natively
  350-scanline (its row count is the font's) and MDA/CGA are 25-only, so they
  skip it. The CRTC is left to the BIOS: it programs Vertical Total (0x12 +
  the 0x06 overflow bits) and Max Scan Line (0x06) on the mode set + font
  change, so a hand write is redundant -- and 0x12 is SCANLINES, not rows.
  The caret shape is re-derived from the new font height at the end. }
procedure ApplyCursorShape; forward;

procedure SetScreenRows(n: Byte);
var want: Byte;
    reg: Registers;

  { 25 rows: 400-scanline (VGA) + the BIOS-default font the mode set restores.
    Used for the default and for the fallback. }
  procedure To25;
  begin
    if VgaClass then
    begin
      FillChar(reg, SizeOf(reg), 0);
      reg.AX := $1202; reg.BL := $30;   { 400 scanlines }
      Intr($10, reg);
    end;
    if IsMono then SetVideoMode(7) else SetVideoMode(3);
  end;

begin
  if (n <> 25) and (n <> 43) and (n <> 50) then n := 25;
  if n > MaxScreenRows then n := MaxScreenRows;
  if n = ScreenRows then Exit;
  want := n;
  ScreenRows := n;
  SetupLayout;
  { Select the scanline count FIRST (sticky; applied by the mode set below). }
  if VgaClass then
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.BL := $30;
    if want = 43 then reg.AX := $1201   { 350 scanlines }
    else reg.AX := $1202;               { 400 scanlines }
    Intr($10, reg);
  end;
  { Set the mode: wipes video memory (-> FullRedraw) and applies the scanline
    selection; the font resets to the BIOS default (25 rows). }
  if IsMono then SetVideoMode(7) else SetVideoMode(3);
  if want = 43 then
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $1112;          { ROM 8x8 font: 350/8 = 43 }
    Intr($10, reg);
  end
  else if want = 50 then
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $1112;          { ROM 8x8 font: 400/8 = 50 }
    Intr($10, reg);
  end;
  { 25 rows needs nothing more: the mode set restored the BIOS-default font. }
  { Verify rows AND the 8-point font (0040:0085=8): a BIOS can report the asked
    rows while the font is still 16-point, leaving the bottom chrome offscreen. }
  if (want > 25) and
     ((PByte(Ptr($0040, $0084))^ <> want - 1) or
      (PByte(Ptr($0040, $0085))^ <> 8)) then
  begin
    ScreenRows := 25;
    SetupLayout;
    To25;
  end;
  FullRedraw := True;
  ApplyCursorShape;   { the font height changed with the mode }
  MouseResync;   { the mode change left the driver's geometry at the old row count }
end;

procedure InitVideo;
var useColor, egaMono: Boolean;
    reg: Registers;
begin
  { Mode 7 mono at $B000 when a mono display is attached, color mode 3 at $B800
    when a colour one is. CGA-class has no mode 7 and no $B000 at all, so it can
    only ever take the color branch. /M and /C force either one. }
  OrigMode := GetVideoMode;
  { Capture the machine's prompt cursor shape before the app switches modes or
    programs any shape: insert mode copies it and ExitApp hands it back
    (user, 2026-12-17). AH=03h asks the BIOS for its live shape -- BDA
    0083/0084 is NOT the source: DOSBox leaves them at 0/24 while painting a
    thin prompt cursor (measured 2026-12-17). The ctl byte has no AH=03
    equivalent, so 0087 is read directly. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $03;
  Intr($10, reg);
  PromptCurStart := reg.CH;
  PromptCurEnd   := reg.CL;
  PromptCurCtl   := PByte(Ptr($0040, $0087))^;
  { The DISPLAY decides mono vs colour, not the card. BDA 40:63 names the
    adapter the BIOS drives TEXT to ($3B4 mono, $3D4 colour) and measured
    correct on all four target machines: an EGA or VGA nearly always has a
    colour monitor on it, so asking "is this EGA-or-VGA?" cannot answer the
    question. /M and /C still override everything.
    The probe chain survives only as the fallback for a BIOS that leaves 40:63 at
    neither known port. There the EGA call's BH video-state byte is the one
    remaining display signal (0 colour /3Dx/, 1 mono /3Bx/), so it leads; the live
    CRTC probes follow them because XT-class BIOSes misreport the equipment word
    (86Box genxt/CGA returns AX=$006D): only $3DA proves CGA. The last resort is
    the equipment word's own video-mode bits (MonoAdapter); an EGA-or-later BIOS
    that gave no state answer reads as colour -- the overwhelmingly common case. }
  case BdaCrtcPort of
    $3B4: useColor := False;
    $3D4: useColor := True;
  else
    if EgaBiosPresent(egaMono) then
      useColor := not egaMono
    else if CgaPortPresent then
      useColor := True
    else if MdaPortPresent then
      useColor := False
    else
      useColor := not MonoAdapter;
  end;
  if ParamForceColor then useColor := True
  else if ParamForceMono then useColor := False;
  if useColor then
  begin
    { CGA attribute byte = (blink<<7)|(bg<<4)|fg, so $07 is white-on-black text
      and $70 black-on-white chrome; the mono path uses the same mapping. }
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
  { F7: set the row count BEFORE the first FlushVideo below (ScreenRows is a
    plain var; at 0 the flush would be a no-op and the first paint skipped).
    Default is 25 rows; extended rows are the user's choice from the Display
    window. The ceiling is an adapter property, so measure it here. }
  MaxScreenRows := AdapterMaxRows;
  ScreenRows := 25;
  SetupLayout;
  ClearShadow(bBody);
  FlushVideo;
  { Hardware truth-check after the mode is set (it can change the class), then
    the measured kind for the theme engine and for About. }
  VerifyBuffer;
  VideoKind := DetectVideoKind(IsMono);
  { Refining the kind changes which themes are listable (a colour-only theme is
    invisible on mono). Keep the theme on screen if this kind may still show it,
    otherwise fall back to this kind's default. }
  if not ThemeVisible(ThemeIndex) then ApplyTheme(DefaultThemeIndex);
end;

procedure PutCell(c, r: Integer; ch: Byte; attr: Byte);
var i: Integer;
begin
  if (c < 1) or (c > COLS) or (r < 1) or (r > ScreenRows) then Exit;
  i := (r-1)*COLS + (c-1);
  Shadow[i].Ch   := ch;
  Shadow[i].Attr := attr;
  RowDirty[r] := True; DirtyAny := True;
end;

{ PutCell per character costs a 16-bit multiply per cell ((r-1)*COLS); PutStr/
  FillRect compute the row base once, so a typing redraw is ~25 multiplies. }
procedure PutStr(c, r: Integer; const s: string; attr: Byte);
var i, base: Integer;
begin
  if (r < 1) or (r > ScreenRows) then Exit;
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
  if r2 > ScreenRows then r2 := ScreenRows;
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
  if r > ScreenRows then r := ScreenRows;
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $02; reg.DH := r-1; reg.DL := c-1; reg.BH := 0;
  Intr($10, reg);
end;

{ CH/CL are scanlines WITHIN the character cell and the font height varies with
  the mode (BDA 0040:0085: 16 at 25 rows, 8 at 43/50 -- SetScreenRows' font
  verify already relies on it), hence the clamp. Insert = the prompt's captured
  shape; overwrite = full block (user, 2026-12-17). }
procedure ApplyCursorShape;
var reg: Registers; h: Byte;
begin
  { BDA 0040:0085 measures 0 on CGA/MDA (2026-12-16) -- those cells are 8/14
    scanlines, so the EGA/VGA fallback of 16 puts the shape OUT of the cell and
    the cursor renders nowhere; only EGA/VGA BIOSes populate the byte. An EGA
    BIOS may leave it 0 too, and EGA rows are 14 scanlines (350/25) -- scanline
    15 does not exist there, so the unclamped shape renders nowhere (container
    EGA, 0085 poked to 0: insert caret invisible, with the clamp both shapes
    blink -- verified 2026-12-16). Clamp EGA to 14; a 43-row 8 passes. }
  case VideoKind of
    vkMono: h := 14;
    vkCga:  h := 8;
    vkEga:
      begin
        h := PByte(Ptr($0040, $0085))^;
        if (h < 1) or (h > 14) then h := 14;
      end;
  else
    h := PByte(Ptr($0040, $0085))^;
    if (h < 1) or (h > 31) then h := 16;
  end;
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $01;
  if Overwrite then
  begin
    { Full block on raw scanlines. EGA BIOS "cursor emulation" (0040:0087
      bit0=0, power-on default) rescales CH/CL from an 8-line basis -- IBM adds
      5 to any value > 4 -- so the raw 0/13 must turn it off first, or 13 lands
      on 18 and the block renders nowhere (user's IBM-EGA VM, 2026-12-17; IBM's
      prescribed bit: 0=on, 1=off, Programmer's Guide + VGABIOS.TXT 0:487h).
      VGA is not affected in the field and stays untouched. }
    if VideoKind = vkEga then
      Mem[$0040:$0087] := Mem[$0040:$0087] or $01;
    reg.CH := 0; reg.CL := h - 1;
  end
  else
  begin
    { Insert: the prompt's captured shape and control bits, byte-for-byte --
      NO clamping: the BDA values are pre-scaling inputs (DOSBox renders a
      captured 0/24 as a thin underscore, a clamped 0/15 as a block --
      measured 2026-12-17), so the BIOS must scale them exactly as it does at
      the prompt, EGA emulation included. }
    Mem[$0040:$0087] := PromptCurCtl;
    reg.CH := PromptCurStart;
    reg.CL := PromptCurEnd;
  end;
  Intr($10, reg);
end;

{ ExitApp: hand the prompt its own cursor back, shape and control bits as at
  launch (user, 2026-12-17 -- the app's last shape used to persist at the
  prompt on every adapter). }
procedure RestorePromptCursor;
var reg: Registers;
begin
  Mem[$0040:$0087] := PromptCurCtl;
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $01;
  reg.CH := PromptCurStart;
  reg.CL := PromptCurEnd;
  Intr($10, reg);
end;

procedure ShowCursor;
begin
  { Re-show with the live shape; RenderAll only repositions, never re-shows. }
  ApplyCursorShape;
end;

procedure HideCursor;
var reg: Registers;
begin
  { CH=$30 CL=$00 hides the cursor everywhere: the 6845 stores 5 CH bits, so
    CGA/MDA see start>end = off. AX=$2000 is AT-class only and irreversible. }
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $01; reg.CH := $30; reg.CL := $00;
  Intr($10, reg);
end;

{ INT 13h reset/params never raise INT 24h or hang, unlike DOS disk calls on a
  missing or empty drive; the browser calls this before FindFirst on floppies. }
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

{ Mouse: INT 33h. The vector is judged BEFORE it is called: with no driver installed it
  is null or a BIOS IRET stub, and calling either executes whatever is there.
  Nothing here writes driver state except the documented cursor-visibility calls
  (0001/0002) and putting the pointer back where it was after the 0000 reset.
  NEVER 0007/0008: those DEFINE the cursor range (RBIL M-330007/08, MS Mouse
  Programmer's Reference functions 7/8), and "reading" them with CX=DX=0 pins the
  pointer to (0,0) - the classic false "there is no mouse here". Cell size comes
  from 0026, which is a read: MS and CuteMouse both answer 639x199 for 8x8 cells,
  but it is a driver answer, not a constant to assume. }

const
  MB_LEFT = 1; MB_RIGHT = 2; MB_MIDDLE = 4;   { INT 33h button bits }
  { What one poll detected. Delivered to the main loop as ONE synthetic key
    record so the mouse rides the existing keyboard dispatcher instead of
    repainting re-entrantly from inside the input layer. }
  ME_NONE = 0; ME_PRESS = 1; ME_RELEASE = 2; ME_DRAG = 3; ME_WHEEL = 4;

function Sgn8(v: Byte): Integer;
begin
  if v > 127 then Result := Integer(v) - 256 else Result := Integer(v);
end;

{ The one place an INT 33h call happens: clear the record, load the function and
  its CX/DX inputs, call. The caller reads the answer back out of reg. }
procedure MouseIntr(var reg: Registers; fn: Word; cx: Word = 0; dx: Word = 0);
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := fn;
  reg.CX := cx;
  reg.DX := dx;
  Intr($33, reg);
end;

{ ONE boolean guards both calls: 0001/0002 are a visibility COUNTER in some
  drivers, so an unbalanced pair can hide the pointer for good. }
procedure MouseShowNow;
var reg: Registers;
begin
  if MousePresent and not MouseShown then
  begin
    MouseShown := True;
    MouseIntr(reg, $0001);
  end;
end;

procedure MouseHideNow;
var reg: Registers;
begin
  if MousePresent and MouseShown then
  begin
    MouseShown := False;
    MouseIntr(reg, $0002);
  end;
end;

procedure MouseMapCell;
var c, r: Integer;
begin
  c := Integer(MousePX) div Integer(MouseCellW) + 1;
  r := Integer(MousePY) div Integer(MouseCellH) + 1;
  if c < 1 then c := 1;
  if c > COLS then c := COLS;
  if r < 1 then r := 1;
  if r > ScreenRows then r := ScreenRows;
  MouseCol := c; MouseRow := r;
end;

{ Presence, button count, wheel capability, pixels per cell. A machine with no
  driver costs one IVT read and nothing else. }
procedure InitMouse;
var reg: Registers; seg, ofs: Word; b: Byte; px, py: Word;
begin
  MousePresent := False;
  MouseBtnCount := 0;
  MouseWheelApi := False;
  MouseWheelDev := False;
  MouseCellW := 8; MouseCellH := 8;   { the text-mode default, if 0026 says nothing }
  ofs := PWord(Ptr($0000, $00CC))^;
  seg := PWord(Ptr($0000, $00CE))^;
  if (seg = 0) and (ofs = 0) then Exit;
  b := PByte(Ptr(seg, ofs))^;
  { An entry point that returns without doing anything is not a driver: IRET $CF,
     far IRET $FF/7, RET $C3, RETF $CB. (CuteMouse's handler starts $FC CLD; MS
     MOUSE starts with a push - neither is masked by this test.) }
  if (b = $CF) or (b = $FF) or (b = $C3) or (b = $CB) then Exit;
  MouseIntr(reg, $0003);         { where the pointer is, before the reset moves it }
  px := reg.CX; py := reg.DX;
  MouseIntr(reg, $0000);         { the documented init/status call }
  if reg.AX <> $FFFF then Exit;  { a vector that is not a driver: not ours to use }
  MousePresent := True;
  MouseBtnCount := reg.BX and $FF;
  { 0000 recentres the pointer. Jumping it under the user's hand at startup is not
    "leave the driver as we found it", so put it back. }
  MouseIntr(reg, $0004, px, py);
  MouseIntr(reg, $0011);         { WheelAPI signature; unassigned elsewhere, so a
                                     driver that lacks it echoes AX back unharmed }
  MouseWheelApi := (reg.AX = $574D);
  MouseWheelDev := MouseWheelApi and ((reg.CX and $0001) <> 0);
  MouseIntr(reg, $0026);         { max virtual coordinates (a read) }
  if (Integer(reg.CX) >= COLS) and (Integer(reg.DX) >= ScreenRows) then
  begin
    MouseCellW := (Integer(reg.CX) + 1) div COLS;
    MouseCellH := (Integer(reg.DX) + 1) div ScreenRows;
    if MouseCellW = 0 then MouseCellW := 8;
    if MouseCellH = 0 then MouseCellH := 8;
  end;
  MousePX := px; MousePY := py;
  MouseMapCell;
  MouseShown := False;           { 0000 leaves the cursor hidden; keep it hidden }
  MouseBtn := 0; MouseEvt := ME_NONE; MouseWheelAcc := 0;
  MousePressTick := -1000;
end;

{ A mode change (SetScreenRows) wipes video and leaves the driver's screen geometry
  -- its maxy and the pixel-per-cell size derived from it -- stale at the OLD row
  count, so in 43/50 the pointer reads off-screen and the driver withholds the glyph
  (it still tracks position, which is why clicks land). Re-run the reset core so the
  driver re-reads the NEW mode's dimensions: save the position, 0000 (re-detect +
  recentre + hide), 0004 (put it back), 0026 (recompute the cell size). The reset
  leaves the cursor hidden, so re-show it only if it was up -- MouseShowNow fires on
  a move, so a stale MouseShown=True would never redraw the wiped glyph. } 
procedure MouseResync;
var reg: Registers; px, py: Word; wasShown: Boolean;
begin
  if not MousePresent then Exit;
  wasShown := MouseShown;
  MouseIntr(reg, $0003);         { position before the reset moves it }
  px := reg.CX; py := reg.DX;
  MouseIntr(reg, $0000);         { re-detect the mode's geometry; recentres + hides }
  MouseIntr(reg, $0004, px, py);   { restore the position }
  MouseIntr(reg, $0026);         { max virtual coordinates of the NEW mode }
  if (Integer(reg.CX) >= COLS) and (Integer(reg.DX) >= ScreenRows) then
  begin
    MouseCellW := (Integer(reg.CX) + 1) div COLS;
    MouseCellH := (Integer(reg.DX) + 1) div ScreenRows;
    if MouseCellW = 0 then MouseCellW := 8;
    if MouseCellH = 0 then MouseCellH := 8;
  end;
  MousePX := px; MousePY := py;
  MouseMapCell;
  if wasShown then
  begin
    MouseIntr(reg, $0001);       { the reset hid it; bring it back if it was up }
    MouseShown := True;
  end
  else
    MouseShown := False;
end;

{ Driver left as found - no uninstall, no range, no sensitivity - except the
  cursor: hidden at C:\> (user 2026-12-06); the next program's init re-shows it. }
procedure DoneMouse;
begin
  if not MousePresent then Exit;
  MouseHideNow;
  MousePresent := False;
end;

{ Polled from NextKey's idle loop - never from a hook and never during a paint.
  A click that opens AND closes between two polls (a long export) leaves the
  button byte unchanged, so the 0005/0006 counters, which are "since the last
  call", are read every poll and carry the edge the state byte missed. }
procedure PollMouse;
var reg: Registers;
  x, y: Word; btn, prev: Byte; whl, lp, lr: Word;
  pressed, released: Boolean;
begin
  MouseEvt := ME_NONE;             { one delivery per poll: a dropped event cannot spin }
  if not MousePresent then Exit;
  MouseIntr(reg, $0003);
  x := reg.CX; y := reg.DX;
  btn := reg.BX and $FF;
  whl := 0;
  { BH is the wheel only on a driver that both speaks the WheelAPI AND says a
    wheel is attached: CTMOUSE without /O answers 574D with CX=0, and BH is then
    padding, so an ordinary button word would read as a phantom scroll. }
  if MouseWheelApi and MouseWheelDev then whl := Sgn8((reg.BX shr 8) and $FF);
  MouseIntr(reg, $0005);         { left presses since the last call }
  lp := reg.BX;
  MouseIntr(reg, $0006);         { left releases since the last call }
  lr := reg.BX;

  if whl <> 0 then Inc(MouseWheelAcc, whl);

  if (x <> MousePX) or (y <> MousePY) then
  begin
    MousePX := x; MousePY := y;
    MouseMapCell;
    MouseShowNow;                  { it reappears the moment the pointer moves }
    if (MouseBtn and MB_LEFT) <> 0 then MouseMoved := True;
  end;

  prev := MouseBtn;
  MouseBtn := btn;
  pressed    := ((btn and MB_LEFT) <> 0) and ((prev and MB_LEFT) = 0);
  released   := ((btn and MB_LEFT) = 0) and ((prev and MB_LEFT) <> 0);

  if pressed then
  begin
    MouseEvt := ME_PRESS;
    MouseMoved := False;
  end
  else if released then
    MouseEvt := ME_RELEASE
  else if lp > 0 then               { a whole click fitted between two polls }
  begin
    MouseEvt := ME_PRESS;
    MouseMoved := False;
  end
  else if ((btn and MB_LEFT) <> 0) and MouseMoved then
  begin
    MouseEvt := ME_DRAG;
    MouseMoved := False;   { one event per motion: held still must not re-fire it }
  end
  else if MouseWheelAcc <> 0 then
    MouseEvt := ME_WHEEL;

  if (MouseEvt = ME_NONE) and (lr > 0) then
    MouseEvt := ME_RELEASE;         { a release with no press seen: end the gesture }
end;

{ Every BIOS data area read goes through an explicit far pointer from Ptr(), never the
  Mem[]/MemW[]/MemL[] intrinsics -- except BdaCrtcPort (either idiom is correct there,
  see its note) and the /P A-B control pairs below, which deliberately use Mem[] to be
  compared against Ptr()^. }

{ The ring pair is 0040:1A (tail) and 0040:1C (head); equal = empty. NOT 001E/001C - 001E is not
  the tail, so comparing it left KeyQueued permanently true and NextKey never waited. }
function KeyQueued: Boolean;
begin
  KeyQueued := PWord(Ptr($0040, $001A))^ <> PWord(Ptr($0040, $001C))^;
end;

{ /P telemetry readout of the BIOS flags byte; the Ptr()^ form is the proven
  absolute read (fpc-dos skill: Mem[] and Ptr()^ are interchangeable). }
function Bda17Ptr: Byte; begin Bda17Ptr := PByte(Ptr($0040, $0017))^; end;

{ Left/right Alt held, per BIOS flags 0040:17 bit 3 and 0040:18 bit 3; any poll
  that sees it bumps AltSeen, so Alt+letter proves the flag is readable. }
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
procedure DrawMouseTel; forward;    { /P mouse readout, same idle repaint }
function BiosTicks: LongInt; forward; { defined with the perf helpers below }

procedure NextKey;
var reg: Registers;

  { Menu-bar arming arrives as a synthetic key record so the menu layer stays a
    plain key dispatcher (nested: declarations must precede `begin` in FPC). }
  procedure ArmMenuBar;
  begin
    AltLastDown := True;
    KeyCh    := #0;
    KeyScan  := KEY_ALTARM;
    KeyFlags := 0;
  end;

  { A mouse event arrives the same way: one record, details in MouseEvt. }
  procedure EmitMouse;
  begin
    KeyCh    := #0;
    KeyScan  := KEY_MOUSE;
    KeyFlags := 0;
    Inc(MouseWake);
  end;

begin
  { Bare Alt is polled from BIOS flag 0040:0017, never hooked: the INT 9 hook hung
    the real 8088, and Alt's break can fail, so arm on the down edge alone. }

  { Sample Alt on entry as well as while idle: a press during the previous
    repaint would otherwise be missed, since the wait loop never runs then. }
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
  { The mouse is polled ONLY here, never on entry: with a key already queued this
    loop does not run, so typing pays no INT 33h calls at all. A click that
    happened during a repaint is not lost - the 0005/0006 counters are still
    waiting for the first poll. }
  while not KeyQueued do
  begin
    PollMouse;
    if MouseEvt <> ME_NONE then
    begin
      EmitMouse;
      Exit;
    end;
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
    { /P only: repaint the telemetry row once per BIOS tick while idle, since
      nothing else repaints and the point is to watch Alt change between keys. }
    if PerfOn and (BiosTicks <> TelTick) then
    begin
      TelTick := BiosTicks;
      DrawStatusBar;
      DrawMouseTel;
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
    { Modifiers come from the BIOS flag byte 0040:0017, never a register: INT 16h
      AH=00h preserves CX, so the old `KeyFlags := reg.CH` was always 0. }
  KeyFlags := PByte(Ptr($0040, $0017))^;
  { Build 42 (user 2026-12-09): on a DOS 6.22 VM, shift + arrow comes back from
    INT 16h with the nav scan but a CORRUPT char -- al='2' on sc=$50, measured
    13/13 rows in KEYLOG with f17 stable (01/01), so the flag half is trustworthy
    and only the char is garbage. Nav scans never legitimately carry a printable
    char; gate on shift so unshifted numpad digits (same scans, NumLock on) pass
    untouched. Normalize here so every dispatcher sees a clean extended record --
    the EDIT-like "trust the scan" behavior (user 2026-12-09). }
  if (KeyCh >= #32) and (KeyCh <> #127) and ((KeyFlags and $03) <> 0) and
     (KeyScan in [$47..$49, $4B, $4D, $4F..$53]) then
    KeyCh := #0;
  Inc(KeyCount);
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
  { BIOS keyboard flag byte 0040:0017 bit 3 = Alt; bit 6 is CapsLock and must not
    be included. Right Alt (0040:0018) is AltHeldNow's job, not this one's. }
  Result := (KeyFlags and $08) <> 0;
end;

function ShiftHeld: Boolean;
begin
  { 0040:0017 bits 0-1 = right/left shift. Reliable for Shift+motion (measured $02
    in all six); Shift+Tab is matched on its scan code instead, see T31. }
  Result := (KeyFlags and $03) <> 0;
end;

{ Buffer/files are UTF-8, screen CP437: display converts on read, keyboard on
  insert, save/export unchanged. CurCol/HScroll stay byte offsets into a line. }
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
  { Unicode punctuation with no CP437 glyph gets a display-only approximation
    (buffer keeps UTF-8); dashes map to '-' not $C4, which read as a bar. }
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

{ Decode the UTF-8 sequence at 1-based i of s. A 4-byte sequence is the astral
  plane (>= U+10000), past a Word's range, so it decodes to '?' like the rest. }
function Utf8CpAt(const s: string; i: Integer): Word;
var n, k: Integer; b: Byte;
begin
  b := Ord(s[i]);
  if b < $80 then begin Result := b; Exit; end;
  n := Utf8CharLen(b);
  if n = 1 then begin Result := Ord('?'); Exit; end;
  if n = 4 then begin Result := Ord('?'); Exit; end;   { astral plane: > $FFFF }
  case n of
    2: Result := Word(b and $1F);
  else Result := Word(b and $0F);   { n = 3 }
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

{ Cells a TAB occupies when it starts at visual column `vcol` (0-based). Stop 0 is
  "raw tabs": one cell, no expansion -- and no modulo, which would divide by zero.
  Shared by the renderer, VCols and ByteAtCol so all three agree on every width. }
function TabWidth(vcol: Integer): Integer;
begin
  if TabStop = 0 then Result := 1
  else Result := TabStop - (vcol mod TabStop);
end;

{ Screen cells used by the first `upto` bytes of s: one per character, except a
  TAB, which advances to the next stop. }
function VCols(const s: string; upto: Integer): Integer;
var b: Integer;
begin
  Result := 0; b := 1;
  while (b <= upto) and (b <= Length(s)) do
  begin
    if Ord(s[b]) = 9 then
      Inc(Result, TabWidth(Result))
    else if not IsCont(Ord(s[b])) then
      Inc(Result);
    Inc(b);
  end;
end;

{ Byte position of the character occupying visual column `want` (0-based). A TAB
  spans its padding, so this never lands mid-character or part-way into a tab. }
function ByteAtCol(const s: string; want: Integer): Integer;
var b, v, w: Integer;
begin
  b := 1; v := 0;
  while b <= Length(s) do
  begin
    if v >= want then Break;
    if Ord(s[b]) = 9 then
      w := TabWidth(v)
    else if IsCont(Ord(s[b])) then
      w := 0
    else
      w := 1;
    if v + w > want then Break;   { want falls inside this character's span }
    Inc(v, w);
    Inc(b);
  end;
  Result := b;
  if Result > Length(s) then Result := Length(s);
end;

{ INT 1Bh hook: the default BIOS Ctrl-Break kills the app without our teardown, leaving the video
  mode unrestored; we restore, then chain to the BIOS handler. Ctrl-Break is the only abort -- plain
  Ctrl-C never fires INT 23h (input comes from INT 16h), so it is inert and reserved for Copy. }
procedure CtrlBreakHook; interrupt;
var reg: Registers;
begin
  SetVideoMode(OrigMode);
  { Chain by restoring the original vector and re-issuing INT 1Bh: Intr() emits a
    real INT, so no far call through a saved vector (that pattern wedged INT 9). }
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

{ INT 24h hook: answer "fail" so a disk error (e.g. write-protected floppy) returns
  to our checked I/O paths instead of the default handler's "Abort" killing the app. }
procedure CriticalErrorHandler; interrupt;
begin
  { AL on exit: 0=retry 1=abort(kills app) 2=fail(error to caller) 3=cancel(reads). }
  asm
    mov al, 2
  end;
end;

procedure InstallCritErrGuard;
begin
  CritErrGuardOn := False;
  OldInt24 := nil;
  GetIntVec($24, OldInt24);
  SetIntVec($24, @CriticalErrorHandler);
  CritErrGuardOn := True;
end;

procedure RemoveCritErrGuard;
begin
  if CritErrGuardOn and (OldInt24 <> nil) then SetIntVec($24, OldInt24);
  CritErrGuardOn := False;
end;

{ 16-BIT ONLY, by contract. On i8086 `Integer` is 16-bit signed, so a LongInt argument is
  truncated at the call boundary and NOTHING warns - the comparison-warning gate only fires on
  literal arguments. Measured (tools/vmprobes/itest.pas): 415,448 -> `22232`, 32,768 -> a lone `-`.
  Anything that can exceed 32,767 goes to `IntToStrLocal(LongInt)` in cmarkutil instead. }
function Int16ToStr(n: Integer): string;
var s: string; neg: Boolean;
begin
  neg := n < 0; if neg then n := -n;
  if n = 0 then s := '0'
  else begin s := ''; while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end; end;
  if neg then s := '-' + s;
  Result := s;
end;

{ BIOS tick word (0040:6C) at 18.2065 Hz = 54.925 ms: too coarse for one frame,
  but the one clock here known to advance, so time many iterations and divide.
  INT 1Ah AH=00 is not a candidate: it returns CX=DX=0 on the real 86Box
  genxt/XTIDE BIOS. }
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
  Result := Int16ToStr(t10 div 10);
  Result := Result + '.';
  Result := Result + Chr(48 + (t10 mod 10));
end;

{ Longest line in bytes; drives the horizontal scrollbar thumb. Updated incrementally from
  EditIdx/EditOldLen instead of rescanning per keystroke; EditIdx = -1 forces a full rescan. }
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

{ F1 soft wrap: the row map.
  Wrap is display-only: document bytes are never touched, and a logical line may
  occupy several display rows. In wrap mode a paragraph -- a run of non-blank
  lines, a blank line being its own one-line paragraph -- displays as ONE
  continuous text, the lines joined by a single space (the CommonMark soft
  break), so a display row can span two source lines. The map answers "which
  line owns display row N" (RMLineAt) and "which display row does line i start
  on" (RMLineStart), and it lives on the heap, never in DGROUP (see the
  declaration). The wrap column is the window width, not a setting. A break
  lands after the last SPACE or TAB inside a row (the whitespace stays on the
  row, invisible at its right edge) -- or hard at the row's right edge when no
  whitespace fits, snapping to a character start when the edge falls inside a
  TAB's padding. A space sitting exactly on the right edge starts the next row:
  a one-cell continuation indent in that one case, accepted (dropping the space
  would lose a visible byte). The join space is an ordinary break opportunity.
  RMLineChanged/RMSplit/RMJoin re-wrap the affected paragraph -- O(paragraph),
  the cost the merged display buys; a line's blank-status flip falls back to a
  full RMRebuild (O(document)), which is also what document replacement and
  multi-line patches use. }

function RMWrapWidth: Integer;
begin
  RMWrapWidth := EDIT_RIGHT - EDIT_LEFT + 1;
end;

{ A line is blank when it holds no character other than SPACE or TAB -- the same
  two bytes the wrap treats as break opportunities. A blank line ends a
  paragraph (CommonMark: a blank line separates blocks). }
function LineIsBlank(const s: string): Boolean;
var
  i: Integer;
begin
  for i := 1 to Length(s) do
    if (Ord(s[i]) <> 32) and (Ord(s[i]) <> 9) then
    begin
      Result := False;
      Exit;
    end;
  Result := True;
end;

{ Walk the merged text of lines k0..k1-1 (joined by single spaces) and record
  each display row's start column (paragraph-relative) in RowStartCol[rowBase..];
  returns the row count. No string is built: the row context (the row's start
  column) threads across line boundaries, so a row can span two lines. The break
  rule is the section's. The caller sizes RowStartCol; the walk grows it in
  chunks of 64 if it outruns the guess. }
function ParaWrapWalk(k0, k1: Integer; rowBase: LongInt; W: Integer): LongInt;
var
  k, p, ch, cw: Integer;
  v, rowStart, lastBreak: LongInt;   { merged columns: a wide paragraph passes 32767 }
  lbK, lbP: Integer;   { resume point: the character after the last break space }
  atJoin: Boolean;     { the current character is a join space }
  row: LongInt;
  line: string;
begin
  v := 0;
  rowStart := 0;
  lastBreak := -1;
  row := 0;
  k := k0;
  p := 1;
  atJoin := False;
  lbK := 0;
  lbP := 0;
  { Size before the first write: a fresh document's map is a Length-0 array, and
    the walk's in-loop growth only kicks in at row 1. } 
  if rowBase >= Length(RowStartCol) then
    SetLength(RowStartCol, rowBase + 64);
  RowStartCol[rowBase] := 0;
  while True do
  begin
    if atJoin then
    begin
      ch := 32;
      cw := 1;
    end
    else
    begin
      line := Lines[k];
      if p > Length(line) then
      begin
        if k = k1 - 1 then Break;   { paragraph end }
        atJoin := True;
        Continue;
      end;
      ch := Ord(line[p]);
      if ch = 9 then cw := TabWidth(Integer(v - LineCol[k]))
      else if IsCont(ch) then cw := 0
      else cw := 1;
    end;
    if v >= rowStart + W then
    begin
      { row edge: break before this character }
      Inc(row);
      if rowBase + row >= Length(RowStartCol) then
        SetLength(RowStartCol, rowBase + row + 64);
      if lastBreak >= 0 then
      begin
        RowStartCol[rowBase + row] := lastBreak;
        { resume after the break space: the characters between it and the edge
          are re-walked in the new row, at the same columns };
        v := lastBreak;
        rowStart := lastBreak;
        k := lbK;
        p := lbP;
        atJoin := False;
      end
      else
      begin
        RowStartCol[rowBase + row] := v;
        rowStart := v;
        { hard break: the same character is re-examined in the new row };
      end;
      lastBreak := -1;
    end
    else
    begin
      if (ch = 32) or (ch = 9) then
      begin
        lastBreak := v + cw;
        { SPACE and TAB are single bytes: the resume point is the next byte }
        if atJoin then
        begin
          lbK := k + 1;
          lbP := 1;
        end
        else
        begin
          lbK := k;
          lbP := p + 1;
        end;
      end;
      Inc(v, cw);
      if atJoin then
      begin
        atJoin := False;
        Inc(k);
        p := 1;
      end
      else
      begin
        if IsCont(Ord(line[p])) then Inc(p)
        else Inc(p, Utf8CharLen(Ord(line[p])));
      end;
    end;
  end;
  Result := row + 1;
end;

{ Assign a paragraph's rows to its lines: the row starting at column O is owned
  by the smallest line with O < LineCol[k] + VCols_k (the column after line k's
  text); the last line owns whatever is left. The intervals
  [LineCol[k]-1, LineCol[k+1]-1) partition the row starts in order, so one
  forward pointer over RowStartCol does the whole assignment. }
procedure ParaAssignRows(k0, k1: Integer; rowBase, rowCount: LongInt);
var
  m: Integer;
  lo, hi: LongInt;
  r, r0: LongInt;
begin
  r := rowBase;
  for m := k0 to k1 - 1 do
  begin
    lo := LineCol[m] - 1;
    while (r < rowBase + rowCount) and (RowStartCol[r] < lo) do Inc(r);
    if m = k1 - 1 then
      RowCnt[m] := Integer(rowBase + rowCount - r)
    else
    begin
      hi := LineCol[m + 1] - 1;
      r0 := r;
      while (r < rowBase + rowCount) and (RowStartCol[r] < hi) do Inc(r);
      RowCnt[m] := Integer(r - r0);
    end;
  end;
end;

{ Set LineCol[k0..k1-1] for a paragraph: 0 at the first line, each later line
  after the previous line's text plus the join space. Widths are line-relative
  (VCols), so a tab aligns to its own line's stops, not the paragraph's. }
procedure ParaLineCols(k0, k1: Integer);
var
  m: Integer;
begin
  LineCol[k0] := 0;
  for m := k0 to k1 - 2 do
    LineCol[m + 1] := LineCol[m] + VCols(Lines[m], Length(Lines[m])) + 1;
end;

{ Rebuild the whole map. For document replacement (New, load) and patches whose
  shape the cheap hooks do not own (paste, undo, redo, selection replace). }
procedure RMRebuild;
var
  i, k, n, paraCount: Integer;
  r, rowBase, rowCount: LongInt;
begin
  n := Length(Lines);
  SetLength(RowCnt, n);
  SetLength(LineCol, n);
  SetLength(ParaStartLine, n);   { upper bound; shrunk below }
  paraCount := 0;
  rowBase := 0;
  i := 0;
  while i < n do
  begin
    ParaStartLine[paraCount] := Word(i);
    if LineIsBlank(Lines[i]) then
      k := i + 1   { a blank line is its own one-line paragraph }
    else
    begin
      k := i;
      while (k < n) and not LineIsBlank(Lines[k]) do Inc(k);
    end;
    ParaLineCols(i, k);
    rowCount := ParaWrapWalk(i, k, rowBase, RMWrapWidth);
    ParaAssignRows(i, k, rowBase, rowCount);
    rowBase := rowBase + rowCount;
    Inc(paraCount);
    i := k;
  end;
  SetLength(ParaStartLine, paraCount);
  SetLength(RowStartCol, rowBase);   { shrink the walk's over-grown guess }
  RowTotal := rowBase;
  SetLength(RowChunk, (n - 1) div RM_CHUNK + 1);
  r := 0;
  for i := 0 to n - 1 do
  begin
    if (i mod RM_CHUNK) = 0 then RowChunk[i div RM_CHUNK] := r;
    Inc(r, RowCnt[i]);
  end;
end;

{ The paragraph-aware helpers the hooks below call; defined after the row
  queries (RMLineStart/RMLineAt) they build on. }
function ParaOf(i: Integer): Integer; forward;
function ParaOfRow(r: LongInt): Integer; forward;
function RMStructOk(i: Integer): Boolean; forward;
function RMRebuildParagraph(para: Integer): LongInt; forward;
procedure MarkFromDirty(i: Integer); forward;

{ Add delta to every coarse entry whose start line is >= fromLine, and to the
  total. The caller has already recomputed the changed lines' RowCnt. }
procedure RMDelta(fromLine: Integer; delta: LongInt);
var
  c: Integer;
begin
  if delta = 0 then Exit;
  for c := (fromLine + RM_CHUNK - 1) div RM_CHUNK to High(RowChunk) do
    Inc(RowChunk[c], delta);
  Inc(RowTotal, delta);
end;

{ Line i's content changed; the line count did not. Re-wrap its paragraph --
  O(paragraph) -- or fall back to a full rebuild if the line's blank status
  flipped (which reshapes the paragraph list). The paragraph's lines repaint
  (their text and row share changed); if the row count moved, every later line
  shifted with it and repaints too. }
procedure RMLineChanged(i: Integer);
var
  para, k0, k1, m: Integer;
  delta: LongInt;
begin
  if not RMStructOk(i) then
  begin
    RMRebuild;
    MarkAllDirty;
    Exit;
  end;
  para := ParaOf(i);
  k0 := ParaStartLine[para];
  if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
  else k1 := Length(Lines);
  delta := RMRebuildParagraph(para);
  if delta <> 0 then
    MarkFromDirty(k0)
  else
    for m := k0 to k1 - 1 do LineDirty[m] := True;
end;

{ Line i was split into i and i+1; the caller has already grown Lines. A split
  inserts a line, shifting every later paragraph start in ParaStartLine, which
  the cheap re-wrap cannot see -- so rebuild the whole map (the documented
  O(document) fallback for a line create, not a per-keystroke cost). }
procedure RMSplit(i: Integer);
begin
  RMRebuild;
  MarkAllDirty;
end;

{ Lines i and i+1 were joined into i; the caller has already shrunk Lines. A
  join removes a line, shifting every later paragraph start in ParaStartLine,
  which the cheap re-wrap cannot see -- so rebuild the whole map (the
  documented O(document) fallback for a line delete). }
procedure RMJoin(i: Integer);
begin
  RMRebuild;
  MarkAllDirty;
end;

{ The display row where line i begins: the coarse entry plus the per-line
  counts inside its chunk. O(RM_CHUNK). }
function RMLineStart(i: Integer): LongInt;
var
  c, k: Integer;
begin
  c := i div RM_CHUNK;
  Result := RowChunk[c];
  for k := c * RM_CHUNK to i - 1 do
    Inc(Result, RowCnt[k]);
end;

{ The line that owns display row `row` (row must be < RowTotal): binary search
  over the coarse table, then a per-line scan inside the chunk. }
function RMLineAt(row: LongInt): Integer;
var
  lo, hi, mid, c: Integer;
  r: LongInt;
begin
  lo := 0;
  hi := High(RowChunk);
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    if RowChunk[mid] <= row then lo := mid
    else hi := mid - 1;
  end;
  c := lo * RM_CHUNK;
  r := RowChunk[lo];
  while (c < Length(Lines)) and (r + RowCnt[c] <= row) do
  begin
    Inc(r, RowCnt[c]);
    Inc(c);
  end;
  Result := c;
end;

{ The paragraph containing line i: the largest p with ParaStartLine[p] <= i.
  O(log paragraphs). }
function ParaOf(i: Integer): Integer;
var
  lo, hi, mid: Integer;
begin
  lo := 0;
  hi := High(ParaStartLine);
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    if ParaStartLine[mid] <= i then lo := mid
    else hi := mid - 1;
  end;
  Result := lo;
end;

{ The paragraph containing display row r: the largest p whose first row (the
  first row of its first line) is <= r. O(log paragraphs x RM_CHUNK). }
function ParaOfRow(r: LongInt): Integer;
var
  lo, hi, mid: Integer;
  row: LongInt;
begin
  lo := 0;
  hi := High(ParaStartLine);
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    row := RMLineStart(ParaStartLine[mid]);
    if row <= r then lo := mid
    else hi := mid - 1;
  end;
  Result := lo;
end;

{ True if line j is a paragraph start in the stored structure. }
function InParaStartLine(j: Integer): Boolean;
var
  lo, hi, mid: Integer;
begin
  lo := 0;
  hi := High(ParaStartLine);
  while lo <= hi do
  begin
    mid := (lo + hi) div 2;
    if ParaStartLine[mid] = j then
    begin
      Result := True;
      Exit;
    end;
    if ParaStartLine[mid] < j then lo := mid + 1
    else hi := mid - 1;
  end;
  Result := False;
end;

{ True if the paragraph structure around line i is unchanged: re-derive the
  paragraph-start status of every line in the window [i-1, i+2] and compare it
  with ParaStartLine. A blank-status flip at line i can only change the start
  status of lines i and i+1, so the window catches every cheap-hook edit. }
function RMStructOk(i: Integer): Boolean;
var
  j, lo, hi: Integer;
begin
  lo := i - 1;
  if lo < 0 then lo := 0;
  hi := i + 2;
  if hi > High(Lines) then hi := High(Lines);
  for j := lo to hi do
  begin
    { line j starts a paragraph iff it is line 0, or it or its predecessor is
      blank }
    if (j = 0) or LineIsBlank(Lines[j]) or LineIsBlank(Lines[j - 1]) then
    begin
      if not InParaStartLine(j) then
      begin
        Result := False;
        Exit;
      end;
    end
    else
    begin
      if InParaStartLine(j) then
      begin
        Result := False;
        Exit;
      end;
    end;
  end;
  Result := True;
end;

{ Re-walk one paragraph (its text changed, its structure did not) and patch the
  row map: rewrite its RowStartCol, reassign its lines' RowCnt, and -- if the
  row count changed -- shift the later paragraphs' rows and the coarse prefix.
  The later rows are parked at the array's end for the re-walk, because a grown
  paragraph would otherwise overwrite them in place. }
function RMRebuildParagraph(para: Integer): LongInt;
var
  k0, k1: Integer;
  rowBase, rowCount, oldRowCount, tail: LongInt;
  delta: LongInt;
begin
  k0 := ParaStartLine[para];
  if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
  else k1 := Length(Lines);
  rowBase := RMLineStart(k0);
  if para + 1 < Length(ParaStartLine) then
    oldRowCount := RMLineStart(k1) - rowBase
  else
    oldRowCount := RowTotal - rowBase;
  tail := RowTotal - rowBase - oldRowCount;   { rows of the later paragraphs }
  if tail > 0 then
  begin
    SetLength(RowStartCol, RowTotal + tail);
    Move(RowStartCol[rowBase + oldRowCount], RowStartCol[RowTotal],
      Integer(tail) * SizeOf(LongInt));
  end;
  ParaLineCols(k0, k1);
  rowCount := ParaWrapWalk(k0, k1, rowBase, RMWrapWidth);
  ParaAssignRows(k0, k1, rowBase, rowCount);
  if tail > 0 then
    Move(RowStartCol[RowTotal], RowStartCol[rowBase + rowCount],
      Integer(tail) * SizeOf(LongInt));
  delta := rowCount - oldRowCount;
  if delta <> 0 then
    RMDelta(k1, delta);   { shifts the coarse prefix and RowTotal }
  SetLength(RowStartCol, RowTotal);
  Result := delta;
end;

{ Map a paragraph-relative merged offset to a (line, byte col). The line is the
  smallest with off < LineCol[k] + VCols_k; if off is the join space before that
  line (off < LineCol[line]) the caret goes to the end of the previous line. }
procedure MergedOffsetToCaret(para: Integer; off: LongInt;
  out line, col: Integer);
var
  lo, hi, mid: Integer;
  k1: Integer;
begin
  lo := ParaStartLine[para];
  if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
  else k1 := Length(Lines);
  hi := k1 - 1;
  while lo < hi do
  begin
    mid := (lo + hi) div 2;
    if off < LineCol[mid] + VCols(Lines[mid], Length(Lines[mid])) then hi := mid
    else lo := mid + 1;
  end;
  if off < LineCol[lo] then
  begin
    { off is the join space before line lo }
    line := lo - 1;
    col := Length(Lines[lo - 1]);
  end
  else
  begin
    line := lo;
    col := ByteAtCol(Lines[lo], Integer(off - LineCol[lo])) - 1;
    if col < 0 then col := 0;
    if col > Length(Lines[lo]) then col := Length(Lines[lo]);
  end;
end;

{ The caret's display row and in-row column, cached per (document revision,
  line, col, tab stop): UpdateScroll and RenderAll both need it per frame, and
  recomputing twice doubles the work. Any edit bumps DocRev, so the cache cannot
  go stale; a TabStop change re-wraps every line, so it is keyed too. }
var
  CaretRev: LongInt = -1;
  CaretLine, CaretCol: Integer;
  CaretTab: Word;
  CaretRowCache: LongInt = 0;   { distinct from CaretPos's out param (case-insensitive) }
  CaretColInRow: Integer;

procedure CaretPos(out caretRow: LongInt; out colInRow: Integer);
var
  para: Integer;
  lo, hi, mid: LongInt;
  off: LongInt;
begin
  if (CaretRev = DocRev) and (CaretLine = CurLine) and (CaretCol = CurCol) and
     (CaretTab = TabStop) then
  begin
    caretRow := CaretRowCache;
    colInRow := CaretColInRow;
    Exit;
  end;
  { the caret's merged offset: the line's start column plus the visual width of
    the bytes before the caret }
  para := ParaOf(CurLine);
  off := LineCol[CurLine] + VCols(Lines[CurLine], CurCol);
  { the paragraph's row range };
  lo := RMLineStart(ParaStartLine[para]);
  if para + 1 < Length(ParaStartLine) then
    hi := RMLineStart(ParaStartLine[para + 1]) - 1
  else
    hi := RowTotal - 1;
  { the row is the largest with RowStartCol[r] <= off };
  while lo < hi do
  begin
    mid := (lo + hi + 1) div 2;
    if RowStartCol[mid] <= off then lo := mid
    else hi := mid - 1;
  end;
  caretRow := lo;
  colInRow := Integer(off - RowStartCol[lo]);
  CaretRev := DocRev;
  CaretLine := CurLine;
  CaretCol := CurCol;
  CaretTab := TabStop;
  CaretRowCache := caretRow;
  CaretColInRow := colInRow;
end;

{ Wrap on: the view moves in display-row units, so the caret's LINE must sit
  inside the viewport's line range -- the first and last lines the viewport's
  rows own. SetVScroll, WheelScroll and the drag auto-scroll all carry the
  caret this way. No-op with wrap off (their legacy line maths already does it). }
procedure ClampCaretToViewport;
var
  lo, hi: Integer;
  edge: LongInt;
begin
  if not WrapOn then Exit;
  lo := RMLineAt(VScroll);
  edge := VScroll + (EDIT_BOTTOM - EDIT_TOP + 1) - 1;
  if edge >= RowTotal then hi := High(Lines)
  else hi := RMLineAt(edge);
  if CurLine < lo then CurLine := lo
  else if CurLine > hi then CurLine := hi;
  if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
end;

{ Wrap off: the legacy line maths ClampCaretToViewport no-ops over -- clamp the
  caret's line into the viewport's range, then its column. SetVScroll and
  WheelScroll both carry the caret this way. }
procedure CarryCaretInView;
var visH, nl: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  nl := CurLine;
  if nl < VScroll then nl := VScroll
  else if nl >= VScroll + visH then nl := VScroll + visH - 1;
  if nl <> CurLine then
  begin
    CurLine := nl;
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

procedure DeleteLine(idx: Integer);
var i: Integer;
begin
  if (idx < 0) or (idx >= Length(Lines)) then Exit;
  EditIdx := -1;
  Inc(DocRev);
  FenceInvalidateFrom(idx);   { F3: cache entries from idx up shift }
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
  TailDirty := True;   { MarkAllDirty cannot reach the tail rows - see T34 }
end;

{ Mark every line from i to the end dirty: a row-count change shifts all later
  lines' display rows, so their rows sit at new positions and must repaint. }
procedure MarkFromDirty(i: Integer);
var m: Integer;
begin
  if i < 0 then i := 0;
  for m := i to High(LineDirty) do LineDirty[m] := True;
  TailDirty := True;
end;

procedure SelClear; forward;   { NewDoc and LoadFile must not leave the anchor dangling }

procedure NewDoc;
begin
  SelClear;
  TapeReset;   { undo does not cross a document replacement }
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
  FenceW := 0;   { F3: document replacement -- fence states all restart }
  if WrapOn then RMRebuild;
end;

{ s may be a multi-byte UTF-8 sequence (from OemToUtf8); CurCol is a byte
  offset and stays on a character boundary. }
procedure InsertChar(const c: string);
var line: string;
begin
  line := Lines[CurLine];
  if CurCol > Length(line) then CurCol := Length(line);
  TapeRecord(CurLine, CurCol, '', c, Modified);
  EditIdx := CurLine;
  EditOldLen := Length(line);
  line := Copy(line, 1, CurCol);
  line := line + c;
  line := line + Copy(Lines[CurLine], CurCol+1, MaxInt);
  Lines[CurLine] := line;
  if WrapOn then RMLineChanged(CurLine);
  Inc(CurCol, Length(c));
  Inc(DocRev);
  LineDirty[CurLine] := True;
  Modified := True;
end;

procedure FlushOvRun;
begin
  if not OvRunOn then Exit;
  OvRunOn := False;
  TapeRecord(OvRunLine, OvRunCol, OvRunRm, OvRunIn, Modified);
  OvRunRm := '';
  OvRunIn := '';
end;

{ Overwrite typing: replace the WHOLE character under the caret (full UTF-8
  sequence) with c; at EOL there is nothing to replace and the caret stays.
  Consecutive chars at the advancing column join the buffered run; a run that
  breaks commits itself first. }
procedure OverwriteChar(const c: string);
var line: string; n: Integer;
begin
  line := Lines[CurLine];
  if CurCol > Length(line) then CurCol := Length(line);
  if CurCol >= Length(line) then Exit;
  n := Utf8CharLen(Ord(line[CurCol+1]));
  if CurCol + n > Length(line) then n := Length(line) - CurCol;
  if OvRunOn and
     ((OvRunLine <> CurLine) or (OvRunCol + Length(OvRunIn) <> CurCol)) then
    FlushOvRun;
  if not OvRunOn then
  begin
    OvRunOn := True;
    OvRunLine := CurLine;
    OvRunCol := CurCol;
    OvRunRm := '';
    OvRunIn := '';
  end;
  OvRunRm := OvRunRm + Copy(line, CurCol+1, n);
  OvRunIn := OvRunIn + c;
  EditIdx := CurLine;
  EditOldLen := Length(line);
  line := Copy(line, 1, CurCol) + c + Copy(line, CurCol+n+1, MaxInt);
  Lines[CurLine] := line;
  if WrapOn then RMLineChanged(CurLine);
  Inc(CurCol, Length(c));
  Inc(DocRev);
  LineDirty[CurLine] := True;
  Modified := True;
end;

procedure ToggleOverwrite;
begin
  FlushOvRun;
  Overwrite := not Overwrite;
  ApplyCursorShape;   { block <-> underscore, live }
end;

procedure InsertNewline;
var line, rest: string;
  i: Integer;
begin
  TapeRecord(CurLine, CurCol, '', #10, Modified);   { #10 = the break, not a document byte }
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
  FenceInvalidateFrom(CurLine + 1);   { F3: lines from the split down shift }
  { the split line and every line pushed down must be redrawn }
  for i := CurLine to High(LineDirty) do LineDirty[i] := True;
  Inc(CurLine);
  CurCol := 0;
  Modified := True;
  { The split line is now CurLine-1 and CurLine: re-wrap just those two. }
  if WrapOn then RMSplit(CurLine - 1);
end;

procedure DoBackspace;
var line, prev: string;
  start: Integer;
  did: Boolean;
begin
  did := True;
  if CurCol > 0 then
  begin
    line := Lines[CurLine];
    { delete the WHOLE character before the cursor, including every
      continuation byte of a multi-byte UTF-8 sequence }
    start := CurCol;
    while (start > 1) and IsCont(Ord(line[start])) do Dec(start);
    TapeRecord(CurLine, start - 1, Copy(line, start, CurCol - start + 1), '', Modified);
    EditIdx := CurLine;
    EditOldLen := Length(line);
    Lines[CurLine] := Copy(line, 1, start-1) + Copy(line, CurCol+1, MaxInt);
    if WrapOn then RMLineChanged(CurLine);
    CurCol := start-1;
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end
  else if CurLine > 0 then
  begin
    prev := Lines[CurLine-1];
    TapeRecord(CurLine - 1, Length(prev), #10, '', Modified);
    Lines[CurLine-1] := prev + Lines[CurLine];
    CurCol := Length(prev);
    Dec(CurLine);
    DeleteLine(CurLine+1);
    { The joined line is CurLine: re-wrap it, fold the two counts into one. }
    if WrapOn then RMJoin(CurLine);
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end
  else did := False;   { cursor at the start of the document: nothing to delete }
  { T37: a no-op must not set Modified -- Backspace on a fresh document must leave it
    untouched, or File|Exit lies about it. }
  if did then Modified := True;
end;

procedure DoDelete;
var line: string;
  n: Integer;
  did: Boolean;
begin
  did := True;
  line := Lines[CurLine];
  if CurCol < Length(line) then
  begin
    { delete the WHOLE character at the cursor (full UTF-8 sequence) }
    n := Utf8CharLen(Ord(line[CurCol+1]));
    if CurCol + n > Length(line) then n := Length(line) - CurCol;
    TapeRecord(CurLine, CurCol, Copy(line, CurCol+1, n), '', Modified);
    EditIdx := CurLine;
    EditOldLen := Length(line);
    Lines[CurLine] := Copy(line, 1, CurCol) + Copy(line, CurCol+n+1, MaxInt);
    if WrapOn then RMLineChanged(CurLine);
    Inc(DocRev);
    LineDirty[CurLine] := True;
  end
  else if CurLine < High(Lines) then
  begin
    TapeRecord(CurLine, CurCol, #10, '', Modified);
    EditIdx := -1;
    Lines[CurLine] := line + Lines[CurLine+1];
    DeleteLine(CurLine+1);
    { The joined line is CurLine: re-wrap it, fold the two counts into one. }
    if WrapOn then RMJoin(CurLine);
    LineDirty[CurLine] := True;
  end
  else did := False;   { cursor at the very end of the document }
  { T37: as in DoBackspace, a no-op must not set Modified. }
  if did then Modified := True;
end;

function WordChar(b: Byte): Boolean; forward;   { defined with the mouse word helpers }

{ The $7F word-delete chord deletes the word LEFT of the cursor: the measured
  producer of AL=$7F is Ctrl+Backspace (KEYDUMP, DOS 6.22, 2026-12-17 -- Ctrl+Del
  emits NO key event on this stack at all). Mirrors MoveWordLeft's walk: past the
  run of whitespace/punctuation, then the word. In-line only: never joins lines. }
procedure DoWordDeleteLeft;
var line: string;
  b, s: Integer;
  did: Boolean;
begin
  did := True;
  line := Lines[CurLine];
  if CurCol = 0 then did := False
  else
  begin
    b := CurCol;   { 1-based index of the byte just LEFT of the caret }
    while (b > 0) and not WordChar(Ord(line[b])) do Dec(b);
    while (b > 0) and WordChar(Ord(line[b])) do Dec(b);
    { b now IS the 0-based index of the word's first byte (the loop tests line[b],
      the byte at 0-based b-1, and steps back past it) -- no adjustment. }
    if b < CurCol then
    begin
      { The splice below deletes from 0-based b-1 (it eats the byte left of the
        word too) through CurCol-1, so the tape must record exactly that span or
        undo re-inserts one byte right. s = the deletion start; the clamp covers a
        word starting at column 0 (there b-1 = -1; Copy(line,1,0) = '' matches a
        record from 0). } 
      s := b - 1;
      if s < 0 then s := 0;
      TapeRecord(CurLine, s, Copy(line, s+1, CurCol - s), '', Modified);
      EditIdx := CurLine;
      EditOldLen := Length(line);
      Lines[CurLine] := Copy(line, 1, b-1) + Copy(line, CurCol+1, MaxInt);
      if WrapOn then RMLineChanged(CurLine);
      CurCol := s;   { caret at the deletion start, where the deleted text was }
      Inc(DocRev);
      LineDirty[CurLine] := True;
    end
    else did := False;   { only whitespace to the left: nothing to delete }
  end;
  { T37: a no-op must not set Modified, as in DoDelete. }
  if did then Modified := True;
end;

{ The tape owns the patch, the cursor and the Modified flag; the editor owns every
  cache the patch invalidates -- line lengths, the longest-line cache, the dirty rows. }
procedure SyncAfterPatch;
begin
  if Length(LineDirty) <> Length(Lines) then SetLength(LineDirty, Length(Lines));
  EditIdx := -1;
  MaxLenCache := -1;
  Inc(DocRev);
  { F3: a patch may reshape any lines and carries no anchor line here, so the
    fence chain restarts from 0 -- one chain from line 0 on the next repaint
    (worst case ~32 KB doc at the very bottom: a fraction of a second; undo
    and paste are deliberate actions, not per-keystroke). Refinement path if
    it ever matters: pass the patch's anchor line and invalidate from there. }
  FenceW := 0;
  MarkAllDirty;      { also blanks the tail rows a shortened document uncovers }
  SelClear;          { the anchor can only dangle now }
  { A patch may have reshaped several lines (paste, undo, redo, selection
    replace): the cheap single-line hooks do not own that shape, so rebuild. }
  if WrapOn then RMRebuild;
end;

procedure DoUndo;
var l, c: Integer;
  m: Boolean;
begin
  FlushOvRun;   { the run's patch must be on the tape before anything pops }
  if not TapeUndo(Lines, l, c, m) then
  begin
    StatusMsg := 'Nothing to undo';
    Exit;
  end;
  CurLine := l; CurCol := c;
  Modified := m;
  SyncAfterPatch;
  StatusMsg := 'Undo';
end;

procedure DoRedo;
var l, c: Integer;
  m: Boolean;
begin
  FlushOvRun;   { as in DoUndo: commit the pending run first }
  if not TapeRedo(Lines, l, c, m) then
  begin
    StatusMsg := 'Nothing to redo';
    Exit;
  end;
  CurLine := l; CurCol := c;
  Modified := m;
  SyncAfterPatch;
  StatusMsg := 'Redo';
end;

{ Move the caret by `delta` display rows, keeping its x-position (the column
  within its row). Up/Down pass +-/1; PgUp/PgDn pass +-/visH. The target row's
  start column plus the current in-row column is the target's merged offset, which
  MergedOffsetToCaret turns back into (line, byte). }
procedure MoveToRow(delta: LongInt);
var colInRow: Integer;
  targetRow: LongInt;
begin
  CaretPos(targetRow, colInRow);
  Inc(targetRow, delta);
  if targetRow < 0 then targetRow := 0;
  if targetRow >= RowTotal then targetRow := RowTotal - 1;
  MergedOffsetToCaret(ParaOfRow(targetRow), RowStartCol[targetRow] + colInRow,
    CurLine, CurCol);
end;

procedure MoveUp;
begin
  if WrapOn then
    MoveToRow(-1)
  else if CurLine > 0 then
  begin
    Dec(CurLine);
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

procedure MoveDown;
begin
  if WrapOn then
    MoveToRow(1)
  else if CurLine < High(Lines) then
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
  if WrapOn then
    MoveToRow(-visH)
  else
  begin
    if CurLine >= visH then
      Dec(CurLine, visH)
    else
      CurLine := 0;
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

procedure MovePgDn;
var visH: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  if WrapOn then
    MoveToRow(visH)
  else
  begin
    Inc(CurLine, visH);
    if CurLine > High(Lines) then CurLine := High(Lines);
    if CurCol > Length(Lines[CurLine]) then CurCol := Length(Lines[CurLine]);
  end;
end;

{ The selection is a range, not a copy: an anchor and the cursor, rendered inverse.
  Both ends come from the Move* code, which clamps them, so nothing here re-derives. }

procedure SelNorm(out loLine, loCol, hiLine, hiCol: Integer);
begin
  if (SelLine < CurLine) or ((SelLine = CurLine) and (SelCol <= CurCol)) then
  begin
    loLine := SelLine; loCol := SelCol;
    hiLine := CurLine; hiCol := CurCol;
  end
  else
  begin
    loLine := CurLine; loCol := CurCol;
    hiLine := SelLine; hiCol := SelCol;
  end;
end;

{ Document rows that can hold a selected cell. lo > hi means no selection. }
procedure SelRowRange(out lo, hi: Integer);
var loLine, loCol, hiLine, hiCol: Integer;
begin
  lo := 1; hi := 0;
  if not SelOn then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  if (loLine = hiLine) and (loCol = hiCol) then Exit;
  lo := loLine; hi := hiLine;
end;

{ True when the selection spans something: an anchor sitting under the cursor is not a
  selection, and it is what Cut/Copy and the Edit menu gate on. }
function SelHasSpan: Boolean;
var loLine, loCol, hiLine, hiCol: Integer;
begin
  Result := False;
  if not SelOn then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  Result := (loLine <> hiLine) or (loCol <> hiCol);
end;

{ Document bytes the selection covers, breaks not counted. Length() is O(1), so this is
  O(rows) and cheap enough to call from the status line on every repaint. }
function SelByteCount: Integer;
var loLine, loCol, hiLine, hiCol, j: Integer;
begin
  Result := 0;
  if not SelHasSpan then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  if loLine = hiLine then begin Result := hiCol - loCol; Exit; end;
  Result := Length(Lines[loLine]) - loCol + hiCol;
  for j := loLine + 1 to hiLine - 1 do Inc(Result, Length(Lines[j]));
end;

{ Bytes [lo,hi) of display row j that are selected, or an empty span. Normalises per call
  instead of caching a span, so no cursor move can leave a stale one behind. }
procedure SelSpanFor(j, lineLen: Integer; out lo, hi: Integer);
var loLine, loCol, hiLine, hiCol: Integer;
begin
  lo := 0; hi := 0;
  if not SelOn then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  if (j < loLine) or (j > hiLine) then Exit;
  if loLine = hiLine then
  begin
    lo := loCol; hi := hiCol;          { both ends on this row, already in order }
  end
  else if j = loLine then
  begin
    lo := loCol; hi := lineLen;
  end
  else if j = hiLine then
  begin
    lo := 0; hi := hiCol;
  end
  else
  begin
    lo := 0; hi := lineLen;             { a whole row in the middle }
  end;
  if lo > lineLen then lo := lineLen;
  if hi > lineLen then hi := lineLen;
end;

{ Dirty the UNION of painted-before and painted-now: clearing has an empty new range and
  still must repaint what it shaded, so guarding on the new range leaves stale inverse. }
procedure SelRepaint;
var nlo, nhi, lo, hi, i, p: Integer;
begin
  SelRowRange(nlo, nhi);
  lo := nlo; hi := nhi;
  if SelPainted then
  begin
    if SelPaintLo < lo then lo := SelPaintLo;
    if SelPaintHi > hi then hi := SelPaintHi;
  end;
  if lo <= hi then
  begin
    if WrapOn then
    begin
      { A display row is owned by the line holding its start but shows the next
        line's text too: dirty whole paragraphs or rows never repaint. }
      p := ParaOf(lo);
      lo := ParaStartLine[p];
      p := ParaOf(hi);
      if p + 1 < Length(ParaStartLine) then hi := ParaStartLine[p + 1] - 1
      else hi := Length(Lines) - 1;
    end;
    if hi > High(LineDirty) then hi := High(LineDirty);
    for i := lo to hi do LineDirty[i] := True;
  end;
  SelPainted := nlo <= nhi;
  if SelPainted then
  begin
    SelPaintLo := nlo;
    SelPaintHi := nhi;
  end;
end;

procedure SelAnchor;
begin
  if not SelOn then
  begin
    SelOn   := True;
    SelLine := CurLine;
    SelCol  := CurCol;
  end;
end;

procedure SelClear;
begin
  if not (SelOn or SelPainted) then Exit;
  SelOn := False;
  SelRepaint;
end;

{ Ctrl+motion helpers live below WordChar (they share its word predicate). }
procedure MoveWordLeft; forward;
procedure MoveWordRight; forward;
procedure MoveGrafUp; forward;
procedure MoveGrafDown; forward;

const
  MV_UP = 0; MV_DOWN = 1; MV_LEFT = 2; MV_RIGHT = 3;
  MV_HOME = 4; MV_END = 5; MV_PGUP = 6; MV_PGDN = 7;
  MV_WORDLEFT = 8; MV_WORDRIGHT = 9;
  MV_GRAFUP = 10; MV_GRAFDOWN = 11;

{ Shift held: anchor if needed, move, and collapse if the cursor lands back on the
  anchor. Plain motion drops the selection before moving. }
procedure MoveSel(extend: Boolean; which: Byte);
begin
  if extend then SelAnchor
  else SelClear;
  case which of
    MV_UP:    MoveUp;
    MV_DOWN:  MoveDown;
    MV_LEFT:  MoveLeft;
    MV_RIGHT: MoveRight;
    MV_HOME:  MoveHome;
    MV_END:   MoveEnd;
    MV_PGUP:  MovePgUp;
    MV_PGDN:  MovePgDn;
    MV_WORDLEFT:  MoveWordLeft;
    MV_WORDRIGHT: MoveWordRight;
    MV_GRAFUP:    MoveGrafUp;
    MV_GRAFDOWN:  MoveGrafDown;
  end;
  if extend and SelOn and (SelLine = CurLine) and (SelCol = CurCol) then
    SelOn := False;   { met again at the anchor: nothing to paint }
  SelRepaint;
end;

{ Mouse, text area. The behaviour baseline is MS-DOS EDIT's mouse table
  (Using MS-DOS 6.22, Table 15.1): a click positions the cursor, a drag
  selects, a double-click selects the word. The right button does nothing -
  EDIT gives it context help, which we have no equivalent of yet, so it is
  deliberately unclaimed. }

const
  DBL_TICKS = 9;   { second press within ~0.5 s of the first (BIOS ticks are ~18/s) }
  DBL_COLS  = 2;   { ...and within this many columns, same row }

{ Cell -> caret, mirroring DrawTextArea: screen row r is document line
  VScroll+(r-EDIT_TOP), and screen column c is that line's visual column
  VCols(line,HScroll)+(c-EDIT_LEFT). Deriving it any other way puts the caret on
  the wrong glyph as soon as a TAB or a horizontal scroll is in play. }
procedure PlaceCaretAtCell(col, row: Integer);
var j, cell, vcol: Integer;
  drow: LongInt;
  line: string;
begin
  if WrapOn then
  begin
    { display row -> merged offset: the row's start column + the clicked cell
      (HScroll is inert when wrapped); MergedOffsetToCaret turns it into
      (line, byte). }
    drow := VScroll + (row - EDIT_TOP);
    if drow < 0 then drow := 0;
    if drow >= RowTotal then drow := RowTotal - 1;
    cell := col - EDIT_LEFT;
    if cell < 0 then cell := 0;
    MergedOffsetToCaret(ParaOfRow(drow), RowStartCol[drow] + cell,
      CurLine, CurCol);
  end
  else
  begin
    j := VScroll + (row - EDIT_TOP);
    if j < 0 then j := 0;
    if j > High(Lines) then j := High(Lines);
    CurLine := j;
    line := Lines[CurLine];
    cell := col - EDIT_LEFT;
    if cell < 0 then cell := 0;
    vcol := VCols(line, HScroll) + cell;
    CurCol := ByteAtCol(line, vcol) - 1;   { ByteAtCol is 1-based, CurCol counts bytes before }
    if CurCol > Length(line) then CurCol := Length(line);
  end;
end;

function WordChar(b: Byte): Boolean;
begin
  Result := ((b >= Ord('A')) and (b <= Ord('Z'))) or
            ((b >= Ord('a')) and (b <= Ord('z'))) or
            ((b >= Ord('0')) and (b <= Ord('9'))) or
            (b = Ord('_')) or IsCont(b);   { keep a UTF-8 sequence in one word }
end;

{ The word under the caret: anchor at its first byte, caret past its last. A
  click on punctuation selects nothing, which is what EDIT does. }
procedure SelectWordAtCaret;
var line: string; s, e, p: Integer;
begin
  line := Lines[CurLine];
  if Length(line) = 0 then Exit;
  s := CurCol + 1;
  if s > Length(line) then s := Length(line);   { clicked past EOL: the last character }
  while (s > 1) and IsCont(Ord(line[s])) do Dec(s);
  if not WordChar(Ord(line[s])) then Exit;
  { Back up over the REST of the word. Without this a click mid-word selected only
    the letters from the caret to the word end. Step to the previous character's
    LEAD byte before testing it, so a UTF-8 sequence is never split. }
  while (s > 1) do
  begin
    p := s - 1;
    while (p > 1) and IsCont(Ord(line[p])) do Dec(p);
    if not WordChar(Ord(line[p])) then Break;
    s := p;
  end;
  e := s;
  while (e < Length(line)) and WordChar(Ord(line[e+1])) do Inc(e);
  CurCol := s - 1;
  SelAnchor;
  CurCol := e;
  SelRepaint;
end;

{ Ctrl+right: past the rest of this word, past the run that separates words, landing
  on the next word's first byte; crosses line ends (blank lines included) and stops
  at the document end. Ctrl+left mirrors it, including crossing to the line above. }
procedure MoveWordRight;
var line: string;
  b: Integer;
begin
  repeat
    line := Lines[CurLine];
    b := CurCol;
    while (b < Length(line)) and WordChar(Ord(line[b+1])) do Inc(b);
    while (b < Length(line)) and not WordChar(Ord(line[b+1])) do Inc(b);
    if b < Length(line) then
    begin
      CurCol := b;
      Exit;
    end;
    if CurLine < High(Lines) then Inc(CurLine)
    else begin CurCol := Length(line); Exit; end;
  until False;
end;

procedure MoveWordLeft;
var line: string;
  b: Integer;
begin
  if CurCol > 0 then
  begin
    line := Lines[CurLine];
    b := CurCol;   { index of the byte just LEFT of the caret }
  end
  else
  begin
    if CurLine = 0 then Exit;
    Dec(CurLine);
    line := Lines[CurLine];
    b := Length(line);
  end;
  while (b > 0) and not WordChar(Ord(line[b])) do Dec(b);
  while (b > 0) and WordChar(Ord(line[b])) do Dec(b);
  CurCol := b;
end;

{ Ctrl+up/down (Ctrl+Home/End carry the SAME BIOS scans, $77/$75): previous/next
  graf -- a graf is a run of non-blank lines, blank lines the separators, the wrap
  model's paragraph definition. The column rides along, clamped to the target line;
  at a document edge the caret clamps to the last/first line. }
procedure MoveGrafDown;
var i: Integer;
begin
  i := CurLine;
  while (i <= High(Lines)) and not LineIsBlank(Lines[i]) do Inc(i);
  while (i <= High(Lines)) and LineIsBlank(Lines[i]) do Inc(i);
  if i > High(Lines) then i := High(Lines);
  CurLine := i;
  if CurCol > Length(Lines[i]) then CurCol := Length(Lines[i]);
end;

procedure MoveGrafUp;
var i: Integer;
begin
  i := CurLine;
  while (i >= 0) and not LineIsBlank(Lines[i]) do Dec(i);   { top of this graf }
  while (i >= 0) and LineIsBlank(Lines[i]) do Dec(i);       { the separator above }
  while (i >= 0) and not LineIsBlank(Lines[i]) do Dec(i);   { top of the one before }
  Inc(i);
  if i < 0 then i := 0;
  CurLine := i;
  if CurCol > Length(Lines[i]) then CurCol := Length(Lines[i]);
end;

{ Ctrl+A: the whole document as one selection. }
procedure DoSelectAll;
begin
  SelOn := True;
  SelLine := 0; SelCol := 0;
  CurLine := High(Lines); CurCol := Length(Lines[High(Lines)]);
  SelRepaint;
end;

{ Move the view to display row `want` (line `want` with wrap off), carrying the
  caret with it. UpdateScroll runs after every event and snaps VScroll back to keep
  the caret visible, so a view move that leaves the caret behind is silently undone. }
procedure SetVScroll(want: LongInt);
begin
  if want < 0 then want := 0;
  if WrapOn then
  begin
    if want > RowTotal - 1 then want := RowTotal - 1;
    VScroll := want;
    ClampCaretToViewport;
  end
  else
  begin
    if want > High(Lines) then want := High(Lines);
    VScroll := want;
    CarryCaretInView;
  end;
end;

{ Move the horizontal view to byte `b` of the caret's line -- the unit HScroll is kept
  in, which makes this the exact inverse of DrawHScrollBar's thumb map. }
procedure SetHByte(b: Integer);
var line: string;
begin
  line := Lines[CurLine];
  if b < 0 then b := 0;
  if b > Length(line) then b := Length(line);
  while (b > 1) and IsCont(Ord(line[b])) do Dec(b);   { never split a UTF-8 sequence }
  HScroll := b;
  if HScroll > CurCol then CurCol := HScroll;         { carry the caret to the left edge }
end;

{ Wheel scroll. The view moves under the caret and the caret is carried with it,
  as Page Up/Down carry it: leave the caret outside the window and UpdateScroll
  snaps the scroll straight back, which reads as a wheel that does nothing. }
procedure WheelScroll;
var visH: Integer;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  while MouseWheelAcc > 0 do     { WheelAPI: positive = rolled down/away from the user }
  begin
    Dec(MouseWheelAcc);
    { The begin/end is load-bearing: without it the else binds to the INNER if,
      so the wrap-off branch never runs and the wheel is dead with wrap off. }
    if WrapOn then
    begin
      if VScroll + visH - 1 < RowTotal - 1 then Inc(VScroll);
    end
    else if VScroll + visH - 1 < High(Lines) then Inc(VScroll);
  end;
  while MouseWheelAcc < 0 do
  begin
    Inc(MouseWheelAcc);
    if VScroll > 0 then Dec(VScroll);
  end;
  if WrapOn then
    ClampCaretToViewport
  else
    CarryCaretInView;
end;

procedure HandleMouseText;
var visH: Integer;
begin
  case MouseEvt of
    ME_PRESS:
      begin
        if (MousePressTick >= 0) and
           (BiosTicks - MousePressTick <= DBL_TICKS) and
           (MousePressRow = MouseRow) and
           (Abs(MousePressCol - MouseCol) <= DBL_COLS) then
        begin
          SelClear;
          PlaceCaretAtCell(MouseCol, MouseRow);
          SelectWordAtCaret;
          MousePressTick := -1000;   { a third click is not another double-click }
        end
        else
        begin
          SelClear;                          { a plain click drops the selection }
          PlaceCaretAtCell(MouseCol, MouseRow);
          SelAnchor;                         { the press point is the drag anchor }
          SelRepaint;
          MousePressTick := BiosTicks;
          MousePressCol := MouseCol;
          MousePressRow := MouseRow;
        end;
      end;
    ME_DRAG:
      begin
        { Dragging onto the top or bottom text row scrolls, so a selection can run
          past one screen; UpdateScroll marks everything dirty when VScroll moves. }
        visH := EDIT_BOTTOM - EDIT_TOP + 1;
        if (MouseRow <= EDIT_TOP) and (VScroll > 0) then
          Dec(VScroll)
        else if (MouseRow >= EDIT_BOTTOM) then
          { begin/end is load-bearing, as in WheelScroll: without it the else binds
            to the inner if and the wrap-off branch never runs. }
          if WrapOn then
          begin
            if VScroll + visH - 1 < RowTotal - 1 then Inc(VScroll);
          end
          else if VScroll + visH - 1 < High(Lines) then Inc(VScroll);
        PlaceCaretAtCell(MouseCol, MouseRow);
        SelRepaint;
      end;
    ME_RELEASE:
      begin
        if SelOn and not SelHasSpan then SelOn := False;  { anchor met the caret again }
      end;
  end;
end;

{ The chrome's claim on an event: menu bar, popdown, flyout, scrollbars. Defined with
  the menu layer it mirrors, so it can reuse the geometry helpers there. }
function HandleMouseChrome: Boolean; forward;
{ The modal layers own their own hit boxes, defined beside the code that paints them. }
procedure HandleMouseBrowser; forward;
procedure HandleMouseDialog; forward;
procedure WheelBrowser; forward;

{ One place where a mouse event meets the UI state, mirroring the keyboard
  dispatch in the main loop. }
procedure HandleMouseEvent;
begin
  FlushOvRun;   { any pointer event moves the caret or the layers: the run ends }
  if MouseEvt = ME_WHEEL then
  begin
    { Whatever takes the wheel must CONSUME MouseWheelAcc. The poll re-raises ME_WHEEL
      for as long as the accumulator is non-zero, so a count left behind by a layer that
      does not scroll bursts through the text the moment that layer closes. }
    if InBrowser then WheelBrowser
    else if InMenu or InMenuBar or InHelp or InAbout then MouseWheelAcc := 0
    else WheelScroll;
    Exit;
  end;
  { Modal layers first: a click must never reach the menu bar or the text THROUGH a box.
    Help/About are tested BEFORE the browser because they can open on top of it (the
    browser's Help button), and the topmost layer is the one that must take the event. }
  if InHelp or InAbout then begin HandleMouseDialog; Exit; end;
  if InBrowser then begin HandleMouseBrowser; Exit; end;
  { A release falls through to the text even from the chrome: it ends the gesture the
    press started, wherever the pointer happened to be when the button came up. }
  if (MouseEvt <> ME_RELEASE) and HandleMouseChrome then Exit;
  if (MouseRow < EDIT_TOP) or (MouseRow > EDIT_BOTTOM) or
     (MouseCol < EDIT_LEFT) or (MouseCol > EDIT_RIGHT) then Exit;
  HandleMouseText;
end;

{ A keystroke over a selection REPLACES it: one patch carries the whole removed span, so
  one Ctrl+Z brings the selection back exactly. False = nothing replaced; caller edits. }
function EditSelection(const Inserted: string): Boolean;
var loLine, loCol, hiLine, hiCol, l, c: Integer;
  rm: string;
  wasMod: Boolean;
begin
  Result := False;
  if not SelOn then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  if (loLine = hiLine) and (loCol = hiCol) then Exit;
  rm := SpanText(Lines, loLine, loCol, hiLine, hiCol);
  wasMod := Modified;
  if not SplicePatch(Lines, loLine, loCol, rm, Inserted, l, c) then
  begin
    SelClear;
    Exit;                      { refused: record nothing, leave the tape truthful }
  end;
  TapeRecord(loLine, loCol, rm, Inserted, wasMod);
  CurLine := l;
  CurCol := c;
  Modified := True;
  SyncAfterPatch;              { resizes LineDirty, bumps the caches, drops the selection }
  Result := True;
end;

{ Clipboard (T33). Cut and Paste are one patch each, so undo/redo come for free: a paste
  is an Inserted that may carry #10 breaks, the shape SplicePatch already owns. Copying
  or cutting with no selection refuses -- line-mode copy is deliberately not here. }

procedure DoCopy;
var loLine, loCol, hiLine, hiCol: Integer;
begin
  if not SelHasSpan then begin StatusMsg := 'Nothing selected'; Exit; end;
  SelNorm(loLine, loCol, hiLine, hiCol);
  ClipText := SpanText(Lines, loLine, loCol, hiLine, hiCol);
  StatusMsg := 'Copied';    { the selection stays marked: it is what was copied }
end;

procedure DoCut;
var loLine, loCol, hiLine, hiCol: Integer;
  s: string;
begin
  if not SelHasSpan then begin StatusMsg := 'Nothing selected'; Exit; end;
  SelNorm(loLine, loCol, hiLine, hiCol);
  s := SpanText(Lines, loLine, loCol, hiLine, hiCol);
  { the clipboard only changes if the delete actually landed }
  if EditSelection('') then begin ClipText := s; StatusMsg := 'Cut' end
  else StatusMsg := 'Cut failed';
end;

procedure DoPaste;
var l, c: Integer;
  wasMod: Boolean;
begin
  if ClipText = '' then begin StatusMsg := 'Clipboard empty'; Exit; end;
  if SelHasSpan then          { over a selection the clipboard replaces it, as typing does }
  begin
    if EditSelection(ClipText) then StatusMsg := 'Pasted'
    else StatusMsg := 'Paste failed';
    Exit;
  end;
  wasMod := Modified;
  if not SplicePatch(Lines, CurLine, CurCol, '', ClipText, l, c) then
  begin
    StatusMsg := 'Paste failed';
    Exit;
  end;
  TapeNoCoalesce;                       { a pasted block is its own undo unit }
  TapeRecord(CurLine, CurCol, '', ClipText, wasMod);
  CurLine := l;
  CurCol := c;
  Modified := True;
  SyncAfterPatch;
  StatusMsg := 'Pasted';
end;

{ Find / replace (Ctrl+F / Find and replace).
  Single-line, forward or backward from the caret, wrap-around. The case flag
  picks the fold (PosCI ASCII fold / PosCS exact); whole-word mode rejects a hit
  touching a word char. The document is UTF-8 bytes; non-ASCII matches exactly.
  The match IS the selection, so a hit shades like a Shift-arrow span. }

const
  { Field width in characters; also the input cap. }
  FIND_FIELD_MAX = 32;

{ Case-insensitive Pos: A-Z folds to lowercase, every other byte compares
  exactly. 1-based hit column, 0 = none. }
function PosCI(const needle, hay: string; From: Integer): Integer;
var n, h, i, j: Integer;
  c1, c2: Char;
begin
  Result := 0;
  n := Length(needle);
  h := Length(hay);
  if (n = 0) or (n > h) or (From < 1) or (From > h - n + 1) then Exit;
  for i := From to h - n + 1 do
  begin
    j := 1;
    while j <= n do
    begin
      c1 := hay[i + j - 1];
      c2 := needle[j];
      if (c1 >= 'A') and (c1 <= 'Z') then c1 := Chr(Ord(c1) + 32);
      if (c2 >= 'A') and (c2 <= 'Z') then c2 := Chr(Ord(c2) + 32);
      if c1 <> c2 then Break;
      Inc(j);
    end;
    if j > n then
    begin
      Result := i;
      Exit;
    end;
  end;
end;

{ Case-sensitive twin of PosCI: exact byte compare, same From semantics. The
  built-in Pos has no From, and a Copy-based workaround would allocate per probe. }
function PosCS(const needle, hay: string; From: Integer): Integer;
var n, h, i, j: Integer;
  c1, c2: Char;
begin
  Result := 0;
  n := Length(needle);
  h := Length(hay);
  if (n = 0) or (n > h) or (From < 1) or (From > h - n + 1) then Exit;
  for i := From to h - n + 1 do
  begin
    j := 1;
    while j <= n do
    begin
      c1 := hay[i + j - 1];
      c2 := needle[j];
      if c1 <> c2 then Break;
      Inc(j);
    end;
    if j > n then
    begin
      Result := i;
      Exit;
    end;
  end;
end;

{ The case flag picks the fold; one branch per line, not per char. }
function FindPos(const needle, hay: string; From: Integer): Integer;
begin
  if FindCaseSensitive then
    Result := PosCS(needle, hay, From)
  else
    Result := PosCI(needle, hay, From);
end;

{ A byte is a word char if WordChar says so or it is any UTF-8 byte >= $80: any
  non-ASCII character is a word char, so a match touching one is not whole-word
  (WordChar alone misses lead bytes $C2-$F4). }
function FindWordByte(b: Byte): Boolean;
begin
  Result := WordChar(b) or (b >= $80);
end;

{ col1 = the 1-based hit start, n = the needle length. }
function WholeWordAt(line, col1, n: Integer): Boolean;
var l: string;
begin
  l := Lines[line];
  if (col1 > 1) and FindWordByte(Ord(l[col1 - 1])) then
    Exit(False);
  if (col1 + n <= Length(l)) and FindWordByte(Ord(l[col1 + n])) then
    Exit(False);
  Result := True;
end;

{ Last = the highest 1-based start to consider (inclusive); the greatest hit at
  or before it, 0 = none. The backward twin of PosCI/PosCS for Prev. }
function PosPrev(const needle, hay: string; Last: Integer): Integer;
var n, h, s, j: Integer;
  c1, c2: Char;
begin
  Result := 0;
  n := Length(needle);
  h := Length(hay);
  if (n = 0) or (n > h) then Exit;
  if Last > h - n + 1 then Last := h - n + 1;
  for s := Last downto 1 do
  begin
    j := 1;
    while j <= n do
    begin
      c1 := hay[s + j - 1];
      c2 := needle[j];
      if FindCaseSensitive then
      begin
        if c1 <> c2 then Break;
      end
      else
      begin
        if (c1 >= 'A') and (c1 <= 'Z') then c1 := Chr(Ord(c1) + 32);
        if (c2 >= 'A') and (c2 <= 'Z') then c2 := Chr(Ord(c2) + 32);
        if c1 <> c2 then Break;
      end;
      Inc(j);
    end;
    if j > n then
    begin
      Result := s;
      Exit;
    end;
  end;
end;

{ One bounded forward pass: the rest of FromLine, the following lines, then a
  wrap to line 0 that stops before the start position, so a hit-free document
  costs exactly one scan. Whole-word mode skips a rejected hit and resumes just
  past its start. Columns are 0-based. }
function FindNext(const needle: string; FromLine, FromCol: Integer;
  out HitLine, HitCol: Integer): Boolean;
var i, c, n: Integer;
begin
  Result := False;
  if (needle = '') or (Length(Lines) = 0) then Exit;
  n := Length(needle);
  i := FromLine;
  while True do
  begin
    if i = FromLine then c := FindPos(needle, Lines[i], FromCol + 1)
    else c := FindPos(needle, Lines[i], 1);
    while (c <> 0) and FindWholeWord and not WholeWordAt(i, c, n) do
      c := FindPos(needle, Lines[i], c + 1);
    if c <> 0 then
    begin
      HitLine := i;
      HitCol := c - 1;
      Result := True;
      Exit;
    end;
    Inc(i);
    if i > High(Lines) then i := 0;
    if i = FromLine then Break;
  end;
end;

{ The backward twin of FindNext: on FromLine a hit must START at or before
  FromCol (1-based s <= FromCol), so Prev from a selection start never re-lands
  on the match Next just selected; earlier lines are searched from their ends,
  wrapping to the last line. Columns are 0-based. }
function FindPrev(const needle: string; FromLine, FromCol: Integer;
  out HitLine, HitCol: Integer): Boolean;
var i, c, n: Integer;
begin
  Result := False;
  if (needle = '') or (Length(Lines) = 0) then Exit;
  n := Length(needle);
  i := FromLine;
  while True do
  begin
    if i = FromLine then c := PosPrev(needle, Lines[i], FromCol)
    else c := PosPrev(needle, Lines[i], Length(Lines[i]));
    while (c <> 0) and FindWholeWord and not WholeWordAt(i, c, n) do
      c := PosPrev(needle, Lines[i], c - 1);
    if c <> 0 then
    begin
      HitLine := i;
      HitCol := c - 1;
      Result := True;
      Exit;
    end;
    Dec(i);
    if i < 0 then i := High(Lines);
    if i = FromLine then Break;
  end;
end;

{ The selection IS the match: anchor + caret + one repaint, the same
  programmatic pattern the format ops use to re-select their span. }
procedure SelectSpan(loLine, loCol, hiLine, hiCol: Integer);
begin
  SelOn := True;
  SelLine := loLine; SelCol := loCol;
  CurLine := hiLine; CurCol := hiCol;
  SelRepaint;
end;

{ Defined with the other dialogs, below the paint code it needs. One dialog serves
  both Find and Find-and-replace (user 2026-12-08: the two must be the same UI). } 
procedure FindReplaceDialog; forward;

{ Ctrl+F Find: a single-line selection preempts the remembered text, then the
  modal dialog walks hits from the caret. }
procedure DoFind;
var loLine, loCol, hiLine, hiCol: Integer;
begin
  if SelHasSpan then
  begin
    SelNorm(loLine, loCol, hiLine, hiCol);
    if loLine = hiLine then
    begin
      FindText := SpanText(Lines, loLine, loCol, hiLine, hiCol);
      if Length(FindText) > FIND_FIELD_MAX then
        SetLength(FindText, FIND_FIELD_MAX);
    end;
  end;
  FindReplaceDialog;
end;

{ Find and replace (R accelerator): same prefill as Find (a single-line selection
  preempts the Find field, the Replace field keeps its remembered text); the same dialog. }
procedure DoReplace;
var loLine, loCol, hiLine, hiCol: Integer;
begin
  if SelHasSpan then
  begin
    SelNorm(loLine, loCol, hiLine, hiCol);
    if loLine = hiLine then
    begin
      FindText := SpanText(Lines, loLine, loCol, hiLine, hiCol);
      if Length(FindText) > FIND_FIELD_MAX then
        SetLength(FindText, FIND_FIELD_MAX);
    end;
  end;
  FindReplaceDialog;
end;

{ Format menu: inline Markdown transforms (F4 Phase 2).
  Every op is ONE patch on the undo tape (SplicePatch + TapeRecord), so a single
  Ctrl+Z reverts it. Inline ops TOGGLE: a span already bracketed by the marker on
  both sides is unwrapped, otherwise it is wrapped. With no selection the caret's
  word is the span; with no word, an empty marker pair drops at the caret. A
  multi-line selection is wrapped whole (one patch, no toggle detection). }

{ Byte bounds of the word under the caret on CurLine; lo = hi = CurCol when the
  caret is not on a word (punctuation or whitespace), matching SelectWordAtCaret. }
procedure WordSpanAtCaret(out lo, hi: Integer);
var line: string; s, e, p: Integer;
begin
  lo := CurCol; hi := CurCol;
  line := Lines[CurLine];
  if Length(line) = 0 then Exit;
  s := CurCol + 1;
  if s > Length(line) then s := Length(line);
  while (s > 1) and IsCont(Ord(line[s])) do Dec(s);
  if not WordChar(Ord(line[s])) then Exit;
  while (s > 1) do
  begin
    p := s - 1;
    while (p > 1) and IsCont(Ord(line[p])) do Dec(p);
    if not WordChar(Ord(line[p])) then Break;
    s := p;
  end;
  e := s;
  while (e < Length(line)) and WordChar(Ord(line[e+1])) do Inc(e);
  lo := s - 1;
  hi := e;
end;

{ Word-processor absorption: drop PAIRS of the wrapped marker from content so bolding
  a paragraph that already carries bold yields one span. Character markers pair on
  MAXIMAL runs of exactly the marker's length (applying * never splits a ** run);
  asymmetric pairs (<u>/</u>) match as substrings. Unpaired markers and other kinds
  stay untouched. }
function StripMarkerPairs(const s, preM, postM: string): string;
var i, j, r2, w, mlen, runlen: Integer;
    ch: Char;
    found: Boolean;
begin
  { absorption only removes, so the input length bounds the output: one
    SetLength up front, Move fills, final SetLength truncates -- linear, no
    per-char concat. }
  SetLength(Result, Length(s));
  w := 0;
  mlen := Length(preM);
  if (postM = preM) and (mlen > 0) then
  begin
    { symmetric single-char-family marker: *, **, ~~, ` }
    runlen := mlen;
    ch := preM[1];
    i := 1;
    while i <= Length(s) do
    begin
      if s[i] = ch then
      begin
        r2 := 1;
        while (i + r2 <= Length(s)) and (s[i + r2] = ch) do Inc(r2);
        found := False;
        j := i + r2;
        if r2 = runlen then
          while j + runlen - 1 <= Length(s) do
          begin
            if (s[j] = ch) and ((j + runlen > Length(s)) or (s[j + runlen] <> ch)) and
               ((j = 1) or (s[j - 1] <> ch)) then
            begin
              found := True;
              Break;
            end;
            Inc(j);
          end;
        if found then
        begin
          Move(s[i + r2], Result[w + 1], j - i - r2);
          Inc(w, j - i - r2);
          Inc(i, r2);
          i := j + runlen;
          Continue;
        end;
        Move(s[i], Result[w + 1], r2);
        Inc(w, r2);
        Inc(i, r2);
      end
      else
      begin
        Result[w + 1] := s[i];
        Inc(w);
        Inc(i);
      end;
    end;
    SetLength(Result, w);
    Exit;
  end;
  { asymmetric pair: first preM pairs with the next postM after it }
  i := 1;
  while i <= Length(s) do
  begin
    if Copy(s, i, mlen) = preM then
    begin
      j := i + mlen;
      found := False;
      while j + Length(postM) - 1 <= Length(s) do
      begin
        if Copy(s, j, Length(postM)) = postM then
        begin
          found := True;
          Break;
        end;
        Inc(j);
      end;
      if found then
      begin
        Move(s[i + mlen], Result[w + 1], j - i - mlen);
        Inc(w, j - i - mlen);
        i := j + Length(postM);
        Continue;
      end;
    end;
    Result[w + 1] := s[i];
    Inc(w);
    Inc(i);
  end;
  SetLength(Result, w);
end;

{ Toggle a marker pair around the current span: a span already bracketed on both
  sides is unwrapped, not double-wrapped. Open and close are separate parameters
  because Underline's pair is asymmetric (<u> / </u>). Offsets 0-based, Copy 1-based. }
procedure ToggleInlineMarker(const preM, postM: string);
var loLine, loCol, hiLine, hiCol, l, c, ml, cl: Integer;
    line, rm, ins, old: string;
    pre, post: Boolean;
    wasMod: Boolean;
begin
  if SelHasSpan then
    SelNorm(loLine, loCol, hiLine, hiCol)
  else
  begin
    loLine := CurLine; hiLine := CurLine;
    WordSpanAtCaret(loCol, hiCol);
  end;
  wasMod := Modified;
  ml := Length(preM);
  cl := Length(postM);
  if loLine <> hiLine then
  begin
    { Same bracketing test as the single-line path, applied to the span's first
      and last lines (user, 2026-12-17): a bracketed span unwraps, else wraps. }
    pre  := (loCol >= ml) and (Copy(Lines[loLine], loCol - ml + 1, ml) = preM);
    post := (hiCol + cl <= Length(Lines[hiLine])) and (Copy(Lines[hiLine], hiCol + 1, cl) = postM);
    if pre and post then
    begin
      { unwrap: one patch drops the opening marker, the content and the closing
        marker; the content itself is re-selected, markers excluded. }
      rm  := SpanText(Lines, loLine, loCol - ml, hiLine, hiCol + cl);
      ins := SpanText(Lines, loLine, loCol, hiLine, hiCol);
      if not SplicePatch(Lines, loLine, loCol - ml, rm, ins, l, c) then Exit;
      TapeRecord(loLine, loCol - ml, rm, ins, wasMod);
      CurLine := l; CurCol := c;
      Modified := True; SyncAfterPatch;
      if ins <> '' then
      begin
        { Start shifts left by the dropped opening marker on loLine; the end on
          hiLine does NOT -- its marker sat AFTER the content. }
        SelOn := True;
        SelLine := loLine; SelCol := loCol - ml;
        CurLine := hiLine; CurCol := hiCol;
        SelRepaint;
      end;
      Exit;
    end;
    { wrap the whole thing, one patch }
    rm  := SpanText(Lines, loLine, loCol, hiLine, hiCol);
    old := rm;
    rm  := StripMarkerPairs(rm, preM, postM);
    ins := preM + rm + postM;
    if not SplicePatch(Lines, loLine, loCol, old, ins, l, c) then Exit;
    TapeRecord(loLine, loCol, old, ins, wasMod);
    CurLine := l; CurCol := c;
    Modified := True; SyncAfterPatch;
    { Keep the wrapped content selected (user, 2026-12-17): same rule as the
      single-line path below -- the highlight stays until the caret moves. The
      span excludes both markers; (l, c-cl) is the content end, cl bytes short
      of the insertion end SplicePatch reports. }
    if rm <> '' then
    begin
      SelOn := True;
      SelLine := loLine; SelCol := loCol + Length(preM);
      CurLine := l; CurCol := c - Length(postM);
      SelRepaint;
    end;
    Exit;
  end;
  line := Lines[loLine];
  pre  := (loCol >= ml) and (Copy(line, loCol - ml + 1, ml) = preM);
  post := (hiCol + cl <= Length(line)) and (Copy(line, hiCol + 1, cl) = postM);
  if pre and post then
  begin
    { unwrap: drop BOTH bracketing markers, keep the content. The removed span is
      [loCol-ml, hiCol+cl) -- opening marker, content, closing marker. }
    rm  := Copy(line, loCol - ml + 1, (hiCol + cl) - (loCol - ml));
    ins := Copy(line, loCol + 1, hiCol - loCol);
    if not SplicePatch(Lines, loLine, loCol - ml, rm, ins, l, c) then Exit;
    TapeRecord(loLine, loCol - ml, rm, ins, wasMod);
    CurLine := l; CurCol := loCol - ml;
    Modified := True;
    SyncAfterPatch;
    { Re-select the unwrapped content too (user, 2026-12-17) -- the span now
      sits between bare markers again, so a third press re-wraps it. }
    if ins <> '' then
    begin
      SelOn := True;
      SelLine := loLine; SelCol := loCol - ml;
      CurLine := loLine; CurCol := loCol - ml + Length(ins);
      SelRepaint;
    end;
    Exit;
  end;
  { wrap: absorb same-kind inner pairs, then open + content + close; an empty
    span drops an empty pair. The patch removes `old` (the ORIGINAL span) even
    when absorption made rm shorter. }
  rm  := Copy(line, loCol + 1, hiCol - loCol);
  old := rm;
  rm  := StripMarkerPairs(rm, preM, postM);
  ins := preM + rm + postM;
  if not SplicePatch(Lines, loLine, loCol, old, ins, l, c) then Exit;
  TapeRecord(loLine, loCol, old, ins, wasMod);
  CurLine := l;
  Modified := True;
  SyncAfterPatch;
  { Re-select the absorbed content so a second press unwraps; its end shifts by the
    OPENING marker only -- cl overshoots when asymmetric. }
  if rm <> '' then
  begin
    SelOn := True;
    SelLine := loLine; SelCol := loCol + ml;
    CurLine := loLine; CurCol := loCol + ml + Length(rm);
    SelRepaint;
  end
  else
    CurCol := loCol + ml;
end;

procedure DoStrong;   begin ToggleInlineMarker('**', '**'); end;
procedure DoEmphasis; begin ToggleInlineMarker('*', '*');  end;
procedure DoStrike;   begin ToggleInlineMarker('~~', '~~'); end;
procedure DoCode;     begin ToggleInlineMarker('`', '`');  end;

{ Underline: CommonMark has no underline, so the only form that survives the HTML
  export is the raw-HTML <u>...</u> pair (CommonMark passes inline HTML through). }
procedure DoUnderline; begin ToggleInlineMarker('<u>', '</u>'); end;

{ Hyperlink: wrap the span as [text](url); with no selection drop an empty link.
  The caret lands where the URL (or the link text) goes, so the next key types it. }
procedure DoHyperlink;
var loLine, loCol, hiLine, hiCol, l, c: Integer;
    rm, ins, txt: string;
    wasMod: Boolean;
begin
  wasMod := Modified;
  if SelHasSpan and (SelLine = CurLine) then
  begin
    SelNorm(loLine, loCol, hiLine, hiCol);
    txt := SpanText(Lines, loLine, loCol, hiLine, hiCol);
    rm  := txt;
    ins := '[' + txt + '](url)';
    if not SplicePatch(Lines, loLine, loCol, rm, ins, l, c) then Exit;
    TapeRecord(loLine, loCol, rm, ins, wasMod);
    CurLine := l;
    CurCol  := loCol + 1 + Length(txt) + 1;   { just after the '(' }
  end
  else
  begin
    ins := '[](url)';
    if not SplicePatch(Lines, CurLine, CurCol, '', ins, l, c) then Exit;
    TapeRecord(CurLine, CurCol, '', ins, wasMod);
    CurLine := l;
    CurCol  := CurCol + 1;                     { between the empty [ ] }
  end;
  Modified := True;
  SyncAfterPatch;
  StatusMsg := 'Hyperlink';
end;

{ Insert Image: drop the ![alt](url) tag at the caret. Images are not a DOS
  concern -- this is just the source text the user asked for. }
procedure DoInsertImage;
var l, c: Integer;
    ins: string;
    wasMod: Boolean;
begin
  ins := '![alt](url)';
  wasMod := Modified;
  if SelHasSpan then
  begin
    if not EditSelection(ins) then Exit;
    StatusMsg := 'Image';
    Exit;
  end;
  if not SplicePatch(Lines, CurLine, CurCol, '', ins, l, c) then Exit;
  TapeRecord(CurLine, CurCol, '', ins, wasMod);
  CurLine := l; CurCol := c;
  Modified := True;
  SyncAfterPatch;
  StatusMsg := 'Image';
end;

{ Space or tab -- the only whitespace the flanking tests below care about. }
function IsSpaceC(c: Char): Boolean;
begin
  Result := (c = ' ') or (c = #9);
end;

{ One left-to-right pass, dropping markup that reads as a PAIR: [text](url) ->
  text, ![alt](url) -> alt, <u>text</u> -> text, and a run of * / ~ / ` / _
  (doubles for * ~ _) is dropped when the opener is FOLLOWED by a non-space
  and the closer is PRECEDED by a non-space -- the flanking real emphasis has
  and "2 * 3" does not. _ additionally refuses to pair between two word chars,
  so snake_case survives. A marker with no valid partner (a trailing *, a *
  before a space) is literal and stays. } 
function StripInlinePass(const s: string): string;
var i, j, k, n, run: Integer;
    ch: Char;
    open, close, found: Boolean;
begin
  Result := '';
  n := Length(s);
  i := 1;
  while i <= n do
  begin
    ch := s[i];
    if (ch = '!') and (i + 1 <= n) and (s[i+1] = '[') then
    begin
      j := i + 2;
      while (j <= n) and (s[j] <> ']') do Inc(j);
      if (j <= n) and (j + 1 <= n) and (s[j] = ']') and (s[j+1] = '(') then
      begin
        Result := Result + Copy(s, i + 2, j - i - 2);   { the alt text }
        k := j + 2;
        while (k <= n) and (s[k] <> ')') do Inc(k);
        i := k + 1;
        Continue;
      end;
    end
    else if ch = '[' then
    begin
      j := i + 1;
      while (j <= n) and (s[j] <> ']') do Inc(j);
      if (j <= n) and (j + 1 <= n) and (s[j] = ']') and (s[j+1] = '(') then
      begin
        Result := Result + Copy(s, i + 1, j - i - 1);   { the link text }
        k := j + 2;
        while (k <= n) and (s[k] <> ')') do Inc(k);
        i := k + 1;
        Continue;
      end;
    end
    else if (ch = '<') and (i + 2 <= n) and (s[i+1] = 'u') and (s[i+2] = '>') then
    begin
      j := i + 3;
      found := False;
      while j + 3 <= n do
      begin
        if (s[j] = '<') and (s[j+1] = '/') and (s[j+2] = 'u') and (s[j+3] = '>') then
        begin
          found := True;
          Break;
        end;
        Inc(j);
      end;
      if found then
      begin
        Result := Result + Copy(s, i + 3, j - i - 3);   { the underlined text }
        i := j + 4;
        Continue;
      end;
    end
    else if (ch = '*') or (ch = '~') or (ch = '`') or (ch = '_') then
    begin
      run := 1;
      if (ch <> '`') and (i + 1 <= n) and (s[i+1] = ch) then run := 2;
      open := (i + run <= n) and (not IsSpaceC(s[i+run]));
      if open and (ch = '_') then
        open := not ((i > 1) and WordChar(Ord(s[i-1])) and
                     WordChar(Ord(s[i+run])));
      if open then
      begin
        j := i + run;
        found := False;
        while j <= n do
        begin
          if (s[j] = ch) and
             ((run = 1) or ((j + 1 <= n) and (s[j+1] = ch))) and
             (not IsSpaceC(s[j-1])) then
          begin
            close := True;
            if ch = '_' then
              close := not (WordChar(Ord(s[j-1])) and
                            (j + run <= n) and WordChar(Ord(s[j+run])));
            if close then
            begin
              found := True;
              Break;
            end;
          end;
          Inc(j);
        end;
        if found then
        begin
          Result := Result + Copy(s, i + run, j - i - run);   { the marked-up text }
          i := j + run;
          Continue;
        end;
      end;
    end;
    Result := Result + ch;
    Inc(i);
  end;
end;

{ Clear Format: strip inline markup. A pass drops the outermost valid pair at
  each position, so nested markup (**bold *x* bold**) needs the pass repeated
  until the text stops changing; the cap is far beyond any real nesting. }
function StripInline(const s: string): string;
var pass: Integer;
    cur: string;
begin
  Result := s;
  for pass := 1 to 16 do
  begin
    cur := StripInlinePass(Result);
    if cur = Result then Break;
    Result := cur;
  end;
end;

{ Clear the span's inline markup. With a selection, that span; otherwise the whole
  current line. A no-op (nothing to strip) records nothing and says so. }
procedure DoClearFormat;
var loLine, loCol, hiLine, hiCol, l, c: Integer;
    rm, ins: string;
    wasMod: Boolean;
begin
  if SelHasSpan then
    SelNorm(loLine, loCol, hiLine, hiCol)
  else
  begin
    loLine := CurLine; hiLine := CurLine;
    loCol := 0; hiCol := Length(Lines[CurLine]);
  end;
  wasMod := Modified;
  if loLine <> hiLine then
    rm := SpanText(Lines, loLine, loCol, hiLine, hiCol)
  else
    rm := Copy(Lines[loLine], loCol + 1, hiCol - loCol);
  ins := StripInline(rm);
  if ins = rm then begin StatusMsg := 'Nothing to clear'; Exit; end;
  if not SplicePatch(Lines, loLine, loCol, rm, ins, l, c) then Exit;
  TapeRecord(loLine, loCol, rm, ins, wasMod);
  CurLine := l; CurCol := c;
  Modified := True;
  SyncAfterPatch;
  StatusMsg := 'Format cleared';
end;

{ Paragraph menu: block-level Markdown transforms (F4 Phase 3).

  Unlike the inline Format ops these act on WHOLE lines: the lines the
  selection spans (a selection touching a line takes that line whole), or the
  caret's line with no selection. Each op is ONE patch on the undo tape, so a
  single Ctrl+Z reverts it. The toggles (quote, lists, task) are decided for
  the WHOLE span: every line already carrying the marker -> remove it from all;
  otherwise -> add it to all (a mixed span converges in two presses).
  Heading N SETS rather than toggles: every line in the span becomes level N,
  and 'Paragraph' is the explicit removal op (the Word model). }

{ The lines an op acts on: the selection's line span, or the caret's line. }
procedure ParaRange(out loLine, hiLine: Integer);
var loCol, hiCol: Integer;
begin
  if SelHasSpan then
  begin
    SelNorm(loLine, loCol, hiLine, hiCol);
    { Columns are 0-based (0 = line start). A selection that ends at the START of a
      line selects nothing on that line, so the op must not reach it -- otherwise
      selecting to the top of line N and applying a list/heading would rewrite N. };
    if (hiLine > loLine) and (hiCol = 0) then Dec(hiLine);
  end
  else
  begin
    loLine := CurLine;
    hiLine := CurLine;
  end;
end;

{ Rewrite every line in [loLine..hiLine] as `ins` (#10-joined, same line count)
  in ONE undo patch. False (and nothing recorded) when nothing changed. }
function PatchLineSpan(loLine, hiLine: Integer; const ins: string): Boolean;
var rm: string;
    l, c: Integer;
    wasMod: Boolean;
begin
  Result := False;
  rm := SpanText(Lines, loLine, 0, hiLine, Length(Lines[hiLine]));
  if rm = ins then Exit;
  wasMod := Modified;
  if not SplicePatch(Lines, loLine, 0, rm, ins, l, c) then Exit;
  TapeRecord(loLine, 0, rm, ins, wasMod);
  CurLine := l;
  CurCol := c;
  Modified := True;
  SyncAfterPatch;
  Result := True;
end;

{ 0 = not a heading; 1..6 = the level. CommonMark: up to six '#' at the line
  start followed by a space or end of line -- '#foo' is not a heading. }
function LineHeadingLevel(const s: string): Integer;
var i: Integer;
begin
  Result := 0;
  i := 1;
  while (i <= Length(s)) and (s[i] = '#') do Inc(i);
  { i-1 is the hash count; CommonMark allows 1..6. (i-1 <= 6), not (i <= 6):
    a six-hash line ends the scan at i=7, and the old form misread H6 as plain. }
  if (i > 1) and (i - 1 <= 6) and ((i > Length(s)) or (s[i] = ' ')) then
    Result := i - 1;
end;

{ The line without its heading prefix; a non-heading line comes back unchanged,
  an empty heading ('##') comes back empty. }
function StripHeadingPrefix(const s: string): string;
var lvl: Integer;
begin
  lvl := LineHeadingLevel(s);
  if lvl = 0 then
    Result := s
  else if (Length(s) > lvl) and (s[lvl+1] = ' ') then
    Result := Copy(s, lvl + 2, Length(s) - lvl - 1)
  else
    Result := '';
end;

{ Set the line to heading level N: swap the prefix on a line at another level,
  gain one on a plain line, and a line already at N comes back unchanged. }
function HeadingLine(const s: string; N: Integer): string;
var lvl: Integer;
begin
  lvl := LineHeadingLevel(s);
  if lvl = N then
    Result := s
  else if lvl > 0 then
    Result := StringOfChar('#', N) + ' ' + StripHeadingPrefix(s)
  else
    Result := StringOfChar('#', N) + ' ' + s;
end;

procedure DoHeading(N: Integer);
var loLine, hiLine, i: Integer;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  ins := '';
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    ins := ins + HeadingLine(Lines[i], N);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Heading ' + Int16ToStr(N)
  else
    StatusMsg := 'No change';
end;

procedure DoIncrHeading;
var loLine, hiLine, i, lvl: Integer;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  ins := '';
  for i := loLine to hiLine do
  begin
    lvl := LineHeadingLevel(Lines[i]);
    if i > loLine then ins := ins + #10;
    if lvl = 0 then
      ins := ins + '# ' + Lines[i]          { plain: becomes level 1 }
    else if lvl < 6 then
      ins := ins + HeadingLine(Lines[i], lvl + 1)
    else
      ins := ins + Lines[i];                { H6: already the deepest }
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Heading raised'
  else
    StatusMsg := 'No change';
end;

procedure DoDecrHeading;
var loLine, hiLine, i, lvl: Integer;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  ins := '';
  for i := loLine to hiLine do
  begin
    lvl := LineHeadingLevel(Lines[i]);
    if i > loLine then ins := ins + #10;
    if lvl = 0 then
      ins := ins + Lines[i]                 { plain: nothing to lower }
    else if lvl = 1 then
      ins := ins + StripHeadingPrefix(Lines[i])
    else
      ins := ins + HeadingLine(Lines[i], lvl - 1);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Heading lowered'
  else
    StatusMsg := 'No change';
end;

procedure DoPlainParagraph;
var loLine, hiLine, i: Integer;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  ins := '';
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    ins := ins + StripHeadingPrefix(Lines[i]);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Paragraph'
  else
    StatusMsg := 'No change';
end;

{ True when the line starts a block quote: '>' followed by a space or end of
  line (CommonMark also reads '>text' as a quote of 'text'). }
function IsQuoteLine(const s: string): Boolean;
begin
  Result := (Length(s) > 0) and (s[1] = '>');
end;

function StripQuotePrefix(const s: string): string;
begin
  if not IsQuoteLine(s) then
    Result := s
  else if (Length(s) > 1) and (s[2] = ' ') then
    Result := Copy(s, 3, Length(s) - 2)
  else
    Result := Copy(s, 2, Length(s) - 1);
end;

procedure DoQuote;
var loLine, hiLine, i: Integer;
    all: Boolean;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  all := True;
  for i := loLine to hiLine do
    if not IsQuoteLine(Lines[i]) then all := False;
  ins := '';
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    if all then
      ins := ins + StripQuotePrefix(Lines[i])
    else
      ins := ins + '> ' + StripQuotePrefix(Lines[i]);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Quote'
  else
    StatusMsg := 'No change';
end;

{ True when the line starts with an ordered marker: digits, '.', then a space
  or end of line ('1. ', '12.', '7. x'). }
function IsOrderedLine(const s: string): Boolean;
var i: Integer;
begin
  i := 1;
  while (i <= Length(s)) and (s[i] >= '0') and (s[i] <= '9') do Inc(i);
  Result := (i > 1) and (i <= Length(s)) and (s[i] = '.') and
            ((i + 1 > Length(s)) or (s[i+1] = ' '));
end;

function StripOrderedPrefix(const s: string): string;
var i: Integer;
begin
  i := 1;
  while (i <= Length(s)) and (s[i] >= '0') and (s[i] <= '9') do Inc(i);
  if (i > 1) and (i <= Length(s)) and (s[i] = '.') then
  begin
    if (i + 1 <= Length(s)) and (s[i+1] = ' ') then
      Result := Copy(s, i + 2, Length(s) - i - 1)
    else
      Result := '';
  end
  else
    Result := s;
end;

procedure DoOrderedList;
var loLine, hiLine, i, num: Integer;
    all: Boolean;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  all := True;
  for i := loLine to hiLine do
    if not IsOrderedLine(Lines[i]) then all := False;
  ins := '';
  num := 1;
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    if all then
      ins := ins + StripOrderedPrefix(Lines[i])
    else
    begin
      { number the span sequentially from 1: CommonMark only reads the first
        number, but a real list looks numbered }
      ins := ins + Int16ToStr(num) + '. ' + StripOrderedPrefix(Lines[i]);
      Inc(num);
    end;
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Ordered list'
  else
    StatusMsg := 'No change';
end;

{ True when the line starts with a bullet: '-', '*' or '+' followed by a space
  or end of line. }
function IsBulletLine(const s: string): Boolean;
begin
  Result := (Length(s) > 0) and
            ((s[1] = '-') or (s[1] = '*') or (s[1] = '+')) and
            ((Length(s) = 1) or (s[2] = ' '));
end;

function StripBulletPrefix(const s: string): string;
begin
  if not IsBulletLine(s) then
    Result := s
  else if Length(s) = 1 then
    Result := ''
  else
    Result := Copy(s, 3, Length(s) - 2);
end;

procedure DoUnorderedList;
var loLine, hiLine, i: Integer;
    all: Boolean;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  all := True;
  for i := loLine to hiLine do
    if not IsBulletLine(Lines[i]) then all := False;
  ins := '';
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    if all then
      ins := ins + StripBulletPrefix(Lines[i])
    else
      ins := ins + '- ' + StripBulletPrefix(Lines[i]);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Unordered list'
  else
    StatusMsg := 'No change';
end;

{ True when the line starts with a task marker: '- [ ] ' or '- [x] ' (either
  case). }
function IsTaskLine(const s: string): Boolean;
begin
  Result := (Length(s) >= 6) and (s[1] = '-') and (s[2] = ' ') and
            (s[3] = '[') and (s[5] = ']') and (s[6] = ' ') and
            ((s[4] = ' ') or (s[4] = 'x') or (s[4] = 'X'));
end;

{ The line without its task marker; a plain bullet line keeps its bullet. }
function StripTaskPrefix(const s: string): string;
begin
  if IsTaskLine(s) then
    Result := Copy(s, 7, Length(s) - 6)
  else
    Result := s;
end;

procedure DoTaskList;
var loLine, hiLine, i: Integer;
    all: Boolean;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  all := True;
  for i := loLine to hiLine do
    if not IsTaskLine(Lines[i]) then all := False;
  ins := '';
  for i := loLine to hiLine do
  begin
    if i > loLine then ins := ins + #10;
    if all then
      ins := ins + StripTaskPrefix(Lines[i])
    else if IsBulletLine(Lines[i]) then
      { a line that already has a bullet gets the box after it: '- x' -> '- [ ] x' }
      ins := ins + '- [ ] ' + StripBulletPrefix(Lines[i])
    else
      ins := ins + '- [ ] ' + StripTaskPrefix(Lines[i]);
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    StatusMsg := 'Task list'
  else
    StatusMsg := 'No change';
end;

{ Indent: two spaces at the front of each line. Outdent: up to two leading
  spaces off. Two (not four) is what nests a '- ' item in CommonMark: a child
  must be indented at least as far as its parent's marker. }
procedure DoListIndent(indent: Boolean);
var loLine, hiLine, i: Integer;
    line: string;
    ins: string;
begin
  ParaRange(loLine, hiLine);
  ins := '';
  for i := loLine to hiLine do
  begin
    line := Lines[i];
    if indent then
      line := '  ' + line
    else if (Length(line) >= 2) and (line[1] = ' ') and (line[2] = ' ') then
      line := Copy(line, 3, Length(line) - 2)
    else if (Length(line) = 1) and (line[1] = ' ') then
      line := '';
    if i > loLine then ins := ins + #10;
    ins := ins + line;
  end;
  if PatchLineSpan(loLine, hiLine, ins) then
    if indent then StatusMsg := 'List indented'
    else StatusMsg := 'List outdented'
  else
    StatusMsg := 'No change';
end;

{ Insert a '---' line at the caret, splitting the line when the caret is
  mid-line; a caret on a line boundary puts the rule just above (line start)
  or just below (line end) with no stray empty line. The caret lands on the
  rule. A line that is exactly '---' is removed instead (toggle). }
procedure DoHorizLine;
var l, c: Integer;
    line: string;
    ins, rm: string;
    wasMod: Boolean;
begin
  line := Lines[CurLine];
  if line = '---' then
  begin
    wasMod := Modified;
    if CurLine < High(Lines)
    then
    begin
      { drop the line and the break after it; the caret ends the previous line
        (or the new first line's start when the rule was line 0) }
      rm := '---' + #10;
      if not SplicePatch(Lines, CurLine, 0, rm, '', l, c) then Exit;
      TapeRecord(CurLine, 0, rm, '', wasMod);
      if CurLine = 0 then
      begin
        CurLine := 0;
        CurCol := 0;
      end
      else
      begin
        CurLine := CurLine - 1;
        CurCol := Length(Lines[CurLine]);
      end;
    end
    else if CurLine > 0 then
    begin
      { the last line: drop the break before it and the line itself }
      rm := #10 + '---';
      if not SplicePatch(Lines, CurLine - 1, Length(Lines[CurLine - 1]), rm, '', l, c) then Exit;
      TapeRecord(CurLine - 1, Length(Lines[CurLine - 1]), rm, '', wasMod);
      CurLine := CurLine - 1;
      CurCol := Length(Lines[CurLine]);
    end
    else
    begin
      { the only line: just clear it }
      if not SplicePatch(Lines, 0, 0, '---', '', l, c) then Exit;
      TapeRecord(0, 0, '---', '', wasMod);
      CurLine := 0;
      CurCol := 0;
    end;
    Modified := True;
    SyncAfterPatch;
    StatusMsg := 'Horizontal rule removed';
    Exit;
  end;
  wasMod := Modified;
  if CurCol = 0 then
    ins := '---' + #10
  else if CurCol = Length(line) then
    ins := #10 + '---'
  else
    ins := #10 + '---' + #10;
  if not SplicePatch(Lines, CurLine, CurCol, '', ins, l, c) then Exit;
  TapeRecord(CurLine, CurCol, '', ins, wasMod);
  { the caret goes to the end of the rule line }
  if CurCol > 0 then Inc(CurLine);
  CurCol := 3;
  Modified := True;
  SyncAfterPatch;
  StatusMsg := 'Horizontal rule';
end;

procedure UpdateScroll;
var visH, visW, curV, hsV, colInRow: Integer;
  line: string;
  caretRow: LongInt;
begin
  line := Lines[CurLine];
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  visW := EDIT_RIGHT - EDIT_LEFT + 1;
  if WrapOn then
  begin
    { The caret's DISPLAY row must sit in the viewport; HScroll is inert: a row
      is exactly the window wide, so there is nothing to scroll sideways. }
    if HScroll <> 0 then HScroll := 0;
    CaretPos(caretRow, colInRow);
    if caretRow < VScroll then VScroll := caretRow;
    if caretRow >= VScroll + visH then VScroll := caretRow - visH + 1;
    if VScroll < 0 then VScroll := 0;
    if VScroll > RowTotal - 1 then VScroll := RowTotal - 1;
  end
  else
  begin
    if CurLine < VScroll then VScroll := CurLine;
    if CurLine >= VScroll + visH then VScroll := CurLine - visH + 1;
    if VScroll < 0 then VScroll := 0;
    if VScroll > High(Lines) then VScroll := High(Lines);
    if VScroll < 0 then VScroll := 0;
    { columns, not bytes: a TAB spans several columns, so byte maths scrolls at
      the wrong point -- and part-way into a TAB -- on a tabbed line }
    curV := VCols(line, CurCol);
    hsV  := VCols(line, HScroll);
    if curV < hsV then
      HScroll := CurCol
    else if curV >= hsV + visW then
      HScroll := ByteAtCol(line, curV - visW + 1) - 1;   { ByteAtCol returns 1-based }
    if HScroll < 0 then HScroll := 0;
  end;
  { a scroll change re-exposes different lines: everything must be rebuilt }
  if (VScroll <> LastVScroll) or (HScroll <> LastHScroll) then
  begin
    LastVScroll := VScroll;
    LastHScroll := HScroll;
    MarkAllDirty;
  end;
end;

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

{ Free bytes on a drive (0=A), -1 = unknown. INT 21h/AH=36h by hand ([RBIL]): RTL
  DiskFree links ~1.1 KB and its 7303h reply reads as a full disk on old DOS. }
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

  { "B:FILE" is drive-relative (a CWD we never set, and the RTL adds no
    separator), so rewrite it to the absolute root form "B:\FILE". }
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
      { sequential appends, never a 3-operand `+` chain } 
      s := Copy(Result, 1, 2);
      s := s + '\';
      s := s + Copy(Result, 3, Length(Result) - 2);
      Result := s;
    end;
  end;
end;

{ Why an Open or Save failed, so the status line can name the reason instead of
  just "failed"; a full disk reaches us as a plain I/O error code. }
const
  FIO_OK     = 0;
  FIO_NOFILE = 1;   { could not open, or could not create, the file }
  FIO_TOOBIG = 2;   { document does not fit in one string on this target }
  FIO_IO     = 3;   { a read, write or close failed; FileErrCode has the code }
  FIO_MEM    = 4;   { the buffer could not be allocated }
  FIO_NOSPACE = 5;  { the target volume cannot hold the document }

  { Chunk size for reading and writing a document; the buffer itself is a heap
    allocation live only for one file operation (see ReadFileAll). }
  IOBUF = 4096;

{ A longstring length is a signed Int16, so a 16-bit build cannot hold a document
  past 32767 bytes. TODO(buffer-pooling): lift the limit off the one-string model. }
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
  { An empty path must be refused here: Assign(f,'') binds to CON, so Reset
    would "succeed" on the console and the read would return garbage. }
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
    { The over-size test is the running total checked after every chunk, not
      FileSize(): that returns Int64 and costs ~377 B of runtime support. }
    { Heap buffer handed back in the finally below: a 4 KB global would sit in
      DGROUP permanently, and open/save are cold paths. }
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
  { i and want stay Integer on purpose: the Length(data) < 0 guard proves the
    range fits 16 bits; n is LongInt because BlockWrite's out-param is one. }
  i, want: Integer;
  n, err: LongInt;
begin
  Result := False;
  FileErrKind := FIO_OK;
  FileErrCode := 0;
  { An empty path must be refused here: Assign(f,'') binds to CON, so Rewrite
    would echo the document to the screen and report it saved. }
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
      { AH=40h reports a partial write as "no error" (carry clear, AX < CX), so
        the actual-count parameter is the only way to spot a truncated file. }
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
        Result := Result + Int16ToStr(FileErrCode);
      end;
    FIO_MEM:    Result := what + ': not enough memory';
    FIO_NOSPACE: Result := what + ': not enough space on disk';
  else
    Result := what;
  end;
end;

procedure RenderAll(DoFlush: Boolean = True); forward;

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
  SelClear;
  TapeReset;   { undo does not cross a document replacement }
  EditIdx := -1;
  MaxLenCache := -1;
  { Count the lines first and size both arrays once: nlines is exact (breaks + 1, always >= 1).
  SetLength(+1) per line was O(n^2) pointer traffic holding the old and new arrays at once. }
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
  { One revision bump per loaded line: the caches key off the revision changing. }
  Inc(DocRev, nlines);
  UseCRLF := (crlf >= lfcount);
  CurFile := path;
  CurLine := 0; CurCol := 0;
  VScroll := 0; HScroll := 0;
  Modified := False;
  StatusMsg := 'Loaded ' + Int16ToStr(Length(data));
  StatusMsg := StatusMsg + 'B ';
  StatusMsg := StatusMsg + Int16ToStr(Length(Lines));
  StatusMsg := StatusMsg + 'L';
  FenceW := 0;   { F3: document replacement -- fence states all restart }
  if WrapOn then RMRebuild;
  RenderAll;
end;

{ FindFirstCls lives below with the browser; the pre-flight below needs it, so
  forward-declare it rather than move code. }
function FindFirstCls(var sr: SearchRec; attr: Word;
  const spec: string): Boolean; forward;

{ Size of an existing file, or -1. An OVERWRITE reuses the target's clusters, so
  its current size counts as free space for the new copy. }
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
  finalnl: Boolean;
begin
  Result := False;
  eol := #10;
  if UseCRLF then eol := #13#10;
  { An empty document (the single empty line) stays empty even with the flag
    on: one EOL would load back as two empty lines and break the round trip. }
  finalnl := InsertFinalNL and not ((High(Lines) = 0) and (Lines[0] = ''));
  { Size pre-flight in LongInt arithmetic before assembling the document: an
    over-long string's negative Length() once created an EMPTY file silently. }
  need := 0;
  for i := 0 to High(Lines) do
  begin
    need := need + Length(Lines[i]);
    if i < High(Lines) then need := need + Length(eol);
  end;
  if finalnl then need := need + Length(eol);
  if need > MaxDocBytes then
  begin
    FileErrKind := FIO_TOOBIG;
    FileErrCode := 0;
    Exit;
  end;
    { Refuse before opening so a full disk cannot leave an empty file where the
      document was (Rewrite truncates at OPEN). FreeBytesOn = -1: skip check. }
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
  { `need` is the exact total, so one allocation: `data + line` per line is
    O(n^2) copying and needs ~2x the document at the worst moment. }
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
      if (i < High(Lines)) or finalnl then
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

{ Fixed buffer + flush, never string accumulation: the renderer writes once per escaped character,
  so a string is quadratic (5,231 writes for 5,883 B of HTML) and its realloc churn died OOM. }
const
  HtmlBufSize = 512;
  { No post-write "disk full" detection exists: MS-DOS 3.3 has no such INT 21h
    code (39 is a DOS 4.0+ extended code), so full disks are caught up front. }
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
  { I/O checking OFF around the write: with it on a write error raises outside
    the try..except and kills the editor instead of reporting "Export failed". }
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

  { The export joins the document into one string, so refuse past MaxDocBytes;
    `total` as an Integer wrapped negative and sized the join and the ask. }
  if total > MaxDocBytes then
  begin
    ExportErrKind := EXP_TOOBIG;
    Exit;
  end;

    { Space pre-flight before anything is created or truncated: DOS 3.3 has no
      reliable full-disk error code, so a failed export leaves no 0-byte file. }
  need := LongInt(total) * 2 + 2048;
  free := FreeBytesOn(PathDrive(path));
  if (free >= 0) and (free < need) then
  begin
    ExportErrKind := EXP_DISKFULL;
    Exit;
  end;

  { Join the lines ONCE, at the exact final size. "body := body + line" in a
    loop is the same quadratic trap the output buffer fell into. }
  { NET 1, before anything is created: the whole-document copy is the largest
    allocation and a failed string allocation raises, so there is nothing to undo. }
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

  { 1. PARSE before the file exists: an OOM raise cannot be delivered here (raising allocates, and
  that fails too), so no except/finally ever runs - parse-first leaves no 0-byte file behind. } 
  New(p, Create);
  try
    try
      root := p^.Parse(body);
      { A failed engine allocation is not an exception -- the engine marks itself
        inert -- so it must be looked for by hand where it happens. }
      if CmarkOutOfMemory then ExportErrKind := EXP_MEM;
    except
      { Bare except on purpose: an `on E: TObject` clause pulls the whole TObject
        family (VMT, Dispatch, NewInstance, RTTI) into the link -- ~3.6 KB. }
      ExportErrKind := EXP_EXCEPTION;
    end;

    { 2. CREATE: only now, with a converted document in hand, is a file
      justified. TParser is an object, not a class: New/Dispose, no VMT. }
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

    { 3. RENDER: NET 2 covers everything from here, because from here there IS a
      file to clean up; the tail always closes, reports and erases what it wrote. }
    if ExportErrKind = EXP_OK then
    try
      body := '';   { the parse keeps its own pooled copy, so the document copy
                      is dead weight from here: releasing it before the render
                      takes one whole copy of the document off the peak }
      OutRaw('<!DOCTYPE html>'#10'<html>'#10'<head>'#10'<meta charset="utf-8">'#10'<title>');
      OutRaw(title);
      { No <style> block: pure semantic HTML renders in the reader's own styles
        and stays compatible with the old and minimal viewers this may reach. }
      OutRaw('</title>'#10'</head>'#10'<body>'#10);
      RenderBlockToStream(root, @HtmlAppend);
      OutRaw(#10'</body>'#10'</html>'#10);
      OutFlush;
    except
      { The heap refused something with the output file already open: EXP_EXCEPTION
        is for the engine raising, and here the honest word is memory. }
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
    { Never leave a 0-byte or truncated file behind: Rewrite already truncated it,
      so deleting is the honest outcome and the user keeps what was there. }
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
                                    Int16ToStr(ExportErrCode);
    EXP_EXCEPTION: ExportFailMsg := 'Export failed: error converting doc';
    EXP_MEM:       ExportFailMsg := 'Export failed: not enough memory';
    EXP_TOOBIG:    ExportFailMsg := 'Export failed: document too large';
  else
    ExportFailMsg := 'Export failed';
  end;
end;

procedure GoIntoDir(const name: string);
begin
  if BPath = '\' then
    BPath := '\' + name
  else
  begin
    { sequential appends, never a 3-operand `+` chain } 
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

{ The LFN API returns pure-8.3 entries with the dot as an underscore
  ("SAMPLE_MD"); restore it at the rightmost 8.3-shaped underscore, files only. }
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
    { sequential appends, never a 3-operand `+` chain } 
    Result := Copy(n, 1, u-1);
    Result := Result + '.';
    Result := Result + Copy(n, u+1, total-u);
  end;
end;

{ Documents only: the extension is whatever follows the LAST dot, so FOO.MDX and a bare
  MD fail and a name with no dot at all fails. DOS returns names uppercased; UpCase anyway
  so a non-DOS volume cannot smuggle a file past the filter. }
function IsDocName(const n: string): Boolean;
var p: Integer;
  ext: string;
begin
  p := Length(n);
  while (p > 0) and (n[p] <> '.') do Dec(p);
  if p = 0 then
    Result := False
  else
  begin
    ext := UpCase(Copy(n, p + 1, Length(n) - p));
    Result := (ext = 'MD') or (ext = 'TXT');
  end;
end;

{ Classic INT 21h find (AH=1Ah/4Eh/4Fh, [RBIL]) instead of RTL FindFirst: the RTL probes for long-file
  name support at run time, so it links ~1.1 KB of LFN wrappers that can never run on DOS 3.3-6.22. } 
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

{ T39: the BIOS configuration decides, the way DOS assigns letters -- INT 11h diskette count,
  then INT 13h fixed disks, plus the current drive. Probing drives through DOS raises INT 24h. }
procedure AddDrives;
var
  d, k, diskettes, hd: Integer;
  r: Registers;
  name: string;
  here: Byte;
  listed: array[0..25] of Boolean;
begin
  for d := 0 to 25 do listed[d] := False;
  FillChar(r, SizeOf(r), 0);
  Intr($11, r);
  diskettes := 0;
  if (r.AL and $01) <> 0 then
  begin
    diskettes := ((r.AL shr 6) and $03) + 1;   { AT-era BIOSes put count-1 in bits 1-0; both
                                                  agree on every machine measured here (447D) }
    if diskettes > 4 then diskettes := 4;
  end;
  for d := 0 to diskettes - 1 do listed[d] := True;
  hd := 0;
  if DrivePresent($80) then
  begin
    hd := 1;
    if DrivePresent($81) then hd := 2;
  end;
  for k := 0 to hd - 1 do
    if (diskettes + k) <= 25 then listed[diskettes + k] := True;
  here := GetDrive;
  if here <= 25 then listed[here] := True;
  for d := 0 to 25 do
    if listed[d] then
    begin
      SetLength(BDirs, Length(BDirs)+1);
      name := '~' + Chr(65+d);
      BDirs[High(BDirs)] := name + '~';
    end;
end;

procedure ListBrowserDir;
var
  name: string;
  d: Byte;
  fullpath: string;
  sr: searchrec;
  ok: Boolean;
  docOnly: Boolean;
begin
  { Export HTML (mode 3) aims at an .HTM, so it lists everything on the disk -- hiding the
    .HTM it is about to write, or may already have written, helps nobody. Open (1) and Save
    As (2) are document dialogs and list only .MD/.TXT. Modes are 1/2/3, there is no 0. }
  docOnly := BrowserMode <> 3;
  { The INT 21h search needs a FULL path: the drive COLON is required, and a
    subdir needs a trailing \ ("C:\A*.*" lists C:\ for A*, not C:\A for *.*). }
  fullpath := Chr(65+BDrive) + ':';
  fullpath := fullpath + BPath;
  if BPath[Length(BPath)] <> '\' then
    fullpath := fullpath + '\';
  fullpath := fullpath + '*.*';
  SetLength(BFiles, 0);
  SetLength(BDirs, 0);
  { Floppies the BIOS cannot reset are skipped: FindFirst on them raises INT 24h,
    which kills the app unanswered. Fixed drives are listed directly. }
  if (BDrive <= 1) and not DrivePresent(BDrive) then
    ok := False
  else
    { $37 not $3F: bit 3 is the volume-label attribute, which makes DOS return the
      disk label as a zero-length file entry (3.3 PR: use $16 to skip it). }
    ok := FindFirstCls(sr, $37, fullpath);
  if ok then
  begin
    repeat
      name := sr.Name;
      { Belt and braces: never list a volume-label entry even if a DOS variant
        hands one back (DR DOS marks it with the DIRECTORY attribute). }
      if ((sr.Attr and $08) = 0) and (name <> '.') and (name <> '..') then
      begin
        if (sr.Attr and $10) <> 0 then
        begin
          SetLength(BDirs, Length(BDirs)+1);
          BDirs[High(BDirs)] := name;
        end
        else
        begin
          name := Fix83Name(name);
          if (not docOnly) or IsDocName(name) then
          begin
            SetLength(BFiles, Length(BFiles)+1);
            BFiles[High(BFiles)] := name;
          end;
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
  AddDrives;
end;

{ Opens the browser; seedFile (path or bare name) pre-fills drive, directory and
  File Name field, clipped to what the field can draw (columns 23..68). }
procedure BeginBrowser(mode: Byte; const seedFile: string = '');
var
  d, i: Integer;
  dir: string;
begin
  InBrowser   := True;
  PendingExit := False;   { a browser opened for its own reason never quits afterwards }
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
      { Bare name: the "X:" prefix was applied to BDrive above and must be
        stripped here, or CloseBrowser composes "B:\" + "b:name" = bad path. }
      if (Length(seedFile) >= 2) and (seedFile[2] = ':') and
         (UpCase(seedFile[1]) >= 'A') and (UpCase(seedFile[1]) <= 'Z') then
        BName := Copy(seedFile, 3, Length(seedFile) - 2)
      else
        BName := seedFile;   { current drive and root are kept }
    end;
    if Length(BName) > 46 then SetLength(BName, 46);
  end;
  BNameCaret := Length(BName);   { caret starts at the end of the pre-filled name }
  BFileSel    := 0;
  BDirSel     := 0;
  BFileTop    := 0;
  BDirTop     := 0;
  BFocus      := 0;   { open with focus in the File Name field (FreeDOS-EDIT style) }
  BResultOk   := False;
  MousePressTick := -1000;   { the click that OPENED this box must not pair with one in it }
  ListBrowserDir;
end;

{ A File Name field entry can be a whole path ("C:\DIR\X.HTM", "\X.HTM", "C:X.HTM").
  Re-root the browser from it, otherwise CloseBrowser glues its own drive onto an absolute
  entry and composes "A:\C:\X.HTM", which fails to create. Mirrors BeginBrowser's seed rules. }
procedure BrowserApplyAbsName;
var i, d: Integer; dir: string;
begin
  if BName = '' then Exit;
  for i := 1 to Length(BName) do
    if BName[i] = '/' then BName[i] := '\';
  if (Length(BName) >= 2) and (BName[2] = ':') and
     (UpCase(BName[1]) >= 'A') and (UpCase(BName[1]) <= 'Z') then
  begin
    d := Ord(UpCase(BName[1])) - 65;
    if (d >= 0) and (d <= 25) then BDrive := Byte(d);
    Delete(BName, 1, 2);
  end;
  if (BName = '') or (BName[1] <> '\') then Exit;   { relative: browser path stands }
  i := Length(BName);
  while (i > 1) and (BName[i] <> '\') do Dec(i);
  dir := Copy(BName, 1, i - 1);
  if dir = '' then dir := '\';
  BPath := dir;
  Delete(BName, 1, i);
  if Length(BName) > 46 then SetLength(BName, 46);
  BNameCaret := Length(BName);
end;

procedure CloseBrowser(ok: Boolean);
begin
  InBrowser := False;
  MousePressTick := -1000;   { a row click here must not read as a double in the text }
  BResultOk := ok;
  if ok then
  begin
    BrowserApplyAbsName;
    BResult := Chr(65+BDrive) + ':';
    BResult := BResult + BPath;
    if BName <> '' then
    begin
      if BPath = '\' then
        BResult := BResult + BName
      else
      begin
        { sequential appends, never a 3-operand `+` chain } 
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

{ Both lists can be longer than the box, so the window follows the selection; without
  this the highlight walked off the bottom and the entries below it were unreachable. }
procedure BrowserClampTop;
begin
  if BFileSel < BFileTop then BFileTop := BFileSel
  else while BFileSel >= BFileTop + BROWS do Inc(BFileTop);
  if BDirSel < BDirTop then BDirTop := BDirSel
  else while BDirSel >= BDirTop + BROWS do Inc(BDirTop);
end;

procedure BrowserUp;
begin
  if BFocus = 1 then
    if BFileSel > 0 then Dec(BFileSel);
  if BFocus = 2 then
    if BDirSel > 0 then Dec(BDirSel);
  BrowserClampTop;
end;

procedure BrowserDown;
begin
  if BFocus = 1 then
    if BFileSel < Length(BFiles)-1 then Inc(BFileSel);
  if BFocus = 2 then
    if BDirSel < Length(BDirs)-1 then Inc(BDirSel);
  BrowserClampTop;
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
  BFileTop := 0;   { a new directory is a new list, shown from the top }
  BDirTop := 0;
end;

procedure BrowserFileEnter;
begin
  if BFileSel >= Length(BFiles) then Exit;
  BName := BFiles[BFileSel];
  BNameCaret := Length(BName);
  if BrowserMode = 1 then
    CloseBrowser(True)
  else
    BFocus := 0;
end;

procedure BrowserEnter;
begin
  case BFocus of
    { Focus starts in the File Name field, where the user just typed, so Enter
      must accept there. }
    0: CloseBrowser(True);
    1: BrowserFileEnter;
    2: BrowserDirEnter;
    3: CloseBrowser(True);
    4: CloseBrowser(False);
    { Help opens OVER the browser, which stays open underneath: DrawBrowser repaints its
      whole box every frame, so closing Help erases the Help box with no extra work.
      The routing puts InHelp ahead of InBrowser for exactly this nesting. }
    5: InHelp := True;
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

  { Export always asks where to write (browser mode 3, derived name editable); the
    extension is .HTM because DOS 3.3 truncates a 4-character extension. }
procedure DoExport;
begin
  if CurFile = '' then
    BeginBrowser(3, 'UNTITLED.HTM')
  else
    BeginBrowser(3, ChangeExt(CurFile, '.htm'));
end;

{ MenuSel order is File, Edit, Paragraph, Format, Tools, Options, Help; the bar
  draws left to right in that order and Left/Right wrap across MenuCountMenus. }
const
  MenuCountMenus = 7;

{ Hidden rows: Options > Display exists on colour machines ONLY -- MDA has one
  theme (Dark) and one row count, so the whole dialog is meaningless there and
  the row must not exist (user 2026-12-16). Display is Options table index 0;
  on mono the first table entry is hidden and every visible row shifts down by
  one. EVERY row<->table-index conversion goes through MenuRowToIdx; a raw
  Start+row lookup on Options is a bug on mono. }
function MenuRowToIdx(sel, row: Integer): Integer;
begin
  if (sel = MENU_OPTIONS) and IsMono then Exit(row + 1);
  Result := row;
end;

{ Item count per menu. }
function MenuCount(sel: Integer): Integer;
begin
  Result := MenuDefs[sel].Count;
  if (sel = MENU_OPTIONS) and IsMono then Dec(Result);   { Display is hidden }
end;

{ A divider row: see the MenuTxt note. Checked by EMPTY LABEL, so the table stays
  the single source of truth -- no parallel list of divider indices to keep in step. }
function MenuIsDivider(sel, idx: Integer): Boolean;
begin
  Result := MenuTxt[MenuDefs[sel].Start + MenuRowToIdx(sel, idx)] = '';
end;

{ Move the popdown cursor by delta rows, WRAPPING and SKIPPING dividers -- a rule
  you cannot stop on is the only sane behaviour, and it is what Windows/DOS menus do.
  The skip loop is bounded by the menu's own Count, so a menu that was nothing but
  dividers returns where it started rather than spinning forever.
  INVARIANT this relies on: no menu may START with a divider -- every open path
  initialises MenuItem to 0 without skipping. Trivial to honour, and worth knowing
  before inserting a rule at the top of a menu. }
function MenuStepItem(sel, fromItem, delta: Integer): Integer;
var n, i, p: Integer;
begin
  n := MenuCount(sel);
  p := fromItem;
  for i := 1 to n do
  begin
    Inc(p, delta);
    if p < 0 then p := n - 1
    else if p >= n then p := 0;
    if not MenuIsDivider(sel, p) then Exit(p);
  end;
  Result := fromItem;
end;

{ A flyout is a menu item that opens a side list of choices instead of running
  a command. There are three: Options|Tabs (a number), Paragraph|List Indent
  (a direction) and Edit|Line Endings (the save settings). The kind drives the
  box geometry, the entry names and the commit, so a new flyout is one case
  per function.
  ⚠ The idx is a ROW, converted via MenuRowToIdx: Options is Display table 0,
  Tabs table 1 (row 0 on mono, where Display is hidden); Paragraph's List Indent
  is row 15; Edit's Line Endings is row 10. Reordering a menu moves them -- same
  hazard as MenuIsEnabled and ExecuteMenuItem. }
const
  FLY_TABS = 0;
  FLY_LISTINDENT = 1;
  FLY_LINEENDINGS = 2;

function FlyoutKind(sel, idx: Integer): Integer;
begin
  if (sel = MENU_OPTIONS) and (MenuRowToIdx(sel, idx) = 1) then
    Result := FLY_TABS
  else if (sel = MENU_PARAGRAPH) and (idx = 15) then
    Result := FLY_LISTINDENT
  else if (sel = MENU_EDIT) and (idx = 10) then
    Result := FLY_LINEENDINGS
  else
    Result := -1;
end;

function MenuHasFlyout(sel, idx: Integer): Boolean;
begin
  Result := FlyoutKind(sel, idx) >= 0;
end;

function FlyoutCount(kind: Integer): Integer;
begin
  if kind = FLY_TABS then
    Result := High(TabPickNames) + 1
  else if kind = FLY_LINEENDINGS then
    Result := 3
  else
    Result := 2;   { Indent, Outdent }
end;

function FlyoutName(kind, i: Integer): string;
begin
  if kind = FLY_TABS then
    Result := TabPickNames[i]
  else if kind = FLY_LINEENDINGS then
  begin
    case i of
      0: Result := 'Windows Line Endings (CRLF)';
      1: Result := 'Unix Line Endings (LF)';
    else  Result := 'Insert Final Newline On Save';
    end;
  end
  else if i = 0 then
    Result := 'Indent'
  else
    Result := 'Outdent';
end;

function FlyoutWidth(kind: Integer): Integer;
begin
  { TAB_FLY_W is the Tabs box (longest name + two margins); List Indent gets
    its own: 'Outdent' (7) + two margins; Line Endings: longest name (28) + two. }
  if kind = FLY_TABS then
    Result := TAB_FLY_W
  else if kind = FLY_LINEENDINGS then
    Result := 30
  else
    Result := 11;
end;

{ Checked flyout entries: Line Endings shows the live save state in the margin;
  the other flyouts have no checkable entries. }
function FlyoutChecked(kind, i: Integer): Boolean;
begin
  Result := False;
  if kind <> FLY_LINEENDINGS then Exit;
  case i of
    0: Result := UseCRLF;
    1: Result := not UseCRLF;
  else  Result := InsertFinalNL;
  end;
end;

{ Undo/Redo follow the tape, Cut/Copy need a selection and Paste needs a non-empty
  clipboard. A disabled item still highlights when selected -- dimming it then too would
  hide the cursor -- so only an UNSELECTED disabled item draws dim. }
function MenuIsEnabled(sel, idx: Integer): Boolean;
begin
  { A divider is never enabled: it cannot be run, and reporting False here is what
    makes ExecuteMenuItem a no-op if one is ever reached. }
  if MenuIsDivider(sel, idx) then Exit(False);
  if sel <> MENU_EDIT then
  begin
    { Tools is a standing placeholder for F2 spellcheck. Paragraph is live as of
      Phase 3; Format as of Phase 2. }
    if sel = MENU_TOOLS then Exit(False);
    Exit(True);
  end;
  case idx of
    0: Result := TapeCanUndo;
    1: Result := TapeCanRedo;
    3: Result := SelHasSpan;      { Cut }
    4: Result := SelHasSpan;      { Copy }
    7, 8: Result := True;        { Find, Replace }
    10: Result := True;          { Line Endings: always available }
  else Result := ClipText <> '';  { Paste }
  end;
end;

{ Index of the committed TabStop in TabPick, so the flyout opens with the cursor on
  the current value. Falls back to the last entry (8) if the value is off the list. }
function TabStopIndex: Integer;
var i: Integer;
begin
  Result := High(TabPick);
  for i := 0 to High(TabPick) do
    if TabPick[i] = TabStop then Result := i;
end;

{ Commit the flyout cursor. Every line must be rebuilt: the same bytes now occupy a
  different number of cells, so no line can keep its cached render. }
procedure CommitTabStop;
begin
  TabStop := TabPick[SubItem];
  SubOpen := False;
  InMenu := False;
  InMenuBar := False;
  StatusMsg := 'Tab stop: ';
  if TabStop = 0 then StatusMsg := StatusMsg + 'raw'
  else StatusMsg := StatusMsg + Int16ToStr(TabStop);
  MarkAllDirty;
  { A new tab width re-wraps every line: the whole row map is stale. }
  if WrapOn then RMRebuild;
end;

{ Commit whatever flyout is open. The menu closes either way; Tabs repaints
  through its own path (a new width re-wraps everything), List Indent is a text
  op that repaints through the normal patch path, Line Endings touches only
  what Save writes (no repaint, no Modified flip). }
procedure CommitFlyout;
var kind: Integer;
begin
  kind := FlyoutKind(MenuSel, MenuItem);
  SubOpen := False;
  InMenu := False;
  InMenuBar := False;
  if kind = FLY_TABS then
    CommitTabStop
  else if kind = FLY_LINEENDINGS then
  begin
    case SubItem of
      0: UseCRLF := True;
      1: UseCRLF := False;
    else  InsertFinalNL := not InsertFinalNL;
    end;
  end
  else
    DoListIndent(SubItem = 0);
end;

{ Opening cursor for the flyout about to open: Tabs on the committed width,
  Line Endings on the current ending item (user 2026-12-06), List Indent top. }
function FlyoutOpenItem: Integer;
begin
  if FlyoutKind(MenuSel, MenuItem) = FLY_TABS then
    Result := TabStopIndex
  else if FlyoutKind(MenuSel, MenuItem) = FLY_LINEENDINGS then
    Result := Ord(not UseCRLF)
  else
    Result := 0;
end;

{ Open the flyout for the item under the cursor -- Enter on it, or Right when it
  is selected (user 2026-12-06). The menu stays open; the bar follows InMenu. }
procedure OpenFlyout;
begin
  InMenu := True;
  InMenuBar := False;
  SubOpen := True;
  SubItem := FlyoutOpenItem;
end;

{ Options > Wrap: flip the display model. The document never changes -- only the
  scroll state, which means different things in the two modes: VScroll counts
  display rows with wrap on and LINES with it off, and HScroll is inert under
  wrap. Convert BEFORE flipping, in the mode the value still belongs to; the
  row map must be rebuilt on the way back, because edits made with wrap off
  never maintained it. UpdateScroll then snaps the caret into view. }
procedure ToggleWrap;
begin
  if WrapOn then
  begin
    VScroll := RMLineAt(VScroll);   { first visible row -> the line that owns it }
    WrapOn := False;
    StatusMsg := 'Wrap off';
  end
  else
  begin
    WrapOn := True;
    RMRebuild;
    VScroll := RMLineStart(VScroll);   { first visible line -> its display row }
    StatusMsg := 'Wrap on';
  end;
  HScroll := 0;
  { The chrome layers cache their inputs (HScroll, MaxLineLen, RowTotal), and a
    toggle changes none of those while changing what the bars must draw: the
    h-scroll row blanks or fills, and the v-bar's total switches between rows
    and lines. Force a chrome repaint, the same way a theme change does. }
  ChromeStaticOk := False;
  MarkAllDirty;
end;

{ Remembered settings: MARKIT.INI.
  The .ini is MARKIT.INI in the DOS current directory, which the app never
  changes, so it is the directory the user launched from for the whole session.
  Load is silent when the file is absent (first run) and ignores unknown keys,
  so a hand-edited or newer file cannot break startup. Save happens only on
  Options > Save Settings -- the settings never write themselves (user). }
const
  INI_NAME = 'MARKIT.INI';

{ Digits only, 0..255; anything else (including empty) is refused. SetScreenRows
  sanitises its own input, so the only job here is to keep the value in Byte. }
function IniByte(const s: string; var v: Byte): Boolean;
var
  i, n: Integer;
begin
  { Integer accumulator: a Byte one would truncate at the assignment and the
    > 255 rejection below would be dead code. }
  n := 0;
  Result := s <> '';
  for i := 1 to Length(s) do
    if (s[i] < '0') or (s[i] > '9') then
    begin
      Result := False;
      Break;
    end
    else
    begin
      n := n * 10 + (Ord(s[i]) - Ord('0'));
      if n > 255 then
      begin
        Result := False;
        Break;
      end;
    end;
  if Result then v := Byte(n);
end;

{ One KEY=VALUE line: the key matches case-insensitively, the value exactly. }
procedure IniApplyLine(const line: string);
var
  eq, n: Integer;
  key, val: string;
  rows: Byte;
begin
  eq := Pos('=', line);
  if eq < 2 then Exit;
  key := UpCase(Copy(line, 1, eq - 1));
  val := Copy(line, eq + 1, Length(line) - eq);
  if key = 'THEME' then
  begin
    { Only a theme this adapter can show: a saved colour theme on a mono boot
      keeps the default rather than applying an invisible one. }
    for n := 0 to High(TThemes) do
      if ThemeVisible(n) and (UpCase(ThemeName(n)) = UpCase(val)) then
      begin
        ApplyTheme(n);
        Break;
      end;
  end
  else if key = 'WRAP' then WrapOn := (val = '1')
  else if key = 'HIGHLIGHT' then HighlightEnabled := (val = '1')
  else if key = 'CRLF' then UseCRLF := (val = '1')
  else if key = 'FINALNL' then InsertFinalNL := (val = '1')
  else if key = 'ROWS' then
    { SetScreenRows clamps to the adapter ceiling and its BDA verify falls back
      to 25 if the mode is refused, so a stale value is harmless. }
    if IniByte(val, rows) then SetScreenRows(rows);
end;

procedure LoadSettings;
var
  s, line: string;
  i: Integer;
begin
  if not ReadFileAll(INI_NAME, s) then
  begin
    { First run has no file: absence is the normal case, not a failure to
      leave sitting in FileErrKind for the next real operation to misreport. }
    FileErrKind := FIO_OK;
    FileErrCode := 0;
    Exit;
  end;
  line := '';
  for i := 1 to Length(s) do
    if s[i] = #10 then
    begin
      { CRLF tolerance: a #13 right before the #10 is line end, not content. }
      if (Length(line) > 0) and (line[Length(line)] = #13) then
        SetLength(line, Length(line) - 1);
      IniApplyLine(line);
      line := '';
    end
    else
      line := line + s[i];
  { A last line without a trailing #10: ours always ends one, a hand-edited
    one may not. }
  IniApplyLine(line);
end;

procedure SaveSettings;
var s: string;
begin
  { LF endings: the .ini is our own file and new files are LF (locked). The
    values are the LIVE ones, whatever the user has set this session. }
  s := 'THEME=' + ThemeName(ThemeIndex) + #10;
  if WrapOn then s := s + 'WRAP=1' + #10
  else s := s + 'WRAP=0' + #10;
  if HighlightEnabled then s := s + 'HIGHLIGHT=1' + #10
  else s := s + 'HIGHLIGHT=0' + #10;
  if UseCRLF then s := s + 'CRLF=1' + #10
  else s := s + 'CRLF=0' + #10;
  if InsertFinalNL then s := s + 'FINALNL=1' + #10
  else s := s + 'FINALNL=0' + #10;
  s := s + 'ROWS=' + Int16ToStr(ScreenRows) + #10;
  if WriteFileAll(INI_NAME, s) then
    StatusMsg := 'Settings saved'
  else
    StatusMsg := FileFailMsg('Settings save failed');
end;
{ Options > Syntax highlighting: flip the F3 role layer. No document change and
  no scroll state -- only the attribute bytes re-derive (RefreshTheme) and every
  text row is marked dirty so it rescans and repaints under the new aRole. The
  status row reports the new state, the same convention Wrap uses. Chrome is
  untouched, so unlike ToggleWrap this does NOT force a chrome repaint.
  Session-only, like Wrap and Tabs: no config file exists in this build. }
procedure ToggleHighlight;
begin
  HighlightEnabled := not HighlightEnabled;
  RefreshTheme;
  MarkAllDirty;
  if HighlightEnabled then StatusMsg := 'Syntax highlighting on'
  else StatusMsg := 'Syntax highlighting off';
end;

{ Left column of menu i's caption: captions pack from column 1 with a one-column gap, and a
  RightAlign menu pins to the right edge. Recomputed per call (four iterations) so there is no
  cached layout to invalidate when a title changes. }
function MenuBarCol(i: Integer): Integer;
var k, col: Integer;
begin
  if MenuDefs[i].RightAlign then
    Exit(COLS - Length(MenuDefs[i].Title) - 2);
  col := 1;
  for k := 0 to i - 1 do
    Inc(col, Length(MenuDefs[k].Title) + 3);   { ' Title ' plus one blank column }
  Result := col;
end;

procedure DrawMenuBar;
var
  i, col, pos: Integer;
  armed: Boolean;
  cap: string;
  hot: Byte;
begin
  FillRect(1, MENU_ROW, COLS, MENU_ROW, 32, aChrome);
  armed := InMenu or InMenuBar;
  for i := 0 to MenuCountMenus - 1 do
  begin
    { Two appends, not a 3-operand concat (keeps the multi-concat helper unlinked). }
    cap := ' ';
    cap := cap + MenuDefs[i].Title;
    cap := cap + ' ';
    col := MenuBarCol(i);
    if col + Length(cap) - 1 > COLS then col := COLS - Length(cap) + 1;
    if armed and (MenuSel = i) then
    begin
      PutStr(col, MENU_ROW, cap, iChrome);
      hot := iChromeHot;
    end
    else
    begin
      PutStr(col, MENU_ROW, cap, aChrome);
      hot := aChromeHot;
    end;
    { Alt letters highlight only the active object, as in EDIT (user 2026-12-06):
      every menu's letter while the bar is armed, only the open menu's with a popdown. }
    if (InMenuBar and not InMenu) or (InMenu and (MenuSel = i)) then
      for pos := 1 to Length(cap) do
        if UpCase(cap[pos]) = MenuLetter[i] then
        begin
          PutCell(col + pos - 1, MENU_ROW, Ord(cap[pos]), hot);
          Break;
        end;
  end;
end;

procedure DrawTitleBar;
var
  title: string;
  boxW, left, c: Integer;
begin
  { EDIT-style top border: box-drawing line with the filename in a reverse-video
    notch. The line runs all the way to the scrollbar column and the NE corner sits ON
    it -- there is no vertical below it, so the border joins the scrollbar directly.
    The up arrow therefore moves DOWN to the first text row (DrawVScrollBar). }
  FillRect(1, TITLE_ROW, COLS, TITLE_ROW, 32, bBody);
  PutCell(1, TITLE_ROW, G_NW, aBody);
  for c := 2 to FRAME_RCOL do PutCell(c, TITLE_ROW, G_H, aBody);
  PutCell(VSCROLL_COL, TITLE_ROW, G_NE, aBody);
  if CurFile = '' then
    title := 'Untitled'
  else
    title := ExtractFileName(CurFile);
  boxW := Length(title) + 2;
  left := (COLS - boxW) div 2 + 1;
  FillRect(left, TITLE_ROW, left+boxW-1, TITLE_ROW, 32, aChrome);
  PutStr(left+1, TITLE_ROW, title, aChrome);
end;

procedure DrawFrame;
var r: Integer;
begin
  { EDIT draws the LEFT border only. There is no right border column and no bottom
    border row: the text area extends to FRAME_RCOL and to EDIT_BOTTOM, and the
    h-scrollbar row owns its own end bars. G_SW/G_SE are consequently unused here --
    the frame is open on the right and bottom by design, not unfinished. }
  for r := EDIT_TOP to EDIT_BOTTOM do
    PutCell(FRAME_LCOL, r, G_V, aBody);
end;

{ The selection's span within a paragraph, in paragraph-relative merged columns:
  the caret offset of the lower end (clipped to the paragraph start) and of the
  upper end (clipped to the paragraph end). A cell at merged column v is shaded
  when selLo <= v < selHi. Empty (0,0) when the selection misses the paragraph. }
procedure ParaSelSpan(para: Integer; out selLo, selHi: LongInt);
var
  k1: Integer;
  loLine, loCol, hiLine, hiCol: Integer;
  paraEnd: LongInt;
begin
  selLo := 0;
  selHi := 0;
  if not SelOn then Exit;
  SelNorm(loLine, loCol, hiLine, hiCol);
  if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
  else k1 := Length(Lines);
  if (hiLine < ParaStartLine[para]) or (loLine >= k1) then Exit;
  paraEnd := LineCol[k1 - 1] + VCols(Lines[k1 - 1], Length(Lines[k1 - 1]));
  if loLine >= ParaStartLine[para] then
    selLo := LineCol[loLine] + VCols(Lines[loLine], loCol)
  else
    selLo := 0;
  if hiLine < k1 then
    selHi := LineCol[hiLine] + VCols(Lines[hiLine], hiCol)
  else
    selHi := paraEnd;
end;

{ Paint one display row of a paragraph: the merged cells from startCol to
  endCol (paragraph-relative columns), blanking the rest of the row. The walk
  starts at the line/byte holding startCol and crosses line boundaries via join
  spaces, so a row can span two source lines. screenRow is 1-based; base = the
  Shadow index of the row's first text cell. }
procedure PaintMergedRow(screenRow, base, para: Integer;
  startCol, endCol: LongInt; visW: Integer; selLo, selHi: LongInt);
var
  k, k1, p, cell, w, pad: Integer;
  ch, oem: Byte;
  attr: Byte;
  v: LongInt;
  atJoin: Boolean;
  line: string;
  lastK: Integer;   { F3: the line SpanBuf currently describes, -1 = none }
begin
  lastK := -1;
  for cell := 0 to visW - 1 do
  begin
    Shadow[base + cell].Ch   := 32;
    Shadow[base + cell].Attr := bBody;
  end;
  RowDirty[screenRow] := True;
  DirtyAny := True;
  if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
  else k1 := Length(Lines);
  { the line holding startCol: the smallest k with startCol < LineCol[k] + the
    line's width; if startCol < LineCol[k] it is the join space before line k }
  k := ParaStartLine[para];
  while (k < k1 - 1) and (startCol >= LineCol[k] + VCols(Lines[k], Length(Lines[k]))) do Inc(k);
  atJoin := startCol < LineCol[k];
  if atJoin then
    p := 1
  else
    p := ByteAtCol(Lines[k], Integer(startCol - LineCol[k]));
  v := startCol;
  while v < endCol do
  begin
    if atJoin then
    begin
      ch := 32;
      w := 1;
    end
    else
    begin
      line := Lines[k];
      if p > Length(line) then
      begin
        if k = k1 - 1 then Break;   { paragraph end }
        atJoin := True;
        Continue;
      end;
      ch := Ord(line[p]);
      if ch = 9 then w := TabWidth(Integer(v - LineCol[k]))
      else if IsCont(ch) then w := 0
      else w := 1;
    end;
    if w > 0 then
    begin
      { the cell belongs to the selection when its column does; a TAB shades
        every cell it expands into }
      if (v >= selLo) and (v < selHi) then attr := iBody
      else
      begin
        { F3: the role attribute for this character's first byte. The span
          walk runs parallel to the paint walk, forward only; spans tile the
          markup regions alone, so bytes before a span's Start wear aBody.
          A merged row flows across the paragraph's source lines but SpanBuf
          describes ONE line, so re-scan whenever p switches lines -- without
          this, only the first line's spans match (the caller scanned just its
          own line) and every later line's markup paints as body (user's
          wrapped sample paragraph, 2026-12-17). One scan per line per row
          draw; MdScanLine is linear and rows are few. }
        if k <> lastK then
        begin
          ScanLineForRoles(k, Lines[k]);
          SpanIdx := 0;
          lastK := k;
        end;
        while (SpanIdx < SpanN) and ((p - 1) >= SpanBuf[SpanIdx].Finish) do
          Inc(SpanIdx);
        if (SpanIdx < SpanN) and ((p - 1) >= SpanBuf[SpanIdx].Start) then
          attr := aRole[SpanBuf[SpanIdx].Role]
        else
          attr := aBody;
      end;
      if (ch = 9) and (TabStop = 0) then
      begin
        { raw tab: one cell holding the tab byte, the CP437 tab glyph }
        Shadow[base + Integer(v - startCol)].Ch   := 9;
        Shadow[base + Integer(v - startCol)].Attr := attr;
      end
      else
      begin
        pad := w;
        if v + pad > endCol then pad := Integer(endCol - v);   { clip at endCol }
        if ch = 9 then
          for cell := 0 to pad - 1 do
          begin
            Shadow[base + Integer(v - startCol) + cell].Ch   := 32;
            Shadow[base + Integer(v - startCol) + cell].Attr := attr;
          end
        else
        begin
          if ch < $80 then oem := ch
          else oem := OemFromCp(Utf8CpAt(line, p));
          Shadow[base + Integer(v - startCol)].Ch   := oem;
          Shadow[base + Integer(v - startCol)].Attr := attr;
        end;
      end;
    end;
    Inc(v, w);
    if atJoin then
    begin
      atJoin := False;
      Inc(k);
      p := 1;
    end
    else
    begin
      if IsCont(ch) then Inc(p)
      else Inc(p, Utf8CharLen(ch));
    end;
  end;
end;

{ F1: the wrapped text area. VScroll is in display-row units. Each visible
  display row is a segment of one paragraph's merged text (it can span two
  source lines), painted by PaintMergedRow. Clean lines are skipped (their rows
  are already in the shadow) but their row count still advances the row cursor.
  HScroll is inert: a row is exactly the window wide. }
procedure DrawTextAreaWrapped;
var
  j: Integer;
  visH, visW: Integer;
  selLo, selHi: LongInt;
  row, tail: LongInt;
  para, k1: Integer;
  paraLen, paraLastRow, startCol, endCol: LongInt;
begin
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  visW := EDIT_RIGHT - EDIT_LEFT + 1;
  if VScroll < 0 then VScroll := 0;
  if VScroll >= RowTotal then VScroll := RowTotal - 1;
  row := VScroll;
  j := RMLineAt(VScroll);
  while (row < VScroll + visH) and (j < Length(Lines)) do
  begin
    if RowCnt[j] = 0 then
    begin
      LineDirty[j] := False;   { text lives in the previous line's rows }
      Inc(j);
      Continue;
    end;
    if LineDirty[j] then
    begin
      LineDirty[j] := False;
      { F3: scan the dirty line once; the paint walk consumes the spans. }
      if HighlightOn then ScanLineForRoles(j, Lines[j]) else SpanN := 0;
      SpanIdx := 0;
      para := ParaOf(j);
      ParaSelSpan(para, selLo, selHi);
      if para + 1 < Length(ParaStartLine) then k1 := ParaStartLine[para + 1]
      else k1 := Length(Lines);
      paraLen := LineCol[k1 - 1] + VCols(Lines[k1 - 1], Length(Lines[k1 - 1]));
      if para + 1 < Length(ParaStartLine) then
        paraLastRow := RMLineStart(ParaStartLine[para + 1]) - 1
      else
        paraLastRow := RowTotal - 1;
      while (row < RMLineStart(j) + RowCnt[j]) and (row < VScroll + visH) do
      begin
        startCol := RowStartCol[row];
        if row + 1 <= paraLastRow then
          endCol := RowStartCol[row + 1]
        else
          endCol := paraLen;
        PaintMergedRow(row - VScroll + EDIT_TOP,
          (row - VScroll + EDIT_TOP - 1) * COLS + EDIT_LEFT - 1,
          para, startCol, endCol, visW, selLo, selHi);
        Inc(row);
      end;
    end;
    row := RMLineStart(j) + RowCnt[j];
    Inc(j);
  end;
  { Blank the rows below the last display row. LineDirty cannot reach them
    (sized to Lines), so this is the only thing that clears overlay pixels
    there. }
  if TailDirty then
  begin
    tail := RowTotal - VScroll;   { first viewport row past the document }
    if tail < 0 then tail := 0;
    if tail < visH then
      FillRect(EDIT_LEFT, EDIT_TOP + tail, EDIT_RIGHT, EDIT_BOTTOM, 32, bBody);
    TailDirty := False;
  end;
end;

{ The wrap-off paint, kept intact: Phase 4's gate is that wrap-off reproduces
  the pre-wrap screen byte-for-byte. }
procedure DrawTextAreaLegacy;
var
  i, j, b, cell, base, n, vcol, pad: Integer;
  tail: LongInt;   { VScroll is LongInt; wrap-off keeps it within Integer range }
  line: string;
  visH, visW: Integer;
  ch, oem: Byte;
  selLo, selHi: Integer;
  attr: Byte;
begin
  { UTF-8 buffer, one CP437 screen cell per character (ASCII fast path);
    HScroll is a byte offset snapped to a character start per line. }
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
      Shadow[base + cell].Attr := bBody;
    end;
    if j < Length(Lines) then
    begin
      line := Lines[j];
      SelSpanFor(j, Length(line), selLo, selHi);
      { F3: scan the dirty line once; the paint walk consumes the spans. }
      if HighlightOn then ScanLineForRoles(j, line) else SpanN := 0;
      SpanIdx := 0;
      b := HScroll + 1;
      while (b > 1) and (b <= Length(line)) and IsCont(Ord(line[b])) do Dec(b);
      cell := 0;
      vcol := VCols(line, b - 1);   { TABs before the window shift every column }
      while (b <= Length(line)) and (cell < visW) do
      begin
        { b is 1-based, the span is 0-based: a cell belongs to the selection when its
          FIRST byte does, so a TAB shades every cell it expands into }
        if (b - 1 >= selLo) and (b - 1 < selHi) then attr := iBody
        else
        begin
          { F3: role attribute, same parallel walk as the wrapped painter. }
          while (SpanIdx < SpanN) and ((b - 1) >= SpanBuf[SpanIdx].Finish) do
            Inc(SpanIdx);
          if (SpanIdx < SpanN) and ((b - 1) >= SpanBuf[SpanIdx].Start) then
            attr := aRole[SpanBuf[SpanIdx].Role]
          else
            attr := aBody;
        end;
        ch := Ord(line[b]);
        if ch = 9 then
        begin
          { raw tabs (stop 0): one cell holding the tab byte itself, so the CP437
            font draws its tab glyph -- the FreeDOS Edit look, at one column }
          if TabStop = 0 then
          begin
            if cell < visW then
            begin
              Shadow[base + cell].Ch   := 9;
              Shadow[base + cell].Attr := attr;
              Inc(cell);
            end;
            Inc(vcol);
            Inc(b);
            Continue;
          end;
          { TAB: emit spaces to the next stop; keep the column count true even
            when the padding runs past the right window edge }
          pad := TabWidth(vcol);
          while (pad > 0) and (cell < visW) do
          begin
            Shadow[base + cell].Ch   := 32;
            Shadow[base + cell].Attr := attr;
            Inc(cell); Dec(pad); Inc(vcol);
          end;
          Inc(vcol, pad);
          Inc(b);
          Continue;
        end;
        if ch < $80 then
        begin oem := ch; n := 1; end
        else
        begin oem := OemFromCp(Utf8CpAt(line, b)); n := Utf8CharLen(ch); end;
        Shadow[base + cell].Ch   := oem;
        Shadow[base + cell].Attr := attr;
        Inc(cell);
        Inc(vcol);
        Inc(b, n);
      end;
    end;
  end;
  { Blank the rows below the last line. LineDirty cannot reach them (sized to
    Lines), so this is the only thing that clears overlay pixels there. }
  if TailDirty then
  begin
    tail := Length(Lines) - VScroll;   { first viewport row past the last line }
    if tail < 0 then tail := 0;
    if tail < visH then
      FillRect(EDIT_LEFT, EDIT_TOP + tail, EDIT_RIGHT, EDIT_BOTTOM, 32, bBody);
    TailDirty := False;
  end;
end;

procedure DrawTextArea;
begin
  if WrapOn then DrawTextAreaWrapped
  else DrawTextAreaLegacy;
end;

procedure DrawVScrollBar;
var
  r, visH, trackH, thumbTop: Integer;
  total: LongInt;   { RowTotal when wrapped: display rows, not lines }
begin
  { EDIT puts the up/down arrows ON the first and last text rows of the scrollbar
    column, with the track and thumb filling the rows between them. There is no
    bottom border row, so the track is one row SHORTER than visH: the thumb
    represents visH text rows but is DRAWN in the shorter track, and conflating
    the two counts mis-scales it. }
  visH  := EDIT_BOTTOM - EDIT_TOP + 1;
  trackH := EDIT_BOTTOM - EDIT_TOP - 1;
  if WrapOn then total := RowTotal
  else total := Length(Lines);
  { The thumb is ONE CELL marking POSITION, not a bar whose length encodes the
    visible fraction (G_TRACK above carries the measured glyph). Mapping: the scroll
    offset spread across the trackH-1 slots a 1-cell thumb can occupy; content that
    fits leaves it at the head, same as EDIT on an empty file. }
  thumbTop := 0;
  if (total > visH) and (trackH > 1) then
    thumbTop := VScroll * (trackH - 1) div (total - visH);
  if thumbTop > trackH - 1 then thumbTop := trackH - 1;  { clamp: VScroll is trusted, not assumed }
  PutCell(VSCROLL_COL, EDIT_TOP, G_UP, aBody);
  PutCell(VSCROLL_COL, EDIT_BOTTOM, G_DN, aBody);
  for r := EDIT_TOP+1 to EDIT_BOTTOM-1 do
    PutCell(VSCROLL_COL, r, G_TRACK, aBody);
  if trackH > 0 then
    PutCell(VSCROLL_COL, EDIT_TOP + 1 + thumbTop, 32, iBody);
end;

procedure DrawHScrollBar;
var
  c, visW, trackW, total, thumbLeft: Integer;
begin
  if WrapOn then
  begin
    { No horizontal scroll while wrapped: a row is exactly the window wide. The
      row blanks, but the end bars stay -- the left border and the scrollbar
      column must not gap. }
    FillRect(1, HSCROLL_ROW, COLS, HSCROLL_ROW, 32, bBody);
    PutCell(FRAME_LCOL,  HSCROLL_ROW, G_V, aBody);
    PutCell(VSCROLL_COL, HSCROLL_ROW, G_V, aBody);
    Exit;
  end;
  { Measured off EDIT: this row carries a vertical bar at BOTH ends (col 1 and the
    scrollbar column -- EDIT's right bar is how the scrollbar column terminates), the
    arrows one cell inside them, and the track between. The row fills and draws its
    own end bars rather than relying on DrawFrame, so it does not depend on draw order. }
  FillRect(1, HSCROLL_ROW, COLS, HSCROLL_ROW, 32, bBody);
  PutCell(FRAME_LCOL,    HSCROLL_ROW, G_V,  aBody);
  PutCell(VSCROLL_COL,   HSCROLL_ROW, G_V,  aBody);
  PutCell(2,             HSCROLL_ROW, G_LF, aBody);
  PutCell(FRAME_RCOL,    HSCROLL_ROW, G_RR, aBody);
  visW   := EDIT_RIGHT - EDIT_LEFT + 1;
  trackW := FRAME_RCOL - 3;   { cols 3 .. FRAME_RCOL-1, inside the arrows }
  total := MaxLineLen;   { cached; was an O(document) scan every frame }
  { One-cell position thumb, same as DrawVScrollBar above: the thumb is a SPACE with
    the inverse attr, not a bar whose length encodes the visible fraction. }
  thumbLeft := 0;
  if (total > visW) and (trackW > 1) then
    { LongInt: HScroll x (trackW-1) overflows 16-bit past ~437 bytes scrolled }
    thumbLeft := LongInt(HScroll) * (trackW - 1) div (total - visW);
  if thumbLeft > trackW - 1 then thumbLeft := trackW - 1;  { clamp: HScroll is trusted, not assumed }
  for c := 3 to FRAME_RCOL-1 do
    PutCell(c, HSCROLL_ROW, G_TRACK, aBody);
  if trackW > 0 then
    PutCell(3 + thumbLeft, HSCROLL_ROW, 32, iBody);
end;

{ two-digit uppercase hex, for the telemetry line }
function HexB(b: Byte): string;
const D: array[0..15] of Char = '0123456789ABCDEF';
begin
  Result := D[b shr 4] + D[b and $0F];
end;

function FormatPos: string;
var s: string;
  v, i, col: LongInt;
begin
  { Builds "NNNNN:NNN" digit by digit: no per-digit allocation on this
    per-keystroke path. }
  v := CurLine + 1;
  col := VCols(Lines[CurLine], CurCol) + 1;   { screen column, so TABs count }
  if col < 1000 then
  begin
    SetLength(s, 9);
    for i := 5 downto 1 do
    begin s[i] := Chr(48 + (v mod 10)); v := v div 10; end;
    s[6] := ':';
    for i := 9 downto 7 do
    begin s[i] := Chr(48 + (col mod 10)); col := col div 10; end;
  end
  else
  begin
    { Wrapped rows are window-wide, but logical lines are not: past column 999
      the 3-digit field silently truncated (col 1500 printed as 500). Widen to
      4 digits only when needed so the common case stays byte-identical to the
      classic format -- the Phase 4 wrap-off gate depends on that. Ceiling is
      9999; a longer line truncates as the classic format did past 999. }
    SetLength(s, 10);
    for i := 5 downto 1 do
    begin s[i] := Chr(48 + (v mod 10)); v := v div 10; end;
    s[6] := ':';
    for i := 10 downto 7 do
    begin s[i] := Chr(48 + (col mod 10)); col := col div 10; end;
  end;
  FormatPos := s;
end;

procedure DrawStatusBar;
var
  left, center, right, desc: string;
  c: Integer;
begin
  FillRect(1, STATUS_ROW, COLS, STATUS_ROW, 32, aStatus);
  if InMenu then
  begin
    { EDIT behavior: the status line describes the highlighted item; a flyout
      describes its cursor instead, since that is what Enter would commit }
    if SubOpen then desc := 'Enter selects, Esc goes back'
    { A disabled item says so HERE: while a menu is open the status row shows the item
      description, not StatusMsg, so a message set in ExecuteMenuItem is never drawn. }
    { A divider has nothing to describe -- it is a rule, not a command. Checked BEFORE
      the enabled test, because MenuIsEnabled is False for a divider and would otherwise
      print 'Not available yet' on a line. }
    else if MenuIsDivider(MenuSel, MenuItem) then desc := ''
    else if not MenuIsEnabled(MenuSel, MenuItem) then desc := 'Not available yet'
    else desc := MenuDescs[MenuDefs[MenuSel].Start + MenuRowToIdx(MenuSel, MenuItem)];
    PutStr(2, STATUS_ROW, desc, aStatus);
    right := FormatPos;
    PutStr(COLS - Length(right) + 1, STATUS_ROW, right, aStatus);
    Exit;
  end;
  if InMenuBar then
    left := 'F1=Help  Enter=Display Menu  Esc=Cancel  Arrow=Next Item'
  else
    left := 'F1=Help  Alt=Menu';
  if PerfOn then
  begin
    { Left-aligned and SHORT: the status row is 80 cols with line:col at col 72, so the whole readout
  must fit ~68 chars. Never put an unmeasured CPU baseline here; tick timings are machine-relative. }
    { Sequential appends: a long `+` chain compiles to _fpc_ansistr_concat_multi_,
      a 1,167 B helper that stays linked if any multi-way concat remains. }
    center := 'bt';
    center := center + Int16ToStr(BootMs div 10);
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
    { both counters only ever climb, so they are the ONLY values in this file that can
      pass 32,767: hence IntToStrLocal(LongInt), not the 16-bit Int16ToStr. }
    center := center + IntToStrLocal(AltSeen);
    center := center + ' n=';
    center := center + IntToStrLocal(KeyCount);
    left := '';
  end
  else if InMenuBar then
    center := ''          { the hint line owns the whole bar (EDIT) }
  else
  begin
    center := StatusMsg;
    { A live selection reports its size in the HINT slot: the message slot holds the last
      message, which stays until something replaces it, so that slot is not where this fits. }
    if SelHasSpan then
    begin
      left := 'Selected ';
      left := left + Int16ToStr(SelByteCount);
      left := left + ' bytes';
    end;
  end;
  right  := FormatPos;
  PutStr(1, STATUS_ROW, left, aStatus);
  PutStr(COLS - Length(right) + 1, STATUS_ROW, right, aStatus);
  { OVR sits left of line:col; insert mode leaves the row clean (D3). /P telemetry
    owns the whole row, so it skips there. }
  if Overwrite and not PerfOn then
    PutStr(COLS - Length(right) - 3, STATUS_ROW, 'OVR', aStatus);
  if center <> '' then
  begin
    if PerfOn then c := 1   { telemetry needs the whole row, left-aligned }
    else c := (COLS - Length(center)) div 2 + 1;
    if c < 1 then c := 1;
    PutStr(c, STATUS_ROW, center, aStatus);
  end;
end;

{ /P only: the mouse state at the right end of the menu row, which has the room
  the status row has not. Live from the idle poll, so it shows the last cell the
  pointer was seen in - and with no driver, `M none`, which is the answer that
  matters on a machine without one. }
procedure DrawMouseTel;
var s: string;
begin
  if not PerfOn then Exit;
  { Sequential appends only: a multi-operand + chain links back
    fpc_ansistr_concat_multi, the 1,167 B helper the rest of this file avoids. }
  s := 'M ';
  if MousePresent then
  begin
    s := s + Int16ToStr(MouseCol);
    s := s + ',';
    s := s + Int16ToStr(MouseRow);
    s := s + ' b';
    s := s + Int16ToStr(MouseBtnCount);
    if (MouseBtn and MB_LEFT) <> 0 then s := s + ' L';
    if (MouseBtn and MB_RIGHT) <> 0 then s := s + ' R';
    if MouseWheelAcc <> 0 then
    begin
      s := s + ' w';
      s := s + Int16ToStr(MouseWheelAcc);
    end;
    s := s + ' k';
    s := s + IntToStrLocal(MouseWake);
  end
  else
    s := s + 'none';
  { Build-40 shift+arrow diagnostic: the last key INT 16h delivered (char/scan)
    and the 0040:17 byte sampled at its dispatch -- K<ch>/<scan>/<flags> in hex.
    k17 on the status row is the LIVE BDA byte; kf here is the dispatch-time one. }
  s := s + ' K';
  s := s + HexB(Ord(KeyCh));
  s := s + '/';
  s := s + HexB(KeyScan);
  s := s + '/';
  s := s + HexB(KeyFlags);
  PutStr(COLS - Length(s), MENU_ROW, s, aChrome);
end;

{ Parent label with the live value in parentheses, FreeDOS-Edit style: "Tabs (8)".
  Sequential appends -- a 3-operand + chain pulls in the concat_multi helper. }
function TabItemLabel: string;
var s: string;
begin
  s := 'Tabs (';
  s := s + Int16ToStr(TabStop);
  s := s + ')';
  TabItemLabel := s;
end;

{ Same idiom for the Syntax highlighting toggle: "Syntax highlighting (on)" /
  "(off)" -- the state is the label. }
function HighlightItemLabel: string;
begin
  if HighlightEnabled then HighlightItemLabel := 'Syntax highlighting (on)'
  else HighlightItemLabel := 'Syntax highlighting (off)';
end;

{ Mouse on the chrome.
  Every box below is the SAME arithmetic as the draw code that paints it, kept side by
  side rather than shared: the same mirroring the caret placement does for DrawTextArea.
  A hit box copied from a stale screenshot, or left behind when a title changes width,
  is the failure mode to avoid. }

procedure ExecuteMenuItem; forward;

var
  { Scratch for the box maths; globals only so no caller has to carry four out-params. }
  PopLeft, PopTop, PopW, PopH: Integer;
  FlyLeft, FlyTop, FlyW, FlyH: Integer;

{ Caption under the pointer, or -1. Same layout pass as DrawMenuBar, right-edge clamp included. }
function MenuBarHit: Integer;
var i, col, n: Integer;
begin
  Result := -1;
  for i := 0 to MenuCountMenus - 1 do
  begin
    n := Length(MenuDefs[i].Title) + 2;      { ' Title ' }
    col := MenuBarCol(i);
    if col + n - 1 > COLS then col := COLS - n + 1;
    if (MouseCol >= col) and (MouseCol < col + n) then Exit(i);
  end;
end;

{ Open the caption, switch to it, or close it when it is already the open one. A drag
  along the bar tracks the pointer, so sliding to another caption before releasing
  leaves THAT one open, as it does under EDIT. }
procedure HandleMouseMenuBar;
var i: Integer;
begin
  i := MenuBarHit;
  if i < 0 then
  begin
    { Pressed on the bare rest of the bar row: that is the way out of the bar. }
    if MouseEvt = ME_PRESS then
    begin InMenu := False; InMenuBar := False; SubOpen := False; end;
    Exit;
  end;
  if (MouseEvt = ME_PRESS) and InMenu and (MenuSel = i) then
  begin
    InMenu := False; InMenuBar := False; SubOpen := False;   { the open title closes }
    Exit;
  end;
  MenuSel := i; MenuItem := 0; SubOpen := False;
  InMenu := True; InMenuBar := True;
end;

{ The popdown box, as DrawPopdown computes it. }
procedure PopdownRect;
begin
  PopW := MenuDefs[MenuSel].Width;
  if MenuDefs[MenuSel].RightAlign then PopLeft := COLS - PopW
  else
  begin
    PopLeft := MenuBarCol(MenuSel);
    if PopLeft < 1 then PopLeft := 1;
  end;
  PopTop := MENU_ROW + 1;
  PopH := MenuCount(MenuSel) + 2;
end;

{ The open flyout's box, as DrawFlyout computes it: hung off the CURRENT parent row. }
procedure FlyoutRect;
begin
  PopdownRect;
  FlyW := FlyoutWidth(FlyoutKind(MenuSel, MenuItem));
  FlyH := FlyoutCount(FlyoutKind(MenuSel, MenuItem)) + 2;
  FlyLeft := PopLeft + PopW;
  { A parent near the right edge pushes the flyout off-screen once the bar holds 8
    menus (Options > Tabs): hang it to the LEFT of the parent instead. FlyoutRect is
    the single source of the box, so DrawFlyout and the mouse hit-test stay in step. }
  if FlyLeft + FlyW > COLS + 1 then
    FlyLeft := PopLeft - FlyW;
  if FlyLeft < 1 then FlyLeft := 1;
  FlyTop := PopTop + MenuItem;
end;

{ True when the popdown or the flyout took the click; False means it fell outside both.
  A PRESS commits, a DRAG only moves the cursor -- otherwise dragging across an item
  would run its command once per motion event. }
function HandleMousePopdown: Boolean;
var i: Integer;
begin
  Result := False;
  if SubOpen then
  begin
    FlyoutRect;
    if (MouseCol >= FlyLeft) and (MouseCol < FlyLeft + FlyW) and
       (MouseRow >= FlyTop) and (MouseRow < FlyTop + FlyH) then
    begin
      Result := True;
      i := MouseRow - (FlyTop + 1);        { interior rows only; the frame is inert }
      if (i >= 0) and (i < FlyoutCount(FlyoutKind(MenuSel, MenuItem))) then
      begin
        SubItem := i;
        if MouseEvt = ME_PRESS then CommitFlyout;
      end;
      Exit;
    end;
  end;
  PopdownRect;
  if (MouseCol < PopLeft) or (MouseCol >= PopLeft + PopW) or
     (MouseRow < PopTop) or (MouseRow >= PopTop + PopH) then Exit;
  Result := True;
  i := MouseRow - (PopTop + 1);
  if (i < 0) or (i >= MenuCount(MenuSel)) then Exit;         { top/bottom border }
  if MenuIsDivider(MenuSel, i) then Exit;                   { a rule is not a target }
  MenuItem := i;
  { ExecuteMenuItem owns every consequence: it opens the flyout for a setting, runs the
    command otherwise, and no-ops on a disabled item exactly as Enter does. }
  if MouseEvt = ME_PRESS then ExecuteMenuItem;
end;

{ Vertical bar: the arrows step a line, the track jumps to the fraction it marks, and a
  drag repeats both -- ME_DRAG fires once per motion, so jiggling the held button on an
  arrow scrolls. Holding it perfectly still still does nothing: there is no timer. }
procedure HandleMouseVBar;
var visH, trackH, slot: Integer;
  total: LongInt;   { RowTotal when wrapped: display rows, not lines }
begin
  if (MouseRow < EDIT_TOP) or (MouseRow > EDIT_BOTTOM) then Exit;   { corner cells inert }
  if MouseRow = EDIT_TOP then begin SetVScroll(VScroll - 1); Exit; end;
  if MouseRow = EDIT_BOTTOM then begin SetVScroll(VScroll + 1); Exit; end;
  visH := EDIT_BOTTOM - EDIT_TOP + 1;
  trackH := EDIT_BOTTOM - EDIT_TOP - 1;
  if trackH < 2 then Exit;
  slot := MouseRow - (EDIT_TOP + 1);
  if slot > trackH - 1 then slot := trackH - 1;
  if WrapOn then total := RowTotal
  else total := Length(Lines);
  if total <= visH then begin SetVScroll(0); Exit; end;
  { LongInt: slot x (total - visH) overflows 16-bit on a wrapped document }
  SetVScroll(LongInt(slot) * (total - visH) div (trackH - 1));   { inverse of the thumb map }
end;

{ Horizontal bar, same shape. The step is one BYTE, the unit HScroll and the thumb map
  both use, so a TAB scrolls its whole width: coarse, but never out of step with the thumb. }
procedure HandleMouseHBar;
var visW, trackW, slot: Integer;
  total: LongInt;   { MaxLineLen: a long line }
begin
  if MouseCol = 2 then begin SetHByte(HScroll - 1); Exit; end;
  if MouseCol = FRAME_RCOL then begin SetHByte(HScroll + 1); Exit; end;
  if (MouseCol < 3) or (MouseCol > FRAME_RCOL - 1) then Exit;   { end bars inert }
  trackW := FRAME_RCOL - 3;
  if trackW < 2 then Exit;
  slot := MouseCol - 3;
  if slot > trackW - 1 then slot := trackW - 1;
  visW := EDIT_RIGHT - EDIT_LEFT + 1;
  total := MaxLineLen;
  if total <= visW then begin SetHByte(0); Exit; end;
  { LongInt: slot x (total - visW) overflows 16-bit on a long line (the v-bar's fix) }
  SetHByte(LongInt(slot) * (total - visW) div (trackW - 1));
end;

{ The chrome's answer to an event. True = consumed, keep it from the text area. }
function HandleMouseChrome: Boolean;
begin
  Result := True;
  if InMenu then
  begin
    { With a popdown open the bar row still switches menus, the boxes take their own
      cells, and a click clear of everything dismisses the menu: the keyboard Esc backs
      out to the bar, but a mouse click away means "get out of the way". }
    if MouseRow = MENU_ROW then HandleMouseMenuBar
    else if not HandleMousePopdown then
    begin InMenu := False; InMenuBar := False; SubOpen := False; end;
    Exit;
  end;
  if MouseRow = MENU_ROW then begin HandleMouseMenuBar; Exit; end;
  if MouseCol = VSCROLL_COL then begin HandleMouseVBar; InMenuBar := False; Exit; end;
  if MouseRow = HSCROLL_ROW then begin HandleMouseHBar; InMenuBar := False; Exit; end;
  { Anywhere else the click does what it would have done unarmed, so the Alt state
    simply ends and the text area still gets it. }
  InMenuBar := False;
  Result := False;
end;

{ The flyout, hung off its parent row. The highlight is the CURSOR, not the committed
  value: the whole point is to look over the choices without changing anything. The box
  comes from FlyoutRect -- the SAME source the mouse hit-test uses -- so a right-edge
  parent (Options > Tabs, once the bar holds 8 menus) flips left in both at once. }
procedure DrawFlyout(kind: Integer);
var i: Integer;
begin
  FlyoutRect;
  FillRect(FlyLeft, FlyTop, FlyLeft+FlyW-1, FlyTop+FlyH-1, 32, aDialog);
  DrawBox(FlyLeft, FlyTop, FlyLeft+FlyW-1, FlyTop+FlyH-1, aDialog);
  for i := 0 to FlyoutCount(kind) - 1 do
  begin
    if i = SubItem then
      PutStr(FlyLeft+2, FlyTop+1+i, FlyoutName(kind, i), iDialog)
    else
      PutStr(FlyLeft+2, FlyTop+1+i, FlyoutName(kind, i), aDialog);
    { Line Endings marks the live state in the margin; the margin is on the aDialog
      field whatever the selection, so the mark is plain aDialog. }
    if FlyoutChecked(kind, i) then
      PutCell(FlyLeft+1, FlyTop+1+i, G_CHECK, aDialog);
  end;
end;

procedure DrawPopdown;
var
  left, top, w, h, i, idx, pos: Integer;
  attr: Byte;
  lab: string;
begin
  w := MenuDefs[MenuSel].Width;
  if MenuDefs[MenuSel].RightAlign then left := COLS - w
  else
  begin
    left := MenuBarCol(MenuSel);
    if left < 1 then left := 1;
  end;
  top := MENU_ROW + 1;
  h := MenuCount(MenuSel) + 2;
  FillRect(left, top, left+w-1, top+h-1, 32, aDialog);
  DrawBox(left, top, left+w-1, top+h-1, aDialog);
  for i := 0 to MenuCount(MenuSel) - 1 do
  begin
    idx := MenuDefs[MenuSel].Start + MenuRowToIdx(MenuSel, i);
    { A divider is a rule across the interior, not a row of text: no label, no
      shortcut, no flyout pointer, and never the inverse attr (it cannot be the
      selected item -- navigation skips it -- but drawing it inverse would also
      turn the whole rule into a highlight bar if a navigation bug ever landed here). }
    if MenuIsDivider(MenuSel, i) then
    begin
      FillRect(left + 1, top + 1 + i, left + w - 2, top + 1 + i, G_H, aDialog);
      Continue;
    end;
    if i = MenuItem then attr := iDialog
    else if not MenuIsEnabled(MenuSel, i) then attr := aDim
    else attr := aDialog;
    { A flyout item is a setting, not a command: its label carries the live " (N)"
      value -- but only Tabs HAS a live value (a number). List Indent is a direction
      with no committed value, so it keeps its plain label. Wrap shows its state as
      the margin check below, never in the label. }
    if MenuHasFlyout(MenuSel, i) and (FlyoutKind(MenuSel, i) = FLY_TABS) then
      lab := TabItemLabel
    else if (MenuSel = MENU_OPTIONS) and (MenuRowToIdx(MenuSel, i) = 3) then
      lab := HighlightItemLabel
    else lab := MenuTxt[idx];
    { The selected row is a FULL-WIDTH inverse bar (EDIT's shape): the label is
      only as wide as its text, the highlight spans the interior. }
    if i = MenuItem then
      FillRect(left + 1, top + 1 + i, left + w - 2, top + 1 + i, 32, iDialog);
    PutStr(left+2, top+1+i, lab, attr);
    { MS-Edit style: the accelerator letter stands out of the item's own
      attribute; the first occurrence, MenuHot #0 = none. Selected:
      bright on the inverse bar, the other letters keep the plain inverse and
      read dim. Unselected: bright-on-black cell (mono) / white letter (colour).
      DISABLED: no highlight at all -- the letter takes the row's dim attr, so
      a not-active item stands out nowhere (user 2026-12-07). }
    if MenuHot[idx] <> #0 then
      for pos := 1 to Length(lab) do
        if UpCase(lab[pos]) = UpCase(MenuHot[idx]) then
        begin
          if i = MenuItem then
            PutCell(left+2+pos-1, top+1+i, Ord(lab[pos]), iDialogHot)
          else if not MenuIsEnabled(MenuSel, i) then
            PutCell(left+2+pos-1, top+1+i, Ord(lab[pos]), attr)
          else
            PutCell(left+2+pos-1, top+1+i, Ord(lab[pos]), aDialogHot);
          Break;
        end;
    { Wrap shows its state as the margin check (the flyout's idiom), on only; the
      mark takes the row's attr so it inverts with the selected bar. }
    if (MenuSel = MENU_OPTIONS) and (MenuRowToIdx(MenuSel, i) = 2) and WrapOn then
      PutCell(left+1, top+1+i, G_CHECK, attr);
    { The Ctrl chord prints right-aligned ("Ctrl+Z") and is ALWAYS dim, to read as
      secondary against the item text (user 2026-12-08): the disabled ink on the plain
      field, a dim ink on the selected inverse bar. Widths are checked so no label
      reaches the chord column (Format is 22 wide: Clear Format + Ctrl+\\). }
    if MenuChord[idx] <> #0 then
      if i = MenuItem then
        PutStr(left+w-8, top+1+i, 'Ctrl+' + MenuChord[idx], iChord)
      else
        PutStr(left+w-8, top+1+i, 'Ctrl+' + MenuChord[idx], aDim);
    { Flyout pointer: bright on the selected row (plain inverse is black-on-black),
      the item's own field otherwise (user 2026-12-06: not inverted). Solid triangle. }
    if MenuHasFlyout(MenuSel, i) then
      if i = MenuItem then
        PutCell(left+w-2, top+1+i, G_PTR, iDialogHot)
      else
        PutCell(left+w-2, top+1+i, G_PTR, aDialog);
  end;
  if SubOpen then DrawFlyout(FlyoutKind(MenuSel, MenuItem));
end;

procedure DrawButton(c, r: Integer; const cap: string; active: Boolean);
var
  s: string;
  a: Byte;
begin
  { One PutStr and two appends, not a 3-operand concat (helper stays linked). }
  if active then a := iDialog else a := aDialog;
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
  FillRect(6, 3, 74, 21, 32, aDialog);
  DrawBox(6, 3, 74, 21, aDialog);
  if BrowserMode = 1 then
    title := 'Open'
  else if BrowserMode = 2 then
    title := 'Save As'
  else
    title := 'Export HTML';
  c := (COLS - Length(title)) div 2 + 1;
  PutStr(c, 4, title, aDialog);
  PutStr(10, 6, 'File Name:', aDialog);
  FillRect(22, 6, 68, 6, 32, iDialog);
  PutStr(23, 6, BName, iDialog);
  driveStr := Chr(65+BDrive) + ':';
  driveStr := driveStr + BPath;
  PutStr(10, 8, driveStr, aDialog);
  PutStr(25, BROW_TOP-2, 'Files', aDialog);
  PutStr(55, BROW_TOP-2, 'Dirs/Drives', aDialog);
  DrawBox(10, BROW_TOP-1, 48, BROW_TOP+BROWS, aDialog);
  for i := 0 to BROWS - 1 do
    if BFileTop + i < Length(BFiles) then
    begin
      { The bar spans the whole row, which is also the row's whole hit area. }
      if (BFocus = 1) and (BFileTop + i = BFileSel) then
      begin
        FillRect(11, BROW_TOP+i, 47, BROW_TOP+i, 32, iDialog);
        PutStr(11, BROW_TOP+i, BFiles[BFileTop+i], iDialog);
      end
      else
        PutStr(11, BROW_TOP+i, BFiles[BFileTop+i], aDialog);
    end;
  DrawBox(52, BROW_TOP-1, 70, BROW_TOP+BROWS, aDialog);
  for i := 0 to BROWS - 1 do
    if BDirTop + i < Length(BDirs) then
    begin
      if (BFocus = 2) and (BDirTop + i = BDirSel) then
      begin
        FillRect(53, BROW_TOP+i, 69, BROW_TOP+i, 32, iDialog);
        PutStr(53, BROW_TOP+i, BDirs[BDirTop+i], iDialog);
      end
      else
        PutStr(53, BROW_TOP+i, BDirs[BDirTop+i], aDialog);
    end;
  DrawButton(14, BROW_TOP+BROWS+1, 'OK',     BFocus = 3);
  DrawButton(34, BROW_TOP+BROWS+1, 'Cancel', BFocus = 4);
  DrawButton(56, BROW_TOP+BROWS+1, 'Help',   BFocus = 5);
end;

procedure DrawHelp;
var BT: Integer;
const
  L1 = 'Help is on the way!';
  L2 = '(It''s coming soon, we have our best people on it.)';
begin
  { Placeholder until real help lands: one centred message in a box sized to it,
    centred on the live ScreenRows so it sits mid-screen at 25/43/50 alike. }
  BT := (ScreenRows - 6) div 2 + 1;
  FillRect(12, BT, 68, BT + 5, 32, aDialog);
  DrawBox(12, BT, 68, BT + 5, aDialog);
  PutStr(12 + (57 - Length(L1)) div 2, BT + 1, L1, aDialog);
  PutStr(12 + (57 - Length(L2)) div 2, BT + 2, L2, aDialog);
  PutStr(32, BT + 4, '< Press any key >', iDialog);
end;

procedure DrawAbout;
var r: Integer;
  vs: string;
  ram: string;
const
  txt: array[0..7] of string = (
{$IFDEF GFM}
    'Time to Mark It! GFM Edition',
{$ELSE}
    'Time to Mark It!',
{$ENDIF}
    '',                          { version line, filled below from constants }
    '',                          { RAM-available line, filled below }
    '',
    'Andrew Cunningham, 2026',
    '',
    'Vibe-coded locally with open-weight',
    'Apache 2.0 models on Apple Silicon Macs');
begin
  { 57 columns: the credit lines need 39. Every line is centred on the box:
    start = 12 + (57 - len) div 2. The box is one row taller than the text needs:
    the row above the border is a blank, so the key prompt does not sit on the
    credit block. }
  FillRect(12, 8, 68, 20, 32, aDialog);
  DrawBox(12, 8, 68, 20, aDialog);
  for r := 0 to High(txt) do
    PutStr(12 + (57 - Length(txt[r])) div 2, 10+r, txt[r], aDialog);
  { Int16ToStr, not Str(): Str() pulls the RTL value-to-string machinery. Two
    appends, never a `+` chain. }
  vs := APP_VERSION + ' build ';
  vs := vs + Int16ToStr(APP_BUILD);
  { The adapter kind on the version line: the only way to read the measured
    class off a VM screenshot, which is how the four machines get verified. }
  vs := vs + '  [' + VideoKindName + ']';
  PutStr(12 + (57 - Length(vs)) div 2, 11, vs, aDialog);
  { Free memory when the About opens (Dos unit MemAvail, the vmprobes figure).
    KB, not bytes: the app's IntToStr is a 16-bit shadow and bytes would
    truncate (tools/vmprobes/memprobe.pas header, 2026-12-02). }
  ram := 'RAM available: ' + Int16ToStr(Integer(MemAvail div 1024)) + ' KB';
  PutStr(12 + (57 - Length(ram)) div 2, 12, ram, aDialog);
  PutStr(32, 19, '< Press any key >', iDialog);
end;

{ The first-open intro box (user 2026-12-08), modelled on MS Edit's welcome dialog.
  The layout is the user's, verbatim: name, tagline, blank, version, credit, a
  horizontal line, and the ESC hint. Centred on the live ScreenRows so it sits
  mid-screen at 25/43/50 alike. }
procedure DrawWelcome;
var BT, c: Integer;
  vs: string;
const
{$IFDEF GFM}
  NAME   = 'Time to Mark It! GFM Edition';
  TAG    = 'A GitHub-Flavored Markdown editor for DOS.';
{$ELSE}
  NAME   = 'Time to Mark It!';
  TAG    = 'A CommonMark editor for DOS.';
{$ENDIF}
  CREDIT = 'Andrew Cunningham, 2026';
  HINT   = 'Press Esc to exit';
begin
  BT := (ScreenRows - 9) div 2 + 1;
  FillRect(12, BT, 68, BT + 8, 32, aDialog);
  DrawBox(12, BT, 68, BT + 8, aDialog);
  PutStr(12 + (57 - Length(NAME)) div 2, BT + 1, NAME, aDialog);
  PutStr(12 + (57 - Length(TAG)) div 2, BT + 2, TAG, aDialog);
  vs := APP_VERSION + ' build ';
  vs := vs + Int16ToStr(APP_BUILD);
  vs := vs + '  [' + VideoKindName + ']';
  PutStr(12 + (57 - Length(vs)) div 2, BT + 4, vs, aDialog);
  PutStr(12 + (57 - Length(CREDIT)) div 2, BT + 5, CREDIT, aDialog);
  for c := 13 to 67 do
    PutCell(c, BT + 6, G_H, aDialog);
  PutStr(12 + (57 - Length(HINT)) div 2, BT + 7, HINT, iDialog);
end;

{ Mouse over the modal layers.
  Each hit box repeats the arithmetic of the Draw routine above it rather than sharing
  it, the way PlaceCaretAtCell mirrors DrawTextArea: a draw change must be made in both. }

{ DrawButton paints '< CAP >' from column c, so it is 4 + Length(cap) columns wide. The
  row is the caller's business: the browser and the prompt box sit on different rows. }
function ButtonHit(c: Integer; const cap: string): Boolean;
begin
  Result := (MouseCol >= c) and (MouseCol < c + 4 + Length(cap));
end;

{ Wheel over the browser. The list UNDER THE POINTER scrolls, and focus goes with it: a
  wheel that left focus in the File Name field would have Enter accept that field's stale
  text instead of the entry just scrolled to. Moving the SELECTION and letting
  BrowserClampTop move the window is deliberate -- with the selection always in view the two
  look the same to the user, and moving the window instead would yank a mid-list highlight
  to the edge. Column ranges mirror DrawBrowser's two list boxes. }
procedure WheelBrowser;
var overFile, overDir: Boolean;
begin
  overFile := (MouseRow >= BROW_TOP) and (MouseRow < BROW_TOP + BROWS) and
              (MouseCol >= 11) and (MouseCol <= 47);
  overDir  := (MouseRow >= BROW_TOP) and (MouseRow < BROW_TOP + BROWS) and
              (MouseCol >= 53) and (MouseCol <= 69);
  if not (overFile or overDir) then begin MouseWheelAcc := 0; Exit; end;
  if overFile then BFocus := 1 else BFocus := 2;
  { WheelAPI sign: positive = rolled away from the user = later entries. }
  while MouseWheelAcc > 0 do begin Dec(MouseWheelAcc); BrowserDown; end;
  while MouseWheelAcc < 0 do begin Inc(MouseWheelAcc); BrowserUp; end;
end;

{ The file browser. A click focuses what is under the pointer and a second click on a list
  row runs it: the keyboard contract (Tab to it, Enter) with the Tab done by pointing. The
  browser is MODAL, so a click outside the box is ignored, not a dismissal. }
procedure HandleMouseBrowser;
var i: Integer;
  dbl: Boolean;
begin
  if (MouseCol < 6) or (MouseCol > 74) or (MouseRow < 3) or (MouseRow > 21) then Exit;
  dbl := False;
  if MouseEvt = ME_PRESS then
  begin
    dbl := (MousePressTick >= 0) and (BiosTicks - MousePressTick <= DBL_TICKS) and
           (MousePressRow = MouseRow) and (Abs(MousePressCol - MouseCol) <= DBL_COLS);
    MousePressTick := BiosTicks;
    MousePressCol  := MouseCol;
    MousePressRow  := MouseRow;
  end;
  if not ((MouseEvt = ME_PRESS) or (MouseEvt = ME_DRAG)) then Exit;
  if MouseRow = BROW_TOP + BROWS + 1 then
  begin
    { A press on a button is exactly the answer Enter gives with that button focused. }
    if MouseEvt <> ME_PRESS then Exit;
    if ButtonHit(14, 'OK') then BFocus := 3
    else if ButtonHit(34, 'Cancel') then BFocus := 4
    else if ButtonHit(56, 'Help') then BFocus := 5
    else Exit;
    BrowserEnter;
    Exit;
  end;
  { Lists: interior cells only, the frame is inert, and the index is ABSOLUTE. }
  if (MouseRow >= BROW_TOP) and (MouseRow < BROW_TOP + BROWS) then
  begin
    i := MouseRow - BROW_TOP;
    if (MouseCol >= 11) and (MouseCol <= 47) then
    begin
      if BFileTop + i < Length(BFiles) then
      begin
        BFocus := 1;
        BFileSel := BFileTop + i;
        if dbl then BrowserFileEnter;
      end;
      Exit;
    end;
    if (MouseCol >= 53) and (MouseCol <= 69) then
    begin
      if BDirTop + i < Length(BDirs) then
      begin
        BFocus := 2;
        BDirSel := BDirTop + i;
        if dbl then BrowserDirEnter;
      end;
    end;
    Exit;
  end;
  { The File Name field only appends, so a click can focus it but cannot place a caret. }
  if (MouseRow = 6) and (MouseCol >= 22) and (MouseCol <= 68) then BFocus := 0;
end;

{ Help and About close on ANY key (HandleDialogKey), so ANY click closes them too;
  mirroring "any" also leaves no box geometry here to drift out of step with Draw. }
procedure HandleMouseDialog;
begin
  if MouseEvt <> ME_PRESS then Exit;
  InHelp := False;
  InAbout := False;
end;

procedure RenderAll(DoFlush: Boolean = True);
var
  c, r, b, m: Integer;
  colInRow: Integer;
  line: string;
  Overlay, ForceChrome: Boolean;
  sig: LongInt;
  caretRow: LongInt;
begin
  { overlays and menu popdowns paint over text rows: when they open or
    close, every visible row must be rebuilt afterwards }
  Overlay := InBrowser or InHelp or InAbout or InWelcome;
  { A popdown that MOVES (MenuSel) or gains a flyout (SubOpen) vacates text rows without
    InMenu changing, so walking the bar ghosted every menu passed: dirty on the footprint. }
  if (Overlay <> PrevOverlay) or (InMenu <> PrevInMenu) or
     (InMenu and ((MenuSel <> PrevMenuSel) or (SubOpen <> PrevSubOpen))) then MarkAllDirty;
  { A document that shrank (deleted last line, New, loading a shorter file) can
    leave the old last rows showing with no line dirty at all - T34 backstop.
    When wrapped, a line's wrap count changing moves the tail too. }
  if (Length(Lines) <> LastVSCount) or (VScroll <> LastVSRow) or
     (RowTotal <> LastRowTotal) then TailDirty := True;
  { Chrome (menu/title/frame/scrollbars/status) is static unless an input
    changes, and typing changes none; overlays force a redraw as insurance. }
  ForceChrome := Overlay or InMenu or (Overlay <> PrevOverlay) or
                 (InMenu <> PrevInMenu) or not ChromeStaticOk;
  PrevOverlay := Overlay;
  PrevInMenu  := InMenu;
  PrevMenuSel := MenuSel;
  PrevSubOpen := SubOpen;

  sig := LongInt(Ord(InMenu)) + LongInt(Ord(InMenuBar)) * 2 + LongInt(MenuSel) * 4;
  if ForceChrome or (sig <> LastMenuSig) then
  begin DrawMenuBar; LastMenuSig := sig; end;

  if ForceChrome or (CurFile <> LastTitleFile) then
  begin DrawTitleBar; LastTitleFile := CurFile; end;

  DrawTextArea;

  if ForceChrome then
  begin DrawFrame; ChromeStaticOk := True; end;   { no bottom border: EDIT has none }

  if ForceChrome or (VScroll <> LastVSRow) or (Length(Lines) <> LastVSCount) or
     (RowTotal <> LastRowTotal) then
  begin
    DrawVScrollBar;
    LastVSRow := VScroll;
    LastVSCount := Length(Lines);
    LastRowTotal := RowTotal;
  end;

  m := MaxLineLen;
  if ForceChrome or (HScroll <> LastHSRow) or (m <> LastHSMax) then
  begin DrawHScrollBar; LastHSRow := HScroll; LastHSMax := m; end;

  if ForceChrome or PerfOn or (CurLine <> LastStLine) or (CurCol <> LastStCol) or
     (MenuItem <> LastStItem) or (InMenuBar <> LastStBar) or
     (InMenu <> LastStMenu) or (StatusMsg <> LastStMsg) or
     (SelHasSpan <> LastStSel) or
     (Overwrite <> LastStOvr) then
  begin
    DrawStatusBar;
    LastStLine := CurLine; LastStCol := CurCol; LastStItem := MenuItem;
    LastStBar := InMenuBar; LastStMenu := InMenu; LastStMsg := StatusMsg;
    LastStSel := SelHasSpan; LastStOvr := Overwrite;
  end;

  if InMenu then
    DrawPopdown;
  if InBrowser then
    DrawBrowser;
  if InHelp then
    DrawHelp;
  if InAbout then
    DrawAbout;
  if InWelcome then
    DrawWelcome;
  { DoFlush=False defers this to the caller: the Display dialog repaints its box
    after RenderAll and flushes once, so the box is in the same full-screen write
    instead of blinking out for the gap between two flushes (user 2026-12-08). } 
  if DoFlush then FlushVideo;
  { position hardware cursor - only when the position actually changed
    (saves an INT 10h per keystroke on the 8088) }
  if InBrowser then
  begin
    if BFocus = 0 then
    begin
      c := 23 + BNameCaret;
      if c > 68 then c := 68;
      r := 6;
    end
    else
    begin c := 1; r := STATUS_ROW; end;
  end
  else if InHelp or InAbout then
  begin c := 1; r := STATUS_ROW; end
  { Menu browsing parks the caret in the top-right corner: a dropdown must
    never have the hardware cursor blinking underneath it (user, 2026-12-10). }
  else if InMenuBar or InMenu then
  begin c := COLS; r := MENU_ROW; end
  else
  begin
    if WrapOn then
    begin
      { The caret sits on the display row that holds its byte: CaretPos gives
        both the row and the column inside it. Clamped in LongInt first: the
        off-screen offset can exceed the 16-bit range on a wrapped document. }
      CaretPos(caretRow, colInRow);
      caretRow := caretRow - VScroll;
      if caretRow < 0 then caretRow := 0;
      if caretRow > EDIT_BOTTOM - EDIT_TOP then caretRow := EDIT_BOTTOM - EDIT_TOP;
      r := EDIT_TOP + Integer(caretRow);
      c := EDIT_LEFT + colInRow;
    end
    else
    begin
      { the caret sits at a screen COLUMN: one cell per character, a TAB to its
        stop, counted from the first visible character }
      line := Lines[CurLine];
      b := HScroll + 1;
      while (b > 1) and (b <= Length(line)) and IsCont(Ord(line[b])) do Dec(b);
      c := EDIT_LEFT + (VCols(line, CurCol) - VCols(line, b - 1));
      r := EDIT_TOP + (CurLine - VScroll);
    end;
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
end;

{ /P only: times render paths with the BIOS tick word (0040:6C), the only clock
  here that provably advances; results are tenths of a ms per iteration. }
procedure RunBench;
var i: Integer; j: LongInt; t0, dt: LongInt;
begin
  { PerfOn forces a status redraw and builds ~60 strings per frame, so the
    benches run with it off and turn it back on only to display results. }
  PerfOn := False;
  { CPU baseline: 50,000 adds of a 21-instruction/60-byte fetch-bound loop =
    ~12M clocks, ~2,514 ms at 4.77 MHz (measured 3,790 ms with DMA steal). }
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

  PerfOn := True;
  { leave the screen in a known-good state }
  FullRedraw := True;
  MarkAllDirty;
  RenderAll;
end;

function MenuHotKey(sel, idx: Integer): Char;
begin
  Result := MenuHot[MenuDefs[sel].Start + MenuRowToIdx(sel, idx)];
end;

procedure HandleEsc; forward;
function GuardUnsaved: Boolean; forward;
{ Options > Display: a window of its own, defined with the other dialogs but run
  from ExecuteMenuItem, which sits above it. }
procedure ShowDisplayDialog; forward;

  { Alt+letter arrives as char + Alt bit (AT-class) or null + scan code (PC/XT,
    DOSBox); bare Alt is (0,$0F) on AT only, so F10 is the XT fallback. }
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

{ EDIT-style Alt+letter from the editor: Alt+F/E/O/H open a menu;
  Alt+<File hotkey> executes that item directly. A MENU letter wins over an item
  hotkey, which is also how FreeDOS Edit resolves it -- so Alt+O opens Options and
  not File|Open, and Alt+E opens Edit, never File|Export HTML (which keeps no Alt
  shortcut by decision; reach it as Alt+F then E). }
procedure DoAltLetter(c: Char);
var
  i: Integer;
begin
  case UpCase(c) of
    'F': begin InMenu := True; MenuSel := MENU_FILE; MenuItem := 0; SubOpen := False; end;
    'E': begin InMenu := True; MenuSel := MENU_EDIT; MenuItem := 0; SubOpen := False; end;
    'P': begin InMenu := True; MenuSel := MENU_PARAGRAPH; MenuItem := 0; SubOpen := False; end;
    'M': begin InMenu := True; MenuSel := MENU_FORMAT; MenuItem := 0; SubOpen := False; end;
    'T': begin InMenu := True; MenuSel := MENU_TOOLS; MenuItem := 0; SubOpen := False; end;
    'O': begin InMenu := True; MenuSel := MENU_OPTIONS; MenuItem := 0; SubOpen := False; end;
    'H': begin InMenu := True; MenuSel := MENU_HELP; MenuItem := 0; SubOpen := False; end;
  else
    for i := 0 to MenuDefs[MENU_FILE].Count - 1 do
      if UpCase(c) = MenuHot[MenuDefs[MENU_FILE].Start + i] then
      begin
        MenuSel  := MENU_FILE;
        MenuItem := i;
        ExecuteMenuItem;
        Break;
      end;
  end;
end;

{ A menu letter typed while the bar is ARMED (bare Alt, no dropdown): open that
  menu. Deliberately narrower than DoAltLetter -- its else-branch runs File-menu
  hotkeys, which is wrong here (the user armed the bar; they did not Alt+<hotkey>).
  A non-menu letter is inert, matching the bar's "Esc or a menu letter" contract. }
procedure OpenMenuByLetter(c: Char);
begin
  case UpCase(c) of
    'F': begin InMenu := True; MenuSel := MENU_FILE; MenuItem := 0; SubOpen := False; end;
    'E': begin InMenu := True; MenuSel := MENU_EDIT; MenuItem := 0; SubOpen := False; end;
    'P': begin InMenu := True; MenuSel := MENU_PARAGRAPH; MenuItem := 0; SubOpen := False; end;
    'M': begin InMenu := True; MenuSel := MENU_FORMAT; MenuItem := 0; SubOpen := False; end;
    'T': begin InMenu := True; MenuSel := MENU_TOOLS; MenuItem := 0; SubOpen := False; end;
    'O': begin InMenu := True; MenuSel := MENU_OPTIONS; MenuItem := 0; SubOpen := False; end;
    'H': begin InMenu := True; MenuSel := MENU_HELP; MenuItem := 0; SubOpen := False; end;
  end;
end;

{ Alt+letter while the menu bar is active: F/E/O/H switch menus, other
  letters execute the matching hotkey in the current menu. }
procedure DoMenuAltLetter(c: Char);
var
  i, n: Integer;
begin
  n := MenuCount(MenuSel);
  if UpCase(c) = 'F' then
  begin MenuSel := MENU_FILE; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'E' then
  begin MenuSel := MENU_EDIT; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'P' then
  begin MenuSel := MENU_PARAGRAPH; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'M' then
  begin MenuSel := MENU_FORMAT; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'T' then
  begin MenuSel := MENU_TOOLS; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'O' then
  begin MenuSel := MENU_OPTIONS; MenuItem := 0; SubOpen := False; end
  else if UpCase(c) = 'H' then
  begin MenuSel := MENU_HELP; MenuItem := 0; SubOpen := False; end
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
  StatusMsg := '';
  { A disabled item runs nothing and the menu stays open; DrawStatusBar already says
    'Not available yet' on its row, which is why a message set here would be invisible. }
  if not MenuIsEnabled(MenuSel, MenuItem) then Exit;
  { A flyout item is a setting, not a command: Enter opens the flyout and the menu
    STAYS open, so this must not tear the menu down before handing over. }
  if MenuHasFlyout(MenuSel, MenuItem) then
  begin
    OpenFlyout;
    Exit;
  end;
  InMenu := False;
  InMenuBar := False;
  SubOpen := False;
  { The popdown is still painted in the shadow buffer: repaint before running a command,
    or a dialog it opens appears on top of a menu that has already been closed. }
  RenderAll;
  if MenuSel = MENU_FILE then
  begin
    case MenuItem of
      0: if GuardUnsaved then NewDoc;
      1: if GuardUnsaved then BeginBrowser(1);
      2: DoSave;
      { Seed with CurFile so the browser opens on the DOCUMENT's drive and directory,
        exactly as export does; with no seed it opened on the DOS current disk. }
      3: BeginBrowser(2, CurFile);
      { 4 and 6 are the rules around Export (user wanted one above and below);
        MenuItem can never rest on one, but the case labels are explicit so a
        future edit cannot silently renumber Export onto a divider slot. }
      5: DoExport;
      7: HandleEsc;
    end;
  end
  else if MenuSel = MENU_EDIT then
  begin
    { Index 2 is the rule between the undo group and the clipboard group, 6 the
      rule between the clipboard group and find/replace, 9 the rule above the
      Line Endings branch (10 is the flyout, handled above before this case). }
    case MenuItem of
      0: DoUndo;
      1: DoRedo;
      3: DoCut;
      4: DoCopy;
      5: DoPaste;
      7: DoFind;
      8: DoReplace;
    end;
  end
  else if MenuSel = MENU_FORMAT then
  begin
    { 5 and 8 are the rules; each op is one undo-tape patch. Underline (2) takes
      the <u>...</u> raw-HTML form -- see DoUnderline. }
    case MenuItem of
      0: DoStrong;
      1: DoEmphasis;
      2: DoUnderline;
      3: DoStrike;
      4: DoCode;
      6: DoHyperlink;
      7: DoInsertImage;
      9: DoClearFormat;
    end;
  end
  else if MenuSel = MENU_PARAGRAPH then
  begin
    { 9, 11 and 16 are the rules; 15 (List Indent) is the flyout, handled
      above before this case ran. Each op is one undo-tape patch over the
      lines the selection spans. }
    case MenuItem of
      0: DoHeading(1);
      1: DoHeading(2);
      2: DoHeading(3);
      3: DoHeading(4);
      4: DoHeading(5);
      5: DoHeading(6);
      6: DoIncrHeading;
      7: DoDecrHeading;
      8: DoPlainParagraph;
      10: DoQuote;
      12: DoOrderedList;
      13: DoUnorderedList;
      14: DoTaskList;
      17: DoHorizLine;
    end;
  end
  else if MenuSel = MENU_OPTIONS then
  begin
    { Display is table 0 and opens its own window -- UNREACHABLE on mono, where
      the row is hidden; Tabs is table 1, the flyout, handled above before this
      case ran; Wrap is table 2; divider 4; Save Settings 5. Keyed on TABLE
      indices: on mono the rows are shifted by MenuRowToIdx. }
    case MenuRowToIdx(MENU_OPTIONS, MenuItem) of
      0: ShowDisplayDialog;
      2: ToggleWrap;
      3: ToggleHighlight;
      5: SaveSettings;
    end;
  end
  else if MenuSel = MENU_HELP then
  begin
    case MenuItem of
      0: InHelp  := True;
      1: InAbout := True;
    end;
  end;
end;

{ Options > Display: the theme picker, in a window of its own.

  Not a flyout. Tabs is a number and a flyout of five numbers is enough; a theme
  recolours the entire screen, so it needs a window that can show that and a
  Cancel that means something. Moving the list cursor APPLIES the theme live --
  the editor behind the window is the preview, and it is the only honest preview
  of a theme there is, because it is the real chrome over the real text.

  So the contract is the browser's, not the flyout's: focus walks list / OK /
  Cancel on Tab, Up/Down move the theme cursor while the list holds focus, and
  Esc or Cancel puts back the theme the window was opened with.

  Each repaint is a genuine full 4000-cell push: changing a theme changes every
  attribute byte on screen, so there is nothing for the row diff to skip. That is
  one keypress, not a per-frame cost, and it is what the work costs. }
{ F7: step the row selector (0=25, 1=43, 2=50), wrapping, skipping values the
  adapter can't do. Always terminates: 25 fits every adapter. }
function RowStep(cur, dir: Integer): Integer;
begin
  repeat
    Inc(cur, dir);
    if cur < 0 then cur := 2
    else if cur > 2 then cur := 0;
  until ROWVALS[cur] <= MaxScreenRows;
  Result := cur;
end;

procedure ShowDisplayDialog;
const
  DF_LIST = 0; DF_ROWS = 1; DF_OK = 2; DF_CANCEL = 3;
  BL = 21; BR = 60;
  { Everything the box needs that is NOT a theme row: top border, title, the divider
    under the title, the list's two borders, the Rows line, the gap above the buttons,
    the button row, the gap below it and the bottom border. 'Theme:' shares the list's
    top-border row, so it costs no row of its own. }
  OUTSIDE_LIST = 10;

var
  n, sel, focus, i, idx, listBot, orig: Integer;
  rowSel, rowPrev: Integer;   { F7: row-choice index and the last one applied }
  origRows: Byte;             { F7: the row count the window was opened with }
  BT, BB, boxH: Integer;      { computed: the box GROWS with the theme list }
  res: Char;
  lab: string;
begin
  n := ThemeCount;
  { The box is sized from the list and then centred, because eight colour themes
    do not fit a fixed box: a fixed BT/BB let the list run straight out through the
    buttons. Centring keeps the editor behind it visible for as long as it can be,
    since that editor IS the preview. Two themes still land on BT 7 / BB 18. }
  boxH := n + OUTSIDE_LIST;
  BT := (ScreenRows - boxH) div 2 + 1;
  BB := BT + boxH - 1;
  sel := ThemeIndex;
  { Saved BEFORE the first preview: ApplyTheme overwrites ThemeIndex on every
    cursor move, so ThemeIndex is the theme being PREVIEWED by the time the user
    leaves, and reading it to restore would keep the very thing Cancel must undo. }
  orig := ThemeIndex;
  { F7: same save for the row count -- it is applied live, so ScreenRows is the
    PREVIEWED value by the time the user leaves. }
  if ScreenRows = 50 then rowSel := 2
  else if ScreenRows = 43 then rowSel := 1
  else rowSel := 0;
  rowPrev := rowSel;
  origRows := ScreenRows;
  focus := DF_LIST;
  listBot := BT + 3 + n + 1;   { +1 for the divider under the title }
  res := #0;
  MousePressTick := -1000;   { the click that opened this box is not half a double-click }
  repeat
    ApplyTheme(sel);          { live preview }
    RenderAll(False);         { paint the previewed theme; the box paints below and
                                 the single FlushVideo after it carries both }
    FillRect(BL, BT, BR, BB, 32, aDialog);
    DrawBox(BL, BT, BR, BB, aDialog);
    lab := 'Display';
    PutStr((BL + BR - Length(lab)) div 2, BT + 1, lab, aDialog);
    { Divider under the title, above the Theme list (user 2026-12-08). }
    FillRect(BL + 1, BT + 2, BR - 1, BT + 2, G_H, aDialog);
    PutStr(BL + 2, BT + 3, 'Theme:', aDialog);
    { Always the plain attr: a border cell carries the BACKGROUND as well as the glyph,
      so an inverse frame paints a black band with a pale line in it instead of a line.
      The list needs no frame cue of its own -- the previewed theme is inverse AND the
      screen behind the window changes as the cursor moves, which is stronger feedback
      than a border. A focused button marks itself by its caption. }
    DrawBox(BL + 8, BT + 3, BR - 2, listBot, aDialog);
    for i := 0 to n - 1 do
    begin
      { The list is dense but the table is not (a theme hidden on this display
        leaves a gap), so row i names ThemeIndexAt(i), never TThemes[i]. }
      idx := ThemeIndexAt(i);
      { The row under the cursor is inverse whatever has focus: it is the theme
        currently on the screen, which is the fact the user is reading. }
      if idx = sel then
      begin
        FillRect(BL + 9, BT + 4 + i, BR - 3, BT + 4 + i, 32, iDialog);
        PutStr(BL + 10, BT + 4 + i, TThemes[idx].Name, iDialog);
      end
      else
        PutStr(BL + 10, BT + 4 + i, TThemes[idx].Name, aDialog);
    end;
    { F7: the row count. The committed value carries a G_CHECK; the inverse is the
      "cursor is here" cue and shows ONLY while the Rows line holds focus (user
      2026-12-08: no gray-on-black by default). Values above the ceiling are dim. }
    PutStr(BL + 2, listBot + 1, 'Rows:', aDialog);
    for i := 0 to 2 do
    begin
      if ROWVALS[i] > MaxScreenRows then
      begin
        PutStr(BL + 10 + i*7, listBot + 1, Int16ToStr(ROWVALS[i]), aDim);
        if ROWVALS[i] = ScreenRows then
          PutCell(BL + 9 + i*7, listBot + 1, G_CHECK, aDim);
      end
      else if (focus = DF_ROWS) and (i = rowSel) then
      begin
        FillRect(BL + 9 + i*7, listBot + 1, BL + 11 + i*7, listBot + 1, 32, iDialog);
        PutStr(BL + 10 + i*7, listBot + 1, Int16ToStr(ROWVALS[i]), iDialog);
        if ROWVALS[i] = ScreenRows then
          PutCell(BL + 9 + i*7, listBot + 1, G_CHECK, iDialog);
      end
      else
      begin
        PutStr(BL + 10 + i*7, listBot + 1, Int16ToStr(ROWVALS[i]), aDialog);
        if ROWVALS[i] = ScreenRows then
          PutCell(BL + 9 + i*7, listBot + 1, G_CHECK, aDialog);
      end;
    end;
    { No help line: Up/Down to preview, Tab to move and Esc to cancel are standard
      DOS dialog behaviour and restating them cost a row (user). BB is one row
      shorter to match. }
    DrawButton(BL + 6,  BB - 2, 'OK',     focus = DF_OK);
    DrawButton(BL + 23, BB - 2, 'Cancel', focus = DF_CANCEL);
    FlushVideo;
    SetCursor(1, STATUS_ROW);

    NextKey;
    { A mouse record IS an extended key (KeyCh=#0), so it must be tested before the
      IsExtKey branch below. Hit boxes repeat the Draw arithmetic above rather than
      sharing it: a theme row is clickable across the FillRect the row paints, and a
      press on a button is exactly the answer Enter gives with that button focused. }
    if KeyScan = KEY_MOUSE then
    begin
      { Nothing in this box scrolls -- the box GROWS with the theme list -- so the
        wheel is discarded here. Every loop that eats a KEY_MOUSE record must drain
        MouseWheelAcc or it bursts through the text when the loop exits. }
      if MouseEvt = ME_WHEEL then MouseWheelAcc := 0
      else if (MouseEvt = ME_PRESS) and (MouseCol >= BL) and (MouseCol <= BR) and
              (MouseRow >= BT) and (MouseRow <= BB) then
      begin
        if (MouseRow = BB - 2) and ButtonHit(BL + 6, 'OK') then
          res := 'O'
        else if (MouseRow = BB - 2) and ButtonHit(BL + 23, 'Cancel') then
          res := 'C'
        else if (MouseRow >= BT + 4) and (MouseRow <= BT + 3 + n) and
                (MouseCol >= BL + 9) and (MouseCol <= BR - 3) then
        begin
          { A second click on the same row is that row's OK, as a double on a file
            row is that file's Open in the browser. }
          if (MousePressTick >= 0) and (BiosTicks - MousePressTick <= DBL_TICKS) and
             (MousePressRow = MouseRow) and (Abs(MousePressCol - MouseCol) <= DBL_COLS) then
            res := 'O'
          else
          begin
            i := MouseRow - (BT + 4);   { dense list, sparse table: see ThemeIndexAt }
            sel := ThemeIndexAt(i);
            focus := DF_LIST;           { arrow keys keep working from the clicked row }
            MousePressTick := BiosTicks;
            MousePressCol := MouseCol;
            MousePressRow := MouseRow;
          end;
        end
        { F7: the Rows line. Each value is a 2-cell hit box at BL+10+i*7; a dim
          value (above MaxScreenRows) is ignored, not selected. }
        else if (MouseRow = listBot + 1) then
        begin
          { A dim value must not even select: SetScreenRows clamps, so a stray
            rowSel would switch the screen to the ceiling instead of nothing. }
          if (MouseCol >= BL + 10) and (MouseCol <= BL + 11) and (ROWVALS[0] <= MaxScreenRows) then
            begin rowSel := 0; focus := DF_ROWS; end
          else if (MouseCol >= BL + 17) and (MouseCol <= BL + 18) and (ROWVALS[1] <= MaxScreenRows) then
            begin rowSel := 1; focus := DF_ROWS; end
          else if (MouseCol >= BL + 24) and (MouseCol <= BL + 25) and (ROWVALS[2] <= MaxScreenRows) then
            begin rowSel := 2; focus := DF_ROWS; end;
        end;
      end;
    end
    else if IsExtKey then
    begin
      case KeyScan of
        { Up/Down preview themes while the list holds focus; Left/Right step the row
          count while the Rows line holds focus (user 2026-12-08). Tab moves focus. }
        $48: if (focus = DF_LIST) then sel := ThemeStep(sel, -1);
        $50: if (focus = DF_LIST) then sel := ThemeStep(sel,  1);
        $4B: if (focus = DF_ROWS) then rowSel := RowStep(rowSel, -1);
        $4D: if (focus = DF_ROWS) then rowSel := RowStep(rowSel,  1);
        $0F:                                    { Shift+Tab: extended, scan $0F }
             begin if focus > DF_LIST then Dec(focus) else focus := DF_CANCEL; end;
      end;
    end
    else
      case KeyCh of
        #27: res := 'C';
        #9:  if (KeyFlags and $03) <> 0 then
               begin if focus > DF_LIST then Dec(focus) else focus := DF_CANCEL; end
             else
               begin if focus < DF_CANCEL then Inc(focus) else focus := DF_LIST; end;
        #13: if focus = DF_CANCEL then res := 'C' else res := 'O';
      end;
    { F7: apply a row change LIVE -- the screen behind the box IS the preview,
      the same contract as the theme cursor. SetScreenRows re-sets the mode
      (video wiped, FullRedraw set), so the next loop iteration repaints all. }
    if rowSel <> rowPrev then
    begin
      rowPrev := rowSel;
      SetScreenRows(ROWVALS[rowSel]);
      { The BDA verify may have refused the ask and fallen back to 25: re-sync
        the cursor to what the screen actually has. }
      if ScreenRows = 50 then rowSel := 2
      else if ScreenRows = 43 then rowSel := 1
      else rowSel := 0;
      rowPrev := rowSel;
      { Re-centre the box for the new row count: it was sized for the OLD ScreenRows,
        so a 43/50 -> 25 switch would otherwise leave it stuck in the bottom-middle
        (user 2026-12-08). }
      boxH := n + OUTSIDE_LIST;
      BT := (ScreenRows - boxH) div 2 + 1;
      BB := BT + boxH - 1;
      listBot := BT + 3 + n + 1;
    end;
  until res <> #0;

  { Cancel restores the theme the window was OPENED with (orig, not ThemeIndex).
    Either way the window's own pixels must go, and the dirty flags were already
    consumed by the preview RenderAll inside the loop, so they have to be set
    again: ApplyTheme does that for the Cancel path, and MarkAllDirty covers the
    OK path, where the theme is already the one on screen and only the window
    needs erasing. }
  if res = 'C' then
  begin
    ApplyTheme(orig);
    { F7: Cancel undoes the row preview too, not just the theme. }
    if origRows <> ScreenRows then SetScreenRows(origRows);
  end
  else
    MarkAllDirty;
  StatusMsg := 'Display: ' + ThemeName(ThemeIndex) + ', ' +
               Int16ToStr(ScreenRows) + ' rows';
  { The dialog parked the hardware cursor (and a row change resets the mode):
    invalidate the placement cache so the next render puts the caret back in the
    body on its own instead of waiting for the next keystroke (user 2026-12-10). }
  LastCurC := -1;
  RenderAll;
end;

{ Focusable buttons: Tab/Shift+Tab/arrows walk, Enter takes, Esc cancels, Y/N/C work.
  Esc is AL=$1B and never extended. }
{ defSel picks the focused button: 0 Yes / 1 No / 2 Cancel. Destructive prompts pass 1 so
  the answer that loses data is never the one Enter takes. } 
function AskYesNoCancel(const q: string; defSel: Byte = 0): Char;
const BTN: array[0..2] of Char = ('Y', 'N', 'C');
var sel: Byte;
  res: Char;
begin
  sel := defSel;
  MousePressTick := -1000;   { a click from before the box opened is not half a pair }
  repeat
    FillRect(25, 10, 55, 14, 32, aDialog);
    DrawBox(25, 10, 55, 14, aDialog);
    PutStr(28, 11, q, aDialog);
    DrawButton(27, 13, 'Yes',    sel = 0);
    DrawButton(36, 13, 'No',     sel = 1);
    DrawButton(44, 13, 'Cancel', sel = 2);
    FlushVideo;
    NextKey;
    res := #0;
    { A mouse record IS an extended key (KeyCh=#0), so it must be tested first or the
      IsExtKey branch below would swallow it. A press on a button answers; a press
      anywhere else is ignored -- the box is modal, so it is not a dismissal. }
    if KeyScan = KEY_MOUSE then
    begin
      { This box has nothing to scroll, so the wheel is discarded. Every loop that eats
        a KEY_MOUSE record must drain MouseWheelAcc: it re-raises ME_WHEEL while the
        count is non-zero, so a leftover escapes the moment this box closes and scrolls
        the text behind it. }
      if MouseEvt = ME_WHEEL then MouseWheelAcc := 0
      else if (MouseEvt = ME_PRESS) and (MouseRow = 13) then
      begin
        if ButtonHit(27, 'Yes') then res := 'Y'
        else if ButtonHit(36, 'No') then res := 'N'
        else if ButtonHit(44, 'Cancel') then res := 'C';
      end;
    end
    else if IsExtKey then
    begin
      if KeyScan = $4B then
      begin if sel > 0 then Dec(sel) else sel := 2; end
      else if KeyScan = $4D then
      begin if sel < 2 then Inc(sel) else sel := 0; end
      else if KeyScan = $0F then          { Shift+Tab: extended, scan $0F (T31) }
      begin if sel > 0 then Dec(sel) else sel := 2; end;
    end
    else if KeyCh = #27 then res := 'C'
    else if KeyCh = #9 then
    begin
      if (KeyFlags and $03) <> 0 then
      begin if sel > 0 then Dec(sel) else sel := 2; end
      else
      begin if sel < 2 then Inc(sel) else sel := 0; end;
    end
    else if KeyCh = #13 then res := BTN[sel]
    else if (KeyCh >= #32) and (KeyCh <= #126) then
    begin
      if UpCase(KeyCh) = 'Y' then res := 'Y'
      else if UpCase(KeyCh) = 'N' then res := 'N'
      else if UpCase(KeyCh) = 'C' then res := 'C';
    end;
    Result := res;
  until res <> #0;
  { The dialog is painted outside the overlay model, so nothing else would rebuild the
    rows it covered: without this its box stays on screen after it closes. }
  MarkAllDirty;
end;

{ Find and replace: ONE dialog for both menu items (user 2026-12-08 -- Find and
  Find-and-replace must be the same UI, modern-editor style). Find: and Replace:
  fields as the browser's inverted bars, aligned and split by a blank row (user
  2026-12-08); the hardware cursor IS the in-field caret (Left/Right move it,
  caret-aware typing/Backspace, character-aware for multi-byte UTF-8, like the
  browser's name field).
  [ ] Match whole word / [ ] Case sensitive checkboxes. Buttons on two rows
  (user): Find/Prev/Next, then Replace/All/Close. Enter runs the focused stop;
  on a field it runs Find. A hit selects and scrolls it, and the box stays open,
  EDIT-style. The hint row carries the match count. Tab walks the ten stops in a ring. }
procedure FindReplaceDialog;
const
  BOX_L = 15; BOX_R = 65; BOX_T = 9; BOX_B = 17;
  LBL_C = 18;
  { Both fields start at the same column (user: align them): one space past the
    longer 'Replace:' label. A blank row separates the two fields (user). }
  BAR_L = 27; BAR_R = BAR_L + FIND_FIELD_MAX + 1;
  ROW_FIND = 10; ROW_REPL = 12;
  CHK_C = 20;
  { Two button rows (user): Find/Prev/Next, then Replace/All/Close. }
  BTN_FIND_C = 17; BTN_PREV_C = 26; BTN_NEXT_C = 35;
  BTN_REPL_C = 17; BTN_ALL_C = 29; BTN_CLOSE_C = 37;
  ROW_BTN1 = 16; ROW_BTN2 = 17;
  FOC_FIND = 0; FOC_REPL = 1; FOC_CHK_WW = 2; FOC_CHK_CS = 3;
  FOC_BTN_FIND = 4; FOC_BTN_PREV = 5; FOC_BTN_NEXT = 6;
  FOC_BTN_REPL = 7; FOC_BTN_ALL = 8; FOC_BTN_CLOSE = 9;
var
  focus: Byte;
  done, found: Boolean;
  hint: string;
  s: string;
  hl, hc: Integer;
  FindCaret, ReplCaret: Integer;   { byte offset at a char boundary, 0..Length }

  { Move the field caret one CHARACTER (dir = right). The caret is a byte count at a
    character boundary, so a move snaps to the neighbouring character start -- a
    multi-byte UTF-8 sequence moves as one, never split. }
  procedure MoveFieldCaret(var txt: string; var caret: Integer; dir: Boolean);
  begin
    { begin/end on the dir branch: without it the else binds to the INNER if
      (dangling else), so a left move (dir=False) would do nothing. }
    if dir then
    begin
      if caret < Length(txt) then
        Inc(caret, Utf8CharLen(Ord(txt[caret + 1])));
    end
    else
    begin
      if caret > 0 then
      begin
        while (caret > 1) and IsCont(Ord(txt[caret])) do Dec(caret);
        Dec(caret);
      end;
    end;
  end;

  { Delete the character before the caret -- a whole UTF-8 sequence, not one byte. }
  procedure DeleteFieldCaretChar(var txt: string; var caret: Integer);
  var q: Integer;
  begin
    if caret = 0 then Exit;
    q := caret;
    while (q > 1) and IsCont(Ord(txt[q])) do Dec(q);
    Delete(txt, q, caret - q + 1);
    caret := q - 1;
  end;

  { The total with the current flags, on the hint row. O(document) per call --
    fine for a deliberate action, never per keystroke: typing clears the hint. }
  procedure CountMatches;
  var line, col, total: Integer;
  begin
    if FindText = '' then
    begin
      hint := '';
      Exit;
    end;
    total := 0;
    for line := 0 to High(Lines) do
    begin
      col := 1;
      while True do
      begin
        col := FindPos(FindText, Lines[line], col);
        if col = 0 then Break;
        { Count what Next steps: past an accepted hit, one byte past a rejected
          one, because FindNext retries a whole-word miss at c+1. }
        if (not FindWholeWord) or WholeWordAt(line, col, Length(FindText)) then
        begin
          Inc(total);
          Inc(col, Length(FindText));
        end
        else
          Inc(col);
      end;
    end;
    if total = 0 then
      hint := 'No matches'
    else
      hint := Int16ToStr(total) + ' matches found';
  end;

  procedure PrevStep;
  begin
    if FindText = '' then
    begin
      hint := 'Nothing to find';
      Exit;
    end;
    { From the SELECTION start when one is active: the caret sits at the end of
      the match Next just selected, and searching from there would re-land on
      it. }
    if SelOn then
      found := FindPrev(FindText, SelLine, SelCol, hl, hc)
    else
      found := FindPrev(FindText, CurLine, CurCol, hl, hc);
    if found then
    begin
      SelectSpan(hl, hc, hl, hc + Length(FindText));
      UpdateScroll;
      RenderAll;
      CountMatches;
    end
    else
      hint := 'No matches';
  end;

  { [x] + label: the check is G_CHECK, the app's established mark. The focused
    stop inverts the three-cell box only -- the box is the control, the label
    its caption (a 17-char inverse line would shout). }
  procedure DrawCheck(c, r: Integer; checked: Boolean; const cap: string;
    focused: Boolean);
  var a: Byte;
  begin
    if focused then a := iDialog else a := aDialog;
    PutCell(c, r, Ord('['), a);
    if checked then PutCell(c + 1, r, G_CHECK, a)
    else PutCell(c + 1, r, Ord(' '), a);
    PutCell(c + 2, r, Ord(']'), a);
    PutStr(c + 4, r, cap, a);
  end;

  procedure FindStep;
  begin
    if FindText = '' then
    begin
      hint := 'Nothing to find';
      Exit;
    end;
    if FindNext(FindText, CurLine, CurCol, hl, hc) then
    begin
      SelectSpan(hl, hc, hl, hc + Length(FindText));
      UpdateScroll;
      { the selection is painted by the text pass, which the dialog's own
        paint never runs: one full render, then the loop repaints the box }
      RenderAll;
      CountMatches;
    end
    else
      hint := 'No matches';
  end;

  procedure ReplaceNextStep;
  var loLine, loCol, hiLine, hiCol: Integer;
    seltext: string;
  begin
    if FindText = '' then
    begin
      hint := 'Nothing to find';
      Exit;
    end;
    { The highlighted match IS the replace target: after Find/Next/Prev the caret
      sits at the match's end, so a forward search from it would skip the
      highlight and replace the NEXT hit (off-by-one, user 2026-12-08). }
    if SelOn then
    begin
      SelNorm(loLine, loCol, hiLine, hiCol);
      if (loLine = hiLine) and (hiCol > loCol) then
      begin
        seltext := SpanText(Lines, loLine, loCol, hiLine, hiCol);
        if (Length(seltext) = Length(FindText)) and
           (FindPos(FindText, seltext, 1) = 1) and
           ((not FindWholeWord) or WholeWordAt(loLine, loCol + 1, Length(FindText))) then
        begin
          if EditSelection(ReplaceText) then
          begin
            UpdateScroll;
            RenderAll;
            CountMatches;
          end
          else
            hint := 'Replace failed';
          Exit;
        end;
      end;
    end;
    if not FindNext(FindText, CurLine, CurCol, hl, hc) then
    begin
      hint := 'No matches';
      Exit;
    end;
    { the match is selected; EditSelection replaces it as one tape patch,
      so one Ctrl+Z undoes it };
    SelectSpan(hl, hc, hl, hc + Length(FindText));
    if EditSelection(ReplaceText) then
    begin
      UpdateScroll;
      RenderAll;
      CountMatches;
    end
    else
      hint := 'Replace failed';
  end;

  procedure ReplaceAllStep;
  var line, col, count: Integer;
  begin
    count := 0;
    if FindText = '' then
    begin
      hint := 'Nothing to find';
      Exit;
    end;
    { one forward pass from the start, NO wrap: a wrap would re-find text an
      earlier replacement already wrote, and the loop would never end };
    line := 0;
    col := 0;
    while line <= High(Lines) do
    begin
      while True do
      begin
        hc := FindPos(FindText, Lines[line], col + 1) - 1;
        if hc < 0 then Break;
        if FindWholeWord and not WholeWordAt(line, hc + 1, Length(FindText)) then
        begin
          col := hc;   { skip this hit: resume just past its start }
          Continue;
        end;
        SelectSpan(line, hc, line, hc + Length(FindText));
        if not EditSelection(ReplaceText) then
        begin
          line := High(Lines) + 1;
          Break;
        end;
        Inc(count);
        col := CurCol;   { caret after the replacement; continue past it }
      end;
      Inc(line);
      col := 0;
    end;
    UpdateScroll;
    RenderAll;
    hint := Int16ToStr(count) + ' replaced';
  end;

  { Tab / Shift+Tab / Left / Right walk the nine stops in a ring. focus is a Byte
    (unsigned), so the wrap is done explicitly -- Dec(0) would underflow to 255, not
    -1, and a "focus < FOC_FIND" test would be always-false. } 
  procedure StepFocus(fwd: Boolean);
  begin
    if fwd then
      if focus = FOC_BTN_CLOSE then focus := FOC_FIND else Inc(focus)
    else
      if focus = FOC_FIND then focus := FOC_BTN_CLOSE else Dec(focus);
  end;

begin
  focus := FOC_FIND;
  done := False;
  hint := '';
  FindCaret := Length(FindText);   { caret opens at the end, like the browser's name field }
  ReplCaret := Length(ReplaceText);
  MousePressTick := -1000;   { a click from before the box opened is not half a pair }
  CountMatches;   { the remembered text + flags: the total shows at once }
  repeat
    FillRect(BOX_L, BOX_T, BOX_R, BOX_B, 32, aDialog);
    DrawBox(BOX_L, BOX_T, BOX_R, BOX_B, aDialog);
    PutStr(LBL_C, ROW_FIND, 'Find:', aDialog);
    FillRect(BAR_L, ROW_FIND, BAR_R, ROW_FIND, 32, iDialog);
    PutStr(BAR_L + 1, ROW_FIND, FindText, iDialog);
    PutStr(LBL_C, ROW_REPL, 'Replace:', aDialog);
    FillRect(BAR_L, ROW_REPL, BAR_R, ROW_REPL, 32, iDialog);
    PutStr(BAR_L + 1, ROW_REPL, ReplaceText, iDialog);
    DrawCheck(CHK_C, 13, FindWholeWord, 'Match whole word', focus = FOC_CHK_WW);
    DrawCheck(CHK_C, 14, FindCaseSensitive, 'Case sensitive', focus = FOC_CHK_CS);
    if hint <> '' then PutStr(LBL_C, 15, hint, aDialog);
    DrawButton(BTN_FIND_C, ROW_BTN1, 'Find', focus = FOC_BTN_FIND);
    DrawButton(BTN_PREV_C, ROW_BTN1, 'Prev', focus = FOC_BTN_PREV);
    DrawButton(BTN_NEXT_C, ROW_BTN1, 'Next', focus = FOC_BTN_NEXT);
    DrawButton(BTN_REPL_C, ROW_BTN2, 'Replace', focus = FOC_BTN_REPL);
    DrawButton(BTN_ALL_C, ROW_BTN2, 'All', focus = FOC_BTN_ALL);
    DrawButton(BTN_CLOSE_C, ROW_BTN2, 'Close', focus = FOC_BTN_CLOSE);
    FlushVideo;
    { The hardware cursor IS the in-field caret, at the caret offset (Left/Right
      move it). Off a field it goes to the status row, the dialog convention
      (RenderAll does the same). }
    if focus = FOC_FIND then
      SetCursor(BAR_L + 1 + FindCaret, ROW_FIND)
    else if focus = FOC_REPL then
      SetCursor(BAR_L + 1 + ReplCaret, ROW_REPL)
    else
      SetCursor(1, STATUS_ROW);
    NextKey;
    { A mouse record IS an extended key (KeyCh=#0), so it is tested first; the
      box is modal, so a press outside its boxes is ignored, and the wheel is
      drained like every other KEY_MOUSE consumer. }
    if KeyScan = KEY_MOUSE then
    begin
      if MouseEvt = ME_WHEEL then MouseWheelAcc := 0
      else if MouseEvt = ME_PRESS then
      begin
        if MouseRow = ROW_BTN1 then
        begin
          if ButtonHit(BTN_FIND_C, 'Find') then
          begin
            focus := FOC_BTN_FIND;
            FindStep;
          end
          else if ButtonHit(BTN_PREV_C, 'Prev') then
          begin
            focus := FOC_BTN_PREV;
            PrevStep;
          end
          else if ButtonHit(BTN_NEXT_C, 'Next') then
          begin
            focus := FOC_BTN_NEXT;
            FindStep;   { Next = forward from the current hit, same as Find }
          end;
        end
        else if MouseRow = ROW_BTN2 then
        begin
          if ButtonHit(BTN_REPL_C, 'Replace') then
          begin
            focus := FOC_BTN_REPL;
            ReplaceNextStep;
          end
          else if ButtonHit(BTN_ALL_C, 'All') then
          begin
            focus := FOC_BTN_ALL;
            ReplaceAllStep;
          end
          else if ButtonHit(BTN_CLOSE_C, 'Close') then done := True;
        end
        else if (MouseRow = ROW_FIND) and (MouseCol >= BAR_L) and
               (MouseCol <= BAR_R) then
          focus := FOC_FIND
        else if (MouseRow = ROW_REPL) and (MouseCol >= BAR_L) and
               (MouseCol <= BAR_R) then
          focus := FOC_REPL
        else if (MouseRow = 13) and (MouseCol >= CHK_C) and
               (MouseCol <= CHK_C + 21) then
        begin
          focus := FOC_CHK_WW;
          FindWholeWord := not FindWholeWord;
          CountMatches;
        end
        else if (MouseRow = 14) and (MouseCol >= CHK_C) and
               (MouseCol <= CHK_C + 19) then
        begin
          focus := FOC_CHK_CS;
          FindCaseSensitive := not FindCaseSensitive;
          CountMatches;
        end;
      end;
    end
    else if IsExtKey then
    begin
      { On a field, Left/Right move the caret (Tab/Shift+Tab move focus); off a
        field they walk the stops, as before. }
      if KeyScan = $4B then
        if focus = FOC_FIND then MoveFieldCaret(FindText, FindCaret, False)
        else if focus = FOC_REPL then MoveFieldCaret(ReplaceText, ReplCaret, False)
        else StepFocus(False)
      else if KeyScan = $4D then
        if focus = FOC_FIND then MoveFieldCaret(FindText, FindCaret, True)
        else if focus = FOC_REPL then MoveFieldCaret(ReplaceText, ReplCaret, True)
        else StepFocus(True)
      else if KeyScan = $0F then StepFocus(False);   { Shift+Tab: extended, scan $0F }
    end
    else
    case KeyCh of
      #$1B: done := True;
      #8:  if focus = FOC_FIND then
             begin
               DeleteFieldCaretChar(FindText, FindCaret);
               hint := '';   { the count is stale until the next action }
             end
           else if focus = FOC_REPL then
             DeleteFieldCaretChar(ReplaceText, ReplCaret);
      #9:  if (KeyFlags and $03) <> 0 then StepFocus(False) else StepFocus(True);
      { Space has its own case (the char-input else never sees #$20), so a
        focused field must take it here or it could never hold a space. }
      #$20: if focus = FOC_FIND then
             if (not AltHeld) and (Length(FindText) < FIND_FIELD_MAX) then
             begin
               Insert(' ', FindText, FindCaret + 1);
               Inc(FindCaret);
               hint := '';   { the count is stale until the next action }
             end
           else if focus = FOC_REPL then
             if (not AltHeld) and (Length(ReplaceText) < FIND_FIELD_MAX) then
             begin
               Insert(' ', ReplaceText, ReplCaret + 1);
               Inc(ReplCaret);
             end
           else if focus = FOC_CHK_WW then
             begin FindWholeWord := not FindWholeWord; CountMatches; end
           else if focus = FOC_CHK_CS then
             begin FindCaseSensitive := not FindCaseSensitive; CountMatches; end;
      #13: if focus = FOC_BTN_CLOSE then done := True
           else if focus = FOC_BTN_ALL then ReplaceAllStep
           else if focus = FOC_BTN_REPL then ReplaceNextStep
           else if focus = FOC_BTN_PREV then PrevStep
           else if focus = FOC_BTN_FIND then FindStep
           else if focus = FOC_BTN_NEXT then FindStep
           else if focus = FOC_CHK_WW then
             begin FindWholeWord := not FindWholeWord; CountMatches; end
           else if focus = FOC_CHK_CS then
             begin FindCaseSensitive := not FindCaseSensitive; CountMatches; end
           else FindStep;   { on a field: find the next hit }
    else
      if (focus = FOC_FIND) and not AltHeld and (KeyCh >= #32) and (KeyCh <= #126) then
      begin
        if KeyCh < #128 then s := KeyCh
        else s := OemToUtf8(Ord(KeyCh));
        if Length(FindText) < FIND_FIELD_MAX then
        begin
          Insert(s, FindText, FindCaret + 1);
          Inc(FindCaret, Length(s));
          hint := '';   { the count is stale until the next action }
        end;
      end
      else if (focus = FOC_REPL) and not AltHeld and (KeyCh >= #32) and (KeyCh <= #126) then
      begin
        if KeyCh < #128 then s := KeyCh
        else s := OemToUtf8(Ord(KeyCh));
        if Length(ReplaceText) < FIND_FIELD_MAX then
        begin
          Insert(s, ReplaceText, ReplCaret + 1);
          Inc(ReplCaret, Length(s));
        end;
      end;
    end;
  until done;
  { The dialog is painted outside the overlay model, so nothing else would
    rebuild the rows it covered: without this its box stays on screen. }
  MarkAllDirty;
  { Same as the Display dialog: the loop parked the hardware cursor outside the
    placement cache, so reposition on the next render, not on the next keystroke. }
  LastCurC := -1;
end;

{ True when `path` names an existing FILE (a directory is not an overwrite target).
  $10 = directory attribute; FindFirstCls takes the raw DOS attribute mask. }
function PathIsExistingFile(const path: string): Boolean;
var sr: SearchRec;
begin
  Result := False;
  if path = '' then Exit;
  if FindFirstCls(sr, $37, path) then
    Result := (sr.Attr and $10) = 0;
end;

{ Overwrite guard: saving to a name that already belongs to ANOTHER file is data loss, so
  ask, defaulting to No. Saving over the document's own name is the ordinary save path and
  must not nag, so it is exempt -- a case-insensitive compare, as DOS resolves names.
  `OwnNameOk` switches that exemption off for export: export writes HTML, so landing on the
  document's own name destroys the source instead of updating it -- never the ordinary path. }
function ConfirmOverwrite(const path: string; OwnNameOk: Boolean = True): Boolean;
var nm: string;
begin
  if OwnNameOk and (CurFile <> '') and (UpCase(path) = UpCase(CurFile)) then Exit(True);
  if not PathIsExistingFile(path) then Exit(True);
  { The box is 29 cols wide with the text at col 28, so the name must fit 16 chars; the
    browser's name field allows 46, and DOSBox long names reach here verbatim. }
  nm := ExtractFileName(path);
  if Length(nm) > 16 then SetLength(nm, 16);
  Result := AskYesNoCancel('Overwrite ' + nm + '?', 1) = 'Y';
end;

{ T36: New and Open destroy the document, so they need the Exit guard; Cancel or a failed
  save aborts. Untitled + Yes opens Save As (the browser is main-loop driven), never discards. }
function GuardUnsaved: Boolean;
var answer: Char;
begin
  Result := True;
  if not Modified then Exit;
  answer := AskYesNoCancel('Save changes?');
  if answer = 'C' then
  begin
    Result := False;
    Exit;
  end;
  if answer = 'N' then Exit;
  if CurFile = '' then
  begin
    BeginBrowser(2);
    Result := False;
  end
  else if not SaveFile(CurFile) then
  begin
    StatusMsg := FileFailMsg('Save failed - not discarded');
    Result := False;
  end;
end;

procedure ExitApp;
begin
  RemoveBreakGuard;
  RemoveCritErrGuard;
  MouseHideNow;   { no pointer blob left on the screen we are about to tear down }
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
  RestorePromptCursor;
  DoneMouse;   { no pointer at the prompt (user 2026-12-06) }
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
  answer := AskYesNoCancel('Save changes?');
  if answer = 'Y' then
  begin
    if CurFile = '' then
    begin
      { T43: the browser is main-loop driven, so it cannot finish the exit itself --
        it is told to, and the loop quits when the save lands. }
      BeginBrowser(2);
      PendingExit := True;
    end
    else
    begin
      { A failed save must not quit: "save then exit" that exits anyway is
        silent data loss on the path that exists to prevent it. }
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
  s: string;
begin
  if IsExtKey then
  begin
    FlushOvRun;   { motion keys move the caret: the run ends }
    case KeyScan of
      { Shift+motion extends the selection, plain motion drops it. Encodings measured
        with keydump on DOS 3.30: AL=$00, scans 48/50/4B/4D/47/4F, 0040:17=$02. }
      $48: MoveSel(ShiftHeld, MV_UP);
      $50: MoveSel(ShiftHeld, MV_DOWN);
      $4B: MoveSel(ShiftHeld, MV_LEFT);
      $4D: MoveSel(ShiftHeld, MV_RIGHT);
      $47: MoveSel(ShiftHeld, MV_HOME);
      $4F: MoveSel(ShiftHeld, MV_END);
      $49: MoveSel(ShiftHeld, MV_PGUP);
      $51: MoveSel(ShiftHeld, MV_PGDN);
      $53: if ShiftHeld then DoCut
           else if not EditSelection('') then DoDelete;   { Shift+Del = Cut }
      { Ctrl+arrows carry their own legacy scans (KEYDUMP, DOS 6.22, 2026-12-17):
        $73/$74 left/right, $77 up, $75 down -- never colliding with the plain
        motion scans above. Ctrl+Home/End emit the SAME $77/$75 (one BIOS code per
        pair on classic keyboards), so graf motion serves all four keys. }
      $73: MoveSel(ShiftHeld, MV_WORDLEFT);
      $74: MoveSel(ShiftHeld, MV_WORDRIGHT);
      $77: MoveSel(ShiftHeld, MV_GRAFUP);
      $75: MoveSel(ShiftHeld, MV_GRAFDOWN);
      { Bound on the bare scan, never the Ctrl flag: NextKey samples 0040:17 after Intr() and
        that sample is unreliable under Ctrl. Ctrl+Ins measured inert on target. }
      $52: ToggleOverwrite;   { Ins = OVR toggle, modifiers ignored (user 2026-12-10); the old
           Ins-family shortcuts are gone -- Copy keeps Ctrl+C + menu, Paste Ctrl+V + menu }
      $44: begin InMenuBar := True; MenuSel := 0; SubOpen := False; end;  { F10 }
      KEY_ALTARM: begin InMenuBar := True; MenuSel := 0; SubOpen := False; end;  { bare Alt (EDIT) }
      $3B: InHelp := True;
      { Ctrl+digit is deliberately unbound: a stray one falls through to the
        Alt+letter scan lookup, finds no letter (LetterFromScan maps letters
        only), and is ignored. }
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
    { Chords end the run. Printable chars fall through to the typing branch below,
      where the run logic owns them -- flushing here would split every run. }
    if not ((KeyCh >= #32) and (KeyCh <> #127)) then FlushOvRun;
    case KeyCh of
      { Ctrl+Z / Ctrl+Y arrive as plain control bytes ($1A, $19), not extended keys. }
      #$1A: DoUndo;
      #$19: DoRedo;
      { Ctrl+C/X/V arrive as plain control bytes, measured $03/$18/$16 (T32: no INT 23h
        risk, the app reads through INT 16h so $03 never passes through DOS). }
      #$03: DoCopy;
      #$18: DoCut;
      #$16: DoPaste;
      { Ctrl+S (0x13) is Save; distinct from Enter (0x0D) -- both plain control bytes. }
      #$13: DoSave;
      { File chords (2026-12-08): Ctrl+N/O/E are plain control bytes $0E/$0F/$05, free
        of any other binding. New/Open take the Exit guard, exactly as the menu does. }
      #$0E: if GuardUnsaved then NewDoc;
      #$0F: if GuardUnsaved then BeginBrowser(1);
      #$05: DoExport;
      { Format chords (F4 Phase 2): Ctrl+B and Ctrl+K are plain control bytes, free of
        any other binding. }
      #$02: DoStrong;
      #$0B: DoHyperlink;
      { Ctrl+F (Find) replaces EDIT.COM's Ctrl+L; Ctrl+U is now Underline, not Replace
        (Replace keeps its R accelerator but drops its chord). } 
      #$06: DoFind;
      #$15: DoUnderline;
      { Ctrl+A ($01) selects all. $7F is NON-extended (AL=$7F scan $0E) and its
        measured producer is Ctrl+BACKSPACE, not Ctrl+Del, which emits no key event
        on this stack -- hence delete-word-LEFT. Nothing else claimed $7F. }
      #$01: DoSelectAll;
      #$7F: if not EditSelection('') then DoWordDeleteLeft;
      { Ctrl+\\ is Clear Format, measured plain byte $1C. Ctrl+[ IS the Esc byte
        ($1B) below, so outdent has no chord; Ctrl+Plus collapses to $1D, so
        Increase Heading has none either. } 
      #$1C: DoClearFormat;
      { Esc must never quit the editor (exit is File|Exit -> HandleEsc); here its only
        job is to drop the selection. }
      #$1B: SelClear;
      #13: if not EditSelection(#10) then
           begin SelClear; InsertNewline; end;
      { Ctrl+H arrives as AL=$08 -- the SAME byte as Backspace -- with H's scan $23
        (KEYDUMP, DOS 6.22, 2026-12-17): gate on the scan so it stops deleting a
        character. Inert until a Replace chord claims it. }
      #8:  if KeyScan <> $23 then
           begin
             if not EditSelection('') then
               begin SelClear; DoBackspace; end;
           end;
      { Tab and Ctrl+I share AL $09 (Webster's DOS Guide App C); the scan code splits
        them: Tab is $0F, I is $17 (the app's own LetterFromScan agrees). }
      #9:  if KeyScan = $17 then DoEmphasis
           else if not EditSelection(#9) then
                 begin SelClear; InsertChar(#9); end;  { real TAB byte: renderer expands }
    else
      if (KeyCh >= #32) and (KeyCh <> #127) then
      begin
        { Typing over a selection replaces it; with no selection it just inserts. }
        if KeyCh < #128 then s := KeyCh
        else s := OemToUtf8(Ord(KeyCh));         { CP437 extended key -> UTF-8 }
        { A pending run precedes a selection-replace patch on the tape. }
        if SelOn then FlushOvRun;
        if not EditSelection(s) then
          if Overwrite then OverwriteChar(s)
          else InsertChar(s);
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
  FlushOvRun;   { opening or walking a menu ends the run }
  { While a flyout is open it owns the keys: Up/Down move its cursor, Left or Esc
    drop back to the parent with nothing committed, Enter commits. Nothing else
    reaches the menu layer -- a stray Right must not close it and switch menus. }
  if SubOpen then
  begin
    if IsExtKey then
    begin
      case KeyScan of
        $48: begin Dec(SubItem);
                   if SubItem < 0 then SubItem := FlyoutCount(FlyoutKind(MenuSel, MenuItem)) - 1; end;
        $50: begin Inc(SubItem);
                   if SubItem >= FlyoutCount(FlyoutKind(MenuSel, MenuItem)) then SubItem := 0; end;
        $4B: SubOpen := False;
        $44, KEY_ALTARM: begin SubOpen := False; InMenu := False; InMenuBar := True; end;
      end;
    end
    else
      case KeyCh of
        #$1B: SubOpen := False;
        #13:  CommitFlyout;
      end;
    Exit;
  end;
  numItems := MenuCount(MenuSel);
  if IsExtKey then
  begin
    case KeyScan of
      { Up/Down step through MenuStepItem so dividers are skipped, not landed on. }
      $48: MenuItem := MenuStepItem(MenuSel, MenuItem, -1);
      $50: MenuItem := MenuStepItem(MenuSel, MenuItem,  1);
      $4B: begin Dec(MenuSel); if MenuSel < 0 then MenuSel := MenuCountMenus-1;
             MenuItem := 0; end;
      { Right opens the flyout when the flyout item is selected (user 2026-12-06);
        otherwise it moves menus. A flyout swallows Right, so getting past a branch
        item is Up/Down or Esc -- EDIT's shape. }
      $4D: if MenuHasFlyout(MenuSel, MenuItem) then
             OpenFlyout
           else
             begin Inc(MenuSel); if MenuSel >= MenuCountMenus then MenuSel := 0;
                   MenuItem := 0; end;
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

{ Menu bar active with no dropdown (EDIT's Alt state): Left/Right move between
  menus, Down/Enter opens, Esc/F10/Alt leaves, Alt+letter opens or executes. }
procedure HandleMenuBarKey;
var c: Char;
begin
  FlushOvRun;   { arming the bar ends the run }
  if IsExtKey then
  begin
    case KeyScan of
      $4B: begin Dec(MenuSel); if MenuSel < 0 then MenuSel := MenuCountMenus-1; end;
      $4D: begin Inc(MenuSel); if MenuSel >= MenuCountMenus then MenuSel := 0; end;
      $48, $50: begin InMenu := True; MenuItem := 0; SubOpen := False; end;  { Up/Down opens }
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
      #13:  begin InMenu := True; MenuItem := 0; SubOpen := False; end;   { Enter opens }
    else
      if (KeyCh >= #32) and (KeyCh <= #126) then
        OpenMenuByLetter(KeyCh);   { bar armed: a menu letter opens its menu }
    end;
end;

procedure HandleBrowserKey;
begin
  FlushOvRun;   { the modal layer takes over: the run ends }
  if IsExtKey then
  begin
    case KeyScan of
      $48: BrowserUp;
      $50: BrowserDown;
      { Left/Right move the caret only in the name field: the lists and the
        buttons have no horizontal position to move. }
      $4B: if BFocus = 0 then
            if BNameCaret > 0 then Dec(BNameCaret);
      $4D: if BFocus = 0 then
            if BNameCaret < Length(BName) then Inc(BNameCaret);
      { T31: Shift+Tab arrives as an EXTENDED key -- AL=$00, scan $0F, 0040:17=$02 -- so
        the #9 branch below can never see it. Plain Tab is never extended, and Ctrl/Alt+Tab
        are unbound here, so the scan code alone is the match; f17 is deliberately NOT
        required, because NextKey samples it after Intr() and that flag can be lost. }
      $0F: BrowserPrevFocus;
    end;
  end
  else
  begin
    case KeyCh of
      #$1B: CloseBrowser(False); { Esc: DOS returns AL=$1B, not #1 }
      #8:  if (BFocus = 0) and (BNameCaret > 0) then
            begin
              Delete(BName, BNameCaret, 1);
              Dec(BNameCaret);
            end;  { Backspace: the char before the caret }
      #9:  if (KeyFlags and $03) <> 0 then BrowserPrevFocus
           else BrowserNextFocus; { plain Tab only: Shift+Tab is extended, see $0F above }
      #13: BrowserEnter;          { Enter }
    else
      if BFocus = 0 then
      begin
        if AltHeld then Exit;  { Alt combos must not type into the name field }
        if (KeyCh >= #32) and (KeyCh <= #126) and (Length(BName) < 46) then
        begin
          Insert(KeyCh, BName, BNameCaret + 1);
          Inc(BNameCaret);
        end;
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
  FlushOvRun;   { any key closes help/about; the run ends with it }
  { any key closes help/about }
  InHelp  := False;
  InAbout := False;
end;

{ The intro box closes on ESC only (the hint says so, and MS Edit's welcome box is
  ESC-dismissed): a stray letter must not both clear the box and type into the doc. }
procedure HandleWelcomeKey;
begin
  FlushOvRun;   { the intro box swallows keys: the run ends }
  if (not IsExtKey) and (KeyCh = #$1B) then
    InWelcome := False;
end;

{ The aftermath of the browser closing WITH a result. One procedure because a click can
  close the box as well as Enter, and a mouse must never take a different route from the
  keyboard. Call it only once InBrowser is already False. }
procedure ApplyBrowserResult;
begin
  if not BResultOk then
    PendingExit := False   { cancelled: the exit it was waiting on is off }
  else
  case BrowserMode of
    1: LoadFile(BResult);
    2: begin
         { Ask BEFORE the browser's write can clobber another file; No/Cancel leaves
           the document dirty and unsaved, exactly as a cancelled browser does. }
         if not ConfirmOverwrite(BResult) then
           PendingExit := False
         else if SaveFile(BResult) then
         begin
           StatusMsg := 'Saved';
           if PendingExit then ExitApp;   { T43: Exit -> Yes on an untitled doc }
         end
         else
         begin
           PendingExit := False;
           StatusMsg := FileFailMsg('Save failed');
         end;
       end;
    3: begin
         { T45's contract applies to export too: a collision is always clobbering a
           file we do not own, so ask first, default No, exemption off. No/Cancel
           leaves both the target file and the document untouched and dirty. }
         if not ConfirmOverwrite(BResult, False) then
           PendingExit := False
         else if ExportHtml(BResult) then
           StatusMsg := 'Exported ' + ExtractFileName(BResult)
         else
           StatusMsg := ExportFailMsg;
       end;
  end;
end;

var
  i: Integer;
  BootTicks: LongInt;
  IsFileArg: Boolean;
  MouseWasBrowser: Boolean;
begin
  { Boot timer starts as the first act, from the BIOS tick word; covers RTL
    init, InitVideo probes and the first paint (shown with /P). }
  BootTicks := BiosTicks;
  { Usage: MARKIT [/M | /C] [/P] [FILE]  --  /M force mono mode 7, /C force
    color mode 3, /P perf overlay (boot time, bench readout, telemetry row). }
  for i := 1 to ParamCount do
    if (ParamStr(i) = '/M') or (ParamStr(i) = '/m') then
      ParamForceMono := True
    else if (ParamStr(i) = '/C') or (ParamStr(i) = '/c') then
      ParamForceColor := True
    else if (ParamStr(i) = '/P') or (ParamStr(i) = '/p') then
      PerfOn := True
    else if (ParamStr(i) = '/B') or (ParamStr(i) = '/b') then
      ParamBench := True;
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
  for i := 1 to ScreenRows do RowDirty[i] := True;
  DirtyAny := True;
  ChromeStaticOk := False;
  LastMenuSig := -1; LastVSRow := -1; LastVSCount := -1; LastRowTotal := -1;
  LastHSRow := -1;   LastHSMax := -1;
  LastStLine := -1;  LastStCol := -1; LastStItem := -1; LastStSel := True;
  TapeInit;
  InitVideo;
  InstallBreakGuard;
  InstallCritErrGuard;
  InitMouse;    { one IVT read when there is no driver, and that is the whole cost }
  ShowCursor;   { once; RenderAll only repositions, never re-shows }
  NewDoc;
  { AFTER NewDoc: it resets UseCRLF to the new-file default (LF), and the ini's
    CRLF value is the remembered default for the untitled document. A file
    opened on the command line still re-detects and wins (F6). }
  LoadSettings;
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
  InWelcome := True;   { the first-open intro box; ESC dismisses it }
  RenderAll;           { paint it now: the main loop's first frame waits on NextKey }
  repeat
    NextKey;
    if KeyScan = KEY_MOUSE then
    begin
      MouseWasBrowser := InBrowser;   { a click can close the box, and then it owes the
                                         same aftermath Enter pays }
      HandleMouseEvent;
      { Clear it here, not in the producer: a UI state that ignores the event must
        still leave the next NextKey able to block, or the loop spins. }
      MouseEvt := ME_NONE;
      if MouseWasBrowser and not InBrowser then ApplyBrowserResult;
    end
    { Welcome/Help/About ahead of the browser: they can open on top of it, and the
      topmost layer is the one that must take the key. Nothing else sets both flags. }
    else if InWelcome then
      HandleWelcomeKey
    else if InHelp or InAbout then
      HandleDialogKey
    else if InBrowser then
    begin
      HandleBrowserKey;
      if not InBrowser then ApplyBrowserResult;
    end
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
