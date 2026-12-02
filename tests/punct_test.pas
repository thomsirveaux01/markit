(*!
 * punct_test.pas - exhaustive differential proof for IsPunctOrSymbolCP (native
 * build only; a dev tool, never shipped to DOS).
 *
 * WHAT: IsPunctOrSymbolCP is a binary search over a generated sorted range
 * table; IsPunctOrSymbolRef (punctsym_ref.inc) is the original comparison chain
 * it replaced, widened to LongInt so it is correct natively. This compares the
 * two for EVERY cp U+0000..U+10FFFF -- agreement on all 1,114,112 points means
 * the table encodes exactly the chain's data and the search finds every range.
 * WATCH: the TRUE count above 32,767 is what a 16-bit `cp` parameter silently
 * loses; if it ever drops to 0 the parameter type has regressed again.
 * Build and run:
 *   fpc -Cr -Co -Ci -Fu<abs>/core -Fu<abs>/tests -FE<dir> tests/punct_test.pas
 !*)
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

  { 3. The table's own invariants (sorted, disjoint, non-adjacent, ranges inside a
    LongInt and a Word length) are asserted by the generator, not re-checked here. }

  WriteLn('checks=', checks,
          ' punct_true=', trueTotal,
          ' punct_true_above_32767=', trueAbove,
          ' mismatches=', mismatches);
  if mismatches <> 0 then
  begin
    WriteLn('PUNCT FAIL first_offending_cp=', firstBad);
    Halt(1);
  end;
  { Load-bearing: over half the P/S code points answered TRUE live above 32,767,
    all dead code on the target before the table. If this prints 0, it narrowed. }
  if trueAbove = 0 then
  begin
    WriteLn('PUNCT FAIL: no P/S answers above 32,767 - the table is not live');
    Halt(1);
  end;
  WriteLn('PUNCT OK');
end.
