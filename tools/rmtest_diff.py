#!/usr/bin/env python3
"""Differential gate for the row-map engine (RM* + the caret-cache/RMFastInsert
region).

Extracts those blocks VERBATIM from two revisions of dos/markit.pas, wraps each
in the same native harness shell, runs identical document fixtures through
identical deterministic edit scripts, and diffs the full row-map state after
every operation. Exit 0 = byte-identical behaviour; anything else is a real
behaviour change in the tested space. The shell's InsChar mirrors the real
insert path (ApplySplice splice -> RMFastInsert trial -> RMLineChanged ->
DocRev -> caret re-key), and the script opens with a deterministic tail-append
phase -- the fresh-doc shape the tail fast path exists for. -dVERIFY adds the
incremental-vs-full-rebuild self-check plus the RowChunk freshness check.

Usage: python3 tools/rmtest_diff.py [oldsrc] [newsrc]
  Defaults: oldsrc = `git show HEAD:dos/markit.pas`, newsrc = the working tree
  (once a change is committed, pass the old revision explicitly).
Bench mode: compile a generated shell with `-dBENCH [-dBENCHDOS] [-dOLDSIG]`
  (BENCHDOS = BDA-tick timer, target only) and run against SAMPLE4K.MD; it
  types 4x40-char sessions (warmup + 3 timed) and writes BENCH.OUT.
House rule this serves: "Extend the differential corpus BEFORE refactoring.
Surviving is NOT passing." (rules.md validation bar)
"""
import os, re, subprocess, sys, tempfile

# Units Stage 2 extracted out of markit.pas. Every one is a candidate home for a
# marker the harness slices on, so a revision's source is a SET of files, not one
# file -- which is how a slice stays honest after a subsystem moves out.
UNITS = ("mdrowmap", "mdspanstore", "mdtext", "mdos")


def impl_half(unit_src):
    """A unit's implementation half, without `implementation` or `end.`.

    The harness is a program: an interface section would leak unit syntax into it
    and let a start marker match a prototype instead of the routine body.
    """
    lines = unit_src.split("\n")
    try:
        i = lines.index("implementation") + 1
    except ValueError:
        return ""
    return "\n".join(l for l in lines[i:] if l != "end.")


def read_units(markit_src_path=None, git_rev=None):
    """The extracted units beside a markit.pas -- on disk, or in a git revision.

    A snapshot on disk is read from ITS OWN directory and nowhere else. Falling
    back to the repo's current dos/ would mix two revisions into one arm and give a
    differential that proves nothing; a lone pre-split markit.pas simply fails the
    marker lookup, and the message names the marker to copy the rest of dos/ in.
    So: snapshot the whole dos/ directory, or compare against a git revision.
    """
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = {}
    for name in UNITS:
        if markit_src_path:
            p = os.path.join(os.path.dirname(os.path.abspath(markit_src_path)), name + ".pas")
            if os.path.exists(p):
                out[name] = (open(p, encoding="utf-8", errors="replace").read(),
                             os.path.dirname(os.path.abspath(markit_src_path)))
        elif git_rev:
            r = subprocess.run(["git", "-C", repo, "show", "%s:dos/%s.pas" % (git_rev, name)],
                               capture_output=True)
            if r.returncode == 0:
                out[name] = (r.stdout.decode("utf-8", "replace"), "%s:dos" % git_rev)
    return out


def arm_files(markit_src, units):
    """[(file name, sliceable text)] for one revision: markit.pas + each unit's half."""
    files = [("markit.pas", markit_src)]
    for name in UNITS:
        if name in units:
            half = impl_half(units[name][0])
            if half:
                files.append((name + ".pas", half))
    return files


unit_origin = {}


def slice_src(files, start, end):
    """The region between two markers, from the ONE file that starts it.

    Slicing per file rather than over one concatenated blob is what keeps a region
    inside a single file: if a start marker's file does not also hold its end
    marker, the region straddles a split and this says so and stops. Concatenating
    instead would slice the code in between and compile something that is not the
    row map.
    """
    hits = [(n, s) for n, s in files if start in s]
    if not hits:
        sys.exit("no source file holds the marker %r" % start[:48])
    if len(hits) > 1:
        sys.exit("marker %r is in %s -- refusing to guess which one" %
                 (start[:48], ", ".join(n for n, _ in hits)))
    name, s = hits[0]
    i = s.index(start)
    j = s.find(end, i)
    if j < 0:
        sys.exit("marker %r is not in %s after %r -- the region crosses a file "
                 "boundary and the harness cannot slice it" % (end[:48], name, start[:48]))
    unit_origin[start[:32]] = name
    return s[i:j]


def has_marker(files, marker):
    """Whether any file in the revision holds a marker (an optional region)."""
    return any(marker in s for _, s in files)


HELP_A = ("function IsCont(b: Byte): Boolean;", "{ Decode the UTF-8 sequence")
HELP_B = ("{ Cells a TAB occupies", "{ Byte position of the character")
RM_START = "function RMWrapWidth: Integer;"
RM_END = "{ Map a paragraph-relative merged offset"
GLOBALS_START = "{ Lazy tail guard"   # present only in the checkpoint/park version
# The caret-cache + RMFastInsert region (added 2026-12-23: the tail-append
# fast path lives here, and the old RM-only slice never covered it).
FAST_START = "{ The caret's display row and in-row column, cached per"
FAST_END = "{ Wrap on: the view moves in display-row units"

SHELL = r"""
{$mode objfpc}{$H+}
program rm_test;
uses mdspan;   { TSpan / TFenceState, for the span-store globals below }
{$IFDEF BENCHDOS}
{$M $2000,$0}
function NowT: LongInt;
begin
  NowT := LongInt(PWord(Ptr($0040, $006C))^);   { BDA timer tick, 18.2 Hz }
end;
{$ELSE}
function NowT: LongInt;
begin
  NowT := 0;
end;
{$ENDIF}
const
  EDIT_LEFT = 2;
  EDIT_RIGHT = 79;
  RM_CHUNK = 16;
var
  Lines: array of string;
  LineCol: array of LongInt;
  RowStartCol: array of LongInt;
  RowCnt: array of Word;
  RowChunk: array of LongInt;
  RowTotal: LongInt;
  ParaStartLine: array of Word;
  LineDirty: array of Boolean;
  TabStop: Word = 8;
  WrapOn: Boolean = True;
  SelOn: Boolean = False;
  Seed: Int64 = 12345;
  { cursor + revision state the FAST slice reads (declared far earlier in the
    real unit; the harness owns them because no slice declares them) }
  DocRev: LongInt = 0;
  CurLine: Integer = 0;
  CurCol: Integer = 0;
  { The span store and fence cache: declared in the shared state unit, which the
    harness cannot use (it carries the $B800/$B000 video buffers). SyncLineArrays
    -- which every shape-change path calls -- touches all seven, so the harness
    must declare the four it does not otherwise see. Keep these in step with
    mdstate.pas: a mismatch is a compile error or a false differential, never a
    warning. }
  LineSpans: array of array of TSpan;
  SpanStale: array of Boolean;
  FenceCache: array of TFenceState;
  FenceW: Integer = 0;

procedure MarkAllDirty; forward;

//@TEXTVARS@
//@UNITDECL@
//@HELP_A@
//@HELP_B@
//@GLOBALS@
//@RM@
//@FAST@

procedure MarkAllDirty;
begin
  SetLength(LineDirty, Length(Lines));
end;

procedure MarkFromDirty(i: Integer);
begin
  SetLength(LineDirty, Length(Lines));
end;

{$IFDEF OLDSIG}
procedure EditLine(i, p: Integer);
begin
  RMLineChanged(i);
end;
{$ELSE}
procedure EditLine(i, p: Integer);
begin
  {$IFDEF TRACE}
  WriteLn('EL ', i, ',', p, ' pre-valid=', Ord(CkValid), ' pre-para=', CkPara,
          ' pre-ck=', CkK, ',', CkP);
  {$ENDIF}
  RMLineChanged(i, p);
  {$IFDEF TRACE}
  WriteLn('   post-resume=', Ord(CkResume), ' post-valid=', Ord(CkValid),
          ' post-ck=', CkK, ',', CkP);
  {$ENDIF}
end;
{$ENDIF}

procedure ResizeDirty;
begin
  SetLength(LineDirty, Length(Lines));
end;

procedure InsChar(li, col: Integer; const s: string);   { mirrors InsertChar + ApplySplice's insert path }
var nOld: Integer;
  p: PChar;
begin
  if li > High(Lines) then li := High(Lines);
  if col > Length(Lines[li]) then col := Length(Lines[li]);
  CurLine := li;
  CurCol := col;
  if (Length(s) = 1) and (s[1] = #9) and (li <= High(LineFact)) then
    LineFact[li] := 2;   { InsertChar's tab preset: LineW keeps the OLD width }
  { the in-place splice, exactly as ApplySplice does it }
  nOld := Length(Lines[li]);
  SetLength(Lines[li], nOld + Length(s));
  p := PChar(Lines[li]);
  if col < nOld then Move(p[col], p[col + Length(s)], nOld - col);
  Move(s[1], p[col], Length(s));
  EditHadTab := False;   { an insert removes no tab }
  if WrapOn then
  begin
    if (Length(s) = 1) and (s[1] <> #9) then
    begin
      if not RMFastInsert(li, col, 1) then EditLine(li, col + 1);
    end
    else
      EditLine(li, col + 1);
  end;
  Inc(DocRev);
  LineDirty[li] := True;
  Inc(CurCol, Length(s));
  if FastPatchRow >= 0 then
  begin
    { InsertChar's O(1) caret-cache re-key on a fast hit }
    CaretRev := DocRev;
    CaretLine := CurLine;
    CaretCol := CurCol;
    CaretTab := TabStop;
    Inc(CaretVCache);
    Inc(CaretColInRow);
  end;
  FastPatchRow := -1;
  ResizeDirty;
end;

procedure DelChars(li, col, n: Integer);   { mirrors the delete primitives }
var delW: Integer; hasSpace: Boolean; di: Integer; db: Byte;
begin
  if li > High(Lines) then li := High(Lines);
  if col > Length(Lines[li]) then col := Length(Lines[li]);
  if col + n > Length(Lines[li]) then n := Length(Lines[li]) - col;
  if n <= 0 then Exit;
  EditHadTab := RangeHasTab(Lines[li], col + 1, col + n);   { ApplySplice's guard input }
  { ApplySplice's pre-splice pure-delete scan }
  delW := 0; hasSpace := False;
  for di := col + 1 to col + n do
  begin
    db := Ord(Lines[li][di]);
    if not IsCont(db) then Inc(delW);
    if db = 32 then hasSpace := True;
  end;
  Lines[li] := Copy(Lines[li], 1, col) + Copy(Lines[li], col + n + 1, MaxInt);
  ResizeDirty;
  Inc(DocRev);
  //@DELWALK@
end;

procedure SplitAt(li, col: Integer);   { mirrors Enter -> RMSplit }
var tail: string;
begin
  if li > High(Lines) then li := High(Lines);
  if col > Length(Lines[li]) then col := Length(Lines[li]);
  tail := Copy(Lines[li], col + 1, MaxInt);
  Lines[li] := Copy(Lines[li], 1, col);
  Insert('', Lines, li + 1);
  Lines[li + 1] := tail;
  ResizeDirty;
  Inc(DocRev);
  //@SYNCINS@
  RMSplit(li);
end;

procedure JoinWith(li: Integer);   { mirrors line-delete -> RMJoin }
begin
  if li >= High(Lines) then Exit;
  Lines[li] := Lines[li] + Lines[li + 1];
  Delete(Lines, li + 1, 1);
  ResizeDirty;
  Inc(DocRev);
  //@SYNCSYNC@
  RMJoin(li);
end;

procedure BlankLine(li: Integer);   { empty a line: the RMStructOk fallback path }
begin
  if li > High(Lines) then li := High(Lines);
  Lines[li] := '';
  ResizeDirty;
  Inc(DocRev);
  EditLine(li, 1);
end;

{$IFDEF VERIFY}
{ Diagnostic: RowChunk must equal the prefix sums of RowCnt after every op. }
procedure CheckCourse(op: Integer);
var
  i, c: Integer;
  r: LongInt;
begin
  r := 0;
  for i := 0 to High(RowCnt) do
  begin
    if (i mod RM_CHUNK) = 0 then
    begin
      c := i div RM_CHUNK;
      if (c <= High(RowChunk)) and (RowChunk[c] <> r) then
      begin
        WriteLn('COURSE STALE op ', op, ' chunk ', c, ' have ', RowChunk[c], ' want ', r);
        Halt(2);
      end;
    end;
    Inc(r, RowCnt[i]);
  end;
end;

{ Diagnostic: after each op, rebuild the whole map from scratch and compare
  every array against the incrementally maintained state. Checkpoint globals
  are saved and restored so the incremental path stays under test. }
procedure Verify(op: Integer);
var
  i: Integer;
  {$IFDEF HASCK}
  sValid: Boolean; sPara, sWK, sWP, sLbK, sLbP: Integer;
  sV, sRS, sLB, sRow: LongInt; sOn, sRes: Boolean;
  {$ENDIF}
  rc0: array of Word; rsc0: array of LongInt; lc0: array of LongInt;
  ps0: array of Word; rch0: array of LongInt; rt0: LongInt;
begin
  CheckCourse(op);   { before the rebuild can mask staleness }
  {$IFDEF HASCK}
  sValid := CkValid; sPara := CkPara; sWK := CkWantK; sWP := CkWantP;
  sV := CkV; sRS := CkRowStart; sLB := CkLastBreak; sRow := CkRow;
  sLbK := CkLbK; sLbP := CkLbP; sOn := CkOn; sRes := CkResume;
  {$ENDIF}
  SetLength(rc0, Length(RowCnt)); if Length(RowCnt) > 0 then Move(RowCnt[0], rc0[0], Length(RowCnt) * SizeOf(Word));
  SetLength(rsc0, Length(RowStartCol)); if Length(RowStartCol) > 0 then Move(RowStartCol[0], rsc0[0], Length(RowStartCol) * SizeOf(LongInt));
  SetLength(lc0, Length(LineCol)); if Length(LineCol) > 0 then Move(LineCol[0], lc0[0], Length(LineCol) * SizeOf(LongInt));
  SetLength(ps0, Length(ParaStartLine)); if Length(ParaStartLine) > 0 then Move(ParaStartLine[0], ps0[0], Length(ParaStartLine) * SizeOf(Word));
  SetLength(rch0, Length(RowChunk)); if Length(RowChunk) > 0 then Move(RowChunk[0], rch0[0], Length(RowChunk) * SizeOf(LongInt));
  rt0 := RowTotal;
  RMRebuild;
  if RowTotal <> rt0 then
  begin
    WriteLn('VERIFY FAIL op ', op, ' RowTotal ', RowTotal, ' vs ', rt0);
    WriteLn('  pre  RSC(', Length(rsc0), ')');
    for i := 0 to High(rsc0) do Write(rsc0[i], ' ');
    WriteLn;
    WriteLn('  post RSC(', Length(RowStartCol), ')');
    for i := 0 to High(RowStartCol) do Write(RowStartCol[i], ' ');
    WriteLn;
    Write('  pre  RC '); for i := 0 to High(rc0) do Write(rc0[i], ' ');
    WriteLn;
    Write('  post RC '); for i := 0 to High(RowCnt) do Write(RowCnt[i], ' ');
    WriteLn;
    Halt(1);
  end;
  if Length(RowCnt) <> Length(rc0) then begin WriteLn('VERIFY FAIL op ', op, ' RowCnt len'); Halt(1); end;
  for i := 0 to High(rc0) do
    if RowCnt[i] <> rc0[i] then begin WriteLn('VERIFY FAIL op ', op, ' RowCnt[', i, '] ', RowCnt[i], ' vs ', rc0[i]); Halt(1); end;
  if Length(RowStartCol) <> Length(rsc0) then begin WriteLn('VERIFY FAIL op ', op, ' RowStartCol len ', Length(RowStartCol), ' vs ', Length(rsc0)); Halt(1); end;
  for i := 0 to High(rsc0) do
    if RowStartCol[i] <> rsc0[i] then begin WriteLn('VERIFY FAIL op ', op, ' RowStartCol[', i, '] ', RowStartCol[i], ' vs ', rsc0[i]); Halt(1); end;
  for i := 0 to High(lc0) do
    if LineCol[i] <> lc0[i] then begin WriteLn('VERIFY FAIL op ', op, ' LineCol[', i, ']'); Halt(1); end;
  for i := 0 to High(ps0) do
    if ParaStartLine[i] <> ps0[i] then begin WriteLn('VERIFY FAIL op ', op, ' ParaStartLine[', i, ']'); Halt(1); end;
  for i := 0 to High(rch0) do
    if RowChunk[i] <> rch0[i] then begin WriteLn('VERIFY FAIL op ', op, ' RowChunk[', i, '] ', RowChunk[i], ' vs ', rch0[i]); Halt(1); end;
  {$IFDEF HASCK}
  CkValid := sValid; CkPara := sPara; CkWantK := sWK; CkWantP := sWP;
  CkV := sV; CkRowStart := sRS; CkLastBreak := sLB; CkRow := sRow;
  CkLbK := sLbK; CkLbP := sLbP; CkOn := sOn; CkResume := sRes;
  {$ENDIF}
end;
{$ENDIF}

procedure Dump(op: Integer);
var i: Integer;
begin
  WriteLn('OP ', op);
  Write('LN ');
  for i := 0 to High(Lines) do Write('[', Lines[i], ']');
  WriteLn;
  Write('LC '); for i := 0 to High(LineCol) do Write(LineCol[i], ' '); WriteLn;
  Write('RC '); for i := 0 to High(RowCnt) do Write(RowCnt[i], ' '); WriteLn;
  Write('RSC(', Length(RowStartCol), ') ');
  for i := 0 to High(RowStartCol) do Write(RowStartCol[i], ' ');
  WriteLn;
  Write('RT ', RowTotal, ' PS ');
  for i := 0 to High(ParaStartLine) do Write(ParaStartLine[i], ' ');
  WriteLn;
  Write('RCH '); for i := 0 to High(RowChunk) do Write(RowChunk[i], ' '); WriteLn;
  Write('LW '); for i := 0 to High(LineW) do Write(LineW[i], ' '); WriteLn;
  Write('LF '); for i := 0 to High(LineFact) do Write(LineFact[i], ' '); WriteLn;
  {$IFDEF VERIFY}
  Write('RCF '); for i := 0 to High(RowCnt) do Write(RowCnt[i], ' '); WriteLn;
  {$ENDIF}
end;

function Rnd(m: Integer): Integer;
begin
  Seed := (Seed * 1103515245 + 12345) mod 2147483647;
  Result := Seed mod m;
end;

procedure RunScript;
var op, li, col, col2, n, w, k, q: Integer;
begin
  { Deterministic prefix -- the RMFastInsert tail-append shapes: append down a
    line past the wrap width (accepts, then capacity declines), Enter-mint a
    new line and keep appending (the fresh-doc successive-line shape), then
    append on an already-wrapped long line and on the tab line. }
  op := 0;
  li := 0;
  for q := 1 to 3 do
  begin
    for k := 1 to 30 do
    begin
      Inc(op);
      WriteLn('DEC ', op, ' n=100 li=', li, ' c=', Length(Lines[li]));
      InsChar(li, Length(Lines[li]), 'd');
      Dump(op);
      {$IFDEF VERIFY}
      Verify(op);
      {$ENDIF}
    end;
    Inc(op);
    WriteLn('DEC ', op, ' n=101 li=', li);
    SplitAt(li, Length(Lines[li]));
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$ENDIF}
    Inc(li);
  end;
  k := -1;
  for q := 0 to High(Lines) do
    if (Length(Lines[q]) >= 100) and (pos(#9, Lines[q]) = 0) then begin k := q; Break; end;
  if k >= 0 then
    for q := 1 to 12 do
    begin
      Inc(op);
      WriteLn('DEC ', op, ' n=102 li=', k);
      InsChar(k, Length(Lines[k]), 'e');
      Dump(op);
      {$IFDEF VERIFY}
      Verify(op);
      {$ENDIF}
    end;
  k := -1;
  for q := 0 to High(Lines) do
    if pos(#9, Lines[q]) > 0 then begin k := q; Break; end;
  if k >= 0 then
    for q := 1 to 6 do
    begin
      Inc(op);
      WriteLn('DEC ', op, ' n=103 li=', k);
      InsChar(k, Length(Lines[k]), 't');
      Dump(op);
      {$IFDEF VERIFY}
      Verify(op);
      {$ENDIF}
    end;
  { Deterministic tail-delete shapes for the delete fast path: a backspace
    burst down a wrapped line (accepts, then the row-give-back decline as the
    width crosses each boundary downward), then word-span, whole-multibyte-char
    and across-a-space tail deletes (the checkpoint pending-break drop), then
    the tab line: a tab-free span on a has-tab line (accept shape) and a span
    containing the tab itself (decline). }
  k := -1;
  for q := 0 to High(Lines) do
    if (Length(Lines[q]) >= 100) and (pos(#9, Lines[q]) = 0) then begin k := q; Break; end;
  if k >= 0 then
  begin
    for q := 1 to 40 do
    begin
      if Length(Lines[k]) = 0 then Break;
      Inc(op);
      WriteLn('DEC ', op, ' n=200 burst li=', k, ' c=', Length(Lines[k]) - 1);
      DelChars(k, Length(Lines[k]) - 1, 1);
      Dump(op);
      {$IFDEF VERIFY}
      Verify(op);
      {$ENDIF}
    end;
    for q := 1 to 30 do InsChar(k, Length(Lines[k]), 'w');
    Inc(op);
    WriteLn('DEC ', op, ' n=201 word li=', k);
    DelChars(k, Length(Lines[k]) - 6, 6);
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$ENDIF}
    InsChar(k, Length(Lines[k]), #$C3#$A9);
    Inc(op);
    WriteLn('DEC ', op, ' n=202 mbc li=', k);
    DelChars(k, Length(Lines[k]) - 2, 2);
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$ENDIF}
    InsChar(k, Length(Lines[k]), ' ');
    InsChar(k, Length(Lines[k]), 'z');
    InsChar(k, Length(Lines[k]), ' ');
    Inc(op);
    WriteLn('DEC ', op, ' n=203 spaces li=', k);
    DelChars(k, Length(Lines[k]) - 3, 3);
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$ENDIF}
  end;
  k := -1;
  for q := 0 to High(Lines) do
    if pos(#9, Lines[q]) > 0 then begin k := q; Break; end;
  if k >= 0 then
  begin
    for q := 1 to 4 do InsChar(k, Length(Lines[k]), 't');
    Inc(op);
    WriteLn('DEC ', op, ' n=204 tabline li=', k);
    DelChars(k, Length(Lines[k]) - 2, 2);
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$ENDIF}
    col := pos(#9, Lines[k]);
    if col > 1 then
    begin
      Inc(op);
      WriteLn('DEC ', op, ' n=205 tabspan li=', k, ' c=', col - 1);
      DelChars(k, col - 1, 2);
      Dump(op);
      {$IFDEF VERIFY}
      Verify(op);
      {$ENDIF}
    end;
  end;
  for op := 1 to 1500 do
  begin
    w := Length(Lines);
    if w = 0 then Exit;
    n := Rnd(100);
    li := Rnd(w);
    col := Rnd(100);
    col2 := Rnd(20);
    WriteLn('DEC ', op, ' n=', n, ' li=', li, ' c=', col, ' c2=', col2);
    case n of
      0..39:  InsChar(li, col mod (Length(Lines[li]) + 2), 'd');
      40..49: InsChar(li, 0, 'q');
      50..59: DelChars(li, col mod (Length(Lines[li]) + 1), 1 + col2 mod 3);
      60..63: SplitAt(li, col mod (Length(Lines[li]) + 1));
      64..66: if w > 1 then JoinWith(col mod w) else RMRebuild;
      67:     RMRebuild;
      68..70: InsChar(li, col mod (Length(Lines[li]) + 2), #9);
      71..74: InsChar(li, col mod (Length(Lines[li]) + 2), #$C3#$A9);
      75..79: begin
                { wrap-edge stress: find a line at/over 70 cols, insert near col 78 }
                k := -1;
                for li := 0 to High(Lines) do
                  if Length(Lines[li]) >= 70 then begin k := li; Break; end;
                if k >= 0 then InsChar(k, 74 + col2 mod 9, 'x')
                else InsChar(li, col mod (Length(Lines[li]) + 2), 'x');
              end;
      80..84: BlankLine(li);
      85..89: InsChar(li, col mod (Length(Lines[li]) + 2), ' ');
      90..93: DelChars(li, 0, Length(Lines[li]));   { wipe a line whole }
      94..99: InsChar(li, col mod (Length(Lines[li]) + 2), 'W');
    end;
    Dump(op);
    {$IFDEF VERIFY}
    Verify(op);
    {$IFDEF HASCK}
    WriteLn('CK  valid=', Ord(CkValid), ' para=', CkPara, ' want=', CkWantK, ',', CkWantP,
            ' st=(', CkV, ',', CkRowStart, ',', CkLastBreak, ',', CkRow, ',', CkLbK, ',', CkLbP, ')');
    WriteLn('PK  tail=', RmParkTail, ' guard=', RmParkGuard, ' off=', RmParkOffset, ' done=', Ord(RmParkDone),
            ' RT=', RowTotal, ' RSClen=', Length(RowStartCol));
    {$ENDIF}
    {$ENDIF}
  end;
end;

procedure LoadDoc(const path: string);
var
  f: text; s: string;
begin
  SetLength(Lines, 0);
  Assign(f, path); Reset(f);
  try
    while not Eof(f) do
    begin
      ReadLn(f, s);
      if (Length(s) > 0) and (Ord(s[Length(s)]) = 13) then
        Delete(s, Length(s), 1);
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := s;
    end;
  finally
    Close(f);
  end;
  if Length(Lines) = 0 then
  begin
    SetLength(Lines, 1);
    Lines[0] := '';
  end;
end;

{ Bench mode (BENCH): consecutive-typing sessions, timed. R0 is warmup. }
{$IFDEF BENCH}
procedure TypeRun(li, n: Integer);
var i: Integer;
begin
  for i := 1 to n do InsChar(li, Length(Lines[li]), 'd');
end;

function ParaLineNear(target: Integer): Integer;
var p: Integer;
begin
  Result := 0;
  for p := 0 to High(ParaStartLine) do
    if ParaStartLine[p] <= target then Result := ParaStartLine[p]
    else Break;
end;

procedure RunBench;
var f: text;
  rnd, sess, li, t0, t1, tot: LongInt;
begin
  Assign(f, 'BENCH.OUT');
  Rewrite(f);
  for rnd := 0 to 3 do
  begin
    tot := 0;
    for sess := 0 to 2 do
    begin
      if sess = 0 then li := High(Lines)
      else if sess = 1 then li := ParaLineNear(40)
      else li := 0;
      t0 := NowT;
      TypeRun(li, 40);
      t1 := NowT;
      WriteLn(f, 'R', rnd, ' S', sess, ' L', li, ' ticks=', t1 - t0);
      Inc(tot, t1 - t0);
    end;
    WriteLn(f, 'R', rnd, ' TOTAL ticks=', tot);
  end;
  Close(f);
  WriteLn('BENCH DONE');
end;
{$ENDIF}

{ Split bench (SPLITBENCH): the phase-5 Enter/Backspace-join path, timed.
  Two sessions on the longest doc line: a mid-line split (interior Enter --
  no new paragraph starts) and a column-0 split (blank head + text tail --
  mints new paragraph starts). Each rep: SplitAt (TIMED) then JoinWith
  (untimed) to restore the doc, so every rep runs from the same state. }
{$IFDEF SPLITBENCH}
procedure SplitRep(li, col, n: LongInt; var tot: LongInt);
var i: LongInt; t0, t1: LongInt;
begin
  for i := 1 to n do
  begin
    t0 := NowT;
    SplitAt(li, col);
    t1 := NowT;
    Inc(tot, t1 - t0);
    JoinWith(li);
  end;
end;

procedure RunSplitBench;
var f: text;
    rnd, li, col, tot: LongInt;
begin
  Assign(f, 'SPLITB.OUT');
  Rewrite(f);
  li := 0;
  for tot := 1 to Length(Lines) div 2 do
    if Length(Lines[tot]) > Length(Lines[li]) then li := tot;
  col := Length(Lines[li]) div 2;
  for rnd := 0 to 2 do
  begin
    tot := 0; SplitRep(li, col, 3, tot);          { warmup }
    WriteLn(f, 'R', rnd, ' MID  L', li, ' C', col, ' ticks=', tot);
    tot := 0; SplitRep(li, 0, 3, tot);            { warmup }
    WriteLn(f, 'R', rnd, ' COL0 L', li, ' ticks=', tot);
    tot := 0; SplitRep(li, col, 10, tot);
    WriteLn(f, 'R', rnd, ' MID10 L', li, ' C', col, ' ticks=', tot);
    tot := 0; SplitRep(li, 0, 10, tot);
    WriteLn(f, 'R', rnd, ' COL010 L', li, ' ticks=', tot);
  end;
  Close(f);
  WriteLn('SPLITBENCH DONE');
end;
{$ENDIF}

begin
{$IFDEF BENCH}
  LoadDoc('SAMPLE4K.MD');
{$ELSE}
  LoadDoc(ParamStr(1));
{$ENDIF}
  ResizeDirty;
  RMRebuild;
{$IFDEF SPLITBENCH}
  RunSplitBench;
{$ELSE}
{$IFDEF BENCH}
  RunBench;
{$ELSE}
  Dump(0);
  RunScript;
{$ENDIF}
{$ENDIF}
end.
"""

# Globals and forwards that used to sit INSIDE the sliced ranges of markit.pas and
# moved to a unit's INTERFACE -- which this harness can never include, because it is
# a program and an interface prototype would match a start marker instead of the
# routine body. Each entry is (name, declaration); one is emitted only when the
# sliced pieces mention the name without declaring it, so a pre-split revision, whose
# slices still carry all of this, compiles with an empty block and is unchanged.
UNIT_DECL = [
    ("LineW", "  LineW: array of Integer;"),
    ("LineFact", "  LineFact: array of Byte;"),
    ("EditHadTab", "  EditHadTab: Boolean = False;"),
    ("RMRowLo", "  RMRowLo: LongInt = -1;"),
    ("RMRowHi", "  RMRowHi: LongInt = -1;"),
    ("CaretRev", "  CaretRev: LongInt = -1;"),
    ("CaretLine", "  CaretLine: Integer;"),
    ("CaretCol", "  CaretCol: Integer;"),
    ("CaretTab", "  CaretTab: Word;"),
    ("CaretRowCache", "  CaretRowCache: LongInt;"),
    ("CaretColInRow", "  CaretColInRow: Integer;"),
    ("CaretVCache", "  CaretVCache: Integer;"),
    ("FastPatchRow", "  FastPatchRow: Integer = -1;"),
    ("ParaOf", "function ParaOf(i: Integer): Integer; forward;"),
    ("ParaOfRow", "function ParaOfRow(r: LongInt): Integer; forward;"),
    ("RMLineStart", "function RMLineStart(i: Integer): LongInt; forward;"),
    ("RMLineAt", "function RMLineAt(row: LongInt): Integer; forward;"),
]


DECL_LINE = re.compile(
    r"^  ([A-Za-z_][A-Za-z0-9_]*(?:\s*,\s*[A-Za-z_][A-Za-z0-9_]*)*)\s*:(?!=)")


def declares(pieces, name):
    """Whether the pieces declare `name`, alone or in a `A, B: Integer;` list.

    Two traps, both silent: `RMRowLo := r` is an assignment and must not read as a
    declaration (hence `(?!=)`), while `CaretLine, CaretCol: Integer;` IS one and
    must not be missed -- missing it makes the harness emit a second declaration and
    the compiler says `Duplicate identifier` on the arm that needs nothing.
    """
    for line in pieces.split("\n"):
        m = DECL_LINE.match(line)
        if m and name in [p.strip() for p in m.group(1).split(",")]:
            return True
    return False


def needs_forward(pieces, name):
    """Whether the assembled block needs a forward for a routine it defines.

    The file's declared-before-used chain was held by `forward` lines that sat inside
    the sliced range; when a name is exported, that forward is deleted (the unit
    interface already declares it) and the harness, which slices only the
    implementation, loses it -- so a routine used at the top of the block and defined
    at the bottom stops compiling. Emit one only when the block really defines the
    name and really uses it first: a forward with no body in the block is an error,
    and a second forward for one the block still carries is a duplicate.
    """
    body = re.search(r"^(procedure|function)\s+" + name + r"\b", pieces, re.M)
    if not body:
        return False
    if re.search(r"^(procedure|function)\s+" + name + r"\b;?.*\bforward;", pieces, re.M):
        return False
    use = re.search(r"\b" + name + r"\b", pieces)
    return bool(use) and use.start() < body.start()


def missing_decls(pieces):
    """The UNIT_DECL lines the sliced pieces need but no longer carry."""
    out = []
    for name, decl in UNIT_DECL:
        if decl.startswith("  "):
            if re.search(r"\b" + name + r"\b", pieces) and not declares(pieces, name):
                out.append(decl)
        elif needs_forward(pieces, name):
            out.append(decl)
    return out


def build_shell(rm_block, globals_block, help_a, help_b, fast_block):
    s = SHELL
    s = s.replace("//@HELP_A@", help_a)
    s = s.replace("//@HELP_B@", help_b)
    # Since the mdtext split the text helpers live in dos/mdtext.pas, and its
    # VColsLastTab memo declaration sits in that unit's interface -- outside the
    # TabWidth..ByteAtCol span this harness slices. VCols writes it and the RM
    # code reads it, so declare it here whenever no slice carried it (older
    # revisions declare it inside the HELP_B span and need nothing).
    pieces = rm_block + globals_block + help_a + help_b + fast_block
    need_memo = "VColsLastTab" in pieces and "VColsLastTab:" not in pieces
    s = s.replace("//@TEXTVARS@",
                  "var\n  VColsLastTab: Integer = -1;\n" if need_memo else "")
    need_unit = missing_decls(pieces)
    s = s.replace("//@UNITDECL@",
                  ("{ Supplied by the harness: declared in a unit interface since the "
                   "split, and no slice carries them. }\nvar\n" + "\n".join(
                       d for d in need_unit if d.startswith("  ")) + "\n"
                  + "\n".join(d for d in need_unit if not d.startswith("  ")) + "\n")
                  if need_unit else "")
    s = s.replace("//@GLOBALS@", globals_block)
    s = s.replace("//@RM@", rm_block)
    s = s.replace("//@FAST@", fast_block)
    if "function RMFastDelete" in fast_block:
        # provedDelW revisions: the real ApplySplice hands the walked span
        # width to RMLineChanged for pure deletes; mirror that call shape.
        call = ("RMLineChanged(li, col + 1, 0, delW)"
                if "provedDelW" in rm_block else "EditLine(li, col + 1)")
        s = s.replace("//@DELWALK@",
            "if WrapOn and not RMFastDelete(li, col, n, delW, hasSpace)"
            " then " + call + ";")
    else:
        s = s.replace("//@DELWALK@", "EditLine(li, col + 1);")
    # InsertNewline and DeleteLine both resize the per-line arrays before the
    # row-map hook runs; a shell that skips that hands the hook arrays the
    # wrong length and measures a call sequence the app never makes.
    sync = "SyncLineArrays;" if "procedure SyncLineArrays" in s else ""
    s = s.replace("//@SYNCINS@", sync)
    s = s.replace("//@SYNCSYNC@", sync)
    return s

SYNTH = []
SYNTH.append("# Survey notes")
SYNTH.append("")
SYNTH.append("A\tparagraph with a tab and a long unbreakable word: " + "X" * 95 + " end.")
SYNTH.append("second line of the same paragraph, joined by a soft break, with accents: " + "caf\u00e9 " * 12)
SYNTH.append("")
SYNTH.append("")
SYNTH.append("Blank-separated paragraph, exactly 78 characters: " + "p" * (78 - len("Blank-separated paragraph, exactly 78 characters: ")))
SYNTH.append("   ")
SYNTH.append("trailing-space line   ")
SYNTH.append("tab\ton\ttab\toff\tstops\tacross\tthe\twindow\twidth\tboundary\ttest\tline\tend.")
SYNTH.append("short")
SYNTH.append("")
synth_text = "\n".join(SYNTH) + "\n"

def main():
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if "--emit" in sys.argv:
        # python3 tools/rmtest_diff.py --emit <out.pas> [src.markit.pas]
        # Writes the generated harness shell for one source (default: working
        # tree) so bench builds can be compiled by hand with extra defines.
        k = sys.argv.index("--emit")
        out = sys.argv[k + 1]
        mpath = (sys.argv[k + 2] if len(sys.argv) > k + 2
                 else os.path.join(repo, "dos", "markit.pas"))
        src = arm_files(open(mpath, encoding="utf-8", errors="replace").read(),
                        read_units(markit_src_path=mpath))
        rm = slice_src(src, RM_START, RM_END)
        glob = slice_src(src, GLOBALS_START, RM_START) if has_marker(src, GLOBALS_START) else ""
        fast = slice_src(src, FAST_START, FAST_END)
        pas = build_shell(rm, glob, slice_src(src, *HELP_A), slice_src(src, *HELP_B), fast)
        open(out, "w", encoding="utf-8").write(pas)
        print("emitted", out)
        return
    if len(sys.argv) >= 3:
        old_src = arm_files(open(sys.argv[1], "rb").read().decode("utf-8", "replace"),
                            read_units(markit_src_path=sys.argv[1]))
        new_src = arm_files(open(sys.argv[2], "rb").read().decode("utf-8", "replace"),
                            read_units(markit_src_path=sys.argv[2]))
    else:
        old_src = arm_files(
            subprocess.run(["git", "-C", repo, "show", "HEAD:dos/markit.pas"],
                           capture_output=True, check=True).stdout.decode("utf-8", "replace"),
            read_units(git_rev="HEAD"))
        new_src = arm_files(
            open(os.path.join(repo, "dos", "markit.pas"), encoding="utf-8",
                 errors="replace").read(),
            read_units(markit_src_path=os.path.join(repo, "dos", "markit.pas")))
    tmp = tempfile.mkdtemp(prefix="rmtest_")
    docs = {}
    # fixture 1: the real 4 KB sample
    sample = os.path.join(repo, "tools", "testdata", "sample4k.md")
    if os.path.exists(sample):
        docs["sample4k"] = open(sample, encoding="utf-8", errors="replace").read()
    # fixture 2: synthetic edge-case document
    docs["synth"] = synth_text
    failures = 0
    for tag, txt in docs.items():
        dpath = os.path.join(tmp, tag + ".md")
        open(dpath, "w", encoding="utf-8").write(txt)
        outs = {}
        for ver, src, define in (("old", old_src, True), ("new", new_src, False)):
            rm = slice_src(src, RM_START, RM_END)
            glob = ""
            if has_marker(src, GLOBALS_START):
                glob = slice_src(src, GLOBALS_START, RM_START)
            fast = slice_src(src, FAST_START, FAST_END)
            pas = build_shell(rm, glob,
                              slice_src(src, *HELP_A), slice_src(src, *HELP_B), fast)
            ppath = os.path.join(tmp, "rm_%s.pas" % ver)
            opath = os.path.join(tmp, "rm_%s" % ver)
            open(ppath, "w", encoding="utf-8").write(pas)
            cmd = ["fpc", "-O2",
                   # mdspan supplies the span-store types; each variant gets its
                   # own unit dir so one arm can never link the other's units.
                   "-Fu" + os.path.join(repo, "core"),
                   "-FU" + os.path.join(tmp, "units_%s" % ver)]
            os.makedirs(os.path.join(tmp, "units_%s" % ver), exist_ok=True)
            # OLDSIG only applies to revisions whose RMLineChanged still has the
            # 1-arg signature; newer baselines take (i, editP) and would not
            # compile with it. (Phase 5, 2026-12-21: HEAD baselines kept hitting
            # the vestigial define.)
            if define and "procedure RMLineChanged(i: Integer)" in old_src:
                cmd.append("-dOLDSIG")
            cmd += ["-o" + opath, ppath]
            r = subprocess.run(cmd, capture_output=True)
            if r.returncode != 0:
                print("COMPILE FAIL [%s/%s]:" % (tag, ver))
                print(r.stdout.decode()[-3000:])
                failures += 1
                break
            run = subprocess.run([opath, dpath], capture_output=True)
            if run.returncode != 0:
                print("RUN FAIL [%s/%s] rc=%d" % (tag, ver, run.returncode))
                failures += 1
                break
            outs[ver] = run.stdout
        if len(outs) == 2:
            if outs["old"] == outs["new"]:
                print("%-9s IDENTICAL (%d dump bytes/op-run)" % (tag, len(outs["old"])))
            else:
                failures += 1
                print("%-9s *** DIFFERS ***" % tag)
                ol = outs["old"].split(b"\n")
                nl = outs["new"].split(b"\n")
                shown = 0
                for i in range(max(len(ol), len(nl))):
                    a = ol[i] if i < len(ol) else b"<eof>"
                    b = nl[i] if i < len(nl) else b"<eof>"
                    if a != b:
                        print("  line %d:\n    old: %r\n    new: %r" % (i + 1, a[:200], b[:200]))
                        shown += 1
                        if shown >= 5:
                            break
    print("tmpdir:", tmp)
    sys.exit(1 if failures else 0)

if __name__ == "__main__":
    main()