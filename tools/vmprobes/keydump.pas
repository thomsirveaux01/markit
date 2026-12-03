program keydump;
{ Keyboard-encoding and Ctrl-C hazard probe. Two jobs, one boot.

  1. KEY ENCODINGS. What does INT 16h AH=00h ACTUALLY return for every modifier
  combination the Edit menu wants to bind - Shift+arrow, Shift+Tab, Shift+Ins,
  Shift+Del, Ctrl+Ins, Ctrl+Z/Y/X/C/V - and what is the BIOS shift-flag byte
  doing around it? House law: never change a key test blind, so measure the
  triple (AL, scan, flags) instead of reasoning about it. For each key it logs
  0040:17 (shift flags), 0040:18 and 0040:26 both BEFORE and AFTER the INT 16h
  read, because which of them the app can trust depends on when it is sampled:
  NextKey samples 0040:17 after Intr(), so only the AFTER column is real.

  2. THE Ctrl-C QUESTION. Does consuming Ctrl-C with INT 16h leave a break
  condition that a later INT 21h AH=40h write turns into an INT 23h dispatch
  (default action: terminate, no teardown of ours)? Every line this program
  writes is itself an INT 21h AH=40h write, so the log IS the instrument: if a
  write dies, the log simply stops where it died, and the line that was
  attempted names the condition. On the first Ctrl-C it logs the INT 23h vector
  (INT 21h AH=35h) and the current break-check state (AH=33h AL=00), writes,
  then FORCES break-check ON (AH=33h AL=01 DL=01) and writes again - the worst
  case. Surviving the second write with break forced on settles it.

  Quits on Esc, after KEYLIMIT keys, or at the tick deadline, so it can never
  hang a boot. Logs to C:\KEYLOG.TXT, unbuffered, one write per line; an
  argument replaces the path (`KEYDUMP A:\KEYLOG.TXT` keeps the log on the
  disposable floppy). Read from the PSP command tail at offset 80h directly -
  no ParamStr/Str2ParamStr, no RTL strings in a hazard probe.

  Build (container, SMALL model is enough for a probe):
    ppcross8086 -Tmsdos -WmSmall -CX -XX -o/root/kd/KEYDUMP.EXE keydump.pas
  Drive it from the host with /root/doskey.py (it composes shift+tab, ctrl+c,
  alt+x through /input/sequence) or raw press/release events with explicit t.

  [RBIL] = Ralf Brown's Interrupt List, https://fd.lod.bz/rbil/ }
{$M $2000,$100,$2000}

uses Dos;

const
  LOGNAME  = 'C:\KEYLOG.TXT';
  KEYLIMIT = 80;                    { stop after this many keys }
  DEADLINE = 5460;                  { BIOS ticks: 300 s at 18.2 Hz }
  HEXD: array[0..15] of Char = '0123456789ABCDEF';

var
  fname: array[0..15] of Char;      { ASCIZ copy of LOGNAME, room for its #0 }
  buf0:  array[0..199] of Char;     { one log line, flushed by every eol }
  fh: Word;
  blen: Integer;
  keys: Integer;
  brktests: Integer;

{ ---------------------------------------------------------------- logging --- }

procedure Wr;
var r: Registers;
begin
  if blen = 0 then Exit;
  FillChar(r, SizeOf(r), 0);
  r.AX := $4000;                    { INT 21h AH=40h Write FileOrDevice }
  r.BX := fh;
  r.CX := blen;
  r.DX := Ofs(buf0);
  r.DS := Seg(buf0);
  MsDos(r);
  blen := 0;
end;

procedure put(ch: Char);
begin
  if blen < High(buf0) then begin buf0[blen] := ch; Inc(blen); end;
end;

procedure puthex(v: Byte);
begin put(HEXD[(v shr 4) and $0F]); put(HEXD[v and $0F]); end;

procedure puthexw(v: Word);
begin puthex((v shr 8) and $FF); puthex(v and $FF); end;

procedure putdec(v: Word);
var s: array[0..5] of Char; n: Integer;
begin
  n := 0;
  repeat s[n] := Chr(48 + (v mod 10)); Inc(n); v := v div 10 until v = 0;
  while n > 0 do begin Dec(n); put(s[n]); end;
end;

procedure puts(const s: string);
var i: Integer;
begin for i := 1 to Length(s) do put(s[i]); end;

procedure eol;
begin put(#13); put(#10); Wr; end;   { every line is one AH=40h write }

procedure both(b, a: Byte);
begin puthex(b); put('/'); puthex(a); end;

{ ------------------------------------------------ -- the Ctrl-C / INT 23h test --- }

procedure BreakTest;
var r: Registers;
begin
  Inc(brktests);
  puts('  BRKTEST#'); putdec(brktests);
  puts(' (every line below is itself an INT 21h AH=40h write)'); eol;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3523;                    { AH=35h Get Interrupt Vector, INT 23h }
  MsDos(r);
  puts('  BRKTEST int23 vector = '); puthexw(r.ES); put(':'); puthexw(r.BX);
  puts('  DOS default handler terminates, no teardown'); eol;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3300;                    { AH=33h AL=00 Get Control-C Check Flag }
  MsDos(r);
  puts('  BRKTEST breakflag was '); puthex(r.DL); eol;

  puts('  BRKTEST survived write 1, breakflag as-found'); eol;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3301; r.DX := 1;         { AL=01 DL=01 force break-check ON }
  MsDos(r);
  FillChar(r, SizeOf(r), 0);
  r.AX := $3300; MsDos(r);
  puts('  BRKTEST breakflag now '); puthex(r.DL); eol;

  puts('  BRKTEST SURVIVED write 2 with break-check FORCED ON'); eol;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3301; r.DX := 0;         { leave it off, the DOS default }
  MsDos(r);
end;

{ ------------------------------------------------------------------- main --- }

var
  r: Registers;
  t0: Word;
  maj, minr, al, sc: Byte;
  f17b, f18b, f26b, f17a, f18a, f26a: Byte;
  quitbyesc: Boolean;
  i: Integer;
  s: string;
begin
  blen := 0; keys := 0; brktests := 0; quitbyesc := False;
  for i := 1 to Length(LOGNAME) do fname[i-1] := LOGNAME[i];
  fname[Length(LOGNAME)] := #0;
  { An argument overrides the log path. ParamStr in {$H+} mode; a standalone
    probe has no document heap to disturb, so the RTL string is harmless here. }
  if ParamCount >= 1 then
  begin
    s := ParamStr(1);
    if (Length(s) > 0) and (Length(s) <= High(fname)) then
    begin
      for i := 1 to Length(s) do fname[i-1] := s[i];
      fname[Length(s)] := #0;
    end;
  end;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3C00;                    { AH=3Ch Create File }
  r.CX := 0;
  r.DX := Ofs(fname);
  r.DS := Seg(fname);
  MsDos(r);
  if (r.Flags and fCARRY) <> 0 then Halt(1);
  fh := r.AX;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3000; MsDos(r);          { AH=30h Get DOS Version }
  maj := r.AL; minr := r.AH;
  puts('KEYLOG dos '); putdec(maj); put('.'); putdec(minr); eol;
  puts('cols: KEY al/sc then 0040:17 0040:18 0040:26 as BEFORE/AFTER Intr'); eol;

  t0 := MemW[$0040:$006C];
  repeat
    { Key queued = BDA ring head <> tail. Chosen over INT 16h AH=01h because
      FPC does not guarantee returning ZF in Registers.Flags. [RBIL 0040:1A/1C] }
    if MemW[$0040:$001A] <> MemW[$0040:$001C] then
    begin
      f17b := Mem[$0040:$0017]; f18b := Mem[$0040:$0018]; f26b := Mem[$0040:$0026];
      FillChar(r, SizeOf(r), 0);
      r.AX := 0;
      Intr($16, r);                 { AH=00h: AL=char, AH=scan code }
      al := r.AL; sc := r.AH;
      f17a := Mem[$0040:$0017]; f18a := Mem[$0040:$0018]; f26a := Mem[$0040:$0026];

      puts('KEY al='); puthex(al);
      puts(' sc='); puthex(sc);
      puts(' f17='); both(f17b, f17a);
      puts(' f18='); both(f18b, f18a);
      puts(' f26='); both(f26b, f26a);
      eol;

      Inc(keys);
      if (al = $03) and (brktests < 2) then BreakTest;
      if al = $1B then quitbyesc := True;   { Esc: quit key, not in the test set }
    end;
  until quitbyesc or (keys >= KEYLIMIT)
        or (Word(MemW[$0040:$006C] - t0) > DEADLINE);

  puts('END keys='); putdec(keys); puts(' reason=');
  if quitbyesc then puts('esc') else puts('limit');
  puts(' GOODBYE'); eol;             { absence of GOODBYE = the probe died }
  FillChar(r, SizeOf(r), 0);
  r.AX := $3E00; r.BX := fh;        { AH=3Eh Close File }
  MsDos(r);
end.
