import sys, os
src = '/root/stage/markit.pas'
dst = '/root/appt/markit.pas'
os.makedirs('/root/appt', exist_ok=True)
s = open(src).read()

# 1. a tiny file logger (append+close per line: gotcha 21) inserted before ExportHtml
hook_helper = """
{ TEST-ONLY, never committed: one fresh file per step so a hard death still
  leaves a readable trace. }
procedure TestLog(const fname, line: string);
var lf: text;
begin
  {$I-}
  Assign(lf, fname); Rewrite(lf);
  if IoResult = 0 then begin WriteLn(lf, line); Close(lf); IoResult; end;
  {$I+}
end;

function ExportHtml(const path: string): Boolean;"""
assert s.count("function ExportHtml(const path: string): Boolean;") == 1
s = s.replace("function ExportHtml(const path: string): Boolean;", hook_helper)

# 2. /X must not be mistaken for a file argument
old = """                      (ParamStr(i) = '/P') or (ParamStr(i) = '/p') or
                      (ParamStr(i) = '/B') or (ParamStr(i) = '/b'));"""
new = """                      (ParamStr(i) = '/P') or (ParamStr(i) = '/p') or
                      (ParamStr(i) = '/B') or (ParamStr(i) = '/b') or
                      (ParamStr(i) = '/X') or (ParamStr(i) = '/x'));"""
assert s.count(old) == 1
s = s.replace(old, new)

# 3. the hook: run the REAL ExportHtml, then report, then prove the app survived
old2 = """  if PerfOn then
  begin
    BootMs := TicksToMs10Per(BiosTicks - BootTicks, 1);"""
new2 = """  for i := 1 to ParamCount do
    if (ParamStr(i) = '/X') or (ParamStr(i) = '/x') then
    begin
      TestLog('C:\\XA.LOG', 'loaded, exporting');
      if ExportHtml('C:\\XOUT.HTM') then
        TestLog('C:\\XB.LOG', 'EXPORT OK')
      else
        TestLog('C:\\XB.LOG', 'EXPORT FAIL kind=' + IntToStr(Ord(ExportErrKind)) +
                ' name=' + ExportErrName + ' msg=' + ExportFailMsg);
      TestLog('C:\\XC.LOG', 'app still alive after export');
      Halt(0);
    end;
  if PerfOn then
  begin
    BootMs := TicksToMs10Per(BiosTicks - BootTicks, 1);"""
assert s.count(old2) == 1
s = s.replace(old2, new2)
open(dst, 'w').write(s)
print("patched ->", dst, len(s), "bytes")
