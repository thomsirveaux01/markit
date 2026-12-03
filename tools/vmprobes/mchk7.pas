{ mchk7.pas - PURELY READ-ONLY INT 33h probe. Nothing here writes driver state.

  History of why: MCHK1-5 called AX=0000 (Reset Mouse System), which zeroes the
  counters and recentres the cursor -- they reset what they measured. MCHK6
  dropped AX=0000 but still called AX=000C, which SETS the cursor position. Both
  destroy the thing being read. AX=0003 / 0007 / 0008 / 0026 are read-only; this
  probe uses nothing else, so a position change between two runs can only have
  come from motion.

  TICK (BIOS clock, 0040:006C) is printed to prove the read is a fresh frame and
  not a stale screen.

  Build: ppcross8086 -Tmsdos -WmLarge -CX -XX -Fu<rtl> -Fu<rtl-console>
                     -oMCHK7.EXE mchk7.pas
}
program mchk7;
uses Dos;
var
  r: Registers;
  vofs, vseg: Word;

  procedure Call(n: Word);
  begin
    FillChar(r, SizeOf(r), 0);
    r.AX := n;
    Intr($33, r);
  end;

begin
  vofs := MemW[$0000:$00CC];
  vseg := MemW[$0000:$00CE];
  WriteLn('M7 IVT33=', HexStr(vseg,4), ':', HexStr(vofs,4));
  WriteLn('M7 TICK=', MemW[$0040:$006C]);
  Call(3);
  WriteLn('M7 POS X=', r.CX, ' Y=', r.DX, ' VIS=', r.BH);
  Call(7);
  WriteLn('M7 LCLK=', r.DX);
  Call(8);
  WriteLn('M7 RCLK=', r.DX);
  Call($26);
  WriteLn('M7 ACT=', r.DX);
  WriteLn('M7 TICK2=', MemW[$0040:$006C]);
end.
