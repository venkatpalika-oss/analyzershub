#!/usr/bin/env python3
"""Validate internal references across the published site (stdlib only).

Run: python3 scripts/check-links.py [--json REPORT.json]

Resolves every internal reference the way GitHub Pages serves this site from
the root of https://analyzershub.com/:

* <base href> is applied when present. A page without <base> is fine as long
  as each of its URLs resolves; a missing <base> alone never fails a page.
* Paths are case-sensitive and must match a tracked file exactly.
* "/dir/" serves dir/index.html, "/dir" redirects to it, "/page" serves
  page.html (Pages clean URLs).
* Files and folders whose name starts with "_" or "." are not published
  (Jekyll), so links to them are broken.
* Legacy deployment paths ("/analyzershub/...", *.github.io) always fail.

Checked references: <a href>, <link href> (stylesheets, icons, canonical),
<script src>, <img src>, <source src/srcset>, <iframe src>, href="..." inside
inline scripts (generated breadcrumbs), local and cross-page #fragments, the
shared header/footer include destinations, and the links inside those
fragments as resolved from every page that loads them. Referenced images
must contain the format their extension names (an SVG saved as .png is
served as image/png and does not render). Legacy deployment URLs inside
page source (for example JSON-LD) also fail.

url() references inside stylesheets are reported as warnings only: they
are not page references, and the one known case is recorded for AH-G2.

Page classes are explicit (see CLASSES). Every tracked .html file must be
classified or be an ordinary public page; there are no wildcard exclusions.
"""
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote, urljoin, urlsplit

ROOT = Path(__file__).resolve().parents[1]
ORIGIN = "https://analyzershub.com"
HOSTS = {"analyzershub.com", "www.analyzershub.com"}
INCLUDE_SCRIPT = "/assets/js/includes.js"
INCLUDES = {"siteHeader": "includes/header.html", "siteFooter": "includes/footer.html"}
# Hosts that must never load automatically (owner decisions D2/D3, AH-G1).
FORBIDDEN_SCRIPT_HOSTS = ("tawk.to", "utteranc.es")

IMAGE_MAGIC = {
    ".png": (b"\x89PNG\r\n\x1a\n",),
    ".jpg": (b"\xff\xd8\xff",),
    ".jpeg": (b"\xff\xd8\xff",),
    ".gif": (b"GIF87a", b"GIF89a"),
    ".webp": (b"RIFF",),
}
LEGACY_TEXT = re.compile(r"github\.io/analyzershub|[\"'(]/analyzershub/")

# Explicit classification of tracked HTML files that are not ordinary pages.
CLASSES = {
    "includes/header.html": "include",  # injected by includes.js; checked in page context
    "includes/footer.html": "include",
    "blog/_blog-template.html": "template",  # not published: Jekyll drops "_" files
    "ai/index.html": "retired",  # noindex; still published, so still checked
    "analyzers/siemens/gc/sitrans-cv/alarms-old.html": "retired",
}
CHECKED_CLASSES = {"public", "retired"}


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__(convert_charrefs=True)
        self.base = None
        self.refs = []  # (line, tag, attr, value)
        self.ids = set()
        self.slots = set()
        self.scripts = []
        self.inline = []
        self._script = None
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        line = self.getpos()[0]
        a = dict(attrs)
        for key in ("id", "name"):
            if a.get(key) and (key == "id" or tag == "a"):
                self.ids.add(a[key])
        if a.get("id") in INCLUDES:
            self.slots.add(a["id"])
        if tag == "base" and self.base is None and a.get("href") is not None:
            self.base = a["href"]
        if tag in ("a", "link", "area") and a.get("href") is not None:
            self.refs.append((line, tag, "href", a["href"]))
        if tag in ("script", "img", "source", "iframe", "audio", "video") and a.get("src"):
            self.refs.append((line, tag, "src", a["src"]))
        if tag in ("img", "source") and a.get("srcset"):
            for part in a["srcset"].split(","):
                if part.strip():
                    self.refs.append((line, tag, "srcset", part.split()[0]))
        if tag == "script":
            if a.get("src"):
                self.scripts.append(a["src"])
            else:
                self._script = (line, [])

    def handle_data(self, data):
        if self._script is not None:
            self._script[1].append(data)

    def handle_endtag(self, tag):
        if tag == "script" and self._script is not None:
            self.inline.append((self._script[0], "".join(self._script[1])))
            self._script = None


def tracked(root):
    out = subprocess.check_output(["git", "ls-files", "-z"], cwd=root).decode()
    return {name for name in out.split("\0") if name}


def page_url(name):
    if name == "index.html":
        return ORIGIN + "/"
    if name.endswith("/index.html"):
        return ORIGIN + "/" + name[: -len("index.html")]
    return ORIGIN + "/" + name


def published(name):
    return not any(part.startswith(("_", ".")) for part in name.split("/"))


def resolve_path(path, files):
    """Map a URL path to the tracked file GitHub Pages would serve, or None."""
    rel = unquote(path).lstrip("/")
    candidates = []
    if rel == "" or rel.endswith("/"):
        candidates.append(rel + "index.html")
    else:
        candidates += [rel, rel + "/index.html", rel + ".html"]
    for cand in candidates:
        if cand in files and published(cand):
            return cand
    return None


def classify(url_value, base_url, files):
    """Return (status, target, fragment). status: external|skip|ok|broken|legacy."""
    value = url_value.strip()
    if not value or value.startswith(("mailto:", "tel:", "javascript:", "data:", "blob:")):
        return "skip", None, None
    if "${" in value or "{{" in value:
        return "skip", None, None
    full = urljoin(base_url, value)
    parts = urlsplit(full)
    if parts.scheme not in ("http", "https"):
        return "skip", None, None
    host = parts.netloc.lower()
    if host.endswith(".github.io"):
        return "legacy", None, parts.fragment
    if host not in HOSTS:
        return "external", None, None
    if parts.path == "/analyzershub" or parts.path.startswith("/analyzershub/"):
        return "legacy", None, parts.fragment
    target = resolve_path(parts.path, files)
    if target is None:
        return "broken", parts.path, parts.fragment
    return "ok", target, parts.fragment


def image_ok(root, target):
    ext = Path(target).suffix.lower()
    head = (Path(root) / target).read_bytes()[:64]
    if ext == ".svg":
        return b"<svg" in head or head.lstrip().startswith(b"<?xml")
    if ext in IMAGE_MAGIC:
        return head.startswith(IMAGE_MAGIC[ext])
    return True


def css_warnings(root, files):
    out = []
    for name in sorted(f for f in files if f.endswith(".css") and published(f)):
        text = (Path(root) / name).read_text(encoding="utf-8", errors="replace")
        for value in re.findall(r"url\(\s*[\"']?([^\"')]+)[\"']?\s*\)", text):
            status, target, _ = classify(value, ORIGIN + "/" + name, files)
            if status in ("broken", "legacy"):
                out.append(f"{name}: url({value}) -> {target or status}")
    return out


def check(root=ROOT):
    root = Path(root)
    files = tracked(root)
    html = sorted(f for f in files if f.endswith(".html"))
    parsed = {f: Page((root / f).read_text(encoding="utf-8", errors="replace")) for f in html}
    errors = []
    stats = {"pages": 0, "references": 0}

    def err(page, line, kind, detail):
        errors.append({"page": page, "line": line, "kind": kind, "detail": detail})

    def check_refs(page, refs, base_url, ctx=""):
        for line, tag, attr, value in refs:
            if tag == "link" and attr == "href" and value.startswith(("http://", "https://")) and \
                    urlsplit(value).netloc.lower() not in HOSTS and not urlsplit(value).netloc.endswith(".github.io"):
                continue
            stats["references"] += 1
            status, target, fragment = classify(value, base_url, files)
            where = f"{ctx}{tag}[{attr}]={value}"
            if status == "legacy":
                err(page, line, "legacy-path", where)
            elif status == "broken":
                err(page, line, "broken", f"{where} -> {target} not found")
            elif status == "ok" and tag in ("img", "source") and not image_ok(root, target):
                err(page, line, "image-format", f"{where} -> {target} content does not match its extension")
            elif status == "ok" and fragment and target.endswith(".html"):
                if fragment not in parsed[target].ids:
                    err(page, line, "missing-fragment", f"{where} -> #{fragment} not in {target}")

    for name in html:
        cls = CLASSES.get(name, "public")
        if cls == "public" and not published(name):
            err(name, 0, "unclassified-unpublished",
                "not served by GitHub Pages; classify it explicitly in CLASSES")
            continue
        if cls not in CHECKED_CLASSES:
            continue
        stats["pages"] += 1
        page = parsed[name]
        raw = (root / name).read_text(encoding="utf-8", errors="replace")
        for number, line_text in enumerate(raw.splitlines(), 1):
            if LEGACY_TEXT.search(line_text):
                err(name, number, "legacy-path", "legacy deployment URL in page source")
        base_url = urljoin(page_url(name), page.base) if page.base is not None else page_url(name)
        check_refs(name, page.refs, base_url)
        for line, code in page.inline:
            refs = [(line, "inline-script", "href", m) for m in re.findall(r'href="([^"]+)"', code)]
            check_refs(name, refs, base_url)
        for src in page.scripts:
            host = urlsplit(urljoin(base_url, src)).netloc.lower()
            if any(host == h or host.endswith("." + h) for h in FORBIDDEN_SCRIPT_HOSTS):
                err(name, 0, "forbidden-third-party", f"script src={src}")
        loads_includes = any(urlsplit(urljoin(base_url, s)).path == INCLUDE_SCRIPT
                             and urlsplit(urljoin(base_url, s)).netloc in HOSTS for s in page.scripts)
        if page.slots and not loads_includes:
            err(name, 0, "include-not-loaded", f"slots {sorted(page.slots)} without {INCLUDE_SCRIPT}")
        if loads_includes:
            for slot in sorted(page.slots):
                status, target, _ = classify(INCLUDES[slot], base_url, files)
                if status != "ok" or target != INCLUDES[slot]:
                    err(name, 0, "include-unreachable", f"{slot} fetch {INCLUDES[slot]} -> {status}")
                    continue
                frag = parsed[INCLUDES[slot]]
                check_refs(name, frag.refs, base_url, ctx=f"{INCLUDES[slot]}: ")

    for name, cls in CLASSES.items():
        if name not in files:
            err(name, 0, "stale-classification", f"{cls} entry has no tracked file")
    stats["css_warnings"] = css_warnings(root, files)
    return errors, stats


def main(argv):
    errors, stats = check()
    if "--json" in argv:
        Path(argv[argv.index("--json") + 1]).write_text(json.dumps(errors, indent=1))
    for w in stats["css_warnings"]:
        print(f"WARN {w}")
    for e in errors:
        print(f"FAIL {e['page']}:{e['line']}: {e['kind']}: {e['detail']}")
    pages = len({e['page'] for e in errors})
    status = "FAIL" if errors else "PASS"
    print(f"{status}: internal references; {stats['pages']} pages, {stats['references']} references, "
          f"{len(errors)} problems on {pages} pages")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
