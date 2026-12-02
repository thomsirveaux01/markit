program itest;
{ THE QUESTION IS ANSWERED BY THE MAP AND THE SOURCE; THIS IS THE ON-TARGET PROOF.

  dos/markit.pas:872 declares its OWN
      function IntToStr(n: Integer): string;
  On i8086 `Integer` is 16-BIT SIGNED, so (a) every call truncates its argument at the
  call boundary, and (b) the name SHADOWS the RTL/SysUtils IntToStr(LongInt), so there is
  no overload to rescue it. The link map names the result directly:
      P$MARKIT_$$_INTTOSTR$SMALLINT$$ANSISTRING
  That is why a Phase 0 rig printed MemAvail 415,448 as 22,232 and 378,192 as -15,024 -
  each exactly (value mod 65536) read as signed. It is NOT an FPC defect: a probe with
  `uses Dos` and no IntToStr of its own does not compile at all ("Identifier not found
  IntToStr"), so the app was never calling an RTL function. cmarkutil.pas already has
  IntToStrLocal(LongInt) for exactly this reason, which is why the engine never showed it.

  This probe prints the same values through MARKIT's own function VERBATIM and through
  the one-word fix (parameter widened to LongInt), against a hand-rolled reference, so
  the bug and the fix are both measured rather than inferred.

  Build: ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Fu<rtl>/rtl
         -Fu<rtl>/rtl-console -o/root/itn/ITEST.EXE itest.pas
  Logs to C:\ITLOG.TXT by raw INT 21h: headless DOSBox's CON device dies after a dozen
  WriteLn lines. }
{$mode objfpc}{$H+}

uses Dos;

const
  LOGNAME = 'C:\ITLOG.TXT';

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

procedure eol;
begin put(#13); put(#10); Wr; end;

procedure putdec(v: LongInt);
var s: array[0..11] of Char; n: Integer; neg: Boolean;
begin
  n := 0; neg := v < 0;
  if neg then v := -v;
  repeat s[n] := Chr(48 + (v mod 10)); Inc(n); v := v div 10 until v = 0;
  if neg then begin s[n] := '-'; Inc(n); end;
  while n > 0 do begin Dec(n); put(s[n]); end;
end;

{ ---- dos/markit.pas:872 VERBATIM. Do not "fix" it here: this is the specimen. ---- }
function IntToStr(n: Integer): string;
var s: string; neg: Boolean;
begin
  neg := n < 0; if neg then n := -n;
  if n = 0 then s := '0'
  else begin s := ''; while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end; end;
  if neg then s := '-' + s;
  Result := s;
end;

{ ---- the candidate fix: the ONLY change is the parameter type ---- }
function IntToStr64(n: LongInt): string;
var s: string; neg: Boolean;
begin
  neg := n < 0; if neg then n := -n;
  if n = 0 then s := '0'
  else begin s := ''; while n > 0 do begin s := Chr(48 + (n mod 10)) + s; n := n div 10; end; end;
  if neg then s := '-' + s;
  Result := s;
end;

{ the three routes in separate procedures, so no shared local or optimiser pass can
  decide the answer for all of them }
procedure a_ref(v: LongInt);  begin puts('  putdec      ='); putdec(v); eol; end;
procedure a_ship(v: LongInt); begin puts('  as-shipped  ='); puts(IntToStr(v)); eol; end;
procedure a_fix(v: LongInt);  begin puts('  LongInt fix ='); puts(IntToStr64(v)); eol; end;

var
  i: Integer;
  v: LongInt;
  m: LongInt;
  vals: array[0..7] of LongInt;
  fname: array[0..15] of Char;
  r: Registers;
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

  puts('ITEST SizeOf(Integer)='); putdec(SizeOf(Integer));
  puts('  SizeOf(LongInt)='); putdec(SizeOf(LongInt));
  puts('  High(Integer)='); putdec(High(Integer)); eol;

  { the live case that is reachable WITHOUT any code change: KeyCount in the /P
    telemetry line is a keystroke counter that only ever goes up }
  puts('ITEST real app values: MaxDocBytes='); putdec(32767);
  puts('  KeyCount 32768 via as-shipped='); puts(IntToStr(32768)); eol;

  vals[0] := 0;     vals[1] := 9999;    vals[2] := 32767;
  vals[3] := 32768; vals[4] := 40000;   vals[5] := 65536;
  vals[6] := 415448; vals[7] := 546080;

  puts('ITEST ---- reference / as-shipped / fix ----'); eol; Wr;
  for i := 0 to 7 do
  begin
    v := vals[i];
    puts('value '); putdec(v); eol;
    a_ref(v); a_ship(v); a_fix(v);
    eol; Wr;
  end;

  m := MemAvail;
  puts('MemAvail '); putdec(m); puts('  as-shipped='); puts(IntToStr(m));
  puts('  fix='); puts(IntToStr64(m)); eol;

  puts('ITEST GOODBYE'); eol;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3E00; r.BX := fh;
  MsDos(r);
  Halt(0);
end.
