(*!
 * psprobe.pas - on-target proof that IsPunctOrSymbolCP answers correctly above
 * 32,767 on i8086.
 *
 * WHY, when punct_test.pas already passes: punct_test proves the data and the
 * search natively over all 1,114,112 code points, but this bug only ever lived
 * in the i8086 code generator's view of the parameter type -- natively Integer
 * is 32-bit, so a native pass is not evidence about the target. This runs the
 * same function built by ppcross8086. The expectations below are the cases
 * punct_test proves against the original chain, so agreement = reference.
 * Build (dosbox-test container):
 *   ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Fu<rtl/rtl> -Fu<dir> psprobe.pas
 * Run from AUTOEXEC.BAT, then read PSRESULT.TXT off the guest disk.
 !*)
{$mode objfpc}{$H+}
program psprobe;

uses
  cmarkutil;

{ The ORIGINAL comparison chain, widened to LongInt, compiled by ppcross8086: both
  implementations in one on-target binary, so the i8086 codegen is what is tested. }
{$I punctsym_ref.inc}

{ Generated edge list: start-1, start, end, end+1 for every range. }
{$I psprobe_cases.inc}

var
  F: Text;
  n, fails: LongInt;
  i, cp: LongInt;
  a, b: Boolean;

procedure Check(cp: LongInt; want: Boolean; const what: string);
var
  got: Boolean;
  verdict: string;
begin
  got := IsPunctOrSymbolCP(cp);
  Inc(n);
  if got <> want then Inc(fails);
  if got = want then verdict := 'ok' else verdict := 'BAD';
  WriteLn(F, 'cp=', cp, ' hex=', HexStr(cp, 5),
             ' want=', want, ' got=', got,
             ' ', what, ' ', verdict);
end;

begin
  Assign(F, 'PSRESULT.TXT');
  Rewrite(F);
  n := 0;
  fails := 0;

  WriteLn(F, 'PSPROBE v1');

  { ASCII fast path - unchanged behaviour, must stay right. }
  Check($21,  True,  'U+0021 EXCLAMATION (Po)');
  Check($41,  False, 'U+0041 LATIN A (Lu)');

  { Below the 16-bit signed wall - these already worked on the target. }
  Check($A1,   True,  'U+00A1 INVERTED EXCLAMATION (Po)');
  Check($2039, True,  'U+2039 SINGLE LEFT QUOTE (Ps)');
  Check($3005, False, 'U+3005 IDEOGRAPHIC ITERATION (Lm)');

  { ABOVE the wall.  Before the range table every TRUE here was compiled away
    and the target answered FALSE.  These are the fix. }
  Check($FF01,  True,  'U+FF01 FULLWIDTH EXCLAMATION (Po)  ABOVE WALL');
  Check($4E00,  False, 'U+4E00 CJK UNIFIED (Lo)            ABOVE WALL');
  Check($10101, True,  'U+10101 (No)                       ABOVE WALL');
  Check($1D400, False, 'U+1D400 MATHEM BOLD A (Lu)         ABOVE WALL');
  Check($1F600, True,  'U+1F600 GRINNING (So)              ABOVE WALL');
  Check($2FFFF, False, 'U+2FFFF (Cn unassigned)            ABOVE WALL');
  Check($10FFFF, False, 'U+10FFFF last code point (Cn)     ABOVE WALL');

  { edge sweep: every range edge, table vs chain, ON TARGET. A dropped or
    misapplied +65536 page bias, or one done in 16-bit arithmetic, shows first. }
  for i := 0 to PSCaseCount - 1 do
  begin
    cp := PSCase[i];
    a := IsPunctOrSymbolRef(cp);
    b := IsPunctOrSymbolCP(cp);
    Inc(n);
    if a <> b then
    begin
      Inc(fails);
      if fails <= 25 then
        WriteLn(F, 'EDGEMISMATCH cp=', cp, ' hex=', HexStr(cp, 5),
                    ' ref=', a, ' table=', b);
    end;
  end;
  WriteLn(F, 'edge sweep done cases=', PSCaseCount, ' running fails=', fails);

  { dense sweep across the page boundary: U+FFFD is the highest page-0 range
    start and U+10100 the lowest page-1 start, so the transition is in here. }
  for cp := 65500 to 65850 do
  begin
    a := IsPunctOrSymbolRef(cp);
    b := IsPunctOrSymbolCP(cp);
    Inc(n);
    if a <> b then
    begin
      Inc(fails);
      if fails <= 25 then
        WriteLn(F, 'BOUNDARYMISMATCH cp=', cp, ' hex=', HexStr(cp, 5),
                    ' ref=', a, ' table=', b);
    end;
  end;
  { And the very top of the table: the highest range ends at U+1FBCA, the
    largest constant anywhere in the encoding. } 
  for cp := 129900 to 130050 do
  begin
    a := IsPunctOrSymbolRef(cp);
    b := IsPunctOrSymbolCP(cp);
    Inc(n);
    if a <> b then
    begin
      Inc(fails);
      if fails <= 25 then
        WriteLn(F, 'TOPMISMATCH cp=', cp, ' hex=', HexStr(cp, 5),
                    ' ref=', a, ' table=', b);
    end;
  end;

  WriteLn(F, 'checked=', n, ' fails=', fails);
  if fails = 0 then
    WriteLn(F, 'PSPROBE OK')
  else
    WriteLn(F, 'PSPROBE FAIL');
  Close(F);

  { The verdict also goes to the screen: DOSBox flushes guest disk writes only on
    a graceful exit, so a 0-byte result file means the harness killed too hard. }
  WriteLn('PSPROBE checked=', n, ' fails=', fails);
  if fails = 0 then WriteLn('PSPROBE OK') else WriteLn('PSPROBE FAIL');
end.
