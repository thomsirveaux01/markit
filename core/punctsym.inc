(*!
 * punctsym.inc - Unicode whitespace + P/S categories for emphasis
 * flanking (cmark 0.31.2 src/utf8.c).
 *
 * AUTO-GENERATED - do not edit by hand.
 * Generator: tools/gen_punctsym.awk (run it with LC_ALL=C).
 * Data lineage: the hand-transcribed comparison chain this file
 *   replaced, which was itself cmark_utf8proc_is_punctuation_or_symbol.
 * FORMAT: v2 (sorted range table). 334 ranges covering 8580 code points
 *   (parsed 334 from the source chain,  adjacent pairs merged).
 *
 * WHY A TABLE AND NOT THE COMPARISON CHAIN IT REPLACED.
 *   The old chain declared `cp: Integer`. On i8086 Integer is 16-bit
 *   SIGNED (max 32,767) but the constants here run to 129994, so the
 *   compiler proved 177 of the 334 ranges unreachable and deleted them:
 *   emphasis flanking was wrong for every code point above U+7FFF on
 *   the target, and native tests could not see it because native
 *   Integer is 32-bit. Widening the parameter alone costs +9,120 B,
 *   because it makes all of those comparisons live code again. A
 *   sorted range table buys the same correctness for ~2 KB of RODATA
 *   and one binary search, at ~35x fewer comparisons per call on a
 *   4.77 MHz 8088.
 *
 * ARITHMETIC RULE: every comparison here is between SIGNED LongInt
 * values, and the range test is written `cp - s >= n` rather than
 * `cp > s + n - 1` so no intermediate can overflow. Do NOT introduce
 * LongWord here: signed/unsigned mixing inside an expression is
 * exactly the class of bug this file exists to fix. PSSymLen is a
 * Word only because 7 ranges exceed 255; it is widened into a LongInt
 * local before it is ever compared.
 *
 * PROOF. After any regeneration run BOTH:
 *   tests/punct_test.pas  ref chain vs table, every cp U+0000..U+10FFFF
 *   tests/cm_test.pas     652 spec examples
 *!*)

function IsSpaceCP(cp: LongInt): Boolean;
begin
  { cmark_utf8proc_is_space: Zs class + LF, CR, TAB, FF }
  Result := (cp = 9) or (cp = 10) or (cp = 12) or (cp = 13) or (cp = 32) or
            (cp = 160) or (cp = 5760) or ((cp >= 8192) and (cp <= 8202)) or
            (cp = 8239) or (cp = 8287) or (cp = 12288);
end;

const
  PSSymCount = 334;
  PSSymStart: array[0..333] of LongInt = (
    161, 171, 174, 180, 182, 187, 191, 215, 247, 706, 722, 741, 749, 751
   , 885, 894, 900, 903, 1014, 1154, 1370, 1417, 1421, 1470, 1472, 1475
   , 1478, 1523, 1542, 1563, 1565, 1642, 1748, 1758, 1769, 1789, 1792, 2038
   , 2046, 2096, 2142, 2184, 2404, 2416, 2546, 2554, 2557, 2678, 2800, 2928
   , 3059, 3191, 3199, 3204, 3407, 3449, 3572, 3647, 3663, 3674, 3841, 3866
   , 3892, 3894, 3896, 3898, 3973, 4030, 4039, 4046, 4170, 4254, 4347, 4960
   , 5008, 5120, 5741, 5787, 5867, 5941, 6100, 6104, 6144, 6464, 6468, 6622
   , 6686, 6816, 6824, 7002, 7028, 7164, 7227, 7294, 7360, 7379, 8125, 8127
   , 8141, 8157, 8173, 8189, 8208, 8240, 8314, 8330, 8352, 8448, 8451, 8456
   , 8468, 8470, 8478, 8485, 8487, 8489, 8494, 8506, 8512, 8522, 8527, 8586
   , 8592, 9280, 9372, 9472, 10132, 11126, 11159, 11493, 11513, 11518, 11632
   , 11776, 11824, 11904, 11931, 12032, 12272, 12289, 12296, 12336, 12342
   , 12349, 12443, 12448, 12539, 12688, 12694, 12736, 12800, 12842, 12880
   , 12896, 12938, 12992, 19904, 42128, 42238, 42509, 42611, 42622, 42738
   , 42752, 42784, 42889, 43048, 43062, 43124, 43214, 43256, 43260, 43310
   , 43359, 43457, 43486, 43612, 43639, 43742, 43760, 43867, 43882, 44011
   , 64297, 64434, 64830, 64975, 65020, 65040, 65072, 65108, 65128, 65281
   , 65306, 65339, 65371, 65504, 65512, 65532, 65792, 65847, 65913, 65932
   , 65936, 65952, 66000, 66463, 66512, 66927, 67671, 67703, 67871, 67903
   , 68176, 68223, 68296, 68336, 68409, 68505, 69293, 69461, 69510, 69703
   , 69819, 69822, 69952, 70004, 70085, 70093, 70107, 70109, 70200, 70313
   , 70731, 70746, 70749, 70854, 71105, 71233, 71264, 71353, 71484, 71739
   , 72004, 72162, 72255, 72346, 72350, 72448, 72769, 72816, 73463, 73539
   , 73685, 73727, 74864, 77809, 92782, 92917, 92983, 92996, 93847, 94178
   , 113820, 113823, 118608, 118784, 119040, 119081, 119146, 119171, 119180
   , 119214, 119296, 119365, 119552, 120513, 120539, 120571, 120597, 120629
   , 120655, 120687, 120713, 120745, 120771, 120832, 121399, 121453, 121462
   , 121477, 123215, 123647, 125278, 126124, 126128, 126254, 126704, 126976
   , 127024, 127136, 127153, 127169, 127185, 127245, 127462, 127504, 127552
   , 127568, 127584, 127744, 128732, 128752, 128768, 128891, 128992, 129008
   , 129024, 129040, 129104, 129120, 129168, 129200, 129280, 129632, 129648
   , 129664, 129680, 129727, 129742, 129760, 129776, 129792, 129940
    );
  PSSymLen: array[0..333] of Word = (
    9, 2, 4, 1, 3, 1, 1, 1, 1, 4, 14, 7, 1, 17, 1, 1, 2, 1, 1, 1, 6, 2, 3, 1
   , 1, 1, 1, 2, 10, 1, 3, 4, 1, 1, 1, 2, 14, 4, 2, 15, 1, 1, 2, 1, 2, 2, 1
   , 1, 2, 1, 8, 1, 1, 1, 1, 1, 1, 1, 1, 2, 23, 6, 1, 1, 1, 4, 1, 8, 6, 13
   , 6, 2, 1, 9, 10, 1, 2, 2, 3, 2, 3, 4, 11, 1, 2, 34, 2, 7, 6, 17, 11, 4
   , 5, 2, 8, 1, 1, 3, 3, 3, 3, 2, 24, 47, 5, 5, 33, 2, 4, 2, 1, 3, 6, 1, 1
   , 1, 1, 2, 5, 4, 1, 2, 663, 11, 78, 630, 992, 32, 105, 6, 4, 2, 1, 47, 46
   , 26, 89, 214, 12, 4, 25, 1, 2, 3, 2, 1, 1, 2, 10, 36, 31, 30, 1, 32, 39
   , 320, 64, 55, 2, 3, 1, 1, 6, 23, 2, 2, 4, 4, 4, 2, 3, 1, 2, 1, 13, 2, 4
   , 3, 2, 2, 1, 2, 1, 1, 17, 18, 1, 4, 10, 35, 19, 4, 15, 7, 6, 11, 7, 7, 2
   , 3, 9, 17, 3, 13, 1, 45, 1, 1, 1, 1, 2, 1, 1, 9, 1, 1, 7, 7, 4, 1, 5, 4
   , 7, 2, 4, 4, 2, 4, 1, 1, 3, 6, 1, 5, 2, 1, 1, 23, 3, 13, 1, 4, 1, 3, 1
   , 8, 3, 5, 10, 5, 2, 2, 13, 29, 1, 5, 2, 2, 1, 9, 2, 4, 1, 1, 1, 116, 246
   , 39, 60, 3, 2, 30, 61, 66, 1, 87, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 512, 4
   , 8, 14, 7, 1, 1, 2, 1, 1, 1, 2, 44, 100, 15, 15, 15, 37, 161, 29, 44, 9
   , 2, 6, 984, 17, 13, 119, 95, 12, 1, 12, 56, 10, 40, 30, 2, 340, 14, 13
   , 9, 46, 7, 14, 9, 9, 147, 55
    );

function IsPunctOrSymbolCP(cp: LongInt): Boolean;
var
  lo, hi, mid: Integer;   { indices: PSSymCount is far below 32,767 }
  s, n: LongInt;          { range start and length, both signed }
begin
  { ASCII is the overwhelming common case and stays a set test. }
  if cp < 128 then
  begin
    Result := IsPunct(Chr(cp));
    Exit;
  end;
  lo := 0;
  hi := PSSymCount - 1;
  while lo <= hi do
  begin
    mid := (lo + hi) shr 1;
    s := PSSymStart[mid];
    if cp < s then
      hi := mid - 1
    else
    begin
      n := PSSymLen[mid];     { Word -> LongInt widening; value <= 992 }
      if cp - s >= n then     { cp >= s here, so this cannot go negative }
        lo := mid + 1
      else
      begin
        Result := True;
        Exit;
      end;
    end;
  end;
  Result := False;
end;
