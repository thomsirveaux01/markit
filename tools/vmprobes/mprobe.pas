{ mprobe.pas - read-only, wheel-aware INT 33h probe. Logs to a FILE, never the
  screen: read it back with mtools. Never OCR a value out of a screenshot.

  WHY A NEW PROBE EXISTS. MCHK1-6 destroyed what they measured (AX=0000 zeroes
  the counters and recentres; MCHK6 also called AX=000C, which SETS the
  position), so MCHK7 was written as "the read-only instrument". MCHK7 is not
  read-only either: it calls AX=0007 and AX=0008 with CX=DX=0 believing they
  read the position range. They do not -- RBIL, the Microsoft Mouse Programmer's
  Reference (functions 7/8, "Set Minimum and Maximum Horizontal/Vertical Cursor
  Position") and CTMOUSE's own dispatch table (hrange_07/vrange_08) all say
  DEFINE. So MCHK7 clamps the driver cursor to the single point (0,0) on every
  run and then cannot see motion: the exact failure mode its header warns
  about, and a live candidate explanation for any "no motion reaches the guest"
  reading ever taken with it. AX=0007 and AX=0008 are never called here.

  EVERYTHING THIS PROBE WRITES, in full: AX=0000 once at startup -- the
  documented init/status call, which zeroes the counters and recentres, i.e.
  exactly the t=0 a motion log wants -- and AX=0001 once afterwards, because
  AX=0000 leaves the cursor hidden. Nothing else. Not 0004 (position), not
  0007/0008 (range), not 0009/000A (cursor shape), not 000C (callback), not
  000F (DEFINE MICKEY/PIXEL RATIO) or 001A (sensitivity).

  Motion evidence is AX=0003 (position/buttons/wheel), AX=000B (mickey counters,
  "since last call") and AX=0005/0006 (press/release counts, "since last call").
  A nonzero mickey count or a rising press count with this probe running can
  only have come from the device.

  WHEEL API (CuteMouse WHEELAPI.TXT v1.0; also VMMouse, 4DOS, PDCurses, DN,
  Arachne, Star Commander): AX=0011 returns AX=574Dh ('WM') on a driver that
  speaks it, CX bit 0 = a wheel is attached; AX=0003 then returns BL=buttons and
  BH=8-bit signed wheel delta (positive = rolled down/away) and clears the
  counter. AX=0011 is SAFE to probe on any driver: it is unassigned in RBIL, so
  one that does not implement it leaves the registers alone and AX stays 0011h.
  Wheel *clicks* arrive as middle-button (bit 2) presses, not as a wheel value.
  CuteMouse is GPL-2.0: its published API document is the interface contract,
  none of its code is copied here (clean-room, same rule as FreeDOS EDIT).

  N mode (`MPROBE C:\X.LOG N`) skips AX=0000/0001, so the probe then writes
  NOTHING at all. Use it when the question is about driver state the app did not
  set: AX=0000 is a RESET, and it restores the driver's default cursor range, so
  a run that calls it cannot observe a range clamp made by an earlier program.

  Build: ppcross8086 -Tmsdos -WmLarge -CX -XX -Mobjfpc \
           -Fu<rtl> -Fu<rtl-console> -oMPROBE.EXE mprobe.pas
  Use:   MPROBE [logfile] [N]   default A:\MPROBE.LOG; samples ~25 s then exits.
         Any key ends it early. One short line on stdout.
}
program mprobe;
{$mode objfpc}{$H+}
uses Dos;

const
  SAMPLE_EVERY = 2;        { ticks between log lines: ~110 ms }
  RUN_TICKS    = 450;      { ~25 s at 18.2 Hz }

var
  ResAX, ResBX, ResCX, ResDX, ResDI, ResES: Word;   { last Intr($33) result }

procedure C33(n: Word);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := n;
  Intr($33, r);
  ResAX := r.AX; ResBX := r.BX; ResCX := r.CX; ResDX := r.DX;
  ResDI := r.DI; ResES := r.ES;
end;

procedure C33B(n, b: Word);
var r: Registers;
begin
  FillChar(r, SizeOf(r), 0);
  r.AX := n;
  r.BX := b;
  Intr($33, r);
  ResAX := r.AX; ResBX := r.BX; ResCX := r.CX; ResDX := r.DX;
  ResDI := r.DI; ResES := r.ES;
end;

{ ---- tiny formatting helpers: no SysUtils on this target (rules.md) ---- }

function SNum(n: LongInt): String;
var neg: Boolean; u: LongWord; i: Integer;
    buf: array[0..11] of Char;
begin
  neg := n < 0;
  if neg then u := LongWord(-(n + 1)) + 1 else u := LongWord(n);
  i := 0;
  repeat
    buf[i] := Chr(Ord('0') + LongWord(u mod 10));
    u := u div 10;
    Inc(i);
  until u = 0;
  if neg then begin buf[i] := '-'; Inc(i); end;
  SNum := '';
  while i > 0 do begin Dec(i); SNum := SNum + buf[i]; end;
end;

function HW(w: Word): String;      begin HW := HexStr(w, 4); end;
function SB(b: Byte): String;      begin SB := HexStr(b, 2); end;
function YesNo(b: Boolean): String; begin if b then YesNo := 'Y' else YesNo := 'N'; end;

{ A Word field carrying a signed byte (BH = the WheelAPI wheel delta). }
function Sgn8(w: Word): LongInt;
var b: Byte;
begin
  b := Byte(w);
  if b > 127 then Sgn8 := LongInt(b) - 256 else Sgn8 := b;
end;

{ A Word field carrying a signed word (mickey counters, wheel BX=-1). }
function Sgn16(w: Word): LongInt;
begin
  if w > 32767 then Sgn16 := LongInt(w) - 65536 else Sgn16 := LongInt(w);
end;

function AbsI(n: LongInt): LongInt;
begin
  if n < 0 then AbsI := -n else AbsI := n;
end;

var
  LogPath: string;
  f: Text;

procedure Log(const s: String);
begin
  Assign(f, LogPath);
  {$I-} Append(f); {$I+}
  if IOResult <> 0 then Rewrite(f);
  WriteLn(f, s);
  Close(f);
end;

var
  rk: Registers;
  vofs, vseg: Word;
  first: Byte;
  PureRead: Boolean;
  wheelapi, wheeldrv: Boolean;
  t0, tcur: Word;
  samples, skip: Word;
  x, y, btn, mkx, mky, lpc, rpc, lrc: Word;
  whl, maxwhl: LongInt;
  lox, hix, loy, hiy: Word;
  totlpc, totrpc: LongInt;
  moved, sawkey: Boolean;
  px, py: Word;
  s: String;
  p: Word;
  c: Byte;
  cs: String;

begin
  LogPath := 'A:\MPROBE.LOG';
  PureRead := False;
  if ParamCount >= 1 then LogPath := ParamStr(1);
  if (ParamCount >= 2) and ((ParamStr(2) = 'N') or (ParamStr(2) = 'n')) then
    PureRead := True;

  vofs := PWord(Ptr($0000, $00CC))^;
  vseg := PWord(Ptr($0000, $00CE))^;
  first := 0;
  if (vseg <> 0) or (vofs <> 0) then first := PByte(Ptr(vseg, vofs))^;

  Log('MPROBE1 MODE=' + YesNo(PureRead));
  Log('IVT33=' + HW(vseg) + ':' + HW(vofs) + ' FIRSTBYTE=' + SB(first));
  if ((vseg = 0) and (vofs = 0)) or (first = $C3) then
  begin
    { RBIL's own precondition: INT 33 may be uninitialised on an old mouseless
      box, and calling into a null vector or an IRET stub is what crashes it. }
    Log('RESULT=NO DRIVER');
    WriteLn('MPROBE: no mouse driver (vector ', HW(vseg), ':', HW(vofs), ')');
    Exit;
  end;

  if PureRead then
  begin
    { No AX=0000: it is a RESET and it clears any range clamp made earlier, which
      is the state some questions are about. The vector sanity check above is the
      whole precondition, so the reads below are safe without it. }
    Log('AX00 SKIPPED (N mode: no writes at all)')
  end
  else
  begin
    C33($0000);
    Log('AX00 AX=' + HW(ResAX) + ' BX=' + HW(ResBX));
    if ResAX <> $FFFF then
    begin
      Log('RESULT=DRIVER DID NOT CLAIM (AX00=' + HW(ResAX) + ')');
      WriteLn('MPROBE: driver did not answer AX=0000');
      Exit;
    end;
    { AX=0000 leaves the cursor hidden; show it so the run is visible }
    C33($0001);
  end;

  C33($0011);
  wheelapi := (ResAX = $574D);
  wheeldrv := wheelapi and ((ResCX and 1) <> 0);
  Log('AX11 AX=' + HW(ResAX) + ' BX=' + HW(ResBX) + ' CX=' + HW(ResCX) +
      ' DX=' + HW(ResDX) + ' WHEELAPI=' + YesNo(wheelapi) +
      ' WHEELDEV=' + YesNo(wheeldrv));

  C33($0024);   { BX=0 is the documented existence probe; AX=FFFF on error }
  Log('AX24 AX=' + HW(ResAX) + ' ver=' + SB(Hi(ResBX)) + '.' + SB(Lo(ResBX)) +
      ' type=' + SB(Hi(ResCX)) + ' irq=' + SB(Lo(ResCX)) +
      ' (type 1=bus 2=serial 4=PS2; irq 0=PS2 else IRQn)');

  { Max virtual coordinates -- the cell-size calibration source. Never
    AX=0007/0008, which are the range WRITES. }
  C33($0026);
  Log('AX26 AX=' + HW(ResAX) + ' BX=' + HW(ResBX) + ' maxx=' + HW(ResCX) +
      ' maxy=' + HW(ResDX));
  if (ResCX > 0) and (ResDX > 0) then
    Log('AX26 CELLX=' + SNum((LongInt(ResCX) + 1) div 80) +
        ' CELLY=' + SNum((LongInt(ResDX) + 1) div 25));

  C33($004D);   { ES:DI -> ASCIZ copyright string (DI, not DX -- RBIL) }
  cs := '';
  if (ResES <> 0) and (ResDI <> 0) then
  begin
    p := ResDI;
    while Length(cs) < 64 do
    begin
      c := PByte(Ptr(ResES, p))^;
      if c = 0 then Break;
      if (c >= 32) and (c < 127) then cs := cs + Chr(c);
      Inc(p);
    end;
  end;
  Log('AX4D ES:DI=' + HW(ResES) + ':' + HW(ResDI) + ' S=' + cs);

  C33B($0005, $FFFF);   { WheelAPI: BX=-1 asks for the 16-bit wheel counter }
  Log('AX05m1 AX=' + HW(ResAX) + ' BX=' + SNum(Sgn16(ResBX)) +
      ' CX=' + HW(ResCX) + ' DX=' + HW(ResDX));

  { ---- live sampling: with this probe running, any change came from the device ---- }
  lox := $FFFF; hix := 0; loy := $FFFF; hiy := 0;
  maxwhl := 0; totlpc := 0; totrpc := 0;
  moved := False; sawkey := False;
  samples := 0; skip := 0; px := 0; py := 0;
  t0 := PWord(Ptr($0040, $006C))^;
  tcur := t0;
  Log('SAMPLE tick x y btn whl mkx mky lp rp lr');

  repeat
    FillChar(rk, SizeOf(rk), 0);
    rk.AX := $0100;                 { INT 16h status: ZF set = no key pending }
    Intr($16, rk);
    if (rk.Flags and fZERO) = 0 then sawkey := True;

    C33($0003);
    x := ResCX; y := ResDX; btn := ResBX and $FF; whl := Sgn8(ResBX shr 8);
    C33($000B);
    mkx := ResCX; mky := ResDX;
    C33B($0005, 0);  lpc := ResBX;
    C33B($0005, 1);  rpc := ResBX;
    C33B($0006, 0);  lrc := ResBX;

    if (mkx <> 0) or (mky <> 0) then moved := True;
    if x < lox then lox := x;
    if x > hix then hix := x;
    if y < loy then loy := y;
    if y > hiy then hiy := y;
    if AbsI(whl) > maxwhl then maxwhl := AbsI(whl);
    totlpc := totlpc + lpc;
    totrpc := totrpc + rpc;

    Inc(skip);
    if skip >= SAMPLE_EVERY then
    begin
      skip := 0;
      Inc(samples);
      s := 'S ' + SNum(Word(tcur - t0)) +
           ' x=' + SNum(x) + ' y=' + SNum(y) +
           ' btn=' + SNum(btn) + ' whl=' + SNum(whl) +
           ' mkx=' + SNum(Sgn16(mkx)) + ' mky=' + SNum(Sgn16(mky)) +
           ' lp=' + SNum(lpc) + ' rp=' + SNum(rpc) + ' lr=' + SNum(lrc);
      if (px <> x) or (py <> y) then s := s + ' MOVED';
      px := x; py := y;
      Log(s);
    end;

    tcur := PWord(Ptr($0040, $006C))^;
  until sawkey or (Word(tcur - t0) >= RUN_TICKS);

  if sawkey then Log('ENDED BY KEY');
  Log('SUMMARY samples=' + SNum(samples) +
      ' moved=' + YesNo(moved) +
      ' x=' + SNum(lox) + '..' + SNum(hix) +
      ' y=' + SNum(loy) + '..' + SNum(hiy) +
      ' maxwhl=' + SNum(maxwhl) +
      ' presses=' + SNum(totlpc) + '/' + SNum(totrpc) +
      ' wheelapi=' + YesNo(wheelapi) + ' wheeldev=' + YesNo(wheeldrv));
  if moved or (totlpc > 0) or (totrpc > 0) then
    Log('RESULT=EVENTS SEEN')
  else
    Log('RESULT=NO EVENTS (probe wrote no position, no range, no sensitivity)');

  WriteLn('MPROBE done -> ', LogPath);
end.
