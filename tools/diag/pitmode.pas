{ pitmode — what PIT channel 0 is actually doing on this guest.

  Nothing here needs a time reference. The 8253's counting element (CE) is read
  directly, and two things are counted over a fixed number of BIOS ticks:

    reloads per tick   how many times the CE jumps back up to its holding value
    counts  per tick   how many CE steps it consumes

  Mode 2 (rate generator) gives 1 reload and 65,536 counts per tick.
  Mode 3 (square wave — what the IBM BIOS programs channel 0 to) gives 2 reloads
  and 131,072 counts per tick, because the CE is decremented by 2 per input clock
  and reloaded twice per output period.

  Why this exists: DiaryElapsed10 converts the latched count to time assuming
  119.3182 counts per 0.1 ms, i.e. mode 2. If the guest is in mode 3 the sub-tick
  term is counted at double rate and half of every wrap is thrown away, which
  inflates a short measurement and not a long one. That is the only way the
  sustained logs can report more total service time than the run's own tick span,
  which is what they do — 8 runs out of 8.

  Build (build container):
    $FPC -Tmsdos -WmTiny -O2 -oPITMODE.COM tools/diag/pitmode.pas
  Run in the guest from the test floppy:  A:\PITMODE.COM
}
program pitmode;

const
  WATCH_TICKS = 32;   { ~1.76 s at 54.925 ms per tick }

function LatchedCount: Word;
begin
  Port[$43] := $00;                 { counter 0, latch command, binary }
  LatchedCount := Port[$40] or (Word(Port[$40]) shl 8);
end;

function TickWord: Word;
begin
  { MemW[seg:ofs] takes an absolute segment; Ptr()/PWord is a far-pointer cast the
    tiny model refuses. }
  TickWord := MemW[$0040:$006C];
end;

var
  t0, t1: Word;
  prev, cur: Word;
  reloads: LongInt;
  consumed: LongInt;
  samples: LongInt;
  ticks: Word;
  s: string;
  cpt: LongInt;

  procedure PutLine(const label_: string; value: LongInt);
  begin
    Str(value, s);
    WriteLn(label_, s);
  end;

begin
  t0 := TickWord;
  prev := LatchedCount;
  reloads := 0;
  consumed := 0;
  samples := 0;
  repeat
    cur := LatchedCount;
    if cur <= prev then
      Inc(consumed, LongInt(prev) - LongInt(cur))
    else
    begin
      { The CE went prev -> 0 and was reloaded, then fell to cur. }
      Inc(reloads);
      Inc(consumed, LongInt(prev) + 65536 - LongInt(cur));
    end;
    prev := cur;
    Inc(samples);
    t1 := TickWord;
  until Word(t1 - t0) >= WATCH_TICKS;
  ticks := Word(t1 - t0);

  WriteLn('PITMODE  channel 0 observed over ', WATCH_TICKS, ' BIOS ticks');
  PutLine('ticks observed      = ', ticks);
  PutLine('samples taken       = ', samples);
  PutLine('CE reloads total    = ', reloads);
  PutLine('CE counts consumed  = ', consumed);
  { The two verdict numbers. 1.0/65536 => mode 2. 2.0/131072 => mode 3. }
  PutLine('reloads per tick x100   = ', reloads * 100 div ticks);
  cpt := consumed div ticks;
  PutLine('counts per tick         = ', cpt);
  if cpt > 98304 then
    WriteLn('mode readout: MODE 3 (square wave) -> sub-tick term counts at 2x')
  else if cpt < 32768 then
    WriteLn('mode readout: UNRELIABLE (sampled too slowly to see the CE)')
  else
    WriteLn('mode readout: MODE 2 (rate generator) -> linear, 119.3 counts per 0.1 ms');
end.
