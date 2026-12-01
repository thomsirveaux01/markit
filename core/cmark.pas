(*!
 * cmark.pas — CommonMark 0.31.2 parser (platform-independent core).
 *
 * "Time to Mark It!" — one shared FPC engine for DOS + Windows.
 * Intentionally free of SysUtils so the DOS (i8086, small model) build
 * stays small. Only RTL/system string + char functions are used.
 *
 * Produces a block tree; leaf blocks carry parsed inline children.
 *!*)
{$mode objfpc}{$H+}
unit cmark;

interface

type
  TBlockType = (btParagraph, btHeading, btThematicBreak, btCodeBlock,
                btBlockQuote, btList, btListItem, btHtmlBlock, btDocument);

  TInlineType = (itText, itNewline, itHardBreak, itCodeSpan, itEmph, itStrong,
                 itLink, itImage, itHtmlInline, itBackslashEscape);

  { A slice of pooled document text: an address and a length, and NOTHING else.
    Deliberately not a `string` - a record that contains a managed field makes
    the i8086 compiler emit its automatic refcounting around every assignment,
    and that bookkeeping is the fault family that kills HTML export (T1). The
    pool owns the bytes; see "document byte pool" in the implementation section. }
  TSlice = record
    p: PChar;      { Nil when empty }
    len: Integer;
  end;
  PSlice = ^TSlice;

  PInline = ^TInline;
  TInline = record
    it: TInlineType;
    { all three are pooled slices - see the document byte pool. `url` also does
      double duty as the emphasis-delimiter flag pair (see CanOpenD/CanCloseD),
      which is preserved exactly as it was. }
    data: TSlice;
    url: TSlice;
    title: TSlice;
    origLen: Byte; { original delimiter-run length (emphasis only) }
    parent: PInline;
    firstChild: PInline;
    lastChild: PInline;
    nextSibling: PInline;
    prevSibling: PInline;
  end;

  PBlock = ^TBlock;
  TBlock = record
    bt: TBlockType;
    startLine: LongInt;
    parent: PBlock;
    firstChild: PBlock;
    lastChild: PBlock;
    nextSibling: PBlock;
    { the block's source lines: a raw, hand-grown array of slices plus its
      count and capacity. NOT `array of string` - that one field is both the
      per-line heap overhead and a managed field in a heap record. }
    content: PSlice;
    contentCount: Integer;
    contentCap: Integer;
    level: Byte;
    setext: Boolean;
    fenceChar: Char;
    fenceLen: Byte;
    fenceIndent: Byte;
    isFenced: Boolean;
    info: TSlice;        { fenced-code info string, pooled }
    htmlType: Byte;
    listType: Byte;
    listDelim: Byte;
    bulletChar: Char;
    listStart: LongInt;
    listTight: Boolean;
    markerWidth: Byte;
    padding: Byte;
    itemHasParagraph: Boolean;
    lastLineBlank: Boolean; { cmark CMARK_NODE__LAST_LINE_BLANK }
    inlines: PInline;
  end;

  TWriteProc = procedure(const S: string);

  { A link reference definition: its destination and title.
    Both are pooled slices, so this record has NO managed field. It used to be
    two long strings, which made `array of TLinkRef` a MANAGED dynamic array -
    and it was the only managed dynamic array in the engine that grew solely
    because a document contained a link reference definition. Documents
    containing one are exactly the documents that died on the i8086 target.
    See rules.md T1. }
  TLinkRef = record
    url: TSlice;
    title: TSlice;
  end;
  PLinkRef = ^TLinkRef;

  TParser = object
  private
    { The document's split lines: a raw growable array of pooled slices.
      It used to be `array of string` - a dynamic array is a MANAGED type even
      when its elements are not, and this one sat inside a heap-allocated class
      instance, which is precisely the fatal shape measured in rules.md T1, on
      top of costing a separate heap string (16-20 B of header) per line.
      This was the last managed field in the engine. }
    FLines: PSlice;
    FLineCount, FLineCap: Integer;
    { Parse's scratch parent-chain array, raw for the same reason and grown on
      demand; see PtrArrGrow / PtrArrAt. }
    FPath: PBlock;
    FPathCap: Integer;
    FCurrent: PBlock;
    { raw growable arrays, not dynamic arrays: see RefArrAppend. The table
      holds no managed field at all, so the compiler emits no bookkeeping
      around it. } 
    FRefs: PLinkRef;
    FRefLabels: PSlice;
    FRefCount, FRefCap: Integer;
    function FindRef(const ALabel: string): Integer;
    procedure AddRef(const ALabel, AUrl, ATitle: string);
    function IsContainer(B: PBlock): Boolean;
    function MatchesBlockQuote(const S: string): Boolean;
    function StripBlockQuote(const S: string; SC: Integer; out NewCol: Integer): string;
    function MatchesItem(B: PBlock; const S: string; SC: Integer): Boolean;
    function StripIndentTo(const S: string; Col: Integer): string;
    function InterruptsParagraph(const S: string; listInterrupts: Boolean): Boolean;
    function OpenNewBlocks(parent: PBlock; const S: string; SC, lineNo: Integer): PBlock;
    function StartsCompatibleMarker(L: PBlock; const S: string): Boolean;
    procedure OpenNewItemInList(L: PBlock; const S: string; SC, lineNo: Integer);
    { The one link reference definition parser. singleLine = True for callers
      that hold a container-stripped fragment instead of a whole line (new list
      items, blockquote openers): the definition may then only span the line it
      was given. Returns lines consumed (>= 1) if valid, else 0. }
    function TryRefDefAt(firstLine: string; firstLineIdx: Integer;
                         singleLine: Boolean): Integer;
    procedure ParseInlinesInTree(B: PBlock);
    procedure DoSplit(const AText: string);
  public
    Root: PBlock;
    constructor Create;
    destructor Destroy;
    function Parse(const AText: string): PBlock;
    procedure FreeTree;
  end;
  { TParser/TInlineParser are objects, not classes (rules.md T12/T15): no VMT,
    no NewInstance/Dispatch/Create family, allocated with New/Dispose. } 
  PParser = ^TParser;

  procedure RenderBlockToStream(B: PBlock; W: TWriteProc);

  { True once ANY allocation inside the engine has failed, for the whole of the
    parse that failed (Parse clears it, so it always describes the current or
    most recent parse). The engine deliberately does NOT raise on a failed
    allocation: a raise would have to be caught by every caller, and an
    uncaught one is the runtime-error-217 family this project keeps dying of.
    Instead the allocation helpers mark the failure and the structures stay
    internally consistent - a grow that failed leaves the old array in place and
    its entry is simply not appended, a pooled slice comes back empty - so the
    tree is incomplete but always safe to free and never reads or writes outside
    a block it owns. The caller that asked for the parse checks this flag,
    discards the result, reports the failure and deletes the file it made.
    Why this is not a nicety: in the large model an unchecked nil from GetMem is
    a write to 0000:0000, i.e. the interrupt vector table, which is exactly why
    the 2,050-line export wedge looked like a hung machine instead of an error. } 
  function CmarkOutOfMemory: Boolean;

implementation

uses cmarkutil;

var
  { last character written by the block renderer (for cr() conditional
    newlines, matching cmark's html.c). #0 = nothing written yet. }
  GRenderLast: Char;
  { the outer write proc for the current render pass (set by RenderBlockToStream) }
  GTargetW: TWriteProc;

procedure GW(const s: string);
begin
  if @GTargetW <> nil then GTargetW(s);
  if Length(s) > 0 then GRenderLast := s[Length(s)];
end;

{ forward declarations for out-of-order functions }
function ParseListMarker(const ALine: string; out IsOrdered: Boolean;
  out Delim: Byte; out Start: LongInt; out MarkerWidth: Integer;
  out ContentStart: Integer; out ContentCol: Integer;
  out MarkerChar: Char; interruptsParagraph: Boolean): Boolean; forward;
procedure FinalizeLists(B: PBlock); forward;
procedure ClearAncestorFlags(B: PBlock); forward;
function EndsWithBlankLine(B: PBlock): Boolean; forward;
function ParseInlineString(const S: string; ARefs: PLinkRef;
  ARefLabels: PSlice; ARefCount: Integer): PInline; forward;
procedure FreeInline(I: PInline); forward;
function DecodeUrlOrTitle(const S: string): string; forward;
function PlainText(I: PInline): string; forward;
function PlainTextChildren(I: PInline): string; forward;

{ HTML5 named character references (2125 entities) — see entities.inc. } 
{$I entities.inc}

{ Clean a link URL: trim, then decode backslash escapes + entities. } 
function CleanUrl(const S: string): string;
begin
  Result := DecodeUrlOrTitle(TrimStr(S));
end;

{ Clean a link title: strip one pair of surrounding delimiters if present,
  then decode backslash escapes + entities. (cmark_clean_title.) } 
function CleanTitle(const S: string): string;
var
  t: string;
begin
  t := S;
  if Length(t) >= 2 then
  begin
    if (t[1] = '"') and (t[Length(t)] = '"') then
      t := Copy(t, 2, Length(t) - 2)
    else if (t[1] = #$27) and (t[Length(t)] = #$27) then
      t := Copy(t, 2, Length(t) - 2)
    else if (t[1] = '(') and (t[Length(t)] = ')') then
      t := Copy(t, 2, Length(t) - 2);
  end;
  Result := DecodeUrlOrTitle(t);
end;

{ ===================== document byte pool =====================
  Every byte of document text the engine KEEPS lives here: bump-allocated out of
  chunks, freed in one go when the tree goes away (TParser.FreeTree). Records
  hold TSlice values, so nothing in between is reference counted, finalised or
  tracked - which is the point: on the i8086 target the compiler's automatic
  managed-field bookkeeping is the T1 fault family, and a pooled slice also drops
  the ~16-20 byte header each `string` per line costs (T14, the RAM ceiling).
  CONTRACT: a tree belongs to the parser that built it. Slices are only valid
  until that parser's tree is freed; nothing may keep a slice past that point.
  Alignment is not needed - slices are text and the 8086 reads unaligned. }
const
  PoolChunkSize = 4096;
type
  PPoolChunk = ^TPoolChunk;
  TPoolChunk = record
    next: PPoolChunk;
    size: LongInt;   { usable bytes in this chunk }
    used: LongInt;   { bytes handed out so far }
  end;                 { the data begins immediately after the header }
var
  PoolHead: PPoolChunk = Nil;
  PoolBytes: LongInt = 0;   { total pooled; for the RAM telemetry }
  { Set by every engine allocation that fails; see CmarkOutOfMemory. }
  CmarkOOM: Boolean = False;

function CmarkOutOfMemory: Boolean;
begin
  Result := CmarkOOM;
end;

function PoolAlloc(n: LongInt): Pointer;
var
  c: PPoolChunk;
  space: LongInt;
begin
  Result := Nil;
  if n <= 0 then Exit;
  c := PoolHead;
  if (c = Nil) or (c^.used + n > c^.size) then
  begin
    { a fresh chunk, at least as big as the request, so one very long line needs
      no special case. The tail of the old chunk is abandoned - fine at 4 KB. }
    space := n;
    if space < PoolChunkSize then space := PoolChunkSize;
    GetMem(c, SizeOf(TPoolChunk) + space);
    if c = Nil then
    begin
      CmarkOOM := True;
      Exit;                 { Result is already Nil; nothing is written }
    end;
    c^.size := space;
    c^.used := 0;
    c^.next := PoolHead;
    PoolHead := c;
  end;
  Result := PChar(PoolHead) + SizeOf(TPoolChunk) + PoolHead^.used;
  Inc(PoolHead^.used, n);
  Inc(PoolBytes, n);
end;

procedure PoolReset;
var
  c, n: PPoolChunk;
begin
  c := PoolHead;
  while c <> Nil do
  begin
    n := c^.next;
    FreeMem(c);
    c := n;
  end;
  PoolHead := Nil;
  PoolBytes := 0;
end;

{ n copies of one character, straight into the pool. Replaces the old
  `for k := 1 to num do s := s + ch` loop that built every emphasis delimiter
  run one concatenation at a time. }
function PoolAddChar(c: Char; n: Integer): TSlice;
begin
  if n <= 0 then
  begin
    Result.p := Nil;
    Result.len := 0;
    Exit;
  end;
  Result.p := PoolAlloc(n);
  if Result.p = Nil then
  begin
    Result.len := 0;        { empty slice: every reader is length-guarded }
    Exit;
  end;
  Result.len := n;
  FillChar(Result.p^, n, c);
end;

{ s with one more character on the end. The old bytes stay pooled (append-only
  pool) - two bytes at worst, and only for delimiter flag strings. }
function SliceWithChar(const s: TSlice; c: Char): TSlice;
begin
  Result.len := s.len + 1;
  Result.p := PoolAlloc(Result.len);
  if Result.p = Nil then
  begin
    Result.len := 0;
    Exit;
  end;
  if s.len > 0 then Move(s.p^, Result.p^, s.len);
  (Result.p + s.len)^ := c;
end;

{ 1-based, exactly like S[i], so the converted call sites read unchanged. }
function SliceChar(const s: TSlice; i: Integer): Char;
begin
  Result := (s.p + (i - 1))^;
end;

function PoolAddStr(const s: string): TSlice;
begin
  Result.len := Length(s);
  if Result.len <= 0 then
  begin
    Result.p := Nil;
    Result.len := 0;
    Exit;
  end;
  Result.p := PoolAlloc(Result.len);
  if Result.p = Nil then
  begin
    Result.len := 0;
    Exit;
  end;
  Move(s[1], Result.p^, Result.len);
end;

{ s[start..start+len-1] copied straight into the pool; `start` is 1-based like
  s[i]. DoSplit uses this so splitting a document allocates NOTHING outside the
  pool - the old code stored a separate `Copy()` string per line. }
function PoolAddSubstr(const s: string; start, len: Integer): TSlice;
begin
  if (len <= 0) or (start < 1) then
  begin
    Result.p := Nil;
    Result.len := 0;
    Exit;
  end;
  Result.len := len;
  Result.p := PoolAlloc(len);
  if Result.p = Nil then
  begin
    Result.len := 0;
    Exit;
  end;
  Move(s[start], Result.p^, len);
end;

{ Copy(s, start, len) over a raw character buffer of n bytes. FPC's Copy
  semantics were MEASURED, not assumed: empty for len <= 0 and for a start past
  the end; a start below 1 clamps up to 1 with the count UNCHANGED (FPC returns
  5 characters for Copy('abcdefghij', 0, 5)); the result truncates at the end.
  The end-test is written `len > n - start + 1` rather than `start + len - 1 > n`
  on purpose: on a 16-bit target Integer is Int16 and `start + len` can overflow
  silently, because range checking is unavailable there. }
function SliceCopyP(base: PChar; n, start, len: Integer): string;
begin
  Result := '';
  if (len <= 0) or (start > n) then Exit;
  if start < 1 then start := 1;
  if len > n - start + 1 then len := n - start + 1;
  if len <= 0 then Exit;
  SetLength(Result, len);
  Move(base[start - 1], Result[1], len);
end;

{ The array of slices is addressed by BYTE OFFSET rather than as a Pascal array:
  a declared `array[0..N] of TSlice` would put a hard ceiling on the number of
  lines in a block and would raise a range error under the native -Cr build that
  runs the conformance suite. Pointer arithmetic is checked by nothing. }
function SliceAt(base: PSlice; i: Integer): TSlice;
begin
  Result := PSlice(PChar(base) + LongInt(i) * SizeOf(TSlice))^;
end;

procedure SlicePut(base: PSlice; i: Integer; const s: TSlice);
begin
  PSlice(PChar(base) + LongInt(i) * SizeOf(TSlice))^ := s;
end;

{ Growth policy for the hand-grown arrays: needed + 25 %, never doubling.
  Doubling is the reflex, and on this target it is the wrong one: it guarantees
  that the single largest request the program ever makes is TWICE the memory it
  actually needs, on a heap with only a few kilobytes left. 25 % slack keeps the
  realloc count logarithmic (about 23 for 2,050 entries, ~60 KB of copying in
  total - nothing) while cutting the worst-case request to a quarter over the
  need, and unlike a fixed step size it never over-allocates a small array by a
  large factor (a 17-line paragraph gets 28 slots, not 272). Defined before
  every caller: PtrArrGrow, SliceArrAppend and RefArrAppend all use it. }
function GrowCap(n, cap: Integer): Integer;
begin
  if n < 16 then n := 16;
  Result := n + (n div 4) + 8;
  if Result <= cap then Result := cap + 1;   { cannot happen; belt and braces }
end;

{ A raw growable array of pointers, addressed by BYTE OFFSET for exactly the
  reason given above for slices: a declared `array[0..N] of PBlock` would either
  cap the container nesting depth or raise a range error under the native -Cr
  conformance build. }
function PtrArrAt(base: PBlock; i: Integer): PBlock;
begin
  Result := PBlock(PPointer(PChar(base) + LongInt(i) * SizeOf(PBlock))^);
end;

procedure PtrArrPut(base: PBlock; i: Integer; v: PBlock);
begin
  PPointer(PChar(base) + LongInt(i) * SizeOf(PBlock))^ := Pointer(v);
end;

{ Make a raw pointer array hold at least n entries, growing geometrically so a
  per-entry call stays O(1) amortised. Slots past the caller's count are never
  read, so the new tail needs no initialisation. }
procedure PtrArrGrow(var base: PBlock; var cap: Integer; n: Integer);
var
  ncap: Integer;
  p: PBlock;
begin
  if n <= cap then Exit;
  ncap := GrowCap(n, cap);      { growth policy lives in GrowCap }
  GetMem(p, LongInt(ncap) * SizeOf(PBlock));
  if p = Nil then
  begin
    { The old array stays exactly as it was, capacity included, so everything
      already in it remains valid. The caller checks CmarkOutOfMemory and stops:
      nothing may write past the capacity the array still has. }
    CmarkOOM := True;
    Exit;
  end;
  if cap > 0 then Move(base^, p^, LongInt(cap) * SizeOf(PBlock));
  if base <> Nil then FreeMem(base);
  base := p;
  cap := ncap;
end;

function SliceToStr(const s: TSlice): string;
begin
  if (s.p = Nil) or (s.len <= 0) then Result := ''
  else
  begin
    SetLength(Result, s.len);
    Move(s.p^, Result[1], s.len);
  end;
end;

{ Join content slices with #10 between them, in ONE pass: the total length is
  summed first so the result string is allocated exactly once. The loop this
  replaces built the same string as `txt := txt + SliceToStr(...)` per line,
  which reallocates and copies the whole accumulator for every line - O(n^2).
  On the ladder document (one paragraph of 2,050 soft-wrapped lines) that was
  ~23 MB of copying on a machine with no memory to spare, and the repeated
  realloc churn was itself a peak-memory hazard: the copy exists BEFORE the old
  string is freed, so the transient need was twice the final length. A nil or
  empty slice contributes nothing, exactly as SliceToStr returned ''. }
function JoinSlicesNL(arr: PSlice; count: Integer): string;
var
  total, pos: LongInt;
  s: TSlice;
  i: Integer;
begin
  total := 0;
  for i := 0 to count - 1 do
  begin
    if i > 0 then Inc(total);
    s := SliceAt(arr, i);
    if (s.p <> Nil) and (s.len > 0) then Inc(total, s.len);
  end;
  SetLength(Result, total);
  if total = 0 then Exit;
  pos := 1;
  for i := 0 to count - 1 do
  begin
    if i > 0 then
    begin
      Result[pos] := #10;
      Inc(pos);
    end;
    s := SliceAt(arr, i);
    if (s.p <> Nil) and (s.len > 0) then
    begin
      Move(s.p^, Result[pos], s.len);
      Inc(pos, s.len);
    end;
  end;
end;

procedure SliceArrAppend(var arr: PSlice; var count, cap: Integer; const s: TSlice);
var
  ncap: Integer;
  p: PSlice;
begin
  if count >= cap then
  begin
    ncap := GrowCap(count + 1, cap);
    GetMem(p, LongInt(ncap) * SizeOf(TSlice));
    if p = Nil then
    begin
      { Keep the old array and drop this entry: count never passes cap, so every
        later read stays inside the block that is actually allocated. }
      CmarkOOM := True;
      Exit;
    end;
    if cap > 0 then
    begin
      Move(arr^, p^, LongInt(count) * SizeOf(TSlice));
      FreeMem(arr);
    end;
    arr := p;
    cap := ncap;
  end;
  SlicePut(arr, count, s);
  Inc(count);
end;

{ Compare a pooled slice against a long string, byte for byte, without first
  building a string out of the slice. } 
function SliceEqStr(const A: TSlice; const B: string): Boolean;
var
  i, n: Integer;
begin
  n := Length(B);
  if A.len <> n then Exit(False);
  if n = 0 then Exit(True);
  if A.p = Nil then Exit(False);
  for i := 0 to n - 1 do
    if A.p[i] <> B[i + 1] then Exit(False);
  Result := True;
end;

{ The link-reference table, grown by hand: a raw GetMem array of TLinkRef plus
  a parallel raw array of labels, both append-only and both freed wholesale.
  Deliberately NOT dynamic arrays - stage 1 used exactly this shape for
  TBlock.content for exactly this reason. Slots past `count` are never read, so
  the freshly allocated tail needs no initialisation. }
procedure RefArrAppend(var refs: PLinkRef; var labels: PSlice;
  var count, cap: Integer; const ALabel, AUrl, ATitle: TSlice);
var
  ncap: Integer;
  rp: PLinkRef;
  lp: PSlice;
begin
  if count >= cap then
  begin
    ncap := GrowCap(count + 1, cap);
    GetMem(rp, LongInt(ncap) * SizeOf(TLinkRef));
    if rp = Nil then
    begin
      CmarkOOM := True;
      Exit;                   { the old table stays in place; ref not added }
    end;
    GetMem(lp, LongInt(ncap) * SizeOf(TSlice));
    if lp = Nil then
    begin
      { labels[] is the pair of refs[]: never hand back one half of a failed
        pair, or the two arrays would have different capacities. }
      FreeMem(rp);
      CmarkOOM := True;
      Exit;
    end;
    if cap > 0 then
    begin
      Move(refs^, rp^, LongInt(count) * SizeOf(TLinkRef));
      Move(labels^, lp^, LongInt(count) * SizeOf(TSlice));
      FreeMem(refs);
      FreeMem(labels);
    end;
    refs := rp;
    labels := lp;
    cap := ncap;
  end;
  refs[count].url := AUrl;
  refs[count].title := ATitle;
  SlicePut(labels, count, ALabel);
  Inc(count);
end;

procedure RefArrFree(var refs: PLinkRef; var labels: PSlice;
  var count, cap: Integer);
begin
  if refs <> Nil then FreeMem(refs);
  if labels <> Nil then FreeMem(labels);
  refs := Nil;
  labels := Nil;
  count := 0;
  cap := 0;
end;

{ ===================== block helpers ===================== }

function NewBlock(AType: TBlockType; ALine: LongInt): PBlock;
begin
  New(Result);
  Result^.bt := AType;
  Result^.startLine := ALine;
  Result^.parent := Nil;
  Result^.firstChild := Nil;
  Result^.lastChild := Nil;
  Result^.nextSibling := Nil;
  Result^.content := Nil;
  Result^.contentCount := 0;
  Result^.contentCap := 0;
  Result^.level := 0;
  Result^.setext := False;
  Result^.fenceChar := #0;
  Result^.fenceLen := 0;
  Result^.isFenced := False;
  Result^.info.p := Nil;
  Result^.info.len := 0;
  Result^.htmlType := 0;
  Result^.listType := 0;
  Result^.listDelim := 0;
  Result^.listStart := 1;
  Result^.listTight := True;
  Result^.markerWidth := 0;
  Result^.padding := 0;
  Result^.itemHasParagraph := False;
  Result^.lastLineBlank := False;
  Result^.inlines := Nil;
end;

procedure FreeBlock(B: PBlock);
var
  c, n: PBlock;
begin
  if B = Nil then Exit;
  c := B^.firstChild;
  while c <> Nil do
  begin
    n := c^.nextSibling;
    FreeBlock(c);
    c := n;
  end;
  FreeInline(B^.inlines);
  { the raw line array goes with the block; the TEXT it points at belongs to the
    pool and is released by PoolReset, not here }
  if B^.content <> Nil then FreeMem(B^.content);
  Dispose(B);
end;

procedure AppendChild(parent, child: PBlock);
begin
  child^.parent := parent;
  child^.nextSibling := Nil;
  if parent^.lastChild = Nil then
  begin
    parent^.firstChild := child;
    parent^.lastChild := child;
  end
  else
  begin
    parent^.lastChild^.nextSibling := child;
    parent^.lastChild := child;
  end;
end;

procedure AddLine(B: PBlock; const ALine: string);
begin
  SliceArrAppend(B^.content, B^.contentCount, B^.contentCap, PoolAddStr(ALine));
end;

{ The same, but taking bytes that are ALREADY in the pool: the block content
  slice points straight at them instead of copying them a second time. Used for
  a paragraph-continuation line that container matching left untouched, which is
  the common case - and the one that matters, because it is every line of a long
  plain document. Without it the document text is held twice: once as the
  DoSplit pool copy and again as the per-block content copy (22.5 KB each for the
  2,050-line ladder document, on a heap that has no 22.5 KB to spare).
  Lifetime is safe: the pool is append-only, no pool bytes are ever rewritten,
  and PoolReset - which runs from FreeTree, before the next parse - frees the
  chunks that BOTH the FLines slices and these borrowed slices point into. }
procedure AddLineSlice(B: PBlock; const SL: TSlice);
begin
  SliceArrAppend(B^.content, B^.contentCount, B^.contentCap, SL);
end;

{ True when TrimLeft(S) would change S. Only the FIRST character matters:
  TrimLeft stops at the first non-blank, so if S[1] is not blank the result is
  S itself. Callers use this to decide whether a pool slice can be borrowed
  instead of copied - see AddLineSlice. }
function StartsBlank(const S: string): Boolean;
begin
  Result := (Length(S) > 0) and IsBlankChar(S[1]);
end;

{ ===================== inline helpers ===================== }

function NewInline(AType: TInlineType; const AData: string = ''): PInline;
begin
  New(Result);
  Result^.it := AType;
  Result^.data := PoolAddStr(AData);
  Result^.url.p := Nil;
  Result^.url.len := 0;
  Result^.title.p := Nil;
  Result^.title.len := 0;
  Result^.origLen := 0;
  Result^.parent := Nil;
  Result^.firstChild := Nil;
  Result^.lastChild := Nil;
  Result^.nextSibling := Nil;
  Result^.prevSibling := Nil;
end;

{ NewInline with the text taken from a raw buffer instead of a string, so the
  caller never has to materialise one. }
function NewInlineData(AType: TInlineType; base: PChar; len: Integer): PInline;
begin
  Result := NewInline(AType);
  if len > 0 then
  begin
    Result^.data.p := PoolAlloc(len);
    if Result^.data.p = Nil then
    begin
      Result^.data.len := 0;
      Exit;
    end;
    Result^.data.len := len;
    Move(base^, Result^.data.p^, len);
  end;
end;

procedure FreeInline(I: PInline);
var
  c, n: PInline;
begin
  if I = Nil then Exit;
  c := I^.firstChild;
  while c <> Nil do
  begin
    n := c^.nextSibling;
    FreeInline(c);
    c := n;
  end;
  Dispose(I);
end;

procedure AppendInline(parent, child: PInline);
begin
  child^.parent := parent;
  child^.nextSibling := Nil;
  child^.prevSibling := parent^.lastChild;
  if parent^.lastChild = Nil then
  begin
    parent^.firstChild := child;
    parent^.lastChild := child;
  end
  else
  begin
    parent^.lastChild^.nextSibling := child;
    parent^.lastChild := child;
  end;
end;

{ Remove a node from its parent's sibling list (doubly-linked). }
procedure UnhookInline(node: PInline);
var
  P, N: PInline;
begin
  if node = Nil then Exit;
  P := node^.prevSibling;
  N := node^.nextSibling;
  if P <> Nil then
    P^.nextSibling := N
  else if node^.parent <> Nil then
    node^.parent^.firstChild := N;
  if N <> Nil then
    N^.prevSibling := P
  else if node^.parent <> Nil then
    node^.parent^.lastChild := P;
  node^.prevSibling := Nil;
  node^.nextSibling := Nil;
  node^.parent := Nil;
end;

{ Move every child of src to the end of dst, unhooking each from src first
  (AppendInline alone would leave src^.firstChild dangling -> infinite loop). } 
procedure MoveInlineChildren(src, dst: PInline);
var
  c: PInline;
begin
  while src^.firstChild <> Nil do
  begin
    c := src^.firstChild;
    UnhookInline(c);
    AppendInline(dst, c);
  end;
end;

{ ===================== line classification ===================== }

function AtxHeading(const ALine: string; out Level: Integer; out ContentStart: Integer): Integer;
var
  i, n: Integer;
begin
  Level := 0; ContentStart := 0;
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if (i > Length(ALine)) or (ALine[i] <> '#') then Exit(0);
  n := 0;
  while (i <= Length(ALine)) and (ALine[i] = '#') do begin Inc(n); Inc(i); end;
  if n > 6 then Exit(0);
  if (i <= Length(ALine)) and (ALine[i] <> ' ') and (ALine[i] <> #9) then Exit(0);
  Level := n;
  ContentStart := i;
  Result := n;
end;

function IsThematicBreak(const ALine: string): Boolean;
var
  i, count: Integer;
  c: Char;
begin
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if i > Length(ALine) then Exit(False);
  c := ALine[i];
  if not (c in ['-', '*', '_']) then Exit(False);
  count := 0;
  while i <= Length(ALine) do
  begin
    if ALine[i] = c then Inc(count)
    else if (ALine[i] <> ' ') and (ALine[i] <> #9) then Exit(False);
    Inc(i);
  end;
  Result := count >= 3;
end;

function SetextUnderline(const ALine: string): Integer;
var
  i, n: Integer;
  c: Char;
begin
  Result := 0;
  i := 1;
  { setext underlines may be indented at most 3 spaces } 
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if i > Length(ALine) then Exit(0);
  c := ALine[i];
  if (c <> '=') and (c <> '-') then Exit(0);
  n := 0;
  { the underline is a single run of c (no internal spaces) } 
  while i <= Length(ALine) do
  begin
    if ALine[i] = c then Inc(n)
    else Break;
    Inc(i);
  end;
  { only trailing spaces/tabs are allowed after the run } 
  while i <= Length(ALine) do
  begin
    if (ALine[i] <> ' ') and (ALine[i] <> #9) then Exit(0);
    Inc(i);
  end;
  if n = 0 then Exit(0);
  if c = '=' then Result := 1 else Result := 2;
end;

function FencedOpen(const ALine: string; out FenceChar: Char; out FenceLen: Integer; out Info: string; out Indent: Integer): Boolean;
var
  i, n, fs: Integer;
  c: Char;
begin
  Result := False;
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if i > Length(ALine) then Exit(False);
  fs := i; { fence start (1-based); leading spaces = fs - 1 }
  c := ALine[i];
  if not (c in ['`', '~']) then Exit(False);
  n := 0;
  while (i <= Length(ALine)) and (ALine[i] = c) do begin Inc(n); Inc(i); end;
  if n < 3 then Exit(False);
  Info := TrimStr(Copy(ALine, i, Length(ALine) - i + 1));
  { backtick fences: the info string cannot contain a backtick } 
  if (c = '`') and (Pos('`', Info) > 0) then Exit(False);
  FenceChar := c;
  FenceLen := n;
  Indent := fs - 1;
  Result := True;
end;

function FencedClose(B: PBlock; const ALine: string): Boolean;
var
  i, n: Integer;
  c: Char;
begin
  Result := False;
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if i > Length(ALine) then Exit(False);
  c := ALine[i];
  if c <> B^.fenceChar then Exit(False);
  n := 0;
  while (i <= Length(ALine)) and (ALine[i] = c) do begin Inc(n); Inc(i); end;
  if n < B^.fenceLen then Exit(False);
  while i <= Length(ALine) do
  begin
    if (ALine[i] <> ' ') and (ALine[i] <> #9) then Exit(False);
    Inc(i);
  end;
  Result := True;
end;

{ True if S (already lowercased) is one of the CommonMark block-level tag names. } 
function IsBlockTagName(const S: string): Boolean;
{
  One packed |-delimited blob instead of 62 separate AnsiString constants: the
  array form costs 62 far pointers plus a 4-byte header per string on this
  target, and every comparison was a call into the string-equality helper.
  S arrives already lowercased and only ever [a-z0-9], so the delimiters make
  the match whole-word. Measured -890 B, DGROUP -778 B.
}
const
  Blob: string = '|address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h1|h2|h3|h4|h5|h6|head|header|hr|html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul|';
var
  t: string;
begin
  { Built by sequential append, NOT as '|' + S + '|'. A three-operand `+`
    chain compiles to RTL _fpc_ansistr_concat_multi_ (1,167 B); a two-operand
    one uses _fpc_ansistr_concat_, which is linked anyway. Every multi-way
    concat in the program has to go for that helper to unlink - see rules.md
    T9 and gotcha 71. } 
  t := '|';
  t := t + S;
  t := t + '|';
  Result := Pos(t, Blob) > 0;
end;

{ Validate a complete open or close HTML tag in t (t[1] = '<').
  Returns the 1-based index of the terminating '>', or 0 if t is not a valid
  complete tag. Mirrors cmark's opentag/closetag/attribute scanners:
    tagname        = [A-Za-z][A-Za-z0-9-]*
    attributename  = [a-zA-Z_:][a-zA-Z0-9:._-]*
    unquotedvalue  = [^ \t\r\n\v\f"'=<>`]+   (non-empty)
    attrvalue      = unquoted | '...' | "..."
    attrvaluespec  = spacechar* [=] spacechar* attrvalue
    attribute      = spacechar+ attributename attributevaluespec?
    opentag        = tagname attribute* spacechar* [/]? [>]
    closetag       = [/] tagname spacechar* [>] } 
function ScanCompleteHtmlTag(const t: string): Integer;
var
  i, n: Integer;
  function IsSp(c: Char): Boolean;
  begin
    Result := (c = ' ') or (c = #9);
  end;
  function IsAlphaC(c: Char): Boolean;
  begin
    Result := (c in ['a'..'z','A'..'Z']);
  end;
  { returns position just past the attributename, or 0 if none } 
  function ScanAttrName(pos: Integer): Integer;
  begin
    if (pos > Length(t)) or not (t[pos] in ['a'..'z','A'..'Z','_',':']) then Exit(0);
    Inc(pos);
    while (pos <= Length(t)) and
          (t[pos] in ['a'..'z','A'..'Z','0'..'9',':','.', '_', '-']) do Inc(pos);
    Result := pos;
  end;
  { returns position just past the attribute value, or 0 if none } 
  function ScanAttrValue(pos: Integer): Integer;
  begin
    Result := 0;
    if (pos > Length(t)) then Exit(0);
    if t[pos] = '"' then
    begin
      Inc(pos);
      while (pos <= Length(t)) and (t[pos] <> '"') do Inc(pos);
      if pos > Length(t) then Exit(0);
      Inc(pos);
    end
    else if t[pos] = #39 then
    begin
      Inc(pos);
      while (pos <= Length(t)) and (t[pos] <> #39) do Inc(pos);
      if pos > Length(t) then Exit(0);
      Inc(pos);
    end
    else
    begin
      if IsSp(t[pos]) then Exit(0);
      if (t[pos] in ['"', #39, '=', '<', '>', '`']) then Exit(0);
      while (pos <= Length(t)) and not IsSp(t[pos]) and
            not (t[pos] in ['"', #39, '=', '<', '>', '`']) do Inc(pos);
    end;
    Result := pos;
  end;
begin
  Result := 0;
  i := 2;
  if (i > Length(t)) then Exit(0);
  if t[i] = '/' then
  begin
    { closetag = / tagname spacechar* > } 
    Inc(i);
    if (i > Length(t)) or not IsAlphaC(t[i]) then Exit(0);
    Inc(i);
    while (i <= Length(t)) and (t[i] in ['a'..'z','A'..'Z','0'..'9','-']) do Inc(i);
    while (i <= Length(t)) and IsSp(t[i]) do Inc(i);
    if (i <= Length(t)) and (t[i] = '>') then Result := i;
    Exit;
  end;
  { opentag = tagname attribute* spacechar* /? > } 
  if not IsAlphaC(t[i]) then Exit(0);
  Inc(i);
  while (i <= Length(t)) and (t[i] in ['a'..'z','A'..'Z','0'..'9','-']) do Inc(i);
  while True do
  begin
    if (i > Length(t)) or not IsSp(t[i]) then Break;
    n := i;
    while (n <= Length(t)) and IsSp(t[n]) do Inc(n);
    if (n > Length(t)) or not (t[n] in ['a'..'z','A'..'Z','_',':']) then Break;
    i := ScanAttrName(n);
    if i = 0 then Exit(0);
    n := i;
    while (n <= Length(t)) and IsSp(t[n]) do Inc(n);
    if (n <= Length(t)) and (t[n] = '=') then
    begin
      Inc(n);
      while (n <= Length(t)) and IsSp(t[n]) do Inc(n);
      i := ScanAttrValue(n);
      if i = 0 then Exit(0);
    end;
  end;
  while (i <= Length(t)) and IsSp(t[i]) do Inc(i);
  if (i <= Length(t)) and (t[i] = '/') then Inc(i);
  if (i <= Length(t)) and (t[i] = '>') then Result := i;
end;

{ Returns the HTML block type (1-7, per CommonMark) if ALine starts one, else 0. } 
function HtmlBlockType(const ALine: string): Byte;
var
  t: string;
  i, j, k, tagLen: Integer;
  ok: Boolean;
begin
  Result := 0;
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if (i > Length(ALine)) or (ALine[i] <> '<') then Exit(0);
  t := LowerCase(Copy(ALine, i, Length(ALine) - i + 1));

  { Type 1: <pre/<script/<style/<textarea + (space/tab/>/EOL) } 
  if (Copy(t,1,4) = '<pre') or (Copy(t,1,7) = '<script') or
     (Copy(t,1,6) = '<style') or (Copy(t,1,9) = '<textarea') then
  begin
    if Copy(t,1,9) = '<textarea' then tagLen := 9
    else if Copy(t,1,7) = '<script' then tagLen := 7
    else if Copy(t,1,6) = '<style' then tagLen := 6
    else tagLen := 4;
    if (Length(t) = tagLen) or (t[tagLen+1] = ' ') or (t[tagLen+1] = #9) or
       (t[tagLen+1] = '>') then
    begin
      Result := 1;
      Exit;
    end;
  end;

  { Type 2: <!-- } 
  if Copy(t, 1, 4) = '<!--' then begin Result := 2; Exit; end;

  { Type 3: <? } 
  if Copy(t, 1, 2) = '<?' then begin Result := 3; Exit; end;

  { Type 5: <![CDATA[ } 
  if Copy(t, 1, 9) = '<![cdata[' then begin Result := 5; Exit; end;

  { Type 4: <! + ASCII letter } 
  if (Length(t) >= 3) and (Copy(t,1,2) = '<!') and IsAlpha(t[3]) then
  begin
    Result := 4;
    Exit;
  end;

  { Type 6: < or </ + block-level tag name + (space/tab/EOL/>//>)
    The opening and closing cases were two near-identical scans; one scan with
    the name start chosen up front is the same test and one copy of the body.
    Measured -288 B. } 
  if (Length(t) >= 3) and
     (IsAlpha(t[2]) or ((t[2] = '/') and IsAlpha(t[3]))) then
  begin
    { one scan serves both cases: the name starts after '<' or after '</' }
    i := 2;
    if t[2] = '/' then i := 3;
    j := i;
    while (j <= Length(t)) and (t[j] in ['a'..'z','0'..'9']) do Inc(j);
    tagLen := j - i;
    if (tagLen > 0) and IsBlockTagName(Copy(t, i, tagLen)) and
       ((j > Length(t)) or (t[j] = ' ') or (t[j] = #9) or (t[j] = '>') or
        ((t[j] = '/') and (j + 1 <= Length(t)) and (t[j+1] = '>'))) then
    begin
      Result := 6;
      Exit;
    end;
  end;

  { Type 7: complete open/close tag (any name) + only spaces/tabs + EOL.
    pre/script/style/textarea are already claimed by type 1 above. } 
  if (Length(t) >= 3) and
     (IsAlpha(t[2]) or ((t[2] = '/') and IsAlpha(t[3]))) then
  begin
    j := ScanCompleteHtmlTag(t);
    if j > 0 then
    begin
      ok := True;
      for k := j + 1 to Length(t) do
        if not ((t[k] = ' ') or (t[k] = #9)) then ok := False;
      if ok then
      begin
        Result := 7;
        Exit;
      end;
    end;
  end;

  Result := 0;
end;

{ True if ALine meets the end condition for an HTML block of type BType. } 
function HtmlBlockEnds(BType: Byte; const ALine: string): Boolean;
var
  low: string;
begin
  Result := False;
  low := LowerCase(TrimStr(ALine));
  case BType of
    1:
      begin
        if (Pos('</script>', low) > 0) or (Pos('</pre>', low) > 0) or
           (Pos('</style>', low) > 0) or (Pos('</textarea>', low) > 0) then
          Result := True;
      end;
    2:
      Result := (Pos('-->', ALine) > 0);
    3:
      Result := (Pos('?>', ALine) > 0);
    4:
      Result := (Pos('>', ALine) > 0);
    5:
      Result := (Pos(']]>', ALine) > 0);
    6, 7:
      Result := IsBlankLine(ALine);
  end;
end;

{ ===================== link reference definitions ===================== }


{ The only link reference definition parser. There used to be a second,
  single-line copy here for the OpenNewBlocks path; it had drifted from this one
  on bare-destination parentheses - it accepted unbalanced ones, which the spec
  forbids (spec.txt 7655-7670) - so the same definition parsed differently
  depending on whether its author happened to wrap the line. One parser, one
  rule. firstLine is the (container-stripped) current line; firstLineIdx is its
  1-based position in FLines and is only used to fetch continuation lines, so
  singleLine callers may pass any value. Returns the number of lines the
  definition spans (>= 1) if valid, else 0. }
function TParser.TryRefDefAt(firstLine: string; firstLineIdx: Integer;
                             singleLine: Boolean): Integer;
var
  curLine, curPos, maxL, destEndLine, destEndPos: Integer;
  lbl, dest, title: string;
  i: Integer;
  c: Char;
  parenDepth, k: Integer;

  { Reading the line under the cursor. This used to be ONE function,
    `LineAt(l): string`, called at 50 sites - so every character test in this
    routine allocated a heap string, copied a whole line into it, and freed it on
    the next test. A link-reference hunt over a long document spent most of its
    allocations on nothing. What the callers actually need is a length and a
    byte, and both are already in the pool, so they are read in place now.
    `o` is an OFFSET FROM curPos, not a 1-based index: CurCh(0) is the byte under
    the cursor, CurCh(1) the one after it - which is exactly the shape of the 26
    former `LineAt(curLine)[curPos]` / `[curPos + 1]` sites. }
  function LineBase(l: Integer): PChar;
  begin
    if l = 0 then Result := PChar(firstLine)
    else Result := SliceAt(FLines, firstLineIdx - 1 + l).p;
  end;

  function LineLen(l: Integer): Integer;
  begin
    if l = 0 then Result := Length(firstLine)
    else Result := SliceAt(FLines, firstLineIdx - 1 + l).len;
  end;

  { Callers only index with curPos <= CurLen, or with the explicit
    `curPos + 1 <= CurLen` guard, which is precisely the condition the old
    `LineAt(curLine)[curPos]` form required - so the byte is always inside the
    line. An EMPTY line has a Nil base and is never indexed: every loop
    condition tests CurLen first and fails at 0. }
  function CurLen: Integer;
  begin
    Result := LineLen(curLine);
  end;

  { Bounds-checked on purpose. Every call site is already guarded, and the
    native -Cr suite proves no site ever went out of range when the old form
    would have raised ERangeError - but the old form failed LOUDLY and this one
    would read through a Nil pool pointer straight into the interrupt vector
    table, which is this project's worst fault family (T1, and the >=2,050-line
    wedge). One compare against zero is cheap insurance against that, so it
    stays even though it is provably never taken. }
  function CurCh(o: Integer): Char;
  var
    b: PChar;
    p: Integer;
  begin
    b := LineBase(curLine);
    p := curPos + o;
    if (b = Nil) or (p < 1) or (p > LineLen(curLine)) then Exit(#0);
    Result := b[p - 1];
  end;

  { Only the two blank-line tests still want a whole string; they run once per
    title continuation, not once per character, so the allocation is rare. }
  function LineAt(l: Integer): string;
  begin
    if l = 0 then Result := firstLine
    else Result := SliceToStr(SliceAt(FLines, firstLineIdx - 1 + l));
  end;

  procedure SkipST;
  begin
    while (curPos <= CurLen) and IsBlankChar(CurCh(0)) do Inc(curPos);
  end;

  function ParseDest: Boolean;
  begin
    Result := False;
    dest := '';
    SkipST;
    { the destination may sit on the next line (up to one line ending) }
    if (curPos > CurLen) and (curLine < maxL) then
    begin
      Inc(curLine);
      curPos := 1;
      SkipST;
    end;
    if (curPos > CurLen) then Exit(False);
    c := CurCh(0);
    if c = '<' then
    begin
      Inc(curPos);
      while (curPos <= CurLen) and (CurCh(0) <> '>') do
      begin
        if (CurCh(0) = #92) and (curPos + 1 <= CurLen) and IsPunct(CurCh(1)) then Inc(curPos);
        dest := dest + CurCh(0);
        Inc(curPos);
      end;
      if (curPos > CurLen) or (CurCh(0) <> '>') then Exit(False);
      Inc(curPos);
      Result := True;
    end
    else if not IsBlankChar(c) and (c <> ')') then
    begin
      parenDepth := 0;
      while (curPos <= CurLen) do
      begin
        c := CurCh(0);
        if IsBlankChar(c) then Break;
        if c = #92 then
        begin
          if (curPos + 1 <= CurLen) and IsPunct(CurCh(1)) then
          begin
            Inc(curPos);
            c := CurCh(0);
          end;
          dest := dest + c;
          Inc(curPos);
          Continue;
        end;
        if c = '(' then Inc(parenDepth)
        else if c = ')' then
        begin
          if parenDepth = 0 then Break;
          Dec(parenDepth);
        end;
        dest := dest + c;
        Inc(curPos);
      end;
      Result := Length(dest) > 0;
    end;
  end;

  { Move the cursor to where a title would begin (after the destination):
    skip spaces/tabs and, if the line is exhausted, up to one line ending.
    Returns True only if whitespace was consumed AND a title delimiter is
    present there (cmark: a title requires whitespace after the dest). } 
  function AtTitle: Boolean;
  var
    beforePos, beforeLine: Integer;
  begin
    Result := False;
    beforePos := curPos;
    beforeLine := curLine;
    SkipST;
    if (curPos > CurLen) and (curLine < maxL) then
    begin
      Inc(curLine);
      curPos := 1;
      SkipST;
    end;
    if (curLine = beforeLine) and (curPos = beforePos) then Exit(False);
    if (curPos <= CurLen) then
    begin
      c := CurCh(0);
      Result := (c = '"') or (c = '''') or (c = '(');
    end;
  end;

  function ParseTitle: Boolean;
  begin
    Result := False;
    title := '';
    c := CurCh(0);
    if (c = '"') or (c = '''') then
    begin
      k := Ord(c);
      Inc(curPos);
      while True do
      begin
        while (curPos <= CurLen) and (Ord(CurCh(0)) <> k) do
        begin
          if (CurCh(0) = #92) and (curPos + 1 <= CurLen) and IsPunct(CurCh(1)) then Inc(curPos);
          title := title + CurCh(0);
          Inc(curPos);
        end;
        if (curPos <= CurLen) and (Ord(CurCh(0)) = k) then
        begin
          Inc(curPos);
          Break;
        end;
        { unterminated on this line: title continues on the next (non-blank) line }
        if curLine >= maxL then Exit(False);
        Inc(curLine);
        curPos := 1;
        if IsBlankLine(LineAt(curLine)) then Exit(False);
        title := title + #10;
      end;
    end
    else if c = '(' then
    begin
      Inc(curPos);
      while True do
      begin
        while (curPos <= CurLen) and (CurCh(0) <> ')') do
        begin
          if (CurCh(0) = #92) and (curPos + 1 <= CurLen) and IsPunct(CurCh(1)) then Inc(curPos);
          title := title + CurCh(0);
          Inc(curPos);
        end;
        if (curPos <= CurLen) and (CurCh(0) = ')') then
        begin
          Inc(curPos);
          Break;
        end;
        if curLine >= maxL then Exit(False);
        Inc(curLine);
        curPos := 1;
        if IsBlankLine(LineAt(curLine)) then Exit(False);
        title := title + #10;
      end;
    end;
    Result := True;
  end;

begin
  Result := 0;
  { a label may begin with a bare '[' at end of line and continue on the
    next line, so only require the first character to be '[' } 
  if (Length(firstLine) < 1) or (firstLine[1] <> '[') then Exit(0);
  { singleLine callers hold a fragment, so continuation lines are off limits.
    Every line-crossing guard below tests `curLine < maxL`, so 0 pins the
    parser to firstLine and LineAt is never called with curLine > 0. }
  if singleLine then maxL := 0 else maxL := FLineCount - firstLineIdx;
  curLine := 0;
  curPos := 2; { just after '[' }
  { scan the raw label across lines: until ']' (a '[' also ends it), max 1000.
    A backslash escapes a following punct (so '\]' is not a terminator). } 
  lbl := '';
  while True do
  begin
    if curPos > CurLen then
    begin
      if curLine >= maxL then Exit(0);
      Inc(curLine);
      curPos := 1;
      lbl := lbl + #10;
      if Length(lbl) > 1000 then Exit(0);
      Continue;
    end;
    c := CurCh(0);
    if (c = ']') or (c = '[') then
    begin
      if c = '[' then Exit(0);
      Break; { c = ']' }
    end;
    if c = #92 then
    begin
      lbl := lbl + c;
      Inc(curPos);
      if (curPos <= CurLen) and IsPunct(CurCh(0)) then
      begin
        lbl := lbl + CurCh(0);
        Inc(curPos);
      end;
    end
    else
    begin
      lbl := lbl + c;
      Inc(curPos);
    end;
    if Length(lbl) > 1000 then Exit(0);
  end;
  { curPos is at ']' }
  Inc(curPos); { past ']' }
  { ':' must be immediately after ']' on the same line }
  if (curPos > CurLen) then Exit(0);
  if CurCh(0) <> ':' then Exit(0);
  Inc(curPos); { past ':' }
  if NormalizeLabel(lbl) = '' then Exit(0);
  if not ParseDest then Exit(0);
  destEndLine := curLine;
  destEndPos := curPos;
  if AtTitle then
  begin
    if not ParseTitle then Exit(0);
    SkipST;
    if curPos <= CurLen then Exit(0);
    Result := curLine + 1;
  end
  else
  begin
    curLine := destEndLine;
    curPos := destEndPos;
    SkipST;
    if curPos <= CurLen then Exit(0);
    Result := destEndLine + 1;
  end;
  AddRef(lbl, CleanUrl(dest), CleanTitle(title));
end;

{ cmark_reference_lookup: the raw label must be 1..1000 chars; the stored
  labels are already normalized, so normalize the query and compare. The
  earliest (first-stored) reference wins, matching cmark's age ordering. } 
function TParser.FindRef(const ALabel: string): Integer;
var
  i: Integer;
  norm: string;
begin
  Result := -1;
  if (Length(ALabel) < 1) or (Length(ALabel) > 1000) then Exit(-1);
  norm := NormalizeLabel(ALabel);
  if norm = '' then Exit(-1);
  for i := 0 to FRefCount - 1 do
    if SliceEqStr(FRefLabels[i], norm) then
    begin
      Result := i;
      Exit;
    end;
end;

{ cmark_reference_create: normalize the label; skip empty/whitespace-only. } 
procedure TParser.AddRef(const ALabel, AUrl, ATitle: string);
var
  norm: string;
begin
  norm := NormalizeLabel(ALabel);
  if norm = '' then Exit;
  RefArrAppend(FRefs, FRefLabels, FRefCount, FRefCap,
    PoolAddStr(norm), PoolAddStr(AUrl), PoolAddStr(ATitle));
end;

{ ===================== container matching ===================== }

function TParser.IsContainer(B: PBlock): Boolean;
begin
  Result := (B^.bt = btBlockQuote) or (B^.bt = btList) or (B^.bt = btListItem);
end;

function TParser.MatchesBlockQuote(const S: string): Boolean;
var
  i, col: Integer;
begin
  i := 1; col := 0;
  while (i <= Length(S)) and (S[i] = ' ') and (col < 3) do begin Inc(i); Inc(col); end;
  Result := (i <= Length(S)) and (S[i] = '>');
end;

{ Strips a blockquote marker from S (S starts at absolute column SC) and
  returns the new start column of the remainder. The '>' plus one space
  (if present) are the delimiter; a tab after '>' is NOT consumed, so the
  remainder's first column is always SC + spaces + 2. } 
function TParser.StripBlockQuote(const S: string; SC: Integer; out NewCol: Integer): string;
var
  i, col: Integer;
begin
  i := 1; col := 0;
  while (i <= Length(S)) and (S[i] = ' ') and (col < 3) do begin Inc(i); Inc(col); end;
  if (i <= Length(S)) and (S[i] = '>') then
  begin
    Inc(i);
    if (i <= Length(S)) and (S[i] = ' ') then Inc(i);
    NewCol := SC + col + 2;
    Result := Copy(S, i, Length(S) - i + 1);
  end
  else
  begin
    NewCol := SC;
    Result := S;
  end;
end;

function TParser.MatchesItem(B: PBlock; const S: string; SC: Integer): Boolean;
begin
  if IsBlankLine(S) then Exit(True);
  Result := IndentFrom(S, SC) >= B^.padding;
end;

function TParser.StripIndentTo(const S: string; Col: Integer): string;
var
  i, cur: Integer;
begin
  i := 1; cur := 0;
  while (i <= Length(S)) and (cur < Col) do
  begin
    if S[i] = ' ' then Inc(cur)
    else if S[i] = #9 then cur := (cur div 4 + 1) * 4
    else Break;
    Inc(i);
  end;
  Result := Copy(S, i, Length(S) - i + 1);
end;

{ True if S starts a block that may INTERRUPT an open paragraph. Per
  CommonMark: ATX headings, thematic breaks, fenced code, block quotes,
  lists, and HTML blocks of types 1-6. Indented code and HTML block type 7
  may NOT interrupt a paragraph (the line lazy-continues it instead). }
function TParser.InterruptsParagraph(const S: string; listInterrupts: Boolean): Boolean;
var
  lvl, cs: Integer;
  fc: Char; fl: Integer; info: string; fnd: Integer;
  isOrd: Boolean; dl: Byte; st: LongInt; mw, ccol: Integer;
  mchar: Char;
  ht: Byte;
begin
  Result := False;
  if AtxHeading(S, lvl, cs) > 0 then Exit(True);
  if IsThematicBreak(S) then Exit(True);
  if FencedOpen(S, fc, fl, info, fnd) then Exit(True);
  if MatchesBlockQuote(S) then Exit(True);
  if ParseListMarker(S, isOrd, dl, st, mw, cs, ccol, mchar, listInterrupts) then Exit(True);
  ht := HtmlBlockType(S);
  if (ht > 0) and (ht <> 7) then Exit(True);
  Result := False;
end;

{ ===================== list marker ===================== }

{ Parses a list marker at the start of ALine (after up to 3 spaces).
  ContentStart = 1-based position of the first non-blank char after the
  marker (0 if the marker is at end of line).
  ContentCol = number of columns to strip to reach item CONTENT on
  continuation lines (marker_offset + marker width + gap, per cmark's
  parse_list_marker padding rule: gap is the column-width of the spaces after
  the marker, but only 1 column if the gap is >=5 or the marker is at EOL).
  MarkerChar = the bullet character for bullet lists (unused for ordered). } 
function ParseListMarker(const ALine: string; out IsOrdered: Boolean;
  out Delim: Byte; out Start: LongInt; out MarkerWidth: Integer;
  out ContentStart: Integer; out ContentCol: Integer;
  out MarkerChar: Char; interruptsParagraph: Boolean): Boolean;
var
  i, n, digits, mpos: Integer;
  cc, gap: Integer;
  c: Char;
  { column-width of the run of spaces/tabs starting at position pos (which is
    at 1-based column startCol); returns the gap in columns. } 
  function GapCols(pos, startCol: Integer): Integer;
  var
    p, col: Integer;
  begin
    p := pos; col := startCol;
    while (p <= Length(ALine)) and (ALine[p] in [' ', #9]) do
    begin
      if ALine[p] = ' ' then Inc(col)
      else col := (col div 4 + 1) * 4;
      Inc(p);
    end;
    Result := col - startCol;
  end;
begin
  Result := False;
  IsOrdered := False; Delim := 0; Start := 1;
  MarkerWidth := 0; ContentStart := 0; ContentCol := 0;
  MarkerChar := '-';
  i := 1;
  while (i <= Length(ALine)) and (ALine[i] = ' ') and (i <= 3) do Inc(i);
  if i > Length(ALine) then Exit(False);
  c := ALine[i];
  if (c = '-') or (c = '+') or (c = '*') then
  begin
    IsOrdered := False; Delim := 0; Start := 1;
    MarkerWidth := 1;
    MarkerChar := c;
    mpos := i;
    i := i + 1;
    n := 0;
    while (i <= Length(ALine)) and (ALine[i] in [' ', #9]) do begin Inc(n); Inc(i); end;
    { a list marker must be followed by a space/tab or end of line } 
    if (n = 0) and (i <= Length(ALine)) then Exit(False);
    if interruptsParagraph and (i > Length(ALine)) then Exit(False);
    gap := GapCols(mpos + 1, mpos + 1);
    if (gap >= 5) or (i > Length(ALine)) then
      ContentCol := (mpos - 1) + MarkerWidth + 1
    else
      ContentCol := (mpos - 1) + MarkerWidth + gap;
    if i > Length(ALine) then
      ContentStart := 0
    else
      ContentStart := i;
    Result := True;
    Exit;
  end;
  if IsDigit(c) then
  begin
    digits := 0;
    mpos := i;
    while (i <= Length(ALine)) and IsDigit(ALine[i]) do begin Inc(digits); Inc(i); end;
    if digits > 9 then Exit(False);
    if i > Length(ALine) then Exit(False);
    if (ALine[i] = '.') or (ALine[i] = ')') then
    begin
      if ALine[i] = '.' then Delim := 1 else Delim := 2;
      Inc(i);
      n := 0;
      while (i <= Length(ALine)) and (ALine[i] in [' ', #9]) do begin Inc(n); Inc(i); end;
      if (n = 0) and (i <= Length(ALine)) then Exit(False);
      Start := 0;
      for n := 1 to digits do
        Start := Start * 10 + (Ord(ALine[mpos + n - 1]) - Ord('0'));
      if interruptsParagraph and (Start <> 1) then Exit(False);
      if interruptsParagraph and (i > Length(ALine)) then Exit(False);
      MarkerWidth := digits + 1;
      gap := GapCols(mpos + MarkerWidth, mpos + MarkerWidth);
      if (gap >= 5) or (i > Length(ALine)) then
        ContentCol := (mpos - 1) + MarkerWidth + 1
      else
        ContentCol := (mpos - 1) + MarkerWidth + gap;
      if i > Length(ALine) then
        ContentStart := 0
      else
        ContentStart := i;
      IsOrdered := True;
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

{ ===================== the parser ===================== }

constructor TParser.Create;
begin
  FCurrent := Nil;
  FRefs := Nil;
  FRefLabels := Nil;
  FRefCount := 0;
  FRefCap := 0;
  FLines := Nil;
  FLineCount := 0;
  FLineCap := 0;
  FPath := Nil;
  FPathCap := 0;
end;

destructor TParser.Destroy;
begin
  FreeTree;
end;

procedure TParser.FreeTree;
var
  i: LongInt;
  c: PBlock;
begin
  if Root <> Nil then
  begin
    c := Root;
    FreeBlock(c);
    Root := Nil;
  end;
  FCurrent := Nil;
  { the tree is gone, so every slice in it is dead: hand the pooled text back.
    Parse() calls this first, so a re-parse starts from an empty pool. The
    reference labels/urls/titles live in that pool too, so the table goes with
    them. } 
  PoolReset;
  RefArrFree(FRefs, FRefLabels, FRefCount, FRefCap);
  { the line array and the scratch path array are raw: release them by hand.
    Both are re-grown by the next Parse. }
  if FLines <> Nil then FreeMem(FLines);
  FLines := Nil;
  FLineCount := 0;
  FLineCap := 0;
  if FPath <> Nil then FreeMem(FPath);
  FPath := Nil;
  FPathCap := 0;
end;

procedure TParser.DoSplit(const AText: string);
var
  i, start, n: Integer;
  c: Char;
begin
  { TWO passes, and the first one is the cheap one: count the line breaks, then
    allocate the line array EXACTLY ONCE.
    Growing it geometrically instead asked the allocator for 4, 8, ... 2,048 and
    finally 4,096 six-byte records - one contiguous 24,576-byte request, issued on
    a heap that a 2,050-line document has already ground down to a few kilobytes.
    That single request is the allocation whose failure used to wedge the machine
    (BUG T28), and the doubling also copied the whole array at every step. A count
    pass costs one scan of text that is already in memory; it buys both of those
    away and makes the line array O(n) instead of O(n squared). }

  { pass 1 - count. Deliberately the SAME scan as pass 2 below (same start/end
    bookkeeping, same CRLF rule) so the two cannot disagree about the line count. }
  n := 0;
  start := 1;
  i := 1;
  while i <= Length(AText) do
  begin
    c := AText[i];
    if (c = #10) or (c = #13) then
    begin
      Inc(n);
      if (c = #13) and (i + 1 <= Length(AText)) and (AText[i+1] = #10) then
        Inc(i);
      start := i + 1;
    end;
    Inc(i);
  end;
  if start <= Length(AText) then Inc(n);

  if n <= 0 then
  begin
    FLineCount := 0;
    Exit;                      { empty document: no array, no pool request }
  end;

  { pass 1b - one allocation, exactly the size needed. FreeTree cleared the old
    array before we were called, so this is normally a fresh GetMem; the test
    keeps a direct re-split honest. }
  if FLineCap < n then
  begin
    if FLines <> Nil then FreeMem(FLines);
    FLines := Nil;
    FLineCap := 0;
    GetMem(FLines, LongInt(n) * SizeOf(TSlice));
    if FLines = Nil then
    begin
      CmarkOOM := True;
      FLineCount := 0;
      Exit;                    { no array at all: Parse bails on the flag }
    end;
    FLineCap := n;
  end;

  { pass 2 - fill. Written straight into the array: there is no append to do any
    more, because the capacity is already exact. }
  FLineCount := 0;
  start := 1;
  i := 1;
  while i <= Length(AText) do
  begin
    c := AText[i];
    if (c = #10) or (c = #13) then
    begin
      SlicePut(FLines, FLineCount,
        PoolAddSubstr(AText, start, i - start));
      Inc(FLineCount);
      if (c = #13) and (i + 1 <= Length(AText)) and (AText[i+1] = #10) then
        Inc(i);
      start := i + 1;
    end;
    Inc(i);
  end;
  if start <= Length(AText) then
  begin
    SlicePut(FLines, FLineCount,
      PoolAddSubstr(AText, start, Length(AText) - start + 1));
    Inc(FLineCount);
  end;
end;

{ Open the appropriate block(s) as children of parent, given content S
  (with parent's container markers already stripped; S starts at absolute
  column SC). Returns the leaf block that received the content. }
function TParser.OpenNewBlocks(parent: PBlock; const S: string; SC, lineNo: Integer): PBlock;
var
  lvl, cs: Integer;
  fc: Char; fl: Integer; info: string; fnd: Integer;
  isOrd: Boolean; dl: Byte; st: LongInt; mw, ccol: Integer;
  mchar: Char;
  ht: Byte;
  b: PBlock;
  s2: string;
  headingText: string;
  i, nc, k: Integer;
begin
  { nothing left after container stripping (e.g. a bare ">" line): open
    no block } 
  if IsBlankLine(S) then
  begin
    FCurrent := parent;
    Result := parent;
    Exit;
  end;

  { 1. ATX heading }
  if AtxHeading(S, lvl, cs) > 0 then
  begin
    b := NewBlock(btHeading, lineNo);
    b^.level := lvl;
    AppendChild(parent, b);
    { extract heading text: from cs to end, strip trailing #s + spaces }
    headingText := Copy(S, cs, Length(S) - cs + 1);
    { strip trailing closing sequence: a run of # at the end, only valid if
      preceded by a space/tab or if it is the entire content. Only truncate
      when the sequence is valid (else keep the raw text, e.g. 'foo#'). } 
    i := Length(headingText);
    while (i > 0) and (headingText[i] = ' ') do Dec(i);
    if (i > 0) and (headingText[i] = '#') then
    begin
      k := i;
      while (k > 0) and (headingText[k] = '#') do Dec(k);
      if (k = 0) or (headingText[k] = ' ') or (headingText[k] = #9) then
      begin
        i := k;
        while (i > 0) and (headingText[i] = ' ') do Dec(i);
      end;
    end;
    headingText := Copy(headingText, 1, i);
    AddLine(b, TrimStr(headingText));
    FCurrent := b;
    Result := b;
    Exit;
  end;

  { 2. Thematic break }
  if IsThematicBreak(S) then
  begin
    b := NewBlock(btThematicBreak, lineNo);
    AppendChild(parent, b);
    FCurrent := b;
    Result := b;
    Exit;
  end;

  { 3. Fenced code }
  if FencedOpen(S, fc, fl, info, fnd) then
  begin
    b := NewBlock(btCodeBlock, lineNo);
    b^.isFenced := True;
    b^.fenceChar := fc;
    b^.fenceLen := fl;
    b^.fenceIndent := fnd;
    b^.info := PoolAddStr(info);
    AppendChild(parent, b);
    FCurrent := b;
    Result := b;
    Exit;
  end;

  { 4. Block quote }
  if MatchesBlockQuote(S) then
  begin
    b := NewBlock(btBlockQuote, lineNo);
    AppendChild(parent, b);
    s2 := StripBlockQuote(S, SC, nc);
    FCurrent := b;
    Result := OpenNewBlocks(b, s2, nc, lineNo);
    Exit;
  end;

  { 5. List }
  if ParseListMarker(S, isOrd, dl, st, mw, cs, ccol, mchar, False) then
  begin
    b := NewBlock(btList, lineNo);
    b^.listType := Ord(isOrd);
    b^.listDelim := dl;
    b^.bulletChar := mchar;
    b^.listStart := st;
    b^.listTight := True;
    b^.markerWidth := mw;
    AppendChild(parent, b);
    { create the item; ccol = columns to strip (leading spaces + marker + 1) }
    b^.firstChild := NewBlock(btListItem, lineNo);
    b^.lastChild := b^.firstChild;
    b^.firstChild^.parent := b;
    b^.firstChild^.markerWidth := mw;
    b^.firstChild^.padding := ccol;
    FCurrent := b^.firstChild;
    if cs = 0 then
    begin
      Result := b^.firstChild;
      Exit;
    end;
    { first line content: strip marker + 1 column (a tab straddling the
      boundary becomes spaces); extra spaces stay (may form a code block) }
    s2 := StripCols(S, SC, ccol);
    Result := OpenNewBlocks(b^.firstChild, s2, SC + ccol, lineNo);
    Exit;
  end;

  { 6. HTML block }
  ht := HtmlBlockType(S);
  if ht > 0 then
  begin
    b := NewBlock(btHtmlBlock, lineNo);
    b^.htmlType := ht;
    AppendChild(parent, b);
    AddLine(b, S);
    { if the opening line already meets the end condition (types 1-5), the
      block is complete; close it so the next line starts a fresh block } 
    if (ht <= 5) and HtmlBlockEnds(ht, S) then
      FCurrent := parent
    else
      FCurrent := b;
    Result := b;
    Exit;
  end;

  { 7. Indented code (OpenNewBlocks is only called with container parents,
     so a paragraph is never being interrupted here) }
  if IndentFrom(S, SC) >= 4 then
  begin
    b := NewBlock(btCodeBlock, lineNo);
    b^.isFenced := False;
    AppendChild(parent, b);
    AddLine(b, StripCols(S, SC, 4));
    FCurrent := b;
    Result := b;
    Exit;
  end;

  { 8. Link reference definition (at a container's top level) }
  if (IsContainer(parent) or (parent^.bt = btDocument)) and
     (TryRefDefAt(TrimLeft(S), 1, True) > 0) then
  begin
    FCurrent := parent;
    Result := parent;
    Exit;
  end;

  { 9. Paragraph (leading whitespace of the first line is not content) }
  b := NewBlock(btParagraph, lineNo);
  AppendChild(parent, b);
  AddLine(b, TrimLeft(S));
  FCurrent := b;
  Result := b;
end;

{ True if S starts a list marker of the same type as list L: same bullet
  character, or (for ordered lists) the same delimiter. Used for the
  sibling-item rule. } 
function TParser.StartsCompatibleMarker(L: PBlock; const S: string): Boolean;
var
  isOrd: Boolean; dl: Byte; st: LongInt; mw: Integer; cs, ccol: Integer;
  mchar: Char;
begin
  Result := False;
  if not ParseListMarker(S, isOrd, dl, st, mw, cs, ccol, mchar, False) then Exit(False);
  if Ord(isOrd) <> L^.listType then Exit(False);
  if L^.listType = 1 then
  begin
    if dl <> L^.listDelim then Exit(False);
  end
  else
  begin
    if mchar <> L^.bulletChar then Exit(False);
  end;
  Result := True;
end;

{ Close the current item and open a new item in list L from line S. }
procedure TParser.OpenNewItemInList(L: PBlock; const S: string; SC, lineNo: Integer);
var
  isOrd: Boolean; dl: Byte; st: LongInt; mw: Integer; cs, ccol: Integer;
  mchar: Char;
  b: PBlock;
  s2: string;
begin
  ParseListMarker(S, isOrd, dl, st, mw, cs, ccol, mchar, False);
  b := NewBlock(btListItem, lineNo);
  b^.markerWidth := mw;
  b^.padding := ccol;
  AppendChild(L, b);
  FCurrent := b;
  if cs = 0 then Exit;
  s2 := StripCols(S, SC, ccol);
  OpenNewBlocks(b, s2, SC + ccol, lineNo);
end;

function TParser.Parse(const AText: string): PBlock;
var
  i: LongInt;
  line: string;
  doc: PBlock;
  s: string;
  k, last, pn, pi, sc, nc: Integer;
  b, p: PBlock;
  setextLevel: Integer;
  cur: PBlock;
  refdefSkip: Integer;
  stripped: Boolean;
begin
  { FreeTree resets the pool AND the reference table } 
  FreeTree;
  CmarkOOM := False;      { the flag always describes THIS parse }
  DoSplit(AText);
  { the scratch path array is grown on demand from here on; start it off big
    enough for the common shallow document so the per-line call is a compare. }
  PtrArrGrow(FPath, FPathCap, 16);

  doc := NewBlock(btDocument, 1);
  Root := doc;
  FCurrent := doc;
  refdefSkip := 0;

  { An allocation already failed, before the document could even be split or the
    scratch path be made. Return the empty document: consistent, freeable, and
    the caller checks the flag instead of rendering it. }
  if CmarkOOM then
  begin
    Result := doc;
    Exit;
  end;

  for i := 1 to FLineCount do
  begin
    line := SliceToStr(SliceAt(FLines, i - 1));
    { skip continuation lines of a multi-line link reference definition }
    if refdefSkip > 0 then
    begin
      Dec(refdefSkip);
      Continue;
    end;

    { ---- container matching (top-down): strip markers, track column ---- }
    pn := 0;
    p := FCurrent;
    while p <> Nil do begin Inc(pn); p := p^.parent; end;
    PtrArrGrow(FPath, FPathCap, pn);
    if CmarkOOM then Break;   { no path array, so no line can be placed }
    pn := 0;
    p := FCurrent;
    while p <> Nil do begin PtrArrPut(FPath, pn, p); Inc(pn); p := p^.parent; end;
    { path[0] = FCurrent, path[last] = doc }
    last := pn - 1;
    s := line;
    { Does the text still sit exactly where DoSplit put it in the pool? Set to
      True the moment any container strip rewrites s; see AddLineSlice. }
    stripped := False;
    sc := 1; { absolute (1-based) column where s starts }
    k := last; { index of first non-matching container (default: all match) }
    { path[0] = FCurrent may itself be a container (e.g. a list item left
      open after a blank line closed the paragraph inside it); include it. }
    for pi := last - 1 downto 0 do
    begin
      b := PtrArrAt(FPath, pi);
      if b^.bt = btBlockQuote then
      begin
        if MatchesBlockQuote(s) then
        begin
          s := StripBlockQuote(s, sc, nc);
          stripped := True;
        end
        else
        begin
          k := pi;
          Break;
        end;
      end
      else if b^.bt = btListItem then
      begin
        if MatchesItem(b, s, sc) then
        begin
          s := StripCols(s, sc, b^.padding);
          sc := sc + b^.padding;
          stripped := True;
        end
        else
        begin
          k := pi;
          Break;
        end;
      end;
    end;

    { ---- blank line (a blank line has no container markers; the open
      containers simply stay open) ---- }
    if IsBlankLine(s) then
    begin
      { code blocks keep blank lines as content (and stay open) — but only
        when every containing container matched; a blank line that ends a
        container (e.g. a truly blank line ending a blockquote) ends the
        code block too and is not content } 
      if (k = last) and (FCurrent <> Nil) and (FCurrent^.bt = btCodeBlock) then
      begin
        if FCurrent^.isFenced then
          AddLine(FCurrent, StripSpacesUpTo(s, FCurrent^.fenceIndent))
        else
        begin
          { an indented code block keeps an indented whitespace-only line as
            content (the 4-space indent is removed); a non-indented blank line
            ends the block } 
          if IndentFrom(s, sc) >= 4 then
            AddLine(FCurrent, StripCols(s, sc, 4))
          else
            AddLine(FCurrent, '');
        end;
        Continue;
      end;
      { HTML blocks of types 1-5 span blank lines (the blank line is content) }
      if (FCurrent <> Nil) and (FCurrent^.bt = btHtmlBlock) and (FCurrent^.htmlType <= 5) then
      begin
        AddLine(FCurrent, s);
        Continue;
      end;
      if IsBlankLine(line) then
      begin
        { a truly blank line cannot carry a > marker, so it ends any open
          block quote (and everything inside it) } 
        cur := FCurrent;
        while (cur <> Nil) and (cur <> doc) do
        begin
          if cur^.bt = btBlockQuote then
          begin
            cur := cur^.parent;
            Break;
          end;
          if IsContainer(cur) then Break;
          cur := cur^.parent;
        end;
      end
      else
      begin
        { the line held only container markers (e.g. a bare ">"): the
          matched containers simply stay open } 
        cur := FCurrent;
        while (cur <> Nil) and (cur <> doc) and not IsContainer(cur) do
        begin
          cur := cur^.parent;
        end;
      end;
      { an empty list item (marker only, no content) ends at a blank line;
        the list itself stays open for a possible following item } 
      if (cur <> Nil) and (cur^.bt = btListItem) and (cur^.firstChild = Nil) and
         (cur^.startLine <> i) then
        cur := cur^.parent;
      { set lastLineBlank for tightness (cmark add_text_to_container): the
        container and its last child are marked; all ancestors are cleared } 
      if (cur <> Nil) then
      begin
        if cur^.lastChild <> Nil then
          cur^.lastChild^.lastLineBlank := True;
        if (cur^.bt = btListItem) and (cur^.firstChild = Nil) and
           (cur^.startLine = i) then
          cur^.lastLineBlank := False
        else if cur^.bt <> btBlockQuote then
          cur^.lastLineBlank := True;
        ClearAncestorFlags(cur);
      end;
      FCurrent := cur;
      Continue;
    end;

    { ---- link reference definition? (only at a container's top level;
      it cannot interrupt an open paragraph). May span multiple lines. ---- }
    { a link reference definition may be indented up to 3 spaces; 4+ spaces
      makes it an indented code block, so guard on the indentation } 
    if (k = last) and (IsContainer(FCurrent) or (FCurrent = doc)) and
       (IndentFrom(s, sc) < 4) then
    begin
      nc := TryRefDefAt(TrimLeft(s), i, False);
      if nc > 0 then
      begin
        refdefSkip := nc - 1;
        Continue;
      end;
    end;

    { ---- setext heading (the underline must be inside the same containers
      as the paragraph, so all containers must have matched) ---- }
    if (k = last) and (FCurrent <> Nil) and (FCurrent^.bt = btParagraph) and
       (FCurrent^.contentCount > 0) then
    begin
      setextLevel := SetextUnderline(s);
      if setextLevel > 0 then
      begin
        FCurrent^.bt := btHeading;
        FCurrent^.level := setextLevel;
        FCurrent^.setext := True;
        Continue;
      end;
    end;

    { ---- fenced code content / close (only when all containers matched;
      a container mismatch ends the block — code cannot lazy-continue) ---- }
    if (k = last) and (FCurrent <> Nil) and (FCurrent^.bt = btCodeBlock) and FCurrent^.isFenced then
    begin
      if FencedClose(FCurrent, s) then
      begin
        FCurrent := FCurrent^.parent;
        Continue; { the closing fence line is consumed }
      end
      else
      begin
        { up to fenceIndent spaces are stripped from each content line }
        AddLine(FCurrent, StripSpacesUpTo(s, FCurrent^.fenceIndent));
        Continue;
      end;
    end;

    { ---- indented (non-fenced) code block continuation (all containers
      must have matched) ---- }
    if (k = last) and (FCurrent <> Nil) and (FCurrent^.bt = btCodeBlock) and not FCurrent^.isFenced then
    begin
      if IndentFrom(s, sc) >= 4 then
      begin
        AddLine(FCurrent, StripCols(s, sc, 4));
        Continue;
      end
      else
        FCurrent := FCurrent^.parent; { code block ends; fall through }
    end;

    { ---- html block content / close (all containers must have matched) ---- }
    if (k = last) and (FCurrent <> Nil) and (FCurrent^.bt = btHtmlBlock) then
    begin
      if HtmlBlockEnds(FCurrent^.htmlType, s) then
      begin
        if FCurrent^.htmlType <= 5 then
        begin
          { types 1-5: the end-condition line is part of the block }
          AddLine(FCurrent, s);
          FCurrent := FCurrent^.parent;
          Continue;
        end
        else
        begin
          { types 6-7: close; fall through to process line as new content }
          FCurrent := FCurrent^.parent;
        end;
      end
      else
      begin
        AddLine(FCurrent, s);
        Continue;
      end;
    end;

    { ---- new block or paragraph continuation ---- }
    if k = last then
    begin
      { all containers matched }
      if FCurrent^.bt = btParagraph then
      begin
        { a paragraph is interrupted only by specific block types; anything
          else (incl. indented code and HTML type 7) lazy-continues it, with
          all leading whitespace stripped }
        if InterruptsParagraph(s, True) then
          OpenNewBlocks(FCurrent^.parent, s, sc, i)
        else if (not stripped) and (not StartsBlank(s)) then
          { untouched line: borrow the DoSplit pool slice instead of copying it }
          AddLineSlice(FCurrent, SliceAt(FLines, i - 1))
        else
          AddLine(FCurrent, TrimLeft(s));
      end
      else if FCurrent = doc then
      begin
        OpenNewBlocks(doc, s, sc, i);
      end
      else
      begin
        { FCurrent is a container (blockquote/list/item): open a new block
          inside it. A leaf FCurrent (thematic break, heading) cannot take
          children: the new block opens as its sibling. A list can only hold
          items: a compatible marker opens a new item, anything else closes
          the list and opens the block in the list's parent. }
        if IsContainer(FCurrent) then
        begin
          if FCurrent^.bt = btList then
          begin
            if not IsThematicBreak(s) and StartsCompatibleMarker(FCurrent, s) then
              OpenNewItemInList(FCurrent, s, sc, i)
            else
              OpenNewBlocks(FCurrent^.parent, s, sc, i);
          end
          else
            OpenNewBlocks(FCurrent, s, sc, i);
        end
        else
          OpenNewBlocks(FCurrent^.parent, s, sc, i);
      end;
    end
    else
    begin
      { a container at path[k] did not match }
      if (FCurrent^.bt = btParagraph) and not InterruptsParagraph(s, False) then
      begin
        { lazy continuation: the paragraph continues }
        AddLine(FCurrent, s);
      end
      else if (PtrArrAt(FPath, k)^.bt = btListItem) and (PtrArrAt(FPath, k + 1)^.bt = btList) and
              not IsThematicBreak(s) and
              StartsCompatibleMarker(PtrArrAt(FPath, k + 1), s) then
      begin
        { sibling item: close the current item, open a new one in the same list }
        OpenNewItemInList(PtrArrAt(FPath, k + 1), s, sc, i);
      end
      else
      begin
        { close path[k] and everything below it; the new block opens in
          path[k]'s parent. A non-matching ITEM also closes its list (a list
          can only contain items), so pop to the list's parent. }
        b := PtrArrAt(FPath, k);
        if b^.bt = btListItem then
          FCurrent := PtrArrAt(FPath, k + 2)
        else
          FCurrent := PtrArrAt(FPath, k + 1);
        OpenNewBlocks(FCurrent, s, sc, i);
      end;
    end;
  end;

  if CmarkOOM then
  begin
    { Stop here after a failed allocation: the tree is incomplete, and
      finalising it or parsing inlines into it would only spend time on a
      result the caller is about to throw away. }
    Result := doc;
    Exit;
  end;

  { compute list tightness and parse inlines }
  FinalizeLists(doc);
  ParseInlinesInTree(doc);

  Result := doc;
end;

{ Clear lastLineBlank on every ancestor of B (cmark walks up after adding a
  line, resetting each parent's flag). }
procedure ClearAncestorFlags(B: PBlock);
var
  t: PBlock;
begin
  t := B^.parent;
  while t <> Nil do
  begin
    t^.lastLineBlank := False;
    t := t^.parent;
  end;
end;

{ cmark S_ends_with_blank_line: a list/item with a last child delegates to its
  last child; otherwise the node's own lastLineBlank flag. }
function EndsWithBlankLine(B: PBlock): Boolean;
begin
  if (B^.bt = btList) or (B^.bt = btListItem)
  then
  begin
    if B^.lastChild <> Nil then
      Result := EndsWithBlankLine(B^.lastChild)
    else
      Result := B^.lastLineBlank;
  end
  else
    Result := B^.lastLineBlank;
end;

{ A list is "loose" if any non-final item ends with a blank line, or if an
  item has a child that ends with a blank line while (the item is non-final or
  the child is non-final). Mirrors cmark S_finalize for CMARK_NODE_LIST. }
procedure FinalizeLists(B: PBlock);
var
  c, item, subitem: PBlock;
begin
  c := B^.firstChild;
  while c <> Nil do
  begin
    FinalizeLists(c);
    c := c^.nextSibling;
  end;
  if B^.bt = btList then
  begin
    B^.listTight := True;
    item := B^.firstChild;
    while (item <> Nil) and B^.listTight do
    begin
      if (item^.lastLineBlank) and (item^.nextSibling <> Nil) then
        B^.listTight := False;
      if B^.listTight then
      begin
        subitem := item^.firstChild;
        while (subitem <> Nil) and B^.listTight do
        begin
          if ((item^.nextSibling <> Nil) or (subitem^.nextSibling <> Nil)) and
             EndsWithBlankLine(subitem) then
            B^.listTight := False;
          subitem := subitem^.nextSibling;
        end;
      end;
      item := item^.nextSibling;
    end;
  end;
end;

procedure TParser.ParseInlinesInTree(B: PBlock);
var
  c: PBlock;
begin
  c := B^.firstChild;
  while c <> Nil do
  begin
    ParseInlinesInTree(c);
    c := c^.nextSibling;
  end;
  case B^.bt of
    btParagraph:
      B^.inlines := ParseInlineString(
        JoinSlicesNL(B^.content, B^.contentCount), FRefs, FRefLabels, FRefCount);
    btHeading:
      B^.inlines := ParseInlineString(
        TrimRight(JoinSlicesNL(B^.content, B^.contentCount)),
        FRefs, FRefLabels, FRefCount);
  end;
end;

{ ===================== HTML5 named entity table ===================== }
{ The 2125 HTML5 named character references (ENT_DATA, see entities.inc) are
  searched IN PLACE in the packed blob: nothing is parsed into strings and
  nothing is allocated, so the table costs exactly the bytes it is stored in.
  (The previous version built 4,250 heap strings here — ~101 KB — on the first
  lookup in any document.)

  Blob layout (v3): a run of  HEADER REPLBYTES NAMESUFFIX  entries in byte-wise
  sorted name order. HEADER is ONE byte with the high bit set, packing
  0x80 + (prefix << 3) + (len - 1): prefix is how many leading bytes the name
  shares with the previous name (0..15) and len is the replacement length (1..8)
  - the two fields v2 spent a whole punctuation character each on. The high bit
  is what makes one byte enough: name bytes are [A-Za-z0-9], always < 0x80, so a
  byte >= 0x80 can only be a header. That is why the name needs no terminator and
  the replacement needs no separator, and why v3 needs no decode table at all
  (v2 shipped a 256-byte ENT_PREFIX_OF array for exactly that job).
  The replacement sits BETWEEN the header and the name, so its length is read
  from the header and it is skipped without scanning - nothing ever scans
  through a replacement, so it may contain any byte at all, and several do
  (';' in &semi;, and bytes >= 0x80). Every ENT_BLOCK_SIZE-th entry is forced to
  store its name in full and its offset is listed in ENT_BLOCK_OF; both are
  emitted by tools/gen_entities.awk, so the data and its index cannot drift
  apart. That is what makes the blob searchable with nothing built up
  front: binary search the block starts, then walk at most one block of
  delta-coded names. Worst case is ~7 block probes plus 16 entries, and a miss
  stops as soon as it passes the target in sort order. }

const
  ENT_NAME_MAX = 31;   { longest entity name; the generator asserts the same }
  ENT_HDR_BIT  = $80;  { a blob byte with this bit set is always an entry header }
  ENT_BLOCKS   = (ENT_COUNT + ENT_BLOCK_SIZE - 1) div ENT_BLOCK_SIZE;

type
  TEntName = array[0..ENT_NAME_MAX] of AnsiChar;

{ The blob is ~19 KB, so Word offsets into it are safe; the generator asserts
  the 64 KB ceiling this format depends on. }
function EntBlobLen: Word;
begin
  EntBlobLen := Length(ENT_DATA);
end;

{ Decode the entry whose HEADER byte is at APos. APre/APreLen are the previous
  entry's name and are unused when the entry stores its name in full (prefix 0).
  Returns the name length, or ENT_NAME_MAX + 1 when it does not fit the buffer.
  Sets ANext to the offset of the NEXT entry's header (past the blob after the
  last entry) - the name scan already stops exactly there, so walking forward
  costs nothing extra - and ARepl/AReplLen to this entry's replacement bytes. }
function EntDecodeEntry(APos: Word; const APre: TEntName; APreLen: Integer;
  var ANm: TEntName; var ANext: Word; var ARepl: Word; var AReplLen: Integer): Integer;
var
  n, pre, len, h: Integer;
  p: Word;
  L: Word;
begin
  L := EntBlobLen;
  { `and $FF` is NOT decoration: Ord(AnsiChar) is SIGNED on this target, so a
    header byte like $81 reads as -127 and `h shr 3` would shift a negative.
    Normalise first, then extract. } 
  h := Ord(ENT_DATA[APos]) and $FF;
  if (h and ENT_HDR_BIT) = 0 then
  begin
    { the offset we were handed is not a header - refuse rather than run off }
    ANext := APos; ARepl := APos; AReplLen := 0;
    Result := ENT_NAME_MAX + 1;
    Exit;
  end;
  pre := (h and $7F) shr 3;
  len := (h and 7) + 1;
  if pre > APreLen then pre := APreLen;     { never trust the data over the state }
  n := pre;
  if n > 0 then Move(APre[0], ANm[0], n);
  ARepl := APos + 1;                        { replacement comes first ... }
  AReplLen := len;
  p := APos + 1 + len;                      { ... so the name starts after it }
  while (p <= L) and ((Ord(ENT_DATA[p]) and ENT_HDR_BIT) = 0) do
  begin
    if n <= ENT_NAME_MAX then ANm[n] := ENT_DATA[p];
    Inc(n);
    Inc(p);
  end;
  ANext := p;                               { next header, or past the blob }
  if n > ENT_NAME_MAX then Result := ENT_NAME_MAX + 1
  else Result := n;
end;

{ Byte-wise 3-way comparison of ANm[0..ALen-1] against AName. }
function EntCmp(const ANm: TEntName; ALen: Integer; const AName: string): Integer;
var
  i, m, al: Integer;
begin
  al := Length(AName);
  m := ALen;
  if al < m then m := al;
  Result := 0;
  i := 0;
  while (i < m) and (Result = 0) do
  begin
    if ANm[i] < AName[i + 1] then Result := -1
    else if ANm[i] > AName[i + 1] then Result := 1;
    Inc(i);
  end;
  if Result = 0 then
    if ALen < al then Result := -1
    else if ALen > al then Result := 1;
end;

{ The matched entry's replacement, as raw UTF-8 bytes. The header already gave
  the offset and the length, so this is a SetLength and a Move - no scanning and
  no decoding, which is the whole point of the packed format. }
procedure EntTakeRepl(AStart: Word; ALen: Integer; out ARepl: string);
begin
  SetLength(ARepl, ALen);
  if ALen > 0 then Move(ENT_DATA[AStart], ARepl[1], ALen);
end;

{ Look up AName (an entity name, without '&' and ';'). On success sets ARepl to
  the raw UTF-8 replacement bytes and returns True. }
function EntityLookup(const AName: string; out ARepl: string): Boolean;
var
  lo, hi, mid, nlen, plen, k, cmp: Integer;
  p, nxt, rstart: Word;
  rlen: Integer;
  nm, prev: TEntName;
begin
  Result := False;
  ARepl := '';
  if (Length(AName) = 0) or (Length(AName) > ENT_NAME_MAX) then Exit;

  { 1. binary search the block starts — each one stores its name in full }
  prev[0] := #0;
  lo := 0;
  hi := ENT_BLOCKS - 1;
  while lo <= hi do
  begin
    mid := (lo + hi) shr 1;
    nlen := EntDecodeEntry(ENT_BLOCK_OF[mid], prev, 0, nm, nxt, rstart, rlen);
    cmp := EntCmp(nm, nlen, AName);
    if cmp = 0 then
    begin
      EntTakeRepl(rstart, rlen, ARepl);
      Exit(True);
    end;
    if cmp < 0 then lo := mid + 1
    else hi := mid - 1;
  end;

  { 2. the target can only live in the last block that starts at or before it }
  if hi < 0 then hi := 0;
  p := ENT_BLOCK_OF[hi];
  plen := 0;                                { block start: absolute name }
  k := 0;
  while k < ENT_BLOCK_SIZE do
  begin
    nlen := EntDecodeEntry(p, prev, plen, nm, nxt, rstart, rlen);
    if nlen > ENT_NAME_MAX then Exit(False);  { longer than anything we can match }
    cmp := EntCmp(nm, nlen, AName);
    if cmp = 0 then
    begin
      EntTakeRepl(rstart, rlen, ARepl);
      Exit(True);
    end;
    if cmp > 0 then Exit(False);              { sorted run: cannot appear later }
    prev := nm;                               { the next entry deltas off this one }
    plen := nlen;
    p := nxt;              { the name scan stopped on the next header byte }
    if p > EntBlobLen then Exit(False);
    Inc(k);
  end;
end;

{ Try to parse a character entity starting at S[pos] (which must be '&').
  On success sets Value to the decoded UTF-8 string and returns the number of
  characters consumed (including the '&'); on failure returns 0. Handles
  decimal (&#NNN;), hex (&#xHHH;) and named (&name;) references. } 
function TryDecodeEntityP(base: PChar; n, pos: Integer; out Value: string): Integer;
var
  j: Integer;
  code: LongInt;
  name: string;
  ok: Boolean;
  ch: Char;
begin
  Result := 0;
  Value := '';
  code := 0;
  j := pos + 1;
  if (j <= n) and (base[j - 1] = '#') then
  begin
    Inc(j);
    if (j <= n) and ((base[j - 1] = 'x') or (base[j - 1] = 'X')) then
    begin
      Inc(j);
      ok := False;
      while (j <= n) and (base[j - 1] <> ';') do
      begin
        ch := base[j - 1];
        if IsHexDigit(ch) then
        begin
          ok := True;
          if code <= $10FFFF then code := code * 16 + HexVal(ch);
          Inc(j);
        end
        else Break;
      end;
      if (j > n) or (base[j - 1] <> ';') or not ok then Exit(0);
    end
    else
    begin
      ok := False;
      while (j <= n) and (base[j - 1] <> ';') and IsDigit(base[j - 1]) do
      begin
        ok := True;
        if code <= $10FFFF then code := code * 10 + (Ord(base[j - 1]) - Ord('0'));
        Inc(j);
      end;
      if (j > n) or (base[j - 1] <> ';') or not ok then Exit(0);
    end;
    if not ValidCodePoint(code) then Exit(0);
    if code = 0 then code := $FFFD;
    Value := CodePointToUtf8(code);
    Result := j - pos + 1;
    Exit;
  end;
  { named reference: one or more alphanumeric chars, then ';' } 
  name := '';
  while (j <= n) and (base[j - 1] <> ';') and IsAlnum(base[j - 1]) do
  begin
    name := name + base[j - 1];
    Inc(j);
  end;
  if (j > n) or (base[j - 1] <> ';') then Exit(0);
  if not EntityLookup(name, Value) then Exit(0);
  Result := j - pos + 1;
end;

{ Thin wrapper over TryDecodeEntityP: one body, two shapes. }
function TryDecodeEntity(const S: string; pos: Integer; out Value: string): Integer;
begin
  Result := TryDecodeEntityP(PChar(S), Length(S), pos, Value);
end;

{ Decode backslash escapes and character entities in a link URL or title.
  (cmark runs the inline text post-processor over these; here we only need
  backslash-escapes + entities, since URLs/titles carry no other inlines.
  Resolved in ONE pass into a
  buffer that is sized up front to Length(S) + 8. Every branch here can only
  ever produce at most one byte per input byte except an entity reference, which
  consumes at least 2 characters and emits at most 8 bytes, so Length(S) + 8 is
  an upper bound for every input but a pathological run of the shortest possible
  expanding reference - and Put() grows if that bound is ever crossed, so the
  bound is an optimisation, never a limit.
  The previous version did `res := res + <one byte>` per character: one heap
  reallocation and one full re-copy of everything produced so far, per character
  of every link destination and every title. }
function DecodeUrlOrTitle(const S: string): string;
var
  i, n, len, cap: Integer;
  res, val: string;

  procedure Put(const T: string);
  var tl: Integer;
  begin
    tl := Length(T);
    if tl = 0 then Exit;
    if len + tl > cap then
    begin
      cap := (len + tl) * 2;
      SetLength(res, cap);
      if Length(res) < cap then
      begin
        { out of memory: stop rather than write past the buffer }
        CmarkOOM := True;
        tl := 0;
        Exit;
      end;
    end;
    Move(T[1], res[len + 1], tl);
    Inc(len, tl);
  end;

begin
  len := 0;
  cap := Length(S) + 8;
  SetLength(res, cap);
  if Length(res) < cap then
  begin
    CmarkOOM := True;
    Result := '';
    Exit;
  end;
  i := 1;
  while i <= Length(S) do
  begin
    if S[i] = #92 then
    begin
      if (i + 1 <= Length(S)) and IsPunct(S[i + 1]) then
      begin
        Put(S[i + 1]);
        Inc(i, 2);
      end
      else
      begin
        Put(S[i]);
        Inc(i);
      end;
    end
    else if S[i] = '&' then
    begin
      n := TryDecodeEntity(S, i, val);
      if n > 0 then
      begin
        Put(val);
        i := i + n;
      end
      else
      begin
        Put(S[i]);
        Inc(i);
      end;
    end
    else
    begin
      Put(S[i]);
      Inc(i);
    end;
    if CmarkOOM then Break;
  end;
  SetLength(res, len);
  Result := res;
end;

{ ===================== URL / autolink helpers ===================== }

function HexNibble(v: Byte): Char;
begin
  if v < 10 then Result := Char(Ord('0') + v)
  else Result := Char(Ord('A') + v - 10);
end;

{ How many output bytes PercentEncodeUrl below produces for
  one input character. ONE function, because the length pass and the fill pass
  must agree exactly or the buffer is wrong - an ordinary URL is entirely
  unreserved characters, where the output is the same length as the input, and
  guessing a multiplier instead of measuring would allocate six times what a
  normal URL needs on a heap that has very little to spare. }
function HrefEscLen(c: Char): Integer;
begin
  if (c in ['a'..'z','A'..'Z','0'..'9']) or
     (c in ['-','_','.','+','!','*','(',')',',','%','#','@','?','=',';',':','/','$','~']) then
    Result := 1
  else if c = '&' then Result := 5          { &amp; }
  else if c = #$27 then Result := 6         { &#x27; }
  else Result := 3;                          { %XX }
end;

{ Percent-encode a URL per CommonMark (cmark houdini_escape_href). ASCII only
  for now; non-ASCII passes through (entity decoding is a later phase).
  Two passes: HrefEscLen sums the exact output length, then the bytes are
  written once into an exactly-sized string. The previous version appended with
  `Result := Result + ...` per byte AND per character of each escape - for a URL
  of nothing but spaces that is three reallocations and three full re-copies of
  everything so far, per input character. }
function PercentEncodeUrl(const S: string): string;
var
  i, len, need: Integer;
  c: Char;
  b: Byte;

  procedure PutByte(ch: Char);
  begin
    Inc(len);
    Result[len] := ch;
  end;

  procedure PutStr(const T: string);
  var k: Integer;
  begin
    for k := 1 to Length(T) do
    begin
      Inc(len);
      Result[len] := T[k];
    end;
  end;

begin
  need := 0;
  for i := 1 to Length(S) do Inc(need, HrefEscLen(S[i]));
  if need <= 0 then Exit('');
  SetLength(Result, need);
  if Length(Result) < need then
  begin
    CmarkOOM := True;
    Result := '';
    Exit;
  end;
  len := 0;
  for i := 1 to Length(S) do
  begin
    c := S[i];
    b := Ord(c);
    if HrefEscLen(c) = 1 then
      PutByte(c)
    else if c = '&' then
      PutStr('&amp;')
    else if c = #$27 then
      PutStr('&#x27;')
    else
    begin
      { percent-encode any other byte (remaining ASCII, or UTF-8 lead/continuation) } 
      PutByte('%');
      PutByte(HexNibble(b shr 4));
      PutByte(HexNibble(b and $0F));
    end
  end;
end;

{ ===================== HTML rendering ===================== }

procedure WriteEscaped(W: TWriteProc; const S: string);
var
  i: Integer;
  c: Char;
begin
  for i := 1 to Length(S) do
  begin
    c := S[i];
    if c = '&' then W('&amp;')
    else if c = '<' then W('&lt;')
    else if c = '>' then W('&gt;')
    else if c = '"' then W('&quot;')
    else W(c);
  end;
end;

{ Plain content of ALL children of I (image alt = string content of the
  whole label, not just the first child). } 
function PlainTextChildren(I: PInline): string;
var
  c: PInline;
begin
  Result := '';
  c := I^.firstChild;
  while c <> Nil do
  begin
    Result := Result + PlainText(c);
    c := c^.nextSibling;
  end;
end;

{ Plain (string) content of an inline subtree: text of text/code-span/
  escape nodes plus the content of all descendants. Used for image alt
  text, which the spec defines as the string content (no markup). } 
function PlainText(I: PInline): string;
var
  c: PInline;
begin
  if I = Nil then Exit('');
  case I^.it of
    itText, itCodeSpan, itBackslashEscape:
      Result := SliceToStr(I^.data);
    itNewline:
      Result := #10;
    itHardBreak:
      Result := ' ';
    itHtmlInline:
      Result := '';
    itImage:
      Result := PlainTextChildren(I);
    itEmph, itStrong, itLink:
      begin
        Result := '';
        c := I^.firstChild;
        while c <> Nil do
        begin
          Result := Result + PlainText(c);
          c := c^.nextSibling;
        end;
      end;
  else
    Result := '';
  end;
end;

procedure RenderInline(I: PInline; W: TWriteProc);
var
  c: PInline;
begin
  if I = Nil then Exit;
  case I^.it of
    itText: WriteEscaped(W, SliceToStr(I^.data));
    itNewline: W(#10);
    itHardBreak: W('<br />'#10);
    itCodeSpan:
      begin
        W('<code>');
        WriteEscaped(W, SliceToStr(I^.data));
        W('</code>');
      end;
    itEmph:
      begin
        W('<em>');
        c := I^.firstChild;
        while c <> Nil do begin RenderInline(c, W); c := c^.nextSibling; end;
        W('</em>');
      end;
    itStrong:
      begin
        W('<strong>');
        c := I^.firstChild;
        while c <> Nil do begin RenderInline(c, W); c := c^.nextSibling; end;
        W('</strong>');
      end;
    itLink:
      begin
        W('<a href="');
        W(PercentEncodeUrl(SliceToStr(I^.url)));
        if I^.title.len > 0 then
        begin
          W('" title="');
          WriteEscaped(W, SliceToStr(I^.title));
        end;
        W('">');
        c := I^.firstChild;
        while c <> Nil do begin RenderInline(c, W); c := c^.nextSibling; end;
        W('</a>');
      end;
    itImage:
      begin
        W('<img src="');
        W(PercentEncodeUrl(SliceToStr(I^.url)));
        W('" alt="');
        { alt = plain string content of the whole label (emphasis stripped) }
        WriteEscaped(W, PlainTextChildren(I));
        W('"');
        if I^.title.len > 0 then
        begin
          W(' title="');
          WriteEscaped(W, SliceToStr(I^.title));
          W('"');
        end;
        W(' />');
      end;
    itHtmlInline: W(SliceToStr(I^.data));
    itBackslashEscape: WriteEscaped(W, SliceToStr(I^.data));
  end;
end;

{ Render every child of a root inline node (the synthetic FRoot anchor).
  B^.inlines points at the anchor, whose children are the real inlines. } 
procedure RenderInlineList(root: PInline; W: TWriteProc);
var
  c: PInline;
begin
  if root = Nil then Exit;
  c := root^.firstChild;
  while c <> Nil do
  begin
    RenderInline(c, W);
    c := c^.nextSibling;
  end;
end;

{ cmark html.c cr(): emit a newline unless the buffer is empty or already
  ends with a newline. GRenderLast is kept in sync by the W wrapper. } 
procedure DoCr(W: TWriteProc);
begin
  if (GRenderLast <> #0) and (GRenderLast <> #10) then
  begin
    W(#10);
    GRenderLast := #10;
  end;
end;

procedure RenderBlock(B: PBlock; W: TWriteProc);
var
  c: PBlock;
  i, last: LongInt;
  tight: Boolean;
  word, s: string;
begin
  if B = Nil then Exit;
  case B^.bt of
    btDocument:
      begin
        c := B^.firstChild;
        while c <> Nil do begin RenderBlock(c, W); c := c^.nextSibling; end;
      end;
    btParagraph:
      begin
        { a paragraph directly inside a tight list renders without <p> tags }
        tight := (B^.parent <> Nil) and (B^.parent^.parent <> Nil) and
                 (B^.parent^.parent^.bt = btList) and B^.parent^.parent^.listTight;
        if not tight then
        begin
          DoCr(W);
          W('<p>');
        end;
        RenderInlineList(B^.inlines, W);
        if not tight then
          W('</p>'#10);
      end;
    btHeading:
      begin
        DoCr(W);
        { sequential appends, never a 3-operand `+` chain - see IsBlockTagName
          and rules.md T9 } 
        s := '<h';
        s := s + IntToStrLocal(B^.level);
        s := s + '>';
        W(s);
        RenderInlineList(B^.inlines, W);
        s := '</h';
        s := s + IntToStrLocal(B^.level);
        s := s + '>'#10;
        W(s);
      end;
    btThematicBreak:
      begin
        DoCr(W);
        W('<hr />'#10);
      end;
    btCodeBlock:
      begin
        DoCr(W);
        W('<pre><code');
        { class attribute from the info string's first word (decoded + escaped) } 
        if B^.info.len > 0 then
        begin
          word := SliceToStr(B^.info);
          for i := 1 to Length(word) do
            if (word[i] = ' ') or (word[i] = #9) then
            begin
              word := Copy(word, 1, i - 1);
              Break;
            end;
          if word <> '' then
          begin
            W(' class="language-');
            WriteEscaped(W, DecodeUrlOrTitle(word));
            W('"');
          end;
        end;
        W('>');
        { fenced code blocks preserve trailing blank lines; indented code
          blocks do not (a trailing blank line ends the block) } 
        last := B^.contentCount - 1;
        if not B^.isFenced then
          while (last >= 0) and (SliceAt(B^.content, last).len = 0) do Dec(last);
        for i := 0 to last do
        begin
          WriteEscaped(W, SliceToStr(SliceAt(B^.content, i)));
          W(#10);
        end;
        W('</code></pre>'#10);
      end;
    btHtmlBlock:
      begin
        DoCr(W);
        for i := 0 to B^.contentCount - 1 do
        begin
          W(SliceToStr(SliceAt(B^.content, i)));
          W(#10);
        end;
      end;
    btBlockQuote:
      begin
        DoCr(W);
        W('<blockquote>'#10);
        c := B^.firstChild;
        while c <> Nil do begin RenderBlock(c, W); c := c^.nextSibling; end;
        DoCr(W);
        W('</blockquote>'#10);
      end;
    btList:
      begin
        DoCr(W);
        if B^.listType = 1 then
        begin
          if B^.listStart = 1 then W('<ol>'#10)
          else
          begin
            s := '<ol start="';
            s := s + IntToStrLocal(B^.listStart);
            s := s + '">'#10;
            W(s);
          end;
        end
        else W('<ul>'#10);
        c := B^.firstChild;
        while c <> Nil do begin RenderBlock(c, W); c := c^.nextSibling; end;
        if B^.listType = 1 then W('</ol>'#10) else W('</ul>'#10);
      end;
    btListItem:
      begin
        { tightness is handled at the paragraph level; the item itself always
          emits <li> ... </li> and renders every child block. } 
        DoCr(W);
        W('<li>');
        c := B^.firstChild;
        while c <> Nil do
        begin
          RenderBlock(c, W);
          c := c^.nextSibling;
        end;
        W('</li>'#10);
      end;
  end;
end;

procedure RenderBlockToStream(B: PBlock; W: TWriteProc);
begin
  GRenderLast := #0;
  GTargetW := W;
  RenderBlock(B, @GW);
end;

{ ===================== inline parser ===================== }

type
  PStr = ^string; { pointer to a (long) string, for out-params }
  TInlineParser = object
private
  { The inline parser's own text. BOTH of these used to be `string` fields of a
    heap-allocated class that the block parser creates and destroys once per
    line - and again for every nested emphasis or link parse. That is the exact
    fatal shape measured in rules.md T1: New/Dispose of a heap record with
    managed fields, several alive at once. They are raw GetMem buffers owned and
    freed by hand now, so the compiler emits no automatic bookkeeping anywhere
    on the document path. This was the last of it. }
  FSourceP: PChar;
  FSourceLen: Integer;
  FRoot: PInline;
  FBufP: PChar;    { growable text accumulator: FBufLen bytes used of FBufCap }
  FBufLen: Integer;
  FBufCap: Integer;
  { NOTE: this class used to keep `FDelims: array of PInline` + `FDelimCount`,
    appended to on every delimiter run and NEVER READ by anything. It was a
    managed dynamic array (dynamic arrays are managed even when their element
    type is not) living in a heap-allocated class instance - i.e. exactly the
    T1 fault shape - and it cost a SetLength per delimiter run. Deleted. }
  { borrowed from the owning parse, never copied: the table outlives every
    inline parser the parse creates } 
  FRefs: PLinkRef;
  FRefLabels: PSlice;
  FRefCount: Integer;
  FNoLinks: Boolean;
  procedure BufNeed(n: Integer);
  procedure BufAppendChar(c: Char);
  procedure BufAppend(base: PChar; start0, len: Integer);
  procedure FlushText;
  function CharAt(pos: Integer): Char;
  function IsPunctAt(pos: Integer): Boolean;
  function FindRef(const ALabel: string): Integer;
  function ParseCodeSpan(startPos: Integer): Integer;
  function ScanCodeSpanEnd(startPos: Integer): Integer;
  function IsSpaceCh(c: Char): Boolean;
  function ScanAutolinkUri(j: Integer): Integer;
  function ScanAutolinkEmail(j: Integer): Integer;
  function ParseAutolink(startPos: Integer): Integer;
  function ScanHtmlTag(j: Integer): Integer;
  { The ONE raw-HTML grammar (comment/CDATA/declaration/PI/tag). Shared by
    ScanHtmlEnd and ParseRawHtml, which each carried a verbatim copy until
    rules.md T11. Returns the index OF the element's terminating '>', or 0. } 
  function ScanRawHtmlEnd(j: Integer): Integer;
  function ScanHtmlEnd(pos: Integer): Integer;
  function ParseRawHtml(startPos: Integer): Integer;
  function ParseEntity(startPos: Integer): Integer;
  function ParseEmphDelim(startPos: Integer): Integer;
  function ScanSpaceChars(pos: Integer): Integer;
  function ScanLinkUrl(pos: Integer; AUrl: PStr): Integer;
  function ScanLinkTitle(pos: Integer; ATitle: PStr): Integer;
  function ScanInlineDest(j: Integer; ADest, ATitle: PStr): Integer;
  function ScanRefLabel(j: Integer; ALabel: PStr): Integer;
  function BracketFormsLink(p, q: Integer; isImage, nloAtClose, hasNested:
    Boolean): Boolean;
  function ScanLabelEnd(startPos: Integer; isImage: Boolean; Anlo, AHasNested:
    PBoolean): Integer;
  function ParseLinkOrImage(startPos: Integer; isImage: Boolean): Integer;
  procedure ProcessEmphasis;
  procedure Scan;
  function CanOpenD(D: PInline): Boolean;
  function CanCloseD(D: PInline): Boolean;
  function IsDelimNode(D: PInline): Boolean;
  procedure ProcessMatch(opener, closer: PInline);
public
  constructor Create(const ASource: string; ARefs: PLinkRef;
    ARefLabels: PSlice; ARefCount: Integer);
  destructor Destroy;
  function Parse: PInline;
  function DetachRoot: PInline;
end;
  PInlineParser = ^TInlineParser;

constructor TInlineParser.Create(const ASource: string;
  ARefs: PLinkRef; ARefLabels: PSlice; ARefCount: Integer);
begin
  { Private raw copy of the source. The old `FSource := ASource` was a managed
    assignment - a refcount bump on a heap-record field - which is exactly the
    bookkeeping this engine must not emit on the document path. }
  FSourceLen := Length(ASource);
  if FSourceLen > 0 then
  begin
    GetMem(FSourceP, FSourceLen);
    if FSourceP = Nil then
    begin
      CmarkOOM := True;
      FSourceLen := 0;   { scan an empty source: every loop tests the length }
    end
    else Move(ASource[1], FSourceP^, FSourceLen);
  end
  else FSourceP := Nil;
  { Borrow, do not copy. The old code deep-copied two long strings per
    reference for EVERY line of the document, and those copies were the
    managed-record assignments this engine no longer wants on the document
    path. } 
  FRefs := ARefs;
  FRefLabels := ARefLabels;
  FRefCount := ARefCount;
  FNoLinks := False;
  FBufP := Nil;
  FBufLen := 0;
  FBufCap := 0;
  FRoot := NewInline(itText, '');
end;

destructor TInlineParser.Destroy;
begin
  FreeInline(FRoot);
  if FSourceP <> Nil then FreeMem(FSourceP);
  if FBufP <> Nil then FreeMem(FBufP);
  FSourceP := Nil;
  FBufP := Nil;
  FBufCap := 0;
end;

{ Grow the accumulator so it can hold n more bytes past FBufLen. }
procedure TInlineParser.BufNeed(n: Integer);
var
  ncap: Integer;
  p: PChar;
begin
  if FBufLen + n <= FBufCap then Exit;
  if FBufCap <= 0 then ncap := 64 else ncap := FBufCap;
  while FBufLen + n > ncap do ncap := ncap * 2;
  GetMem(p, ncap);
  if p = Nil then
  begin
    { The old buffer and its length are untouched, so the text already
      accumulated is intact and still inside its own block. }
    CmarkOOM := True;
    Exit;
  end;
  if FBufLen > 0 then Move(FBufP^, p^, FBufLen);
  if FBufP <> Nil then FreeMem(FBufP);
  FBufP := p;
  FBufCap := ncap;
end;

procedure TInlineParser.BufAppendChar(c: Char);
begin
  BufNeed(1);
  if CmarkOOM then Exit;    { the grow failed: the room is not there }
  FBufP[FBufLen] := c;
  Inc(FBufLen);
end;

{ Append len bytes of base starting at zero-based start0. Replaces
  `FBuf := FBuf + Copy(FSource, i, trail)`, which allocated a temporary string
  per delimiter run. }
procedure TInlineParser.BufAppend(base: PChar; start0, len: Integer);
begin
  if len <= 0 then Exit;
  BufNeed(len);
  if CmarkOOM then Exit;    { the grow failed: the room is not there }
  Move(base[start0], FBufP[FBufLen], len);
  Inc(FBufLen, len);
end;

function TInlineParser.CharAt(pos: Integer): Char;
begin
  if (pos >= 1) and (pos <= FSourceLen) then
    Result := FSourceP[(pos) - 1]
  else
    Result := #0;
end;

function TInlineParser.IsPunctAt(pos: Integer): Boolean;
begin
  Result := (pos >= 1) and (pos <= FSourceLen) and IsPunct(FSourceP[(pos) - 1]);
end;

{ Same normalization as TParser.FindRef (labels stored normalized). } 
function TInlineParser.FindRef(const ALabel: string): Integer;
var
  i: Integer;
  norm: string;
begin
  Result := -1;
  if (Length(ALabel) < 1) or (Length(ALabel) > 1000) then Exit(-1);
  norm := NormalizeLabel(ALabel);
  if norm = '' then Exit(-1);
  for i := 0 to FRefCount - 1 do
    if SliceEqStr(FRefLabels[i], norm) then
    begin
      Result := i;
      Exit;
    end;
end;

procedure TInlineParser.FlushText;
begin
  if FBufLen > 0 then
  begin
    AppendInline(FRoot, NewInlineData(itText, FBufP, FBufLen));
    FBufLen := 0;
  end;
end;

function TInlineParser.ParseCodeSpan(startPos: Integer): Integer;
var
  j, numTicks, spaces, n: Integer;
  content: string;
  found, allSpaces: Boolean;
begin
  Result := 0;
  numTicks := 0;
  j := startPos;
  while (j <= FSourceLen) and (FSourceP[(j) - 1] = '`') do begin Inc(numTicks); Inc(j); end;
  found := False;
  while j <= FSourceLen do
  begin
    if FSourceP[(j) - 1] = '`' then
    begin
      spaces := 0;
      while (j <= FSourceLen) and (FSourceP[(j) - 1] = '`') do begin Inc(spaces); Inc(j); end;
      if spaces = numTicks then
      begin
        found := True;
        Break;
      end;
    end
    else Inc(j);
  end;
  if not found then Exit(0);
  content := SliceCopyP(FSourceP, FSourceLen, startPos + numTicks, (j - numTicks) - (startPos + numTicks));
  { replace every newline with a space } 
  for n := 1 to Length(content) do
    if content[n] = #10 then content[n] := ' ';
  { if it both begins and ends with a space (and is not all spaces), strip one of each }
  if (Length(content) >= 2) and (content[1] = ' ') and (content[Length(content)] = ' ') then
  begin
    allSpaces := True;
    for n := 1 to Length(content) do
      if content[n] <> ' ' then begin allSpaces := False; Break; end;
    if not allSpaces then
      content := Copy(content, 2, Length(content) - 2);
  end;
  FlushText;
  AppendInline(FRoot, NewInline(itCodeSpan, content));
  Result := j;
end;

{ cmark scanners.re: spacechar = [ \t\v\f\r\n] } 
function TInlineParser.IsSpaceCh(c: Char): Boolean;
begin
  Result := c in [' ', #9, #11, #12, #13, #10];
end;

{ URI autolink: scheme ":" then any number of characters outside
  0x00-0x20 and <> then ">".  scheme = [A-Za-z] followed by 1 to 31 of
  [A-Za-z0-9.+-], so 32 characters at most.  Returns end pos (index of '>') or 0.
  NB: quantifiers are written in words, never as regex braces. A literal
  open-brace inside a brace-delimited comment opens comment level 2 and makes the
  compiler warn, and the i8086 build log is this project's diagnostic - it is how
  the 16-bit-signed-parameter bugs were found - so these files stay warning-free.
  The count to keep at zero is "Comparison might be always false"; comment-level
  warnings are the same discipline. }
function TInlineParser.ScanAutolinkUri(j: Integer): Integer;
var
  i: Integer;
  schemeLen: Integer;
begin
  Result := 0;
  i := j;
  if (i > FSourceLen) or not IsAlpha(FSourceP[(i) - 1]) then Exit(0);
  Inc(i);
  schemeLen := 1;
  while (i <= FSourceLen) and (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9','.','+','-']) and (schemeLen < 32) do
  begin
    Inc(i);
    Inc(schemeLen);
  end;
  if (schemeLen < 2) or (i > FSourceLen) or (FSourceP[(i) - 1] <> ':') then Exit(0);
  Inc(i);
  while (i <= FSourceLen) and (Ord(FSourceP[(i) - 1]) > 32) and (FSourceP[(i) - 1] <> '<') and (FSourceP[(i) - 1] <> '>') do Inc(i);
  if (i <= FSourceLen) and (FSourceP[(i) - 1] = '>') then
    Result := i;
end;

{ Email autolink: local @ domain [>], per the HTML5-ish scanner. Returns end
  pos (index of '>') or 0. } 
function TInlineParser.ScanAutolinkEmail(j: Integer): Integer;
var
  i, labelStart, labelLen: Integer;
begin
  Result := 0;
  i := j;
  while (i <= FSourceLen) and
        (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9','.', '!', '#', '$', '%', '&', #$27, '+', '/', '=', '?', '^', '_', '`', '{', '|', '}', '~', '-']) do
    Inc(i);
  if (i <= j) or (i > FSourceLen) or (FSourceP[(i) - 1] <> '@') then Exit(0);
  Inc(i);
  { domain: one or more dot-separated labels, each [A-Za-z0-9] optionally
    followed by up to 61 of [A-Za-z0-9-] and a final [A-Za-z0-9], so a label is
    1 to 63 characters. Quantifiers in words, not regex braces - see the note on
    ScanAutolinkUri. } 
  while (i <= FSourceLen) do
  begin
    if not (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9']) then Break;
    labelStart := i;
    while (i <= FSourceLen) and
          (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9','-']) do
      Inc(i);
    labelLen := i - labelStart;
    if (labelLen > 63) or
       not (FSourceP[(i - 1) - 1] in ['a'..'z','A'..'Z','0'..'9']) then
      Exit(0); { label too long or ends in a hyphen: no valid parse }
    if (i <= FSourceLen) and (FSourceP[(i) - 1] = '.') then
    begin
      Inc(i);
      Continue;
    end;
    Break;
  end;
  if (i <= FSourceLen) and (FSourceP[(i) - 1] = '>') then
    Result := i;
end;

function TInlineParser.ParseAutolink(startPos: Integer): Integer;
var
  j: Integer;
  url: string;
  link: PInline;
begin
  Result := 0;
  j := ScanAutolinkUri(startPos + 1);
  if j = 0 then
    j := ScanAutolinkEmail(startPos + 1);
  if j = 0 then Exit(0);
  url := SliceCopyP(FSourceP, FSourceLen, startPos + 1, j - startPos - 1);
  FlushText;
  link := NewInline(itLink, '');
  if (j = ScanAutolinkEmail(startPos + 1)) and (ScanAutolinkUri(startPos + 1) = 0) then
    link^.url := PoolAddStr('mailto:' + url)
  else
    link^.url := PoolAddStr(url);
  AppendInline(FRoot, link);
  AppendInline(link, NewInline(itText, url));
  Result := j + 1;
end;

{ Scan an open tag or closing tag starting at j (just after '<'), per the
  spec grammar (cmark scanners.re):
    opentag  = tagname attribute* spacechar* [/]? [>]
    closetag = [/] tagname spacechar* [>]
    attribute = spacechar+ attributename attributevaluespec?
  Returns the index of the terminating '>', or 0. } 
function TInlineParser.ScanHtmlTag(j: Integer): Integer;
var
  i, k, m: Integer;
begin
  Result := 0;
  if (j > FSourceLen) then Exit(0);
  if FSourceP[(j) - 1] = '/' then
  begin
    { closing tag } 
    i := j + 1;
    if (i > FSourceLen) or not IsAlpha(FSourceP[(i) - 1]) then Exit(0);
    Inc(i);
    while (i <= FSourceLen) and (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9','-']) do Inc(i);
    while (i <= FSourceLen) and IsSpaceCh(FSourceP[(i) - 1]) do Inc(i);
    if (i <= FSourceLen) and (FSourceP[(i) - 1] = '>') then
      Result := i;
    Exit;
  end;
  { open tag } 
  if not IsAlpha(FSourceP[(j) - 1]) then Exit(0);
  i := j + 1;
  while (i <= FSourceLen) and (FSourceP[(i) - 1] in ['a'..'z','A'..'Z','0'..'9','-']) do Inc(i);
  { attributes: each is spacechar+ attributename attributevaluespec? } 
  while (i <= FSourceLen) and IsSpaceCh(FSourceP[(i) - 1]) do
  begin
    k := i;
    while (k <= FSourceLen) and IsSpaceCh(FSourceP[(k) - 1]) do Inc(k);
    if (k > FSourceLen) or not (FSourceP[(k) - 1] in ['a'..'z','A'..'Z','_',':']) then
      Break; { not an attribute: trailing spacechar* will handle it }
    Inc(k);
    while (k <= FSourceLen) and (FSourceP[(k) - 1] in ['a'..'z','A'..'Z','0'..'9','_','.',':','-']) do Inc(k);
    { k = just after the attribute name; optional value spec: spacechar* = spacechar* value }
    m := k;
    while (m <= FSourceLen) and IsSpaceCh(FSourceP[(m) - 1]) do Inc(m);
    if (m <= FSourceLen) and (FSourceP[(m) - 1] = '=') then
    begin
      Inc(m);
      while (m <= FSourceLen) and IsSpaceCh(FSourceP[(m) - 1]) do Inc(m);
      if m > FSourceLen then
        m := 0
      else if FSourceP[(m) - 1] = '"' then
      begin
        Inc(m);
        while (m <= FSourceLen) and (FSourceP[(m) - 1] <> '"') do Inc(m);
        if m > FSourceLen then
          m := 0
        else
          Inc(m);
      end
      else if FSourceP[(m) - 1] = #$27 then
      begin
        Inc(m);
        while (m <= FSourceLen) and (FSourceP[(m) - 1] <> #$27) do Inc(m);
        if m > FSourceLen then
          m := 0
        else
          Inc(m);
      end
      else
      begin
        if (FSourceP[(m) - 1] in [' ', #9, #13, #10, #11, #12, '"', #$27, '=', '<', '>', '`']) or
           (Ord(FSourceP[(m) - 1]) < 32) then
          m := 0 { empty/invalid unquoted value }
        else
          while (m <= FSourceLen) and not
                 (FSourceP[(m) - 1] in [' ', #9, #13, #10, #11, #12, '"', #$27, '=', '<', '>', '`']) do
            Inc(m);
      end;
      if m = 0 then Break; { '=' committed the value spec; failure is fatal }
      k := m;
    end;
    i := k;
  end;
  while (i <= FSourceLen) and IsSpaceCh(FSourceP[(i) - 1]) do Inc(i);
  if (i <= FSourceLen) and (FSourceP[(i) - 1] = '/') then Inc(i);
  if (i <= FSourceLen) and (FSourceP[(i) - 1] = '>') then
    Result := i;
end;

{ ===================== raw inline HTML: ONE grammar =====================
  Comment, CDATA, declaration, processing instruction, open/close tag.

  This grammar used to exist TWICE, verbatim: once inside ParseRawHtml (which
  emits the inline) and once inside ScanHtmlEnd (which only measures it) -
  ~2.0 KB and ~1.6 KB of duplicate scanner. There is now one copy and both
  callers call it. rules.md T11.

  ⚠ THE ONE THING TO GET RIGHT (rules.md warns about the i+1 / i / i+2
  branches): the two copies did NOT agree. ParseRawHtml used "i = the index OF
  the terminating '>'" in every branch and returned i+1; ScanHtmlEnd returned
  "one past the element" in every branch EXCEPT CDATA, where it returned the
  index OF the '>'. The unified scanner uses ParseRawHtml's convention
  everywhere (index OF the '>'), and ScanHtmlEnd adds the 1.

  That is safe in ScanHtmlEnd's only caller, ScanLabelEnd: it advances with
  `if h > 0 then q := h else Inc(q)`, and '>' is not one of the characters it
  reacts to (only \ ` [ ] ! and '<'), so re-reading the '>' as ordinary text
  cannot change what it finds. The differential corpus covers CDATA inside
  link labels to prove it.

  j = the index just after '<'. Returns the 1-based index of the element's
  terminating '>' (its last character), or 0 if there is no complete element. }
function TInlineParser.ScanRawHtmlEnd(j: Integer): Integer;
var
  i: Integer;
  c: Char;
begin
  Result := 0;
  if j > FSourceLen then Exit(0);
  c := FSourceP[(j) - 1];
  if c = '!' then
  begin
    if (j + 1 <= FSourceLen) and (FSourceP[(j+1) - 1] = '-') then
    begin
      { comment: <!--> | <!---> | <!-- content --> ; content =
        ([^\x00-]+ | "-" [^\x00-] | "--" [^\x00>])* } 
      if (j + 2 <= FSourceLen) and (FSourceP[(j+2) - 1] = '-') then
      begin
        if (j + 3 <= FSourceLen) and (FSourceP[(j+3) - 1] = '>') then
          Exit(j + 3) { <!--> }
        else if (j + 4 <= FSourceLen) and (FSourceP[(j+4) - 1] = '>') and (FSourceP[(j+3) - 1] = '-') then
          Exit(j + 4); { <!---> }
        i := j + 2;
        while (i <= FSourceLen) do
        begin
          if FSourceP[(i) - 1] <> '-' then
            Inc(i)
          else if (i + 1 <= FSourceLen) and (FSourceP[(i+1) - 1] = '-') then
          begin
            if (i + 2 > FSourceLen) then Break;
            if FSourceP[(i+2) - 1] = '>' then Break;
            Inc(i, 3);
          end
          else
          begin
            if (i + 1 > FSourceLen) then Break;
            Inc(i, 2);
          end;
        end;
        { now expect --> } 
        if (i + 2 <= FSourceLen) and (FSourceP[(i) - 1] = '-') and (FSourceP[(i+1) - 1] = '-') and (FSourceP[(i+2) - 1] = '>') then
          Exit(i + 3);
      end;
      Exit(0);
    end
    else if (j + 1 <= FSourceLen) and (FSourceP[(j+1) - 1] = '[') then
    begin
      { CDATA: <![CDATA[ content ]]> ; content =
        ([^\]\x00]+ | "]" [^\]\x00] | "]]" [^>\x00])* } 
      if (j + 8 <= FSourceLen) and (SliceCopyP(FSourceP, FSourceLen, j + 2, 6) = 'CDATA[') then
      begin
        i := j + 8;
        while (i <= FSourceLen) do
        begin
          if FSourceP[(i) - 1] <> ']' then
            Inc(i)
          else if (i + 1 <= FSourceLen) and (FSourceP[(i+1) - 1] = ']') then
          begin
            if (i + 2 > FSourceLen) then Break;
            if FSourceP[(i+2) - 1] = '>' then Break;
            Inc(i, 3);
          end
          else
            Inc(i, 2);
        end;
        if (i + 2 <= FSourceLen) and (FSourceP[(i) - 1] = ']') and (FSourceP[(i+1) - 1] = ']') and (FSourceP[(i+2) - 1] = '>') then
          Exit(i + 3);
      end;
      Exit(0);
    end
    else
    begin
      { declaration: <! [A-Za-z]+ [^>]* > } 
      if (j + 1 <= FSourceLen) and IsAlpha(FSourceP[(j+1) - 1]) then
      begin
        i := j + 1;
        while (i <= FSourceLen) and IsAlpha(FSourceP[(i) - 1]) do Inc(i);
        while (i <= FSourceLen) and (FSourceP[(i) - 1] <> '>') do Inc(i);
        if (i <= FSourceLen) and (FSourceP[(i) - 1] = '>') then
          Exit(i);
      end;
      Exit(0);
    end;
  end
  else if c = '?' then
  begin
    { processing instruction: <? content ?> ; content =
      ([^?>\x00]+ | [?][^>\x00] | [>])+  (empty allowed) } 
    i := j + 1;
    while (i <= FSourceLen) do
    begin
      if (FSourceP[(i) - 1] <> '?') and (FSourceP[(i) - 1] <> '>') then
        Inc(i)
      else if FSourceP[(i) - 1] = '?' then
      begin
        if (i + 1 > FSourceLen) or (FSourceP[(i+1) - 1] = '>') then Break;
        Inc(i, 2);
      end
      else
        Inc(i);
    end;
    { i sits on the '?'; the '>' is the character after it } 
    if (i + 1 <= FSourceLen) and (FSourceP[(i) - 1] = '?') and (FSourceP[(i+1) - 1] = '>') then
      Exit(i + 1);
    Exit(0);
  end
  else
  begin
    { open or closing tag - ScanHtmlTag already returns the index of the '>' } 
    Exit(ScanHtmlTag(j));
  end;
end;

function TInlineParser.ParseRawHtml(startPos: Integer): Integer;
var
  i: Integer;
begin
  Result := 0;
  i := ScanRawHtmlEnd(startPos + 1);
  if i = 0 then Exit(0);
  FlushText;
  AppendInline(FRoot, NewInline(itHtmlInline, SliceCopyP(FSourceP, FSourceLen, startPos, i - startPos + 1)));
  Result := i + 1;
end;

function TInlineParser.ParseEntity(startPos: Integer): Integer;
var
  value: string;
  n: Integer;
begin
  n := TryDecodeEntityP(FSourceP, FSourceLen, startPos, value);
  if n <= 0 then Exit(0);
  FlushText;
  AppendInline(FRoot, NewInline(itText, value));
  Result := startPos + n;
end;

function TInlineParser.ParseEmphDelim(startPos: Integer): Integer;
var
  j, num: Integer;
  ch: Char;
  beforeCP, afterCP: LongInt;
  bp, blen, alen: Integer;
  leftFlanking, rightFlanking: Boolean;
  canOpen, canClose: Boolean;
  d: PInline;
  s: string;
  k: Integer;
begin
  ch := FSourceP[(startPos) - 1];
  num := 0;
  j := startPos;
  while (j <= FSourceLen) and (FSourceP[(j) - 1] = ch) do begin Inc(num); Inc(j); end;
  { codepoint immediately before the run (newline/space if at start) } 
  if startPos <= 1 then
    beforeCP := 10
  else
  begin
    bp := startPos - 1;
    while (bp > 1) and ((Ord(FSourceP[(bp) - 1]) and $C0) = $80) do Dec(bp);
    DecodeUtf8CharP(FSourceP, FSourceLen, bp, beforeCP, blen);
  end;
  { codepoint immediately after the run (newline/space if at end) } 
  if j > FSourceLen then
    afterCP := 10
  else
    DecodeUtf8CharP(FSourceP, FSourceLen, j, afterCP, alen);
  { CommonMark 0.31 flanking rules (Unicode space / punct-or-symbol):
    left-flanking  = not followed by whitespace, and (not followed by
                     punct/symbol, or preceded by whitespace or punct/symbol).
    right-flanking = not preceded by whitespace, and (not preceded by
                     punct/symbol, or followed by whitespace or punct/symbol). } 
  leftFlanking := (not IsSpaceCP(afterCP)) and
                  ((not IsPunctOrSymbolCP(afterCP)) or IsSpaceCP(beforeCP) or
                   IsPunctOrSymbolCP(beforeCP));
  rightFlanking := (not IsSpaceCP(beforeCP)) and
                   ((not IsPunctOrSymbolCP(beforeCP)) or IsSpaceCP(afterCP) or
                    IsPunctOrSymbolCP(afterCP));
  if ch = '_' then
  begin
    canOpen := leftFlanking and (not rightFlanking or IsPunctOrSymbolCP(beforeCP));
    canClose := rightFlanking and (not leftFlanking or IsPunctOrSymbolCP(afterCP));
  end
  else
  begin
    canOpen := leftFlanking;
    canClose := rightFlanking;
  end;
  FlushText;
  { the delimiter run goes straight into the pool - it used to be built one
    concatenation per character, the single hottest string loop in the parser }
  d := NewInline(itText, '');
  d^.data := PoolAddChar(ch, num);
  d^.origLen := num;
  if canOpen then d^.url := PoolAddChar('1', 1) else d^.url := PoolAddChar('0', 1);
  if canClose then d^.url := SliceWithChar(d^.url, '1')
  else d^.url := SliceWithChar(d^.url, '0');
  AppendInline(FRoot, d);
  Result := j;
end;

{ Like ParseCodeSpan but pure: returns the position just past the closing
  backtick run, or 0 if no matching run. } 
function TInlineParser.ScanCodeSpanEnd(startPos: Integer): Integer;
var
  j, numTicks, spaces: Integer;
begin
  Result := 0;
  numTicks := 0;
  j := startPos;
  while (j <= FSourceLen) and (FSourceP[(j) - 1] = '`') do begin Inc(numTicks); Inc(j); end;
  while j <= FSourceLen do
  begin
    if FSourceP[(j) - 1] = '`' then
    begin
      spaces := 0;
      while (j <= FSourceLen) and (FSourceP[(j) - 1] = '`') do begin Inc(spaces); Inc(j); end;
      if spaces = numTicks then
      begin
        Result := j;
        Exit;
      end;
    end
    else Inc(j);
  end;
end;

{ pos = index of '<'. Returns the 1-based index just past a complete inline
  HTML element (autolink URI, autolink email, comment, CDATA, declaration,
  processing instruction, or tag), or 0. Mirrors cmark handle_pointy_brace
  ordering.

  The grammar itself lives in ScanRawHtmlEnd - it used to be duplicated here
  verbatim (rules.md T11). ScanRawHtmlEnd returns the index OF the element's
  terminating '>', so this caller adds the 1 to get "just past". }
function TInlineParser.ScanHtmlEnd(pos: Integer): Integer;
var
  j, i: Integer;
begin
  Result := 0;
  j := pos + 1; { just after '<' }
  if j > FSourceLen then Exit(0);
  { autolinks are tried first, exactly as before. They return the index of
    their own terminating '>', hence the +1. } 
  i := ScanAutolinkUri(j);
  if i > 0 then Exit(i + 1);
  i := ScanAutolinkEmail(j);
  if i > 0 then Exit(i + 1);
  i := ScanRawHtmlEnd(j);
  if i > 0 then Exit(i + 1);
  Exit(0);
end;

{ Count spacechars (space/tab/\v/\f/\r/\n) starting at pos. } 
function TInlineParser.ScanSpaceChars(pos: Integer): Integer;
begin
  Result := 0;
  while (pos <= FSourceLen) and IsSpaceCh(FSourceP[(pos) - 1]) do
  begin
    Inc(Result);
    Inc(pos);
  end;
end;

{ cmark manual_scan_link_url. pos = start of the destination. Returns the
  number of chars consumed (incl. '<' '>' if bracketed), or -1. Sets AUrl to
  the raw destination (between brackets if bracketed). } 
function TInlineParser.ScanLinkUrl(pos: Integer; AUrl: PStr): Integer;
var
  i: Integer;
  nbp: Integer;
  c: Char;
begin
  Result := -1;
  AUrl^ := '';
  if pos > FSourceLen then Exit(-1);
  if FSourceP[(pos) - 1] = '<' then
  begin
    i := pos + 1;
    while i <= FSourceLen do
    begin
      if FSourceP[(i) - 1] = '>' then Break;
      if FSourceP[(i) - 1] = #92 then
        Inc(i, 2)
      else if (FSourceP[(i) - 1] = #10) or (FSourceP[(i) - 1] = '<') then
        Exit(-1)
      else
        Inc(i);
    end;
    if (i > FSourceLen) or (FSourceP[(i) - 1] <> '>') then Exit(-1);
    AUrl^ := SliceCopyP(FSourceP, FSourceLen, pos + 1, i - pos - 1);
    Result := i + 1 - pos;
  end
  else
  begin
    i := pos;
    nbp := 0;
    while i <= FSourceLen do
    begin
      c := FSourceP[(i) - 1];
      if (c = #92) and (i + 1 <= FSourceLen) and IsPunct(FSourceP[(i+1) - 1]) then
        Inc(i, 2)
      else if c = '(' then
      begin
        Inc(nbp);
        Inc(i);
        if nbp > 32 then Exit(-1);
      end
      else if c = ')' then
      begin
        if nbp = 0 then Break;
        Dec(nbp);
        Inc(i);
      end
      else if IsSpaceCh(c) then
      begin
        if i = pos then Exit(-1);
        Break;
      end
      else
        Inc(i);
    end;
    if (i > FSourceLen) or (nbp <> 0) then Exit(-1);
    AUrl^ := SliceCopyP(FSourceP, FSourceLen, pos, i - pos);
    Result := i - pos;
  end;
end;

{ cmark scan_link_title. pos = start of a title. Returns the number of chars
  consumed (incl. delimiters), or 0 if no title. ATitle = content without the
  surrounding delimiters. } 
function TInlineParser.ScanLinkTitle(pos: Integer; ATitle: PStr): Integer;
var
  i: Integer;
  d, closeD: Char;
begin
  Result := 0;
  ATitle^ := '';
  if pos > FSourceLen then Exit(0);
  d := FSourceP[(pos) - 1];
  if (d <> '"') and (d <> #$27) and (d <> '(') then Exit(0);
  { quotes close with themselves; a paren title closes with ')' }
  if d = '(' then closeD := ')'
  else closeD := d;
  i := pos + 1;
  while i <= FSourceLen do
  begin
    if FSourceP[(i) - 1] = #92 then
    begin
      if (i + 1 <= FSourceLen) and IsPunct(FSourceP[(i+1) - 1]) then
        Inc(i, 2)
      else
        Inc(i);
    end
    else if FSourceP[(i) - 1] = closeD then
    begin
      ATitle^ := SliceCopyP(FSourceP, FSourceLen, pos + 1, i - pos - 1);
      Result := i - pos + 1;
      Exit;
    end
    else
      Inc(i);
  end;
  Result := 0; { unterminated }
end;

{ Scan an inline link destination+title starting at j (index of '('). Returns
  the position just past the final ')', or 0. Sets ADest/ATitle. } 
function TInlineParser.ScanInlineDest(j: Integer; ADest, ATitle: PStr): Integer;
var
  sps, n, endurl, starttitle, endtitle, endall: Integer;
  url, title: string;
begin
  Result := 0;
  ADest^ := '';
  ATitle^ := '';
  if (j > FSourceLen) or (FSourceP[(j) - 1] <> '(') then Exit(0);
  sps := ScanSpaceChars(j + 1);
  n := ScanLinkUrl(j + 1 + sps, @url);
  if n < 0 then Exit(0);
  endurl := j + 1 + sps + n;
  starttitle := endurl + ScanSpaceChars(endurl);
  if starttitle = endurl then
    endtitle := starttitle
  else
    endtitle := starttitle + ScanLinkTitle(starttitle, @title);
  endall := endtitle + ScanSpaceChars(endtitle);
  if (endall <= FSourceLen) and (FSourceP[(endall) - 1] = ')') then
  begin
    ADest^ := url;
    ATitle^ := title;
    Result := endall + 1;
  end;
end;

{ cmark link_label. j = index of '['. Scan the raw label to the first ']' (a
  '[' also stops it), skipping backslash+punct, max 1000 chars. Returns the
  position just past the ']' (and sets ALabel, raw trimmed) on success, else 0. } 
function TInlineParser.ScanRefLabel(j: Integer; ALabel: PStr): Integer;
var
  i, lblen: Integer;
  c: Char;
begin
  Result := 0;
  ALabel^ := '';
  if (j > FSourceLen) or (FSourceP[(j) - 1] <> '[') then Exit(0);
  i := j + 1;
  lblen := 0;
  while i <= FSourceLen do
  begin
    c := FSourceP[(i) - 1];
    if (c = '[') or (c = ']') then Break;
    if c = #92 then
    begin
      Inc(i);
      Inc(lblen);
      if (i <= FSourceLen) and IsPunct(FSourceP[(i) - 1]) then
      begin
        Inc(i);
        Inc(lblen);
      end;
    end
    else
    begin
      Inc(i);
      Inc(lblen);
    end;
    if lblen > 1000 then Exit(0);
  end;
  if (i <= FSourceLen) and (FSourceP[(i) - 1] = ']') then
  begin
    ALabel^ := TrimStr(SliceCopyP(FSourceP, FSourceLen, j + 1, i - j - 1));
    Result := i + 1;
  end;
end;

{ True iff the bracket opening at p (index of '[' or '!' for images) and
  closing at q (index of ']') forms a link or image, given the no_link_openers
  state at the close and whether its label had nested brackets. } 
function TInlineParser.BracketFormsLink(p, q: Integer; isImage, nloAtClose,
  hasNested: Boolean): Boolean;
var
  dest, title, lbl: string;
begin
  Result := False;
  if (not isImage) and nloAtClose then Exit(False);
  { 1. inline destination } 
  if (q + 1 <= FSourceLen) and (FSourceP[(q+1) - 1] = '(') then
  begin
    if ScanInlineDest(q + 1, @dest, @title) > 0 then Exit(True);
  end;
  { 2. full reference [label] } 
  if (q + 1 <= FSourceLen) and (FSourceP[(q+1) - 1] = '[') then
  begin
    if ScanRefLabel(q + 1, @lbl) > 0 then
    begin
      if (Length(lbl) > 0) and (FindRef(lbl) >= 0) then Exit(True);
      Exit(False); { non-empty full-ref found but no match: no shortcut }
    end;
  end;
  { 3. shortcut reference (only if the label has no nested brackets); the
    ']' is at q } 
  if not hasNested then
  begin
    if isImage then
      lbl := SliceCopyP(FSourceP, FSourceLen, p + 2, q - p - 2)
    else
      lbl := SliceCopyP(FSourceP, FSourceLen, p + 1, q - p - 1);
    if FindRef(lbl) >= 0 then Exit(True);
  end;
end;

{ Simulate cmark's bracket stack + no_link_openers over the label of the
  bracket at startPos (index of '[' or '!' for images). Returns the position
  just past the matching ']', or 0 if it never closes. Anlo = no_link_openers
  state at the close; AHasNested = whether the label had nested brackets. } 
function TInlineParser.ScanLabelEnd(startPos: Integer; isImage: Boolean;
  Anlo, AHasNested: PBoolean): Integer;
var
  q, sp: Integer;
  nlo: Boolean;
  c: Char;
  h: Integer;
  forms: Boolean;
  ePos: Integer;
  eImage, eBA: Boolean;
  stackPos: array[0..200] of Integer;
  stackImage: array[0..200] of Boolean;
  stackBA: array[0..200] of Boolean;
begin
  Result := 0;
  if isImage then
  begin
    if (startPos + 1 > FSourceLen) or (FSourceP[(startPos+1) - 1] <> '[') then Exit(0);
    q := startPos + 2;
  end
  else
    q := startPos + 1;
  nlo := False;
  sp := 1;
  stackPos[0] := startPos;
  stackImage[0] := isImage;
  stackBA[0] := False;
  while q <= FSourceLen do
  begin
    c := FSourceP[(q) - 1];
    if c = #92 then
    begin
      if (q + 1 <= FSourceLen) and IsPunct(FSourceP[(q+1) - 1]) then
        Inc(q, 2)
      else
        Inc(q);
    end
    else if c = '`' then
    begin
      h := ScanCodeSpanEnd(q);
      if h > 0 then q := h else Inc(q);
    end
    else if c = '<' then
    begin
      h := ScanHtmlEnd(q);
      if h > 0 then q := h else Inc(q);
    end
    else if c = '!' then
    begin
      if (q + 1 <= FSourceLen) and (FSourceP[(q+1) - 1] = '[') then
      begin
        if sp > 200 then Exit(0);
        stackBA[sp-1] := True;
        stackPos[sp] := q;
        stackImage[sp] := True;
        stackBA[sp] := False;
        Inc(sp);
        q := q + 2;
      end
      else
        Inc(q);
    end
    else if c = '[' then
    begin
      if sp > 200 then Exit(0);
      stackBA[sp-1] := True;
      stackPos[sp] := q;
      stackImage[sp] := False;
      stackBA[sp] := False;
      Inc(sp);
      nlo := False;
      Inc(q);
    end
    else if c = ']' then
    begin
      Dec(sp);
      if sp = 0 then
      begin
        Result := q + 1;
        if Anlo <> Nil then Anlo^ := nlo;
        if AHasNested <> Nil then AHasNested^ := stackBA[0];
        Exit;
      end
      else
      begin
        ePos := stackPos[sp];
        eImage := stackImage[sp];
        eBA := stackBA[sp];
        if eImage then
          forms := BracketFormsLink(ePos, q, True, nlo, eBA)
        else
          forms := (not nlo) and BracketFormsLink(ePos, q, False, nlo, eBA);
        if forms and (not eImage) then nlo := True;
        Inc(q);
      end;
    end
    else
      Inc(q);
  end;
  Result := 0;
end;

function TInlineParser.ParseLinkOrImage(startPos: Integer; isImage: Boolean): Integer;
var
  j, k: Integer;
  text: string;
  nlo, hasNested: Boolean;
  dest, title, lbl: string;
  node: PInline;
  sub: PInlineParser;
  refIdx: Integer;
  procedure MakeLink;
  begin
    FlushText;
    if isImage then
      node := NewInline(itImage, '')
    else
      node := NewInline(itLink, '');
    AppendInline(FRoot, node);
    { the label is re-parsed as a fresh inline context; links/images inside
      are determined independently (cmark no_link_openers is reset on every
      non-image '[' push, so each bracket depends only on its own label). }
    New(sub, Create(text, FRefs, FRefLabels, FRefCount));
    try
      sub^.Scan;
      sub^.ProcessEmphasis;
      MoveInlineChildren(sub^.FRoot, node);
    finally
      Dispose(sub);
    end;
  end;
begin
  Result := 0;
  { find the label's closing ']' via the bracket-stack simulation } 
  j := ScanLabelEnd(startPos, isImage, @nlo, @hasNested);
  if j = 0 then Exit(0);
  { a link (not image) is blocked if a link formed inside its label } 
  if (not isImage) and nlo then Exit(0);
  { the label text (raw, between the brackets); the ']' is at j-1 } 
  if isImage then
    text := SliceCopyP(FSourceP, FSourceLen, startPos + 2, j - startPos - 3)
  else
    text := SliceCopyP(FSourceP, FSourceLen, startPos + 1, j - startPos - 2);
  { 1. inline destination: [label](dest "title") }
  if (j <= FSourceLen) and (FSourceP[(j) - 1] = '(') then
  begin
    k := ScanInlineDest(j, @dest, @title);
    if k > 0 then
    begin
      MakeLink;
      node^.url := PoolAddStr(CleanUrl(dest));
      node^.title := PoolAddStr(CleanTitle(title));
      Result := k; { just past the final ')' }
      Exit;
    end;
    { inline failed: cmark falls back to reference matching; j stays just
      past the label's ']' } 
  end;
  { 2. full reference: [label][ref] }
  if (j <= FSourceLen) and (FSourceP[(j) - 1] = '[') then
  begin
    j := ScanRefLabel(j, @lbl);
    if j > 0 then
    begin
      if Length(lbl) > 0 then
      begin
        refIdx := FindRef(lbl);
        if refIdx >= 0 then
        begin
          MakeLink;
          { the ref's bytes are already in the pool and live as long as the
            tree does, so the node just points at them } 
          node^.url := FRefs[refIdx].url;
          node^.title := FRefs[refIdx].title;
          Result := j; { just past the full-ref ']' }
          Exit;
        end;
        { non-empty full-ref found but no match: no shortcut fallback }
        Exit(0);
      end;
      { empty full-ref ("[]"): fall through to shortcut; j is past the ']' }
    end;
    { no valid [ref]: j stays just past the label's ']' }
  end;
  { 3. shortcut reference: [label] (only if the label has no nested brackets) }
  if not hasNested then
  begin
    refIdx := FindRef(text);
    if refIdx >= 0 then
    begin
      MakeLink;
      node^.url := FRefs[refIdx].url;
      node^.title := FRefs[refIdx].title;
      Result := j;
      Exit;
    end;
  end;
  Result := 0;
end;

function TInlineParser.CanOpenD(D: PInline): Boolean;
begin
  Result := (D^.url.len >= 1) and (SliceChar(D^.url, 1) = '1');
end;

function TInlineParser.CanCloseD(D: PInline): Boolean;
begin
  Result := (D^.url.len >= 2) and (SliceChar(D^.url, 2) = '1');
end;

function TInlineParser.IsDelimNode(D: PInline): Boolean;
begin
  Result := (D <> Nil) and (D^.it = itText) and (D^.url.len = 2) and
            (D^.data.len > 0) and
            ((SliceChar(D^.data, 1) = '*') or (SliceChar(D^.data, 1) = '_'));
end;

{ Wrap the nodes strictly between opener and closer in an emph/strong node,
  splicing it in between them. Opener/closer are reduced to their leftover
  (or emptied) and remain in the tree. } 
procedure TInlineParser.ProcessMatch(opener, closer: PInline);
var
  use, oLen, cLen: Integer;
  E: PInline;
  child, tmp: PInline;
begin
  oLen := opener^.data.len;
  cLen := closer^.data.len;
  { cmark S_insert_emph: use 2 delims (strong) iff both runs currently have
    >= 2 chars, else 1 (emph). } 
  if (oLen >= 2) and (cLen >= 2) then
    use := 2
  else
    use := 1;
  if use = 2 then
    E := NewInline(itStrong, '')
  else
    E := NewInline(itEmph, '');
  child := opener^.nextSibling;
  while (child <> Nil) and (child <> closer) do
  begin
    tmp := child;
    child := child^.nextSibling;
    UnhookInline(tmp);
    AppendInline(E, tmp);
  end;
  { shortening a delimiter run is just a shorter length - the bytes stay in the
    pool and are simply not addressed any more. This replaces two Copy calls,
    each of which allocated a fresh string and refcounted the old one. }
  if oLen - use > 0 then Dec(opener^.data.len, use) else opener^.data.len := 0;
  if cLen - use > 0 then Dec(closer^.data.len, use) else closer^.data.len := 0;
  opener^.nextSibling := E;
  E^.prevSibling := opener;
  E^.parent := FRoot;
  E^.nextSibling := closer;
  closer^.prevSibling := E;
end;

{ CommonMark 0.31 emphasis. Iterate the top-level inline list only (nested
  delimiters inside an already-formed emph/strong are never re-processed).
  Repeatedly: find a closer, look back for the nearest matching opener, match
  and restart; or drop a closer that cannot open and has no opener. Each
  iteration makes progress (a match shrinks delimiter runs, a drop removes a
  closer), so it terminates. } 
procedure TInlineParser.ProcessEmphasis;
var
  node, closer, opener: PInline;
  progress: Boolean;
begin
  progress := True;
  while progress do
  begin
    progress := False;
    node := FRoot^.firstChild;
    while node <> Nil do
    begin
      if IsDelimNode(node) and CanCloseD(node) then
      begin
        closer := node;
        opener := closer^.prevSibling;
        while opener <> Nil do
        begin
          { cmark 0.31.2 match gate (src/inlines.c process_emphasis): a
            same-char opener matches unless (one of them can both open and
            close) AND closer orig-len %3 != 0 AND (sum of orig lens) %3 == 0.
            Uses ORIGINAL run lengths. NOTE: 0.31.x has NO
            separated-by-both-flanking check (that was the pre-0.31
            algorithm); precedence is handled by the rescan + removal. } 
          if IsDelimNode(opener) and
             (SliceChar(opener^.data, 1) = SliceChar(closer^.data, 1)) and
             CanOpenD(opener) and
             ( (not (CanOpenD(closer) or CanCloseD(opener))) or
               (closer^.origLen mod 3 = 0) or
               ((opener^.origLen + closer^.origLen) mod 3 <> 0) ) then
          begin
            ProcessMatch(opener, closer);
            progress := True;
            Break;
          end;
          opener := opener^.prevSibling;
        end;
        if not progress and not CanOpenD(closer) then
        begin
          { Unmatched closer that can't open: keep its literal text but stop
            treating it as a delimiter (clear the flag, not the data). } 
          closer^.url.len := 0;
          progress := True;
        end;
      end;
      node := node^.nextSibling;
    end;
  end;
end;

procedure TInlineParser.Scan;
var
  i, n, trail: Integer;
  ch: Char;
begin
  i := 1;
  while i <= FSourceLen do
  begin
    ch := FSourceP[(i) - 1];
    if ch = '`' then
    begin
      n := ParseCodeSpan(i);
      if n > 0 then
      begin
        i := n;
        Continue;
      end
      else
      begin
        { no matching closing run: the whole backtick run is literal text;
          append it and skip past the run (cmark treats a backtick run as a
          single unit, so we must not re-scan from the next backtick) } 
        trail := 0;
        while (i + trail <= FSourceLen) and (FSourceP[(i + trail) - 1] = '`') do Inc(trail);
        BufAppend(FSourceP, i - 1, trail);
        i := i + trail;
        Continue;
      end;
    end
    else if ch = #92 then
    begin
      if (i + 1 <= FSourceLen) and IsPunct(FSourceP[(i+1) - 1]) then
      begin
        FlushText;
        AppendInline(FRoot, NewInline(itBackslashEscape, FSourceP[(i+1) - 1]));
        Inc(i, 2);
        Continue;
      end
      else if (i + 1 <= FSourceLen) and (FSourceP[(i+1) - 1] = #10) then
      begin
        { hard break: backslash immediately before the line ending } 
        while (FBufLen > 0) and IsBlankChar(FBufP[FBufLen - 1]) do
          Dec(FBufLen);
        FlushText;
        AppendInline(FRoot, NewInline(itHardBreak, ''));
        Inc(i, 2);
        while (i <= FSourceLen) and IsBlankChar(FSourceP[(i) - 1]) do Inc(i);
        Continue;
      end;
    end
    else if ch = '&' then
    begin
      n := ParseEntity(i);
      if n > 0 then
      begin
        i := n;
        Continue;
      end;
    end
    else if ch = '<' then
    begin
      n := ParseAutolink(i);
      if n > 0 then
      begin
        i := n;
        Continue;
      end;
      n := ParseRawHtml(i);
      if n > 0 then
      begin
        i := n;
        Continue;
      end;
    end
    else if (ch = '*') or (ch = '_') then
    begin
      i := ParseEmphDelim(i);
      Continue;
    end
    else if ch = '!' then
    begin
      if not FNoLinks then
      begin
        n := ParseLinkOrImage(i, True);
        if n > 0 then
        begin
          i := n;
          Continue;
        end;
      end;
    end
    else if ch = '[' then
    begin
      if not FNoLinks then
      begin
        n := ParseLinkOrImage(i, False);
        if n > 0 then
        begin
          i := n;
          Continue;
        end;
      end;
    end
    else if ch = #10 then
    begin
      { final spaces/tabs are stripped; 2+ of them make a hard break } 
      trail := FBufLen;
      while (trail > 0) and IsBlankChar(FBufP[trail - 1]) do Dec(trail);
      if (FBufLen - trail) >= 2 then
      begin
        FBufLen := trail;
        FlushText;
        AppendInline(FRoot, NewInline(itHardBreak, ''));
      end
      else
      begin
        FBufLen := trail;
        FlushText;
        AppendInline(FRoot, NewInline(itNewline, ''));
      end;
      Inc(i);
      { leading spaces/tabs of the next line are not content (cmark
        handle_newline -> skip_spaces) } 
      while (i <= FSourceLen) and IsBlankChar(FSourceP[(i) - 1]) do Inc(i);
      Continue;
    end;
    BufAppendChar(ch);
    Inc(i);
  end;
  { strip trailing spaces/tabs from the final line } 
  while (FBufLen > 0) and IsBlankChar(FBufP[FBufLen - 1]) do
    Dec(FBufLen);
  FlushText;
end;

function TInlineParser.Parse: PInline;
begin
  Scan;
  ProcessEmphasis;
  Result := FRoot;
end;

{ Return the parsed root and detach it so Destroy won't free it. The caller
  takes ownership (stored in a block's inlines, freed by FreeBlock). } 
function TInlineParser.DetachRoot: PInline;
begin
  Result := FRoot;
  FRoot := Nil;
end;

function ParseInlineString(const S: string; ARefs: PLinkRef;
  ARefLabels: PSlice; ARefCount: Integer): PInline;
var
  p: PInlineParser;
begin
  New(p, Create(S, ARefs, ARefLabels, ARefCount));
  try
    p^.Parse;
    Result := p^.DetachRoot;
  finally
    Dispose(p);
  end;
end;

end.
