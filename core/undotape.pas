unit undotape;
{ Undo/redo tape (clean-room, MIT): a tape of patches, never document snapshots.
  No managed field is ever stored in a record -- that bookkeeping is the T1 fault
  shape (rules.md) -- so patch text lives in a byte arena and records hold offsets. }
{$mode objfpc}{$H+}

interface

type
  { The document as the tape sees it. The editor declares its line list with this
    type so a patch applies to the same thing the tests exercise. }
  TLines = array of string;

const
  { TDE 5.1v's MAX_UNDOS is 200, which independently prices the same choice. }
  TAPE_MAX_RECS = 200;
  { Bytes of removed/inserted text the tape can hold. Phase 0 measured MaxAvail
    345 KB with a 32 KB document loaded, so this is a small fraction of what is free. }
  TAPE_ARENA = 16384;

procedure TapeInit;
procedure TapeReset;

{ The next record is a BLOCK insert (a paste), not a typed character: it gets its own
  record and ends the coalesced run on both sides of it. } 
procedure TapeNoCoalesce;

{ A patch is recorded in the PRE-edit document: the text `Removed` at (Line,Col)
  became `Inserted`. Byte #10 in either means a LINE BREAK, never a document byte --
  UTF-8 has no #10 inside a sequence, so it cannot collide with text. }
procedure TapeRecord(Line, Col: Integer; const Removed, Inserted: string;
  WasModified: Boolean);

function TapeCanUndo: Boolean;
function TapeCanRedo: Boolean;
function TapeUndoCount: Integer;
function TapeRedoCount: Integer;
{ Step the document one patch back / forward and report where the cursor belongs and
  what the Modified flag was. False leaves document and tape completely untouched. }
function TapeUndo(var doc: TLines; out ALine, ACol: Integer;
  out AModified: Boolean): Boolean;
function TapeRedo(var doc: TLines; out ALine, ACol: Integer;
  out AModified: Boolean): Boolean;

{ The one splice every path goes through, exposed so tests drive the real thing.
  Replaces the text at (Line,Col) through the end of `Removed` with `Inserted`. }
function SplicePatch(var doc: TLines; Line, Col: Integer;
  const Removed, Inserted: string; out ALine, ACol: Integer): Boolean;

{ The text of the span (loLine,loCol)..(hiLine,hiCol) with #10 where it crosses a line
  break -- exactly the Removed side of the patch that deletes that selection. }
function SpanText(const doc: TLines; loLine, loCol, hiLine, hiCol: Integer): string;

implementation

type
  TPatchRec = record
    Line, Col: Integer;
    RmOfs, RmLen: Integer;
    InOfs, InLen: Integer;
    WasModified: Boolean;   { the flag before the edit: what Undo must restore }
    WillModify: Boolean;    { the flag after it: what Redo must restore }
  end;

var
  UndoRec, RedoRec: array of TPatchRec;
  Arena: array of Byte;
  ArenaUsed: Integer;
  UndoHead, UndoCount: Integer;
  RedoHead, RedoCount: Integer;
  NoCoalesce, PrevWasBlock: Boolean;

procedure TapeInit;
begin
  SetLength(UndoRec, TAPE_MAX_RECS);
  SetLength(RedoRec, TAPE_MAX_RECS);
  SetLength(Arena, TAPE_ARENA);
  TapeReset;
end;

procedure TapeReset;
begin
  UndoHead := 0; UndoCount := 0;
  RedoHead := 0; RedoCount := 0;
  ArenaUsed := 0;
  NoCoalesce := False;
  PrevWasBlock := False;
end;

procedure TapeNoCoalesce;
begin
  NoCoalesce := True;
end;

function TapeCanUndo: Boolean; begin Result := UndoCount > 0; end;
function TapeCanRedo: Boolean; begin Result := RedoCount > 0; end;
function TapeUndoCount: Integer; begin Result := UndoCount; end;
function TapeRedoCount: Integer; begin Result := RedoCount; end;

function CountBreaks(const s: string): Integer;
var i: Integer;
begin
  Result := 0;
  for i := 1 to Length(s) do if s[i] = #10 then Inc(Result);
end;

{ Bytes of s after its last #10: the text the last line of the span holds. }
function LastSegLen(const s: string): Integer;
var i: Integer;
begin
  Result := Length(s);
  for i := Length(s) downto 1 do
    if s[i] = #10 then begin Result := Length(s) - i; Exit; end;
end;

function SplicePatch(var doc: TLines; Line, Col: Integer;
  const Removed, Inserted: string; out ALine, ACol: Integer): Boolean;
var nr, ni, delta, k, i, p, start, tailLine, tailCol: Integer;
  prefix, tail: string;
begin
  Result := False;
  ALine := Line; ACol := Col;
  if Length(doc) = 0 then Exit;
  if (Line < 0) or (Line > High(doc)) then Exit;
  if (Col < 0) or (Col > Length(doc[Line])) then Exit;
  nr := CountBreaks(Removed);
  ni := CountBreaks(Inserted);
  tailLine := Line + nr;
  tailCol := LastSegLen(Removed);
  { With no break in Removed the whole span sits on one line, so it ends Col bytes
    into it -- not at the start of the line. }
  if nr = 0 then Inc(tailCol, Col);
  if (tailLine > High(doc)) or (tailCol > Length(doc[tailLine])) then Exit;
  { Captured first: everything below moves and overwrites lines. }
  prefix := Copy(doc[Line], 1, Col);
  tail   := Copy(doc[tailLine], tailCol + 1, MaxInt);
  delta := ni - nr;
  if delta > 0 then
  begin
    SetLength(doc, Length(doc) + delta);
    for i := High(doc) downto tailLine + 1 + delta do doc[i] := doc[i - delta];
  end
  else if delta < 0 then
  begin
    k := -delta;
    for i := tailLine + 1 to High(doc) do doc[i - k] := doc[i];
    SetLength(doc, Length(doc) - k);
  end;
  i := 0; start := 1;
  while True do
  begin
    p := start;
    while (p <= Length(Inserted)) and (Inserted[p] <> #10) do Inc(p);
    doc[Line + i] := Copy(Inserted, start, p - start);
    Inc(i);
    if p > Length(Inserted) then Break;
    start := p + 1;
  end;
  doc[Line] := prefix + doc[Line];
  doc[Line + ni] := doc[Line + ni] + tail;
  { The cursor lands at the end of what was produced; a produced break starts a fresh
    line, so its last segment counts from column 0, not from Col. }
  ALine := Line + ni;
  if ni = 0 then ACol := Col + LastSegLen(Inserted)
  else ACol := LastSegLen(Inserted);
  Result := True;
end;

function SpanText(const doc: TLines; loLine, loCol, hiLine, hiCol: Integer): string;
var j: Integer;
begin
  Result := '';
  if (doc = nil) then Exit;
  if (loLine < 0) or (hiLine > High(doc)) or (loLine > hiLine) then Exit;
  if loLine = hiLine then
  begin
    Result := Copy(doc[loLine], loCol + 1, hiCol - loCol);
    Exit;
  end;
  Result := Copy(doc[loLine], loCol + 1, MaxInt);
  for j := loLine + 1 to hiLine - 1 do Result := Result + #10 + doc[j];
  Result := Result + #10 + Copy(doc[hiLine], 1, hiCol);
end;

function ArenaStr(Ofs, Len: Integer): string;
var i: Integer;
begin
  SetLength(Result, Len);
  for i := 1 to Len do Result[i] := Chr(Arena[Ofs + i - 1]);
end;

{ Appends s and reports where it landed. Callers must have checked capacity: a store
  never moves the arena pointer on its own. }
procedure ArenaPut(const s: string; out Ofs, Len: Integer);
var i: Integer;
begin
  Len := Length(s);
  Ofs := ArenaUsed;
  for i := 1 to Len do Arena[Ofs + i - 1] := Ord(s[i]);
  Inc(ArenaUsed, Len);
end;

procedure RingPush(var Rec: array of TPatchRec; var Head, Count: Integer;
  const P: TPatchRec);
begin
  if Count = TAPE_MAX_RECS then
  begin
    { Full: drop the OLDEST. The text is never at risk, only the depth of history. }
    Head := (Head + 1) mod Length(Rec);
    Dec(Count);
  end;
  Rec[(Head + Count) mod Length(Rec)] := P;
  Inc(Count);
end;

procedure TapeRecord(Line, Col: Integer; const Removed, Inserted: string;
  WasModified: Boolean);
var slot, i, need: Integer;
  P: TPatchRec;
  coalesce: Boolean;
begin
  if Length(UndoRec) = 0 then Exit;   { tape not initialised: edits are not recorded }
  coalesce := False;
  { A typed run is ONE record: same line, contiguous column, pure insert, and its text
    still at the arena tail. Without this, undo peels a word letter by letter. A block
    insert (TapeNoCoalesce) breaks the run on either side of itself. }
  if (UndoCount > 0) and not (NoCoalesce or PrevWasBlock) and
     (Length(Removed) = 0) and (Length(Inserted) > 0) then
  begin
    slot := (UndoHead + UndoCount - 1) mod Length(UndoRec);
    if (UndoRec[slot].RmLen = 0) and (UndoRec[slot].InLen > 0) and
       (UndoRec[slot].Line = Line) and
       (UndoRec[slot].Col + UndoRec[slot].InLen = Col) and
       (UndoRec[slot].InOfs + UndoRec[slot].InLen = ArenaUsed) then
      coalesce := True;
  end;
  { consumed here so an early Exit below cannot leak the request into the next record }
  PrevWasBlock := NoCoalesce;
  NoCoalesce := False;
  need := Length(Removed) + Length(Inserted);
  if need > TAPE_ARENA then Exit;   { one patch bigger than the tape: not undoable, text intact }
  if ArenaUsed + need > TAPE_ARENA then TapeReset
  else begin RedoHead := 0; RedoCount := 0; end;   { a new edit kills the redo stack }
  if coalesce and (UndoCount > 0) then
  begin
    { The new bytes land on the arena tail, contiguous with the run, so the record
      just grows -- its InOfs already points at the run's first byte. }
    slot := (UndoHead + UndoCount - 1) mod Length(UndoRec);
    for i := 1 to Length(Inserted) do Arena[ArenaUsed] := Ord(Inserted[i]);
    Inc(ArenaUsed, Length(Inserted));
    Inc(UndoRec[slot].InLen, Length(Inserted));
    Exit;
  end;
  P.Line := Line; P.Col := Col;
  ArenaPut(Removed, P.RmOfs, P.RmLen);
  ArenaPut(Inserted, P.InOfs, P.InLen);
  P.WasModified := WasModified;
  P.WillModify := True;
  RingPush(UndoRec, UndoHead, UndoCount, P);
end;

function TapeUndo(var doc: TLines; out ALine, ACol: Integer;
  out AModified: Boolean): Boolean;
var slot: Integer;
  P: TPatchRec;
  rm, ins: string;
begin
  Result := False;
  if (Length(UndoRec) = 0) or (UndoCount = 0) then Exit;
  slot := (UndoHead + UndoCount - 1) mod Length(UndoRec);
  P := UndoRec[slot];
  rm := ArenaStr(P.RmOfs, P.RmLen);
  ins := ArenaStr(P.InOfs, P.InLen);
  if not SplicePatch(doc, P.Line, P.Col, ins, rm, ALine, ACol) then Exit;
  Dec(UndoCount);
  RingPush(RedoRec, RedoHead, RedoCount, P);
  AModified := P.WasModified;
  Result := True;
end;

function TapeRedo(var doc: TLines; out ALine, ACol: Integer;
  out AModified: Boolean): Boolean;
var slot: Integer;
  P: TPatchRec;
  rm, ins: string;
begin
  Result := False;
  if (Length(RedoRec) = 0) or (RedoCount = 0) then Exit;
  slot := (RedoHead + RedoCount - 1) mod Length(RedoRec);
  P := RedoRec[slot];
  rm := ArenaStr(P.RmOfs, P.RmLen);
  ins := ArenaStr(P.InOfs, P.InLen);
  if not SplicePatch(doc, P.Line, P.Col, rm, ins, ALine, ACol) then Exit;
  Dec(RedoCount);
  RingPush(UndoRec, UndoHead, UndoCount, P);
  AModified := P.WillModify;
  Result := True;
end;

end.
