{ Line storage for the front-ends: ONE contiguous text buffer plus a per-line
  offset index.  Replaces `Lines: array of string`.

  WHY.  A dynamic array of strings costs one heap block PER LINE: the 4-byte
  pointer in the array, a 4-byte long-string header on this target (refcount
  Int16 at data-4, length Int16 at data-2 - NOT the 12 bytes of 32-bit targets,
  rules.md gotcha 32), and the heap manager's own per-block overhead.  The
  result is that the editor's memory demand is driven by the LINE COUNT, not by
  the document size: on MS-DOS 3.3 the same 20,000-byte file opens at 250 lines,
  exports at 2,000, and dies during LoadFile at 3,000.  Here the text is one
  string and the index is one raw heap array, so the whole document costs its
  own bytes plus TWO bytes per line, and nothing is allocated per line, per
  keystroke, or per repaint.

  It also takes the allocator out of the editing path: today every keystroke
  allocates several strings (two Copies plus two concatenations in InsertChar
  alone), which is the same heap churn that killed the export.  Here a keystroke
  is one memmove and zero allocations.

  WHAT IT COSTS, stated plainly: an edit in the middle of the document moves the
  rest of the text, so a keystroke is O(document bytes) instead of O(line
  bytes).  On a small document that is faster than what it replaces (no
  allocator calls at all); on a large one it is a memmove of up to ~16 KB.
  Measure on the target, do not assume either way.

  LAYOUT.
    Buf      = line0 + LF + line1 + LF + ... + LF + lineN-1   (NO trailing LF)
    Start[i] = 1-based offset in Buf of the first byte of line i
    Start[N] = Length(Buf) + 2          (the sentinel)
    LineLen(i) = Start[i+1] - Start[i] - 1

  THE SENTINEL IS +2, NOT +1, AND THAT IS THE WHOLE POINT.  Every line except
  the last is followed by exactly one LF, so its length is the gap to the next
  start MINUS that separator.  Making the sentinel Length(Buf)+2 gives the last
  line the phantom separator it does not have, so ONE expression is correct for
  every line - no branch, no special case, in the accessor the render loop calls
  for every visible line on every repaint.

  The buffer is LF-normalised on load, which is also what the HTML export needs,
  so the export can hand `Buf` straight to the parser: the whole-document join it
  used to build (one allocation of the document size, plus a copy of the
  document, on every export) is gone.  Save re-applies the document's own
  dominant line ending, which the store detected and counted on load.

  ALLOCATION.  The index is hand-grown raw memory (GetMem), not a dynamic array,
  for the reason rules.md records twice: a dynamic array is a MANAGED type even
  when its elements are not, and `Lines` is exactly the shape that died on the
  i8086 (T1).  A fixed array is not available either - the document cap is
  32,767 bytes, so the line count can itself reach ~32,767, and an array of
  string pointers that size cannot exist in DGROUP.  Entries are Word-sized
  because an offset can never exceed the document, which can never exceed one
  16-bit string: 2 bytes per line, half of what a pointer would cost. }
unit linestore;

{$mode objfpc}{$H+}

interface

const
  {$ifdef CPU16}
  LS_MAX_TEXT = 32767;     { the largest a 16-bit long string can hold }
  {$else}
  LS_MAX_TEXT = MaxInt;
  {$endif}

type
  PWordArr = ^Word;        { addressed by BYTE OFFSET, see WordAt }

  TLineStore = object
  private
    { Entries are addressed through a byte offset rather than through a declared
      `array[0..N] of Word` for the reason the engine gives for its slice arrays:
      a declared bound would either cap the line count or raise a range error
      under the native -Cr conformance build. }
    function WordAt(i: Integer): PWord;
    function GetStart(i: Integer): Integer;
    procedure PutStart(i, v: Integer);
    procedure ShiftStarts(fromIdx, delta: Integer);
    procedure MakeEmpty;             { the one-empty-line state }
    { Make room for n index entries (n includes the sentinel slot). }
    function WantEntries(n: Integer): Boolean;
    { Insert m bytes of s at 1-based offset p; delete m bytes at p. Neither
      touches the index - every caller fixes the entries itself, so the text
      edit and the index edit stay visible in one place at each call site. }
    procedure InsertBytes(p, m: Integer; const s: string);
    procedure DeleteBytes(p, m: Integer);
  public
    Buf:   string;       { the whole document, lines joined with LF }
    Start: PWordArr;     { Start[0..Count]; Start[Count] is the sentinel }
    Cap:   Integer;      { index entries allocated }
    Count: Integer;      { lines; always >= 1 }
    Failed: Boolean;     { a mutator could not allocate; text left unchanged }

    procedure Init;
    procedure Done;
    function LineLen(i: Integer): Integer;
    function LinePtr(i: Integer): PChar;      { only call when LineLen(i) > 0 }
    function GetLine(i: Integer): string;
    procedure SetLine(i: Integer; const s: string);
    { Replace delCount bytes of line i, starting at its 0-based byte offset
      `from`, with the text in ins. This is what a keystroke is: an insertion, a
      deletion, or a replacement inside one line. Doing it here rather than as
      Copy + concatenate in the front-end means the edit path allocates NOTHING
      (it is one memmove of the tail) instead of the three or four strings the
      Copy/`+` form costs - the same per-operation allocation Batch 5 removed
      from the engine, on a path that runs once per keystroke. }
    procedure EditLine(i, from, delCount: Integer; const ins: string);
    procedure InsertLine(i: Integer; const s: string);   { i = Count appends }
    procedure DeleteLine(i: Integer);
    procedure ClearAll;                        { one empty line }
    function Total: Integer;                   { Length(Buf) }
    { The sentinel entry, Start[Count]. Public only so a test can assert the
      invariant; the app never needs to look at it. }
    function Sentinel: Integer;
    { Start of line i, public for the same reason. }
    function StartOf(i: Integer): Integer;

    { Split `data` into lines, normalising CRLF and lone CR to LF, and take over
      the result.  Returns False (leaving the store exactly as it was) if the
      text cannot be held or the index cannot be grown.  crlf/lf come back with
      the counts the caller needs to choose which ending to write back: the
      detect-on-open / preserve-on-save rule is a shared rule, so it lives here
      rather than in each front-end. }
    function LoadFrom(const data: string; out crlf, lf: Integer): Boolean;
  end;

implementation

{ Index growth is +25 %, not doubling, for the reason the engine's GrowCap
  gives: it bounds the largest single request at 1.25x the need instead of 2x,
  which on a heap this fragmented is the difference between succeeding and
  failing. }
function LsGrowCap(n: Integer): Integer;
begin
  if n < 16 then n := 16;
  Result := n + (n div 4) + 8;
end;

function TLineStore.WordAt(i: Integer): PWord;
begin
  Result := PWord(PChar(Start) + LongInt(i) * 2);
end;

function TLineStore.GetStart(i: Integer): Integer;
begin
  Result := WordAt(i)^;        { Word -> Integer: at most 32,768, always fits }
end;

procedure TLineStore.PutStart(i, v: Integer);
begin
  WordAt(i)^ := Word(v);
end;

procedure TLineStore.ShiftStarts(fromIdx, delta: Integer);
var i: Integer;
begin
  { Entries before fromIdx are untouched: their text did not move. The loop runs
    to Count inclusive, so the sentinel travels with them and stays correct. }
  for i := fromIdx to Count do
    PutStart(i, GetStart(i) + delta);
end;

function TLineStore.Total: Integer;
begin
  Total := Length(Buf);
end;

function TLineStore.Sentinel: Integer;
begin
  Sentinel := GetStart(Count);
end;

function TLineStore.StartOf(i: Integer): Integer;
begin
  StartOf := GetStart(i);
end;

function TLineStore.LineLen(i: Integer): Integer;
begin
  { Uniform for every line, last one included - see the sentinel note above. }
  LineLen := GetStart(i + 1) - GetStart(i) - 1;
end;

function TLineStore.LinePtr(i: Integer): PChar;
begin
  LinePtr := PChar(PChar(Buf) + (GetStart(i) - 1));
end;

function TLineStore.GetLine(i: Integer): string;
begin
  GetLine := Copy(Buf, GetStart(i), LineLen(i));
end;

function TLineStore.WantEntries(n: Integer): Boolean;
var
  ncap: Integer;
  p: PWordArr;
begin
  WantEntries := True;
  if n <= Cap then Exit;
  ncap := LsGrowCap(n);
  p := Nil;
  GetMem(p, LongInt(ncap) * 2);
  if p = Nil then
  begin
    { The old index stays exactly as it was, capacity included, so the document
      is still whole and readable. The caller reports the failure. }
    Failed := True;
    WantEntries := False;
    Exit;
  end;
  if Cap > 0 then Move(Start^, p^, LongInt(Cap) * 2);
  if Start <> Nil then FreeMem(Start);
  Start := p;
  Cap := ncap;
end;

procedure TLineStore.InsertBytes(p, m: Integer; const s: string);
var
  oldLen, tail: Integer;
begin
  if m <= 0 then Exit;
  oldLen := Length(Buf);
  SetLength(Buf, oldLen + m);
  if Length(Buf) <> oldLen + m then
  begin
    SetLength(Buf, oldLen);
    Failed := True;
    Exit;
  end;
  tail := oldLen - p + 1;          { bytes at and after p, now pushed right }
  if tail > 0 then Move(Buf[p], Buf[p + m], tail);
  Move(s[1], Buf[p], m);
end;

procedure TLineStore.DeleteBytes(p, m: Integer);
var
  tail: Integer;
begin
  if m <= 0 then Exit;
  tail := Length(Buf) - (p + m) + 1;
  if tail > 0 then Move(Buf[p + m], Buf[p], tail);
  SetLength(Buf, Length(Buf) - m);
end;

{ The one-empty-line state, shared by Init and ClearAll. }
procedure TLineStore.MakeEmpty;
begin
  Failed := False;
  Buf := '';
  Count := 1;
  if WantEntries(2) then
  begin
    PutStart(0, 1);
    PutStart(1, 2);                { Length('') + 2 }
  end;
end;

procedure TLineStore.Init;
begin
  Start := Nil;
  Cap := 0;
  MakeEmpty;
end;

procedure TLineStore.Done;
begin
  if Start <> Nil then FreeMem(Start);
  Start := Nil;
  Cap := 0;
  Count := 0;
  Buf := '';
end;

procedure TLineStore.ClearAll;
begin
  MakeEmpty;
end;

procedure TLineStore.SetLine(i: Integer; const s: string);
var
  p, old, m: Integer;
begin
  if (i < 0) or (i >= Count) then begin Failed := True; Exit; end;
  old := LineLen(i);
  m := Length(s);
  if Length(Buf) - old + m > LS_MAX_TEXT then begin Failed := True; Exit; end;
  p := GetStart(i);
  if m = old then
  begin
    if m > 0 then Move(s[1], Buf[p], m);
    Exit;
  end;
  DeleteBytes(p, old);
  InsertBytes(p, m, s);
  { The line itself still starts at p; every later line moved by the difference,
    and ShiftStarts carries the sentinel along with them. }
  ShiftStarts(i + 1, m - old);
end;

procedure TLineStore.EditLine(i, from, delCount: Integer; const ins: string);
var
  p, old, m, del: Integer;
begin
  if (i < 0) or (i >= Count) then begin Failed := True; Exit; end;
  old := LineLen(i);
  if from < 0 then from := 0;
  if from > old then from := old;
  del := delCount;
  if del > old - from then del := old - from;
  m := Length(ins);
  if Length(Buf) - del + m > LS_MAX_TEXT then begin Failed := True; Exit; end;
  p := GetStart(i) + from;
  DeleteBytes(p, del);
  InsertBytes(p, m, ins);
  ShiftStarts(i + 1, m - del);
end;

procedure TLineStore.InsertLine(i: Integer; const s: string);
var
  p, m, delta, j: Integer;
begin
  if (i < 0) or (i > Count) then begin Failed := True; Exit; end;
  m := Length(s);
  if Length(Buf) + m + 1 > LS_MAX_TEXT then begin Failed := True; Exit; end;
  if not WantEntries(Count + 2) then Exit;

  p := GetStart(i);                { valid for i = Count: that is the sentinel }
  delta := m + 1;                  { the new text plus one LF }
  if i < Count then
    InsertBytes(p, delta, s + #10) { s becomes line i; the old line i keeps the
                                     LF that already followed it }
  else
    InsertBytes(p - 1, delta, #10 + s);  { append: LF then s after the last line }

  { Open a slot for the new entry: entries i..Count move up one index. }
  for j := Count downto i do
    PutStart(j + 1, GetStart(j));
  { Then every entry at or after the new line's own start moves right by delta. }
  for j := i + 1 to Count + 1 do
    PutStart(j, GetStart(j) + delta);
  { Both branches put the new line's start at p: for an insert that is where the
    old line i began, and for an append p is the old sentinel, which is exactly
    where the text after the appended LF begins. }
  PutStart(i, p);
  Count := Count + 1;
  PutStart(Count, Length(Buf) + 2);
end;

procedure TLineStore.DeleteLine(i: Integer);
var
  p, m, j: Integer;
begin
  if (i < 0) or (i >= Count) then begin Failed := True; Exit; end;
  if Count = 1 then
  begin
    MakeEmpty;                     { the store is never allowed to hold nothing }
    Exit;
  end;
  p := GetStart(i);
  m := LineLen(i) + 1;             { the line plus one separator }
  if i = Count - 1 then Dec(p);    { last line: take the LF BEFORE it instead }
  DeleteBytes(p, m);
  { Close the slot: entries i+1..Count move down one index and left by m bytes. }
  for j := i to Count - 1 do
    PutStart(j, GetStart(j + 1) - m);
  Count := Count - 1;
  PutStart(Count, Length(Buf) + 2);
end;

function TLineStore.LoadFrom(const data: string; out crlf, lf: Integer): Boolean;
var
  i, lnStart, li, n, outLen, pos, keepLen: Integer;
begin
  LoadFrom := False;
  crlf := 0; lf := 0;
  n := Length(data);

  { Pass 1: exact line count and ending counts. The split below always produces
    (breaks + 1) lines - the segment after the last break becomes a line even
    when it is empty - so this is exact, not a guess, and it is always >= 1.
    Sizing once here is what the front-end used to do with SetLength(+1) per
    line, which reallocated and copied the pointer array once PER LINE and held
    the old and new arrays at the same time. }
  li := 1;
  i := 1;
  while i <= n do
    if data[i] = #13 then
    begin
      Inc(li);
      if (i < n) and (data[i+1] = #10) then begin Inc(crlf); Inc(i, 2) end
      else begin Inc(lf); Inc(i); end;
    end
    else if data[i] = #10 then
    begin
      Inc(li); Inc(lf); Inc(i);
    end
    else Inc(i);

  if not WantEntries(li + 1) then Exit;

  { The normalised text is exactly `input - one byte per CRLF`, so this is one
    exact allocation and nothing else. It is filled with Move: loading
    allocates once and never builds a string per line. }
  outLen := n - crlf;
  keepLen := Length(Buf);
  SetLength(Buf, outLen);
  if Length(Buf) <> outLen then
  begin
    SetLength(Buf, keepLen);
    Failed := True;
    Exit;
  end;

  pos := 1;
  li := 0;
  lnStart := 1;
  i := 1;
  PutStart(0, 1);
  while i <= n do
    if (data[i] = #13) or (data[i] = #10) then
    begin
      if i > lnStart then
      begin
        Move(data[lnStart], Buf[pos], i - lnStart);
        Inc(pos, i - lnStart);
      end;
      Buf[pos] := #10;
      Inc(pos);
      PutStart(li + 1, pos);       { pos is now where the next line begins }
      Inc(li);
      if (data[i] = #13) and (i < n) and (data[i+1] = #10) then
        Inc(i, 2)
      else
        Inc(i);
      lnStart := i;
    end
    else Inc(i);
  { The segment after the last break is a line even when it is empty. }
  if n >= lnStart then
  begin
    Move(data[lnStart], Buf[pos], n - lnStart + 1);
    Inc(pos, n - lnStart + 1);
  end;
  SetLength(Buf, pos - 1);
  Count := li + 1;
  PutStart(Count, Length(Buf) + 2);
  Failed := False;
  LoadFrom := True;
end;

end.
