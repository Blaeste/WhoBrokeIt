"""Draws the windows in sim/out/<locale>_<style>.html (ignored by git), and as images with Edge if it is there.
Usage: python sim/render.py [folder of the images]      (needs "pip install lupa")
"""
import os, subprocess, sys
from lupa.lua51 import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

os.makedirs(ROOT + "/sim/out", exist_ok=True)
for locale in ("enUS", "frFR"):
    for style in ("classic", "modern"):
        page = "%s/sim/out/%s_%s.html" % (ROOT, locale, style)
        L = LuaRuntime(encoding="utf-8")
        L.eval("function(root, ...) assert(loadfile(root .. '/sim/render.lua'))(root, ...) end")(ROOT, locale, style, page)
        print(page)
        if len(sys.argv) > 1 and os.path.exists(EDGE):
            image = os.path.abspath("%s/wbi_%s_%s.png" % (sys.argv[1], locale, style))
            subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--window-size=3200,20000",
                "--user-data-dir=" + os.path.abspath(sys.argv[1] + "/edge"), "--screenshot=" + image, "file:///" + page],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=90)
            print(image)
