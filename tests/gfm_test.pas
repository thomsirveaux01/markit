(*!
 * gfm_test.pas - GFM conformance harness (native build only): runs the pinned
 * GFM suite through the parser + renderer with flavourGFM and reports
 * pass/fail. Not a DOS binary.
 *
 * SOURCE (pin): github/cmark-gfm tag 0.29.0.gfm.13 (the latest release; backs
 * the public spec page). test/spec.txt and test/extensions.txt are
 * byte-identical at that tag and at master 7fe8904ee31fa24b772ae565c4908b1394850de6
 * (2026-11-18), verified at pin time. Files:
 *   tests/gfm_spec.txt  md5 cb49ef1d55cb3d52dec80733c6629980  (672 examples)
 *   tests/gfm_ext.txt   md5 06eccecde6a41588a22edd26c9e66270   (30 examples)
 *
 * GATE: the 49 examples that assert GFM (extension) behaviour, all run under
 * flavourGFM; every one must pass:
 *   - 22 tagged spec.txt examples (number = position in gfm_spec.txt):
 *     table 198-205, strikethrough 491-492, autolink 621-631, tagfilter 652;
 *   - 27 in-scope extensions.txt examples (harness numbers 673-699).
 * This mirrors cmark-gfm's own CI (test/CMakeLists.txt): spec.txt runs each
 * example with only its per-example tag (untagged -> no extensions), and
 * extensions.txt runs with ALL extensions on.
 *
 * WHY NOT ALL 672 UNDER ONE FLAVOUR: the 648 untagged spec examples assert
 * BASE-LAYER (no-extension) behaviour. Nine of them are unsatisfiable under
 * flavourGFM: 610, 616, 619, 620 (spaced angle brackets and bare URLs/emails
 * must NOT link) directly contradict the tagged autolink examples 621-631,
 * which sit immediately after them and assert the same shapes MUST link; and
 * 140, 141, 142, 145, 147 assert raw <script>/<style> blocks, which tagfilter
 * escapes whenever it is active (i.e. in all GFM rendering). Under one
 * flavour the file is unsatisfiable by ANY conforming implementation - the
 * reference resolves it with per-example tags, and so do we.
 *
 * The 648 base-layer examples are still RUN (informational, flavourGFM);
 * the 9 failures above are expected and listed as such. Base-layer
 * compliance is the CM gate's job (tests/cm_test.pas, CM 0.31.2, 652/652).
 * Note the plain examples encode CM-0.29 core: 9 emphasis examples differ
 * from CM 0.31.2 (0.29 flattens redundant same-type nesting, 0.31.2 keeps
 * it nested) - a spec-version difference, not a defect; they pass under
 * flavourGFM because G1's flattening follows the 0.29-based GFM standard.
 *
 * Excluded from the data, with reason:
 *  - 3 extensions.txt examples under the "Footnote*" sections: footnotes are
 *    a cmark-gfm IMPLEMENTATION extension, not in the GFM spec (the spec
 *    defines GFM as "features supported in GitHub user content" and has
 *    exactly five (extension) sections: tables, task lists, strikethrough,
 *    autolinks, disallowed raw HTML).
 *  - 2 spec.txt "example disabled" task-list examples (279, 280): superseded
 *    by the extensions.txt task-list examples. The two disagree on checkbox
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
 * RUN (from the repo root; fresh output dir, a stale .ppu is a trap):
 *   D=$(mktemp -d); fpc -Fu"$PWD/core" -Fu"$PWD/tests" -FE"$D" tests/gfm_test.pas \
 *     && "$D/gfm_test"
 * Regenerate the data (container or any Python 3):
 *   python3 tools/gen_spec_data.py tests/gfm_spec.txt tests/gfm_spec_data.inc \
 *     --title "GFM spec 0.29-gfm (cmark-gfm 0.29.0.gfm.13 @ 7fe8904)" \
 *     --number-all --skip-disabled
 *   python3 tools/gen_spec_data.py tests/gfm_ext.txt tests/gfm_ext_data.inc \
 *     --title "GFM extensions (cmark-gfm 0.29.0.gfm.13 @ 7fe8904)" \
 *     --start 673 --label ext --skip-section footnote
 !*)
{$mode objfpc}{$H+}
program gfm_test;

uses
  cmark, SysUtils;

const
  { Base-layer examples whose no-extension expected output a GFM extension
    overrides under flavourGFM: 610/616/619/620 assert no-autolink (the tagged
    autolink examples 621+ assert the same shapes MUST link); 140/141/142/
    145/147 assert raw <script>/<style> blocks (tagfilter escapes them; each
    verified against cmark-gfm 0.29.0.gfm.13 with tagfilter active). }
  KnownBaseFails: array[0..8] of Integer =
    (140, 141, 142, 145, 147, 610, 616, 619, 620);

var
  gTests: array of record n: Integer; tag, md, html: string; end;
  gCount: Integer;
  gOut: string;

function TrimRightLocal(const S: string): string; forward;

procedure AddTest(n: Integer; const tag, md, html: string);
begin
  if gCount = Length(gTests) then
    SetLength(gTests, Length(gTests) + 64);
  gTests[gCount].n := n;
  gTests[gCount].tag := tag;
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

function IsKnownBaseFail(n: Integer): Boolean;
var
  k: Integer;
begin
  Result := False;
  for k := Low(KnownBaseFails) to High(KnownBaseFails) do
    if n = KnownBaseFails[k] then
      Result := True;
end;

var
  i, k: Integer;
  got, want, known: string;
  gatePass, gateFail, basePass, baseFail, baseUnexpected: Integer;
begin
  {$I gfm_spec_data.inc}
  {$I gfm_ext_data.inc}
  gatePass := 0;
  gateFail := 0;
  basePass := 0;
  baseFail := 0;
  baseUnexpected := 0;
  for i := 0 to gCount - 1 do
  begin
    got := RenderDoc(gTests[i].md);
    want := TrimRightLocal(gTests[i].html);
    { '<IGNORE>' is the reference's must-not-crash marker (harness 692): any
      output passes. }
    if (want = '<IGNORE>') or (got = want) then
    begin
      if gTests[i].tag = 'base' then
        Inc(basePass)
      else
        Inc(gatePass);
    end
    else if gTests[i].tag = 'base' then
    begin
      Inc(baseFail);
      if not IsKnownBaseFail(gTests[i].n) then
      begin
        Inc(baseUnexpected);
        Writeln('FAIL base-layer example ', gTests[i].n, ' (UNEXPECTED)');
        Writeln('  MD:   ', QuotedStr(gTests[i].md));
        Writeln('  WANT: ', QuotedStr(want));
        Writeln('  GOT:  ', QuotedStr(got));
      end;
    end
    else
    begin
      Inc(gateFail);
      Writeln('FAIL gate example ', gTests[i].n, ' (', gTests[i].tag, ')');
      Writeln('  MD:   ', QuotedStr(gTests[i].md));
      Writeln('  WANT: ', QuotedStr(want));
      Writeln('  GOT:  ', QuotedStr(got));
    end;
  end;
  known := '';
  for k := Low(KnownBaseFails) to High(KnownBaseFails) do
    known := known + IntToStr(KnownBaseFails[k]) + ' ';
  Writeln;
  Writeln('GFM gate (flavourGFM, tagged spec + extensions.txt): ',
          gatePass, '/', gatePass + gateFail);
  Writeln('Base-layer (flavourGFM, informational): ', basePass, '/',
          basePass + baseFail, '  expected failures: ', known);
  if baseUnexpected > 0 then
    Writeln('UNEXPECTED base-layer failures: ', baseUnexpected);
end.
