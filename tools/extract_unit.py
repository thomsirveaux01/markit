#!/usr/bin/env python3
"""Move code out of dos/markit.pas into a unit, and prove the move was a move.

Two ways to say what to extract:

  --routines LIST.txt    one routine name per line: each routine plus the
                         comment block directly above it
  --range LO,HI          an exact line span of dos/markit.pas

  tools/extract_unit.py --unit mdrowmap --range 1361,3113 \
      --export-vars LineW,LineFact,RMRowLo,RMRowHi \
      --export-fns SyncLineArrays,CaretPos --iface-uses mdstate,mdtext

What it does:

  * writes dos/<unit>.pas: interface declarations derived from the real headers,
    then the bodies in source order (so the file's existing "declared before
    used" chain survives), then `end.`
  * in --range mode, lifts the unit-level `var`/`const` entries named by
    --export-vars into the interface and leaves the rest of each block in the
    implementation, private. Only the interface section can export a global, but
    a private one is better off where its neighbours and its comment are. A
    `var` keyword whose entries all left is deleted with them.
  * deletes the extracted lines from markit.pas and adds the unit to its uses
  * PROVES the move: every non-blank line of the new unit that is not the header
    it was given or a declaration it derived must exist verbatim in the pre-move
    source. That check is the point -- it separates a refactor that moved code
    from one that quietly rewrote it. Exit status is non-zero if it finds one.

Deliberately not automatic, because guessing here is how a split silently
changes behaviour:

  * Default parameter values. FPC wants them on the interface declaration and
    also accepts them on the implementation header, so headers are copied
    verbatim to both. Check any routine with defaults by hand.
  * A comment that documents a rule rather than sitting above its routine.
    Those do not travel with a range. Read the diff.
  * A `forward` whose name is EXPORTED is deleted automatically (in the program or
    in the moved span) -- the interface declaration already makes it visible, and
    FPC rejects the second declaration. A forward of a name that stays PRIVATE
    still matters for the declared-before-used chain, so it travels untouched.
  * Anything that would have to call back INTO markit.pas. It is a `program`,
    not a unit, so no unit can ever see its routines. Order the splits by
    call-graph leaf status, not by what the subsystem is nominally called.
"""
import argparse
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, "dos", "markit.pas")
DECL = re.compile(r"^(procedure|function) ([A-Za-z_][A-Za-z0-9_]*)")
ENTRY = re.compile(r"^  ([A-Za-z_][A-Za-z0-9_]*)\s*:")
# "Is there still a declaration under this var/const/type keyword?" -- looser than
# ENTRY on purpose: `k, p, ch, cw: Integer;` is one declaration of four names and
# cannot be hoisted as one entry, but it is very much still there. Testing it with
# ENTRY deleted the `var` keyword above it and left the names stranded in the body.
ANYENTRY = re.compile(r"^  [A-Za-z_][A-Za-z0-9_]*\s*[,:]")


def routine_interiors(lines):
    """True for every line inside a routine body.

    A routine runs from its header to the first `end;` in column 0; everything
    inside is indented, so that terminator is unambiguous. Its local `var` block
    sits between the header and `begin`, also in column 0 -- which is exactly why
    "indented under a var" is not a usable test for a unit-level declaration.
    """
    inside = [False] * len(lines)
    i = 0
    while i < len(lines):
        if re.match(DECL, lines[i]) and " forward" not in lines[i]:
            j = i
            while j < len(lines) and lines[j] != "end;":
                j += 1
            for k in range(i, min(j + 1, len(lines))):
                inside[k] = True
            i = j
        i += 1
    return inside


def comment_only(lines):
    """True for a line whose entire visible content lives inside a { } comment.

    FPC braces NEST, so this tracks depth rather than pairing them up. Doing this
    by scanning the file once is what makes "the comment above this declaration"
    decidable at all: the obvious shortcut -- "the line above ends with }" -- is
    wrong on `Foo: Integer;  { why }`, whose closing brace belongs to an inline
    comment on a CODE line. That mis-fire once swallowed an entire var block.
    """
    depth = 0
    out = []
    for l in lines:
        seen_code = False
        i = 0
        while i < len(l):
            c = l[i]
            if c == '{':
                if depth == 0 and not seen_code and i > 0 and l[:i].strip():
                    seen_code = True
                depth += 1
            elif c == '}':
                depth = max(0, depth - 1)
            elif depth == 0 and not c.isspace():
                seen_code = True
            i += 1
        out.append(not seen_code)
    return out


def comment_above(lines, idx, is_comment):
    """Index of the first line of the comment block directly above lines[idx]."""
    j = idx - 1
    while j >= 0 and is_comment[j] and lines[j].strip():
        j -= 1
    return j + 1


def decl_end(lines, i):
    """Index of the line that ENDS the declaration starting at lines[i].

    A declaration ends at the first `;` that is outside every { } comment, every
    string literal AND every parenthesis -- the paren clause is not decoration. A
    typed const array of records writes its value over as many lines as it needs,
    and each record's fields are separated by `;` INSIDE the initialiser:

        TThemes: array[0..7] of TTheme = (
          (Name: 'Edit Blue'; onKinds: [vkCga]; ...),   <- these semicolons are inside
          ...
        );

    Stopping at the first `;` hoisted two lines of that table and left the other
    six rows, plus the closing paren, in the implementation: the unit then had a
    dangling `(` and the compiler complained about the next thing it found. Cutting
    at the first line instead hoists `X: array of T =` with no value at all. Both
    mistakes are compile errors; neither points at the line that caused it.
    """
    depth, paren, instr, j = 0, 0, False, i
    while j < len(lines):
        l = lines[j]
        k = 0
        while k < len(l):
            c = l[k]
            if depth > 0:
                if c == '{':
                    depth += 1
                elif c == '}':
                    depth -= 1
            elif instr:
                if c == "'":
                    if k + 1 < len(l) and l[k + 1] == "'":
                        k += 1
                    else:
                        instr = False
            elif c == '{':
                depth += 1
            elif c == "'":
                instr = True
            elif c == '(':
                paren += 1
            elif c == ')':
                paren -= 1
            elif c == ';' and paren == 0:
                return j
            k += 1
        j += 1
    return len(lines) - 1


def directive_stack(lines):
    """Per line: the tuple of column-0 {$IFDEF}/{$IFNDEF} guards enclosing it.

    Column 0 only, because an indented directive sits inside a routine body and
    says nothing about the file-level section a declaration lives in. A guard has
    to travel with anything lifted into the interface: hoist a declaration out of
    `{$IFDEF INVARIANT}` and it becomes a permanent DGROUP cost in the shipping
    binaries; hoist the ROUTINE out of it and the interface promises a body the
    stock build never compiles.
    """
    out, stack = [], []
    for l in lines:
        m = re.match(r'^\{\$(IFDEF|IFNDEF|ELSE|ENDIF)\s*[\w$]*\s*\}$', l.strip())
        if m and not l.startswith(' '):
            d = m.group(1)
            if d in ('IFDEF', 'IFNDEF'):
                stack.append(l.strip())
            elif d == 'ELSE' and stack:
                stack[-1] = '{$ELSE}'
            elif d == 'ENDIF' and stack:
                stack.pop()
        out.append(tuple(stack))
    return out


def wrap_ifdef(header, guards):
    """The header, inside the `{$IFDEF}` pairs that enclosed its definition."""
    if not guards:
        return header
    return "\n".join(list(guards) + [header] + ['{$ENDIF}' for _ in guards])


def headers_in(lines, lo, hi, want, dirs):
    """Full header text (joined continuation lines) of each wanted routine."""
    out, seen = [], set()
    i = lo - 1
    while i < hi:
        m = DECL.match(lines[i])
        if m and m.group(2) in want and m.group(2) not in seen and " forward" not in lines[i]:
            seen.add(m.group(2))
            h, guards = lines[i], dirs[i]
            while h.count("(") != h.count(")") and i + 1 < hi:
                i += 1
                h += "\n" + lines[i]
            out.append(wrap_ifdef(h, guards))
        i += 1
    missing = want - seen
    if missing:
        sys.exit("routines not found among the extracted lines: " + ", ".join(sorted(missing)))
    return out


def decl_names(line):
    """The identifiers a col-2 declaration declares; [] if it is not one.

    The names run to the first `:` outside every { } comment and string literal,
    so `CaretLine, CaretCol: Integer;` declares two and a trailing
    `{ target: line, byte }` comment cannot be mistaken for the type.
    """
    depth, instr, k = 0, False, 0
    while k < len(line):
        c = line[k]
        if depth > 0:
            if c == '{':
                depth += 1
            elif c == '}':
                depth -= 1
        elif instr:
            if c == "'":
                if k + 1 < len(line) and line[k + 1] == "'":
                    k += 1
                else:
                    instr = False
        elif c == '{':
            depth += 1
        elif c == "'":
            instr = True
        elif c == ':':
            names = []
            for part in line[:k].split(','):
                if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', part.strip()):
                    return []
                names.append(part.strip())
            return names
        k += 1
    return []


def pick_hoist(lines, lo, hi, want, inside, is_comment):
    """Span indices to lift into the interface: each named entry plus its comment.

    A declaration that declares several names at once (`CaretLine, CaretCol:`) moves
    whole or not at all -- the interface cannot carry half a declaration. If only
    some of its names are exported, that has to be split in the source first.
    """
    want, picked, partial = set(want), set(), []
    for i in range(lo - 1, hi):
        if inside[i] or not lines[i].startswith('  '):
            continue
        names = decl_names(lines[i])
        if not names or not (set(names) & want):
            continue
        if set(names) <= want:
            picked.update(range(comment_above(lines, i, is_comment), decl_end(lines, i) + 1))
        else:
            partial.append('line %d: %s' % (i + 1, ', '.join(sorted(set(names) - want))))
    if partial:
        sys.exit("export-vars sharing a declaration with un-exported ones -- split "
                 "these in the source first:\n  " + "\n  ".join(partial))
    return picked


def hoist_block(lines, lo, hi, picked, dirs):
    """The hoisted lines, with the section keyword and {$IFDEF} pairs they need.

    Two things have to travel with a lifted declaration or the unit does not
    compile, or compiles into the wrong thing:

      * its `var` / `const` section keyword -- the interface section is empty
        until one appears;
      * its `{$IFDEF}` guard -- a declaration lifted out of `{$IFDEF INVARIANT}`
        becomes a permanent DGROUP cost in the shipping binaries.

    So each entry carries the stack of column-0 directives and the column-0
    section keyword enclosing it, and the emitter opens and closes them as the
    context changes.
    """
    picked, entries, section = set(picked), [], None
    for i in range(lo - 1, hi):
        if i not in picked:
            if re.match(r'^(var|const|type)\s*$', lines[i]):
                section = lines[i].strip()
            continue
        entries.append((lines[i], dirs[i], section))

    out, cur_if, cur_sec = [], (), None
    for l, ifdef, sec in entries:
        common = 0
        while common < len(cur_if) and common < len(ifdef) and cur_if[common] == ifdef[common]:
            common += 1
        for _ in cur_if[common:]:
            out.append('{$ENDIF}')
        for d in ifdef[common:]:
            out.append(d)
        if sec != cur_sec or len(ifdef) > len(cur_if):
            out.append(sec or 'var')
        out.append(l)
        cur_if, cur_sec = ifdef, sec
    for _ in cur_if:
        out.append('{$ENDIF}')
    return out


def drop_exported_forwards(lines, exported):
    """Delete `... forward;` declarations of names the unit now exports.

    A unit interface already makes the name visible to its own implementation, so a
    `forward` for the same name in the body is one name declared twice -- FPC says
    `Function is already declared Public/Forward` and stops. Forwards of PRIVATE
    names still matter (the file's declared-before-used chain) and stay.
    """
    out, dropped = [], []
    for l in lines:
        m = DECL.match(l)
        if m and m.group(2) in exported and re.search(r"\bforward\s*;\s*$", l):
            dropped.append(m.group(2))
            continue
        out.append(l)
    return out, dropped


def strip_empty_sections(body):
    """Drop a column-0 var/const/type keyword with no entries left under it."""
    out = []
    for i, l in enumerate(body):
        if re.match(r"^(var|const|type)\s*$", l):
            j = i + 1
            while j < len(body) and (not body[j].strip() or body[j].lstrip().startswith("{")
                                     or body[j].lstrip().startswith("}")):
                j += 1
            if j >= len(body) or not ANYENTRY.match(body[j]):
                continue
        out.append(l)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--unit", required=True)
    ap.add_argument("--routines")
    ap.add_argument("--range")
    ap.add_argument("--export-vars", default="")
    ap.add_argument("--export-fns", default="")
    ap.add_argument("--iface-uses", default="mdstate")
    ap.add_argument("--header")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    lines = open(SRC, encoding="utf-8").read().split("\n")
    before = list(lines)
    inside = routine_interiors(lines)
    is_comment = comment_only(lines)
    dirs = directive_stack(lines)
    ev = [n for n in a.export_vars.split(",") if n]
    ef = [n for n in a.export_fns.split(",") if n]

    if a.range:
        lo, hi = (int(x) for x in a.range.split(","))
        spans = [(lo, hi)]
        picked = pick_hoist(lines, lo, hi, ev, inside, is_comment)
        found = {n for i in picked if not inside[i] for n in decl_names(lines[i])}
        lost = sorted(set(ev) - found)
        if lost:
            sys.exit("export-vars never matched a declaration in the span: "
                     + ", ".join(lost))
        hoisted = hoist_block(lines, lo, hi, picked, dirs)
        body = strip_empty_sections([lines[i] for i in range(lo - 1, hi) if i not in picked])
        decl_lo, decl_hi = lo, hi
    else:
        names = {l.strip() for l in open(a.routines, encoding="utf-8")
                 if l.strip() and not l.startswith("#")}
        spans, starts, sel = [], {}, set()
        for i, l in enumerate(lines, 1):
            m = DECL.match(l)
            if m and " forward" not in l and m.group(2) in names:
                starts[m.group(2)] = i
        missing = names - set(starts)
        if missing:
            sys.exit("NOT FOUND: " + ", ".join(sorted(missing)))
        for s in sorted(starts.values()):
            # `b` is a 1-based line number here and comment_above works in 0-based
            # indices: pass and take one back, or the lookup starts on the header
            # itself and the routine's comment block is silently left behind.
            b = s
            while True:
                nb = comment_above(lines, b - 1, is_comment) + 1
                if nb == b:
                    break
                b = nb
            # The routine ends on the line before the next header: `e` is that next
            # header's 1-based line, so the last line owned here is e-1, not e.
            e = len(lines)
            for j in range(s, len(lines)):
                if DECL.match(lines[j]):
                    e = j
                    break
            last = e - 1
            while last > b and not lines[last - 1].strip():
                last -= 1
            spans.append((b, last))
            sel.update(range(b - 1, last))
        hoisted = []
        body = [lines[i] for i in sorted(sel)]
        decl_lo = min(s for s, _ in spans)
        decl_hi = max(e for _, e in spans)

    body, dropped = drop_exported_forwards(body, set(ef))
    decls = headers_in(lines, decl_lo, decl_hi, set(ef), dirs) if ef else []

    head = (open(a.header, encoding="utf-8").read().rstrip("\n").split("\n") if a.header else
            ["{ TODO: what this unit is responsible for. }", "unit %s;" % a.unit, "",
             "{$mode objfpc}{$H+}", "", "interface", "", "uses %s;" % a.iface_uses, ""])
    out = list(head)
    if hoisted:
        out += [""] + hoisted + [""]
    out += [x for d in decls for x in d.split("\n")] + ["", "implementation", ""] + body + ["", "end.", ""]

    if a.dry_run:
        print("ranges: " + ", ".join("%d-%d" % s for s in spans))
        print("hoisted to the interface (%d):" % len(hoisted))
        for h in hoisted:
            print("   |" + h)
        print("interface declarations (%d):" % len(decls))
        for d in decls:
            print("   |" + d.replace("\n", "\n   |"))
        print("unit lines: %d   markit.pas: %d -> %d"
              % (len(out) + sum(d.count("\n") for d in decls), len(before),
                 len(before) - sum(hi - lo + 1 for lo, hi in spans)))
        return

    unit_path = os.path.join(REPO, "dos", a.unit.lower() + ".pas")
    open(unit_path, "w", encoding="utf-8").write("\n".join(out))

    drop = set()
    for lo, hi in spans:
        drop.update(range(lo - 1, hi))
    rest = [l for i, l in enumerate(lines) if i not in drop]
    rest, d2 = drop_exported_forwards(rest, set(ef))
    dropped += d2
    unit = a.unit.lower()
    for i, l in enumerate(rest):
        if l.startswith("uses ") and re.search(r"\b%s\b;" % unit, l) is None:
            rest[i] = re.sub(r";$", ", %s;" % unit, l)
            break
    open(SRC, "w", encoding="utf-8").write("\n".join(rest))

    asset = {l.rstrip() for l in before} | {l.strip() for l in before}
    exempt = set(head) if a.header else set()
    for d in decls:
        exempt.update(d.split("\n"))
    exempt |= {"implementation", "end.", "var", ""}
    stripped = {e.strip() for e in exempt}
    miss = [l for l in out
            if l.strip() and l.rstrip() not in asset and l.strip() not in asset
            and l not in exempt and l.strip() not in stripped]
    print("unit:       %s (%d lines)" % (unit_path, len(out)))
    print("moved:      %d lines from %d span(s)"
          % (sum(hi - lo + 1 for lo, hi in spans), len(spans)))
    print("markit.pas: %d -> %d lines" % (len(before), len(rest)))
    print("forwards:   %s" % (", ".join(dropped) if dropped else "none"))
    print("verbatim:   %d line(s) absent from the pre-move file (0 = pure move)" % len(miss))
    for m in miss[:15]:
        print("   NOT VERBATIM:" + m)
    sys.exit(1 if miss else 0)


if __name__ == "__main__":
    main()
