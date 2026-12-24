"""File name search for the Start Folders widget. Names only, never file contents.
  files.py refresh <where>                  rebuild the list (skipped if younger than a minute)
  files.py search <where> <query> <filter>  print the best matches as JSON
<where> is JSON, percent-encoded like <query>: {"folders": [...], "skip": [...]}
  folders  empty = home. "A = B" means A only holds the names of what is really in B (for slow network drives).
  skip     folder names (wildcards work) or full paths to leave out.
Uses zstd and ripgrep when they are installed, gzip and grep when not. The list is kept in ~/.cache/start-folders,
readable by the user only."""
import fcntl, hashlib, json, os, re, shutil, subprocess, sys, time
from urllib.parse import unquote

HOME = os.path.expanduser("~")
CACHE = (os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache") + "/start-folders"
ZSTD, RG = shutil.which("zstd"), shutil.which("rg")
SKIP = [".*", "node_modules", "__pycache__", "site-packages", "venv", "venvs", "target"]
OLD = re.compile(r"/(archive|_delete|_archive|decompiled|old|backups?|trash)[^/]*/", re.I)
CODE = re.compile(r"\.(js|mjs|cjs|ts|tsx|jsx|py|pyc|rs|json|jsonl|css|scss|html|map|po|lock|toml|yml|yaml|sh|c|h|cpp|java|smali|kt|qml|xml|log)$")
SOURCE = re.compile(r"/(third-party|src|src-tauri|crates|dist|build|assets|lib|test|tests|scratch)/")
KINDS = {
    "pdf": "pdf",
    "drawing": "dwg dxf dwf dwfx rvt rfa ifc skp pln dgn 3dm",
    "doc": "doc docx odt rtf txt md pages xls xlsx xlsm csv ods ppt pptx odp",
    "image": "jpg jpeg png gif webp heic tif tiff bmp svg psd",
    "video": "mp4 mov mkv avi webm m4v mp3 wav m4a flac",
}


class Where:
    def __init__(self, text):
        given = json.loads(text or "{}")
        full = lambda f: os.path.realpath(os.path.expanduser(f.strip()))
        lines = [f for f in given.get("folders", []) if f.strip()] or [HOME]
        self.mirrors = {full(a): full(b) for a, sep, b in (f.partition(" = ") for f in lines) if sep}
        found = sorted({full(f.partition(" = ")[0]) for f in lines})
        # Not twice: leave out a folder inside another one in the list, unless it is hidden there (hidden folders are skipped)
        inside = lambda f, g: f != g and f.startswith(g.rstrip("/") + "/") and "/." not in f[len(g.rstrip("/")):]
        self.roots = [f for f in found if not any(inside(f, g) for g in found)]
        # Not there now, such as an unplugged drive. The list keeps its names, so it is complete the moment it is back.
        self.away = [f for f in self.roots if not os.path.isdir(f)]
        self.skip = [f.strip() for f in given.get("skip", []) if f.strip()]
        key = hashlib.sha256(json.dumps([self.roots, self.skip]).encode()).hexdigest()[:12]
        self.list = f"{CACHE}/{key}.{'zst' if ZSTD else 'gz'}"

    def real(self, path):
        """(where it really is, whether it came from a mirror)"""
        for names, place in self.mirrors.items():
            if path.startswith(names + "/"):
                return place + path[len(names):], True
        return path, False

    def shown(self, path):
        if path.startswith(HOME + "/"):
            return path[len(HOME) + 1:]
        for root in self.roots:
            if path.startswith(root.rstrip("/") + "/"):
                return os.path.basename(root) + path[len(root.rstrip("/")):]
        return path


def refresh(where):
    os.makedirs(CACHE, mode=0o700, exist_ok=True)
    os.umask(0o077)
    target = where.list
    with open(CACHE + "/lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if os.path.exists(target) and time.time() - os.path.getmtime(target) < 60:
            return
        skip = [a for n in SKIP + where.skip for a in ("-o", *(("-path", os.path.expanduser(n)) if "/" in n else ("-name", n)))][1:]
        tmp = CACHE + "/new"
        with open(tmp, "wb") as out:
            z = subprocess.Popen(["nice", ZSTD or "gzip", "-1", "-q", "-c"], stdin=subprocess.PIPE, stdout=out)
            if where.away and os.path.exists(target):
                away = tuple(os.fsencode(r.rstrip("/") + "/") for r in where.away)
                with subprocess.Popen([ZSTD or "gzip", "-dcq", target], stdout=subprocess.PIPE) as was:
                    z.stdin.writelines(x for x in was.stdout if x.split(b"\t", 2)[-1].startswith(away))
            for root in where.roots:
                if root in where.away:
                    continue
                subprocess.run(["nice", "find", root, "-mindepth", "1", "-xdev", "(", *skip, ")", "-prune", "-o",
                                "-printf", r"%Ts\t%y\t%p\n"], stdout=z.stdin, stderr=subprocess.DEVNULL)
            z.stdin.close()
            if z.wait() == 0:
                os.replace(tmp, target)
        for old in os.listdir(CACHE):           # lists for folders no longer searched
            if old.endswith((".zst", ".gz")) and f"{CACHE}/{old}" != target:
                os.remove(f"{CACHE}/{old}")


def as_path(query):
    """The path in a pasted or typed "/…", "~/…" or "file://…", else None"""
    text = query.strip().strip("'\"").strip()
    if text.startswith("file://"):
        text = unquote(text[7:])
    if not (text.startswith("/") or text == "~" or text.startswith("~/")):
        return None
    path = os.path.expanduser(text)
    without_line = re.sub(r"(:\d+){1,2}$", "", path)          # file.py:12, as programs print it
    return without_line if not os.path.lexists(path) and os.path.lexists(without_line) else path


def by_path(where, path, limit):
    """What is at `path`; else what starts that way (still typing); else files of that name elsewhere, best folder match first"""
    hit = lambda f: {"name": os.path.basename(f.rstrip("/")) or "/", "dir": where.shown(os.path.dirname(f.rstrip("/")) or "/"),
                     "path": f, "folder": os.path.isdir(f), "cloud": False}
    parent, start = os.path.split(path)
    here = [hit(os.path.normpath(path))] if start and os.path.lexists(path) else []
    if not start and os.path.isdir(parent):
        here = [hit(os.path.normpath(parent))]
    try:
        names = [n for n in os.listdir(parent) if n.lower().startswith(start.lower()) and (start.startswith(".") or not n.startswith("."))]
    except OSError:
        names = []
    here += [hit(os.path.join(parent, n)) for n in sorted(names, key=str.lower)[:limit] if n != start]
    if here or not start:
        return here[:limit]
    parts = path.lower().split("/")[:-1]
    def alike(x):                                            # how many folders match, counted back from the file
        theirs, n = x["path"].lower().split("/")[:-1], 0
        while n < min(len(parts), len(theirs)) and parts[-1 - n] == theirs[-1 - n]:
            n += 1
        return n
    same = [x for x in search(where, start, "all", 400) if x["name"].lower() == start.lower()]
    return sorted(same, key=alike, reverse=True)[:limit]


def search(where, query, kind, limit=40):
    path = as_path(query)
    if path and kind != "app":
        return by_path(where, path, limit)
    words = query.lower().split()
    exts = [w[1:] for w in words if re.fullmatch(r"\*?\.[a-z0-9]{1,8}", w) for w in [w.lstrip("*")]]
    words = [w for w in words if not re.fullmatch(r"\*?\.[a-z0-9]{1,8}", w)]
    if not exts and kind in KINDS:
        exts = KINDS[kind].split()
    if kind == "app" or (not exts and kind != "folder" and max(map(len, words), default=0) < 2):
        return []
    if not os.path.exists(where.list):
        refresh(where)
    name = "(" + "|".join(map(re.escape, words)) + ")[^/]*" if words else "[^/]*"
    tail = r"\.(" + "|".join(map(re.escape, exts)) + ")" if exts else ""
    head = r"^\d+\td\t.*/" if kind == "folder" else r"^\d+\t[fl]\t.*/" if kind != "all" or exts else "/"
    pattern = head + ("[^/]*" + name if words else name) + tail + "$"
    unz = subprocess.Popen([ZSTD or "gzip", "-dcq", where.list], stdout=subprocess.PIPE)
    find = [RG, "-a", "-i", "--no-config", "--"] if RG else ["grep", "-a", "-i", "-P", "--"]
    out = subprocess.run([*find, pattern], stdin=unz.stdout, stdout=subprocess.PIPE).stdout
    now, found = time.time(), []
    for line in out.decode("utf-8", "surrogateescape").splitlines():
        try:
            when, typ, path = line.split("\t", 2)
        except ValueError:
            continue
        target, mirrored = where.real(path)
        place = where.shown(target).lower()
        if any(w not in place for w in words):
            continue
        base = place.rsplit("/", 1)[-1]
        stem = base.rsplit(".", 1)[0] if typ != "d" else base
        score = 0.0
        for w in words:
            i = base.find(w)
            if i >= 0:
                score += 10 + (6 if i == 0 else 4 if not base[i - 1].isalnum() else 0)
        phrase = " ".join(words)
        score += 25 if phrase and phrase in (stem, base) else 6 if phrase and phrase in base else 0
        age = 400 if mirrored else max(0, (now - int(when)) / 86400)
        score += 14 / (1 + age / 20) + (2 if typ == "d" and words else 0)
        score -= place.count("/") * 0.6 + len(base) * 0.03 + (12 if OLD.search("/" + place) else 0)
        score -= 9 if not exts and typ != "d" and CODE.search(base) else 0
        score -= 7 if SOURCE.search("/" + place) else 0
        found.append((-score, place, typ, target, mirrored))
    found.sort()
    result, seen = [], set()
    for _, _, typ, path, mirrored in found:
        if path in seen or not mirrored and not os.path.lexists(path):
            continue                               # a mirrored drive may be slow, so it is not asked
        seen.add(path)
        result.append({"name": os.path.basename(path), "dir": where.shown(path).rpartition("/")[0] or "~", "path": path,
                       "folder": typ == "d", "cloud": mirrored})
        if len(result) >= limit:
            break
    return result


if __name__ == "__main__":
    where = Where(unquote(sys.argv[2]))
    if sys.argv[1] == "refresh":
        refresh(where)
    else:
        print(json.dumps(search(where, unquote(sys.argv[3]), sys.argv[4])))      # ASCII only, safe with odd names
