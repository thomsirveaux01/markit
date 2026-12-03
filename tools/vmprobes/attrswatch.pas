{ attrswatch.pas -- one boot, three screens, every open mono-attribute question.

  WHY. The theme model needs to know which attribute bytes are actually
  distinguishable on the accepted mono target. Documents disagree with each
  other and with the emulator's own source, and a rule invented from any of
  them costs a theme that looks wrong on the machine that matters. This probe
  paints every byte in question twice -- as adjacent solid blocks (so a
  screenshot can be pixel-measured) and as full-width text (so readability can
  be judged by eye) -- and does it with blink both enabled and disabled, so the
  blink question is settled in the same boot as the luminance questions.

  WHAT IS IN DISPUTE, and the byte that settles each:
   * ink levels.  $07 vs $0F -- is the foreground intensity bit (bit 6) a real
     second ink level on mono, i.e. is bright green ink available at all.
   * field levels. $70 vs $F0 -- is a lit field one brightness or two. The
     emulator's mono table gives both the SAME field pen; the IBM table and the
     hardware write-ups say $F0 is brighter once blink is disabled. Screen 1 vs
     screen 2 decides it on our target.
   * dim on a field. $78 / $F8 -- the only below-normal ink mono has, which
     AT_DIM assumes is usable for disabled menu items.
   * non-display. $00 / $08 must be indistinguishable from each other.
   * underline. $01 -- the fg-RGB-001 case the theme table forbids, drawn here
     so the divergence from CGA stays visible to a human.

  BLINK. Toggled by clearing bit 5 of the CRT Mode Control register, at the
  adapter's own port + 4 (MDA 3B8h, CGA 3D8h -- derived from BDA 40:63, never
  hardcoded). The register is WRITE-ONLY on a real MDA, so the value comes from
  the BIOS copy at 40:65 and is written back there too; that copy is what makes
  save/restore possible at all. EGA and VGA do not use this port -- their
  documented call is INT 10h AX=1003h -- so screens 2 and 3 are INDICATIVE ONLY
  on those two machines, and the probe says so on screen. Nothing else is
  touched: no interrupt hook, no mode change, no other register bit (bits 0 and
  3 are forced on defensively, in case 40:65 reads back as 0).

  Build (container, see docs/harness-dosbox.md):
    /root/fpc-dos/bin/ppcross8086 -Tmsdos -WmLarge -CX -XX -O2 -Os \
      -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl \
      -Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/8086-large/rtl-console \
      -o/root/attr/ATTRSWATCH.EXE /root/attr/attrswatch.pas
  Run: ATTRSWATCH from a prompt. ENTER advances a screen; after the third the
  probe restores the Mode Control value it found and exits. Read the header line
  back before pressing anything -- it names the adapter, the port and the bytes. }

{$mode objfpc}{$H+}
program AttrSwatch;

uses Dos;

const
  { Ink on a black field, then ink on a lit field, then the blink-bit twins. }
  INKBYTES: array[0..4] of Byte = ($00, $08, $07, $0F, $01);
  FLDBYTES: array[0..5] of Byte = ($70, $78, $F0, $F8, $7F, $FF);
  TEXTBYTES: array[0..7] of Byte = ($07, $0F, $70, $F0, $78, $F8, $01, $00);

  G_BLK   = $DB;   { solid block: 100% ink coverage, the pixel-measurable cell }
  G_TRACK = $B2;   { crosshatch: what the app paints as a scrollbar track      }
  SAMPLE  = 'The quick brown fox jumps over the lazy dog 0123456789';

var
  CrtcPort, ModePort : Word;
  VSeg               : Word;
  OrigMode, CurMode  : Byte;
  BdaModeReadsZero   : Boolean;

function HexNib(n: Byte): Char;
begin
  n := n and $0F;
  if n < 10 then Result := Chr(Ord('0') + n) else Result := Chr(Ord('A') + n - 10);
end;

function HexB(b: Byte): String;
begin
  Result := '$' + HexNib(b shr 4) + HexNib(b and $0F);
end;

procedure PutCell(col, row: Integer; ch: Byte; attr: Byte);
var
  o: Word;
begin
  if (col < 0) or (col > 79) or (row < 0) or (row > 24) then Exit;
  o := Word(row * 160 + col * 2);
  Mem[VSeg:o]     := ch;
  Mem[VSeg:o + 1] := attr;
end;

procedure PutStr(col, row: Integer; const s: String; attr: Byte);
var
  i: Integer;
begin
  for i := 1 to Length(s) do PutCell(col + i - 1, row, Ord(s[i]), attr);
end;

{ The row a pixel measurement is taken from: a run of pure field (spaces) next
  to a run of pure ink (solid blocks), so field level and ink level are measured
  separately instead of being confused with each other. }
procedure Blocks(row: Integer; const bs: array of Byte; per: Integer);
var
  i, col, c: Integer;
begin
  for i := 0 to High(bs) do
  begin
    col := 2 + (i mod per) * 13;
    PutStr(col, row - 1, HexB(bs[i]), $07);
    for c := 0 to 4  do PutCell(col + c,      row, 32,     bs[i]);
    for c := 5 to 9  do PutCell(col + c,      row, G_BLK,  bs[i]);
    PutCell(col + 10, row, G_TRACK, bs[i]);
  end;
end;

{ Field first, then text over the top: a field that only appears behind glyphs
  is the striped-body bug, and this is the layout that shows it. }
procedure Band(row: Integer; attr: Byte);
var
  c: Integer;
begin
  for c := 0 to 79 do PutCell(c, row, 32, attr);
  for c := 1 to Length(SAMPLE) do PutCell(c, row, Ord(SAMPLE[c]), attr);
  PutStr(72, row, HexB(attr), attr);
end;

procedure WaitKey;
var
  r: Registers;
begin
  r.AH := $00;
  Intr($16, r);
end;

procedure SetBlink(enable: Boolean);
var
  v: Byte;
begin
  v := OrigMode or $09;              { never write video-off or 40-column }
  if enable then v := v or $20 else v := v and $DF;
  Port[ModePort] := v;
  Mem[$0040:$0065] := v;             { the only readable copy of a write-only port }
  CurMode := v;
end;

procedure ClearScreen;
var
  i: Integer;
begin
  for i := 0 to (25 * 80) - 1 do
  begin Mem[VSeg:Word(i * 2)] := 32; Mem[VSeg:Word(i * 2 + 1)] := $07; end;
end;

procedure Header(screen: Integer; const note: String);
var
  s: String;
  c: Integer;
begin
  for c := 0 to 79 do PutCell(c, 0, 32, $07);
  s := 'SCREEN ' + Chr(Ord('0') + screen) + ' blink=';
  if (CurMode and $20) <> 0 then s := s + 'ON  ' else s := s + 'OFF ';
  s := s + ' 40:63=' + HexNib(CrtcPort shr 8) + HexNib((CrtcPort shr 4) and $0F)
      + HexNib(CrtcPort and $0F) + ' 40:65=' + HexB(OrigMode)
      + ' now=' + HexB(CurMode) + ' port=' + HexNib(ModePort shr 8)
      + HexNib((ModePort shr 4) and $0F) + HexNib(ModePort and $0F) + ' ';
  if VSeg = $B000 then s := s + 'MONO ' else s := s + 'COLOUR ';
  if BdaModeReadsZero then s := s + '[40:65 READ 0]';
  PutStr(0, 0, s, $07);
  for c := 0 to 79 do PutCell(c, 1, $C4, $07);
  { Row 2, not the header: the longest note is 76 chars and the header line is
    already 60, so appending it here silently fell off the right-hand edge. }
  PutStr(0, 2, note, $07);
end;

procedure Screen(n: Integer; const note: String);
var
  i, q: Integer;
begin
  ClearScreen;
  Header(n, note);

  PutStr(0, 3, 'SOLID BLOCKS, INK ON A BLACK FIELD   (spaces = field, blocks = ink)', $70);
  Blocks(5, INKBYTES, 5);
  PutStr(0, 7, 'SOLID BLOCKS, INK ON A LIT FIELD', $70);
  Blocks(9, FLDBYTES, 6);

  PutStr(0, 11, 'FULL-WIDTH TEXT, ONE ATTRIBUTE PER ROW   (judge readability here)', $70);
  for i := 0 to High(TEXTBYTES) do Band(12 + i, TEXTBYTES[i]);

  q := 21;
  PutStr(0, q,     'Q1 is the $07 band DIMMER than the $0F band?      yes => bright mono ink exists', $07);
  PutStr(0, q + 1, 'Q2 is the $70 band DIMMER than the $F0 band?      yes => two field levels', $07);
  PutStr(0, q + 2, 'Q3 is $78 readable as dim text on the field, or does it vanish?', $07);
  PutStr(0, q + 3, 'ENTER = next screen', $07);
end;

begin
  CrtcPort := MemW[$0040:$0063];
  ModePort := CrtcPort + 4;
  if CrtcPort = $03B4 then VSeg := $B000 else VSeg := $B800;

  OrigMode := Mem[$0040:$0065];
  BdaModeReadsZero := (OrigMode = 0);
  CurMode := OrigMode;

  Screen(1, 'AS FOUND -- blink exactly as the BIOS left it.');
  WaitKey;

  SetBlink(False);
  Screen(2, 'EGA/VGA: bit5 here is NOT their documented blink path (INT 10h AX=1003h).');
  WaitKey;

  SetBlink(True);
  Screen(3, 'Blink re-enabled; the next ENTER restores Mode Control and exits.');
  WaitKey;

  { Restore exactly what was found, not what we last wrote. }
  Port[ModePort] := OrigMode;
  Mem[$0040:$0065] := OrigMode;
  ClearScreen;   { a normal prompt, not a screen still painted with swatches }
end.
