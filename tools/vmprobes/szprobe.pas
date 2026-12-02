program szprobe;
{ Settles which IntToStr call sites can actually receive a value above 32,767.

  FPC docs: `function Length(S: AStringType): SizeInt` and
          `function Length(A: DynArrayType): SizeInt`
  so BOTH return SizeInt - and this port's SizeInt width is what decides whether
  `IntToStr(Length(data))` and `IntToStr(Length(Lines))` can truncate at all. If
  SizeInt is 16-bit then neither can, structurally: the value cannot exist. rules.md
  and the fpc-dos skill both record SizeInt = 2, but "a skill citation is not a
  verification", and this is the whole basis for narrowing the fix - so measure it.

  Method, two ways so they must agree:
   (1) SizeOf() of each type and of each expression, logged as digits.
   (2) OVERLOAD RESOLUTION as an oracle: WhichWidth is declared once for Integer and
       once for LongInt, so the compiler must pick the exact-width overload and prints
       16BIT or 32BIT. A control (a declared LongInt variable) must print 32BIT, or the
       oracle itself is not to be trusted.

  Build: ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Fu<rtl>/rtl
         -Fu<rtl>/rtl-console -o/root/sz/SZPROBE.EXE szprobe.pas
  Logs to C:\SZLOG.TXT by raw INT 21h (headless CON dies after a dozen WriteLn). }
{$mode objfpc}{$H+}

uses Dos;

const
  LOGNAME = 'C:\SZLOG.TXT';

var
  buf0: array[0..255] of Char;
  fh: Word;
  blen: Integer;

procedure Wr;
var r: Registers;
begin
  if blen = 0 then Exit;
  FillChar(r, SizeOf(r), 0);
  r.AX := $4000; r.BX := fh; r.CX := blen;
  r.DX := Ofs(buf0); r.DS := Seg(buf0);
  MsDos(r);
  blen := 0;
end;

procedure put(ch: Char);
begin if blen < High(buf0) then begin buf0[blen] := ch; Inc(blen); end; end;

procedure puts(const s: string);
var i: Integer;
begin for i := 1 to Length(s) do put(s[i]); end;

procedure putdec(v: LongInt);
var s: array[0..11] of Char; n: Integer; neg: Boolean;
begin
  n := 0; neg := v < 0;
  if neg then v := -v;
  repeat s[n] := Chr(48 + (v mod 10)); Inc(n); v := v div 10 until v = 0;
  if neg then begin s[n] := '-'; Inc(n); end;
  while n > 0 do begin Dec(n); put(s[n]); end;
end;

procedure eol;
begin put(#13); put(#10); Wr; end;

{ ---- the oracle: exact-width overload resolution ---- }
function WhichWidth(x: Integer):  string; begin Result := '16BIT'; end;
function WhichWidth(x: LongInt):  string; begin Result := '32BIT'; end;

var
  s: string;
  arr: array of string;
  controlL: LongInt;
  controlS: Integer;
  fname: array[0..15] of Char;
  r: Registers;
  i: Integer;
begin
  blen := 0;
  for i := 1 to Length(LOGNAME) do fname[i-1] := LOGNAME[i];
  fname[Length(LOGNAME)] := #0;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3C00; r.CX := 0;
  r.DX := Ofs(fname); r.DS := Seg(fname);
  MsDos(r);
  if (r.Flags and fCARRY) <> 0 then Halt(1);
  fh := r.AX;

  puts('SZ SizeOf(Integer)='); putdec(SizeOf(Integer));
  puts(' LongInt='); putdec(SizeOf(LongInt));
  puts(' PtrInt='); putdec(SizeOf(PtrInt));
  puts(' SizeInt='); putdec(SizeOf(SizeInt));
  puts(' High(Int16)='); putdec(High(Integer)); eol;

  puts('SZ ---- SizeOf of the expressions ----'); eol;
  puts('  SizeOf(Length(string))='); putdec(SizeOf(Length(s))); eol;
  puts('  SizeOf(Length(dynarr))='); putdec(SizeOf(Length(arr))); eol;
  puts('  SizeOf(High(dynarr))  ='); putdec(SizeOf(High(arr))); eol;

  puts('SZ ---- overload-resolution oracle ----'); eol;
  { controls FIRST: if these do not read 32BIT/16BIT the oracle is worthless }
  controlL := 1; controlS := 1;
  puts('  control LongInt var  -> '); puts(WhichWidth(controlL)); eol;
  puts('  control Integer var  -> '); puts(WhichWidth(controlS)); eol;
  puts('  Length(string)       -> '); puts(WhichWidth(Length(s))); eol;
  puts('  Length(dynarray)     -> '); puts(WhichWidth(Length(arr))); eol;
  puts('  High(dynarray)       -> '); puts(WhichWidth(High(arr))); eol;
  { the shape of the KeyCount site: a declared LongInt counter }
  puts('  LongInt counter      -> '); puts(WhichWidth(controlL)); eol;

  puts('SZPROBE GOODBYE'); eol;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3E00; r.BX := fh;
  MsDos(r);
  Halt(0);
end.
