(*!
 * punct_test.pas - exhaustive differential proof for IsPunctOrSymbolCP
 * (native build only; this is a dev/test tool, never shipped to DOS).
 *
 * WHAT IT PROVES.  IsPunctOrSymbolCP is a binary search over a generated
 * sorted range table.  IsPunctOrSymbolRef, in punctsym_ref.inc, is the ORIGINAL
 * hand-transcribed comparison chain that the table replaced, with its parameter
 * widened to LongInt so that it is correct as compiled natively.  This test
 * compares the two for EVERY code point U+0000..U+10FFFF.  That is the whole
 * proof: if the table and the chain agree on all 1,114,112 code points, the
 * table encodes exactly the data the chain encoded, and the binary search finds
 * every one of the ranges.
 *
 * WHY IT EXISTS.  The chain declared `cp: Integer`.  On i8086 Integer is 16-bit
 * signed, so the compiler proved 177 of the 334 ranges unreachable and deleted
 * them, and emphasis flanking was wrong for every code point above U+7FFF - a
 * bug the native 652-case suite cannot see, because native Integer is 32-bit.
 * The count this test prints of TRUE answers above 32,767 is therefore also the
 * size of what the target was silently missing; it must be a large number, and
 * if it ever drops to zero something has regressed the parameter type again.
 *
 * Build and run:
 *   fpc -Cr -Co -Ci -Fu<abs>/core -Fu<abs>/tests -FE<dir> tests/punct_test.pas
 *   <dir>/punct_test
 *!*)
{$mode objfpc}{$H+}
program punct_test;

uses
  cmarkutil;

{ The original comparison chain, widened to LongInt, as the ground truth. }
{$I punctsym_ref.inc}

var
  cp: LongInt;
  checks, mismatches, trueTotal, trueAbove: LongInt;
  firstBad: LongInt;
  b, r: Boolean;

procedure Report(const name: string; want, got: Boolean);
begin
  if want <> got then
  begin
    if mismatches = 0 then firstBad := cp;
    Inc(mismatches);
    if mismatches <= 20 then
      WriteLn('MISMATCH cp=', cp, ' (U+', HexStr(cp, 4), ') ', name,
              ' ref=', want, ' table=', got);
  end;
end;

begin
  checks := 0;
  mismatches := 0;
  trueTotal := 0;
  trueAbove := 0;
  firstBad := -1;

  { 1. The exhaustive differential. }
  cp := 0;
  while cp <= $10FFFF do
  begin
    r := IsPunctOrSymbolRef(cp);
    b := IsPunctOrSymbolCP(cp);
    Report('punct-or-symbol', r, b);
    Inc(checks);
    if b then
    begin
      Inc(trueTotal);
      if cp > 32767 then Inc(trueAbove);
    end;
    Inc(cp);
  end;

  { 2. Named spot checks.  These are all covered by pass 1; they are here so a
     failure names a character a human can reason about. }
  cp := $A1;   Report('U+00A1 INVERTED EXCLAMATION (Po)', True,  IsPunctOrSymbolCP(cp));
  cp := $41;   Report('U+0041 LATIN A (Lu)',              False, IsPunctOrSymbolCP(cp));
  cp := $2039; Report('U+2039 SINGLE LEFT QUOTE (Ps)',    True,  IsPunctOrSymbolCP(cp));
  cp := $3005; Report('U+3005 IDEOGRAPHIC ITERATION (Lm)',False, IsPunctOrSymbolCP(cp));
  cp := $FF01; Report('U+FF01 FULLWIDTH EXCLAMATION (Po)', True, IsPunctOrSymbolCP(cp));
  cp := $4E00; Report('U+4E00 CJK UNIFIED (Lo)',          False, IsPunctOrSymbolCP(cp));
  cp := $10101;Report('U+10101 (No, above the 16-bit wall)', True, IsPunctOrSymbolCP(cp));
  cp := $1D400;Report('U+1D400 MATHEM BOLD A (Lu)',       False, IsPunctOrSymbolCP(cp));
  cp := $1F600;Report('U+1F600 GRINNING (So)',            True,  IsPunctOrSymbolCP(cp));
  cp := $2FFFF;Report('U+2FFFF (Cn, unassigned)',         False, IsPunctOrSymbolCP(cp));
  cp := $10FFFF;Report('U+10FFFF last code point (Cn)',   False, IsPunctOrSymbolCP(cp));

  { 3. The table's own invariants (sorted, disjoint, non-adjacent, every range
     inside a LongInt and a Word length) are asserted by the generator, which
     refuses to write the file if any of them fails. They are not re-checked
     here because PSSymCount/PSSymStart/PSSymLen are declared in cmarkutil's
     implementation section and are deliberately NOT part of its interface - the
     app has no reason to look at the table's shape. }

  WriteLn('checks=', checks,
          ' punct_true=', trueTotal,
          ' punct_true_above_32767=', trueAbove,
          ' mismatches=', mismatches);
  if mismatches <> 0 then
  begin
    WriteLn('PUNCT FAIL first_offending_cp=', firstBad);
    Halt(1);
  end;
  { The fix is load-bearing: more than half the P/S code points this function
    answers TRUE for live above 32,767, and every one of them was dead code on
    the target before the table. If this ever prints 0, the parameter type has
    silently narrowed again. }
  if trueAbove = 0 then
  begin
    WriteLn('PUNCT FAIL: no P/S answers above 32,767 - the table is not live');
    Halt(1);
  end;
  WriteLn('PUNCT OK');
end.
