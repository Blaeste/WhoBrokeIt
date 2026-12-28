"""Runs every tests/test_*.lua (each in a new Lua 5.1), and checks the files.
Usage: python tests/run.py [part of a name]      (needs "pip install lupa")

In a test: NewGame(options) (see sim/game.lua), Test(name, fn), eq(got, wanted, what), ROOT
"""
import glob, os, re, sys, time
from concurrent.futures import ProcessPoolExecutor
from lupa.lua51 import LuaRuntime, LuaError

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")
ADDON = ROOT + "/!WhoBrokeIt"
PRELUDE = r'''
ROOT, SHARD, SHARDS = ...
CHECKS, FAILS, TESTS = 0, {}, 0
local realError, realTostring, trace = error, tostring, debug.traceback
function eq(got, wanted, what)
    CHECKS = CHECKS + 1
    if got ~= wanted then realError((what or "value") .. ": got " .. realTostring(got) .. ", wanted " .. realTostring(wanted), 2) end
end
function Test(name, fn)
    TESTS = TESTS + 1
    if TESTS % SHARDS ~= SHARD then return end          -- another process runs this one
    local ok, err = xpcall(fn, trace)
    if not ok then FAILS[#FAILS + 1] = name .. "\n    " .. realTostring(err) end
end
assert(loadfile(ROOT .. "/sim/game.lua"))(ROOT)
'''


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def check_files():
    bad = []
    listed = [l.strip().replace("\\", "/") for l in read(ADDON + "/!WhoBrokeIt.toc").splitlines() if l.strip() and l[0] != "#"]
    real = {os.path.relpath(p, ADDON).replace("\\", "/") for p in glob.glob(glob.escape(ADDON) + "/**/*.lua", recursive=True)}
    bad += ["in the .toc but missing: " + f for f in listed if f not in real] + ["not in the .toc: " + f for f in real - set(listed)]
    used, known = {}, {}
    text = r'L\["((?:[^"\\]|\\.)*)"\]'
    compiles = LuaRuntime(encoding="utf-8").eval("function(s, n) local f, e = loadstring(s, n) return e end")
    for f in sorted(real):
        source = read(ADDON + "/" + f)
        err = compiles(source, "@" + f)
        if err:
            bad.append(err)
        if f.startswith("Locales/"):
            for key, value in re.findall(r'^\s*' + text + r'\s*=\s*"((?:[^"\\]|\\.)*)"', source, re.M):
                if key in known:
                    bad.append("translated twice: " + key)
                known[key] = value
        else:
            for key in re.findall(r'\b' + text, re.sub(r"--[^\n]*", "", source)):
                used.setdefault(key, f)
    bad += ["no French text (%s): %s" % (used[k], k) for k in used if k not in known]
    bad += ["French text never used: " + k for k in known if k not in used]
    form = lambda s: re.findall(r"%[\d.]*[sdf]", s.replace("%%", ""))
    bad += ["the %s of the French text differ: " + k for k in known if form(k) != form(known[k])]
    return bad


SLOW = {"test_finder.lua": 50}        # split: one process for each Test()


def run_test(job):
    path, shard, shards = job
    start = time.time()
    L = LuaRuntime(encoding="utf-8")
    try:
        L.execute(PRELUDE, ROOT, shard, shards)
        L.eval("function(p) assert(loadfile(p))() end")(path)
        fails = [str(f) for f in L.eval("FAILS").values()]
    except LuaError as e:
        fails = [str(e)]
    return path, L.eval("CHECKS") or 0, fails, time.time() - start


def main():
    part = sys.argv[1] if len(sys.argv) > 1 else ""
    paths = [p.replace("\\", "/") for p in sorted(glob.glob(ROOT + "/tests/test_*.lua")) if part in os.path.basename(p)]
    jobs = [(p, i, SLOW.get(os.path.basename(p), 1)) for p in paths for i in range(SLOW.get(os.path.basename(p), 1))]
    jobs.sort(key=lambda j: j[2] == 1)                          # the long ones first
    done, total, failed = {}, 0, 0
    with ProcessPoolExecutor(max_workers=min(12, max(2, (os.cpu_count() or 2) - 4))) as pool:      # a file never sees another one
        for path, n, fails, seconds in pool.map(run_test, jobs):
            old = done.get(path, (0, [], 0))
            done[path] = old[0] + n, old[1] + fails, max(old[2], seconds)
    for path in paths:
        n, fails, seconds = done[path]
        total, failed = total + n, failed + len(fails)
        print("%-28s %5d checks %5.1f s%s" % (os.path.basename(path), n, seconds, "".join("\n  FAIL " + f for f in fails)))
    if not part:
        bad = check_files()
        failed += len(bad)
        print("\n".join(["files: " + ("ok" if not bad else "")] + ["  FAIL " + b for b in bad]))
    print("%d checks, %d failed" % (total, failed))
    sys.exit(1 if failed or not total else 0)


if __name__ == "__main__":
    main()
