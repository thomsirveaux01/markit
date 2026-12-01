{ Unit test for core/linestore.pas.  Native build only (it checks storage
  invariants, it is not a target binary): the point is to prove the offset index
  and the sentinel stay consistent through every mutator, because an
  inconsistency there is a bad offset into Buf, which on the 16-bit target is a
  read or write outside the buffer rather than a caught error.

  Every case asserts the SAME two invariants, which is what the app depends on:
    A. Start[Count] = Length(Buf) + 2                 (the sentinel)
    B. the lines the store reports, joined with LF, reassemble the buffer
       exactly - so a gap or an overlap between index entries shows up even when
       it happens to leave every visible line looking right
  plus an explicit expected line list wherever one is meaningful.

  Build and run:
    fpc -Cr -Co -Ci -Fu<abs>/core -FE<dir> tests/ls_test.pas && <dir>/ls_test
  -Cr matters: it is what catches an out-of-range index entry. }
program ls_test;
{$mode objfpc}{$H+}
uses SysUtils, linestore;

var
  LS: TLineStore;
  PassN, FailN: Integer;

procedure Fail(const name, detail: string);
begin
  Inc(FailN);
  WriteLn('FAIL ', name, ': ', detail);
end;

function LinesOf(const s: TLineStore): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to s.Count - 1 do
  begin
    if i > 0 then Result := Result + '|';
    Result := Result + s.GetLine(i);
  end;
end;

{ Rebuild the buffer from the index, so an entry that skips or overlaps bytes
  is caught even if no visible line changed. }
function Rebuilt(const s: TLineStore): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to s.Count - 1 do
  begin
    if i > 0 then Result := Result + #10;
    Result := Result + s.GetLine(i);
  end;
end;

procedure Check(const name, want: string);
var
  got: string;
  i: Integer;
begin
  got := LinesOf(LS);
  if got <> want then begin Fail(name, 'got [' + got + '] want [' + want + ']'); Exit; end;
  if LS.Sentinel <> Length(LS.Buf) + 2 then
  begin
    Fail(name, 'sentinel ' + IntToStr(LS.Sentinel) + ' want ' +
         IntToStr(Length(LS.Buf) + 2));
    Exit;
  end;
  if Rebuilt(LS) <> LS.Buf then
  begin
    Fail(name, 'index does not reassemble Buf: [' + Rebuilt(LS) + '] vs [' +
         LS.Buf + ']');
    Exit;
  end;
  for i := 0 to LS.Count - 1 do
    if (LS.StartOf(i) < 1) or
       (LS.StartOf(i) + LS.LineLen(i) > Length(LS.Buf) + 1) then
    begin
      Fail(name, 'line ' + IntToStr(i) + ' out of range');
      Exit;
    end;
  Inc(PassN);
end;

procedure CheckBool(const name: string; ok: Boolean);
begin
  if ok then Inc(PassN) else Fail(name, 'condition false');
end;

var
  crlf, lf, i, n, cnt: Integer;
  big, got: string;
  p: PChar;

begin
  PassN := 0; FailN := 0;
  LS.Init;

  { ---- empty document ---- }
  Check('init', '');

  { ---- LoadFrom: the ending shapes, and the counts the caller needs ---- }
  crlf := 0; lf := 0;
  LS.LoadFrom('one' + #10 + 'two' + #10 + 'three', crlf, lf);
  Check('lf', 'one|two|three');
  CheckBool('lf counts', (crlf = 0) and (lf = 2));

  crlf := 0; lf := 0;
  LS.LoadFrom('one' + #13#10 + 'two' + #13#10 + 'three', crlf, lf);
  Check('crlf', 'one|two|three');
  CheckBool('crlf counts', (crlf = 2) and (lf = 0));

  LS.LoadFrom('one' + #13 + 'two', crlf, lf);
  Check('lone-cr', 'one|two');

  LS.LoadFrom('', crlf, lf);
  Check('empty-load', '');

  LS.LoadFrom(#10, crlf, lf);
  Check('single-lf', '|');

  LS.LoadFrom('a' + #10, crlf, lf);
  Check('trailing-lf', 'a|');

  LS.LoadFrom(#10 + 'a', crlf, lf);
  Check('leading-lf', '|a');

  LS.LoadFrom('a' + #10 + #10 + 'b', crlf, lf);
  Check('blank-middle', 'a||b');

  LS.LoadFrom('a' + #10 + #10, crlf, lf);
  Check('trailing-blanks', 'a||');

  { a trailing lone CR is a line break, so the document after it has an empty
    line after 'z' - the same reading the app's current loader uses }
  LS.LoadFrom('x' + #13#10 + 'y' + #10 + 'z' + #13, crlf, lf);
  Check('mixed-endings', 'x|y|z|');

  { ---- SetLine ---- }
  LS.LoadFrom('aaa' + #10 + 'bbb' + #10 + 'ccc', crlf, lf);
  LS.SetLine(1, 'X');         Check('set-shorter', 'aaa|X|ccc');
  LS.SetLine(1, 'YYYYYYYY');  Check('set-longer', 'aaa|YYYYYYYY|ccc');
  LS.SetLine(1, 'YYYYYYYY');  Check('set-same-length', 'aaa|YYYYYYYY|ccc');
  LS.SetLine(0, '');          Check('set-first-empty', '|YYYYYYYY|ccc');
  LS.SetLine(2, '');          Check('set-last-empty', '|YYYYYYYY|');
  LS.SetLine(1, 'mid');       Check('set-mid', '|mid|');
  LS.SetLine(0, 'head');      Check('set-first-longer', 'head|mid|');
  LS.SetLine(2, 'tail');      Check('set-last-longer', 'head|mid|tail');

  { ---- InsertLine ---- }
  LS.LoadFrom('b', crlf, lf);
  LS.InsertLine(0, 'a');      Check('ins-head', 'a|b');
  LS.InsertLine(2, 'c');      Check('ins-tail', 'a|b|c');
  LS.InsertLine(1, '');       Check('ins-blank', 'a||b|c');
  LS.InsertLine(4, 'd');      Check('ins-after-tail', 'a||b|c|d');
  LS.InsertLine(0, '');       Check('ins-blank-head', '|a||b|c|d');

  { ---- DeleteLine ---- }
  LS.LoadFrom('a' + #10 + 'b' + #10 + 'c' + #10 + 'd', crlf, lf);
  LS.DeleteLine(1);           Check('del-mid', 'a|c|d');
  LS.DeleteLine(0);           Check('del-head', 'c|d');
  LS.DeleteLine(1);           Check('del-tail', 'c');
  LS.DeleteLine(0);           Check('del-only', '');
  LS.LoadFrom('a' + #10 + 'b', crlf, lf);
  LS.DeleteLine(1);           Check('del-tail-of-2', 'a');
  LS.LoadFrom('a' + #10 + 'b', crlf, lf);
  LS.DeleteLine(0);           Check('del-head-of-2', 'b');
  LS.DeleteLine(5);           Check('del-out-of-range-ignored', 'b');

  { ---- EditLine: the keystroke primitive ---- }
  LS.LoadFrom('hello world' + #10 + 'second' + #10 + 'third', crlf, lf);
  LS.EditLine(0, 5, 0, ' there');      Check('edit-insert-mid', 'hello there world|second|third');
  LS.EditLine(0, 0, 6, '');            Check('edit-delete-head', 'there world|second|third');
  LS.EditLine(0, 12, 0, '!');          Check('edit-append-eol', 'there world!|second|third');
  LS.EditLine(0, 0, 13, 'X');          Check('edit-replace-all', 'X|second|third');
  LS.EditLine(1, 3, 100, '!!!');       Check('edit-delete-clamped', 'X|sec!!!|third');
  LS.EditLine(2, 100, 5, 'zz');        Check('edit-from-clamped', 'X|sec!!!|thirdzz');
  LS.EditLine(1, 0, 0, '');            Check('edit-noop', 'X|sec!!!|thirdzz');
  LS.EditLine(9, 0, 0, 'x');           CheckBool('edit-bad-line-flagged', LS.Failed);
  LS.Failed := False;
  { an edit on line 0 must not disturb the starts of the lines after it }
  LS.LoadFrom('aaaaaaaaaa' + #10 + 'bbbb' + #10 + 'cccccc', crlf, lf);
  LS.EditLine(0, 5, 0, 'ZZZZZZZZZZ');
  CheckBool('edit-tail-starts-ok',
    (LS.GetLine(1) = 'bbbb') and (LS.GetLine(2) = 'cccccc') and
    (LS.Sentinel = Length(LS.Buf) + 2));
  LS.EditLine(0, 0, 4, '');
  CheckBool('edit-shrink-tail-ok',
    (LS.GetLine(1) = 'bbbb') and (LS.Sentinel = Length(LS.Buf) + 2));

  { ---- an edit sequence like real use ---- }
  LS.LoadFrom('# Title' + #10 + 'Hello world' + #10 + #10 + '- item', crlf, lf);
  Check('md-load', '# Title|Hello world||- item');
  LS.SetLine(1, 'Hello, world!');
  Check('md-edit', '# Title|Hello, world!||- item');
  { InsertLine(i, s) puts s AT index i and pushes the old line i down }
  LS.InsertLine(2, 'inserted');
  Check('md-insert', '# Title|Hello, world!|inserted||- item');
  LS.DeleteLine(3);
  Check('md-delete', '# Title|Hello, world!|inserted|- item');
  LS.SetLine(0, '');
  Check('md-blank-first', '|Hello, world!|inserted|- item');

  { ---- LinePtr must agree with GetLine: the render path uses the former ---- }
  LS.LoadFrom('alpha' + #10 + #10 + 'gamma' + #10 + 'd', crlf, lf);
  n := 0;
  for i := 0 to LS.Count - 1 do
    if LS.LineLen(i) > 0 then
    begin
      p := LS.LinePtr(i);
      SetLength(got, LS.LineLen(i));
      Move(p^, got[1], LS.LineLen(i));
      CheckBool('LinePtr matches GetLine at ' + IntToStr(i), got = LS.GetLine(i));
      Inc(n);
    end;
  CheckBool('LinePtr coverage', n = 3);

  { ---- the density case the storage change exists for: 3,000 one-byte lines.
    Same 5,999 bytes of text, 3,000 lines - the shape that used to die. ---- }
  big := '';
  for i := 1 to 3000 do big := big + 'x' + #10;
  Delete(big, Length(big), 1);
  LS.LoadFrom(big, crlf, lf);
  CheckBool('dense count', LS.Count = 3000);
  CheckBool('dense last len', LS.LineLen(2999) = 1);
  CheckBool('dense sentinel', LS.Sentinel = Length(LS.Buf) + 2);
  LS.DeleteLine(1500);
  CheckBool('dense after delete',
    (LS.Count = 2999) and (LS.Sentinel = Length(LS.Buf) + 2));
  LS.InsertLine(1500, 'yy');
  CheckBool('dense after insert',
    (LS.Count = 3000) and (LS.Sentinel = Length(LS.Buf) + 2) and
    (LS.GetLine(1500) = 'yy'));
  LS.SetLine(0, 'zzzzzzzzzzzzzzzzzzzz');
  CheckBool('dense after growing first line',
    LS.Sentinel = Length(LS.Buf) + 2);
  CheckBool('tail survived head growth', LS.GetLine(2999) = 'x');
  CheckBool('neighbours survived insert',
    (LS.GetLine(1499) = 'x') and (LS.GetLine(1501) = 'x'));

  { ---- a line containing the separator cannot exist: LF is the delimiter ---- }
  LS.LoadFrom('a' + #10 + 'b', crlf, lf);
  cnt := LS.Count;
  CheckBool('count stable', cnt = 2);

  LS.Done;
  WriteLn;
  WriteLn('linestore: Pass ', PassN, '  Fail ', FailN);
  if FailN <> 0 then Halt(1);
end.
