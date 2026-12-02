program memprobe;
{ Phase 0 RAM baseline for the Edit menu: how much heap is actually left, and can
  it hand us ONE contiguous block for an undo tape.

  WHY A REPLICA AND NOT THE APP: sizing the tape needs free RAM and MaxAvail AFTER
  a document is loaded, and MARKIT has no MemAvail readout. This program reproduces
  MARKIT's document model exactly - global `Lines: array of string`, the same
  whole-file-into-one-string read, the same two-pass count-then-SetLength(nlines)
  then per-line Copy split - so the heap shape at measurement time matches. It is a
  replica, not the app: treat the numbers as sizing input with margin, and confirm
  against MARKIT itself before trusting them as the app's figure.

  MaxAvail is the number that decides tape size: the tape is one GetMem, and the
  tiny heap manager plus per-line string allocations (align(L+13,8) each, measured)
  fragment what MemAvail still calls free. So the last section GetMem's candidate
  sizes and reports which actually succeed.

  Writes to C:\MEMLOG.TXT, never the screen: headless DOSBox's CON device dies after
  about a dozen WriteLn lines (harness doc), so a printing probe is not an option.

  Build (container, same model as the app so the heap manager matches):
    ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os -Fu<rtl>/rtl \
      -Fu<rtl>/rtl-console -o/root/p0/MEMPROBE.EXE memprobe.pas
  Run: takes NO parameters - ParamStr came back empty here on both an AUTOEXEC line
  and a typed command line, so it measures a fixed list (SAMPLE.MD, BIG.MD) instead.
  MARKIT's own ParamStr parsing works on target: treat this as a probe/RTL quirk and
  never copy ParamStr into a new probe untested.

  MEASURED 2026-12-02, DOS 3.30 in dosbox-test (cycles mode=modern, real_mode=3000):
    SAMPLE.MD  5,408 B / 129 lines  after split MemAvail=546,080  MaxAvail=546,076
    BIG.MD    32,448 B / 774 lines  after split MemAvail=482,376  MaxAvail=482,372
    GetMem 8K/16K/24K/32K/49K: all OK. Load peak ~= 2x document + ~12 B/line.
    Fragmentation mild: MaxAvail sits within ~4 B of MemAvail after the split.

  ⛔ THESE ARE NOT MARKIT'S NUMBERS - THE REPLICA IS THE WRONG INSTRUMENT FOR RAM.
  MARKIT's own heap was measured in the SAME boot on the SAME box with the /J rig
  (tools/vmprobes/p0journal.patch), with a document loaded:
      SAMPLE.MD  MemAvail=415,448   MaxAvail=410,124
      BIG.MD     MemAvail=378,192   MaxAvail=345,812
  so the replica overstates free RAM by ~131 KB (SAMPLE) to ~168 KB (BIG) - the gap is
  the 158 KB EXE plus ~38 KB DGROUP that this 32 KB probe does not carry. The load SHAPE
  and the per-line overhead below are still good; the free-RAM figure is not. Use the /J
  rig for anything that sizes a buffer.

  ⚠ NEVER PRINT THESE FIGURES WITH IntToStr. dos/markit.pas declares its own
  `IntToStr(n: Integer)` at line 872, and on i8086 `Integer` is 16-BIT SIGNED - so the
  argument truncates at the call boundary and the name shadows the LongInt overload.
  Measured with tools/vmprobes/itest.pas: 415,448 prints as 22,232, 65,536 as 0, and
  32,768 as a lone `-` (the negate overflows, so no digits are produced at all). Use
  JNum in the patch or putdec here - both build the digits by hand.

  Settled by the /J rig: the heap is NOT one 64 KB segment - 12 x 16 KB (196,608 B) held
  at once, and single blocks of 8,192 / 16,384 / 24,576 / 32,767 / 49,152 each succeeded
  with a document loaded. Chaining GetMem to exhaustion is NOT how to find the ceiling:
  that loop killed the probe mid-run with no further line, exactly the "an OOM raise
  cannot be delivered" family - keep such loops BOUNDED and log each block as taken.
  ⛔ THE RIG'S TWO `dos ...` COLUMNS ARE GARBAGE - DO NOT QUOTE THEM. They were written from
  memory instead of from `msdos-programming`, and the DOS 3.3 book says what Function 48H
  returns on failure is the largest available block **in BX**, with AX carrying only the
  error code (7 or 8); the rig read AX and multiplied by 16. Worse, it asked with BX=0, and
  a zero-paragraph request is *satisfiable*, so AX there is a segment address of a block
  the probe allocated and never freed - not a size at all. Same mistake in the `own_block`
  column (Function 4Ah also answers in BX). **No Phase 0 conclusion rests on either
  column** - they rest on MemAvail/MaxAvail and on the GetMem results. A correct version
  must request an impossible size and read **BX**. }
{$M $2000,$0}
{ H+ is NOT optional: without it `string` is a 255-byte ShortString, SetLength on
  a real document's byte count aborts, and every figure this probe prints is
  wrong. The app builds with mode objfpc and H+ enabled; match it or the heap
  shape will not. }
{$mode objfpc}{$H+}

uses Dos;

const
  LOGNAME = 'C:\MEMLOG.TXT';
  HEXD: array[0..15] of Char = '0123456789ABCDEF';

var
  Lines: array of string;          { same shape as the app's document model }
  fname: array[0..15] of Char;
  buf0:  array[0..199] of Char;
  fh: Word;
  blen: Integer;

{ ---------------------------------------------------------------- logging --- }

procedure Wr;
var r: Registers;
begin
  if blen = 0 then Exit;
  FillChar(r, SizeOf(r), 0);
  r.AX := $4000; r.BX := fh; r.CX := blen;
  r.DX := Ofs(buf0); r.DS := Seg(buf0);
  MsDos(r);
  blen := 0;
end;

procedure put(ch: Char);
begin if blen < High(buf0) then begin buf0[blen] := ch; Inc(blen); end; end;

procedure puthex(v: LongInt);
begin put(HEXD[(v shr 12) and $0F]); put(HEXD[(v shr 8) and $0F]);
  put(HEXD[(v shr 4) and $0F]); put(HEXD[v and $0F]); end;

procedure putdec(v: LongInt);
var s: array[0..11] of Char; n: Integer; neg: Boolean;
begin
  n := 0; neg := v < 0;
  if neg then v := -v;
  repeat s[n] := Chr(48 + (v mod 10)); Inc(n); v := v div 10 until v = 0;
  if neg then begin s[n] := '-'; Inc(n); end;
  while n > 0 do begin Dec(n); put(s[n]); end;
end;

procedure puts(const s: string);
var i: Integer;
begin for i := 1 to Length(s) do put(s[i]); end;

procedure eol;
begin put(#13); put(#10); Wr; end;

procedure snap(const tag: string);
begin
  puts(tag);
  puts('  MemAvail='); putdec(MemAvail);
  puts('  MaxAvail='); putdec(MaxAvail);
  eol;
end;

{ ------------------------------------------------------------- the replica --- }

procedure LoadInto(const path: string; var loaded: LongInt);   { var: FPC mode has no out }
var
  f: file;
  data: string;
  buf: PChar;
  n, total, err, i, nlines, li, start: Integer;
begin
  Assign(f, path);
  Reset(f, 1);
  if IOResult <> 0 then begin loaded := -1; Exit; end;
  { Same running-total size test the app uses, and the same heap iobuf: no 4 KB
    global, because a global would sit in DGROUP permanently. }
  data := '';
  GetMem(buf, 4096);
  total := 0;
  repeat
    BlockRead(f, buf^, 4096, n);
    err := IOResult;
    if (err = 0) and (n > 0) then
    begin
      SetLength(data, total + n);
      Move(buf^, data[total+1], n);
      Inc(total, n);
    end;
  until (n = 0) or (err <> 0);
  FreeMem(buf, 4096);
  Close(f);
  IoResult;

  loaded := total;
  nlines := 0; i := 1;
  while i <= Length(data) do
  begin
    if (data[i] = #13) or (data[i] = #10) then
    begin
      Inc(nlines);
      if (data[i] = #13) and (i < Length(data)) and (data[i+1] = #10) then Inc(i, 2)
      else Inc(i);
    end
    else Inc(i);
  end;
  snap('  after read     ');
  puts('  docbytes='); putdec(total); puts('  nlines='); putdec(nlines); eol;

  SetLength(Lines, nlines);
  li := 0; i := 1; start := 1;
  while i <= Length(data) do
  begin
    if (data[i] = #13) or (data[i] = #10) then
    begin
      Lines[li] := Copy(data, start, i - start);
      Inc(li);
      if (data[i] = #13) and (i < Length(data)) and (data[i+1] = #10) then Inc(i, 2)
      else Inc(i);
      start := i;
    end
    else Inc(i);
  end;
  Lines[li] := Copy(data, start, Length(data) - start + 1);
  snap('  after split    ');
  { the app's `data` is a local, so it is released when the load returns }
  data := '';
  snap('  after free buf ');
end;

{ ------------------------------------------------------------------- main --- }

var
  r: Registers;
  p: string;
  sz: LongInt;
  maj, minr: Byte;
  q: Pointer;
  i: Integer;
begin
  blen := 0;
  for i := 1 to Length(LOGNAME) do fname[i-1] := LOGNAME[i];
  fname[Length(LOGNAME)] := #0;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3C00; r.CX := 0;
  r.DX := Ofs(fname); r.DS := Seg(fname);
  MsDos(r);
  if (r.Flags and fCARRY) <> 0 then Halt(1);
  fh := r.AX;

  FillChar(r, SizeOf(r), 0);
  r.AX := $3000; MsDos(r);
  maj := r.AL; minr := r.AH;      { plain Byte locals: Lo() on the variant fields
                                    reported a wrong minor version }
  puts('MEMLOG dos '); putdec(maj); put('.'); putdec(minr);
  puts('  SizeOf(string ptr)='); putdec(SizeOf(Pointer));
  puts('  SizeOf(LongInt)='); putdec(SizeOf(LongInt)); eol;
  snap('start          ');

  { ParamStr(1) came back EMPTY here on both an AUTOEXEC line and a typed
    `MEMPROBE BIG.MD`, so the probe takes no parameters and measures a fixed list
    instead. MARKIT's own ParamStr parsing works on target, so this is a probe-RTL
    quirk, not an app one - but do not copy ParamStr into a new probe untested. }
  for i := 1 to 2 do
  begin
    if i = 1 then p := 'SAMPLE.MD' else p := 'BIG.MD';
    puts('file='); puts(p); eol;
    LoadInto(p, sz);
    puts('loaded bytes='); putdec(sz); eol;
    SetLength(Lines, 0);
    snap('  between runs   ');
  end;

  { candidate undo-tape sizes: can ONE contiguous block be had? }
  snap('before tape try');
  for i := 1 to 5 do
  begin
    case i of
      1: sz :=  8192;
      2: sz := 16384;
      3: sz := 24576;
      4: sz := 32768;
      5: sz := 49152;
    end;
    q := Nil;
    GetMem(q, sz);
    puts('  GetMem '); putdec(sz);
    if q <> Nil then
    begin puts(' OK'); FreeMem(q, sz); end
    else puts(' FAILED');
    eol;
  end;

  SetLength(Lines, 0);
  snap('after free all ');
  puts('MEMLOG GOODBYE'); eol;
  FillChar(r, SizeOf(r), 0);
  r.AX := $3E00; r.BX := fh;
  MsDos(r);
end.
