#!/usr/bin/env python3
"""Regression tests for scripts/check-links.py (stdlib only).

Run: python3 scripts/test_check_links.py
Each test builds a small throwaway git repository and checks one rule.
"""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True

SPEC = importlib.util.spec_from_file_location(
    "check_links", Path(__file__).resolve().parent / "check-links.py")
check_links = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check_links)

HEADER = '<header><a href="/">Home</a><a href="analyzers.html">KB</a></header>'
FOOTER = '<footer>© <span id="footerYear"></span></footer>'
INCLUDES_JS = "// stub"
PNG = b"\x89PNG\r\n\x1a\n" + b"\0" * 16


def page(body, base='<base href="/">'):
    return f"<!DOCTYPE html><html><head>{base}</head><body>{body}</body></html>"


BASE_SITE = {
    "index.html": page('<a href="analyzers.html">KB</a><a href="guides/">Guides</a>'),
    "analyzers.html": page('<a href="/">Home</a>'),
    "guides/index.html": page('<h2 id="top">Guides</h2><a href="guides/#top">Top</a>'),
    "assets/css/style.css": "body{}",
    "assets/js/includes.js": INCLUDES_JS,
    "includes/header.html": HEADER,
    "includes/footer.html": FOOTER,
    "img/ok.png": PNG,
}


class CheckLinksTest(unittest.TestCase):
    def run_site(self, extra):
        files = dict(BASE_SITE)
        files.update(extra)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name, content in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                if isinstance(content, bytes):
                    path.write_bytes(content)
                else:
                    path.write_text(content, encoding="utf-8")
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            subprocess.run(["git", "add", "-A"], cwd=root, check=True)
            classes = dict(check_links.CLASSES)
            check_links.CLASSES.clear()
            check_links.CLASSES.update({
                "includes/header.html": "include",
                "includes/footer.html": "include",
            })
            try:
                errors, _ = check_links.check(root)
            finally:
                check_links.CLASSES.clear()
                check_links.CLASSES.update(classes)
        return errors

    def kinds(self, extra):
        return sorted({e["kind"] for e in self.run_site(extra)})

    def test_clean_site_passes(self):
        self.assertEqual(self.run_site({}), [])

    def test_root_relative_page_without_base_passes(self):
        body = ('<link rel="stylesheet" href="/assets/css/style.css">'
                '<a href="/analyzers.html">KB</a><img src="/img/ok.png">')
        self.assertEqual(self.run_site({"deep/a/b.html": page(body, base="")}), [])

    def test_clean_urls_and_directory_redirect_pass(self):
        body = '<a href="/analyzers">KB</a><a href="/guides">Guides</a>'
        self.assertEqual(self.run_site({"x.html": page(body)}), [])

    def test_broken_link_detected(self):
        self.assertEqual(self.kinds({"x.html": page('<a href="missing.html">x</a>')}), ["broken"])

    def test_relative_css_without_base_detected(self):
        body = '<link rel="stylesheet" href="assets/css/style.css">'
        errors = self.run_site({"alarms/x.html": page(body, base="")})
        self.assertEqual([e["kind"] for e in errors], ["broken"])
        self.assertIn("/alarms/assets/css/style.css", errors[0]["detail"])

    def test_legacy_base_detected(self):
        kinds = self.kinds({"x.html": page('<a href="index.html">Home</a>',
                                           base='<base href="/analyzershub/">')})
        self.assertIn("legacy-path", kinds)

    def test_legacy_absolute_path_detected(self):
        self.assertIn("legacy-path", self.kinds({"x.html": page('<a href="/analyzershub/index.html">H</a>')}))

    def test_legacy_github_io_url_detected(self):
        ld = '<script type="application/ld+json">{"url":"https://venkatpalika-oss.github.io/analyzershub/"}</script>'
        self.assertIn("legacy-path", self.kinds({"x.html": page(ld)}))

    def test_case_mismatch_detected(self):
        self.assertEqual(self.kinds({"x.html": page('<a href="Analyzers.html">KB</a>')}), ["broken"])

    def test_missing_fragment_detected(self):
        self.assertEqual(self.kinds({"x.html": page('<a href="guides/#nope">G</a>')}), ["missing-fragment"])

    def test_fragment_resolves_against_base(self):
        # With <base href="/">, "#top" points at the homepage, not this page.
        self.assertEqual(self.kinds({"x.html": page('<h2 id="top"></h2><a href="#top">Top</a>')}),
                         ["missing-fragment"])

    def test_unpublished_underscore_file_is_broken(self):
        self.assertEqual(self.kinds({"_draft.html": "x", "x.html": page('<a href="_draft.html">d</a>')}),
                         ["broken", "unclassified-unpublished"])

    def test_slots_without_includes_script_detected(self):
        body = '<div id="siteHeader"></div>'
        self.assertEqual(self.kinds({"x.html": page(body)}), ["include-not-loaded"])

    def test_include_links_checked_in_page_context(self):
        body = '<div id="siteHeader"></div><script src="/assets/js/includes.js"></script>'
        errors = self.run_site({"includes/header.html": '<a href="nowhere.html">x</a>', "x.html": page(body)})
        self.assertEqual([e["kind"] for e in errors], ["broken"])
        self.assertIn("includes/header.html", errors[0]["detail"])

    def test_forbidden_third_party_script_detected(self):
        for src in ("https://utteranc.es/client.js", "https://embed.tawk.to/abc/def"):
            self.assertEqual(self.kinds({"x.html": page(f'<script src="{src}"></script>')}),
                             ["forbidden-third-party"])

    def test_image_with_wrong_format_detected(self):
        svg_as_png = b'<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg"></svg>'
        self.assertEqual(self.kinds({"img/bad.png": svg_as_png, "x.html": page('<img src="img/bad.png">')}),
                         ["image-format"])

    def test_generated_breadcrumb_href_checked(self):
        script = "<script>el.innerHTML = '<a href=\"missing/index.html\">Hub</a>';</script>"
        self.assertEqual(self.kinds({"x.html": page(script)}), ["broken"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
