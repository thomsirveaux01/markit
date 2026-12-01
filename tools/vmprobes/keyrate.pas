{ KEYRATE.COM - keystroke injection ceiling probe (Batch 9 VM phase).

  WHY THIS EXISTS
  rules.md records a "reliable injection ceiling" of 0.25 s / 4 cps for typing
  into an 86Box VM from macOS System Events. That number was produced by
  comparing exactly two points (0.25 s spacing, and ONE zero-delay whole
  string) and by conflating two different failures: digits/`.` arriving as
  keypad keys (a macOS key-TRANSLATION fault, fixed by explicit key codes) and
  characters vanishing with no beep (a DELIVERY loss). Everything between 0 and
  0.25 s was never measured. This probe measures it.

  WHAT IT MEASURES
  It consumes keys the way MARKIT does - INT 16h AH=00h, blocking, no echo, no
  other work in the loop - so it is the FASTEST possible consumer. If a
  character is lost while this is running, it was lost before the guest BIOS
  queue, i.e. host-side, and no amount of app-side speed can fix it. Per key it
  records:
    AL        the ASCII byte                     -> A:\KR.TXT
    AH        the SCAN code                      -> A:\KRSCAN.BIN
    tick      0040:006C low word at arrival      -> A:\KRTIME.BIN
    backlog   1 if ANOTHER key was still queued  -> A:\KRBLK.BIN
  The scan code is what distinguishes a main-row '1' ($02) from a keypad '1'
  ($4F) - the substitution that made `mk16p sample.md` land as `mkrp samplemd`.
  The backlog flag is what distinguishes "the consumer fell behind and the
  16-deep BIOS ring overflowed" (backlog > 0) from "the host never delivered"
  (backlog = 0 and the byte count is short). Those two have opposite fixes.
  Bytes that arrive AFTER the stop key are drained and dumped separately
  (A:\KRLATE.BIN): they were delayed, not lost.

  SCORING IS A BYTE-DIFF OF A:\KR.TXT AGAINST THE INTENDED STRING - no OCR.

  EXIT AND FLUSHING
  Stops on Ctrl-Z ($1A). All files are written with an explicit Close BEFORE
  anything is printed, so the data is on the disk image even if the VM is then
  killed (rules.md gotcha 75: a guest-written file can look 0 bytes until the
  write is flushed). The report is printed after a full-screen scroll so it sits
  at the top of the screen, and it STAYS on screen after the process exits -
  COMMAND.COM only prints a prompt a few lines below. There is deliberately no
  "press a key to exit": that would cost an extra injection and could leave
  stray keys in the ring for the next command.
}
program keyrate;
{$mode objfpc}{$H+}

uses Dos;

const
  MAXK = 512;

var
  AscArr  : array[0..MAXK-1] of Byte;
  ScanArr : array[0..MAXK-1] of Byte;
  TickArr : array[0..MAXK-1] of Word;
  BackArr : array[0..MAXK-1] of Byte;
  LateArr : array[0..MAXK-1] of Byte;
  N, Late, Backlog, i: Integer;
  T0, T1  : Word;
  reg     : Registers;

{ ---- BDA reads (same addresses and the same Ptr() form the app uses) ---- }

function TickW: Word;
begin
  TickW := PWord(Ptr($0040, $006C))^;
end;

{ "Is a key still queued?" - the identical test the app's KeyQueued uses, and
  the only BIOS-agnostic form: compare the two ring pointers for equality
  instead of trying to compute a depth (the ring base and wrap differ by BIOS). }
function Queued: Boolean;
begin
  Queued := PWord(Ptr($0040, $001A))^ <> PWord(Ptr($0040, $001C))^;
end;

{ ---- output: BIOS teletype, readable on mono/CGA/EGA/VGA alike ---------- }

procedure Tty(ch: Char);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0E00 + Ord(ch);
  if PByte(Ptr($0040, $0049))^ = 7 then r.BH := 7 else r.BH := 0;
  Intr($10, r);
end;

procedure PutS(const s: string);
var k: Integer;
begin
  for k := 1 to Length(s) do Tty(s[k]);
end;

procedure Crlf;
begin
  Tty(#13); Tty(#10);
end;

procedure PutHex(b: Byte);
const H: array[0..15] of Char = '0123456789ABCDEF';
begin
  Tty(H[b shr 4]);
  Tty(H[b and $0F]);
end;

procedure PutDec(v: LongInt);
var s: string;
begin
  Str(v, s);
  PutS(s);
end;

{ Clear the screen with BIOS scroll-up (INT 0Ch AH=06h AL=00h) so the report is
  at the top and cannot scroll off when the prompt appears. }
procedure ClrScr;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $0600;
  r.BH := $07;
  r.CX := $0000;
  r.DX := $184F;
  Intr($0C, r);
end;

{ ---- dump one global array straight to A:, then Close ------------------- }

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

begin
  N := 0; Late := 0; Backlog := 0;

  { Marker FIRST: the harness screenshots for this before it starts injecting,
    so "KRRDY" is the handshake that the consumer is actually in the loop. }
  PutS('KRRDY');
  T0 := TickW;

  while True do
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $0000;
    Intr($16, reg);
    if N < MAXK then
    begin
      AscArr[N]  := reg.AL;
      ScanArr[N] := reg.AH;
      TickArr[N] := TickW;
      if Queued then
      begin
        BackArr[N] := 1;
        Inc(Backlog);
      end
      else
        BackArr[N] := 0;
    end;
    Inc(N);
    if reg.AL = $1A then Break;
  end;
  T1 := TickW;
  if N > 0 then Dec(N);                 { the Ctrl-Z itself is not data }

  { Anything still queued arrived LATE (delayed, not lost). }
  while Queued and (Late < MAXK) do
  begin
    FillChar(reg, SizeOf(reg), 0);
    reg.AX := $0000;
    Intr($16, reg);
    LateArr[Late] := reg.AL;
    Inc(Late);
  end;

  Dump('A:\KR.TXT',      AscArr,  N);
  Dump('A:\KRSCAN.BIN',  ScanArr, N);
  Dump('A:\KRTIME.BIN',  TickArr, N * 2);
  Dump('A:\KRBLK.BIN',   BackArr, N);
  Dump('A:\KRLATE.BIN',  LateArr, Late);

  { ---- report: authoritative, needs no file ----------------------------- }
  ClrScr;
  PutS('KR n='); PutDec(N);
  PutS(' late='); PutDec(Late);
  PutS(' blk='); PutDec(Backlog);
  PutS(' t='); PutDec(T1 - T0);
  Crlf;
  PutS('A ');
  for i := 0 to N - 1 do
    if i < 48 then PutHex(AscArr[i]) else Tty('.');
  Crlf;
  PutS('S ');
  for i := 0 to N - 1 do
    if i < 48 then PutHex(ScanArr[i]) else Tty('.');
  Crlf;
  if Late > 0 then
  begin
    PutS('L ');
    for i := 0 to Late - 1 do
      if i < 48 then PutHex(LateArr[i]) else Tty('.');
    Crlf;
  end;
  PutS('KRDONE');
end.
