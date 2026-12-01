#! /usr/bin/awk -f
#
# gen_punctsym.awk - turn the hand-transcribed Unicode P/S predicate into a
# generated sorted range table, and keep the original comparison chain as an
# exhaustive differential reference.
#
# FORMAT v3 - PAGE-BIASED WORD STARTS (2026-12-02).
#   v2 stored every start as a LongInt: 334 x (4 + 2) = 2,004 B of RODATA, and
#   RODATA is in DGROUP. But the starts do not need 32 bits:
#     - the highest start is 129,940, i.e. inside page 1 (U+10000..U+1FFFF);
#     - NO range straddles the 65,536 boundary (verified and ASSERTED below).
#   So each start is stored as a Word, with the page-1 half stored relative to
#   65,536, and one constant (PSSymPageSplit) says where page 1 begins. The
#   search reconstructs the true start with one compare and one add. That is
#   334 x 4 = 1,336 B, and the loop gets FASTER on the 8088, because loading a
#   start went from two instructions (LongInt) to one (Word).
#   This is deliberately NOT a bit-packed or shifted encoding: the 8086 has no
#   barrel shifter, so `shr 10` is a ten-iteration loop. Do not "improve" this
#   into a packed field to save the last few hundred bytes.
#
# DATA SOURCE (authoritative): tools/punctsym_chain.inc - the ORIGINAL
# hand-transcribed predicate, itself taken from cmark 0.31.2 src/utf8.c
# (cmark_utf8proc_is_punctuation_or_symbol). It is FROZEN: it is the input, not
# an output, and it must never be edited to match a generated table, because
# then the differential test would compare the table against itself.
# Since the v2 rewrite, core/punctsym.inc is GENERATED OUTPUT and is no longer
# a valid input to this script.
# This generator does NOT invent ranges: it parses the comparison chain in the
# chain file and re-encodes exactly those ranges.
#
# WHY THIS EXISTS. The hand-written predicate declared its parameter as
# `cp: Integer`. On i8086 Integer is 16-bit SIGNED (max 32,767) while the
# table's constants run to 129,994, so the compiler proved 177 of the 334
# ranges unreachable and DELETED them (307 "comparison might be always false"
# warnings in the i8086 build log). Emphasis flanking was therefore wrong for
# every code point above U+7FFF on the target, and invisible natively, where
# Integer is 32-bit. Widening the parameter fixes it but costs +9,120 B,
# because it brings all of those comparisons back as live code. A sorted range
# table fixes it for ~2 KB of RODATA and one binary search.
#
# OUTPUTS
#   OUT (default core/punctsym.inc)
#       IsSpaceCP          copied VERBATIM (it already takes LongInt and is
#                          correct; changing it is not this file's job)
#       IsPunctOrSymbolCP  binary search over PSSymStart/PSSymLen, cp: LongInt
#                          (starts are page-biased Words; see FORMAT v3 above)
#   REF (default tests/punctsym_ref.inc)
#       IsPunctOrSymbolRef the ORIGINAL chain, parameter widened to LongInt so
#                          it is correct natively, kept ONLY for the test. It
#                          is not in core/, so it cannot be linked into the app
#                          and costs 0 bytes.
#
# PROOF. This generator proves the DATA (it parses the chain it is asked to
# re-encode and asserts the ranges are sorted, disjoint and non-adjacent).
# tests/punct_test.pas proves the CODE: it compares IsPunctOrSymbolRef against
# IsPunctOrSymbolCP for every code point U+0000..U+10FFFF. Run both after any
# regeneration.
#
# Usage (run from the repo root):
#   LC_ALL=C awk -v OUT=core/punctsym.inc -v REF=tests/punctsym_ref.inc \
#       -f tools/gen_punctsym.awk tools/punctsym_chain.inc
# Then run BOTH proofs:
#   tests/punct_test.pas   (exhaustive differential, all 1,114,112 code points)
#   tests/cm_test.pas      (652 spec examples)
# The input is a DIFFERENT file from both outputs, so a regeneration can never
# read a table it previously wrote.

/^function IsSpaceCP/         { mode = "space"; capture = 1 }
/^function IsPunctOrSymbolCP/ { mode = "punct"; capture = 1 }

# Everything between a function's header line and its terminating `end;`.
capture {
  if (mode == "space") space[++nsp] = $0;
  else                 punct[++npu] = $0;
}
/^end;[ \t]*$/ { if (capture) { capture = 0; mode = "" } }

function bad(msg) {
  print "FAIL: " msg > "/dev/stderr";
  FAILED = 1;
}

END {
  if (OUT == "") OUT = "core/punctsym.inc";
  if (REF == "") REF = "tests/punctsym_ref.inc";
  if (CASE == "") CASE = "tests/psprobe_cases.inc";
  if (nsp == 0 || npu == 0) {
    print "FAIL: could not find both IsSpaceCP and IsPunctOrSymbolCP in input" > "/dev/stderr";
    exit 1;
  }

  # ---- 1. parse the comparison chain into (start, end) ranges ----
  body = "";
  for (i = 1; i <= npu; i++) body = body punct[i] " ";

  nr = 0;    # ranges found
  have = 0;  # a `>=` is waiting for its `<=`
  rest = body;
  while (match(rest, /cp (>=|<=|=) [0-9]+/)) {
    tok  = substr(rest, RSTART, RLENGTH);
    rest = substr(rest, RSTART + RLENGTH);

    # op must be stripped down to JUST the operator, or every token falls
    # through to the `=` branch and the range count comes out as the token
    # count. This was a real bug in the first version of this generator.
    op  = tok; sub(/^cp /, "", op); sub(/ .*/, "", op);
    val = tok; sub(/^cp (>=|<=|=) /, "", val); val += 0;

    if (op == ">=") {
      if (have) bad("'>=' without a matching '<=' before the next one, near " val);
      have = 1; start = val;
    } else if (op == "<=") {
      if (!have) bad("'<=' with no preceding '>=' near " val);
      nr++; s[nr] = start; e[nr] = val; have = 0;
    } else {
      # `=` is a one-code-point range
      if (have) bad("'>=' left open by a '=' near " val);
      nr++; s[nr] = val; e[nr] = val;
    }
  }
  if (have) bad("a '>=' at the end of the expression was never closed");
  if (nr == 0) bad("no ranges parsed");

  # ---- 2. validate the shape, and gather the summary numbers ----
  covered = 0; maxcp = 0; dead = 0;
  for (i = 1; i <= nr; i++) {
    covered += e[i] - s[i] + 1;
    if (e[i] > maxcp) maxcp = e[i];
    if (s[i] > 32767) dead++;         # a 16-bit param would compile this away
    if (s[i] > e[i])        bad("range " i " starts after it ends");
    if (s[i] < 128)         bad("range " i " overlaps the ASCII fast path");
    if (e[i] > 2147483647)  bad("range " i " will not fit a LongInt");
    if (e[i] - s[i] + 1 > 65535) bad("range " i " longer than a Word length");
    if (i > 1) {
      if (s[i] < s[i-1])    bad("ranges not sorted by start at " i);
      if (s[i] <= e[i-1])   bad("ranges " i-1 " and " i " overlap");
      if (s[i] == e[i-1]+1) merged++;   # counted here, actually merged in pass 2b
    }
  }

  # ---- 2b. merge adjacent ranges ----
  # (a,b) and (b+1,c) cover exactly the same set as (a,c), so merging is
  # semantics-preserving by construction. The source chain contains such pairs
  # because cmark's table lists separate Unicode sub-blocks that happen to
  # abut. Ranges are already known sorted and disjoint.
  mr = 0;
  for (i = 1; i <= nr; i++) {
    if (mr > 0 && s[i] == me[mr] + 1) { me[mr] = e[i]; continue; }
    mr++; ms[mr] = s[i]; me[mr] = e[i];
  }

  # From here on, ms/me (mr entries, merged and still sorted and disjoint) are
  # the emitted table. s/e are the raw parse.
  covered = 0; maxcp = 0; dead = 0;
  for (i = 1; i <= mr; i++) {
    covered += me[i] - ms[i] + 1;
    if (me[i] > maxcp) maxcp = me[i];
    if (ms[i] > 32767) dead++;
    if (me[i] - ms[i] + 1 > 65535) bad("merged range " i " longer than a Word length");
    if (i > 1 && ms[i] <= me[i-1]) bad("merged ranges overlap at " i);
  }

  # ---- 2c. PAGE-SPLIT proof: can every start be a Word? ----
  # The table is stored as Words, the page-1 half biased by -65536. That is
  # only SOUND if (a) no range straddles the boundary, so a single bias per
  # range is enough, and (b) page 1 is a contiguous TAIL of the sorted table,
  # so one index tells the search which side of the boundary it is on, and
  # (c) nothing lives above page 1. All three are load-bearing: if any fails
  # the generator refuses to write, rather than emitting a table that silently
  # answers wrong for a few code points - which is the exact failure mode this
  # file was created to fix.
  psplit = 0;                      # 1-based index of the first page-1 range
  for (i = 1; i <= mr; i++) {
    if (ms[i] > 131071) bad("merged range " i " is above page 1 (U+1FFFF)");
    if (ms[i] <= 65535 && me[i] > 65535)
      bad("merged range " i " STRADDLES the 65536 boundary - cannot bias by page");
    if (ms[i] > 65535) {
      if (psplit == 0) psplit = i;
    } else if (psplit != 0) {
      bad("a page-0 range follows a page-1 range at " i " - page 1 is not a tail");
    }
  }
  if (psplit == 0) bad("no page-1 ranges at all - the bias would be dead code");
  np0 = psplit - 1;                # counts for the summary line only
  np1 = mr - psplit + 1;
  if (FAILED) {
    print "GEN FAILED - nothing written" > "/dev/stderr";
    exit 1;
  }

  # ---- 3. emit the reference: the original chain, widened ----
  print "{ AUTO-GENERATED by tools/gen_punctsym.awk - DO NOT EDIT." > REF;
  print "  This is the ORIGINAL hand-transcribed comparison chain from" > REF;
  print "  core/punctsym.inc, kept verbatim except that the parameter is" > REF;
  print "  widened to LongInt so that it is CORRECT when compiled natively." > REF;
  print "  It is the ground truth for tests/punct_test.pas, which compares the" > REF;
  print "  range-table implementation against it for every code point." > REF;
  print "" > REF;
  print "  It lives in tests/, never in core/, so the app can never link it and" > REF;
  print "  it costs 0 bytes in the binary. }" > REF;
  print "" > REF;
  refhdr = 0;
  for (i = 1; i <= npu; i++) {
    line = punct[i];
    if (line ~ /^function IsPunctOrSymbolCP\(cp: Integer\)/) {
      sub(/IsPunctOrSymbolCP\(cp: Integer\)/, "IsPunctOrSymbolRef(cp: LongInt)", line);
      refhdr = 1;
    }
    print line > REF;
  }
  if (!refhdr) bad("could not rewrite the reference function's header");
  close(REF);

  # ---- 3b. emit the on-target probe's edge list ----
  # tests/psprobe.pas sweeps these on i8086 and compares the table against the
  # reference chain there. It uses the TRUE starts (page bias already applied),
  # so it is independent of how the table stores them - which is the point: the
  # probe must not reuse the encoding it is checking.
  # Edge probes only, not a full sweep: the exhaustive 1,114,112-code-point
  # differential runs natively (punct_test.pas). On a 4.77 MHz 8088 the reference
  # chain is 334 comparisons per code point, so a full sweep there is minutes;
  # start-1 / start / end / end+1 is where an off-by-one or a wrong page bias
  # can actually live, and it costs about a second.
  print "{ AUTO-GENERATED by tools/gen_punctsym.awk - DO NOT EDIT." > CASE;
  print "  One probe per range edge: start-1, start, end, end+1. These are the" > CASE;
  print "  only code points where an off-by-one or a wrong page bias can hide." > CASE;
  print "  Values are TRUE code points, page bias already applied, so the probe" > CASE;
  print "  does not depend on the storage encoding it is testing." > CASE;
  print "}" > CASE;
  print "const" > CASE;
  print "  PSCaseCount = " (mr * 4) ";" > CASE;
  printf "  PSCase: array[0..%d] of LongInt = (\n", mr * 4 - 1 > CASE;
  ln = ""; c = 0;
  for (i = 1; i <= mr; i++) {
    v1 = ms[i] - 1; v2 = ms[i]; v3 = me[i]; v4 = me[i] + 1;
    for (k = 1; k <= 4; k++) {
      if (k == 1) vv = v1; else if (k == 2) vv = v2;
      else if (k == 3) vv = v3; else vv = v4;
      piece = sprintf("%s%d", (c == 0 ? "    " : ", "), vv); c++;
      if (length(ln) + length(piece) > 76) { print ln > CASE; ln = "   " piece }
      else ln = ln piece;
    }
  }
  if (ln != "") print ln > CASE;
  print "    );" > CASE;
  close(CASE);

  # ---- 4. emit the new punctsym.inc ----
  print "(*!" > OUT;
  print " * punctsym.inc - Unicode whitespace + P/S categories for emphasis" > OUT;
  print " * flanking (cmark 0.31.2 src/utf8.c)." > OUT;
  print " *" > OUT;
  print " * AUTO-GENERATED - do not edit by hand." > OUT;
  print " * Generator: tools/gen_punctsym.awk (run it with LC_ALL=C)." > OUT;
  print " * Data lineage: the hand-transcribed comparison chain this file" > OUT;
  print " *   replaced, which was itself cmark_utf8proc_is_punctuation_or_symbol." > OUT;
  print " * FORMAT: v3 (sorted range table, page-biased Word starts)." > OUT;
  print " *   " mr " ranges covering " covered " code points (parsed " nr " from" > OUT;
  print " *   the source chain, " merged " adjacent pairs merged):" > OUT;
  print " *   " np0 " ranges in page 0, " np1 " in page 1." > OUT;
  print " *" > OUT;
  print " * WHY A TABLE AND NOT THE COMPARISON CHAIN IT REPLACED." > OUT;
  print " *   The old chain declared `cp: Integer`. On i8086 Integer is 16-bit" > OUT;
  print " *   SIGNED (max 32,767) but the constants here run to " maxcp ", so the" > OUT;
  print " *   compiler proved " dead " of the " nr " ranges unreachable and deleted them:" > OUT;
  print " *   emphasis flanking was wrong for every code point above U+7FFF on" > OUT;
  print " *   the target, and native tests could not see it because native" > OUT;
  print " *   Integer is 32-bit. Widening the parameter alone costs +9,120 B," > OUT;
  print " *   because it makes all of those comparisons live code again. A" > OUT;
  print " *   sorted range table buys the same correctness for ~2 KB of RODATA" > OUT;
  print " *   and one binary search, at ~35x fewer comparisons per call on a" > OUT;
  print " *   4.77 MHz 8088." > OUT;
  print " *" > OUT;
  print " * ARITHMETIC RULE: every comparison here is between SIGNED LongInt" > OUT;
  print " * values, and the range test is written `cp - s >= n` rather than" > OUT;
  print " * `cp > s + n - 1` so no intermediate can overflow. Do NOT introduce" > OUT;
  print " * LongWord here: signed/unsigned mixing inside an expression is" > OUT;
  print " * exactly the class of bug this file exists to fix. PSSymLen is a" > OUT;
  print " * Word only because 7 ranges exceed 255; it is widened into a LongInt" > OUT;
  print " * local before it is ever compared." > OUT;
  print " *" > OUT;
  print " * STARTS ARE PAGE-BIASED WORDS. PSSymStart holds a Word per range:" > OUT;
  print " * the true start for the first PSSymPageSplit entries, and" > OUT;
  print " * (true start - 65536) for the rest. The generator ASSERTS that no" > OUT;
  print " * range straddles U+10000 and that page 1 is a contiguous tail, so" > OUT;
  print " * one compare against PSSymPageSplit picks the right bias. The" > OUT;
  print " * reconstruction `if mid >= PSSymPageSplit then Inc(s, 65536)` must" > OUT;
  print " * stay - dropping it silently re-points every astral range at the" > OUT;
  print " * BMP. 65536 is a named LongInt constant, never a bare literal, for" > OUT;
  print " * the same 16-bit reason as above." > OUT;
  print " *" > OUT;
  print " * PROOF. After any regeneration run BOTH:" > OUT;
  print " *   tests/punct_test.pas  ref chain vs table, every cp U+0000..U+10FFFF" > OUT;
  print " *   tests/cm_test.pas     652 spec examples" > OUT;
  print " *!*)" > OUT;
  print "" > OUT;

  # IsSpaceCP is copied through untouched.
  for (i = 1; i <= nsp; i++) print space[i] > OUT;
  print "" > OUT;

  print "const" > OUT;
  print "  PSSymCount = " mr ";" > OUT;
  print "  PSSymPage0 = " np0 ";   { count of ranges whose start is below U+10000 }" > OUT;
  print "  PSSymPageBase: LongInt = 65536;  { U+10000, as a LONGINT on purpose }" > OUT;
  printf "  PSSymStart: array[0..%d] of Word = (\n", mr - 1 > OUT;
  emit_list_biased(ms, mr, psplit, OUT);
  print "    );" > OUT;
  printf "  PSSymLen: array[0..%d] of Word = (\n", mr - 1 > OUT;
  emit_len(ms, me, mr, OUT);
  print "    );" > OUT;
  print "" > OUT;

  print "function IsPunctOrSymbolCP(cp: LongInt): Boolean;" > OUT;
  print "var" > OUT;
  print "  lo, hi, mid: Integer;   { indices: PSSymCount is far below 32,767 }" > OUT;
  print "  s, n: LongInt;          { range start and length, both signed }" > OUT;
  print "begin" > OUT;
  print "  { ASCII is the overwhelming common case and stays a set test. }" > OUT;
  print "  if cp < 128 then" > OUT;
  print "  begin" > OUT;
  print "    Result := IsPunct(Chr(cp));" > OUT;
  print "    Exit;" > OUT;
  print "  end;" > OUT;
  print "  lo := 0;" > OUT;
  print "  hi := PSSymCount - 1;" > OUT;
  print "  while lo <= hi do" > OUT;
  print "  begin" > OUT;
  print "    mid := (lo + hi) shr 1;" > OUT;
  print "    s := PSSymStart[mid];        { Word -> LongInt widening }" > OUT;
  print "    if mid >= PSSymPage0 then" > OUT;
  print "      Inc(s, PSSymPageBase);     { stored bias: astral starts are }" > OUT;
  print "                                 { relative to U+10000, not 0 }" > OUT;
  print "    if cp < s then" > OUT;
  print "      hi := mid - 1" > OUT;
  print "    else" > OUT;
  print "    begin" > OUT;
  print "      n := PSSymLen[mid];     { Word -> LongInt widening; value <= 992 }" > OUT;
  print "      if cp - s >= n then     { cp >= s here, so this cannot go negative }" > OUT;
  print "        lo := mid + 1" > OUT;
  print "      else" > OUT;
  print "      begin" > OUT;
  print "        Result := True;" > OUT;
  print "        Exit;" > OUT;
  print "      end;" > OUT;
  print "    end;" > OUT;
  print "  end;" > OUT;
  print "  Result := False;" > OUT;
  print "end;" > OUT;
  close(OUT);

  printf "wrote %s and %s: %d ranges (%d merged from %d), %d code points, max constant %d, %d ranges above 32767\n",
         OUT, REF, mr, merged, nr, covered, maxcp, dead;
  if (FAILED) { print "GEN FAILED" > "/dev/stderr"; exit 1; }
}

# Comma-separated list of starts, wrapped, 4-space first indent. Each start is
# stored RELATIVE TO ITS PAGE: entries 1..psplit-1 are stored verbatim, entries
# psplit..n are stored as (start - 65536). The reader adds the page base back
# using PSSymPage0, so this is a pure storage encoding, not a change of value.
function emit_list_biased(a, n, sp, outf,   i, ln, piece, v) {
  ln = "";
  for (i = 1; i <= n; i++) {
    v = a[i];
    if (i >= sp) v = v - 65536;
    if (v < 0 || v > 65535) bad("biased start " i " (" v ") does not fit a Word");
    piece = sprintf("%s%d", (i == 1 ? "    " : ", "), v);
    if (length(ln) + length(piece) > 76) { print ln > outf; ln = "   " piece; }
    else ln = ln piece;
  }
  if (ln != "") print ln > outf;
}

# Same, but the value is the range LENGTH.
function emit_len(sa, ea, n, outf,   i, ln, piece) {
  ln = "";
  for (i = 1; i <= n; i++) {
    piece = sprintf("%s%d", (i == 1 ? "    " : ", "), ea[i] - sa[i] + 1);
    if (length(ln) + length(piece) > 76) { print ln > outf; ln = "   " piece; }
    else ln = ln piece;
  }
  if (ln != "") print ln > outf;
}
