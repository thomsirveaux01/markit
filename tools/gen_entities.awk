# tools/gen_entities.awk — regenerate core/entities.inc (packed entity table).
#
#   awk -f tools/gen_entities.awk core/entities.inc > /tmp/entities.new.inc
#   awk -v MODE=decode -f tools/gen_entities.awk core/entities.inc   # canonical pairs
#
# Reads an entities.inc in EITHER format (the old ';'-separated one, or a file
# already in the packed format below) and re-emits it in the packed format, or
# decodes it to the canonical 'name;HEX;name;HEX;...' form with MODE=decode.
# The decode mode is what makes regeneration verifiable:
#
#   diff <(awk -v MODE=decode -f tools/gen_entities.awk NEW.inc) \
#        <(awk -v MODE=decode -f tools/gen_entities.awk OLD.inc)
#
# PACKED FORMAT (printable 7-bit ASCII only — no byte >= 0x80 anywhere in the
# literal, so the compiler can never code-page-convert it, and no quote/CR/LF):
#
#   entry := PREFIXCHAR NAMESUFFIX SEP HEXREPL
#   PREFIXCHAR : one of 16 punctuation chars encoding 0..15 = how many leading
#                bytes this name shares with the PREVIOUS name (0 = spelled out
#                in full). Forced to 0 at every ENT_BLOCK_SIZE-th entry, and the
#                offsets of those entries are emitted as ENT_BLOCK_OF, so a
#                lookup binary-searches the block starts (all absolute names)
#                and then scans at most ENT_BLOCK_SIZE delta-coded names.
#   NAMESUFFIX : the remaining name bytes, [A-Za-z0-9].
#   SEP        : '<' (60) — separates the name from the replacement.
#   HEXREPL    : the UTF-8 replacement bytes as UPPERCASE hex, 2 chars per byte.
#
# Names are byte-wise sorted (verified), so the whole run is sorted and each
# block is a contiguous slice of it. Names and hex are alphanumeric, so any
# punctuation char is unambiguous as a field marker; the 16 prefix chars and the
# separator are chosen from punctuation only.
#
# Why not raw UTF-8 bytes for the replacements? They would be smaller, but a
# Pascal source literal holding bytes >= 0x80 is code-page-converted by the
# compiler (host UTF-8 -> target OEM), which is exactly why this table was hex
# text in the first place. Hex costs ~6 KB and needs no decode step at runtime.

BEGIN {
  # 16 prefix chars = punctuation, excluding ' (0x27, would break the literal).
  split("33 34 35 36 37 38 40 41 42 43 44 45 46 47 58 59", pcc, " ")
  for (i = 1; i <= 16; i++) PCH[i - 1] = sprintf("%c", pcc[i] + 0)
  SEP = sprintf("%c", 60)                    # '<'
  for (i = 0; i < 128; i++) ISPREV[sprintf("%c", i)] = -1
  for (i = 0; i < 16; i++) ISPREV[PCH[i]] = i
  ISPREV[SEP] = -2
  MAXPRE = 15
}

/ENT_DATA: string = '/ {
  blob = $0
  sub(/.*ENT_DATA: string = '/, "", blob)
  sub(/';.*$/, "", blob)
  read++
  next
}

END {
  if (read != 1) { printf "gen_entities: expected exactly one ENT_DATA line, saw %d\n", read > "/dev/stderr"; exit 1 }

  n = 0
  if (substr(blob, 1, 1) in ISPREV && ISPREV[substr(blob, 1, 1)] >= 0) {
    # --- packed input: decode ---
    i = 1; L = length(blob); prev = ""
    while (i <= L) {
      pre = ISPREV[substr(blob, i, 1)]; i++
      s = ""
      while (i <= L) { c = substr(blob, i, 1); if (c == SEP || ISPREV[c] >= 0) break; s = s c; i++ }
      if (substr(blob, i, 1) != SEP) { print "gen_entities: missing SEP at " i > "/dev/stderr"; exit 1 }
      i++
      h = ""
      while (i <= L) { c = substr(blob, i, 1); if (ISPREV[c] >= 0) break; h = h c; i++ }
      nm = substr(prev, 1, pre) s
      n++; NAME[n] = nm; HEX[n] = h; prev = nm
    }
  }
  else {
    # --- ';' separated input: decode ---
    if (substr(blob, length(blob), 1) == ";") blob = substr(blob, 1, length(blob) - 1)
    nf = split(blob, f, ";")
    if (nf % 2 != 0) { print "gen_entities: odd field count in old format" > "/dev/stderr"; exit 1 }
    for (i = 1; i <= nf; i += 2) { n++; NAME[n] = f[i]; HEX[n] = f[i + 1] }
  }

  # --- sanity checks on the decoded pairs ---
  for (i = 1; i <= n; i++) {
    if (NAME[i] !~ /^[A-Za-z0-9]+$/) { print "gen_entities: bad name [" NAME[i] "]" > "/dev/stderr"; exit 1 }
    if (HEX[i] !~ /^([0-9A-F][0-9A-F])+$/) { print "gen_entities: bad hex for " NAME[i] " [" HEX[i] "]" > "/dev/stderr"; exit 1 }
    if (i > 1 && NAME[i] <= NAME[i - 1]) { print "gen_entities: names not byte-sorted at " i > "/dev/stderr"; exit 1 }
    rb = length(HEX[i]) / 2
    if (rb < 1 || rb > 7) { print "gen_entities: replacement length " rb " out of range for " NAME[i] > "/dev/stderr"; exit 1 }
  }

  if (MODE == "decode") { for (i = 1; i <= n; i++) printf "%s;%s;", NAME[i], HEX[i]; printf "\n"; exit 0 }

  # --- encode ---
  BLOCK = 16                     # entries per block (emitted as ENT_BLOCK_SIZE)
  out = ""; over = 0; suffix = 0; nblk = 0
  for (i = 1; i <= n; i++) {
    pre = 0
    if (i > 1 && substr(NAME[i], 1, 1) == substr(NAME[i - 1], 1, 1)) {
      lim = length(NAME[i]); if (lim > length(NAME[i - 1])) lim = length(NAME[i - 1])
      while (pre < lim && substr(NAME[i], pre + 1, 1) == substr(NAME[i - 1], pre + 1, 1)) pre++
      if (pre > MAXPRE) { over++; pre = MAXPRE }
    }
    if ((i - 1) % BLOCK == 0) { pre = 0; BLK[nblk++] = length(out) + 1 }
    sfx = substr(NAME[i], pre + 1)
    suffix += length(sfx)
    out = out PCH[pre] sfx SEP HEX[i]
  }

  printf "(*!\n"
  printf " * entities.inc - HTML5 named character references (CommonMark 0.31.2).\n"
  printf " *\n"
  printf " * AUTO-GENERATED - do not edit by hand.\n"
  printf " * Generator: tools/gen_entities.awk. Data lineage: cmark 0.31.2 src/entities.inc,\n"
  printf " * %d entities. After any regeneration, prove the data is unchanged with:\n", n
  printf " *   diff <(awk -v MODE=decode -f tools/gen_entities.awk NEW.inc) \\\n"
  printf " *        <(awk -v MODE=decode -f tools/gen_entities.awk OLD.inc)\n"
  printf " *\n"
  printf " * ENT_DATA is a packed run of (name, replacement) pairs, printable ASCII only:\n"
  printf " *     entry := PREFIXCHAR NAMESUFFIX '<' HEXREPL\n"
  printf " *   - PREFIXCHAR : one of 16 punctuation chars = bytes shared with the previous\n"
  printf " *                  name (0..15; forced to 0 at every ENT_BLOCK_SIZE-th entry).\n"
  printf " *   - NAMESUFFIX : the rest of the name, [A-Za-z0-9]. Names are byte-wise sorted,\n"
  printf " *                  so the run is sorted and each block is a contiguous slice.\n"
  printf " *   - HEXREPL    : the UTF-8 replacement bytes as UPPERCASE hex (no separators).\n"
  printf " *                  Multi-code-point references (e.g. ngE = U+2267 U+0338) are the\n"
  printf " *                  concatenated UTF-8 bytes.\n"
  printf " * Looked up in place - nothing is parsed into strings at run time (see cmark.pas).\n"
  printf " * ENT_BLOCK_OF holds the 1-based offset of every ENT_BLOCK_SIZE-th entry; each\n"
  printf " * such entry stores its name in full, which is what makes binary search possible.\n"
  printf " *!*)\n"
  printf "const\n"
  printf "  ENT_COUNT = %d;\n", n
  printf "  ENT_BLOCK_SIZE = %d;\n", BLOCK
  printf "  ENT_SEP: Char = '%s';\n", SEP
  # 256-entry decode table: 0..15 = PREFIXCHAR value, -1 = not a field marker,
  # -2 = the separator. Emitted here so the data and its table cannot drift.
  printf "  ENT_PREFIX_OF: array[AnsiChar] of ShortInt = (\n"
  line = ""
  for (i = 0; i < 256; i++) {
    if (i < 128) v = ISPREV[sprintf("%c", i)]
    else v = -1
    if (v == "") v = -1
    line = line v ","
    if (i % 16 == 15) {
      if (i == 255) { sub(/,$/, "", line); printf "  %s);\n", line }
      else { printf "  %s\n", line }
      line = ""
    }
  }
  printf "  ENT_DATA: string = '%s';\n", out
  # Block start offsets, 1-based into ENT_DATA. Every one stores an absolute name.
  printf "  ENT_BLOCK_OF: array[0..%d] of Word = (\n", nblk - 1
  line = ""
  for (i = 0; i < nblk; i++) {
    line = line BLK[i] ","
    if (i % 16 == 15) {
      if (i == nblk - 1) { sub(/,$/, "", line); printf "  %s);\n", line }
      else printf "  %s\n", line
      line = ""
    }
  }
  if (nblk > 0 && (nblk - 1) % 16 != 15) { sub(/,$/, "", line); printf "  %s);\n", line }

  printf "gen_entities: %d entities, blob %d bytes (old-format content %d), suffix %d, prefix>15 capped %d\n", \
    n, length(out), length(blob), suffix, over > "/dev/stderr"
}
