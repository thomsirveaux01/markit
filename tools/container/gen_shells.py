#!/usr/bin/env python3
"""Generate the old/new rmtest shells + fixtures for the phase-4 diff gate."""
import sys
sys.path.insert(0, "/root/rmdiff/tools")
import rmtest_diff as R

old_src = open("/root/rmdiff/head_markit.pas", encoding="utf-8").read()
new_src = open("/root/perfsrc/dos/markit.pas", encoding="utf-8").read()

for ver, src in (("old", old_src), ("new", new_src)):
    rm = R.slice_src(src, R.RM_START, R.RM_END)
    glob = ""
    if R.GLOBALS_START in src:
        glob = R.slice_src(src, R.GLOBALS_START, R.RM_START)
    pas = R.build_shell(rm, glob, R.slice_src(src, *R.HELP_A), R.slice_src(src, *R.HELP_B))
    open("/root/rmdiff/rm_%s.pas" % ver, "w").write(pas)
    print(ver, "shell", len(pas), "bytes")

open("/root/rmdiff/synth.md", "w", encoding="utf-8").write(R.synth_text)
print("synth fixture written")
