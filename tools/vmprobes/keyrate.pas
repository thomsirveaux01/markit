{ KEYRATE.COM - keystroke injection ceiling probe (Batch 9 VM phase).

  WHY THIS EXISTS
  rules.md records a "reliable injection ceiling" of 0.25 s / 4 cps for typing
  into an 86Box VM from macOS System Events. That number came from comparing
  exactly two points (0.25 s spacing, and ONE zero-delay whole string) and from
  conflating two different failures: digits/`.` arriving as keypad keys (a macOS
  key-TRANSLATION fault, fixed by explicit key codes) and characters vanishing
  with no beep (a DELIVERY loss). Everything between 0 and 0.25 s was never
  measured. This probe measures it.

  WHY IT IS RESIDENT (v2)
  A one-shot probe costs a fresh 14 s floppy launch per data point, so a
  10-point rate sweep would spend most of its time loading. KEYRATE therefore
  stays resident and takes an unlimited series of BURSTS:
      Ctrl-Z  ($1A) ends the current burst, reports it, starts the next
      Ctrl-]  ($1D) ends the current burst, prints the SUMMARY, writes files, quits
  The whole sweep is then ONE launch. The SUM line at the end is the result of
  the entire sweep and fits on one screen.

  WHAT IT MEASURES
  It consumes keys the way MARKIT does - INT 16h AH=00h, blocking, no echo, no
  other work in the loop - so it is the FASTEST possible consumer. If a
  character is lost while this runs, it was lost before the guest BIOS queue,
  i.e. host-side, and no amount of app-side speed can fix it. Per key it records
    AL        the ASCII byte            -> A:\KR.TXT   (bursts separated by $00)
    AH        the SCAN code             -> A:\KRSCAN.BIN
    tick      0040:006C low word        -> A:\KRTIME.BIN
    backlog   1 if another key queued   -> A:\KRBLK.BIN
  The scan code distinguishes a main-row '1' ($02) from a keypad '1' ($4F) - the
  substitution that made `mk16p sample.md` land as `mkrp samplemd`. The backlog
  flag distinguishes "the consumer fell behind and the 16-deep BIOS ring
  overflowed" (backlog > 0, and it BEEPS) from "the host never delivered"
  (backlog = 0, silent) - opposite fixes. Bytes arriving after a burst ends are
  drained and counted separately: DELAYED is not the same as LOST.

  SCORING IS A BYTE-DIFF OF A:\KR.TXT AGAINST THE INTENDED STRINGS - no OCR.
  The SUM line gives every burst's count on one screen if the files are lost.
}
program keyrate;
{$mode objfpc}{$H+}

uses Dos;

const
  MAXB    = 64;          { bursts per sweep }
  MAXBURST = 512;        { keys per burst }
  MAXLOG  = 6000;        { total logged bytes }
  STOP    = $1A;         { Ctrl-Z  : end burst }
  QUIT    = $1D;         { Ctrl-]  : end burst, summarize, quit }

var
  AscArr  : array[0..MAXBURST-1] of Byte;
  ScanArr : array[0..MAXBURST-1] of Byte;
  BackArr : array[0..MAXBURST-1] of Byte;
  LogArr  : array[0..MAXLOG-1] of Byte;
  SLogArr : array[0..MAXLOG-1] of Byte;
  BLogArr : array[0..MAXLOG-1] of Byte;
  sN, bN  : Integer;
  Cnt     : array[0..MAXB-1] of Integer;
  LateCnt : array[0..MAXB-1] of Integer;
  BlkCnt  : array[0..MAXB-1] of Integer;
  nBurst, logN, n, late, blk, i, t0: Integer;
  key, mono: Byte;
  reg     : Registers;
  done    : Boolean;
  s       : string;

function TickW: Word;
begin
  TickW := PWord(Ptr($0040, $006C))^;
end;

{ "Is a key still queued?" - the app's own KeyQueued test. Comparing the two
  ring pointers for equality is the only BIOS-agnostic form: the ring base and
  wrap differ between BIOSes, so a computed depth would not port. }
function Queued: Boolean;
begin
  Queued := PWord(Ptr($0040, $001A))^ <> PWord(Ptr($0040, $001C))^;
end;

procedure Tty(ch: Char);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0E00 + Ord(ch);
  r.BH := mono;
  Intr($10, r);
end;

procedure PutS(const str: string);
var k: Integer;
begin
  for k := 1 to Length(str) do Tty(str[k]);
end;

procedure Crlf; begin Tty(#13); Tty(#10); end;

procedure PutHex(b: Byte);
const H: array[0..15] of Char = '0123456789ABCDEF';
begin
  Tty(H[b shr 4]); Tty(H[b and $0F]);
end;

procedure PutDec(v: LongInt);
begin
  Str(v, s);
  PutS(s);
end;

{ BIOS scroll-up to clear: readable on mono and colour alike. }
procedure ClrScr;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0600; r.BH := $07; r.CX := $0000; r.DX := $184F;
  Intr($0C, r);
end;

procedure Dump(const fn: string; var buf; cnt: Integer);
var f: file;
begin
  Assign(f, fn);
  Rewrite(f, 1);
  if IoResult <> 0 then Exit;
  if cnt > 0 then BlockWrite(f, buf, cnt);
  Close(f);
  IoResult;
end;

{ Close out the burst just collected: log it, report one line, reset. }
procedure EndBurst;
var k, t1: Integer;
begin
  if nBurst >= MAXB then Exit;
  t1 := TickW;
  { drain late arrivals so they are counted as DELAYED, not silently lost }
  while Queued and (late < 250) do
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $0000;
    Intr($16, reg);
    Inc(late);
  end;
  Cnt[nBurst] := n; LateCnt[nBurst] := late; BlkCnt[nBurst] := blk;
  Inc(nBurst);
  for k := 0 to n - 1 do
    if logN < MAXLOG then
    begin
      LogArr[logN]  := AscArr[k];
      SLogArr[sN]   := ScanArr[k];   { scan codes and backlog flags are kept too,
                                        accumulated across the whole sweep, so the
                                        keypad-vs-main-row test survives a sweep }
      BLogArr[bN]   := BackArr[k];
      Inc(logN); Inc(sN); Inc(bN);
    end;
  if logN < MAXLOG then
  begin
    LogArr[logN]  := 0;              { burst separator }
    SLogArr[sN]   := 0;
    BLogArr[bN]   := 0;
    Inc(logN); Inc(sN); Inc(bN);
  end;
  PutS('B'); PutDec(nBurst - 1);
  PutS(' c='); PutDec(n);
  PutS(' l='); PutDec(late);
  PutS(' b='); PutDec(blk);
  PutS(' t='); PutDec(t1 - t0);
  Crlf;
  PutS('  ');
  for k := 0 to n - 1 do
    if k < 36 then PutHex(AscArr[k]) else Tty('.');
  Crlf;
  n := 0; late := 0; blk := 0; t0 := TickW;
end;

begin
  if PByte(Ptr($0040, $0049))^ = 7 then mono := 7 else mono := 0;
  nBurst := 0; logN := 0; sN := 0; bN := 0;
  n := 0; late := 0; blk := 0; done := False;

  { Marker FIRST: the harness screenshots for this before injecting, so KRRDY is
    the handshake that the consumer is genuinely inside the loop. }
  PutS('KRRDY');
  t0 := TickW;

  while not done do
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $0000;
    Intr($16, reg);
    key := reg.AL;
    if (key = STOP) or (key = QUIT) then
    begin
      EndBurst;
      if key = QUIT then done := True;
    end
    else if n < MAXBURST then
    begin
      AscArr[n]  := key;
      ScanArr[n] := reg.AH;
      if Queued then
      begin
        BackArr[n] := 1;
        Inc(blk);
      end
      else
        BackArr[n] := 0;
      Inc(n);
    end;
  end;

  Dump('A:\KR.TXT',     LogArr,  logN);
  Dump('A:\KRSCAN.BIN', SLogArr, sN);
  Dump('A:\KRBLK.BIN',  BLogArr, bN);

  { ---- SUMMARY: the whole sweep on one screen -------------------------- }
  ClrScr;
  PutS('KRSUM n='); PutDec(nBurst);
  PutS(' bytes='); PutDec(logN);
  Crlf;
  PutS('SUM ');
  for i := 0 to nBurst - 1 do
  begin
    PutDec(Cnt[i]);
    if LateCnt[i] > 0 then
    begin
      Tty('+');
      PutDec(LateCnt[i]);
    end;
    if i < nBurst - 1 then Tty(',');
  end;
  Crlf;
  PutS('BLK ');
  for i := 0 to nBurst - 1 do
  begin
    PutDec(BlkCnt[i]);
    if i < nBurst - 1 then Tty(',');
  end;
  Crlf;
  PutS('KRDONE');
end.
