# tools/gen_entities.awk — regenerate core/entities.inc (packed entity table).
#
#   awk -f tools/gen_entities.awk core/entities.inc > /tmp/entities.new.inc
#   awk -v MODE=decode -f tools/gen_entities.awk core/entities.inc   # canonical pairs
#
# The decode mode is what makes any regeneration verifiable, including a change
# of format: the canonical 'name;HEX;name;HEX;…' stream must be identical
# before and after.
#
#   diff <(awk -v MODE=decode -f tools/gen_entities.awk NEW.inc) \
#        <(awk -v MODE=decode -f tools/gen_entities.awk OLD.inc)
#
# It reads ANY of three formats:
#   v0  'name;HEX;name;HEX;…'   the original cmark 0.31.2 table (hex text)
#   v1  packed, hex replacements (the previous format; cost 2 chars per byte)
#   v2  packed, raw-byte replacements  ← what this script emits
# v0/v1 are recognised by the FORMAT marker below, or by shape. Run it with
# LC_ALL=C so awk indexes bytes, not characters.
#
# ── V2 PACKED FORMAT ─────────────────────────────────────────────────────────
#   entry := PREFIXCHAR NAMESUFFIX LENCHAR REPLBYTES
#
#   PREFIXCHAR : one of 16 punctuation chars = 0..15 = how many leading bytes
#                this name shares with the PREVIOUS name (0 = name in full).
#                Forced to 0 at every ENT_BLOCK_SIZE-th entry, whose offset is
#                listed in ENT_BLOCK_OF, so a lookup binary-searches the block
#                starts (all absolute names) and then scans at most
#                ENT_BLOCK_SIZE delta-coded names.
#   NAMESUFFIX : the remaining name bytes, [A-Za-z0-9].
#   LENCHAR    : one of 8 punctuation chars, and the reason raw bytes are
#                possible at all. ENT_PREFIX_OF[LENCHAR] = -(len+1), so the
#                separator byte carries the replacement's LENGTH. Nothing has to
#                find the end of a replacement, so a replacement may contain any
#                byte whatsoever — several do: ';' is a replacement (&semi;) and
#                ';' is also one of the 16 prefix chars, which is exactly why an
#                end-of-field sentinel cannot work here.
#   REPLBYTES  : len raw UTF-8 bytes. Multi-code-point references (ngE =
#                U+2267 U+0338) are the concatenated UTF-8 bytes.
#
# Names are byte-wise sorted (verified), so the whole run is sorted and each
# block is a contiguous slice of it.
#
# The literal is emitted as pure ASCII. Bytes >= 0x80 (which the compiler would
# code-page-convert if they appeared literally — the reason v1 was hex text),
# plus '\'' (the literal delimiter), '#' (the escape marker), ';' (a ';' right
# after an opening delimiter would look like the end of the literal), CR, LF and
# every other control byte are written as #ddd, ALWAYS exactly three digits so
# the reader never has to guess. One escaped byte costs four source characters
# and ONE byte in the binary; v1's two hex characters cost two bytes in the
# binary. That difference — 6,216 bytes of this 2125-entry table — is the whole
# point of v2.

BEGIN {
  for (i = 0; i < 256; i++) {
    c = sprintf("%c", i); ORD[c] = i; CHR[i] = c; HX[i] = sprintf("%02X", i)
  }

  # v1 field table, read-only: needed to decode a v1 file. Prefix chars are 16
  # punctuation chars (0x27 excluded: it would break the literal); '<' is the
  # field separator, which in v1 is also the end-of-name sentinel.
  for (i = 0; i < 256; i++) T1[i] = -1
  split("33 34 35 36 37 38 40 41 42 43 44 45 46 47 58 59", a, " ")
  for (i = 1; i <= 16; i++) T1[a[i] + 0] = i - 1
  T1[60] = -2

  # v2 field tables, read and write. The prefix set is v1's minus 0x23 ('#',
  # now reserved as the escape marker) plus 0x3C. The 8 length chars are the
  # punctuation the prefix set does not use; index = length - 1.
  split("33 34 36 37 38 40 41 42 43 44 45 46 47 58 59 60", a, " ")
  for (i = 1; i <= 16; i++) V2P[i - 1] = a[i] + 0
  split("61 62 63 64 91 92 93 94", a, " ")
  for (i = 1; i <= 8; i++) V2L[i - 1] = a[i] + 0
  for (i = 0; i < 256; i++) T2[i] = -1
  for (i = 0; i < 16; i++) T2[V2P[i]] = i
  for (i = 0; i < 8; i++) T2[V2L[i]] = -(i + 2)
  MAXPRE = 15
  BLOCK = 16                         # entries per block (emitted as ENT_BLOCK_SIZE)
  MAXREPL = 8                        # the LENCHAR set encodes 1..8
}

/FORMAT: v3/ { FMT = 3 }
/FORMAT: v2/ { FMT = 2 }
/FORMAT: v1/ { FMT = 1 }

/ENT_DATA: string = / {
  blob = $0
  # NOT `/ENT_DATA: string = '/` - a v3 literal can start with an escaped header
  # byte (`= #129#195...`) because the first header is >= 0x80 and therefore has
  # no opening quote in front of it. Anchoring on the quote silently matches
  # nothing and the script then reports "expected exactly one ENT_DATA line,
  # saw 0". unescape() drops the quotes either way.
  # LANDMINE: this is the only reader of the ENT_DATA literal. It matches the
  # declaration text `ENT_DATA: string = `; changing that declaration (e.g. to
  # PChar to save DGROUP) silently breaks regeneration and with it the entity
  # decode-parity harness that proves all 2,125 entities survive.
  sub(/.*ENT_DATA: string = /, "", blob)
  # Strip the line's Pascal tail from the END, because the literal may legally
  # end either with a quote or with a #ddd escape (the last replacement byte is
  # escaped more often than not), so there is no "';" to search for.
  sub(/[ \t]*$/, "", blob)
  sub(/;$/, "", blob)                       # the statement semicolon
  sub(/'$/, "", blob)                       # the closing quote, if any
  read++
  next
}

# --- byte helpers -----------------------------------------------------------
function h2(hh) {
  return (index("0123456789ABCDEF", substr(hh, 1, 1)) - 1) * 16 + (index("0123456789ABCDEF", substr(hh, 2, 1)) - 1)
}

function tohex(s,  i, t) {
  t = ""
  for (i = 1; i <= length(s); i++) t = t HX[ORD[substr(s, i, 1)]]
  return t
}

# Turn the source text of a v2 literal into the bytes it denotes: drop the
# quote delimiters, replace every #ddd with that byte.
function unescape(s,  i, L, c, t) {
  gsub(/'/, "", s)
  t = ""; i = 1; L = length(s)
  while (i <= L) {
    c = substr(s, i, 1)
    if (c == "#") {
      if (i + 3 > L) { print "gen_entities: short # escape at " i > "/dev/stderr"; exit 1 }
      t = t CHR[substr(s, i + 1, 3) + 0]
      i += 4
    } else { t = t c; i++ }
  }
  return t
}

# One byte -> source text. Escaped unless it is safe to put inside '...' with
# no possible other reading (see the header).
function emitb(b) {
  if (b >= 32 && b <= 126 && b != 35 && b != 39 && b != 59) return CHR[b]
  return sprintf("#%03d", b)
}

END {
  if (read != 1) { printf "gen_entities: expected exactly one ENT_DATA line, saw %d\n", read > "/dev/stderr"; exit 1 }

  n = 0
  if (FMT == 3)      dec_v3(blob)
  else if (FMT == 2) dec_v2(blob)
  else if (FMT == 1) dec_v1(blob)
  else if (T1[ORD[substr(blob, 1, 1)]] >= 0) dec_v1(blob)
  else               dec_v0(blob)

  # --- sanity checks on the decoded pairs ---
  for (i = 1; i <= n; i++) {
    if (NAME[i] !~ /^[A-Za-z0-9]+$/) { print "gen_entities: bad name [" NAME[i] "]" > "/dev/stderr"; exit 1 }
    if (HEX[i] !~ /^([0-9A-F][0-9A-F])+$/) { print "gen_entities: bad hex for " NAME[i] " [" HEX[i] "]" > "/dev/stderr"; exit 1 }
    if (i > 1 && NAME[i] <= NAME[i - 1]) { print "gen_entities: names not byte-sorted at " i > "/dev/stderr"; exit 1 }
    if (length(NAME[i]) > 31) { print "gen_entities: name longer than 31: " NAME[i] > "/dev/stderr"; exit 1 }
    rb = length(HEX[i]) / 2
    if (rb < 1 || rb > MAXREPL) { print "gen_entities: replacement length " rb " out of range 1.." MAXREPL " for " NAME[i] > "/dev/stderr"; exit 1 }
  }

  if (MODE == "decode") { for (i = 1; i <= n; i++) printf "%s;%s;", NAME[i], HEX[i]; printf "\n"; exit 0 }

  # --- encode v2 ---
  out = ""; outlen = 0; inq = 0; over = 0; suffix = 0; nblk = 0; esc = 0
  for (i = 1; i <= n; i++) {
    pre = 0
    if (i > 1 && substr(NAME[i], 1, 1) == substr(NAME[i - 1], 1, 1)) {
      lim = length(NAME[i]); if (lim > length(NAME[i - 1])) lim = length(NAME[i - 1])
      while (pre < lim && substr(NAME[i], pre + 1, 1) == substr(NAME[i - 1], pre + 1, 1)) pre++
      if (pre > MAXPRE) { over++; pre = MAXPRE }
    }
    if ((i - 1) % BLOCK == 0) { pre = 0; BLK[nblk++] = outlen + 1 }
    sfx = substr(NAME[i], pre + 1)
    suffix += length(sfx)
    rb = length(HEX[i]) / 2
    putb(128 + pre * 8 + (rb - 1))        # ONE header byte: prefix<<3 | (len-1)
    for (j = 0; j < rb; j++) putb(h2(substr(HEX[i], 2 * j + 1, 2)))
    for (j = 1; j <= length(sfx); j++) putb(ORD[substr(sfx, j, 1)])
  }
  if (inq) out = out "'"
  if (outlen > 65535) { printf "gen_entities: blob %d bytes exceeds the 64 KB Word-offset ceiling\n", outlen > "/dev/stderr"; exit 1 }

  printf "(*!\n"
  printf " * entities.inc - HTML5 named character references (CommonMark 0.31.2).\n"
  printf " *\n"
  printf " * AUTO-GENERATED - do not edit by hand.\n"
  printf " * Generator: tools/gen_entities.awk (run it with LC_ALL=C). Data lineage: cmark\n"
  printf " * 0.31.2 src/entities.inc, %d entities. FORMAT: v3\n", n
  printf " * After any regeneration, prove the data is unchanged with:\n"
  printf " *   diff <(awk -v MODE=decode -f tools/gen_entities.awk NEW.inc) \\\n"
  printf " *        <(awk -v MODE=decode -f tools/gen_entities.awk OLD.inc)\n"
  printf " *\n"
  printf " * ENT_DATA is a packed run of (name, replacement) pairs:\n"
  printf " *     entry := HEADER REPLBYTES NAMESUFFIX\n"
  printf " *   - HEADER    : ONE byte, always >= 0x80, packing the two fields that v2\n"
  printf " *                 spent a whole punctuation character each on:\n"
  printf " *                   header = 0x80 + (prefix << 3) + (len - 1)\n"
  printf " *                 prefix = bytes shared with the PREVIOUS name (0..15; forced\n"
  printf " *                 to 0 at every ENT_BLOCK_SIZE-th entry, whose offset is\n"
  printf " *                 listed in ENT_BLOCK_OF, so a lookup binary-searches the block\n"
  printf " *                 starts and then scans at most ENT_BLOCK_SIZE delta-coded\n"
  printf " *                 names); len = replacement length, 1..8.\n"
  printf " *                 The HIGH BIT is what makes one byte enough: name bytes are\n"
  printf " *                 [A-Za-z0-9] and therefore always < 0x80, so a byte >= 0x80\n"
  printf " *                 can only ever be a header - the name needs no terminator and\n"
  printf " *                 the replacement needs no separator. v2 could not do this\n"
  printf " *                 because its header bytes had to stay printable ASCII; a\n"
  printf " *                 high-bit byte written as #ddd costs four source chars and\n"
  printf " *                 ONE binary byte, so the packing is free.\n"
  printf " *   - REPLBYTES : len raw UTF-8 bytes, placed BEFORE the name so the reader\n"
  printf " *                 reads the length from the header and skips them without\n"
  printf " *                 scanning. Multi-code-point references (ngE = U+2267 U+0338)\n"
  printf " *                 are the concatenated UTF-8 bytes. A replacement may contain\n"
  printf " *                 ANY byte at all - including 0x3B (';' in &semi;) and bytes\n"
  printf " *                 >= 0x80 - because nothing ever scans through one.\n"
  printf " *   - NAMESUFFIX: the rest of the name, [A-Za-z0-9], running up to the next\n"
  printf " *                 header byte (or the end of the blob). Names are byte-wise\n"
  printf " *                 sorted, so the run is sorted and each block is a contiguous\n"
  printf " *                 slice.\n"
  printf " * Bytes >= 0x80, the literal delimiter, the hash escape marker, semicolon, and\n"
  printf " * control bytes are written as #ddd (exactly three digits) so this file stays\n"
  printf " * pure ASCII and the compiler can never code-page-convert it.\n"
  printf " * Looked up in place - nothing is parsed into strings at run time (see cmark.pas).\n"
  printf " * ENT_BLOCK_OF holds the 1-based BYTE offset of every ENT_BLOCK_SIZE-th entry\n"
  printf " * (offsets are into the bytes ENT_DATA holds, not into this source text); each\n"
  printf " * such entry stores its name in full, which is what makes binary search possible.\n"
  printf " * v3 needs NO decode table: v2 emitted a 256-byte ENT_PREFIX_OF array whose only\n"
  printf " * job was telling name bytes from prefix/length chars, and the high bit now does\n"
  printf " * that with one comparison.\n"
  printf " *!*)\n"
  printf "const\n"
  printf "  ENT_COUNT = %d;\n", n
  printf "  ENT_BLOCK_SIZE = %d;\n", BLOCK
  # v3 needs no decode table (the header's high bit replaces v2's 256-byte
  # ENT_PREFIX_OF), so nothing is emitted here.
  # out already carries its own quote delimiters (putb opens and closes them)
  printf "  ENT_DATA: string = %s;\n", out
  # Block start offsets, 1-based into the bytes of ENT_DATA. Every one stores an
  # absolute name.
  printf "  ENT_BLOCK_OF: array[0..%d] of Word = (\n", nblk - 1
  line = ""
  for (i = 0; i < nblk; i++) {
    line = line BLK[i] ","
    if (i % 16 == 15) {
      if (i == nblk - 1) { sub(/,$/, "", line); printf "  %s);\n", line }
      else { printf "  %s\n", line }
      line = ""
    }
  }
  if (nblk > 0 && (nblk - 1) % 16 != 15) { sub(/,$/, "", line); printf "  %s);\n", line }

  printf "gen_entities: %d entities, %d blob bytes (v1 content %d), %d escaped bytes, suffix %d, prefix>%d capped %d\n", \
    n, outlen, length(blob), esc, suffix, MAXPRE, over > "/dev/stderr"
  exit 0
}

# --- the three readers (they fill NAME[]/HEX[] and set n) -------------------
function dec_v0(b,  i, nf, f) {
  if (substr(b, length(b), 1) == ";") b = substr(b, 1, length(b) - 1)
  nf = split(b, f, ";")
  if (nf % 2 != 0) { print "gen_entities: odd field count in v0 format" > "/dev/stderr"; exit 1 }
  for (i = 1; i <= nf; i += 2) { n++; NAME[n] = f[i]; HEX[n] = f[i + 1] }
}

function dec_v1(b,  i, L, prev, pre, s, c, h, nm) {
  i = 1; L = length(b); prev = ""
  while (i <= L) {
    pre = T1[ORD[substr(b, i, 1)]]
    if (pre < 0) { print "gen_entities: bad v1 prefix char at " i > "/dev/stderr"; exit 1 }
    i++
    s = ""
    while (i <= L) { c = substr(b, i, 1); if (c == CHR[60] || T1[ORD[c]] >= 0) break; s = s c; i++ }
    if (substr(b, i, 1) != CHR[60]) { print "gen_entities: missing v1 SEP at " i > "/dev/stderr"; exit 1 }
    i++
    h = ""
    while (i <= L) { c = substr(b, i, 1); if (T1[ORD[c]] >= 0) break; h = h c; i++ }
    nm = substr(prev, 1, pre) s
    n++; NAME[n] = nm; HEX[n] = h; prev = nm
  }
}

function dec_v2(b,  raw, i, L, prev, pre, s, v, len, nm, rb) {
  raw = unescape(b)
  i = 1; L = length(raw); prev = ""
  while (i <= L) {
    pre = T2[ORD[substr(raw, i, 1)]]
    if (pre < 0) { print "gen_entities: bad v2 prefix char at byte " i > "/dev/stderr"; exit 1 }
    i++
    s = ""
    while (i <= L) { if (T2[ORD[substr(raw, i, 1)]] != -1) break; s = s substr(raw, i, 1); i++ }
    if (i > L) { print "gen_entities: v2 entry with no LENCHAR at byte " i > "/dev/stderr"; exit 1 }
    v = T2[ORD[substr(raw, i, 1)]]
    if (v > -2) { print "gen_entities: bad v2 LENCHAR at byte " i > "/dev/stderr"; exit 1 }
    len = -(v + 1); i++
    if (i + len - 1 > L) { print "gen_entities: v2 replacement truncated at byte " i > "/dev/stderr"; exit 1 }
    rb = substr(raw, i, len); i += len
    nm = substr(prev, 1, pre) s
    n++; NAME[n] = nm; HEX[n] = tohex(rb); prev = nm
  }
}

function dec_v3(b,  raw, i, L, prev, h, pre, len, s, nm, rb, j) {
  raw = unescape(b)
  i = 1; L = length(raw); prev = ""
  while (i <= L) {
    h = ORD[substr(raw, i, 1)]
    if (h < 128) { print "gen_entities: v3 entry does not start with a header byte at byte " i > "/dev/stderr"; exit 1 }
    pre = int((h - 128) / 8)
    len = (h - 128) % 8 + 1
    if (i + len > L) { print "gen_entities: v3 replacement truncated at byte " i > "/dev/stderr"; exit 1 }
    rb = substr(raw, i + 1, len)
    j = i + 1 + len
    s = ""
    while (j <= L) { if (ORD[substr(raw, j, 1)] >= 128) break; s = s substr(raw, j, 1); j++ }
    nm = substr(prev, 1, pre) s
    n++; NAME[n] = nm; HEX[n] = tohex(rb); prev = nm
    i = j
  }
}

# Append one byte to the literal, keeping the quote/escape state.
function putb(b) {
  s = emitb(b)
  if (substr(s, 1, 1) == "#") {
    esc++
    if (inq) { out = out "'"; inq = 0 }
    out = out s
  } else {
    if (!inq) { out = out "'"; inq = 1 }
    out = out s
  }
  outlen++
}
