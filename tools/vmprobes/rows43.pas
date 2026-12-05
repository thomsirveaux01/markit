program Rows43;
{ F7 one-shot: does the 80x43 sequence (AH=12h BL=30h 350-scan + mode 3 +
  8x8 font + CRTC 0x12->42) render 43 rows in the container? Paints row
  markers 00..42, logs CRTC/BDA to C:\ROWS43.LOG, waits ~25s (BIOS tick at
  0040:006C is ~18.2 Hz, so WAITTICKS=450 ~= 25 s; NO key) for a frame
  capture, restores the original mode, exits. 8.3 name: ROWS43. }
{$mode objfpc}{$H+}
uses Dos;

const
  COLS      = 80;
  MAXROWS   = 43;
  WAITTICKS = 450;   { ~25 s at the 18.2 Hz BIOS tick; a 25-tick wait is only ~1.4 s }

var
  CrtcIdx: Word;
  IsMono: Boolean;
  OrigMode: Byte;
  LogF: TextFile;
  { Two absolute buffers; only the one matching the display is written. }
  VColorW: array[0..(MAXROWS*COLS)-1] of Word absolute $B800:$0000;
  VMonoW:  array[0..(MAXROWS*COLS)-1] of Word absolute $B000:$0000;

function H2(v: Byte): String;
const H = '0123456789ABCDEF';
begin
  Result := H[(v shr 4) and $0F] + H[v and $0F];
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

procedure MarkAllRows;
var r, c: Byte;
begin
  for r := 0 to MAXROWS-1 do
    for c := 0 to COLS-1 do
      if (c mod 2) = 0 then PutCell(r, c, Ord('0') + (r div 10), $07)
      else PutCell(r, c, Ord('0') + (r mod 10), $07);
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

{ This BIOS keeps the 18.2 Hz tick at 0040:006C, not the textbook 0040:0046
  (which reads 0 here); a delay loop on 0046 would spin forever. }
function GetTick: Word;
var lo, hi: Byte;
begin
  lo := Mem[$0040:$006C];
  hi := Mem[$0040:$006D];
  Result := Word(lo) or (Word(hi) shl 8);
end;

procedure WaitSecs(n: Word);
var t0, t1: Word;
begin
  t0 := GetTick;
  repeat t1 := GetTick; until (t1 - t0) >= n;
end;

begin
  CrtcIdx := Word(Mem[$0040:$0063]) or (Word(Mem[$0040:$0064]) shl 8);
  IsMono  := (CrtcIdx = $3B4);
  OrigMode := GetMode;

  Assign(LogF, 'C:\ROWS43.LOG');
  Rewrite(LogF);
  Log('ROWS43 start CrtcIdx=' + H2(CrtcIdx shr 8) + H2(CrtcIdx and $FF)
      + ' mono=' + B2S(Ord(IsMono))
      + ' OrigMode=' + H2(OrigMode));

  Int10($1201, $30, 0);      { AH=12h AL=01h BL=30h: 350-scanline timing }
  if IsMono then Int10($0007, 0, 0) else Int10($0003, 0, 0);
  Int10($1112, 0, 0);        { load ROM 8x8 font }
  CrtcWrite($12, 42);        { 0x12 -> 42: 43 rows on a 350-scanline card }

  SetCursorHidden;
  MarkAllRows;
  Log('state mode=' + H2(GetMode)
      + ' BDA84_rows-1=' + B2S(Mem[$0040:$0084])
      + ' BDA85_pts=' + B2S(Mem[$0040:$0085])
      + ' CRTC12=' + H2(CrtcRead($12))
      + ' CRTC09=' + H2(CrtcRead($09))
      + ' CRTC0E=' + H2(CrtcRead($0E)));
  Log('ROWS43: waiting ' + B2S(WAITTICKS) + ' ticks (~25 s) for frame capture');
  WaitSecs(WAITTICKS);

  if IsMono then Int10($0007, 0, 0) else Int10($0003, 0, 0);
  Int10($1100, 0, 0);        { restore 8x16 font }
  Log('ROWS43 done');
  Close(LogF);
end.
