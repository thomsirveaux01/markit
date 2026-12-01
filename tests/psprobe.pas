(*!
 * psprobe.pas - on-target proof that IsPunctOrSymbolCP answers CORRECTLY for
 * code points above 32,767 on i8086.
 *
 * WHY THIS EXISTS WHEN punct_test.pas ALREADY PASSES.  punct_test proves the
 * DATA and the SEARCH natively, over all 1,114,112 code points.  But this bug
 * only ever existed in the i8086 code generator's view of the parameter type -
 * natively Integer is 32-bit, so the native build has NEVER been able to
 * reproduce it.  A native pass is therefore not evidence about the target for
 * this class of bug, and this project's standing rule is that surviving is not
 * safe.  This probe runs the SAME function compiled by ppcross8086 and writes
 * what the target actually answers, so the fix is proven where it matters.
 *
 * The expectations below are exactly the cases punct_test.pas proves against
 * the original comparison chain, so "target agrees with this table" means
 * "target agrees with the reference".
 *
 * Build (in the dosbox-test container):
 *   ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Fu<rtl/rtl> -Fu<dir> psprobe.pas
 * Run from AUTOEXEC.BAT, then read PSRESULT.TXT off the guest disk.
 *!*)
{$mode objfpc}{$H+}
program psprobe;

uses
  cmarkutil;

var
  F: Text;
  n, fails: LongInt;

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

  WriteLn(F, 'checked=', n, ' fails=', fails);
  if fails = 0 then
    WriteLn(F, 'PSPROBE OK')
  else
    WriteLn(F, 'PSPROBE FAIL');
  Close(F);
end.
