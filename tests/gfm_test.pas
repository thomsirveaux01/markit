(*!
 * gfm_test.pas - GFM conformance harness (native build only): runs the pinned
 * GFM suite through the parser + renderer with flavourGFM and reports
 * pass/fail. Not a DOS binary.
 *
 * SOURCE (pin): github/cmark-gfm tag 0.29.0.gfm.13 (the latest release; backs
 * the public spec page). test/spec.txt and test/extensions.txt are
 * byte-identical at that tag and at master 7fe8904ee31fa24b772ae565c4908b1394850de6
 * (2026-11-18), verified at pin time. Files:
 *   tests/gfm_spec.txt  md5 cb49ef1d55cb3d52dec80733c6629980  (650 examples)
 *   tests/gfm_ext.txt   md5 06eccecde6a41588a22edd26c9e66270   (30 examples)
 *
 * GATE: 675 examples = 648 enabled spec.txt + 27 in-scope extensions.txt.
 * Excluded, with reason:
 *  - 3 extensions.txt examples under the "Footnote*" sections: footnotes are
 *    a cmark-gfm IMPLEMENTATION extension, not in the GFM spec (the spec
 *    defines GFM as "features supported in GitHub user content" and has
 *    exactly five (extension) sections: tables, task lists, strikethrough,
 *    autolinks, disallowed raw HTML).
 *  - 2 spec.txt "example disabled" task-list examples: superseded by the
 *    extensions.txt task-list examples. The two disagree on checkbox
 *    serialisation (disabled-first vs type-first); the spec examples were
 *    marked disabled in the very commit that added the tasklist extension
 *    (PR #94, 2018-12-02), and the reference implementation (tasklist.c),
 *    its active suite and GitHub's production rendering all agree on the
 *    type-first form, which the spec's own prose also uses. We follow
 *    extensions.txt: <input type="checkbox" disabled="" /> (checked:
 *    <input type="checkbox" checked="" disabled="" />), no CSS classes.
 *
 * The public spec page (github.github.com/gfm) is STALE relative to its own
 * repo: it shows the disabled task-list examples and extension examples that
 * have since moved to extensions.txt. Do not "fix" output toward the page.
 *
 * BASELINE (G0, no GFM support yet): 641/675 — the 9 enabled emphasis
 * examples (GFM collapses redundant same-type nesting) and 24 of the 27
 * extension examples fail; gate 655 (cell-count mismatch stays a paragraph)
 * and 669 (invalid emails are not autolinked) pass under CommonMark
 * behaviour already.
 *
 * RUN (from the repo root; fresh output dir, a stale .ppu is a trap):
 *   D=$(mktemp -d); fpc -Fu"$PWD/core" -Fu"$PWD/tests" -FE"$D" tests/gfm_test.pas \
 *     && "$D/gfm_test"
 * Regenerate the data (container or any Python 3):
 *   python3 tools/gen_spec_data.py tests/gfm_spec.txt tests/gfm_spec_data.inc \
 *     --title "GFM spec 0.29-gfm (cmark-gfm 0.29.0.gfm.13 @ 7fe8904)" --skip-disabled
 *   python3 tools/gen_spec_data.py tests/gfm_ext.txt tests/gfm_ext_data.inc \
 *     --title "GFM extensions (cmark-gfm 0.29.0.gfm.13 @ 7fe8904)" \
 *     --start 649 --skip-section footnote
 !*)
{$mode objfpc}{$H+}
program gfm_test;

uses
  cmark;

var
  gTests: array of record n: Integer; md, html: string; end;
  gCount: Integer;
  gOut: string;

function TrimRightLocal(const S: string): string; forward;

procedure AddTest(n: Integer; const md, html: string);
begin
  if gCount = Length(gTests) then
    SetLength(gTests, Length(gTests) + 64);
  gTests[gCount].n := n;
  gTests[gCount].md := md;
  gTests[gCount].html := html;
  Inc(gCount);
end;

procedure WriteStr(const S: string);
begin
  gOut := gOut + S;
end;

function RenderDoc(const md: string): string;
var
  p: PParser;
  b: PBlock;
begin
  gOut := '';
  New(p, Create);
  try
    p^.Flavor := flavorGFM;
    b := p^.Parse(md);
    RenderBlockToStream(b, @WriteStr, flavorGFM);
  finally
    Dispose(p);
  end;
  Result := TrimRightLocal(gOut);
end;

function TrimRightLocal(const S: string): string;
var
  i: Integer;
begin
  i := Length(S);
  while (i > 0) and (S[i] in [' ', #9, #10, #13]) do
    Dec(i);
  Result := Copy(S, 1, i);
end;

function QuotedStr(const S: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    c := S[i];
    if c = #10 then Result := Result + '\n'
    else if c = #9 then Result := Result + '\t'
    else if c = #13 then Result := Result + '\r'
    else Result := Result + c;
  end;
end;

var
  i: Integer;
  got, want: string;
  pass, fail: Integer;
begin
  {$I gfm_spec_data.inc}
  {$I gfm_ext_data.inc}
  pass := 0;
  fail := 0;
  for i := 0 to gCount - 1 do
  begin
    got := RenderDoc(gTests[i].md);
    want := TrimRightLocal(gTests[i].html);
    if got = want then
      Inc(pass)
    else
    begin
      Inc(fail);
      Writeln('FAIL example ', gTests[i].n);
      Writeln('  MD:   ', QuotedStr(gTests[i].md));
      Writeln('  WANT: ', QuotedStr(want));
      Writeln('  GOT:  ', QuotedStr(got));
    end;
  end;
  Writeln;
  Writeln('Total: ', gCount, '  Pass: ', pass, '  Fail: ', fail);
  if gCount > 0 then
    Writeln('Compliance: ', (pass * 10000 div gCount) div 100, '.', (pass * 10000 div gCount) mod 100, '%');
end.
