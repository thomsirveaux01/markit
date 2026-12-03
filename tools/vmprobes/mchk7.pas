{ mchk7.pas - DEFECTIVE, DO NOT RUN. Use mprobe.pas.

  It is NOT read-only: AX=0007 and AX=0008 (called here with CX=DX=0 under the
  belief they read the cursor range) are the range WRITES -- DEFINE
  horizontal/vertical cursor position range, per RBIL M-330007/08, the Microsoft
  Mouse Programmer's Reference functions 7/8 and CTMOUSE's dispatch table
  (hrange_07/vrange_08). So this probe clamps the driver cursor to (0,0) on every
  run, can never observe motion, and reports exactly the "no motion" signature it
  was written to rule out. Kept only so an old log can be recognised for what it
  is: any motion result from mchk1-mchk7 is void.

  MCHK1-5 also called AX=0000 (Reset Mouse System: zeroes the counters,
  recentres, restores the default range) and MCHK6 called AX=000C, which SETS the
  position. mprobe.pas writes nothing at all in N mode.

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
