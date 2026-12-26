# Screen goldens — the 50 reference states every change must reproduce byte-for-byte.

Each file is a raw 0xB800 text-mode page (4000 bytes, character and attribute
bytes interleaved) dumped from the DOS guest after a settle-until-stable poll.
Comparing them covers glyphs AND colour, which a screenshot does not.

Provenance: 48 of the 50 were last proved against the build-72 EXE (source
`34e42b2`) and re-passed unchanged on build 73 (`b6c91ca`). `rowgate_bs25.bin` and
`hl124_4wrapon.bin` were re-captured on 2026-12-25 against HEAD (MARKIT 260,892 B,
md5 `cbc29e6fbd`) — see the resolution below. Regenerate deliberately, never as a
side effect of a failing gate.

Reproduce: `tools/gates/run_gates.sh` — see tools/gates/README.md.

**Resolved (2026-12-25): `rowgate_bs25.bin` and `hl124_4wrapon.bin` were broken captures, not app
behaviour. Both have been re-captured, and both legs now refuse to record a page that did not come from a
completed edit. The matrix is 50 live checkpoints again.**

Both faults are the same one: **the leg injected keystrokes and dumped the screen without confirming they
arrived.** A key dropped by the 16-deep BIOS keyboard ring is never seen by the app, so the resulting page is
a perfectly legal screen *of a different edit* — and it settles, so a settle-until-stable poll cannot see
anything wrong with it.

* `rowgate bs25` — the leg sends 25 backspaces. Rebuilding the golden's page from `tests/fixtures/gate.md`
  plus the leg's own keystrokes leaves **31** characters where 25 backspaces leave 28, and the page's own
  status row agrees: `00001:062` where a full burst gives `00001:059`. **22 of 25 arrived.** The leg now waits
  for `00001:059` and exits 4 rather than dump. The replacement dump reproduced byte-identically
  (`e7d158be…`) across two independent boots.
* `hl124 4wrapon` — the golden's body is byte-identical to its own `3wrapoff` dump; the two differ by 7 cells
  and all 7 are the status bar's `Wrap off` text. So the wrap message had cleared while the body still held
  the wrap-off layout: the dump raced the second toggle. The leg used a fixed `sleep(2)` where `rowgate` uses
  a settle poll. It now settles until two reads agree, asserts the text area (rows 2–23, excluding the
  transient status message) is identical to the pre-toggle page, and asserts the indicator reads `Wrap on`.
  On HEAD that round-trip is exact: **0 bytes of the text area differ.**

Nothing else in the matrix was stale: a full run on HEAD with a freshly built disk and every dump deleted
first gives **48 pass / 2 fail, and the two failures are exactly these**.

| gate | bytes | md5 |
|---|---|---|
| fx2.bin | 4000 | `54f8dca204a9beb252b62532ddb81a55` |
| fx3.bin | 4000 | `b5cf6deb350142263bbf15bf8696eb2d` |
| hl124_1open.bin | 4000 | `f09d4d472c695378c087280d2b6343a9` |
| hl124_2enter.bin | 4000 | `359cd953dba1bf4962d530332d8303f5` |
| hl124_3wrapoff.bin | 4000 | `f725facba2c575b5e9a0a2a6e553fcda` |
| hl124_4wrapon.bin | 4000 | `7a55a02a3878120c44eed9e2f2172ece` |
| lptest.bin | 4000 | `486569a843cfa99e9040ac8159194bf7` |
| menugate_1bar.bin | 4000 | `be81280cd8aad5e54fd6f2d781deffe3` |
| menugate_2filewalk.bin | 4000 | `05fc3e188e6077d6d7eebcbd0b76b6ef` |
| menugate_3edit.bin | 4000 | `fc33700551106151bbb6edd212ca6ab4` |
| menugate_4closed.bin | 4000 | `7eb97cd2f51e16615c9455ad96f89202` |
| menugate_5wrapoff.bin | 4000 | `ce493e1e843633d9acaefe9da695e227` |
| menugate_6reopen.bin | 4000 | `24e9b6f4c6c4d929c9addc1a94513c5e` |
| menugate_7closed2.bin | 4000 | `3640f373304f24acf0730c3b07f517bd` |
| rowgate_bs25.bin | 4000 | `e7d158be4b725c1a5e81f79a35ef9ace` |
| rowgate_nav.bin | 4000 | `eafa08c50ebea171c212d4dc5c8c9d01` |
| rowgate_ovr8.bin | 4000 | `9ccc420dfcda91a7f03e39c9a74cfad1` |
| rowgate_type45.bin | 4000 | `fb9b94b299b3fb2a252f8841157e0aba` |
| scrgate_s0loaded.bin | 4000 | `5a81592c00f5e87f2e20839042d243a5` |
| scrgate_s10type6.bin | 4000 | `ca8f679a87c6feb9bea64fa0aa519f4b` |
| scrgate_s11l3bs4.bin | 4000 | `f2b2cd0e078a704c24346a6b7fb3e264` |
| scrgate_s12end.bin | 4000 | `59ff012770d33780da947984fbb7b4f8` |
| scrgate_s13type20.bin | 4000 | `6cc2efc57708fa3f019feba50cfa5e41` |
| scrgate_s14enter.bin | 4000 | `65de3839ba48f855799b606a1c243a33` |
| scrgate_s15type10.bin | 4000 | `cfc02f7686ea6d17bc40aa608dcd77e9` |
| scrgate_s16ins5.bin | 4000 | `cfc02f7686ea6d17bc40aa608dcd77e9` |
| scrgate_s17up5r30.bin | 4000 | `d7626a5d2da0225daa52ed5f48a8d3a8` |
| scrgate_s1down6.bin | 4000 | `acd9b8a8031eb8c4a1d1252121eaec89` |
| scrgate_s2right20.bin | 4000 | `34f525e0c8e56ae20cd5b63838453aae` |
| scrgate_s3type12.bin | 4000 | `18eff2a594bf1021f64906c425b95a86` |
| scrgate_s4bs13.bin | 4000 | `e379ec4c65cb481dbed090a810b08e3f` |
| scrgate_s5type8.bin | 4000 | `4a749c23897c80ac5aafcc4d81599fc0` |
| scrgate_s6home.bin | 4000 | `fb19358252b225b7771d930e8d8311ff` |
| scrgate_s7type5.bin | 4000 | `b532d56b285167f976e640d35034e45f` |
| scrgate_s8del5.bin | 4000 | `38071a78514310c0560bb703d7d3e68a` |
| scrgate_s9tab.bin | 4000 | `4f1fba0dc49f163688a79d7e6a4a5c40` |
| scrollgate_d15.bin | 4000 | `f331b32b96303e68ccf0264306e035ac` |
| scrollgate_d30.bin | 4000 | `c9e80372bb366dd923ea8cdb96007d01` |
| scrollgate_editjump.bin | 4000 | `41dbb78117991f1159f106252216898d` |
| scrollgate_editscroll.bin | 4000 | `1865199e0b89d787fb11a8f28010c00e` |
| scrollgate_pgdn.bin | 4000 | `df0a8ce0bc5176034db636d03050c35e` |
| scrollgate_pgup.bin | 4000 | `8c76f4dbcbdae3ad32d42351d7bbe272` |
| scrollgate_s0loaded.bin | 4000 | `f09d4d472c695378c087280d2b6343a9` |
| scrollgate_u15.bin | 4000 | `86a1f7ac385b85ed4d3621e0dd52cde5` |
| scrollgate_u30.bin | 4000 | `f09d4d472c695378c087280d2b6343a9` |
| spantest_s1plain39.bin | 4000 | `b81f323224eccc0c06a4f367b61f49a2` |
| spantest_s2inspan.bin | 4000 | `8559efc296a014e8a7ff18740a734e10` |
| spantest_s3byside.bin | 4000 | `fdb108e28095e6d166434501c3ec3955` |
| spantest_s4home0.bin | 4000 | `336a40b2f7ea38335ded9fc0b082efa4` |
| wrapgate.bin | 4000 | `697798008e9a19ce4f79455f934ec8d5` |
