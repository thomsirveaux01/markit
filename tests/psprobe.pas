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

{ The ORIGINAL comparison chain, widened to LongInt, compiled here by
  ppcross8086. Having both implementations in the same on-target binary is what
  makes this a differential test on the machine that matters: it is the i8086
  code generator, not the native one, that has to get the arithmetic right. }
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

  { ---- edge sweep: every range edge, table vs chain, ON TARGET ----
    The page-split encoding means an astral range's start is rebuilt as
    stored + 65536 inside the search. If that bias were dropped, misapplied to
    the wrong half, or done in 16-bit arithmetic, the first place it shows is a
    range edge. So probe all four edges of all 334 ranges. }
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

  { ---- dense sweep across the page boundary ----
    U+FFFD is the highest code point any page-0 range reaches and U+10100 is the
    lowest any page-1 range starts at, so the whole transition lives inside this
    window. Sweeping it densely catches a wrong split index, which the edge
    probes alone could miss if the split were off in a way that still happened
    to hit the sampled edges. }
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

  { The verdict is ALSO printed to the screen, deliberately, because reading
    PSRESULT.TXT back off the raw image is unreliable in this harness.

    MEASURED 2026-12-02, same run, same file, three reads:
      - guest still running                 -> 0 bytes
      - after `pkill -9 -x dosbox` (KILL)    -> 0 bytes
      - after `pkill -TERM -x dosbox` (TERM) -> 1,064 bytes, full content
    DOSBox buffers the guest's disk writes in its own process and flushes them
    on a GRACEFUL exit. SIGKILL destroys the buffer, and the directory entry is
    left sitting there at size 0. So a 0-byte result file means the harness
    killed the emulator too hard. It does NOT mean the program crashed.

    This is worth stating loudly because it was previously misread that way: a
    control probe was recorded as having 'created a 0-byte file and died before
    flushing, cause not established'. It never died. It completed, and the
    SIGKILL ate its output. Any earlier conclusion built on a 0-byte probe file
    should be re-run, not trusted.

    Rule for this project: to read a file a guest wrote, send SIGTERM and wait.
    Never SIGKILL first. The screen readout stays as a belt-and-braces second
    opinion because it needs no flush at all. }
  WriteLn('PSPROBE checked=', n, ' fails=', fails);
  if fails = 0 then WriteLn('PSPROBE OK') else WriteLn('PSPROBE FAIL');
end.
