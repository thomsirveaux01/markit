#!/usr/bin/env python3
"""tools/gen_casefold.py - regenerate core/casefold.inc as a RANGE table.

    python3 tools/gen_casefold.py core/casefold.inc > /tmp/casefold.new.inc

Reads the CURRENT (v1) casefold.inc - CFTable (one packed LongWord per code
point that folds) plus CFRepl (its UTF-8 replacement bytes) - and re-emits the
same data as 302 records: maximal arithmetic runs plus exceptions. It is a
one-way migration: v2 is the format from here on, and v2 files are recognised
by their FORMAT marker and re-emitted unchanged in shape.

WHY: 1,559 packed LongWords + 4,658 replacement bytes = 11,622 bytes of DGROUP
and file. But 1,455 of those 1,559 entries are single-code-point folds whose
replacement is a constant offset from the code point, and they come in long
runs - U+1E900..U+1E921 is 34 consecutive entries with delta +34. A run costs
ONE record (8 bytes) instead of one word per code point plus its replacement
bytes, so the table becomes 302*8 + 471 = 2,887 bytes.

THE BUG THIS FORMAT MUST NOT REPEAT: the first attempt at this used a 16-bit
element type for the records, so every endpoint above U+FFFF silently wrapped -
16 "range check error while evaluating constants" in the generated .inc, and
case folding wrong for 307 astral entries. The proof that had been run was
NATIVE, where the constants fit in 32 bits, so it passed. Therefore:
  * every record is ONE LongWord, emitted as $XXXXXXXX hex, so no constant can
    be negative and none can exceed $FFFFFFFF - both asserted below;
  * the equivalence proof here runs over U+0000..U+1FFFF, which covers every
    code point the runtime looks up (CaseFold copies >= U+20000 through), and
    compares the NEW table against the OLD one entry for entry, including the
    "no fold" answer;
  * the i8086 build log must be checked for range-check messages anyway - a
    clean native proof is not sufficient, as it was exactly the native proof
    that was clean while the DOS table was wrong.

RECORD FORMAT (one LongWord, plus a parallel LongWord of its first code point):
  bit 31      1 = exception (a multi-code-point fold, or a single one that will
              not join a run): bits 0..23 = byte offset into CFRepl,
                                 bits 24..27 = byte count (1..15)
              0 = arithmetic run: bits 0..8  = count-1 (1..512 code points),
                                  bit 9      = stride (0 = +1, 1 = +2),
                                  bits 10..26 = delta + 65536 (17 bits, so the
                                                delta fits -65536..+65535)
  A run covers start + stride*k for k in 0..count-1, each folding to cp + delta.
  The runtime binary-searches CFStart for the LAST record starting at or below
  the key and then asks that one record whether it covers the key.
"""
import re
import sys

MAXCP = 0x1FFFF          # CaseFold looks up nothing at or above U+20000


def parse_v1(text):
    """-> list of (codepoint, replacement bytes), in code point order."""
    def grab(name):
        m = re.search(name + r':\s*array\[0\.\.\d+\]\s*of\s+\w+\s*=\s*\((.*?)\);',
                      text, re.S)
        if not m:
            sys.exit('gen_casefold: %s not found' % name)
        return [int(x, 16) for x in re.findall(r'\$([0-9A-Fa-f]+)', m.group(1))]
    tbl, rep = grab('CFTable'), grab('CFRepl')
    out = []
    for x in tbl:
        cp = x & 0x1FFFF
        idx = ((x >> 17) & 0xFFF) * 2
        sz = x >> 29
        if sz < 1 or idx + sz > len(rep):
            sys.exit('gen_casefold: bad entry field for cp U+%04X' % cp)
        out.append((cp, bytes(rep[idx:idx + sz])))
    return out


def decode_cps(b):
    out, i = [], 0
    while i < len(b):
        c = b[i]
        if c < 0x80:
            out.append(c); i += 1
        elif c < 0xE0:
            out.append(((c & 0x1F) << 6) | (b[i + 1] & 0x3F)); i += 2
        elif c < 0xF0:
            out.append(((c & 0xF) << 12) | ((b[i + 1] & 0x3F) << 6) | (b[i + 2] & 0x3F)); i += 3
        else:
            out.append(((c & 7) << 18) | ((b[i + 1] & 0x3F) << 12) |
                       ((b[i + 2] & 0x3F) << 6) | (b[i + 3] & 0x3F)); i += 4
    return out


def build(entries):
    """-> (records[(start, info)], repl bytes). records sorted by start."""
    single = [(cp, cps[0]) for cp, cps in ((c, decode_cps(b)) for c, b in entries)
              if len(cps) == 1]
    multi = [(cp, b) for cp, cps, b in
             ((c, decode_cps(b), b) for c, b in entries) if len(cps) != 1]
    recs, repl, off = [], bytearray(), 0

    def add_exc(cp, byt):
        nonlocal off
        if len(byt) < 1 or len(byt) > 15:
            sys.exit('gen_casefold: replacement of %d bytes for U+%04X does not '
                     'fit the 4-bit length field' % (len(byt), cp))
        if off + len(byt) > 0xFFFFFF:
            sys.exit('gen_casefold: CFRepl offset exceeds 24 bits')
        repl.extend(byt)
        recs.append((cp, 0x80000000 | (len(byt) << 24) | off))
        off += len(byt)

    i = 0
    while i < len(single):
        cp0, rp0 = single[i]
        stride = (single[i + 1][0] - cp0) if i + 1 < len(single) else 1
        if stride not in (1, 2):
            stride = 1
        delta = rp0 - cp0
        j = i + 1
        while j < len(single) and (j - i) < 512:
            if single[j][0] - single[j - 1][0] != stride:
                break
            if single[j][1] - single[j][0] != delta:
                break
            j += 1
        count = j - i
        if -65536 <= delta <= 65535 and 1 <= count <= 512:
            info = ((count - 1) << 0) | ((stride - 1) << 9) | ((delta + 65536) << 10)
            recs.append((cp0, info))
        else:
            for k in range(i, j):
                c, r = single[k]
                add_exc(c, chr(r).encode('utf-8'))
        i = j
    for cp, byt in multi:
        add_exc(cp, byt)
    recs.sort()
    return recs, bytes(repl)


def new_lookup(recs, repl, cp):
    """What the runtime will answer for code point cp: bytes, or None."""
    lo, hi, hit = 0, len(recs) - 1, -1
    while lo <= hi:
        mid = (lo + hi) // 2
        if recs[mid][0] <= cp:
            hit = mid; lo = mid + 1
        else:
            hi = mid - 1
    if hit < 0:
        return None
    start, info = recs[hit]
    if info & 0x80000000:
        if cp != start:
            return None
        n, o = (info >> 24) & 15, info & 0xFFFFFF
        return repl[o:o + n]
    count = (info & 0x1FF) + 1
    stride = 2 if (info >> 9) & 1 else 1
    d = cp - start
    if stride == 2 and (d & 1):
        return None
    if d // stride >= count:
        return None
    return chr(cp + (((info >> 10) & 0x1FFFF) - 65536)).encode('utf-8')


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    text = open(sys.argv[1], encoding='utf-8').read()
    if 'FORMAT: v2' in text:
        sys.exit('gen_casefold: this file is already the v2 range format; the v1 '
                 'source is in git (commit before the migration)')
    entries = parse_v1(text)

    # ---- assertions on the input, before anything is derived from it
    if len(entries) < 2:
        sys.exit('gen_casefold: no entries')
    for i, (cp, b) in enumerate(entries):
        if cp > MAXCP:
            sys.exit('gen_casefold: entry U+%X above the lookup range' % cp)
        if i and cp <= entries[i - 1][0]:
            sys.exit('gen_casefold: entries not sorted at U+%X' % cp)
        if not b:
            sys.exit('gen_casefold: empty replacement at U+%X' % cp)

    recs, repl = build(entries)

    # ---- every emitted constant must fit the type it is emitted as
    for start, info in recs:
        if not (0 <= start <= 0xFFFFFFFF):
            sys.exit('gen_casefold: CFStart U+%X does not fit LongWord' % start)
        if not (0 <= info <= 0xFFFFFFFF):
            sys.exit('gen_casefold: CFInfo $%X does not fit LongWord' % info)
        if not (info & 0x80000000):
            d = ((info >> 10) & 0x1FFFF) - 65536
            cnt = (info & 0x1FF) + 1
            st = 2 if (info >> 9) & 1 else 1
            if start + st * (cnt - 1) > MAXCP:
                sys.exit('gen_casefold: run at U+%X runs past the lookup range' % start)

    # ---- exhaustive equivalence over the whole range the runtime consults
    oldmap = dict(entries)
    bad = 0
    for cp in range(MAXCP + 1):
        o = oldmap.get(cp)
        n = new_lookup(recs, repl, cp)
        if o != n:
            bad += 1
            if bad <= 10:
                sys.stderr.write('MISMATCH U+%04X old=%s new=%s\n' %
                                 (cp, o and o.hex(), n and n.hex()))
    if bad:
        sys.exit('gen_casefold: %d code points differ - NOT emitting' % bad)

    # ---- emit
    w = sys.stdout.write
    w('(*!\n')
    w(' * casefold.inc - UAX#15 full case folding, as used by NormalizeLabel.\n')
    w(' *\n')
    w(' * AUTO-GENERATED - do not edit by hand.\n')
    w(' * Generator: tools/gen_casefold.py. Data lineage: cmark 0.31.2 src/case_fold.inc.\n')
    w(' * FORMAT: v2 (range table). %d records = %d runs + %d exceptions, %d CFRepl\n' %
      (len(recs), sum(1 for _, i in recs if not (i & 0x80000000)),
       sum(1 for _, i in recs if i & 0x80000000), len(repl)))
    w(' * bytes. Replaces a 1,559-entry per-code-point table plus 4,658 replacement bytes\n')
    w(' * (11,622 B) with %d B. The generator PROVES the two tables agree for every code\n' % (len(recs) * 8 + len(repl)))
    w(' * point U+0000..U+1FFFF before writing this file, and asserts every constant fits\n')
    w(' * the LongWord it is declared as - see the header of tools/gen_casefold.py for the\n')
    w(' * 16-bit-wrap bug that this file must never bring back.\n')
    w(' *\n')
    w(' * CFStart[i] is the first code point of record i; CFInfo[i] describes it:\n')
    w(' *   bit 31 = 1  exception: bits 0..23 byte offset into CFRepl, bits 24..27 length\n')
    w(' *   bit 31 = 0  run: bits 0..8 count-1, bit 9 stride (0=+1, 1=+2),\n')
    w(' *                          bits 10..26 delta+65536; covers start+stride*k for\n')
    w(' *                          k in 0..count-1, each folding to cp+delta\n')
    w(' * Records are sorted by CFStart and their covered sets are disjoint.\n')
    w(' *!*)\n')
    w('const\n')
    w('  CFRecCount = %d;\n' % len(recs))
    w('  CFReplCount = %d;\n' % len(repl))
    w('  CFStart: array[0..%d] of LongWord = (\n' % (len(recs) - 1))
    for i in range(0, len(recs), 6):
        row = ', '.join('$%08X' % s for s, _ in recs[i:i + 6])
        w('    %s%s\n' % (row, ',' if i + 6 < len(recs) else ''))
    w('  );\n')
    w('  CFInfo: array[0..%d] of LongWord = (\n' % (len(recs) - 1))
    for i in range(0, len(recs), 6):
        row = ', '.join('$%08X' % x for _, x in recs[i:i + 6])
        w('    %s%s\n' % (row, ',' if i + 6 < len(recs) else ''))
    w('  );\n')
    w('  CFRepl: array[0..%d] of Byte = (\n' % (len(repl) - 1))
    for i in range(0, len(repl), 16):
        row = ', '.join('$%02X' % b for b in repl[i:i + 16])
        w('    %s%s\n' % (row, ',' if i + 16 < len(repl) else ''))
    w('  );\n')
    sys.stderr.write('gen_casefold: %d records (%d runs, %d exceptions), %d repl bytes, '
                     'table %d B vs 11622 B; proved equal over U+0000..U+%X\n' %
                     (len(recs), sum(1 for _, i in recs if not (i & 0x80000000)),
                      sum(1 for _, i in recs if i & 0x80000000), len(repl),
                      len(recs) * 8 + len(repl), MAXCP))


main()
