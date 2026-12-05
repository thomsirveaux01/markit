program RowTrans;
{ F7 transition probe: does the new SetScreenRows logic (explicit scanline
  select BEFORE the mode set, in EVERY case) handle all transitions correctly?
  The old logic only selected 350-scanline for the 43 case, so a transition
  inherited the previous count (43->50 stayed at 350 = 43 rows; 43->25 landed
  at 350/16 = 21 rows). This probe runs 25->43->50->25->43->50->25 and logs
  BDA 0040:0084 (rows-1) after each, expecting 24,42,49,24,42,49,24.
  Logs to C:\ROWTRANS.LOG, waits for a frame, restores the mode, exits.
  8.3 name: ROWTRANS. }
{$mode objfpc}{$H+}
uses Dos;

const
  WAITSEC = 20;

var
  CrtcIdx: Word;
  IsMono: Boolean;
  OrigMode: Byte;
  LogF: TextFile;

function H2(v: Byte): String;
const H = '0123456789ABCDEF';
begin
  Result := H[(v shr 4) and $0F] + H[v and $0F];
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

procedure CrtcWrite(idx, val: Byte);
begin
  Port[CrtcIdx] := idx;
  Port[CrtcIdx + 1] := val;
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

function Bda84: Byte;
begin
  Bda84 := Mem[$0040:$0084];
end;

function OkStr(got, want: Byte): String;
begin
  if got = want then OkStr := ' OK' else OkStr := ' ** FAIL **';
end;

{ Mirror the new SetScreenRows: scanline select (VGA) BEFORE the mode set,
  then font + CRTC for 43/50. 25 needs nothing after the mode set. }
procedure SetRows(n: Byte);
begin
  if n = 43 then Int10($1201, $30)   { 350 scanlines }
  else Int10($1202, $30);            { 400 scanlines }
  if IsMono then Int10($0007, 0) else Int10($0003, 0);
  if n = 43 then
  begin
    Int10($1112, 0);                 { ROM 8x8 font: 350/8 = 43 }
    CrtcWrite($12, 42);
  end
  else if n = 50 then
  begin
    Int10($1112, 0);                 { ROM 8x8 font: 400/8 = 50 }
    CrtcWrite($12, 49);
  end;
end;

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

var
  seq:    array[0..6] of Byte = (25, 43, 50, 25, 43, 50, 25);
  expect: array[0..6] of Byte = (24, 42, 49, 24, 42, 49, 24);
  i: Byte;
  allOk: Boolean;

begin
  CrtcIdx := Word(Mem[$0040:$0063]) or (Word(Mem[$0040:$0064]) shl 8);
  IsMono  := (CrtcIdx = $3B4);
  OrigMode := GetMode;

  Assign(LogF, 'C:\ROWTRANS.LOG');
  Rewrite(LogF);
  Log('ROWTRANS start CrtcIdx=' + H2(CrtcIdx shr 8) + H2(CrtcIdx and $FF)
      + ' mono=' + B2S(Ord(IsMono)) + ' OrigMode=' + H2(OrigMode));

  allOk := True;
  for i := 0 to 6 do
  begin
    SetRows(seq[i]);
    Log('step ' + B2S(i) + ' set=' + B2S(seq[i])
        + ' expectBDA84=' + B2S(expect[i])
        + ' gotBDA84=' + B2S(Bda84)
        + ' BDA85=' + B2S(Mem[$0040:$0085])
        + ' mode=' + H2(GetMode)
        + OkStr(Bda84, expect[i]));
    if Bda84 <> expect[i] then allOk := False;
  end;

  if allOk then Log('ROWTRANS ALL PASS') else Log('ROWTRANS FAILURES PRESENT');
  Log('waiting ' + B2S(WAITSEC) + 's for frame capture');
  WaitSecs(WAITSEC);

  { restore the original mode + default font }
  if IsMono then Int10($0007, 0) else Int10($0003, 0);
  Int10($1100, 0);
  Log('ROWTRANS done');
  Close(LogF);
end.
