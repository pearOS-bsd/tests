#!/usr/bin/env python3
"""check.py SHOT.png [mode]: verify a picture of the pearOS screen (1280x800) taken while run.sh's pair is on screen.

mode "pair" (default): ctxb's window (frame 200,200 400x300 in AppKit coordinates, content 400x300) hosts the layer of
ctxa's remote context: a red 300x200 layer with a blue 100x60 sub-layer at 20,20.  The picture must show the red area
and the blue box inside the window, and NO copy of the context anywhere else (a remote context is shown only inside its
CALayerHost; before 2026-12-18 pearOS drew a second copy at the bottom left of the screen).
mode "page": wkwin's WKWebView page (red background, a blue 300x150 box at 40,40) inside a window at 100,100 600x400.
Prints one line per check; exit 1 when a check fails."""
import sys
from PIL import Image

def near(px, want, tol=40):
    return all(abs(a - b) <= tol for a, b in zip(px[:3], want))

def selftest():
    """CI: the checks accept a good picture and reject a picture with the stray copy."""
    import os, subprocess, tempfile
    good = Image.new("RGB", (1280, 800), (60, 90, 140))
    for x in range(250, 550):
        for y in range(350, 550):
            good.putpixel((x, y), (255, 40, 0))
    for x in range(270, 370):
        for y in range(470, 530):
            good.putpixel((x, y), (10, 40, 255))
    bad = good.copy()
    for x in range(0, 300):
        for y in range(600, 800):
            bad.putpixel((x, y), (255, 40, 0))
    d = tempfile.mkdtemp()
    for name, im, want in (("good", good, 0), ("bad", bad, 1)):
        p = os.path.join(d, name + ".png")
        im.save(p)
        r = subprocess.run([sys.executable, "-I", os.path.abspath(__file__), p, "pair"], capture_output=True, text=True)
        print(name, "exit", r.returncode, "want", want)
        if r.returncode != want:
            sys.exit(1)
    print("selftest ok")
    sys.exit(0)

def main():
    if sys.argv[1] == "--selftest":
        selftest()
    path = sys.argv[1]
    mode = sys.argv[2] if len(sys.argv) > 2 else "pair"
    im = Image.open(path).convert("RGB")
    w, h = im.size
    ok = True
    def check(name, cond):
        nonlocal ok
        print(("PASS " if cond else "FAIL ") + name)
        ok = ok and cond
    red, blue = (255, 40, 0), (10, 40, 255)
    if mode == "pair":
        # window content origin on screen: x 200, y 800-200-300 = 300 top (title bar 28 included in the picture: content top ~ 300)
        check("red area inside the host window", near(im.getpixel((400, 380)), red, 60))
        check("blue sub-layer inside the host window", near(im.getpixel((300, 500)), blue, 60))
        # the stray copy: bottom-left 300x200 of the screen (0,600)..(300,800), away from the window and the Dock
        stray = sum(1 for x in range(5, 90, 9) for y in range(610, 700, 9) if near(im.getpixel((x, y)), red, 60))
        check("no second copy of the context on the screen (%d red samples at the bottom left)" % stray, stray == 0)
    else:
        check("page: red background in the window", near(im.getpixel((120, 330)), red, 60) or near(im.getpixel((120, 480)), red, 60))
        found_blue = sum(1 for x in range(140, 440, 20) for y in range(140, 520, 20) if near(im.getpixel((x, y)), blue, 60))
        check("page: blue box drawn (%d samples)" % found_blue, found_blue >= 5)
    sys.exit(0 if ok else 1)

main()
