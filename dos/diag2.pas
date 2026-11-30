program diag2;
{ Diagnostic: video mode + which buffer is visible + key reception.
  Mirrors markit's exact video logic (IsMono + FlushVideo) so we can tell
  whether the app's buffer choice is the problem. }
{$mode objfpc}{$H+}
uses Dos;

const
  COLS = 80; ROWS = 25; CELLS = COLS*ROWS;

type
  TCell = packed record Ch: Byte; Attr: Byte; end;

var
  VColor: array[0..CELLS*2-1] of Byte absolute $B800:$0000;
  VMono:  array[0..CELLS*2-1] of Byte absolute $B000:$0000;
  IsMono: Boolean;
  Shadow: array[0..CELLS-1] of TCell;
  reg: Registers;
  i: Integer;

function GetVideoMode: Byte;
begin
  reg.AX := $1A00;
  Intr($10, reg);
  Result := reg.AL;
end;

procedure PutCell(c, r: Integer; ch: Byte; attr: Byte);
var i: Integer;
begin
  if (c < 1) or (c > COLS) or (r < 1) or (r > ROWS) then Exit;
  i := (r-1)*COLS + (c-1);
  Shadow[i].Ch := ch; Shadow[i].Attr := attr;
end;

procedure PutStr(c, r: Integer; const s: string; attr: Byte);
var i: Integer;
begin
  for i := 1 to Length(s) do PutCell(c+i-1, r, Ord(s[i]), attr);
end;

procedure FillRect(c1, r1, c2, r2: Integer; ch: Byte; attr: Byte);
var c, r: Integer;
begin
  for r := r1 to r2 do
    for c := c1 to c2 do PutCell(c, r, ch, attr);
end;

procedure FlushVideo;
var k: Integer;
begin
  if IsMono then
    for k := 0 to CELLS-1 do
    begin VMono[k*2] := Shadow[k].Ch; VMono[k*2+1] := Shadow[k].Attr; end
  else
    for k := 0 to CELLS-1 do
    begin VColor[k*2] := Shadow[k].Ch; VColor[k*2+1] := Shadow[k].Attr; end;
end;

function IntToStr(n: Integer): string;
var s: string;
begin
  if n = 0 then Exit('0');
  s := '';
  while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end;
  Result := s;
end;

function BoolStr(b: Boolean): string;
begin
  if b then Result := 'True' else Result := 'False';
end;

function BufName: string;
begin
  if IsMono then Result := 'B000' else Result := 'B800';
end;

begin
  { replicate app InitVideo }
  case GetVideoMode of
    6, 7, 8: IsMono := True;
  else IsMono := False;
  end;
  FillRect(1, 1, COLS, ROWS, 32, $00);
  PutStr(1, 1,  'ROW1 via IsMono path ($' + BufName + ')', $70);
  PutStr(1, 2,  'mode=' + IntToStr(GetVideoMode) + '  IsMono=' + BoolStr(IsMono), $70);
  { direct writes, bypassing IsMono, to label each buffer }
  VColor[0] := Ord('D'); VColor[1] := $70;  { $B800 row1 col1 = D }
  VMono[0]  := Ord('M'); VMono[1]  := $70;  { $B000 row1 col1 = M }
  PutStr(3, 1, 'row1col1: D=$B800  M=$B000  (you should see exactly one of D/M)', $70);
  FlushVideo;
  PutStr(1, 4, 'Now blocking on a key... send any key', $70);
  FlushVideo;
  reg.AX := $0000;
  Intr($16, reg);
  PutStr(1, 5, 'GOT KEY  AL=' + IntToStr(reg.AL) + '  AH=' + IntToStr(reg.AH), $70);
  FlushVideo;
  { block again so screen stays }
  reg.AX := $0000;
  Intr($16, reg);
end.
