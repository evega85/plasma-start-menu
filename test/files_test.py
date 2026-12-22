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
print("files ok")
