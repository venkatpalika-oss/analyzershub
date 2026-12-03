# analyzershub
Analyzer troubleshooting and technical knowledge hub

## Public SEO foundation

The preferred origin is `https://analyzershub.com`. The initial sitemap is a
curated list of 31 public pages: core entry/contact/legal pages, the biogas
landing page, failure guides, published blog posts and CEMS lessons. It is not
an automatic inventory of every HTML file. Legacy model variants, unfinished
sections, includes, templates and the retired AI page are not advertised in it.
Other public reference pages remain crawlable; broader coverage needs a content
and duplicate-page review before adding them.

Every sitemap page has one absolute canonical in its HTML head. Directory
`index.html` pages canonicalize to the trailing-slash directory URL; other HTML
pages retain their filenames. Query strings and fragments do not enter these
static canonical URLs. Adding a public page requires both a matching canonical
and a sitemap entry. Do not point distinct articles to the homepage.

The homepage has Open Graph/Twitter metadata and one WebSite JSON-LD object.
Existing article schema types, dates and text are preserved; legacy GitHub Pages
identity URLs in the covered articles use the preferred origin. The blog
template and retired AI page use `noindex, follow` and stay crawlable so crawlers
can read that directive. Robots rules are crawl guidance, not access control.

Validate with `python3 scripts/check-seo.py` and
`python3 scripts/check-isolation.py`. This change does not configure hosting
redirects or submit the sitemap to a search engine. After deployment, verify
HTTP status, canonical tags and social-image delivery on the public domain.

## Internal reference checks (AH-G1)

`python3 scripts/check-links.py` resolves every internal reference the way
GitHub Pages serves the site from the root of `https://analyzershub.com/`:
anchors, stylesheets, scripts, images (including image format), the shared
header/footer includes and the links inside them as seen from each page,
generated breadcrumb links, `#fragments`, clean URLs and directory
redirects, case-sensitive paths, and legacy `/analyzershub/` or `github.io`
deployment URLs. A page without `<base>` passes when its URLs are
root-relative. It also fails on automatically loaded Tawk.to or
utteranc.es scripts. Non-page HTML files are classified explicitly in
`CLASSES` (include fragments, the unpublished blog template, retired
pages); there are no wildcard exclusions. Regression tests:
`python3 scripts/test_check_links.py`.

Live chat is click-to-load: `assets/js/includes.js` shows a "Live chat"
control and requests nothing from Tawk.to until the visitor presses
"Start chat". The AH-G1 remediation record is in
`docs/ah-g1-remediation.md`.
