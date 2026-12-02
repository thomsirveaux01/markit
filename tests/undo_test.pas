program undo_test;
{ Native test for core/undotape.pas.
  WHY: the tape is the one component whose failure mode is silent text loss, and its
  splice touches line structure, so it is tested natively (fast, exhaustive) before it
  is ever wired to a keystroke.
  INVARIANTS: (1) SplicePatch must agree with naive string surgery for EVERY forward
  edit; (2) undoing the tape from any state must reproduce the snapshot taken at each
  record boundary, in reverse; (3) redoing must reproduce them forward; (4) a refused
  patch changes neither document nor tape.
  BUILD/RUN: fpc -Fucore -Futests tests/undo_test.pas && ./tests/undo_test   (exit 1 = fail) }
{$mode objfpc}{$H+}

uses SysUtils, undotape;

var
  Pass, Fail: Integer;
  Fails: string;

procedure Chk(cond: Boolean; const name: string);
begin
  if cond then Inc(Pass)
  else begin Inc(Fail); Fails := Fails + '  FAIL: ' + name + #10; end;
end;

function DocOf(const a: array of string): TLines;
var i: Integer;
begin
  SetLength(Result, Length(a));
  for i := 0 to High(a) do Result[i] := a[i];
end;

function DocStr(const d: TLines): string;
var i: Integer;
begin
  Result := '';
  for i := 0 to High(d) do
  begin
    if i > 0 then Result := Result + '|';
    Result := Result + d[i];
  end;
end;

procedure ChkDoc(const d: TLines; const want: string; const name: string);
begin
  if DocStr(d) = want then Inc(Pass)
  else begin Inc(Fail); Fails := Fails + '  FAIL: ' + name + '  got [' + DocStr(d) +
    '] want [' + want + ']' + #10; end;
end;

procedure ChkPos(l, c, wl, wc: Integer; const name: string);
begin
  if (l = wl) and (c = wc) then Inc(Pass)
  else begin Inc(Fail); Fails := Fails + '  FAIL: ' + name + '  got (' + IntToStr(l) +
    ',' + IntToStr(c) + ') want (' + IntToStr(wl) + ',' + IntToStr(wc) + ')' + #10; end;
end;

{ ---------- 1. SplicePatch, the primitive every path goes through ---------- }

procedure TestSplice;
var d: TLines;
  l, c: Integer;
  ok: Boolean;
begin
  d := DocOf(['abc']);
  ok := SplicePatch(d, 0, 1, '', 'X', l, c);
  Chk(ok, 'splice: insert mid-line ok');
  ChkDoc(d, 'aXbc', 'splice: insert mid-line');
  ChkPos(l, c, 0, 2, 'splice: cursor after insert');

  d := DocOf(['abc']);
  SplicePatch(d, 0, 1, 'b', '', l, c);
  ChkDoc(d, 'ac', 'splice: delete one char');
  ChkPos(l, c, 0, 1, 'splice: cursor after delete');

  d := DocOf(['abc']);
  SplicePatch(d, 0, 3, '', '!', l, c);
  ChkDoc(d, 'abc!', 'splice: insert at end of line');

  d := DocOf(['abc']);
  SplicePatch(d, 0, 1, '', #10, l, c);
  ChkDoc(d, 'a|bc', 'splice: split line');
  ChkPos(l, c, 1, 0, 'splice: cursor after split');

  d := DocOf(['a', 'bc']);
  SplicePatch(d, 0, 1, #10, '', l, c);
  ChkDoc(d, 'abc', 'splice: join lines');
  ChkPos(l, c, 0, 1, 'splice: cursor after join');

  d := DocOf(['aaa', 'bbb', 'ccc']);
  SplicePatch(d, 0, 1, 'aa' + #10 + 'bbb' + #10 + 'c', '', l, c);
  ChkDoc(d, 'acc', 'splice: delete across three lines');
  ChkPos(l, c, 0, 1, 'splice: cursor stays at the delete point');

  d := DocOf(['acc']);
  SplicePatch(d, 0, 1, '', 'aa' + #10 + 'bbb' + #10 + 'c', l, c);
  ChkDoc(d, 'aaa|bbb|ccc', 'splice: restore three lines');
  ChkPos(l, c, 2, 1, 'splice: cursor after multi-line restore');

  d := DocOf(['', '']);
  SplicePatch(d, 0, 0, '', #10, l, c);
  ChkDoc(d, '||', 'splice: split an empty line');

  d := DocOf(['', '']);
  SplicePatch(d, 0, 0, #10, '', l, c);
  ChkDoc(d, '', 'splice: join two empty lines');

  { a replace, which is what typing over a selection will do }
  d := DocOf(['hello', 'world']);
  SplicePatch(d, 0, 2, 'llo' + #10 + 'wo', '!', l, c);
  ChkDoc(d, 'he!rld', 'splice: replace across a line break');

  { guards: refused, and nothing touched }
  d := DocOf(['abc']);
  ok := SplicePatch(d, 5, 0, '', 'X', l, c);
  Chk(not ok, 'splice: line out of range refused');
  ChkDoc(d, 'abc', 'splice: refused patch left doc alone');
  ok := SplicePatch(d, 0, 9, '', 'X', l, c);
  Chk(not ok, 'splice: column beyond line refused');
  ok := SplicePatch(d, 0, 0, 'abcdef', '', l, c);
  Chk(not ok, 'splice: removed text longer than the line refused');
  ChkDoc(d, 'abc', 'splice: guards leave doc alone');

  d := DocOf([]);
  ok := SplicePatch(d, 0, 0, '', 'X', l, c);
  Chk(not ok, 'splice: empty document refused');
end;

{ ---------- 2. Tape policy: coalescing, redo, Modified, capacity ---------- }

procedure TestTapePolicy;
var d: TLines;
  l, c: Integer;
  m: Boolean;
  i: Integer;
begin
  TapeInit;
  d := DocOf(['']);

  Chk(not TapeCanUndo, 'tape: empty has nothing to undo');
  Chk(not TapeUndo(d, l, c, m), 'tape: undo on empty refused');
  ChkDoc(d, '', 'tape: refused undo left doc alone');

  { a typed run is one record, and one undo removes the whole run }
  TapeRecord(0, 0, '', 'a', False);
  TapeRecord(0, 1, '', 'b', True);
  TapeRecord(0, 2, '', 'c', True);
  Chk(TapeUndoCount = 1, 'tape: contiguous inserts coalesce to one record');
  SplicePatch(d, 0, 0, '', 'abc', l, c);
  ChkDoc(d, 'abc', 'tape: doc after the typed run');
  Chk(TapeUndo(d, l, c, m), 'tape: undo the run');
  ChkDoc(d, '', 'tape: one undo removes the whole run');
  Chk(m = False, 'tape: undo restores the Modified flag from before the run');
  ChkPos(l, c, 0, 0, 'tape: undo puts the cursor at the run start');
  Chk(TapeRedo(d, l, c, m), 'tape: redo the run');
  ChkDoc(d, 'abc', 'tape: redo restores the run');
  Chk(m = True, 'tape: redo restores the Modified flag');
  ChkPos(l, c, 0, 3, 'tape: redo puts the cursor after the run');

  { non-contiguous and non-pure-insert patches must NOT coalesce }
  TapeInit; d := DocOf(['x']);
  TapeRecord(0, 0, '', 'a', True);
  TapeRecord(0, 5, '', 'b', True);          { column jumps }
  TapeRecord(0, 5, 'z', '', True);          { a delete }
  TapeRecord(0, 5, '', 'c', True);          { insert after a delete }
  Chk(TapeUndoCount = 4, 'tape: discontinuous edits stay separate');

  { a new edit kills the redo stack }
  TapeInit; d := DocOf(['']);
  TapeRecord(0, 0, '', 'a', False);
  SplicePatch(d, 0, 0, '', 'a', l, c);
  Chk(TapeUndo(d, l, c, m), 'tape: undo makes a redo');
  Chk(TapeCanRedo, 'tape: the undone edit is redoable');
  TapeRecord(0, 0, '', 'b', False);
  Chk(not TapeCanRedo, 'tape: a new edit clears the redo stack');

  { the record ring drops the OLDEST and never the text }
  TapeInit; d := DocOf(['']);
  for i := 1 to 250 do TapeRecord(0, 0, 'q', '', True);
  Chk(TapeUndoCount = TAPE_MAX_RECS, 'tape: record ring capped at TAPE_MAX_RECS');

  { an over-full arena forgets history rather than losing text; Sweep('overflow', ..)
    is what proves what remains still undoes correctly }
  TapeInit; d := DocOf(['']);
  for i := 1 to 200 do TapeRecord(0, 0, '', StringOfChar('x', 100), True);
  Chk((TapeUndoCount > 0) and (TapeUndoCount <= TAPE_ARENA div 100),
      'tape: arena overflow forgets old history, keeps the recent edits');
  ChkDoc(d, '', 'tape: arena overflow left the doc alone');

  { a single patch bigger than the whole tape is simply not recorded }
  TapeInit; d := DocOf(['']);
  TapeRecord(0, 0, '', StringOfChar('y', TAPE_ARENA + 10), True);
  Chk(not TapeCanUndo, 'tape: oversized patch not recorded');
end;

{ ---------- 3. Differential sweep: random edits, undo/redo against snapshots ---------- }

var seed: LongInt;

function rnd(n: Integer): Integer;
begin
  seed := (seed * 1103515245 + 12345) and $7FFFFFFF;
  Result := seed mod n;
end;

{ Independent re-implementations of the tape's break arithmetic, for deriving the cursor
  a block insert should leave -- the sweep must not reuse the code under test. }
function BrkCount(const s: string): Integer;
var i: Integer;
begin
  Result := 0;
  for i := 1 to Length(s) do if s[i] = #10 then Inc(Result);
end;

function TailLen(const s: string): Integer;
var i: Integer;
begin
  i := Length(s);
  while (i > 0) and (s[i] <> #10) do Dec(i);
  Result := Length(s) - i;
end;

procedure SplitFlat(const flat: string; out doc: TLines);
var n, i, start: Integer;
begin
  n := 1;
  for i := 1 to Length(flat) do if flat[i] = #10 then Inc(n);
  SetLength(doc, n);
  n := 0; start := 1;
  for i := 1 to Length(flat) do
    if flat[i] = #10 then
    begin doc[n] := Copy(flat, start, i - start); Inc(n); start := i + 1; end;
  doc[n] := Copy(flat, start, MaxInt);
end;

{ Naive forward edit, written independently of SplicePatch: flatten the document to one
  string with #10 as the separator, replace the patch span as a plain substring, split
  back. Shares no code with the tape, and handles every patch shape. }
procedure NaiveApply(var doc: TLines; Line, Col: Integer;
  const rm, ins: string);
var flat: string;
  i, off: Integer;
begin
  flat := '';
  for i := 0 to High(doc) do
  begin
    if i > 0 then flat := flat + #10;
    flat := flat + doc[i];
  end;
  off := Col + 1;
  for i := 0 to Line - 1 do Inc(off, Length(doc[i]) + 1);
  flat := Copy(flat, 1, off - 1) + ins + Copy(flat, off + Length(rm), MaxInt);
  SplitFlat(flat, doc);
end;

procedure Sweep(const how: string; steps, insLen: Integer; wantForget: Boolean);
var
  doc, other: TLines;
  snap: array of string;      { snap[k] = the doc state with k records on the tape }
  line, col, kind, i, j, k, resets, prevDepth, pline, pcol, el, ec, gl, gc, nb: Integer;
  rm, ins, before: string;
  m: Boolean;
  agree: Boolean;
begin
  TapeInit;
  doc := DocOf(['']);
  SetLength(snap, steps + 2);
  snap[0] := DocStr(doc);
  k := 0; resets := 0;
  seed := 20261202;
  for i := 1 to steps do
  begin
    if Length(doc) = 0 then doc := DocOf(['']);
    line := rnd(Length(doc));
    col := rnd(Length(doc[line]) + 1);
    kind := rnd(5);
    pline := line; pcol := col; rm := ''; ins := '';
    if kind = 0 then                     { type a run of characters }
    begin
      ins := '';
      for j := 1 to insLen do ins := ins + Chr(Ord('a') + rnd(26));
    end
    else if kind = 1 then                { Enter }
      ins := #10
    else if kind = 2 then                { Backspace }
    begin
      if col > 0 then
      begin Dec(pcol); rm := Copy(doc[line], col, 1); end
      else if line > 0 then
      begin Dec(pline); pcol := Length(doc[pline]); rm := #10; end
      else pline := -1;
    end
    else if kind = 3 then                { Delete }
    begin
      if col < Length(doc[line]) then rm := Copy(doc[line], col + 1, 1)
      else if line < High(doc) then rm := #10
      else pline := -1;
    end
    else                                 { Paste: a block whose Inserted carries breaks }
    begin
      ins := '';
      for j := 1 to insLen do ins := ins + Chr(Ord('m') + rnd(10));
      if (i and 1) = 0 then ins := ins + #10 + ins   { a real multi-line block }
      else ins := #10 + ins;                         { a block that starts with a break }
    end;
    if pline < 0 then Continue;

    { the cursor the editor will place, derived from its own primitives }
    if kind = 0 then begin el := pline; ec := pcol + insLen; end
    else if kind = 1 then begin el := pline + 1; ec := 0; end
    else if kind = 4 then            { the paste rule: last line of the block, after its tail }
    begin
      nb := BrkCount(ins);
      el := pline + nb;
      if nb = 0 then ec := pcol + Length(ins) else ec := TailLen(ins);
    end
    else begin el := pline; ec := pcol; end;

    before := DocStr(doc);          { the state this step moves away from }

    { forward: the tape's splice and the naive edit must produce the same document }
    other := doc;
    NaiveApply(other, pline, pcol, rm, ins);
    if not SplicePatch(doc, pline, pcol, rm, ins, gl, gc) then
    begin
      Chk(False, how + ': splice refused a patch the naive edit accepted');
      Exit;
    end;
    agree := DocStr(doc) = DocStr(other);
    if not agree then
    begin
      Chk(False, how + ': splice disagrees with naive surgery');
      Fails := Fails + '    step ' + IntToStr(i) + ' -> [' + DocStr(doc) + '] vs [' +
        DocStr(other) + ']' + #10;
      Exit;
    end;
    if (gl <> el) or (gc <> ec) then
    begin
      Chk(False, how + ': cursor placement disagrees with the editor rule');
      Fails := Fails + '    step ' + IntToStr(i) + ' kind ' + IntToStr(kind) +
        ' got (' + IntToStr(gl) + ',' + IntToStr(gc) + ') want (' +
        IntToStr(el) + ',' + IntToStr(ec) + ')' + #10;
      Exit;
    end;
    prevDepth := TapeUndoCount;
    TapeRecord(pline, pcol, rm, ins, True);
    k := TapeUndoCount;
    { steps < TAPE_MAX_RECS here, so a drop in depth can only mean the arena overflowed
      and forgot: depth 0 is then the state this step moved away from. }
    if k < prevDepth then begin snap[0] := before; Inc(resets); end;
    snap[k] := DocStr(doc);
  end;
  Chk(True, how + ': ' + IntToStr(k) + ' records, splice == naive at every step');
  { without this the overflow run could pass without ever overflowing }
  Chk((resets > 0) = wantForget,
      how + ': tape forgot ' + IntToStr(resets) + ' time(s), expected forget=' +
      IntToStr(Ord(wantForget)));

  { undo to empty: every step must land exactly on its snapshot }
  while TapeCanUndo do
  begin
    if not TapeUndo(doc, line, col, m) then begin Chk(False, how + ': undo refused mid-sweep'); Exit; end;
    if DocStr(doc) <> snap[TapeUndoCount] then
    begin
      Chk(False, how + ': undo state != snapshot');
      Fails := Fails + '    at depth ' + IntToStr(TapeUndoCount) + ' got [' + DocStr(doc) +
        '] want [' + snap[TapeUndoCount] + ']' + #10;
      Exit;
    end;
  end;
  Chk(True, how + ': every undo matched its snapshot');
  ChkDoc(doc, snap[0], how + ': undone to a reachable earlier state');

  { redo forward: same snapshots, other direction }
  k := 0;
  while TapeCanRedo do
  begin
    if not TapeRedo(doc, line, col, m) then begin Chk(False, how + ': redo refused mid-sweep'); Exit; end;
    Inc(k);
    if DocStr(doc) <> snap[k] then
    begin
      Chk(False, how + ': redo state != snapshot');
      Fails := Fails + '    at depth ' + IntToStr(k) + ' got [' + DocStr(doc) +
        '] want [' + snap[k] + ']' + #10;
      Exit;
    end;
  end;
  Chk(True, how + ': every redo matched its snapshot');
  SetLength(snap, 0);
end;

{ ---------- 4. Selection spans, and typing / Enter over a selection ---------- }

procedure TestSpanAndReplace;
var d: TLines;
  l, c: Integer;
  m: Boolean;
  s: string;
begin
  d := DocOf(['hello', 'bravo', 'world']);
  Chk(SpanText(d, 0, 2, 0, 5) = 'llo', 'span: same line');
  Chk(SpanText(d, 0, 0, 0, 0) = '', 'span: empty selection');
  Chk(SpanText(d, 0, 5, 1, 0) = #10, 'span: exactly one break between two lines');
  Chk(SpanText(d, 0, 2, 1, 3) = 'llo' + #10 + 'bra', 'span: two lines, mid-line ends');
  Chk(SpanText(d, 0, 0, 2, 5) = 'hello' + #10 + 'bravo' + #10 + 'world',
      'span: whole document');
  Chk(SpanText(d, 1, 0, 1, 5) = 'bravo', 'span: a whole line by its ends');
  Chk(SpanText(d, 5, 0, 6, 0) = '', 'span: out of range is empty, never a crash');

  { typing X over 'llo<break>bra' -- the editor's exact order: span, splice, record }
  TapeInit;
  d := DocOf(['hello', 'bravo', 'world']);
  s := SpanText(d, 0, 2, 1, 3);
  TapeRecord(0, 2, s, 'X', False);
  Chk(SplicePatch(d, 0, 2, s, 'X', l, c), 'replace: splice accepted the selection patch');
  ChkDoc(d, 'heXvo|world', 'replace: typing over a multi-line selection');
  ChkPos(l, c, 0, 3, 'replace: cursor lands after the typed character');
  Chk(TapeUndo(d, l, c, m), 'replace: undone');
  ChkDoc(d, 'hello|bravo|world', 'replace: one undo brings the whole selection back');
  ChkPos(l, c, 1, 3, 'replace: undo puts the cursor at the end of the restored text');
  Chk(m = False, 'replace: undo restores the Modified flag from before the replace');
  Chk(TapeRedo(d, l, c, m), 'replace: redone');
  ChkDoc(d, 'heXvo|world', 'replace: redo re-applies it');

  { Enter over a selection replaces it with a break }
  TapeInit;
  d := DocOf(['hello', 'bravo', 'world']);
  s := SpanText(d, 0, 2, 1, 3);
  TapeRecord(0, 2, s, #10, True);
  SplicePatch(d, 0, 2, s, #10, l, c);
  ChkDoc(d, 'he|vo|world', 'replace: Enter over a selection splits there');
  ChkPos(l, c, 1, 0, 'replace: Enter leaves the cursor on the new line');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'hello|bravo|world', 'replace: undo re-joins and restores the text');

  { Backspace over a selection deletes it, and one undo restores it }
  TapeInit;
  d := DocOf(['abcdef']);
  s := SpanText(d, 0, 1, 0, 5);
  TapeRecord(0, 1, s, '', True);
  SplicePatch(d, 0, 1, s, '', l, c);
  ChkDoc(d, 'af', 'replace: Backspace deletes the selection');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'abcdef', 'replace: undo restores the deleted selection');
end;

{ ---------- 5. A realistic session, end to end ---------- }

procedure TestSession;
var d: TLines;
  l, c: Integer;
  m: Boolean;
begin
  TapeInit;
  d := DocOf(['# Title', '', 'some text']);
  { type a word at the end of line 2 }
  TapeRecord(2, 9, '', '!', False);
  SplicePatch(d, 2, 9, '', '!', l, c);
  TapeRecord(2, 10, '', '?', True);
  SplicePatch(d, 2, 10, '', '?', l, c);
  ChkDoc(d, '# Title||some text!?', 'session: typed a word');
  Chk(TapeUndoCount = 1, 'session: the word is one undo');
  TapeUndo(d, l, c, m);
  ChkDoc(d, '# Title||some text', 'session: undo removes the whole word');
  { split a line, then undo it }
  TapeRecord(0, 1, '', #10, True);
  SplicePatch(d, 0, 1, '', #10, l, c);
  ChkDoc(d, '#| Title||some text', 'session: Enter split the line');
  TapeUndo(d, l, c, m);
  ChkDoc(d, '# Title||some text', 'session: undo re-joined the line');
  { delete across the blank line, then undo }
  TapeRecord(1, 0, #10 + 'some text', '', True);
  SplicePatch(d, 1, 0, #10 + 'some text', '', l, c);
  ChkDoc(d, '# Title|', 'session: deleted to the end of the doc');
  TapeUndo(d, l, c, m);
  ChkDoc(d, '# Title||some text', 'session: undo restored both lines');
  Chk(TapeUndoCount = 0, 'session: undoing every record empties the tape');
  Chk(TapeCanRedo, 'session: the undone delete can be redone');
end;

{ ---------- 6. Paste: a block insert, i.e. an Inserted that carries breaks ---------- }

procedure TestPaste;
var d: TLines;
  l, c: Integer;
  m: Boolean;
  s: string;
begin
  { the editor order for a paste with no selection: splice, then record }
  TapeInit;
  d := DocOf(['ab', 'cd']);
  TapeNoCoalesce;
  TapeRecord(0, 1, '', 'X' + #10 + 'Y' + #10 + 'Z', True);
  Chk(SplicePatch(d, 0, 1, '', 'X' + #10 + 'Y' + #10 + 'Z', l, c), 'paste: splice accepted');
  ChkDoc(d, 'aX|Y|Zb|cd', 'paste: a 3-line block lands mid-line and pushes the tail down');
  ChkPos(l, c, 2, 1, 'paste: cursor on the block last line, after its tail');
  Chk(TapeUndo(d, l, c, m), 'paste: undone');
  ChkDoc(d, 'ab|cd', 'paste: one undo removes the whole block');
  ChkPos(l, c, 0, 1, 'paste: undo puts the cursor back at the paste point');
  Chk(TapeRedo(d, l, c, m), 'paste: redone');
  ChkDoc(d, 'aX|Y|Zb|cd', 'paste: redo re-inserts the whole block');

  { block pasted at the end of the last line }
  TapeInit;
  d := DocOf(['one']);
  TapeRecord(0, 3, '', #10 + 'two' + #10 + 'three', True);
  SplicePatch(d, 0, 3, '', #10 + 'two' + #10 + 'three', l, c);
  ChkDoc(d, 'one|two|three', 'paste: a block at the end of the last line appends lines');
  ChkPos(l, c, 2, 5, 'paste: cursor at the end of the appended text');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'one', 'paste: undo removes the appended lines');

  { block pasted at column 0 of a middle line, ending in a break }
  TapeInit;
  d := DocOf(['a', 'b', 'c']);
  TapeRecord(1, 0, '', 'X' + #10, True);
  SplicePatch(d, 1, 0, '', 'X' + #10, l, c);
  ChkDoc(d, 'a|X|b|c', 'paste: a block ending in a break splits before the line');
  ChkPos(l, c, 2, 0, 'paste: cursor at the start of the pushed-down line');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'a|b|c', 'paste: undo re-joins it');

  { a paste over a live selection replaces the whole span in one patch }
  TapeInit;
  d := DocOf(['hello', 'bravo', 'world']);
  s := SpanText(d, 0, 2, 1, 3);
  TapeRecord(0, 2, s, 'P' + #10 + 'Q', True);
  SplicePatch(d, 0, 2, s, 'P' + #10 + 'Q', l, c);
  ChkDoc(d, 'heP|Qvo|world', 'paste: a block over a selection replaces the whole span');
  ChkPos(l, c, 1, 1, 'paste: cursor after the block tail on its last line');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'hello|bravo|world', 'paste over selection: one undo restores the deleted span');
end;

{ ---------- 7. A pasted block is its own undo unit, on both sides ---------- }

procedure TestNoCoalesce;
var d: TLines;
  l, c: Integer;
  m: Boolean;
begin
  TapeInit;
  d := DocOf(['']);
  TapeRecord(0, 0, '', 'a', True);  SplicePatch(d, 0, 0, '', 'a', l, c);
  TapeRecord(0, 1, '', 'b', True);  SplicePatch(d, 0, 1, '', 'b', l, c);
  Chk(TapeUndoCount = 1, 'coalesce: a typed run is still ONE record');
  TapeNoCoalesce;
  TapeRecord(0, 2, '', 'PQ', True); SplicePatch(d, 0, 2, '', 'PQ', l, c);
  Chk(TapeUndoCount = 2, 'block: a paste gets its own record, not the typed run');
  TapeRecord(0, 4, '', 'c', True);  SplicePatch(d, 0, 4, '', 'c', l, c);
  Chk(TapeUndoCount = 3, 'block: typing after a paste starts a NEW run');
  TapeRecord(0, 5, '', 'd', True);  SplicePatch(d, 0, 5, '', 'd', l, c);
  Chk(TapeUndoCount = 3, 'coalesce: the run after the paste still coalesces with itself');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'abPQ', 'run: undo peels the whole run that followed the paste');
  TapeUndo(d, l, c, m);
  ChkDoc(d, 'ab', 'block: one undo removes the whole pasted block');
  Chk(TapeUndoCount = 1, 'block: the typed run is still on the tape');
  TapeUndo(d, l, c, m);
  ChkDoc(d, '', 'block: and the typed run undoes last');
end;

begin
  Pass := 0; Fail := 0; Fails := '';
  TestSplice;
  TestTapePolicy;
  Sweep('sweep', 150, 1, False);
  { ~37 of the 150 steps are 600-byte inserts, so ~22 KB goes through a 16 KB arena and
    the tape must forget mid-run: what survives must still undo and redo exactly. }
  Sweep('overflow', 150, 600, True);
  TestSpanAndReplace;
  TestSession;
  TestPaste;
  TestNoCoalesce;
  WriteLn(Fails);
  WriteLn('Total: ', Pass + Fail, '  Pass: ', Pass, '  Fail: ', Fail);
  if Fail > 0 then Halt(1);
end.
