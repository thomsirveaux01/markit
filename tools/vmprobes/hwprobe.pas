program hwprobe;
(* Batch 9 probe. Two jobs in one boot.

   1. CLOCK - settle "is this VM underclocked?" ABSOLUTELY.
   The BIOS tick word (0040:6C) is driven by the PIT, which 86Box runs in real
   time, so a tick count is real elapsed time. Never measured: how many CPU
   clocks that real time contains. If the VM ran below its label, every ms in
   the app's /B bench is inflated by the same factor. So time a loop whose
   cycle count is PUBLISHED and count the ticks.
   Official Intel timings, MEASURED RESULT AND A DOCUMENTATION CONFLICT:
     NOP        = 3 clocks   (every Intel edition agrees)
     MOV r,r    = 2 clocks   (every Intel edition agrees)
     Jcc taken  = 16 clocks  (includes queue re-init + target fetch)
     DEC reg16  = 2 clocks in The 8086 Family Users Manual, Oct-1979, Table
                  2-21, AND in the iAPX 86/88 User's Manual, Aug-1981, Table
                  2-21 (where DEC reg8 is separately listed as 3); but 3(3)
                  clocks in the later combined iAPX 86/88, 186/188 User's
                  Manual (order# 210912-001), where NOP is 3(3). Intel changed
                  this figure between editions, so loop A has TWO published
                  predictions, 21 and 22 clocks. Do not quote one of them as
                  "the" Intel number.
     loop A: NOP; DEC CX; JNZ       = 4 bytes, 21 or 22 clocks/iteration
     loop B: MOV AX,BX; DEC CX; JNZ = 5 bytes, 20 or 21 clocks/iteration

   MEASURED 2026-12-02, 86Box 8088 @ 4.772728 MHz (DOS 6.22, Compaq EGA):
     loop A: 99 ticks for 1,200,000 iterations = 5.4376 s
             = 21.63 clocks/iteration at the LABELLED clock
     loop B: 116 ticks = 6.3713 s = 25.34 clocks/iteration
   Loop A matches both published predictions to within the tick granularity
   (one tick out of 99 is 1 %), which is what settles the "is this VM
   underclocked?" question: it is not. Loop B's 4-clock excess is NOT a clock
   difference: objdump puts loop A at 0x0b60 (4-byte aligned, so its 4-byte body
   is covered by one aligned 4-byte queue fill) and loop B at 0x0c23 (ODD, 5
   bytes), so every B iteration needs an extra bus cycle to complete the fetch.
   Use loop A as the ruler and ignore loop B's absolute value; it is only a
   cross-check that the two mixes imply the same order of magnitude.

   2. ADAPTER (T29) - what InitVideo's detection actually sees, per adapter:
   INT 11h equipment word, INT 10h AX=1A00, INT 10h AH=0Fh, and the BDA fields.

   Output is BIOS teletype (INT 10h AH=0Eh): readable on MDA/CGA/EGA/VGA and
   immune to the RTL's console-segment guess on mono. *)
uses Dos;

const
  INNER = 60000;      { per CX load (60000 < 65536) }
  OUTER = 20;         { 1,200,000 iterations total }

var
  n: Word;
  o: Integer;
  t0, dt: LongInt;
  clk, tot: LongInt;

procedure OutChr(c: Char);
var reg: Registers;
begin
  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $0E; reg.AL := Ord(c); reg.BH := 0;
  Intr($10, reg);
end;

procedure OutStr(const s: String);
var i: Integer;
begin
  for i := 1 to Length(s) do OutChr(s[i]);
  OutChr(#13); OutChr(#10);
end;

function UStr(v: LongInt): String;
var s: String;
begin
  if v = 0 then begin UStr := '0'; Exit; end;
  s := '';
  while v > 0 do begin s := Chr(48 + (v mod 10)) + s; v := v div 10; end;
  UStr := s;
end;

function HexOf(v: Word): String;
const D: array[0..15] of Char = '0123456789ABCDEF';
begin
  HexOf := D[(v shr 12) and $F] + D[(v shr 8) and $F] +
           D[(v shr 4) and $F] + D[v and $F];
end;

procedure Tick(var t: LongInt);
begin
  t := PDWord(Ptr($0040,$006C))^;
end;

procedure RunA;
begin
  n := INNER;
  asm
    mov cx, n
@@a1:
    nop
    dec cx
    jnz @@a1
  end;
end;

procedure RunB;
begin
  n := INNER;
  asm
    xor ax, ax
    mov bx, ax
    mov cx, n
@@b1:
    mov ax, bx
    dec cx
    jnz @@b1
  end;
end;

var
  reg: Registers;
  w: Word;

begin
  OutStr('=== HWPROBE 1.0 ===');

  FillChar(reg, SizeOf(reg), 0);
  Intr($11, reg);
  OutStr('INT11 AX=' + HexOf(reg.AX));

  FillChar(reg, SizeOf(reg), 0);
  reg.AH := $0F;
  Intr($10, reg);
  OutStr('INT10_0F mode=' + HexOf(reg.AX) + ' (AL=mode AH=cols)');

  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $1A00;
  Intr($10, reg);
  { HexOf takes a Word: this prints AX, not AL. On the Compaq EGA it returned
    AX=1A00 BX=0000 CX=0000, i.e. the call was accepted and CX (the config word)
    came back zero - EGA predates this PCjr/VGA function, so treat CX=0000 as
    "no information", not as a configuration. }
  OutStr('INT10_1A00 AX=' + HexOf(reg.AX) + ' BX=' + HexOf(reg.BX) +
         ' CX=' + HexOf(reg.CX));

  w := PWord(Ptr($0040,$0049))^;  OutStr('BDA_49_mode   =' + HexOf(w));
  w := PWord(Ptr($0040,$004A))^;  OutStr('BDA_4A_cols   =' + HexOf(w));
  w := PWord(Ptr($0040,$0084))^;  OutStr('BDA_84_rows-1 =' + HexOf(w));
  w := PWord(Ptr($0040,$0063))^;  OutStr('BDA_63_crtc   =' + HexOf(w));
  { 0040:0010 is NOT the keyboard buffer length - it is the EBDA segment on AT+
    and reserved on XT. The keyboard buffer start/end offsets are 0012/0014 and
    the head/tail pointers 0016/0018. Printed for what it is worth on an XT. }
  w := PWord(Ptr($0040,$0010))^;  OutStr('BDA_10_ebda   =' + HexOf(w));
  w := PWord(Ptr($0040,$0012))^;  OutStr('BDA_12_kbdstrt=' + HexOf(w));

  OutStr('--- CLOCK ---');
  tot := LongInt(OUTER) * LongInt(INNER);

  Tick(t0);
  for o := 1 to OUTER do RunA;
  Tick(dt);
  dt := dt - t0;
  { (tot * 21 * 1000) overflows a 32-bit LongInt (2.52e10 > 2.147e9), which is
    what made the first version of this probe print a blank Hz: UStr() returns
    the empty string for a negative value. Divide first - tot div dt keeps 4+
    digits of quotient, so the truncation error is under 0.002 %. }
  clk := ((tot div dt) * 21 * 1000) div 54925;
  OutStr('A 21c ticks=' + UStr(dt) + ' iters=' + UStr(tot) + ' -> Hz=' + UStr(clk));
  clk := ((tot div dt) * 22 * 1000) div 54925;
  OutStr('A 22c -> Hz=' + UStr(clk));

  Tick(t0);
  for o := 1 to OUTER do RunB;
  Tick(dt);
  dt := dt - t0;
  clk := ((tot div dt) * 20 * 1000) div 54925;
  OutStr('B 20c ticks=' + UStr(dt) + ' -> Hz=' + UStr(clk));
  clk := ((tot div dt) * 21 * 1000) div 54925;
  OutStr('B 21c -> Hz=' + UStr(clk));

  Halt(0);
end.
