"""Shared plumbing for the screen gates. No gate script hardcodes a path again.

Every value has an environment override, and every default is the value the
harness has always used, so running a gate from the repo behaves exactly like
running it out of the container's /root:

  GATE_API         automation webserver base URL   (default http://localhost:8386/api/v1)
  GATE_TOKEN_FILE  webserver bearer-token file     (default the container's api_token path)
  GATE_OUT         where dumps land                (default /tmp)

The gates compare a raw 0xB800 text-mode page (4000 bytes, characters and
attributes interleaved) against a golden in tests/golden/. raw[0::2] is the
character plane, raw[1::2] the attribute plane, so a comparison covers colour as
well as glyphs -- strictly stronger than a screenshot and needs no vision pass.
"""
import json
import os
import time
import urllib.error
import urllib.request

BASE = os.environ.get("GATE_API", "http://localhost:8386/api/v1")
OUT = os.environ.get("GATE_OUT", "/tmp")
_TOKEN_FILE = os.environ.get(
    "GATE_TOKEN_FILE",
    "/root/.config/dosbox-automation/webserver/api_token",
)

def token():
    """The webserver bearer token, read fresh from disk.

    The stack rewrites that file every time it starts, so a value captured at import
    goes stale the moment a run restarts the guest: the server then answers 401 to
    every later call, which looks exactly like a guest that stopped accepting keys.
    A 2026-12-24 bench session died that way after its disk swap -- 20 minutes of
    waiting, and no log at the end.
    """
    if os.path.exists(_TOKEN_FILE):
        with open(_TOKEN_FILE) as _fh:
            return _fh.read().strip()
    return os.environ.get("GATE_TOKEN", "")   # remote container: GATE_TOKEN wins


def _auth():
    return {"Authorization": "Bearer " + token(), "Host": "localhost"}


def post(path, obj, tries=3):
    """POST JSON. 409 means the guest is busy, so back off and retry; 401 means the
    token rotated under us, so re-read it (token() already does) and try again."""
    for _ in range(tries):
        try:
            req = urllib.request.Request(
                BASE + path,
                data=json.dumps(obj).encode(),
                headers=dict(_auth(), **{"Content-Type": "application/json"}),
                method="POST",
            )
            return urllib.request.urlopen(req, timeout=30).read().decode()
        except urllib.error.HTTPError as exc:
            if exc.code in (401, 409):
                time.sleep(3)
                continue
            print("SEQ FAIL", path, exc.code, exc.read().decode()[:300])
            return None
    print("SEQ STUCK", path, "after", tries, "tries")
    return None


def get(path, tries=3):
    for _ in range(tries):
        try:
            req = urllib.request.Request(BASE + path, headers=_auth())
            return urllib.request.urlopen(req, timeout=30).read()
        except urllib.error.HTTPError as exc:
            if exc.code in (401, 409):
                time.sleep(3)
                continue
            raise
    raise RuntimeError("GET " + path + " still " + str(exc.code) + " after retries")


def text():
    """The guest's visible text screen, as the webserver renders it."""
    return json.loads(get("/video/text").decode())["text"]


def video_page():
    """Raw 0xB800 text page: 4000 bytes, char/attribute interleaved."""
    return get("/memory/0xB800/0/4000")


def K(key, t, hold=60):
    """One key press at time t (ms into the sequence), released after `hold`."""
    return [
        {"t": t, "type": "key", "key": key, "pressed": True},
        {"t": t + hold, "type": "key", "key": key, "pressed": False},
    ]


def press(k, hold=60):
    """One key press at t=0 released after `hold` ms -- K() at the start of a sequence."""
    return K(k, 0, hold)


def wait_for(sub, budget, label=""):
    """Poll the text screen for `sub`, 2 s apart, up to `budget` seconds."""
    t0 = time.time()
    while time.time() - t0 < budget:
        if sub in text():
            return True
        time.sleep(2)
    print("[%s] not seen: %r" % (label, sub))
    return False


def wait_prompt(budget=90):
    """Wait for the DOS prompt on the last non-blank screen line."""
    t0 = time.time()
    while time.time() - t0 < budget:
        lines = [ln.rstrip() for ln in text().split("\n") if ln.strip()]
        if lines and lines[-1].strip() == "C>":
            return True
        time.sleep(3)
    return False


def settle_dump(path, maxpolls=8):
    """Write the video page once two consecutive reads agree.

    Late key delivery and repaint lag both show up as a page that is still
    changing, so a dump taken immediately can record a half-painted frame and
    blame it on the change under test.
    """
    prev = None
    for _ in range(maxpolls):
        time.sleep(2)
        mem = video_page()
        if mem == prev:
            with open(path, "wb") as fh:
                fh.write(mem)
            return mem
        prev = mem
    with open(path, "wb") as fh:
        fh.write(prev)
    print("UNSTABLE after %d polls: %s" % (maxpolls, path))
    return prev


# Characters the API has no bare key name for: they need left shift held with the
# unshifted key. A name asked for directly is rejected outright -- `KBD__` comes back
# as "Unknown key", the whole launch sequence is refused with a 400, and the run
# reports landed=0 as though the application had failed to start (measured 2026-12-25
# on a command line naming C:\V_BASE.EXE). Add to this table, never work around it by
# renaming files.
SHIFTED = {":": "KBD_semicolon", "_": "KBD_minus"}


def type_line(text_to_type, t0=0, hold=40, gap=70):
    """Key events for a command line, shifted characters included."""
    ev, t = [], t0
    for ch in text_to_type:
        if ch in SHIFTED:
            ev += [
                {"t": t, "type": "key", "key": "KBD_leftshift", "pressed": True},
                {"t": t + 80, "type": "key", "key": SHIFTED[ch], "pressed": True},
                {"t": t + 140, "type": "key", "key": SHIFTED[ch], "pressed": False},
                {"t": t + 220, "type": "key", "key": "KBD_leftshift", "pressed": False},
            ]
            t += 300
            continue
        key = {
            "\\": "KBD_backslash",
            ".": "KBD_period",
            " ": "KBD_space",
        }.get(ch, "KBD_" + ch.lower())
        ev += K(key, t, hold)
        t += gap
    ev += K("KBD_enter", t + 100)
    return ev


def launch(disk, cmdline, dismiss_welcome=True):
    """Swap A:, run `cmdline`, and clear the welcome box.

    A swap issued while the stack is still initialising answers {"status":"ok"}
    but never reaches the guest, so the caller must have waited for the prompt
    first (wait_prompt) and should verify the fixture afterwards.
    """
    print(post("/drive/swap", {"drive": "A", "image": disk}))
    time.sleep(2)
    if post("/input/sequence", {"events": type_line(cmdline)}) is None:
        print("LAUNCH SEQ REJECTED")
        return False
    time.sleep(3)
    if dismiss_welcome:
        if wait_for("build", 45, "welcome"):
            post("/input/sequence", {"events": K("KBD_esc", 0)})
            time.sleep(2)
        else:
            print("NO APP TEXT; screen now:")
            for ln in text().split("\n")[:6]:
                print("  |", ln[:78])
            return False
    return True
