(*!
 * Differential corpus - the no-behaviour-change gate (native build only).
 *
 * WHY THIS EXISTS. The 652-example conformance suite proves spec conformance,
 * which is a subset of identical behaviour (rules.md gotcha 101). Two
 * independent copies of a grammar can disagree everywhere the spec has no
 * example and 652/652 stays green - that is exactly how the two
 * link-reference-definition parsers drifted apart on bare-destination
 * parentheses, and it is why this harness was written. It is the gate that
 * priced and then checked the merges of the two HTML grammars and the two
 * reference-definition parsers.
 *
 * WHAT IT DOES. Renders 187 inputs through the engine - each one aimed at a
 * branch the spec does not exercise - plus the project's own sample document,
 * and writes the whole thing as one stream. Output must be byte-identical
 * before and after a refactor that claims to preserve behaviour. If it is not,
 * the refactor changed behaviour and must not be committed on the strength of
 * 652/652 alone.
 *
 * RUN IT (from the repo root; a fresh dir avoids a stale .ppu - gotcha on the
 * conformance suite applies here too):
 *
 *   D=$(mktemp -d); fpc -Cr -Co -Ci -Fu"$PWD/core" -FE"$D" tests/corpus_test.pas \
 *     && "$D/corpus_test" sample.md > /tmp/corpus.out
 *   cmp /tmp/corpus.out tests/corpus_golden.txt && echo IDENTICAL
 *
 * ⚠ `sample.md` is ARGUMENT 1 and case 156 renders it, so the golden is only
 * reproducible with the same sample document. Pass it, always.
 *
 * CHANGING THE GOLDEN. Only when a deliberate behaviour change was approved,
 * and then regenerate and read every diff: `"$D/corpus_test" sample.md >
 * tests/corpus_golden.txt`. A golden change with unexamined diffs is not a
 * pass. When a golden legitimately moves, record the case numbers and why in
 * the commit message.
 *
 * ADDING CASES. Extend the corpus BEFORE refactoring a shared scanner, not
 * after - adding the CDATA-in-link-label cases before the HTML-grammar merge
 * is what made that merge checkable at all. Any input that distinguishes two
 * code paths which are about to be unified belongs here first.
 *
 * All inputs are built with #10 / #9 / #$27 concatenation - FPC forbids a
 * literal newline inside a string literal (rules.md gotcha 66), and single
 * quotes are written as #$27 to keep the file free of shell-quoting hazards.
 *!*)
{$mode objfpc}{$H+}
program corpus_test;

uses
  cmark;

const
  SQ = #$27;

var
  gOut: string;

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
    b := p^.Parse(md);
    RenderBlockToStream(b, @WriteStr);
  finally
    Dispose(p);
  end;
  Result := gOut;
end;

procedure T(const n: Integer; const md: string);
begin
  Write('=== ', n, ' ===');
  Write(#10);
  Write(RenderDoc(md));
end;

var
  s: string;
  f: file;

begin
  { ---- inline HTML: every branch of the grammar ------------------------- }
  T(1, 'a <!-- c --> b');
  T(2, 'a <!--> b');
  T(3, 'a <!---> b');
  T(4, 'a <!-- -- --> b');
  T(5, 'a <!-- - --> b');
  T(6, 'a <!--->-> b');
  T(7, 'a <!--unterminated b');
  T(8, 'a <!--> b <!---> c <!-- d --> e');
  T(9, '<![CDATA[>&<]]>');
  T(10, 'foo <![CDATA[>&<]]> bar');
  T(11, '<![CDATA[]]>');
  T(12, '<![CDATA[x]]');
  T(13, '<![CDATA[x]]>y');
  T(14, '<!DOCTYPE html>');
  T(15, '<!doctype x y z>');
  T(16, '<! >');
  T(17, '<!>');
  T(18, '<?php echo 1; ?>');
  T(19, '<? ?>');
  T(20, 'a <?b?> c');
  T(21, '<?x?>y<?z?>');
  T(22, '<? unterminated');
  T(23, '<?a?><!b><?c?>');
  T(24, '<span>a</span>');
  T(25, '<span class="x">a</span>');
  T(26, '<span class = "x" >a</span>');
  T(27, '<span class=x>a</span>');
  T(28, '<span class=' + SQ + 'x' + SQ + '>a</span>');
  T(29, '<span class=>a</span>');
  T(30, '<span class= >a</span>');
  T(31, '<span class="x>a</span>');
  T(32, '<span class="x>a<' + '/span>');
  T(33, '<span data-a="1" data-b=' + SQ + '2' + SQ + ' data-c=3 >x</span >');
  T(34, '</span>');
  T(35, '</span >');
  T(36, '</span->');
  T(37, '</-span>');
  T(38, '<span' + #10 + 'x>');
  T(39, '<a href="x">y</a> and <em>z</em>');
  T(40, '<span a="1" b=>x');
  T(41, '<span a="1" b ="2">x');
  T(42, '<span a=`x`>y');
  T(43, '<span a="x" b="y" c="z">w</span>');
  T(44, 'a < b > c');
  T(45, '<>');
  T(46, '</>');
  T(47, '<3>');
  T(48, '<_a>');
  T(49, '<a:b c:d="e">x</a:b>');
  T(50, '<span a=1 b=2 c=3 d=4 e=5>');
  { autolinks share ScanHtmlEnd with the above }
  T(51, '<http://example.com/>');
  T(52, '<mailto:a@b.com>');
  T(53, '<a@b.com>');
  T(54, 'a <http://x.com/> b');
  T(55, '<HTTP://EXAMPLE.COM/>');
  T(56, '<http://example.com?foo=bar>');
  T(57, '<foo@bar>');
  { ---- HTML blocks: every type, and the block/inline grammar split ------ }
  T(58, '<div>' + #10 + 'a' + #10 + '</div>');
  T(59, '<div>' + #10 + 'a' + #10);
  T(60, '<pre><code>x</code></pre>');
  T(61, '<!-- c' + #10 + 'more' + #10 + '-->');
  T(62, '<![CDATA[' + #10 + 'x' + #10 + ']]>');
  T(63, '<?php' + #10 + 'x' + #10 + '?>');
  T(64, '<!DOCTYPE html>' + #10 + 'x');
  T(65, '<div>' + #10 + #10 + 'x');
  T(66, '<div>x</div>' + #10 + #10 + 'para');
  T(67, 'para' + #10 + '<div>' + #10 + 'x' + #10 + '</div>');
  T(68, '  <div>' + #10 + '  x' + #10 + '  </div>');
  T(69, '   <div>' + #10 + 'x');
  T(70, '<div class="a">' + #10 + 'x');
  T(71, '<span>' + #10 + 'x' + #10 + '</span>');
  T(72, '<h1>x</h1>');
  T(73, '<h1>x</h1>' + #10 + 'para');
  T(74, '<h1>x' + #10 + 'y');
  T(75, '<h1>x' + #10 + 'y' + #10 + '</h1>');
  T(76, '<h1>');
  T(77, '<h1>x' + #10 + #10 + 'y');
  T(78, '<h7>x</h7>');
  T(79, '<h1x>y');
  T(80, '</div>' + #10 + 'x');
  T(81, '</div >x');
  T(82, '</ div>');
  T(83, '<foo>' + #10 + 'x' + #10 + '</foo>');
  T(84, '<foo bar=">' + #10 + 'x');
  T(85, '<div><!-- x -->' + #10 + 'y');
  T(86, '<div>' + #10 + '<!-- x -->' + #10 + 'y');
  T(87, '<style>' + #10 + 'a < b' + #10 + '</style>');
  T(88, '<script>' + #10 + 'if (a < b) {}' + #10 + '</script>');
  T(89, '<textarea>' + #10 + '  x' + #10 + '</textarea>');
  T(90, '<PRE>' + #10 + '  x' + #10 + '</PRE>');
  T(91, '<x>' + #10 + #10 + '</x>');
  { ---- link reference definitions, single-line and multi-line ----------- }
  T(92, '[foo]: /url' + #10 + #10 + '[foo]');
  T(93, '[foo]: /url "title"' + #10 + #10 + '[foo]');
  T(94, '[foo]: /url ' + #10 + '  "title"' + #10 + #10 + '[foo]');
  T(95, '[foo]:' + #10 + '  /url' + #10 + '  "title"' + #10 + #10 + '[foo]');
  T(96, '[foo' + #10 + ']:' + #10 + '  /url' + #10 + #10 + '[foo]');
  T(97, '[foo]: <url with space> "t"' + #10 + #10 + '[foo]');
  T(98, '[foo]: <url>' + #10 + #10 + '[foo]');
  T(99, '[foo]: url(1) "t"' + #10 + #10 + '[foo]');
  T(100, '[foo]: url(1' + #10 + '"t"' + #10 + #10 + '[foo]');
  T(101, '[foo]: )noturl' + #10 + #10 + '[foo]');
  T(102, '[foo]: url)more' + #10 + #10 + '[foo]');
  T(103, '[foo]:' + #10 + #10 + '[foo]');
  T(104, '[foo]: ' + #10 + #10 + '[foo]');
  T(105, '[]: /url' + #10 + #10 + '[foo]');
  T(106, '[foo]:: /url' + #10 + #10 + '[foo]');
  T(107, '[foo] : /url' + #10 + #10 + '[foo]');
  T(108, '[foo]: /url "t" x' + #10 + #10 + '[foo]');
  T(109, '[foo]: /url "t"  ' + #10 + #10 + '[foo]');
  T(110, '[foo]: /url "t"\' + #10 + #10 + '[foo]');
  T(111, '[foo]: /url "t1' + #10 + 't2"' + #10 + #10 + '[foo]');
  T(112, '[foo]: /url "t1' + #10 + #10 + 't2"' + #10 + #10 + '[foo]');
  T(113, '[foo]: /url (t1' + #10 + 't2)' + #10 + #10 + '[foo]');
  T(114, '[foo]: /url ' + SQ + 'sq' + SQ + #10 + #10 + '[foo]');
  T(115, '[foo]: /url "mix' + SQ + 'ed"' + #10 + #10 + '[foo]');
  T(116, '[*foo*]: /url' + #10 + #10 + '[*foo*]');
  T(117, '[foo\]]: /url' + #10 + #10 + '[foo\]]');
  T(118, '[foo[]: /url' + #10 + #10 + '[foo]');
  T(119, '[foo]: /url' + #10 + '[bar]: /url2' + #10 + #10 + '[foo][bar]');
  T(120, '[foo]: /url' + #10 + '[foo]: /url2' + #10 + #10 + '[foo]');
  T(121, '[foo]: /url "a' + #10 + 'b"' + #10 + #10 + '[foo]');
  T(122, '[foo]: ' + #10 + ' <u> ' + #10 + ' "t"' + #10 + #10 + '[foo]');
  T(123, '> [foo]:' + #10 + '> /url' + #10 + #10 + '[foo]');
  T(124, '- [foo]:' + #10 + '  /url' + #10 + #10 + '[foo]');
  T(125, '[foo]: /url' + #10 + '[foo] [bar]');
  T(126, '[foo]:' + #9 + '/url' + #10 + #10 + '[foo]');
  T(127, '[  FOO  ]: /url' + #10 + #10 + '[foo]');
  T(128, '[foo]: /url' + #10 + '"t"' + #10 + #10 + '[foo]');
  T(129, '[foo]: /url' + #10 + '"t"' + #10 + 'junk' + #10 + #10 + '[foo]');
  T(130, '[foo]:' + #10 + '/url' + #10 + '"t"' + #10 + '[bar]: /b' + #10 + #10 + '[foo][bar]');
  { ref defs that must NOT consume the following line }
  T(131, '[foo]: /url' + #10 + '# head' + #10 + #10 + '[foo]');
  T(132, '[foo]:' + #10 + '/url' + #10 + '# head' + #10 + #10 + '[foo]');
  T(133, '[foo]: /url' + #10 + '- a' + #10 + #10 + '[foo]');
  T(134, '[foo]: /url "t"' + #10 + 'para' + #10 + #10 + '[foo]');
  { ---- heading levels / list starts: the IntToStrLocal concat sites ----- }
  T(135, '# h1' + #10 + '## h2' + #10 + '###### h6' + #10 + '####### h7');
  T(136, '3. a' + #10 + '4. b');
  T(137, '10. a' + #10 + '11. b');
  T(138, '99. a' + #10 + '100. b');
  T(139, '1. a' + #10 + '   ' + #10 + '2. b');
  T(140, '0. a' + #10 + '1. b');
  T(141, '2147483647. a' + #10 + 'b');
  T(142, '1) a' + #10 + '10) b');
  T(143, '1000000. a');
  T(144, '* a' + #10 + '* 10. b');
  { ---- block-tag blob: IsBlockTagName concat site ---------------------- }
  T(145, '<search>x</search>');
  T(146, '<searchinput>x');
  T(147, '<hgroup>x');
  T(148, '<h1>x');
  T(149, '<p>x');
  T(150, '<param x="1">y');
  T(151, '<track>x');
  T(152, '<search>x' + #10 + #10 + 'para');
  { ---- mixed documents that hit several sites at once ------------------ }
  { ---- inline HTML skipped inside link labels: exercises ScanHtmlEnd's
    per-branch return offsets (i+1 / i / i+2), which is exactly where a naive
    grammar unification would silently change behaviour ------------------- }
  T(157, '[<![CDATA[x]]>]');
  T(158, '[a <![CDATA[b]]> c]' + #10 + #10 + '[a]');
  T(159, '[<![CDATA[x]]>]' + #10 + #10 + '[x]');
  T(160, '[<!-- x -->]');
  T(161, '[<?y ?>]');
  T(162, '[<!D>]');
  T(163, '[<b>]');
  T(164, '[<b>text</b>]');
  T(165, '![<![CDATA[x]]>]');
  T(166, '[a<![CDATA[x]]>]');
  T(167, '[<![CDATA[x]]>b]');
  T(168, '[<![CDATA[]]>]');
  T(169, '[<!-->-->]');
  T(170, '[`<![CDATA[x]]>`]');
  T(171, '[<![CDATA[x]]>`t`]');
  T(172, '[x]' + #10 + #10 + '[x]: /u "t<![CDATA[y]]>u"');
  { ---- ref def destination paren rules --------------------------------- }
  T(173, '[a]: b)c' + #10 + #10 + '[a]');
  T(174, '[a]: (b)c' + #10 + #10 + '[a]');
  T(175, '[a]: b(c)d' + #10 + #10 + '[a]');
  T(176, '[a]: b((c))d' + #10 + #10 + '[a]');
  T(177, '[a]: b(c' + #10 + '"t"' + #10 + #10 + '[a]');
  T(178, '[a]:' + #10 + 'b)c' + #10 + #10 + '[a]');
  { ---- HTML block vs inline HTML boundary ----------------------------- }
  T(179, '<!-- x -->' + #10 + '*a*');
  T(180, '<!-- x -->*a*');
  T(181, '<![CDATA[x]]>*a*');
  T(182, 'a <!-- x --> *a*');
  T(183, '<b>*a*</b>');
  T(184, '<b>x</b>*a*');
  T(185, '<!DOCTYPE html>*a*');
  T(186, '<?php ?>*a*');
  T(187, '<!-- x --><b>t</b>');
  { ---- mixed documents that hit several sites at once ------------------ }
  T(153, #10 + '<div>' + #10 + '<!-- c -->' + #10 + '<![CDATA[x]]>' + #10 + '<?y?>' + #10 + '<!z>' + #10 + '</div>' + #10 + #10 + '## Head' + #10 + #10 + '5. [a][r]' + #10 + #10 + '[r]: /u "t"');
  T(154, StringOfChar('x', 3000) + ' <b>bold</b> ' + StringOfChar('y', 3000));
  T(155, '<div>' + #10 + StringOfChar('z', 4000) + #10 + '</div>');
  { ---- the project's own sample document ------------------------------- }
  s := '';
  if ParamCount >= 1 then
  begin
    Assign(f, ParamStr(1));
    {$I-}
    Reset(f);
    {$I+}
    if IoResult = 0 then
    begin
      SetLength(s, FileSize(f));
      if Length(s) > 0 then BlockRead(f, s[1], Length(s));
      Close(f);
    end;
  end;
  T(156, s);
end.
