#!/usr/bin/env python3
"""xmouse.py -- inject real X pointer input into the headless Xvfb display.

Why: dosbox-automation's /input/sequence mouse events reach the emulator
(events_scheduled: N) but produce zero motion at the guest driver in every
configuration tried, including mouse_capture=onstart. XTEST events enter the X
server the same way a physical device does, so SDL_GetRelativeMouseState sees
them and DOSBox's serial-mouse path is fed normally.

Uses only libc/libX11/libXtst already in the image (ctypes) -- nothing installed.

  python3 xmouse.py move  <dx> <dy> [count]   relative motion
  python3 xmouse.py abs   <x>  <y>            absolute warp
  python3 xmouse.py click [button] [n]        button press/release
  python3 xmouse.py query                     print pointer screen + coords
"""
import ctypes, ctypes.util, sys, time

DISPLAY = ":99"

x11 = ctypes.CDLL("libX11.so.6")
xtst = ctypes.CDLL("libXtst.so.6")

x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
x11.XFlush.argtypes = [ctypes.c_void_p]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
x11.XDefaultScreen.argtypes = [ctypes.c_void_p]
x11.XQueryPointer.restype = ctypes.c_int
x11.XQueryPointer.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                              ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong),
                              ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int),
                              ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int),
                              ctypes.POINTER(ctypes.c_int)]
xtst.XTestFakeRelativeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int,
                                              ctypes.c_ulong]
xtst.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int,
                                      ctypes.c_ulong]
xtst.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int,
                                      ctypes.c_ulong]


def open_d():
    d = x11.XOpenDisplay(DISPLAY.encode())
    if not d:
        sys.exit("XOpenDisplay(%s) failed" % DISPLAY)
    return d


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd = sys.argv[1]
    d = open_d()

    if cmd == "move":
        dx, dy = int(sys.argv[2]), int(sys.argv[3])
        n = int(sys.argv[4]) if len(sys.argv) > 4 else 1
        for _ in range(n):
            xtst.XTestFakeRelativeMotionEvent(d, dx, dy, 0)
            x11.XFlush(d)
            time.sleep(0.03)
        print("XMOVE %d x (%d,%d) sent" % (n, dx, dy))
    elif cmd == "abs":
        xtst.XTestFakeMotionEvent(d, x11.XDefaultScreen(d),
                                  int(sys.argv[2]), int(sys.argv[3]), 0)
        x11.XFlush(d)
        print("XABS %s %s sent" % (sys.argv[2], sys.argv[3]))
    elif cmd == "click":
        btn = int(sys.argv[2]) if len(sys.argv) > 2 else 1
        n = int(sys.argv[3]) if len(sys.argv) > 3 else 1
        for _ in range(n):
            xtst.XTestFakeButtonEvent(d, btn, 1, 0)
            x11.XFlush(d)
            time.sleep(0.05)
            xtst.XTestFakeButtonEvent(d, btn, 0, 0)
            x11.XFlush(d)
            time.sleep(0.05)
        print("XCLICK btn%d x%d sent" % (btn, n))
    elif cmd == "down":          # hold a button down (for a drag: down, move, up)
        btn = int(sys.argv[2]) if len(sys.argv) > 2 else 1
        xtst.XTestFakeButtonEvent(d, btn, 1, 0)
        x11.XFlush(d)
        print("XDOWN btn%d sent" % btn)
    elif cmd == "up":
        btn = int(sys.argv[2]) if len(sys.argv) > 2 else 1
        xtst.XTestFakeButtonEvent(d, btn, 0, 0)
        x11.XFlush(d)
        print("XUP btn%d sent" % btn)
    elif cmd == "query":
        scr = x11.XDefaultScreen(d)
        # root window of the screen
        XRootWindow = x11.XRootWindow
        XRootWindow.restype = ctypes.c_ulong
        XRootWindow.argtypes = [ctypes.c_void_p, ctypes.c_int]
        root = XRootWindow(d, scr)
        r1 = ctypes.c_ulong(); r2 = ctypes.c_ulong()
        xr = ctypes.c_int(); yr = ctypes.c_int()
        wx = ctypes.c_int(); wy = ctypes.c_int()
        mask = ctypes.c_int()
        x11.XQueryPointer(d, root, ctypes.byref(r1), ctypes.byref(r2),
                          ctypes.byref(xr), ctypes.byref(yr),
                          ctypes.byref(wx), ctypes.byref(wy), ctypes.byref(mask))
        print("XQUERY root=(%d,%d) win=(%d,%d) mask=%d" % (xr.value, yr.value, wx.value, wy.value, mask.value))
    elif cmd == "keys":
        # XTEST keyboard: proves SDL/DOSBox receives X events at all.
        x11.XStringToKeysym.restype = ctypes.c_ulong
        x11.XStringToKeysym.argtypes = [ctypes.c_char_p]
        x11.XKeysymToKeycode.restype = ctypes.c_uint
        x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        text = sys.argv[2]
        for ch in text:
            ks = x11.XStringToKeysym(((("shift_" + ch.lower()) if ch.isupper() else ch)).encode())
            kc = x11.XKeysymToKeycode(d, ks)
            if not kc:
                print("no keycode for %r" % ch); continue
            xtst.XTestFakeKeyEvent(d, kc, 1, 0)
            xtst.XTestFakeKeyEvent(d, kc, 0, 0)
            x11.XFlush(d)
            time.sleep(0.06)
        print("XKEYS %r sent" % text)
    elif cmd == "focus":
        # No window manager on Xvfb: the DOSBox window may never get input focus,
        # and SDL ignores mouse motion for an unfocused window.
        wid = int(sys.argv[2], 16) if len(sys.argv) > 2 else None
        x11.XRaiseWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        x11.XSetInputFocus.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
        x11.XGetInputFocus.restype = ctypes.c_int
        x11.XGetInputFocus.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong),
                                       ctypes.POINTER(ctypes.c_int)]
        f = ctypes.c_ulong(); r = ctypes.c_int()
        x11.XGetInputFocus(d, ctypes.byref(f), ctypes.byref(r))
        print("focus before: 0x%x revert=%d" % (f.value, r.value))
        if wid:
            x11.XRaiseWindow(d, wid)
            x11.XSetInputFocus(d, wid, 1, 0)  # PointerRoot, CurrentTime
            x11.XSync(d, 0)
            x11.XGetInputFocus(d, ctypes.byref(f), ctypes.byref(r))
            print("focus after : 0x%x" % f.value)
    else:
        sys.exit("unknown cmd %r" % cmd)
    x11.XSync(d, 0)
    x11.XCloseDisplay(d)


main()
