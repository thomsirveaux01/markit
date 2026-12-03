program rows84;
{ BDA 0040:0084 is a BYTE (rows-1 in the current BIOS video mode); the old
  HWPROBE read a WORD there, so its "0E18/1018" was byte 84 plus whatever sits
  at 85. This prints the byte, its neighbour, and the mode, to settle rows-1
  per adapter. Teletype output: readable in any mode on any adapter. }
{$mode objfpc}{$H+}
uses Dos;
const HEXD: array[0..15] of Char = '0123456789ABCDEF';
function HexB(v: Byte): string;
begin
  HexB := HEXD[(v shr 4) and $0F] + HEXD[v and $0F];
end;
function HexW(v: Word): string;
begin
  HexW := HexB(v shr 8) + HexB(v and $FF);
end;
var r: Registers; b: Byte; w: Word;
begin
  FillChar(r, SizeOf(r), 0);
  Intr($11, r);
  WriteLn('INT11 AX=', HexW(r.AX));
  FillChar(r, SizeOf(r), 0);
  r.AH := $0F; Intr($10, r);
  WriteLn('INT10_0F mode=', HexB(r.AL), ' cols=', HexB(r.AH));
  b := Mem[$0040:$0084]; WriteLn('BDA_84_rows-1(byte)=', HexB(b), '  rows=', b + 1);
  b := Mem[$0040:$0085]; WriteLn('BDA_85_points(byte)=', HexB(b));
  w := MemW[$0040:$0084]; WriteLn('BDA_84_as_WORD=', HexW(w), '  (old probe value)');
  w := MemW[$0040:$0049]; WriteLn('BDA_49_mode  =', HexW(w));
  w := MemW[$0040:$004A]; WriteLn('BDA_4A_cols  =', HexW(w));
  w := MemW[$0040:$0063]; WriteLn('BDA_63_crtc  =', HexW(w));
end.
