#!/usr/bin/env python3
"""Extract spec examples into a Pascal include file.

Reads a spec file (side-by-side examples in 32-backtick fences) and writes
an .inc containing AddTest(n, label, md, html) calls for a native
conformance harness.

Example block format in spec files:
    ```````````````````````````````` example          (or "example disabled",
                                                        or "example <tag>")
    <markdown input>
    .
    <expected HTML>
    ````````````````````````````````

The U+2192 (→) character represents a tab in both input and expected output.

Fence tags: "example disabled" blocks are examples the reference test
runner does not run; skip them with --skip-disabled (counted in the .inc
header). Tagged fences (e.g. "example autolink", "example table") emit
their tag as the label; untagged fences emit --label (default "base").
Harnesses gate on the label (the GFM gate runs every example whose label
is not "base"). --number-all numbers examples by position in the file
(skipped ones included) so numbers match the source file; without it
examples are numbered densely from --start. --skip-section drops examples
under sections whose header contains a substring (case-insensitive), e.g.
the footnote sections of the GFM extensions file, which are not part of
the GFM spec.
"""
import argparse

FENCE = "`" * 32 + " example"
CLOSE = "`" * 32


def pascal_str(s: str) -> str:
    """Encode a string as a Pascal expression preserving newlines exactly."""
    # Split into lines; emit each as a quoted literal joined by #10.
    lines = s.split("\n")
    # If the string ends with a newline, split() drops the final empty element;
    # reconstruct so we can re-emit the trailing newline.
    trailing_nl = s.endswith("\n") and len(lines) > 0 and lines[-1] == ""
    if trailing_nl:
        lines = lines[:-1]
    parts = []
    for ln in lines:
        esc = ln.replace("'", "''")
        parts.append("'" + esc + "'")
    expr = "#10".join(parts) if parts else "''"
    if trailing_nl:
        expr = (expr + "#10") if parts else "#10"
    return expr


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("spec", help="spec file to read")
    ap.add_argument("out", help=".inc file to write")
    ap.add_argument("--title", default="CommonMark spec 0.31.2",
                    help="suite name recorded in the .inc header")
    ap.add_argument("--start", type=int, default=1,
                    help="first example number to assign")
    ap.add_argument("--number-all", action="store_true",
                    help="number by position in the file (skipped examples "
                         "counted), so numbers match the source file")
    ap.add_argument("--label", default="base",
                    help="label for untagged examples; tagged examples emit "
                         "their fence tag")
    ap.add_argument("--skip-disabled", action="store_true",
                    help="skip 'example disabled' blocks")
    ap.add_argument("--skip-section", action="append", default=[],
                    help="skip examples under sections whose header contains "
                         "this substring (case-insensitive); repeatable")
    args = ap.parse_args()
    skip_sections = [x.lower() for x in args.skip_section]

    with open(args.spec, "r", encoding="utf-8") as f:
        lines = f.read().split("\n")

    def section_skipped(section: str) -> bool:
        return any(s in section.lower() for s in skip_sections)

    tests = []
    n_disabled = 0
    n_section = 0
    section = ""
    fence_no = 0
    i = 0
    n = len(lines)
    while i < n:
        ln = lines[i]
        if ln.startswith("#"):
            section = ln.strip()
        stripped = ln.strip()
        if stripped.startswith(FENCE):
            tag = stripped[len(FENCE):].strip()
            fence_no += 1
            j = i + 1
            block = []
            while j < n and lines[j].strip() != CLOSE:
                block.append(lines[j])
                j += 1
            sep = None
            for k, bl in enumerate(block):
                if bl == ".":
                    sep = k
                    break
            if sep is not None:
                md = "\n".join(block[:sep]) + "\n"
                html = "\n".join(block[sep + 1:]) + "\n"
                md = md.replace("\u2192", "\t")
                html = html.replace("\u2192", "\t")
                if tag == "disabled" and args.skip_disabled:
                    n_disabled += 1
                elif section_skipped(section):
                    n_section += 1
                else:
                    num = (args.start + fence_no - 1) if args.number_all \
                          else (args.start + len(tests))
                    tests.append((num, tag if tag else args.label, md, html))
            i = j + 1
        else:
            i += 1

    notes = []
    if n_disabled:
        notes.append("%d disabled skipped" % n_disabled)
    if n_section:
        notes.append("%d skipped by section" % n_section)
    note = (", " + ", ".join(notes)) if notes else ""

    with open(args.out, "w", encoding="utf-8") as out:
        out.write("(* Auto-generated by tools/gen_spec_data.py — do not edit. "
                  "%s, %d examples%s. *)\n" % (args.title, len(tests), note))
        for num, label, md, html in tests:
            out.write("AddTest(%d,\n  '%s',\n  %s,\n  %s);\n"
                      % (num, label, pascal_str(md), pascal_str(html)))

    print("wrote %d tests to %s (start=%d, disabled=%d, section=%d)"
          % (len(tests), args.out, args.start, n_disabled, n_section))


if __name__ == "__main__":
    main()
