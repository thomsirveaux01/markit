program RowProbe;
{ F7 measurement: can the container display MORE than 25 text rows?
  Each phase paints a distinct per-row marker (row N shows "NN" repeated),
  logs the CRTC readback + BDA rows-1/points + mouse Y-range, then waits for
  a key so a frame can be captured before advancing. Phases:
    P0 baseline   mode 3/7, default 8x16 font            (expect 25 rows)
    P1 font-only  + 8x8 font, no CRTC change             (does BIOS auto-grow?)
    P2 crtc-50    + 8x8 font, CRTC 0x12 -> 49 only       (400-scanline 50 rows)
    P3 350-43     350-scan call + mode reset + 8x8 font  (Linux video-vga.c)
  Logs to C:\ROWP.LOG; restores the original mode on exit.
  8.3 name: ROWPROBE. }
{$mode objfpc}{$H+}
uses Dos;

const
  COLS    = 80;
  MAXROWS = 50;

var
  CrtcIdx: Word;
  IsMono: Boolean;
  OrigMode: Byte;
  LogF: TextFile;

  { Two absolute buffers; only the one matching the display is written. }
  VColorW: array[0..(MAXROWS*COLS)-1] of Word absolute $B800:$0000;
  VMonoW:  array[0..(MAXROWS*COLS)-1] of Word absolute $B000:$0000;

{ Self-contained conversions (the app avoids SysUtils; keep the probe so too). }
function H2(v: Byte): String;
const H = '0123456789ABCDEF';
begin
  Result := H[(v shr 4) and $0F] + H[v and $0F];
end;

function H4(v: Word): String;
begin
  Result := H2(v shr 8) + H2(v and $FF);
end;

function B2S(v: Byte): String;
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

function CrtcPort: Word;
var lo, hi: Byte;
begin
  lo := Mem[$0040:$0063];
  hi := Mem[$0040:$0064];
  Result := Word(lo) or (Word(hi) shl 8);
end;

function CrtcRead(idx: Byte): Byte;
begin
  Port[CrtcIdx] := idx;
  Result := Port[CrtcIdx + 1];
end;

procedure CrtcWrite(idx, val: Byte);
begin
  Port[CrtcIdx] := idx;
  Port[CrtcIdx + 1] := val;
end;

procedure PutCell(row, col: Byte; ch, attr: Byte);
var w: Word;
begin
  w := Word(ch) or (Word(attr) shl 8);
  if IsMono then VMonoW[row*COLS + col] := w
  else VColorW[row*COLS + col] := w;
end;

procedure FillRow(row: Byte; tens, ones: Byte; attr: Byte);
var c: Byte;
begin
  for c := 0 to COLS-1 do
    if (c mod 2) = 0 then PutCell(row, c, tens, attr)
    else PutCell(row, c, ones, attr);
end;

procedure MarkAllRows;
var r: Byte;
begin
  for r := 0 to MAXROWS-1 do
    FillRow(r, Ord('0') + (r div 10), Ord('0') + (r mod 10), $07);
end;

procedure Int10(ax: Word; bl: Byte; cx: Word);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := ax;
  r.BL := bl;
  r.CX := cx;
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

procedure SetCursorHidden;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0100;
  r.CH := $30;
  r.CL := $00;
  Intr($10, r);
end;

procedure LogState(tag: String);
var rows1, pts: Byte;
begin
  rows1 := Mem[$0040:$0084];
  pts   := Mem[$0040:$0085];
  Log(tag + ' mode=' + H2(GetMode)
      + ' BDA84_rows-1=' + B2S(rows1)
      + ' BDA85_pts=' + B2S(pts)
      + ' CRTC 09=' + H2(CrtcRead($09))
      + ' 0E=' + H2(CrtcRead($0E))
      + ' 0F=' + H2(CrtcRead($0F))
      + ' 11=' + H2(CrtcRead($11))
      + ' 12=' + H2(CrtcRead($12))
      + ' 0B=' + H2(CrtcRead($0B)));
end;

procedure LogMouse(tag: String);
var r: Registers; mx, my, maxy: Word;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0003;
  Intr($33, r);
  mx := r.BX; my := r.DX;
  FillChar(r, SizeOf(r), 0);
  r.AX := $0010;
  Intr($33, r);
  maxy := r.DX;
  Log(tag + ' MOUSE pos=(' + H4(mx) + ',' + H4(my) + ') maxy=' + H4(maxy));
end;

{ This BIOS keeps the 18.2 Hz tick at 0040:006C, not the textbook 0040:0046
  (which reads 0 here); a delay loop on 0046 would spin forever. }
function GetTick: Word;
var lo, hi: Byte;
begin
  lo := Mem[$0040:$006C];
  hi := Mem[$0040:$006D];
  Result := Word(lo) or (Word(hi) shl 8);
end;

procedure WaitForKey;
var r: Registers; t0, t1: Word;
begin
  while True do
  begin
    t0 := GetTick;
    repeat t1 := GetTick; until (t1 - t0) >= 1;
    FillChar(r, SizeOf(r), 0);
    r.AX := $0010;
    Intr($16, r);
    if r.AX <> 0 then
    begin
      FillChar(r, SizeOf(r), 0);
      r.AX := $0000;
      Intr($16, r);
      Exit;
    end;
  end;
end;

procedure Phase(tag: String);
begin
  SetCursorHidden;
  MarkAllRows;
  LogState(tag);
  LogMouse(tag);
  Log(tag + ': waiting for key');
  WaitForKey;
end;

begin
  CrtcIdx := CrtcPort;
  IsMono  := (CrtcIdx = $3B4);
  OrigMode := GetMode;

  Assign(LogF, 'C:\ROWP.LOG');
  Rewrite(LogF);
  Log('ROWPROBE start');
  Log('CrtcIdx=' + H4(CrtcIdx) + ' mono=' + B2S(Ord(IsMono))
      + ' OrigMode=' + H2(OrigMode));

  if IsMono then Int10($0007, 0, 0) else Int10($0003, 0, 0);
  Phase('P0');

  Int10($1112, 0, 0);
  Phase('P1');

  CrtcWrite($12, $31);
  Phase('P2');

  Int10($1201, $30, 0);
  if IsMono then Int10($0007, 0, 0) else Int10($0003, 0, 0);
  Int10($1112, 0, 0);
  Int10($1200, $20, 0);
  Int10($1201, $34, 0);
  Phase('P3');

  if IsMono then Int10($0007, 0, 0) else Int10($0003, 0, 0);
  Int10($1100, 0, 0);
  Log('ROWPROBE done');
  Close(LogF);
end.
