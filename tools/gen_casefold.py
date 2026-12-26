#!/usr/bin/env python3
"""tools/gen_casefold.py - regenerate core/casefold.inc: v2 range table -> v3
page-biased Word CFStart.

    python3 tools/gen_casefold.py core/casefold.inc > /tmp/casefold.new.inc

Reads the CURRENT (v2) casefold.inc - CFStart/CFInfo LongWord records plus
CFRepl - and re-emits the same records with CFStart as PAGE-BIASED WORDS:
entries before CFSplit hold the true start; entries at or after it hold
(start - $10000). Max code point is U+1FFFF, so a page-1 value fits a Word
exactly. Saves 604 B in DGROUP AND in the EXE (the table is a typed constant,
present in both). CFInfo stays LongWord: its run fields genuinely use all 32
bits (17-bit delta + 9-bit count + stride + exception bit).

WHY (the bug class this file must never bring back): the v1->v2 migration's
first attempt used 16-bit elements for code points and every endpoint above
U+FFFF silently wrapped; the NATIVE proof passed while the DOS table was
wrong, because natively the constants fit in 32 bits. Therefore:
  * every CFStart value is asserted to fit its Word under its own page bias
    before anything is emitted, and each constant is emitted as $XXXX hex so
    no emitted constant can be negative or exceed its type;
  * the equivalence proof compares the V2 answer against the V3 answer for
    every code point U+0000..U+1FFFF (the whole range the runtime consults),
    running the SAME binary-search algorithm the Pascal runtime runs, bias
    and all - not merely comparing tables entry for entry;
  * a clean Python proof is necessary but not sufficient: the i8086 compiler
    must also accept every constant (its constant-range diagnostics are the
    second gate) and the native suites must pass.

RECORD FORMAT (unchanged from v2, one LongWord per record):
  bit 31      1 = exception (a multi-code-point fold, or a single one that will
              not join a run): bits 0..23 = byte offset into CFRepl,
              bits 24..27 = byte count (1..15)
              0 = arithmetic run: bits 0..8  = count-1 (1..512 code points),
                                  bit 9      = stride (0 = +1, 1 = +2),
                                  bits 10..26 = delta + 65536 (17 bits, so the
                                  delta fits -65536..+65535)
  A run covers start + stride*k for k in 0..count-1, each folding to cp + delta.
  The runtime binary-searches CFStart (page-biased, v3) for the LAST record
  starting at or below the key, then asks that one record whether it covers.
"""
import re
import sys

MAXCP = 0x1FFFF          # CaseFold looks up nothing at or above U+20000
PAGE1 = 0x10000


def grab_array(text, name, suffix):
    m = re.search(name + r':\s*array\[0\.\.\d+\]\s*of\s+' + suffix +
                  r'\s*=\s*\((.*?)\);', text, re.S)
    if not m:
        sys.exit('gen_casefold: %s not found' % name)
    return [int(x, 16) for x in re.findall(r'\$([0-9A-Fa-f]+)', m.group(1))]


def parse_v2(text):
    if 'FORMAT: v3' in text:
        sys.exit('gen_casefold: this file is already v3 (page-biased); there is '
                 'nothing to migrate')
    if 'FORMAT: v2' not in text:
        sys.exit('gen_casefold: input is neither v2 nor v3 - the v1 source is in '
                 'git history; this tool migrates v2 -> v3 only')
    n = int(re.search(r'CFRecCount\s*=\s*(\d+);', text).group(1))
    starts = grab_array(text, 'CFStart', 'LongWord')
    infos = grab_array(text, 'CFInfo', 'LongWord')
    repl = grab_array(text, 'CFRepl', 'Byte')
    if len(starts) != n or len(infos) != n:
        sys.exit('gen_casefold: CFRecCount %d does not match table lengths '
                 '%d/%d' % (n, len(starts), len(infos)))
    # input self-consistency: sorted, in-range, records not straddling MAXCP
    for i in range(n):
        if not (0 <= starts[i] <= MAXCP):
            sys.exit('gen_casefold: v2 CFStart[%d] = U+%X outside the lookup '
                     'range' % (i, starts[i]))
        if i and starts[i] <= starts[i - 1]:
            sys.exit('gen_casefold: v2 CFStart not sorted at record %d' % i)
        if not (infos[i] & 0x80000000):
            cnt = (infos[i] & 0x1FF) + 1
            st = 2 if (infos[i] >> 9) & 1 else 1
            if starts[i] + st * (cnt - 1) > MAXCP:
                sys.exit('gen_casefold: run at record %d runs past the lookup '
                         'range' % i)
    return starts, infos, repl


def answer(recs, repl, hit, cp):
    """The record-level answer for cp given the searched record index."""
    if hit < 0:
        return None
    start, info = recs[hit]
    if info & 0x80000000:
        if cp != start:
            return None
        nn, o = (info >> 24) & 15, info & 0xFFFFFF
        return repl[o:o + nn]
    count = (info & 0x1FF) + 1
    stride = 2 if (info >> 9) & 1 else 1
    d = cp - start
    if stride == 2 and (d & 1):
        return None
    if d // stride >= count:
        return None
    return chr(cp + (((info >> 10) & 0x1FFFF) - 65536)).encode('utf-8')


def lookup_v2(recs, repl, cp):
    """v2 runtime search: LongWord starts, true values."""
    lo, hi, hit = 0, len(recs) - 1, -1
    while lo <= hi:
        mid = (lo + hi) // 2
        if recs[mid][0] <= cp:
            hit = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return answer(recs, repl, hit, cp)


def lookup_v3(biased, recs, repl, split, cp):
    """v3 runtime search, exactly the Pascal algorithm: Word entries, bias
    added by index (mid >= split), same binary search."""
    lo, hi, hit = 0, len(biased) - 1, -1
    while lo <= hi:
        mid = (lo + hi) // 2
        if biased[mid] + (PAGE1 if mid >= split else 0) <= cp:
            hit = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return answer(recs, repl, hit, cp)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    text = open(sys.argv[1], encoding='utf-8').read()
    starts, infos, repl = parse_v2(text)
    recs = list(zip(starts, infos))
    n = len(recs)

    # ---- the page split: first record on page 1; everything from there on
    # is >= PAGE1 (sortedness), and page-1 values must fit the Word bias.
    split = next((i for i, (s, _) in enumerate(recs) if s >= PAGE1), n)
    for i, (s, _) in enumerate(recs):
        v = s if i < split else s - PAGE1
        if not (0 <= v <= 0xFFFF):
            sys.exit('gen_casefold: CFStart[%d] = U+%X does not fit its page-'
                     'biased Word (%d)' % (i, s, v))

    biased = [(s if i < split else s - PAGE1) for i, (s, _) in enumerate(recs)]

    # ---- exhaustive equivalence: v2 answer vs v3 answer over the whole
    # range the runtime consults, v3 running the biased-search algorithm.
    bad = 0
    for cp in range(MAXCP + 1):
        o = lookup_v2(recs, repl, cp)
        v = lookup_v3(biased, recs, repl, split, cp)
        if o != v:
            bad += 1
            if bad <= 10:
                sys.stderr.write('MISMATCH U+%04X v2=%s v3=%s\n' %
                                 (cp, o and o.hex(), v and v.hex()))
    if bad:
        sys.exit('gen_casefold: %d code points differ - NOT emitting' % bad)

    # ---- emit v3
    w = sys.stdout.write
    runs = sum(1 for _, i in recs if not (i & 0x80000000))
    w('(*!\n')
    w(' * casefold.inc - UAX#15 full case folding, as used by NormalizeLabel.\n')
    w(' *\n')
    w(' * AUTO-GENERATED - do not edit by hand.\n')
    w(' * Generator: tools/gen_casefold.py. Data lineage: cmark 0.31.2 src/case_fold.inc.\n')
    w(' * FORMAT: v3 (range table, page-biased Word CFStart). %d records (%d runs\n' %
      (n, runs))
    w(' * + %d exceptions), %d CFRepl bytes.\n' % (n - runs, len(repl)))
    w(' *\n')
    w(' * CFStart holds page-biased WORDS: entries before CFSplit are the true\n')
    w(' * start; entries at or after it are (start - $10000). Max cp is U+1FFFF, so\n')
    w(' * both pages fit a Word exactly. Keep the bias in every compare: dropping\n')
    w(' * it silently re-points every astral record at the BMP. The generator proves\n')
    w(' * the biased search equals the v2 search for every cp U+0000..U+1FFFF and\n')
    w(' * asserts every emitted constant fits its type.\n')
    w(' *\n')
    w(' * CFInfo[i] describes record i (LongWord - its run fields use all 32 bits):\n')
    w(' *   bit 31 = 1  exception: bits 0..23 byte offset into CFRepl, bits 24..27 length\n')
    w(' *   bit 31 = 0  run: bits 0..8 count-1, bit 9 stride (0=+1, 1=+2),\n')
    w(' *                          bits 10..26 delta+65536; covers start+stride*k for\n')
    w(' *                          k in 0..count-1, each folding to cp+delta\n')
    w(' * Records are sorted by start and their covered sets are disjoint.\n')
    w(' *!*)\n')
    w('const\n')
    w('  CFRecCount = %d;\n' % n)
    w('  CFReplCount = %d;\n' % len(repl))
    w('  CFSplit = %d;   { first record on page 1 (start >= $10000) }\n' % split)
    w('  CFStart: array[0..%d] of Word = (\n' % (n - 1))
    for i in range(0, n, 8):
        row = ', '.join('$%04X' % v for v in biased[i:i + 8])
        w('    %s%s\n' % (row, ',' if i + 8 < n else ''))
    w('  );\n')
    w('  CFInfo: array[0..%d] of LongWord = (\n' % (n - 1))
    for i in range(0, n, 6):
        row = ', '.join('$%08X' % x for _, x in recs[i:i + 6])
        w('    %s%s\n' % (row, ',' if i + 6 < n else ''))
    w('  );\n')
    w('  CFRepl: array[0..%d] of Byte = (\n' % (len(repl) - 1))
    for i in range(0, len(repl), 16):
        row = ', '.join('$%02X' % b for b in repl[i:i + 16])
        w('    %s%s\n' % (row, ',' if i + 16 < len(repl) else ''))
    w('  );\n')
    sys.stderr.write('gen_casefold: %d records, split at %d, %d repl bytes; '
                     'CFStart %d B (was %d B); proved biased-search equal over '
                     'U+0000..U+%X\n' % (n, split, len(repl), n * 2, n * 4, MAXCP))


main()