program diag3;
{ Diagnostic: drive numbering + SetDrive + FindFirst per drive. }
{$mode objfpc}{$H+}
uses Dos;

const CELLS = 80*25;
var
  VColor: array[0..CELLS*2-1] of Byte absolute $B800:$0000;
  i: Integer;

type
  TSearch = record
    Reserved: Byte;
    Attr:     Byte;
    Time:     array[0..3] of Byte;
    Size:     LongInt;
    Name:     array[0..13] of Char;
  end;

var
  sr: TSearch;
  p: Pointer;

function IntToStr(n: Integer): string;
var s: string;
begin
  if n = 0 then Exit('0');
  s := '';
  while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end;
  Result := s;
end;

procedure PutLine(r: Integer; const s: string);
var j: Integer;
begin
  for j := 1 to Length(s) do
    if j <= 80 then
    begin
      VColor[(r-1)*160 + (j-1)*2] := Ord(s[j]);
      VColor[(r-1)*160 + (j-1)*2 + 1] := $70;
    end;
end;

function GetDrive: Byte;
var reg: Registers;
begin
  reg.AX := $1900; reg.DS := Seg(p); reg.ES := Seg(p);
  Intr($21, reg);
  Result := reg.AL;
end;

function SetDrive(d: Byte): Boolean;
var reg: Registers;
begin
  reg.AX := $1100; reg.DL := d; reg.DS := Seg(p); reg.ES := Seg(p);
  Intr($21, reg);
  Result := (reg.Flags and $1) = 0;
end;

function FindFirstTest(attr: Byte; var s: TSearch): Word;
var reg: Registers; j: Integer;
begin
  FillChar(s, SizeOf(s), 0);
  s.Name[0] := '*';
  p := @s;
  reg.AX := $4E00; reg.CX := attr; reg.DS := Seg(p); reg.DX := Word(p); reg.ES := Seg(p);
  Intr($21, reg);
  Result := reg.AX;
end;

function SearchName(const s: TSearch): string;
var j: Integer;
begin
  Result := '';
  for j := 0 to 13 do
  begin
    if s.Name[j] = #0 then Break;
    Result := Result + s.Name[j];
  end;
end;

function YN(b: Boolean): string;
begin
  if b then Result := 'Y' else Result := 'N';
end;

var
  d: Byte;
  ok: Boolean;
  ax: Word;
  reg: Registers;

begin
  p := @sr;  { initialize p to a global (data segment) for Seg(p) }
  PutLine(1, 'diag3: drive test');
  PutLine(2, 'initial drive (AH=$19) = ' + IntToStr(GetDrive));
  for d := 0 to 3 do
  begin
    ok := SetDrive(d);
    ax := FindFirstTest($3F, sr);
    if ax = 0 then
      PutLine(3 + d, 'SetDrive(' + IntToStr(d) + ') ok=' + YN(ok) +
        ' now=' + IntToStr(GetDrive) + ' find=OK first=' + SearchName(sr))
    else
      PutLine(3 + d, 'SetDrive(' + IntToStr(d) + ') ok=' + YN(ok) +
        ' now=' + IntToStr(GetDrive) + ' find=ERR' + IntToStr(ax));
  end;
  PutLine(8, 'done - press any key');
  reg.AX := $0000; Intr($16, reg);
end.
