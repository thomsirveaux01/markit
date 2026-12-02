import subprocess

FPC = "/root/fpc-dos/bin/ppcross8086"
def units(mm):
    u = f"8086-{mm}"
    return [f"-Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/{u}/rtl",
            f"-Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/{u}/rtl-console",
            f"-Fu/root/fpc-dos/lib/fpc/3.2.2/units/msdos/{u}/rtl-extra"]

# absolute-array video access in all models
t3 = """program t3;
{$mode objfpc}
var
  B800: array[0..1999] of Word absolute $B800:$0000;
begin
  B800[0] := $0748;
  B800[1999] := $0721;
end.
"""
for mm in ("tiny", "small", "compact", "medium", "large"):
    open("/root/t3.pas", "w").write(t3)
    r = subprocess.run([FPC, "-Tmsdos", "-Wm" + mm, "-CX", "-XX"] + units(mm) + ["-o/root/t3.exe", "/root/t3.pas"],
                       capture_output=True, text=True)
    if "Fatal" not in r.stdout:
        print(f"{mm:8s} absolute-array video write -> OK")
    else:
        lines = [l for l in r.stdout.splitlines() if "Error" in l or "Fatal" in l]
        print(f"{mm:8s} absolute-array video write -> FAIL: {lines[0][:70] if lines else '?'}")
