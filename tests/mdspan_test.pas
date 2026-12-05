(*!
 * mdspan_test - differential gate for core/mdspan.pas (native build only).
 *
 * WHY: mdspan is a NEW display-only scanner with no prior behaviour to diff
 * against, so the gate is a hand-verified golden: each case's expected spans
 * were worked out by hand from the CommonMark 0.31.2 rules (the scanner is a
 * tolerant, mid-typing-tolerant approximation, not a spec parser). If a case
 * ever changes, read the diff and put the case number and why in the commit.
 *
 * RUN (from the repo root; a stale .ppu is a trap, so -B):
 *   fpc -Cr -Co -Ci -B -Fu"$PWD/core" -FE<tmp> tests/mdspan_test.pas
 *   <tmp>/mdspan_test            # compare vs tests/mdspan_golden.txt
 *   <tmp>/mdspan_test gen > tests/mdspan_golden.txt   # regenerate (read every diff)
 !*)
{$mode objfpc}{$H+}
program mdspan_test;

uses
  mdspan, SysUtils;

var
  gOut: string;

procedure W(const s: string);
begin
  gOut := gOut + s;
end;

function RoleName(r: TSpanRole): string;
begin
  case r of
    rsText: Result := 'text';
    rsMarker: Result := 'marker';
    rsCode: Result := 'code';
    rsFence: Result := 'fence';
    rsHeading: Result := 'head';
    rsStrong: Result := 'strong';
    rsEmph: Result := 'emph';
    rsLinkText: Result := 'ltext';
    rsLinkDest: Result := 'ldest';
    rsAutolink: Result := 'autolink';
    rsUrl: Result := 'url';
    rsHtml: Result := 'html';
  else
    Result := '?';
  end;
end;

{ Scan a fresh sequence of lines (fence state resets per case); one output line
  per input line: the spans as start-end:role, or "-" when the line has none. }
procedure AddLine(const lines: array of string);
var
  fence: TFenceState;
  sp: array[0..127] of TSpan;
  n, i, j: Integer;
begin
  fence.InFence := False;
  fence.FenceChar := #0;
  fence.FenceLen := 0;
  for i := Low(lines) to High(lines) do
  begin
    n := MdScanLine(PChar(lines[i]), Length(lines[i]), fence, @sp[0], 128);
    if n = 0 then
      W('  -' + #10)
    else
    begin
      for j := 0 to n - 1 do
      begin
        if j > 0 then
          W(' ');
        W(IntToStr(sp[j].Start) + '-' + IntToStr(sp[j].Finish) + ':' +
          RoleName(sp[j].Role));
      end;
      W(#10);
    end;
  end;
end;

procedure T(const num: Integer; const lines: array of string);
begin
  W('=== ' + IntToStr(num) + ' ===' + #10);
  AddLine(lines);
end;

function ReadAll(const path: string): string;
var
  f: TextFile;
  line: string;
begin
  Result := '';
  AssignFile(f, path);
  Reset(f);
  while not Eof(f) do
  begin
    ReadLn(f, line);
    Result := Result + line + #10;
  end;
  CloseFile(f);
end;

var
  mode: string;
  gold: string;
  i: Integer;
begin
  mode := '';
  if ParamCount >= 1 then
    mode := ParamStr(1);

  { --- fenced code (cross-line state) --- }
  T(1, ['```', 'code here', '```']);
  T(2, ['~~~', 'tilde body', '~~~']);
  T(3, ['```python', 'print(1)', '```']);
  T(4, ['```', 'still code']);          { unterminated: state stays open }
  T(5, ['``']);                          { 2 backticks is not a fence }
  T(6, ['```js', 'x', '```   ']);        { closer with trailing spaces }
  T(7, ['a ``` b']);                     { backticks mid-line are not a fence }

  { --- ATX headings --- }
  T(8, ['# Hello']);
  T(9, ['### Title']);
  T(10, ['#NoSpace']);                   { no space after # is not a heading }
  T(11, ['####### seven']);              { 7 hashes is not a heading }
  T(12, ['   # three spaces']);
  T(13, ['    # four spaces']);          { 4 spaces of indent is not a heading }

  { --- inline code --- }
  T(14, ['`code`']);
  T(15, ['``a`b``']);                    { double-backtick span }
  T(16, ['unmatched ` here']);
  T(17, ['a `b` c `d` e']);

  { --- autolinks --- }
  T(18, ['<http://x.com>']);
  T(19, ['<user@host>']);
  T(20, ['<not a url>']);                { spaces: an HTML tag, not an autolink }
  T(21, ['3 < 5']);                      { < then digit/space: text }

  { --- raw HTML --- }
  T(22, ['<br>']);
  T(23, ['<div class=' + #$22 + 'x' + #$22 + '>']);
  T(24, ['</div>']);
  T(25, ['<!-- comment -->']);
  T(26, ['<!-- unterminated']);
  T(27, ['<?php echo 1; ?>']);
  T(28, ['<![CDATA[>&<]]>']);

  { --- links --- }
  T(29, ['[text](url)']);
  T(30, ['[text]']);                     { shortcut reference }
  T(31, ['[text][ref]']);
  T(32, ['unmatched [ here']);
  T(33, ['[a](b) and [c](d)']);

  { --- bare URLs --- }
  T(34, ['see www.example.com']);
  T(35, ['http://x.com/path']);
  T(36, ['xwww.com']);                   { glued to a word: not a URL }
  T(37, ['mailto:a@b.c']);

  { --- emphasis / strong --- }
  T(38, ['**bold**']);
  T(39, ['*emph*']);
  T(40, ['__bold__']);
  T(41, ['_emph_']);
  T(42, ['unmatched * here']);
  T(43, ['a **b** and *c* d']);

  { --- bullets vs emphasis --- }
  T(44, ['* item']);                     { line-initial "* " is a bullet }
  T(45, ['* **bold** item']);

  { --- combinations and plain text --- }
  T(46, ['a `code` and **bold**']);
  T(47, ['# Head with `code`']);         { heading: whole line, code not split }
  T(48, ['']);                           { empty line }
  T(49, ['plain text']);

  if mode = 'gen' then
    Write(gOut)
  else
  begin
    gold := ReadAll('tests/mdspan_golden.txt');
    if gOut = gold then
    begin
      WriteLn('mdspan: IDENTICAL (', IntToStr(Length(gOut)), ' bytes)');
      Halt(0);
    end
    else
    begin
      WriteLn('mdspan: MISMATCH');
      i := 1;
      while (i <= Length(gOut)) and (i <= Length(gold)) and
            (gOut[i] = gold[i]) do
        Inc(i);
      WriteLn('first difference at byte ', IntToStr(i));
      Halt(1);
    end;
  end;
end.
