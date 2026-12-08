program RowProbe;
{ F7 real-hardware probe: what does the display ACTUALLY show at 43/50 rows?
  The app's SetScreenRows trusts the BDA (0040:0084 rows-1, 0040:0085 font
  height) to verify the row count, but the BDA is the BIOS's claim, not the
  glass. This probe runs the app's EXACT (current) sequences -- scanline
  select before the mode set, then the 8x8 font, and NO CRTC write (the CRTC
  is left to the BIOS) -- for every row count the app offers on this machine
  (25 baseline, then up to the ceiling), with BOTH font calls the evidence
  names (AX=1112h the app's, AX=1102h RBIL note [17]'s). For each state it:
    - logs the BDA 0040:0084 (rows-1), 0040:0085 (font height), the AH=0Fh
      mode -- the BIOS's claim;
    - on VGA, reads the CRTC's Vertical Total (0x06 + 0x07 bit 8) and Max
      Scan Line (0x09) -- the hardware truth -- and derives the row count
      from them (EGA CRTC registers are write-only, so this is VGA-only);
    - draws a row-number ladder (1..50, one per row, at four columns) with
      direct video-memory writes so you can COUNT the rows actually visible
      on the glass.
  EGA is detected from the 25-row font height (0085=14: EGA is natively
  350-scanline, 25 rows x 14-pt; VGA/MDA/CGA are 400-scanline, 25 x 16-pt).
  Compare the BIOS claim, the CRTC-derived count, and the counted rows; a
  mismatch is the bug. Logs to C:\ROWPROBE.LOG. Waits for a key per state.
  8.3 name: ROWPROBE. Run: ROWPROBE   (from C:\) }
{$mode objfpc}{$H+}
uses Dos;

const
  COLS = 80;

var
  CrtcIdx: Word;
  IsMono, IsVga: Boolean;
  OrigMode: Byte;
  MaxRows: Byte;
  LogF: TextFile;

  { The app's own video path: direct element stores (Move() does not land in
    the LARGE model; only element writes do). Only the buffer matching the
    display is ever written. }
  VColorW: array[0..(50*COLS)-1] of Word absolute $B800:$0000;
  VMonoW:  array[0..(50*COLS)-1] of Word absolute $B000:$0000;

{ H2/H4: the nibble index is 0..15 but the hex table is 1-based, so add 1.
  The old code indexed without the +1, which shifted every digit down one and
  turned a leading zero into an out-of-bounds read -- the log's "02C3" was
  really "03D4". }
function H2(v: Byte): String;
const H = '0123456789ABCDEF';
begin
  Result := H[((v shr 4) and $0F) + 1] + H[(v and $0F) + 1];
end;

function H4(v: Word): String;
begin
  Result := H2(v shr 8) + H2(v and $FF);
end;

function B2S(v: Word): String;
var s: String;
begin
  s := '';
  if v = 0 then s := '0'
  else
    while v > 0 do
    begin
      s := Chr(Ord('0') + (v mod 10)) + s;
      v := v div 10;
    end;
  Result := s;
end;

procedure Log(s: String);
begin
  WriteLn(LogF, s);
  Flush(LogF);
end;

function CrtcRead(idx: Byte): Byte;
begin
  Port[CrtcIdx] := idx;
  CrtcRead := Port[CrtcIdx + 1];
end;

procedure Int10(ax: Word; bl: Byte);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := ax;
  r.BL := bl;
  Intr($10, r);
end;

function GetMode: Byte;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0F00;
  Intr($10, r);
  Result := r.AL;
end;

{ The app's VGA-class test: AX=1A00 answers (AL=$1A, BX<>0) on VGA; MDA/CGA/EGA
  echo AX back, leaving AL=$00. }
function VgaClass: Boolean;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $1A00;
  Intr($10, r);
  Result := (r.AL = $1A) and (r.BX <> 0);
end;

{ The app's EGA test: AH=12h/BL=10h with the BH=$FF sentinel. Logged for
  cross-check only -- it failed on the real EGA, so the ceiling is decided by
  the 25-row font height instead. }
function EgaBiosPresent: Boolean;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $1210;
  r.BH := $FF;
  Intr($10, r);
  Result := (r.BL <= 3) and (r.BH <> $FF);
end;

{ Mirror the app's SetScreenRows EXACTLY (current, fixed): scanline select
  (VGA only) BEFORE the mode set, then the 8x8 font for 43/50. No CRTC write --
  the CRTC is left to the BIOS, which programs Vertical Total + Max Scan Line
  on the mode set + font change. fontAx selects the font call: $1112 (the
  app's) or $1102 (RBIL note [17]'s). }
procedure SetRows(n: Byte; fontAx: Word);
begin
  if IsVga then
  begin
    if n = 43 then Int10($1201, $30)   { 350 scanlines }
    else Int10($1202, $30);            { 400 scanlines (25 and 50) }
  end;
  if IsMono then Int10($0007, 0) else Int10($0003, 0);
  if n > 25 then
    Int10(fontAx, 0);
end;

{ The EGA/VGA CRTC (NOT the 6845 map): 0x06 = Vertical Total low 8 bits,
  0x07 bit 0 = Vertical Total bit 8, 0x09 = Max Scan Line (cell height - 1).
  Vertical Total counts scanlines (not rows); rows = VT / (MSL + 1). VGA CRTC
  registers are readable; EGA's are write-only, so callers gate on IsVga. }
procedure ReadCrtc(out msl, vtFull: Word);
var vtLow, ovf: Byte;
begin
  vtLow := CrtcRead($06);
  ovf   := CrtcRead($07);
  msl   := Word(CrtcRead($09));
  vtFull := Word(((ovf and $01) shl 8) or vtLow);
end;

procedure DrawCell(row, col: Integer; ch: Char);
var w: Word;
begin
  w := Word(Ord(ch)) or ($07 shl 8);   { bright white on black, no blink }
  if IsMono then VMonoW[row*COLS + col] := w
  else VColorW[row*COLS + col] := w;
end;

procedure DrawStrAt(const s: String; row, col: Integer);
var k: Integer;
begin
  for k := 1 to Length(s) do
    DrawCell(row, col + k - 1, s[k]);
end;

{ Row-number ladder: row r (0-based) shows r+1 at columns 1, 20, 40, 60. The
  highest VISIBLE number is the actual row count. }
procedure DrawLadder;
var row, k, c: Integer;
    s: String;
    cols: array[1..4] of Integer = (1, 20, 40, 60);
begin
  for row := 0 to 49 do
  begin
    s := B2S(row + 1);
    for k := 1 to 4 do
      for c := 1 to Length(s) do
        DrawCell(row, cols[k] + c - 1, s[c]);
  end;
end;

procedure WaitKey;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0000;
  Intr($16, r);
end;

var
  i, f: Integer;
  fontAx: Word;
  fontHt: Byte;
  msl, vtFull: Word;
  phase: array[1..2] of Byte = (43, 50);
begin
  { CRTC port from BDA 40:63 (16-bit: $3B4 mono / $3D4 colour), the app's own
    source. }
  CrtcIdx := Word(Mem[$0040:$0063]) or (Word(Mem[$0040:$0064]) shl 8);
  IsMono := (CrtcIdx = $3B4);
  IsVga := VgaClass;
  OrigMode := GetMode;

  Assign(LogF, 'C:\ROWPROBE.LOG');
  Rewrite(LogF);
  Log('ROWPROBE: CRTC=' + H4(CrtcIdx) +
      ' mono=' + B2S(Word(Ord(IsMono))) +
      ' vga=' + B2S(Word(Ord(IsVga))) +
      ' egaBio=' + B2S(Word(Ord(EgaBiosPresent))) +
      ' origMode=' + H2(OrigMode));

  { 25-row baseline first (the font call is moot at 25). The 25-row font height
    is the EGA signature: EGA is natively 350-scanline (25 rows x 14-pt) while
    VGA/MDA/CGA are 400-scanline (25 x 16-pt). }
  SetRows(25, $1112);
  Log('--- 25-row sequence ---');
  fontHt := Mem[$0040:$0085];
  Log('BDA 0040:0084 (rows-1) = ' + B2S(Word(Mem[$0040:$0084])) +
      '  0040:0085 (font ht) = ' + B2S(Word(fontHt)) +
      '  AH=0Fh mode = ' + H2(GetMode));
  if IsVga then
  begin
    ReadCrtc(msl, vtFull);
    Log('CRTC: VT=' + B2S(Word(vtFull)) + ' scanlines  MSL=' + B2S(Word(msl)) +
        ' (cell ht-1)  => ' + B2S(Word(vtFull div (msl + 1))) + ' rows by CRTC');
  end
  else
    Log('CRTC read: VGA-only (EGA CRTC is write-only)');
  Log('COUNT the highest visible row number on the ladder, then press a key.');
  DrawLadder;
  DrawStrAt('PRESS A KEY', 0, 64);
  WaitKey;

  { The row ceiling: VGA 50, EGA (25-row font ht 14) 43, else 25. }
  if IsVga then MaxRows := 50
  else if fontHt = 14 then MaxRows := 43
  else MaxRows := 25;
  Log('maxRows=' + B2S(Word(MaxRows)));

  { Font-call rounds for 43/50 (if the ceiling allows). }
  for f := 0 to 1 do
  begin
    if f = 0 then fontAx := $1112    { the app's call }
    else fontAx := $1102;            { RBIL note [17]'s call }
    Log('=== font call AX=' + H4(fontAx) + ' ===');
    for i := 1 to High(phase) do
    begin
      if phase[i] > MaxRows then Break;
      SetRows(phase[i], fontAx);
      Log('--- ' + B2S(Word(phase[i])) + '-row sequence ---');
      Log('BDA 0040:0084 (rows-1) = ' + B2S(Word(Mem[$0040:$0084])) +
          '  0040:0085 (font ht) = ' + B2S(Word(Mem[$0040:$0085])) +
          '  AH=0Fh mode = ' + H2(GetMode));
      if IsVga then
      begin
        ReadCrtc(msl, vtFull);
        Log('CRTC: VT=' + B2S(Word(vtFull)) + ' scanlines  MSL=' + B2S(Word(msl)) +
            ' (cell ht-1)  => ' + B2S(Word(vtFull div (msl + 1))) + ' rows by CRTC');
      end;
      Log('COUNT the highest visible row number on the ladder, then press a key.');
      DrawLadder;
      DrawStrAt('PRESS A KEY', 0, 64);
      WaitKey;
    end;
  end;

  { Restore the original mode (wipes the screen). }
  Int10(Word(OrigMode), 0);
  Log('restored mode ' + H2(OrigMode));
  CloseFile(LogF);
  DrawStrAt('DONE - SEE C:\ROWPROBE.LOG', 12, 10);
end.
