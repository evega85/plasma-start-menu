"""python3 test/files_test.py: a path in the search box"""
import json, os, subprocess, sys, tempfile
from urllib.parse import quote
here = os.path.dirname(os.path.abspath(__file__))
with tempfile.TemporaryDirectory() as t:
    t = os.path.realpath(t)
    for f in ("Work/Cabin/site plan.png", "Work/Cabin/site notes.txt", "Old/Cabin/site plan.png", "Other/site plan.png", "Work/Cabin/.hidden", "Work/a.py"):
        os.makedirs(os.path.dirname(f"{t}/{f}"), exist_ok=True); open(f"{t}/{f}", "w").close()
    def go(q, kind="all"):
        o = subprocess.run([sys.executable, "-I", here + "/../package/contents/code/files.py", "search", quote(json.dumps({"folders": [t]})), quote(q), kind],
                           capture_output=True, text=True, env={**os.environ, "XDG_CACHE_HOME": t + "/cache", "HOME": t})
        assert not o.stderr, o.stderr
        return [x["path"][len(t):] for x in json.loads(o.stdout)]
    plan = "/Work/Cabin/site plan.png"
    for q in (t + plan, f"'{t}{plan}'", f'"{t}{plan}" ', "file://" + quote(t + plan), "~" + plan):
        assert go(q) == [plan], (q, go(q))
    assert go(t + plan, "pdf") == [plan] and go(t + plan, "app") == []
    assert go(t + "/Work/a.py:12:3") == ["/Work/a.py"]
    assert go(t + "/Work/Cabin/SITE") == ["/Work/Cabin/site notes.txt", plan]                   # still typing
    assert go(t + "/Work/Cabin/") == ["/Work/Cabin", "/Work/Cabin/site notes.txt", plan]        # a folder and what is in it
    assert go("/gone/Work/Cabin/site plan.png") == [plan, "/Old/Cabin/site plan.png", "/Other/site plan.png"]     # moved
    assert go("/gone/nothing.png") == []
    assert go("cabin/site plan")[0] in (plan, "/Old/Cabin/site plan.png")
    # A drive that is away for a while: its names are not offered, the rest still is, and it is complete when it is back
    os.makedirs(t + "/drive/Boat"); open(t + "/drive/Boat/boat plan.pdf", "w").close(); os.makedirs(t + "/here"); open(t + "/here/boat list.txt", "w").close()
    def run(what, *more):
        o = subprocess.run([sys.executable, "-I", here + "/../package/contents/code/files.py", what, quote(json.dumps({"folders": [t + "/drive", t + "/here"]})), *more],
                           capture_output=True, text=True, env={**os.environ, "XDG_CACHE_HOME": t + "/cache2", "HOME": t})
        assert not o.stderr, o.stderr
        return sorted(x["path"][len(t):] for x in json.loads(o.stdout)) if o.stdout else None
    def older():
        for f in os.listdir(t + "/cache2/start-folders"): os.utime(f"{t}/cache2/start-folders/{f}", (1, 1))
    both = ["/drive/Boat/boat plan.pdf", "/here/boat list.txt"]
    run("refresh"); assert run("search", "boat", "file") == both
    os.rename(t + "/drive", t + "/gone"); open(t + "/here/boat new.txt", "w").close(); older(); run("refresh")
    assert run("search", "boat", "file") == ["/here/boat list.txt", "/here/boat new.txt"]
    os.rename(t + "/gone", t + "/drive")
    assert run("search", "boat", "file") == sorted(both + ["/here/boat new.txt"])          # before any new scan
    os.remove(t + "/drive/Boat/boat plan.pdf"); older(); run("refresh"); assert run("search", "boat", "file") == ["/here/boat list.txt", "/here/boat new.txt"]
print("files ok")
