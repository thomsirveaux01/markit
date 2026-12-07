program RowProbe;
{ F7 real-hardware probe: what does the display ACTUALLY show at 43/50 rows?
  The app's SetScreenRows trusts the BDA (0040:0084 rows-1, 0040:0085 font
  height) to verify the row count. The container shows the BDA can report
  43 rows / 8-pt while the display stays 25 rows, so the BDA is not display
  truth. This probe runs the app's EXACT sequences for every row count the
  app offers on this machine (25 baseline, then up to the app's own ceiling:
  VGA 50 / EGA 43), with BOTH font calls the evidence names (AX=1112h, the
  app's; AX=1102h, RBIL note [17]'s), and for each:
    - logs BDA 0040:0084 (rows-1), 0040:0085 (font height), CRTC 0x12 and
      the AH=0Fh mode -- the BIOS's claim;
    - draws a row-number ladder (1..50, one per row, at four columns) with
      direct video-memory writes (the app's own path; INT 10h cursor
      positioning is not trusted past row 31) so you can COUNT the rows
      that are actually visible on the glass.
  Compare the BIOS claim against the counted rows. A mismatch is the bug;
  the second font-call round says whether the other call works. Logs to
  C:\ROWPROBE.LOG. Waits for a key between each state.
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

function H2(v: Byte): String;
const H = '0123456789ABCDEF';
begin
  Result := H[(v shr 4) and $0F] + H[v and $0F];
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

procedure CrtcWrite(idx, val: Byte);
begin
  Port[CrtcIdx] := idx;
  Port[CrtcIdx + 1] := val;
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

{ The app's EGA test: AH=12h/BL=10h with the BH=$FF sentinel. }
function EgaBiosPresent: Boolean;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $1210;
  r.BH := $FF;
  Intr($10, r);
  Result := (r.BL <= 3) and (r.BH <> $FF);
end;

{ Mirror the app's SetScreenRows EXACTLY: scanline select (VGA only) BEFORE
  the mode set, then the 8x8 font + CRTC 0x12 = rows-1 for 43/50. fontAx
  selects the font call: $1112 (the app's) or $1102 (RBIL note [17]'s). }
procedure SetRows(n: Byte; fontAx: Word);
begin
  if IsVga then
  begin
    if n = 43 then Int10($1201, $30)   { 350 scanlines }
    else Int10($1202, $30);            { 400 scanlines (25 and 50) }
  end;
  if IsMono then Int10($0007, 0) else Int10($0003, 0);
  if n > 25 then
  begin
    Int10(fontAx, 0);
    CrtcWrite($12, n - 1);
  end;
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
  phase: array[0..2] of Byte = (25, 43, 50);
begin
  { CRTC port from BDA 40:63 (16-bit: $3B4 mono / $3D4 colour), the app's own
    source. }
  CrtcIdx := Word(Mem[$0040:$0063]) or (Word(Mem[$0040:$0064]) shl 8);
  IsMono := (CrtcIdx = $3B4);
  IsVga := VgaClass;
  OrigMode := GetMode;

  { The app's row ceiling: VGA 50, EGA 43, else 25. }
  if IsVga then MaxRows := 50
  else if EgaBiosPresent then MaxRows := 43
  else MaxRows := 25;

  Assign(LogF, 'C:\ROWPROBE.LOG');
  Rewrite(LogF);
  Log('ROWPROBE: CRTC=' + H4(CrtcIdx) +
      ' mono=' + B2S(Word(Ord(IsMono))) +
      ' vga=' + B2S(Word(Ord(IsVga))) +
      ' maxRows=' + B2S(Word(MaxRows)) +
      ' origMode=' + H2(OrigMode));

  for f := 0 to 1 do
  begin
    if f = 0 then fontAx := $1112    { the app's call }
    else fontAx := $1102;            { RBIL note [17]'s call }
    Log('=== font call AX=' + H4(fontAx) + ' ===');
    for i := 0 to High(phase) do
    begin
      if phase[i] > MaxRows then Break;
      if (f = 1) and (phase[i] = 25) then Continue;   { font call is moot at 25 }
      SetRows(phase[i], fontAx);
      Log('--- ' + B2S(Word(phase[i])) + '-row sequence ---');
      Log('BDA 0040:0084 (rows-1) = ' + B2S(Word(Mem[$0040:$0084])) +
          '  0040:0085 (font ht) = ' + B2S(Word(Mem[$0040:$0085])) +
          '  CRTC 0x12 = ' + B2S(Word(CrtcRead($12))) +
          '  AH=0Fh mode = ' + H2(GetMode));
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
