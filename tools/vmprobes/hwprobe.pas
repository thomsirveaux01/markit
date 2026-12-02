program hwprobe;
(* Batch 9 probe. Two jobs in one boot.

   1. CLOCK - settle "is this VM underclocked?" ABSOLUTELY.
   The BIOS tick word (0040:6C) is driven by the PIT, which 86Box runs in real
   time, so a tick count is real elapsed time. Never measured: how many CPU
   clocks that real time contains. If the VM ran below its label, every ms in
   the app's /B bench is inflated by the same factor. So time a loop whose
   cycle count is PUBLISHED and count the ticks.
   Official Intel timings (The 8086 Family Users Manual, Table 2-21; iAPX 8088
   Users Manual 210200, sec 2-17): NOP = 3 clocks, DEC reg16 = 2 clocks,
   Jcc taken = 16 clocks (includes queue re-init + target fetch).
     loop A: NOP; DEC CX; JNZ       = 3+2+16 = 21 clocks/iteration
     loop B: MOV AX,BX; DEC CX; JNZ = 2+2+16 = 20 clocks/iteration
   Two different instruction mixes: if both imply the same clock, the result is
   not an artifact of one mix. A 4-byte body fits the prefetch queue fill, so
   the EU is the limiter rather than the bus.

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
  OutStr('INT10_1A00 AL=' + HexOf(reg.AX) + ' BX=' + HexOf(reg.BX) +
         ' CX=' + HexOf(reg.CX));

  w := PWord(Ptr($0040,$0049))^;  OutStr('BDA_49_mode   =' + HexOf(w));
  w := PWord(Ptr($0040,$004A))^;  OutStr('BDA_4A_cols   =' + HexOf(w));
  w := PWord(Ptr($0040,$0084))^;  OutStr('BDA_84_rows-1 =' + HexOf(w));
  w := PWord(Ptr($0040,$0063))^;  OutStr('BDA_63_crtc   =' + HexOf(w));
  w := PWord(Ptr($0040,$0010))^;  OutStr('BDA_10_kbdlen =' + HexOf(w));

  OutStr('--- CLOCK ---');
  tot := LongInt(OUTER) * LongInt(INNER);

  Tick(t0);
  for o := 1 to OUTER do RunA;
  Tick(dt);
  dt := dt - t0;
  clk := (tot * 21 * 1000) div (dt * 54925);
  OutStr('A 21c ticks=' + UStr(dt) + ' iters=' + UStr(tot) + ' -> Hz=' + UStr(clk));

  Tick(t0);
  for o := 1 to OUTER do RunB;
  Tick(dt);
  dt := dt - t0;
  clk := (tot * 20 * 1000) div (dt * 54925);
  OutStr('B 20c ticks=' + UStr(dt) + ' -> Hz=' + UStr(clk));

  Halt(0);
end.
