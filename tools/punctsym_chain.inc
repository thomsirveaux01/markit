{
===========================================================================
 FROZEN INPUT DATA - DO NOT EDIT, DO NOT REGENERATE.
===========================================================================
 The ORIGINAL hand-transcribed Unicode P/S predicate, verbatim, as it stood
 in core/punctsym.inc before the sorted-range-table rewrite (commit bfb9635).
 Lineage: cmark 0.31.2 src/utf8.c, cmark_utf8proc_is_punctuation_or_symbol.

 This file is the INPUT to tools/gen_punctsym.awk and the ground truth behind
 tests/punctsym_ref.inc. It is kept unchanged on purpose:

   - core/punctsym.inc is now GENERATED output, not a valid input, so a
     regeneration can never read back a table it previously wrote.
   - Editing this chain to agree with the generated table would make the
     differential test compare the table with itself, which proves nothing.
     The whole value of tests/punct_test.pas is that its two sides have
     INDEPENDENT provenance.

 NOTE THE PARAMETER TYPE: cp: Integer is the ORIGINAL, BUGGY declaration and
 is left wrong here deliberately - this file records what was transcribed,
 and the generator widens it to LongInt when it writes the reference chain.
 On i8086 Integer is 16-bit signed, which is the bug this whole apparatus
 exists to prove was fixed (rules.md, BUG N1).
===========================================================================
}

{ Unicode whitespace + P/S category for emphasis flanking (cmark 0.31.2 utf8.c). }

function IsSpaceCP(cp: LongInt): Boolean;
begin
  { cmark_utf8proc_is_space: Zs class + LF, CR, TAB, FF }
  Result := (cp = 9) or (cp = 10) or (cp = 12) or (cp = 13) or (cp = 32) or
            (cp = 160) or (cp = 5760) or ((cp >= 8192) and (cp <= 8202)) or
            (cp = 8239) or (cp = 8287) or (cp = 12288);
end;

function IsPunctOrSymbolCP(cp: Integer): Boolean;
begin
  { cmark_utf8proc_is_punctuation_or_symbol: Unicode P or S classes }
  if cp < 128 then
    Result := IsPunct(Chr(cp))
  else
    Result :=
      (cp > 128) and (((cp >= 161) and (cp <= 169)) or ((cp >= 171) and (cp <= 172)) or
      ((cp >= 174) and (cp <= 177)) or ((cp = 180)) or ((cp >= 182) and (cp <= 184)) or ((cp = 187)) or
      ((cp = 191)) or ((cp = 215)) or ((cp = 247)) or ((cp >= 706) and (cp <= 709)) or
      ((cp >= 722) and (cp <= 735)) or ((cp >= 741) and (cp <= 747)) or ((cp = 749)) or
      ((cp >= 751) and (cp <= 767)) or ((cp = 885)) or ((cp = 894)) or ((cp >= 900) and (cp <= 901)) or
      ((cp = 903)) or ((cp = 1014)) or ((cp = 1154)) or ((cp >= 1370) and (cp <= 1375)) or
      ((cp >= 1417) and (cp <= 1418)) or ((cp >= 1421) and (cp <= 1423)) or ((cp = 1470)) or ((cp = 1472)) or
      ((cp = 1475)) or ((cp = 1478)) or ((cp >= 1523) and (cp <= 1524)) or ((cp >= 1542) and (cp <= 1551)) or
      ((cp = 1563)) or ((cp >= 1565) and (cp <= 1567)) or ((cp >= 1642) and (cp <= 1645)) or ((cp = 1748)) or
      ((cp = 1758)) or ((cp = 1769)) or ((cp >= 1789) and (cp <= 1790)) or ((cp >= 1792) and (cp <= 1805)) or
      ((cp >= 2038) and (cp <= 2041)) or ((cp >= 2046) and (cp <= 2047)) or
      ((cp >= 2096) and (cp <= 2110)) or ((cp = 2142)) or ((cp = 2184)) or ((cp >= 2404) and (cp <= 2405)) or
      ((cp = 2416)) or ((cp >= 2546) and (cp <= 2547)) or ((cp >= 2554) and (cp <= 2555)) or ((cp = 2557)) or
      ((cp = 2678)) or ((cp >= 2800) and (cp <= 2801)) or ((cp = 2928)) or ((cp >= 3059) and (cp <= 3066)) or
      ((cp = 3191)) or ((cp = 3199)) or ((cp = 3204)) or ((cp = 3407)) or ((cp = 3449)) or ((cp = 3572)) or
      ((cp = 3647)) or ((cp = 3663)) or ((cp >= 3674) and (cp <= 3675)) or ((cp >= 3841) and (cp <= 3863)) or
      ((cp >= 3866) and (cp <= 3871)) or ((cp = 3892)) or ((cp = 3894)) or ((cp = 3896)) or
      ((cp >= 3898) and (cp <= 3901)) or ((cp = 3973)) or ((cp >= 4030) and (cp <= 4037)) or
      ((cp >= 4039) and (cp <= 4044)) or ((cp >= 4046) and (cp <= 4058)) or
      ((cp >= 4170) and (cp <= 4175)) or ((cp >= 4254) and (cp <= 4255)) or ((cp = 4347)) or
      ((cp >= 4960) and (cp <= 4968)) or ((cp >= 5008) and (cp <= 5017)) or ((cp = 5120)) or
      ((cp >= 5741) and (cp <= 5742)) or ((cp >= 5787) and (cp <= 5788)) or
      ((cp >= 5867) and (cp <= 5869)) or ((cp >= 5941) and (cp <= 5942)) or
      ((cp >= 6100) and (cp <= 6102)) or ((cp >= 6104) and (cp <= 6107)) or
      ((cp >= 6144) and (cp <= 6154)) or ((cp = 6464)) or ((cp >= 6468) and (cp <= 6469)) or
      ((cp >= 6622) and (cp <= 6655)) or ((cp >= 6686) and (cp <= 6687)) or
      ((cp >= 6816) and (cp <= 6822)) or ((cp >= 6824) and (cp <= 6829)) or
      ((cp >= 7002) and (cp <= 7018)) or ((cp >= 7028) and (cp <= 7038)) or
      ((cp >= 7164) and (cp <= 7167)) or ((cp >= 7227) and (cp <= 7231)) or
      ((cp >= 7294) and (cp <= 7295)) or ((cp >= 7360) and (cp <= 7367)) or ((cp = 7379)) or ((cp = 8125)) or
      ((cp >= 8127) and (cp <= 8129)) or ((cp >= 8141) and (cp <= 8143)) or
      ((cp >= 8157) and (cp <= 8159)) or ((cp >= 8173) and (cp <= 8175)) or
      ((cp >= 8189) and (cp <= 8190)) or ((cp >= 8208) and (cp <= 8231)) or
      ((cp >= 8240) and (cp <= 8286)) or ((cp >= 8314) and (cp <= 8318)) or
      ((cp >= 8330) and (cp <= 8334)) or ((cp >= 8352) and (cp <= 8384)) or
      ((cp >= 8448) and (cp <= 8449)) or ((cp >= 8451) and (cp <= 8454)) or
      ((cp >= 8456) and (cp <= 8457)) or ((cp = 8468)) or ((cp >= 8470) and (cp <= 8472)) or
      ((cp >= 8478) and (cp <= 8483)) or ((cp = 8485)) or ((cp = 8487)) or ((cp = 8489)) or ((cp = 8494)) or
      ((cp >= 8506) and (cp <= 8507)) or ((cp >= 8512) and (cp <= 8516)) or
      ((cp >= 8522) and (cp <= 8525)) or ((cp = 8527)) or ((cp >= 8586) and (cp <= 8587)) or
      ((cp >= 8592) and (cp <= 9254)) or ((cp >= 9280) and (cp <= 9290)) or
      ((cp >= 9372) and (cp <= 9449)) or ((cp >= 9472) and (cp <= 10101)) or
      ((cp >= 10132) and (cp <= 11123)) or ((cp >= 11126) and (cp <= 11157)) or
      ((cp >= 11159) and (cp <= 11263)) or ((cp >= 11493) and (cp <= 11498)) or
      ((cp >= 11513) and (cp <= 11516)) or ((cp >= 11518) and (cp <= 11519)) or ((cp = 11632)) or
      ((cp >= 11776) and (cp <= 11822)) or ((cp >= 11824) and (cp <= 11869)) or
      ((cp >= 11904) and (cp <= 11929)) or ((cp >= 11931) and (cp <= 12019)) or
      ((cp >= 12032) and (cp <= 12245)) or ((cp >= 12272) and (cp <= 12283)) or
      ((cp >= 12289) and (cp <= 12292)) or ((cp >= 12296) and (cp <= 12320)) or ((cp = 12336)) or
      ((cp >= 12342) and (cp <= 12343)) or ((cp >= 12349) and (cp <= 12351)) or
      ((cp >= 12443) and (cp <= 12444)) or ((cp = 12448)) or ((cp = 12539)) or
      ((cp >= 12688) and (cp <= 12689)) or ((cp >= 12694) and (cp <= 12703)) or
      ((cp >= 12736) and (cp <= 12771)) or ((cp >= 12800) and (cp <= 12830)) or
      ((cp >= 12842) and (cp <= 12871)) or ((cp = 12880)) or ((cp >= 12896) and (cp <= 12927)) or
      ((cp >= 12938) and (cp <= 12976)) or ((cp >= 12992) and (cp <= 13311)) or
      ((cp >= 19904) and (cp <= 19967)) or ((cp >= 42128) and (cp <= 42182)) or
      ((cp >= 42238) and (cp <= 42239)) or ((cp >= 42509) and (cp <= 42511)) or ((cp = 42611)) or
      ((cp = 42622)) or ((cp >= 42738) and (cp <= 42743)) or ((cp >= 42752) and (cp <= 42774)) or
      ((cp >= 42784) and (cp <= 42785)) or ((cp >= 42889) and (cp <= 42890)) or
      ((cp >= 43048) and (cp <= 43051)) or ((cp >= 43062) and (cp <= 43065)) or
      ((cp >= 43124) and (cp <= 43127)) or ((cp >= 43214) and (cp <= 43215)) or
      ((cp >= 43256) and (cp <= 43258)) or ((cp = 43260)) or ((cp >= 43310) and (cp <= 43311)) or
      ((cp = 43359)) or ((cp >= 43457) and (cp <= 43469)) or ((cp >= 43486) and (cp <= 43487)) or
      ((cp >= 43612) and (cp <= 43615)) or ((cp >= 43639) and (cp <= 43641)) or
      ((cp >= 43742) and (cp <= 43743)) or ((cp >= 43760) and (cp <= 43761)) or ((cp = 43867)) or
      ((cp >= 43882) and (cp <= 43883)) or ((cp = 44011)) or ((cp = 64297)) or
      ((cp >= 64434) and (cp <= 64450)) or ((cp >= 64830) and (cp <= 64847)) or ((cp = 64975)) or
      ((cp >= 65020) and (cp <= 65023)) or ((cp >= 65040) and (cp <= 65049)) or
      ((cp >= 65072) and (cp <= 65106)) or ((cp >= 65108) and (cp <= 65126)) or
      ((cp >= 65128) and (cp <= 65131)) or ((cp >= 65281) and (cp <= 65295)) or
      ((cp >= 65306) and (cp <= 65312)) or ((cp >= 65339) and (cp <= 65344)) or
      ((cp >= 65371) and (cp <= 65381)) or ((cp >= 65504) and (cp <= 65510)) or
      ((cp >= 65512) and (cp <= 65518)) or ((cp >= 65532) and (cp <= 65533)) or
      ((cp >= 65792) and (cp <= 65794)) or ((cp >= 65847) and (cp <= 65855)) or
      ((cp >= 65913) and (cp <= 65929)) or ((cp >= 65932) and (cp <= 65934)) or
      ((cp >= 65936) and (cp <= 65948)) or ((cp = 65952)) or ((cp >= 66000) and (cp <= 66044)) or
      ((cp = 66463)) or ((cp = 66512)) or ((cp = 66927)) or ((cp = 67671)) or
      ((cp >= 67703) and (cp <= 67704)) or ((cp = 67871)) or ((cp = 67903)) or
      ((cp >= 68176) and (cp <= 68184)) or ((cp = 68223)) or ((cp = 68296)) or
      ((cp >= 68336) and (cp <= 68342)) or ((cp >= 68409) and (cp <= 68415)) or
      ((cp >= 68505) and (cp <= 68508)) or ((cp = 69293)) or ((cp >= 69461) and (cp <= 69465)) or
      ((cp >= 69510) and (cp <= 69513)) or ((cp >= 69703) and (cp <= 69709)) or
      ((cp >= 69819) and (cp <= 69820)) or ((cp >= 69822) and (cp <= 69825)) or
      ((cp >= 69952) and (cp <= 69955)) or ((cp >= 70004) and (cp <= 70005)) or
      ((cp >= 70085) and (cp <= 70088)) or ((cp = 70093)) or ((cp = 70107)) or
      ((cp >= 70109) and (cp <= 70111)) or ((cp >= 70200) and (cp <= 70205)) or ((cp = 70313)) or
      ((cp >= 70731) and (cp <= 70735)) or ((cp >= 70746) and (cp <= 70747)) or ((cp = 70749)) or
      ((cp = 70854)) or ((cp >= 71105) and (cp <= 71127)) or ((cp >= 71233) and (cp <= 71235)) or
      ((cp >= 71264) and (cp <= 71276)) or ((cp = 71353)) or ((cp >= 71484) and (cp <= 71487)) or
      ((cp = 71739)) or ((cp >= 72004) and (cp <= 72006)) or ((cp = 72162)) or
      ((cp >= 72255) and (cp <= 72262)) or ((cp >= 72346) and (cp <= 72348)) or
      ((cp >= 72350) and (cp <= 72354)) or ((cp >= 72448) and (cp <= 72457)) or
      ((cp >= 72769) and (cp <= 72773)) or ((cp >= 72816) and (cp <= 72817)) or
      ((cp >= 73463) and (cp <= 73464)) or ((cp >= 73539) and (cp <= 73551)) or
      ((cp >= 73685) and (cp <= 73713)) or ((cp = 73727)) or ((cp >= 74864) and (cp <= 74868)) or
      ((cp >= 77809) and (cp <= 77810)) or ((cp >= 92782) and (cp <= 92783)) or ((cp = 92917)) or
      ((cp >= 92983) and (cp <= 92991)) or ((cp >= 92996) and (cp <= 92997)) or
      ((cp >= 93847) and (cp <= 93850)) or ((cp = 94178)) or ((cp = 113820)) or ((cp = 113823)) or
      ((cp >= 118608) and (cp <= 118723)) or ((cp >= 118784) and (cp <= 119029)) or
      ((cp >= 119040) and (cp <= 119078)) or ((cp >= 119081) and (cp <= 119140)) or
      ((cp >= 119146) and (cp <= 119148)) or ((cp >= 119171) and (cp <= 119172)) or
      ((cp >= 119180) and (cp <= 119209)) or ((cp >= 119214) and (cp <= 119274)) or
      ((cp >= 119296) and (cp <= 119361)) or ((cp = 119365)) or ((cp >= 119552) and (cp <= 119638)) or
      ((cp = 120513)) or ((cp = 120539)) or ((cp = 120571)) or ((cp = 120597)) or ((cp = 120629)) or
      ((cp = 120655)) or ((cp = 120687)) or ((cp = 120713)) or ((cp = 120745)) or ((cp = 120771)) or
      ((cp >= 120832) and (cp <= 121343)) or ((cp >= 121399) and (cp <= 121402)) or
      ((cp >= 121453) and (cp <= 121460)) or ((cp >= 121462) and (cp <= 121475)) or
      ((cp >= 121477) and (cp <= 121483)) or ((cp = 123215)) or ((cp = 123647)) or
      ((cp >= 125278) and (cp <= 125279)) or ((cp = 126124)) or ((cp = 126128)) or ((cp = 126254)) or
      ((cp >= 126704) and (cp <= 126705)) or ((cp >= 126976) and (cp <= 127019)) or
      ((cp >= 127024) and (cp <= 127123)) or ((cp >= 127136) and (cp <= 127150)) or
      ((cp >= 127153) and (cp <= 127167)) or ((cp >= 127169) and (cp <= 127183)) or
      ((cp >= 127185) and (cp <= 127221)) or ((cp >= 127245) and (cp <= 127405)) or
      ((cp >= 127462) and (cp <= 127490)) or ((cp >= 127504) and (cp <= 127547)) or
      ((cp >= 127552) and (cp <= 127560)) or ((cp >= 127568) and (cp <= 127569)) or
      ((cp >= 127584) and (cp <= 127589)) or ((cp >= 127744) and (cp <= 128727)) or
      ((cp >= 128732) and (cp <= 128748)) or ((cp >= 128752) and (cp <= 128764)) or
      ((cp >= 128768) and (cp <= 128886)) or ((cp >= 128891) and (cp <= 128985)) or
      ((cp >= 128992) and (cp <= 129003)) or ((cp = 129008)) or ((cp >= 129024) and (cp <= 129035)) or
      ((cp >= 129040) and (cp <= 129095)) or ((cp >= 129104) and (cp <= 129113)) or
      ((cp >= 129120) and (cp <= 129159)) or ((cp >= 129168) and (cp <= 129197)) or
      ((cp >= 129200) and (cp <= 129201)) or ((cp >= 129280) and (cp <= 129619)) or
      ((cp >= 129632) and (cp <= 129645)) or ((cp >= 129648) and (cp <= 129660)) or
      ((cp >= 129664) and (cp <= 129672)) or ((cp >= 129680) and (cp <= 129725)) or
      ((cp >= 129727) and (cp <= 129733)) or ((cp >= 129742) and (cp <= 129755)) or
      ((cp >= 129760) and (cp <= 129768)) or ((cp >= 129776) and (cp <= 129784)) or
      ((cp >= 129792) and (cp <= 129938)) or ((cp >= 129940) and (cp <= 129994)));
end;