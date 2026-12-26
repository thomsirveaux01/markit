{ egaid.pas -- why does the EGA machine report CGA?

  Measured 2026-12-03 by hand on the VMs via the About line: MDA, CGA and VGA
  classify correctly, EGA reports CGA. The only branch that can do that is
  EgaVgaRom, i.e. 'IBM RUNTIME CONFIG' at F000:AA55, which returned FALSE on the
  EGA machine. That falsifies the pc-video-adapters "[MEAS] EGA and VGA BIOS ROMs
  carry the signature at F000:AA55" claim on our target -- a claim that never had
  a T1 source in the first place (skill known-bad 9).

  The books say F000:AA55 was never the card test anyway:
  * IBM "PS/2 and PC BIOS Interface Technical Reference" (May88) p.2-32 and the
    same book's "Video Function Compatibility / Video Presence Test" (p.4-14):
    AH=12H, **(BL) = 10H - Return EGA information**; if on return BL = 10H an
    EGA is NOT present, otherwise it is. The selector is BL, NOT AL.
  * Dyck/Dyck/Kliewer, "EGA & VGA Programmer's Reference Guide" 2nd ed,
    "Presence Test": AX=1A00 for VGA, else AH=12h with "BL must be set to 10h to
    return the EGA information"; "if BL remains set to 10h, an EGA is not
    installed (if installed, the value will be between 0 and 3)".
  * RBIL release 61, AH=12h/BL=10h: BH = video state (00 colour /ports 3Dx/,
    01 mono /3Bx/), BL = installed memory (00=64K 01=128K 02=192K 03=256K),
    CH = feature connector bits, CL = switch settings. **AH is destroyed by at
    least the Tseng ET4000 BIOS v8.00n, so never test AH after the call.**
    RBIL's own presence check is BH=FFh (unchanged on return if absent); the
    alternate is CX=FFFFh and testing whether it changed.
  * Epson DBIOS: "subfunctions for function 12h are called by (BL) register
    values, and not (AL) register values as in other functions" -- the trap this
    probe fell into first time: an AL=10h call is an unknown subfunction, the
    BIOS leaves the registers alone, and the probe reports "no EGA" on a real
    EGA. A test that can only ever answer "no" looks exactly like a working one.
  * Ferraro, "Programmer's Guide to the EGA, VGA and Super VGA Cards" 3rd ed:
    EGA identity lives in the VIDEO BIOS at C000:0000 (55 AA), copyright at
    C000:0009, an IBM identifier at C000:001E -- nowhere near F000.
  F000 is the SYSTEM BIOS region, so F000:AA55 describes the motherboard ROM, not
  the card in the slot: on a clone BIOS it is absent whatever video card is
  fitted. That is the likely explanation; this probe makes it measured.

  Prints BOTH ladders -- CURRENT (what markit does today) and PROPOSED (the book
  ladder) -- so one screenshot shows whether the fix would correct EGA without
  breaking the three machines that already work. Output is sized to fit one 80x25
  screen: the VM tester takes ONE screenshot, so nothing may scroll off.
  Prints to the SCREEN, not a file (a lost file write once made a probe look like
  it had run and printed nothing). Run on ALL FOUR machines -- the CGA column is
  what proves AX=1210h does not lie the other way.

  Build: docs/harness-dosbox.md, *Building*. 8.3 name is mandatory: DOS 6.22 silently
  will not run a 9-character program name. }
{$mode objfpc}{$H+}
{ The mode switch is MANDATORY, not style: ppcross8086 compiles a bare file in a
  mode where `Result` does not exist ("Identifier not found"), which is what made
  this probe look broken for two wasted bisection rounds. markit.pas carries the
  same switch at line 7; a probe without it does not compile. Measured
  2026-12-03: identical file, default flags -> 2 x Error "Result"; -Mobjfpc or
  this switch -> clean. A lone probe PROGRAM still links without wlib. }
program egaid;
uses Dos;

var
  reg: Registers;
  i: Integer;
  { crtc and found are WORD, not Integer: the F000 scan runs to $FFEE = 65,518,
    which does not fit a 16-bit signed Integer -- the exact overflow family whose
    gate rules.md keeps at zero. An Integer here would silently scan half the
    segment and report "NOT FOUND" for a string sitting right there. foundIt is
    separate because Word cannot hold the usual -1 sentinel. }
  crtc, found: Word;   { not `pos` -- Pos is an RTL function name }
  foundIt, egaOk, b_tmp: Boolean;
  b: Byte;
  mono, colour: Boolean;
  vCur, vNew: Integer;   { verdict codes, see VerdictName }

function BdaWord(a: Word): Word;
begin
  BdaWord := Word(Mem[$0040:a]) or (Word(Mem[$0040:a+1]) shl 8);
end;

procedure HexByte(x: Byte);
const H: array[0..15] of Char = '0123456789ABCDEF';
begin
  Write(H[x shr 4], H[x and $0F]);
end;

procedure HexWord(x: Word);
begin
  HexByte(Hi(x)); HexByte(Lo(x));
end;

{ Far string compare against a literal, first char first so a 64 KB scan stays
  cheap on an 8088. Parameter names avoid seg/ofs: both are reserved operators in
  FPC (SEG/OFS) and cannot be used as identifiers. }
function FarIs(aSeg, aStart: Word; const s: string): Boolean;
var k: Integer;
begin
  Result := False;
  if Mem[aSeg:aStart] <> Ord(s[1]) then Exit;
  for k := 2 to Length(s) do
    if Mem[aSeg:aStart + k - 1] <> Ord(s[k]) then Exit;
  Result := True;
end;

{ AX=1A00: VGA answers with BX<>0, everything earlier echoes as an IRET stub. }
function VgaAnswered: Boolean;
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := $1A00;
  Intr($10, r);
  VgaAnswered := (r.AL = $1A) and (r.BX <> 0);
end;

{ AH=12h BL=10h: Return EGA information (EGA and later). Sentinels on BL (the
  selector itself, Dyck's positive test) and BH (RBIL's own check) so "the call
  did nothing" is visible; CX=FFFFh is RBIL's third check. Do not read AH back. }
procedure AskEgaInfo(var bh, bl, ch, cl: Byte; var changed: Boolean);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AH := $12;
  r.BL := $10;
  r.BH := $FF;
  r.CX := $FFFF;
  Intr($10, r);
  bh := r.BH; bl := r.BL; ch := r.CH; cl := r.CL;
  changed := (r.BL <> $10) or (r.BH <> $FF) or (r.CL <> $FF);
end;

{ 0 = unknown, 1 = MDA/mono, 2 = CGA, 3 = EGA, 4 = VGA-class. }
function VerdictName(k: Integer; isMono: Boolean): string;
begin
  case k of
    1: if isMono then VerdictName := 'MDA / mono'
       else VerdictName := 'mono (unexpected: 40:63 says mono)';
    2: VerdictName := 'CGA';
    3: if isMono then VerdictName := 'EGA, MONO display'
       else VerdictName := 'EGA, COLOUR display';
    4: VerdictName := 'VGA-class';
  else
    VerdictName := 'UNKNOWN (40:63 neither known port)';
  end;
end;

begin
  WriteLn('=== EGAID: EGA-vs-CGA discriminator ===');

  { 1. the mono/colour choice the app already gets right on all four machines }
  crtc := BdaWord($0063);
  Write('40:63 CRTC = '); HexWord(crtc);
  if crtc = $03B4 then begin WriteLn('  -> MONO');  mono := True;  colour := False; end
  else if crtc = $03D4 then begin WriteLn('  -> COLOUR'); mono := False; colour := True; end
  else begin WriteLn('  -> NEITHER known port'); mono := False; colour := False; end;

  { 2. INT 11h, already known to discriminate nothing on these machines }
  FillChar(reg, SizeOf(reg), 0);
  Intr($11, reg);
  Write('INT 11h AX = '); HexWord(reg.AX); WriteLn;

  { 3. the VGA test -- already correct on target }
  FillChar(reg, SizeOf(reg), 0);
  reg.AX := $1A00;
  Intr($10, reg);
  Write('AX=1A00 -> AX='); HexWord(reg.AX);
  Write('  BX='); HexWord(reg.BX);
  if (reg.AL = $1A) and (reg.BX <> 0) then WriteLn('   => VGA-class')
  else WriteLn('   => echoed, NOT VGA');

  { 4. THE TEST: AH=12h BL=10h, EGA and VGA only. BL is the selector. }
  AskEgaInfo(reg.BH, reg.BL, reg.CH, reg.CL, b_tmp);
  egaOk := b_tmp;
  Write('AH=12 BL=10 -> BH='); HexByte(reg.BH);
  Write(' BL='); HexByte(reg.BL);
  Write(' CH='); HexByte(reg.CH);
  Write(' CL='); HexByte(reg.CL);
  if egaOk then WriteLn('  => EGA INFO')
  else WriteLn('  => sentinels SURVIVED, no EGA');
  { Two lines, not one: one line carrying both decodings measured 89 columns
    and wrapped on the 80-column screen. }
  if egaOk then
  begin
    Write('     BH video state '); HexByte(reg.BH);
    WriteLn('  (0=colour 3Dx  1=mono 3Bx)');
    Write('     BL installed mem '); HexByte(reg.BL);
    WriteLn('  (0=64K 1=128K 2=192K 3=256K)');
  end;

  { 5. the test currently in the app, and where its string really is. The hex
    dump is its own line for the same reason: 45 + 48 columns would wrap. }
  Write('F000:AA55 "IBM RUNTIME CONFIG"? ');
  if FarIs($F000, $AA55, 'IBM RUNTIME CONFIG') then WriteLn('YES')
  else WriteLn('NO');
  Write('  bytes: ');
  for i := 0 to 15 do begin HexByte(Mem[$F000:$AA55 + i]); Write(' '); end;
  WriteLn;
  Write('  ascii: ');
  for i := 0 to 15 do
  begin
    b := Mem[$F000:$AA55 + i];
    if (b >= 32) and (b < 127) then Write(Chr(b)) else Write('.');
  end;
  WriteLn;

  { Is it anywhere in F000? This says whether the string is a system-BIOS thing
    at all; on a clone BIOS it may be absent entirely. }
  Write('  "IBM RUNTIME CONFIG" elsewhere in F000: ');
  found := 0; foundIt := False;
  for crtc := 0 to $FFEE do
    if (Mem[$F000:crtc] = Ord('I')) and FarIs($F000, crtc, 'IBM RUNTIME CONFIG') then
    begin
      found := crtc;
      foundIt := True;
      Break;
    end;
  if not foundIt then WriteLn('NOT FOUND in F000')
  else begin Write('FOUND at F000:'); HexWord(found); WriteLn; end;

  { 6. the video BIOS, where the books actually point }
  Write('C000:0000 = '); HexByte(Mem[$C000:0]); HexByte(Mem[$C000:1]);
  if (Mem[$C000:0] = $55) and (Mem[$C000:1] = $AA) then
  begin
    Write('  ROM PRESENT, ');
    { LongInt: the size byte counts 512-byte blocks and 255*512 = 130,560 does not
      fit a 16-bit Integer. }
    Write(LongInt(Mem[$C000:2]) * 512);
    WriteLn(' bytes');
  end
  else
    WriteLn('  NO video ROM at C000');
  Write('  C000:0007='); HexByte(Mem[$C000:7]);
  Write('  C000:001E='); HexByte(Mem[$C000:$1E]);
  Write('  C000:0009 "');
  for i := 0 to 15 do
  begin
    b := Mem[$C000:$09 + i];
    if (b >= 32) and (b < 127) then Write(Chr(b)) else Write('.');
  end;
  WriteLn('"');

  { 7. both verdicts, so one screenshot decides the fix. The shape mirrors
    DetectVideoKind exactly: 40:63 decides mono FIRST and a mono display returns
    vkMono whatever the card says, so the colour-only tests never run there. }
  WriteLn('---------------------------------------------');
  vCur := 0;
  if not mono and colour then
  begin
    if VgaAnswered then vCur := 4
    else if FarIs($F000, $AA55, 'IBM RUNTIME CONFIG') then vCur := 3
    else vCur := 2;
  end
  else if mono then vCur := 1;
  Write('CURRENT  40:63+1A00+F000 => ');
  WriteLn(VerdictName(vCur, mono));

  vNew := 0;
  if not mono and colour then
  begin
    if VgaAnswered then vNew := 4
    else if egaOk then vNew := 3
    else vNew := 2;
  end
  else if mono then vNew := 1;
  Write('PROPOSED 40:63+1A00+12/BL10 => ');
  WriteLn(VerdictName(vNew, mono));
  WriteLn('press ENTER to exit');
  ReadLn;
end.
