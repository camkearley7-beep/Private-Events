#!/usr/bin/env bash
# Builds the paste-ready Elementor files (dist/) and a standalone preview
# (preview.html) from src/. Needs only bash + python3 (stdlib).
# Re-run after editing anything in src/ or adding fonts to fonts/.
set -euo pipefail
cd "$(dirname "$0")"

python3 - <<'PY'
import json, pathlib, re, shutil
ROOT = pathlib.Path('.').resolve()
src = lambda n: (ROOT / 'src' / n).read_text()
IMG_LIVE = 'https://thebogeyclub.com/wp-content/uploads/bogey-home'
FONTS_LIVE = 'https://thebogeyclub.com/wp-content/uploads/fonts'

# Only declare the Satoshi weights we actually have files for.
have = {p.name for p in (ROOT / 'fonts').glob('*.woff2')}
head = src('head.html')
for f in ('Satoshi-Variable.woff2',):
    if f not in have:
        head = re.sub(r'@font-face [^\n]*' + re.escape(f) + r'[^\n]*\n', '', head)
        head = re.sub(r'<link rel="preload"[^>]*' + re.escape(f) + r'[^>]*>\n', '', head)

if 'Satoshi-Variable.woff2' not in have:
    # Without Regular/Medium, keep body text on the system font rather than faking it with Bold.
    head = head.replace('</style>', "html .tt { --font-body: system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif; }\n</style>", 1)
# Site-wide LocalBusiness block (src/business.json): the SAME block goes on every page.
# AIOSEO already outputs WebSite, WebPage, BreadcrumbList and Organization, so the pages
# only add what AIOSEO doesn't: this business node plus page-specific nodes (FAQs, events...).
_biz = json.loads(src('business.json'))
biz_tag = '<script type="application/ld+json">\n' + json.dumps(_biz, indent=2, ensure_ascii=False) + '\n</script>\n'
schema_tag = biz_tag  # homepage: the business block only (the FAQPage lives on /faqs/)
BIZ_REF = {"@id": _biz["@id"]}
css, js = src('tt.css'), src('tt.js')
header, home, footer = src('header.html'), src('home.html'), src('footer.html')
# Hero video: paste the Media Library URL of the small H.264 .mp4 here once it's uploaded.
# Web versions (30 fps, no audio, faststart): 1080p for big screens, 720p for phones,
# and a still of the video's first frame so the switch from still to video is seamless.
HERO_UP = "https://thebogeyclub.com/wp-content/uploads/2026/12/"
HERO_MP4, HERO_MP4_MOBILE, HERO_STILL = HERO_UP + "Website-hero-1080.mp4", HERO_UP + "Website-hero-720.mp4", HERO_UP + "Website-hero-still.jpg"
home = home.replace('    <!--HERO:MP4-->\n', f'    <source src="{HERO_MP4}" type="video/mp4" media="(min-width: 861px)">\n    <source src="{HERO_MP4_MOBILE}" type="video/mp4">\n')
home = home.replace('{{HERO_STILL}}', HERO_STILL)
assert '<!--HERO:MP4-->' not in home
footer = footer.replace('<!--BCH:PRIVACY-->', src('privacy.html').strip())  # slide-out privacy policy, on every page
# slide-out FAQs (from src/faq.json), on every page
import html as _hf
def _faq_link(t):
    t = _hf.escape(t, quote=False)
    for k, v in [('Book online', '<a href="https://thebogeyclub.golfbooking.ca/calendar.php">Book online</a>'),
                 ('(905) 235-GOLF (4653)', '<a href="tel:+19052354653">(905) 235-GOLF (4653)</a>'),
                 ('book a private lesson', '<a href="https://thebogeyclub.com/meet-our-pro/">book a private lesson</a>'),
                 ('See Leagues &amp; Events', 'See <a href="https://thebogeyclub.com/leagues-and-events/">Leagues &amp; Events</a>'),
                 ('and Meet Our Pro.', 'and <a href="https://thebogeyclub.com/meet-our-pro/">Meet Our Pro</a>.'),
                 ('See Private Events', 'See <a href="https://thebogeyclub.com/private-events/">Private Events</a>'),
                 ('Book karaoke online', '<a href="https://thebogeyclub.golfbooking.ca/calendar.php?bayfilter=4&amp;templateId=50&amp;lang=en" data-tt-link="karaoke-booking">Book karaoke online</a>')]:
        t = t.replace(k, v)
    return t
_fq = json.loads(src('faq.json'))
_faq_drawer = ('<!-- FAQs, shown in a slide-out panel from "FAQs & contact" (built from src/faq.json; the link still goes to /faqs/ without the script) -->\n'
  '<div class="tt-drawer-shade" data-tt-close hidden></div>\n'
  '<aside class="tt-drawer" id="tt-faq" role="dialog" aria-modal="true" aria-labelledby="tt-faq-h" tabindex="-1" hidden>\n'
  '  <div class="tt-drawer-top">\n    <h2 id="tt-faq-h">FAQs</h2>\n'
  '    <button class="tt-drawer-x" type="button" data-tt-close aria-label="Close FAQs">&times;</button>\n  </div>\n'
  '  <div class="tt-drawer-body">\n    <p class="tt-drawer-meta">Golf, food, events and everything in between</p>\n'
  + ''.join('    <h3>' + _hf.escape(g['group']) + '</h3>\n    <div class="ls-faq-list">\n'
            + ''.join(f'      <details><summary>{_hf.escape(i["q"])}</summary><p>{_faq_link(i["a"])}</p></details>\n' for i in g['items'])
            + '    </div>\n' for g in _fq)
  + '    <div class="tt-drawer-sum tt-drawer-ask">\n      <h3>Still have a question?</h3>\n'
  '      <p>Call <a href="tel:+19052354653">(905) 235-4653</a>, email <a href="mailto:golf@thebogeyclub.com">golf@thebogeyclub.com</a>, '
  'or <a href="https://thebogeyclub.com/#visit" data-tt-close>send us a message</a>. We\'re at 17705 Leslie Street, Unit 5, Newmarket.</p>\n    </div>\n'
  '  </div>\n</aside>')
assert footer.count('<!--BCH:FAQ-->') == 1
footer = footer.replace('<!--BCH:FAQ-->', _faq_drawer)
# plain-text copy for the WordPress /faqs/ page
(ROOT / 'dist').mkdir(exist_ok=True)
(ROOT / 'dist' / 'FAQS.txt').write_text('FAQS, THE BOGEY CLUB\n\n' + '\n\n'.join(g['group'].upper() + '\n\n' + '\n\n'.join(i['q'] + '\n' + i['a'] for i in g['items']) for g in _fq) + '\n')
# plain-text copy of the policy (for review and for the WordPress /privacy-policy/ page)
import html as _h0
_pt = src('privacy.html'); _pt = _pt[_pt.index('<div class="tt-drawer-body">'):]
_pt = re.sub(r'<h3>(.*?)</h3>', lambda m: '\n\n' + m.group(1).upper() + '\n', _pt)
_pt = re.sub(r'<h4>(.*?)</h4>', lambda m: '\n\n' + m.group(1) + '\n', _pt)
_pt = re.sub(r'<li>', '\n  • ', _pt); _pt = re.sub(r'<br>', '\n', _pt); _pt = re.sub(r'</p>', '\n', _pt)
_pt = _h0.unescape(re.sub(r'<[^>]+>', '', _pt)).replace('×', '')
_pt = re.sub(r'[ \t]+\n', '\n', _pt); _pt = re.sub(r'\n{3,}', '\n\n', re.sub(r'^[ \t]+(?!•)', '', _pt, flags=re.M)).strip()
(ROOT / 'dist').mkdir(exist_ok=True)
(ROOT / 'dist' / 'PRIVACY-POLICY.txt').write_text('PRIVACY POLICY, THE BOGEY CLUB\n\n' + _pt + '\n')

live = lambda s: s.replace('{{IMG}}', IMG_LIVE).replace('{{FONTS}}', FONTS_LIVE)
dist = ROOT / 'dist'; dist.mkdir(exist_ok=True)
files = {
  '00-head.html': live(head),
  '01-styles.css': css,
  '02-script.html': '<script>\n' + js + '</script>\n',
  '03-header.html': live(header),
  '04-home.html': live(home),
  '05-footer.html': live(footer),
  '06-schema.html': schema_tag,
}
for n, body in files.items(): (dist / n).write_text(body)

# Files to upload to WordPress (real assets only; concept renders are never shipped).
up = dist / 'uploads'; (up / 'bogey-home').mkdir(parents=True, exist_ok=True); (up / 'fonts').mkdir(exist_ok=True)
A = ROOT.parent / 'concepts' / 'club' / 'assets'
for s, d in [('bogey-club-logo.png', 'bogey-club-logo.png')]:
    shutil.copy(A / s, up / 'bogey-home' / d)
for f in have: shutil.copy(ROOT / 'fonts' / f, up / 'fonts' / f)

# Preview: same markup, concept renders standing in for photos (labelled).
pa = ROOT / 'preview-assets'; pa.mkdir(exist_ok=True)
for f in (up / 'bogey-home').iterdir(): shutil.copy(f, pa / f.name)
prev = lambda s: s.replace('{{IMG}}', 'preview-assets').replace('{{FONTS}}', 'fonts')
label_css = ('[data-photo]::before{content:attr(data-photo);position:absolute;z-index:6;top:14px;right:14px;'
             'font:500 11px/1 Satoshi,system-ui,sans-serif;letter-spacing:.04em;color:#fff;background:rgba(35,62,49,.85);padding:6px 9px;border-radius:4px}'
             '.tt .hero[data-photo]::before{top:14px}')
news_demo = '<div class="news"><span>Existing newsletter widget goes here</span><b>Join</b></div>'
page = f'''<!doctype html>
<html lang="en-CA">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Golf Simulator &amp; Indoor Golf in Newmarket | The Bogey Club</title>
<meta name="description" content="Indoor golf in Newmarket with 4 Golfzon simulators, 24/7 bays, a full bar, karaoke and private events. Minutes from Aurora. Book a bay online.">
<link rel="canonical" href="https://thebogeyclub.com/">
<meta name="robots" content="noindex">
{prev(head)}<style>
html {{ scroll-behavior: smooth; }}
body {{ margin: 0; background: #FFFFFF; }}
{css}
{label_css}
</style>
{schema_tag}</head>
<body>
<!-- PREVIEW BUILD — generated by build.sh. Grey-labelled images are concept renders. -->
{prev(header)}
<main>
{prev(home)}
</main>
{prev(footer).replace('<!--BCH:NEWSLETTER-->', news_demo)}
<script>
{js}</script>
</body>
</html>
'''
(ROOT / 'preview.html').write_text(page)

# Complete single-file pages ---------------------------------------------
def full_page(img, fonts, extra_css='', robots='index, follow'):
    p = lambda s: s.replace('{{IMG}}', img).replace('{{FONTS}}', fonts)
    return f'''<!doctype html>
<html lang="en-CA">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Golf Simulator &amp; Indoor Golf in Newmarket | The Bogey Club</title>
<meta name="description" content="Indoor golf in Newmarket with 4 Golfzon simulators, 24/7 bays, a full bar, karaoke and private events. Minutes from Aurora. Book a bay online.">
<link rel="canonical" href="https://thebogeyclub.com/">
<meta name="robots" content="{robots}">
<meta name="theme-color" content="#FFFFFF">
<meta property="og:type" content="website">
<meta property="og:title" content="Golf Simulator &amp; Indoor Golf in Newmarket | The Bogey Club">
<meta property="og:description" content="Four Golfzon simulators, two full bars, cold beer on tap, karaoke and private events in Newmarket, Ontario.">
<meta property="og:url" content="https://thebogeyclub.com/">
<meta property="og:image" content="https://thebogeyclub.com/wp-content/uploads/2026/08/Main-Area.png">
{p(head)}<style>
html {{ scroll-behavior: smooth; }}
body {{ margin: 0; background: #FFFFFF; }}
@media (prefers-reduced-motion: reduce) {{ html {{ scroll-behavior: auto; }} }}
{css}
{extra_css}
</style>
{schema_tag}</head>
<body>
{p(header)}
<main>
{p(home)}
</main>
{p(footer).replace('<!--BCH:NEWSLETTER-->', '<!-- Existing newsletter signup form goes here -->')}
<script>
{js}</script>
</body>
</html>
'''

# 0) ONE Elementor HTML widget: everything in a single paste (no <html>/<head>/<body>).
#    Use with Page Settings > Page Layout: "Elementor Canvas" (no theme header/footer).
elementor_fix = """
/* Let the widget run edge to edge inside Elementor's container/section wrappers */
.e-con:has(.tt-one), .elementor-section:has(.tt-one) .elementor-container, .elementor-column:has(.tt-one) > .elementor-widget-wrap {
  --padding-top: 0px; --padding-right: 0px; --padding-bottom: 0px; --padding-left: 0px; --gap: 0px; --content-width: 100%; --width: 100%;
  padding: 0 !important; max-width: none !important; width: 100% !important; }
.elementor-widget-html:has(.tt-one), .elementor-widget-html:has(.tt-one) > .elementor-widget-container { width: 100%; margin: 0 !important; padding: 0 !important; }
body:has(.tt-one) { margin: 0; overflow-x: clip; }
"""
one = (f"<!-- THE BOGEY CLUB HOMEPAGE: paste this whole file into ONE Elementor HTML widget.\n"
       f"     Page Settings > Page Layout = Elementor Canvas. Container: Full Width, padding 0. -->\n"
       f"<div class=\"tt-one\">\n" + live(head).split('-->', 1)[1].strip() + "\n<style>\n" + css + elementor_fix + "</style>\n"
       + live(header) + "\n" + live(home) + "\n" + live(footer).replace('<!--BCH:NEWSLETTER-->', '<!-- Existing newsletter signup form goes here -->')
       + "\n" + schema_tag + "<script>\n" + js + "</script>\n</div>\n")
import base64 as _b64
from PIL import Image as _I; import io as _io
_im = _I.open(A / 'bogey-club-logo.png'); _im = _im.resize((300, round(_im.height * 300 / _im.width)), _I.LANCZOS)
_buf = _io.BytesIO(); _im.convert('L').save(_buf, 'PNG', optimize=True)
_logo = 'data:image/png;base64,' + _b64.b64encode(_buf.getvalue()).decode()
one = one.replace(IMG_LIVE + '/bogey-club-logo.png', _logo)
# Satoshi: embedded in the page by default (works with no upload). Once
# Satoshi-Variable.woff2 is uploaded to the Media Library, put its URL in FONT_URL:
# the font is then preloaded as one cached file instead of 57 KB inside every page.
FONT_URL = "https://thebogeyclub.com/wp-content/uploads/2026/11/Satoshi-Variable.woff2"
_font = 'data:font/woff2;base64,' + _b64.b64encode((ROOT / 'fonts' / 'Satoshi-Variable.woff2').read_bytes()).decode() if 'Satoshi-Variable.woff2' in have else ''
def _fontify(x):
    if 'Satoshi-Variable.woff2' not in have: return x
    x = re.sub(r'<link rel="preload"[^>]*>\n', (f'<link rel="preload" href="{FONT_URL}" as="font" type="font/woff2" crossorigin>\n' if FONT_URL else ''), x)
    return re.sub(r"src: url\('[^']*Satoshi-Variable\.woff2'\) format\('woff2-variations'\), url\('[^']*Satoshi-Variable\.woff2'\) format\('woff2'\)",
                  lambda m: "src: url('" + (FONT_URL or _font) + "') format('woff2')", x)
one = _fontify(one)
# The WPForms contact form renders right in the card: WordPress runs shortcodes in
# Elementor's HTML widget. (The shortcode is assembled here so it never appears in
# tt.js, where WordPress would run it inside the script and break it.)
_slot = '<div class="cform-slot" id="tt-cslot"></div>'
assert one.count(_slot) == 1
one = one.replace(_slot, '<div class="cform-slot" id="tt-cslot">' + '[' + 'wpforms id="3352" title="false" description="false"' + ']</div>')
one = one.replace('<div class="cform-card" id="tt-ccard">', '<div class="cform-card has-wpf" id="tt-ccard">')
assert one.count('[wpforms') == 1 and one.index('[wpforms') < one.index('<script>\n')
(dist / 'ELEMENTOR-PASTE-THIS.html').write_text(one)
(dist / 'ELEMENTOR-PASTE-THIS.txt').write_text(one)  # same code, opens as plain text for copying


# 1) live-ready: assets load from the WordPress uploads folders
(dist / 'bogey-club-homepage.html').write_text(full_page(IMG_LIVE, FONTS_LIVE))

# 2) self-contained: fonts and images embedded as data URIs (opens anywhere)
import base64, mimetypes
def embed(html):
    def rep(m):
        path = ROOT / m.group(1)
        mt = mimetypes.guess_type(path.name)[0] or ('font/woff2' if path.suffix == '.woff2' else 'application/octet-stream')
        return 'data:' + mt + ';base64,' + base64.b64encode(path.read_bytes()).decode()
    return re.sub(r'((?:preview-assets|fonts)/[\w.-]+\.(?:jpg|png|woff2))', rep, html)
sc = full_page('preview-assets', 'fonts', label_css, robots='noindex')
sc = re.sub(r'<link rel="preload"[^>]*>\n', '', sc)
(dist / 'bogey-club-homepage-standalone.html').write_text(embed(sc))
# Meet our pro (/meet-our-pro/) ---------------------------------------------
lessons = src('lessons.html')
# Lesson request form: the WPForms form ID (set it once the form exists in WordPress).
LESSON_FORM_ID = "3369"
_ls_fallback = ('<p class="ls-form-wait">Send Andrew your request by email or phone:</p><div class="acts">'
    '<a class="btn btn-red" href="{{LESSON_MAILTO}}" data-tt-mail>Email Andrew</a>'
    '<a class="btn btn-line dark" href="tel:+19052354653">(905) 235-4653</a></div>')
_ls_form_live = ('[' + f'wpforms id="{LESSON_FORM_ID}" title="false" description="false"' + ']') if LESSON_FORM_ID else _ls_fallback
_mid = iter(range(1, 200))
def _mock(lab, inp, half=''):
    i = next(_mid); inp = inp.replace('<input ', f'<input id="ls-mock-{i}" ', 1).replace('<select>', f'<select id="ls-mock-{i}">').replace('<textarea>', f'<textarea id="ls-mock-{i}">')
    return f'<div class="wpforms-field {half}"><label class="wpforms-field-label" for="ls-mock-{i}">{lab}</label>{inp}</div>'
_ls_form_preview = ('<div class="wpforms-container wpforms-container-full"><form class="wpforms-form" onsubmit="return false"><div class="wpforms-field-container">'
    + _mock('Name <span class="wpforms-required-label">*</span>', '<input type="text">', 'wpforms-one-half wpforms-first')
    + _mock('Phone <span class="wpforms-required-label">*</span>', '<input type="tel">', 'wpforms-one-half')
    + _mock('Email <span class="wpforms-required-label">*</span>', '<input type="email">', 'wpforms-one-half wpforms-first')
    + _mock('Experience level', '<select><option>New to golf (no handicap yet)</option><option>Beginner: usually shoot 100+ (handicap 28+)</option><option>Intermediate: usually shoot 85–100 (handicap 13–28)</option><option>Advanced: usually shoot under 85 (handicap 12 or lower)</option><option>Not sure</option></select>', 'wpforms-one-half')
    + _mock('What do you want to work on?', '<textarea></textarea>')
    + _mock('Best days and times', '<input type="text">')
    + '</div><div class="wpforms-submit-container"><button type="submit" class="wpforms-submit">Request a lesson</button></div></form></div>')
# "Book a lesson" opens a ready-to-send email to Andrew (email app, or Gmail / Outlook on the web)
from urllib.parse import quote as _q
_TO, _SUBJ = 'amcdonald@magnagolf.com', 'Private golf lesson at The Bogey Club'
_BODY = ("Hi Andrew,\n\nI'd like to book a private golf lesson at The Bogey Club.\n\n"
         "Name:\nPhone:\nExperience level (beginner / intermediate / advanced):\n"
         "What I'd like to work on:\nDays and times that work for me:\n\nThanks!")
_mail = {
  '{{LESSON_MAILTO}}': f'mailto:{_TO}?subject={_q(_SUBJ)}&amp;body={_q(_BODY)}',
  '{{LESSON_GMAIL}}': f'https://mail.google.com/mail/?view=cm&amp;fs=1&amp;to={_q(_TO)}&amp;su={_q(_SUBJ)}&amp;body={_q(_BODY)}',
  '{{LESSON_OUTLOOK}}': f'https://outlook.live.com/mail/0/deeplink/compose?to={_q(_TO)}&amp;subject={_q(_SUBJ)}&amp;body={_q(_BODY)}',
}
lessons_preview = lessons.replace('<!--LS:FORM-->', _ls_form_preview)
assert lessons.count('<!--LS:FORM-->') == 1
lessons = lessons.replace('<!--LS:FORM-->', _ls_form_live)
for _k, _v in _mail.items(): lessons = lessons.replace(_k, _v)
for _k, _v in _mail.items(): lessons_preview = lessons_preview.replace(_k, _v)
_mattr = 'data-tt-mail data-gmail="' + _mail['{{LESSON_GMAIL}}'] + '" data-outlook="' + _mail['{{LESSON_OUTLOOK}}'] + '"'
lessons, lessons_preview = (x.replace('data-tt-mail', _mattr) for x in (lessons, lessons_preview))
assert '{{LESSON_' not in lessons and '{{LESSON_' not in lessons_preview
if not LESSON_FORM_ID: print('NOTE: LESSON_FORM_ID not set: the lessons paste shows email/phone buttons in the form panel')
# FAQ: one source for the visible questions and the FAQPage schema
import html as _html
_faq = json.loads(src('lessons-faq.json'))
def _linkify(t):
    t = _html.escape(t, quote=False)
    t = t.replace('(905) 235-4653', '<a href="tel:+19052354653">(905) 235-4653</a>')
    t = t.replace('amcdonald@magnagolf.com', '<a href="mailto:amcdonald@magnagolf.com">amcdonald@magnagolf.com</a>')
    t = t.replace('Book a simulator bay online', '<a href="https://thebogeyclub.golfbooking.ca/calendar.php">Book a simulator bay online</a>')
    return t
_faq_html = ('<section class="ls-faq" aria-labelledby="tt-ls-faq-h">\n  <div class="ls-faq-in">\n'
    '    <h2 id="tt-ls-faq-h" class="ls-faq-t"><span class="data">FAQ</span>Golf lessons in Newmarket</h2>\n    <div class="ls-faq-list">\n'
    + ''.join(f'      <details><summary>{_html.escape(f["q"])}</summary><p>{_linkify(f["a"])}</p></details>\n' for f in _faq)
    + '    </div>\n  </div>\n</section>')
assert lessons.count('<!--LS:FAQ-->') == 1
lessons, lessons_preview = (x.replace('<!--LS:FAQ-->', _faq_html) for x in (lessons, lessons_preview))
_P = 'https://thebogeyclub.com/meet-our-pro/'
_ls_schema = {"@context": "https://schema.org", "@graph": [
  {"@type": "Person", "@id": _P + "#andrew", "name": "Andrew McDonald",
   "jobTitle": "Associate Professional, PGA of Canada", "image": "https://thebogeyclub.com/wp-content/uploads/2026/11/1000004121-opt.webp",
   "knowsAbout": ["Golf instruction", "Golf swing technique", "Golf course strategy", "Mental game of golf"],
   "memberOf": {"@type": "Organization", "name": "PGA of Canada"}, "worksFor": BIZ_REF},
  {"@type": "Service", "@id": _P + "#lessons", "name": "Private golf lessons", "serviceType": "Golf lessons",
   "url": _P, "provider": [{"@id": _P + "#andrew"}, BIZ_REF],
   "areaServed": [{"@type": "City", "name": n} for n in ("Newmarket", "Aurora", "East Gwillimbury", "Bradford West Gwillimbury")] + [{"@type": "AdministrativeArea", "name": "York Region"}],
   "audience": {"@type": "Audience", "audienceType": "Golfers of every level, beginner to advanced"},
   "description": "One-on-one indoor golf lessons on Golfzon simulators with Andrew McDonald, PGA of Canada, covering technique, strategy and the mental game."},
  {"@type": "FAQPage", "@id": _P + "#faq", "mainEntity": [
    {"@type": "Question", "name": f["q"], "acceptedAnswer": {"@type": "Answer", "text": f["a"]}} for f in _faq]}]}
_ls_tag = biz_tag + '<script type="application/ld+json">\n' + json.dumps(_ls_schema, indent=2, ensure_ascii=False) + '\n</script>\n'
# Lessons page: the phone booking bar is a single "Book a lesson" button
_dock0 = footer.index('<nav class="dock"'); _dock1 = footer.index('</nav>', _dock0) + len('</nav>')
footer_ls = footer[:_dock0] + ('<nav class="dock solo" aria-label="Quick booking">\n'
    '  <a href="#tt-lesson-form" data-tt-focus="#tt-lesson-form" data-tt-cta="dock-book-lesson">Book a lesson<small>Request a time</small></a>\n</nav>') + footer[_dock1:]
_foot = lambda f: f(footer_ls).replace('<!--BCH:NEWSLETTER-->', '<!-- Existing newsletter signup form goes here -->')
one_ls = ("<!-- THE BOGEY CLUB: MEET OUR PRO page. Paste this whole file into ONE Elementor HTML widget.\n"
          "     Page Settings > Page Layout = Elementor Canvas. Container: Full Width, padding 0. -->\n"
          "<div class=\"tt-one\">\n" + live(head).split('-->', 1)[1].strip() + "\n<style>\n" + css + elementor_fix + "</style>\n"
          + live(header) + "\n" + live(lessons) + "\n" + _foot(live) + "\n" + _ls_tag + "<script>\n" + js + "</script>\n</div>\n")
one_ls = one_ls.replace(IMG_LIVE + '/bogey-club-logo.png', _logo)
one_ls = _fontify(one_ls)
# exactly one shortcode (the lesson form), inside the form card and never inside the script
assert one_ls.count('[wpforms') == (1 if LESSON_FORM_ID else 0)
if LESSON_FORM_ID:
    _sc = one_ls.index('[wpforms')
    assert one_ls.rfind('id="tt-lesson-form"', 0, _sc) > one_ls.rfind('</section>', 0, _sc) and _sc < one_ls.index('<script>\n')
(dist / 'ELEMENTOR-PASTE-LESSONS.html').write_text(one_ls)
(dist / 'ELEMENTOR-PASTE-LESSONS.txt').write_text(one_ls)
(ROOT / 'preview-lessons.html').write_text(f'''<!doctype html>
<html lang="en-CA">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Golf Lessons in Newmarket | The Bogey Club</title>
<meta name="robots" content="noindex">
{prev(head)}<style>
html {{ scroll-behavior: smooth; }}
body {{ margin: 0; background: #FFFFFF; }}
{css}
</style>
{_ls_tag}</head>
<body>
{prev(header)}
<main>
{prev(lessons_preview)}
</main>
{prev(footer_ls).replace('<!--BCH:NEWSLETTER-->', news_demo)}
<script>
{js}</script>
</body>
</html>
''')

# Shared page builder for the inner pages ----------------------------------------
def faq_section(items, title, linkify):
    return ('<section class="ls-faq" aria-labelledby="tt-faq-h">\n  <div class="ls-faq-in">\n'
        f'    <h2 id="tt-faq-h" class="ls-faq-t"><span class="data">FAQ</span>{title}</h2>\n    <div class="ls-faq-list">\n'
        + ''.join(f'      <details><summary>{_html.escape(f["q"])}</summary><p>{linkify(f["a"])}</p></details>\n' for f in items)
        + '    </div>\n  </div>\n</section>')

def faq_schema(items, page):
    return {"@type": "FAQPage", "@id": page + "#faq", "mainEntity": [
        {"@type": "Question", "name": f["q"], "acceptedAnswer": {"@type": "Answer", "text": f["a"]}} for f in items]}

def solo_dock(href, label, small, cta, extra=''):
    return footer[:_dock0] + ('<nav class="dock solo" aria-label="Quick booking">\n'
        f'  <a href="{href}"{extra} data-tt-cta="{cta}">{label}<small>{small}</small></a>\n</nav>') + footer[_dock1:]

def build_page(key, label, body, graph, foot, title, form=None, contact=None, slots=()):
    # contact = an in-page target: the header's Contact links jump there instead of the homepage form
    hdr = header
    if contact:
        assert hdr.count('href="https://thebogeyclub.com/#visit"') == 2
        hdr = hdr.replace('href="https://thebogeyclub.com/#visit"', f'href="{contact}" data-tt-focus="{contact}"')
    # form = (form id, form-box id, preview mock): the WPForms shortcode goes in the page's form slot
    body_prev = body
    # slots = more WPForms forms on the same page: (token, form id or None, preview mock, note shown until the form exists)
    for tok, fid, mock, note in slots:
        assert body.count(tok) == 1, tok
        body_prev = body_prev.replace(tok, mock)
        body = body.replace(tok, ('[' + f'wpforms id="{fid}" title="false" description="false"' + ']') if fid else note)
    if form:
        assert body.count('<!--PG:FORM-->') == 1
        body_prev = body_prev.replace('<!--PG:FORM-->', form[2])
        # form[0] None = the WPForms form isn't created yet: the live page shows form[3] (a "call or email us" note)
        body = body.replace('<!--PG:FORM-->', ('[' + f'wpforms id="{form[0]}" title="false" description="false"' + ']') if form[0] else form[3])
    tag = biz_tag + (('<script type="application/ld+json">\n' + json.dumps({"@context": "https://schema.org", "@graph": graph}, indent=2, ensure_ascii=False) + '\n</script>\n') if graph else '')
    _f = lambda f: f(foot).replace('<!--BCH:NEWSLETTER-->', '<!-- Existing newsletter signup form goes here -->')
    one = (f"<!-- THE BOGEY CLUB: {label} page. Paste this whole file into ONE Elementor HTML widget.\n"
           "     Page Settings > Page Layout = Elementor Canvas. Container: Full Width, padding 0. -->\n"
           "<div class=\"tt-one\">\n" + live(head).split('-->', 1)[1].strip() + "\n<style>\n" + css + elementor_fix + "</style>\n"
           + live(hdr) + "\n" + live(body) + "\n" + _f(live) + "\n" + tag + "<script>\n" + js + "</script>\n</div>\n")
    one = one.replace(IMG_LIVE + '/bogey-club-logo.png', _logo)
    one = _fontify(one)
    assert '<!--LS:' not in one and '<!--PG:' not in one
    assert one.count('[wpforms') == (1 if form and form[0] else 0) + sum(1 for t in slots if t[1])
    assert '<!--EV:' not in one
    if form and form[0]:
        _i = one.index(f'[wpforms id="{form[0]}"')
        assert one.rfind(f'id="{form[1]}"', 0, _i) > one.rfind('</section>', 0, _i) and _i < one.index('<script>\n')
    (dist / f'ELEMENTOR-PASTE-{key}.html').write_text(one)
    (dist / f'ELEMENTOR-PASTE-{key}.txt').write_text(one)
    (ROOT / f'preview-{key.lower()}.html').write_text(f'''<!doctype html>
<html lang="en-CA">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{title}</title>
<meta name="robots" content="noindex">
{prev(head)}<style>
html {{ scroll-behavior: smooth; }}
body {{ margin: 0; background: #FFFFFF; }}
{css}
</style>
{tag}</head>
<body>
{prev(hdr)}
<main>
{prev(body_prev)}
</main>
{prev(foot).replace('<!--BCH:NEWSLETTER-->', news_demo)}
<script>
{js}</script>
</body>
</html>
''')

# Leagues & events (/leagues-and-events/) -------------------------------------------
_LP = 'https://thebogeyclub.com/leagues-and-events/'
_GG = 'https://www.golfgenius.com/register?league_id=13156352750042251586'
_lg_faq = json.loads(src('leagues-faq.json'))
# Winter event registration: the WPForms form number for each event (None = form not created yet;
# the row then shows "call or email us to sign up"). See docs/EVENT-REGISTRATION.md.
EVENT_FORMS = {'scramble': '3588', 'cups': None, 'mp-singles': None, 'mp-bestball': None, 'member': None}
def _ev_note(name):
    return ('<div class="ev-pending"><p><b>Online registration opens soon.</b>To sign up now, call '
            '<a href="tel:+19052354653">(905) 235-4653</a> or email <a href="mailto:golf@thebogeyclub.com?subject='
            + _q(name) + '">golf@thebogeyclub.com</a>.</p></div>')
def _ev_mock(fields, button):
    return ('<div class="wpforms-container wpforms-container-full"><form class="wpforms-form" onsubmit="return false"><div class="wpforms-field-container">'
            + ''.join(fields) + f'</div><div class="wpforms-submit-container"><button type="submit" class="wpforms-submit">{button}</button></div></form></div>')
_R = ' <span class="wpforms-required-label">*</span>'
_ev_slots = [
  ('<!--EV:scramble-->', EVENT_FORMS['scramble'], _ev_mock([
      _mock('Your name' + _R, '<input type="text">', 'wpforms-one-half wpforms-first'),
      _mock('Your phone' + _R, '<input type="tel">', 'wpforms-one-half'),
      _mock('Your email' + _R, '<input type="email">'),
      _mock("Partner's name" + _R, '<input type="text">', 'wpforms-one-half wpforms-first'),
      _mock("Partner's email" + _R, '<input type="email">', 'wpforms-one-half'),
      _mock('When would you like to play?' + _R, '<input type="text" placeholder="e.g. Sat Jan 2, around 2 pm">'),
      _mock('2-Man Scramble entry (team of two)', '<input type="text" value="$160.00" readonly>', 'wpforms-one-half wpforms-first'),
      _mock('HST (13%)', '<input type="text" value="$20.80" readonly>', 'wpforms-one-half'),
      _mock('Total', '<input type="text" value="$180.80" readonly>'),
      _mock('Card', '<input type="text" placeholder="Card number   MM / YY   CVC">')], 'Register and pay $180.80'),
   _ev_note('2-Man Scramble')),
  ('<!--EV:cups-->', EVENT_FORMS['cups'], _ev_note('Bogey Cup'), _ev_note('Bogey Cup')),
  ('<!--EV:mp-singles-->', EVENT_FORMS['mp-singles'], _ev_note('Match Play Singles'), _ev_note('Match Play Singles')),
  ('<!--EV:mp-bestball-->', EVENT_FORMS['mp-bestball'], _ev_note('Match Play 2-Man Best Ball'), _ev_note('Match Play 2-Man Best Ball')),
  ('<!--EV:member-->', EVENT_FORMS['member'], _ev_note('Member Member'), _ev_note('Member Member')),
]
def _ev(eid, name, desc, start, end, offer=None):
    e = {"@type": "SportsEvent", "@id": _LP + "#" + eid, "name": name, "description": desc, "sport": "Golf",
         "startDate": start, "endDate": end, "eventStatus": "https://schema.org/EventScheduled",
         "eventAttendanceMode": "https://schema.org/OfflineEventAttendanceMode", "location": BIZ_REF, "organizer": BIZ_REF,
         "url": _LP + "#" + eid}
    if offer: e["offers"] = offer
    return e
_ev_graph = [
  _ev('scrambles', '2-Man Scramble at The Bogey Club', "A two-person scramble on Golfzon simulators. Play your round any time in the window; $50 of each team's entry goes into the cash pot.",
      '2026-12-28', '2027-01-08', {"@type": "Offer", "name": "Team of two", "price": "160", "priceCurrency": "CAD", "priceSpecification": {"@type": "PriceSpecification", "price": "160", "priceCurrency": "CAD", "valueAddedTaxIncluded": False}, "url": _LP + "#scrambles", "availability": "https://schema.org/InStock"}),
  _ev('match-play-singles', 'Match Play: Singles', 'Net match play for 16 players, two weeks per round, with a qualifier to seed the bracket.', '2027-01-11', '2027-03-14'),
  _ev('match-play-best-ball', 'Match Play: 2-Man Best Ball', 'Net best ball match play for 16 teams of two, two weeks per round, with a qualifier to seed the bracket.', '2027-01-11', '2027-03-14'),
  _ev('member-member', 'Member Member: The Bogey Club Winter Finale', 'The season finale for 8 teams of two in 2 flights, with 36 holes guaranteed. Open to everyone.', '2027-05-01', '2027-05-01'),
]
def _lg_link(t):
    t = _html.escape(t, quote=False)
    t = t.replace('(905) 235-4653', '<a href="tel:+19052354653">(905) 235-4653</a>')
    t = t.replace('golf@thebogeyclub.com', '<a href="mailto:golf@thebogeyclub.com" data-tt-mail>golf@thebogeyclub.com</a>')
    t = t.replace('online through Golf Genius', f'<a href="{_GG}" target="_blank" rel="noopener">online through Golf Genius</a>')
    return t
leagues = src('leagues.html')
assert leagues.count('<!--LS:FAQ-->') == 1
leagues = leagues.replace('<!--LS:FAQ-->', faq_section(_lg_faq, 'Golf leagues in Newmarket', _lg_link))
build_page('LEAGUES', 'LEAGUES & EVENTS', leagues, [
  {"@type": "SportsEvent", "@id": _LP + "#mens-night", "name": "Men's Night '26–'27: The Bogey Club Indoor Golf League",
   "description": "A 24-week indoor golf league on Golfzon simulators: a different format every week, weekly prizes, two season titles and a Player of the Year race. 32 roster spots.",
   "sport": "Golf", "startDate": "2026-11-03T19:00:00-05:00", "endDate": "2027-04-27", "eventStatus": "https://schema.org/EventScheduled",
   "eventAttendanceMode": "https://schema.org/OfflineEventAttendanceMode",
   "eventSchedule": {"@type": "Schedule", "repeatFrequency": "P1W", "byDay": "https://schema.org/Tuesday", "startTime": "19:00",
                     "startDate": "2026-11-03", "endDate": "2027-04-27", "scheduleTimezone": "America/Toronto"},
   "location": BIZ_REF, "organizer": BIZ_REF,
   "image": "https://thebogeyclub.com/wp-content/uploads/2026/11/Sim-People-opt.webp",
   "maximumAttendeeCapacity": 32,
   "offers": [{"@type": "Offer", "name": "One season", "price": "999", "priceCurrency": "CAD", "url": _GG, "availability": "https://schema.org/InStock"},
              {"@type": "Offer", "name": "Both seasons", "price": "1799", "priceCurrency": "CAD", "url": _GG, "availability": "https://schema.org/InStock"}]},
  *_ev_graph,
  faq_schema(_lg_faq, _LP)],
  solo_dock('#register', 'Register for an event', 'Scrambles, cups, match play', 'dock-leagues'),
  'Indoor Golf Leagues in Newmarket | The Bogey Club',
  contact='#tt-lg-form', slots=_ev_slots,
  form=('3352', 'tt-lg-form', '<div class="wpforms-container wpforms-container-full"><form class="wpforms-form" onsubmit="return false"><div class="wpforms-field-container">'
    + _mock('Name <span class="wpforms-required-label">*</span>', '<input type="text">', 'wpforms-one-half wpforms-first')
    + _mock('Email <span class="wpforms-required-label">*</span>', '<input type="email">', 'wpforms-one-half')
    + _mock('Phone', '<input type="tel">', 'wpforms-one-half wpforms-first')
    + _mock('About', '<select><option>General question</option><option>Golf booking</option><option>Karaoke</option><option>Private event</option><option>Leagues &amp; lessons</option><option>Sponsorship</option></select>', 'wpforms-one-half')
    + _mock('Message <span class="wpforms-required-label">*</span>', '<textarea></textarea>')
    + '</div><div class="wpforms-submit-container"><button type="submit" class="wpforms-submit">Send message</button></div></form></div>'))

# Private events (/private-events/) ----------------------------------------------
_PE = 'https://thebogeyclub.com/private-events/'
_pe_faq = json.loads(src('events-faq.json'))
def _pe_link(t):
    t = _html.escape(t, quote=False)
    return t.replace('(905) 235-4653', '<a href="tel:+19052354653">(905) 235-4653</a>')
events = src('events.html')
assert events.count('<!--LS:FAQ-->') == 1
events = events.replace('<!--LS:FAQ-->', faq_section(_pe_faq, 'Private events in Newmarket', _pe_link))
build_page('PRIVATE-EVENTS', 'PRIVATE EVENTS', events, [faq_schema(_pe_faq, _PE)],
  solo_dock('#tt-pe-form', 'Plan your event', 'Reply within 24 hours', 'dock-events', ' data-tt-focus="#tt-pe-form"'),
  'Private Event & Party Venue in Newmarket | The Bogey Club',
  contact='#tt-pe-form',
  form=('3129', 'tt-pe-form', '<div class="wpforms-container wpforms-container-full"><form class="wpforms-form" onsubmit="return false"><div class="wpforms-field-container">'
    + _mock('Name <span class="wpforms-required-label">*</span>', '<input type="text">', 'wpforms-one-half wpforms-first')
    + _mock('Email <span class="wpforms-required-label">*</span>', '<input type="email">', 'wpforms-one-half')
    + _mock('Phone', '<input type="tel">', 'wpforms-one-half wpforms-first')
    + _mock('Event date', '<input type="text">', 'wpforms-one-half')
    + _mock('Tell us about your event', '<textarea></textarea>')
    + '</div><div class="wpforms-submit-container"><button type="submit" class="wpforms-submit">Send inquiry</button></div></form></div>'))

# About us (/about-us/): built and kept ready, but not linked from the menus while the club has no About page.
# About us (/about-us/) -------------------------------------------------------
_AP = 'https://thebogeyclub.com/about-us/'
build_page('ABOUT', 'ABOUT US', src('about.html'), [
  {"@type": "NewsArticle", "headline": "'Everybody's hungry to golf': Kearley siblings bring virtual greens to Newmarket",
   "url": "https://www.newmarkettoday.ca/local-news/everybodys-hungry-to-golf-kearley-siblings-bring-virtual-greens-to-newmarket-5151221",
   "publisher": {"@type": "Organization", "name": "Newmarket Today"}, "about": BIZ_REF}],
  footer, "About The Bogey Club | Newmarket's Indoor Golf Lounge")

# FAQs (/faqs/) ------------------------------------------------------------------
# The visible questions and the FAQPage schema both come from src/faq.json, so they always match.
_FQ = 'https://thebogeyclub.com/faqs/'
_faqs_body = ('<div class="tt">\n<style>.faqpage{max-width:820px;margin:0 auto;padding:clamp(96px,14vw,160px) 20px 72px}.faqpage h1{margin:0 0 .4em}'
  '.faqpage .lede{margin:0 0 2em}.faqpage h2{margin:2.2em 0 .6em}.faqpage h3{margin:1.6em 0 .35em;font-size:1.15rem}.faqpage p{margin:0 0 .8em;line-height:1.6}</style>\n'
  '<main id="main" class="faqpage tt-drawer-body">\n'
  '<h1 class="h-l">FAQs: The Bogey Club, Newmarket\'s golf simulator bar</h1>\n'
  '<p class="lede">Golf, food, events and everything in between at 17705 Leslie Street, Unit 5, Newmarket.</p>\n'
  + ''.join('<h2>' + _hf.escape(g['group']) + '</h2>\n' + ''.join(f'<h3>{_hf.escape(i["q"])}</h3>\n<p>{_faq_link(i["a"])}</p>\n' for i in g['items']) for g in _fq)
  + '<div class="tt-drawer-sum tt-drawer-ask">\n      <h3>Still have a question?</h3>\n'
  '      <p>Call <a href="tel:+19052354653">(905) 235-4653</a>, email <a href="mailto:golf@thebogeyclub.com">golf@thebogeyclub.com</a>, '
  'or <a href="https://thebogeyclub.com/#visit">send us a message</a>. We\'re at 17705 Leslie Street, Unit 5, Newmarket.</p>\n    </div>\n</main>\n</div>')
_saved_header = header
header = header.replace(' data-tt-drawer="tt-faq" aria-haspopup="dialog" aria-controls="tt-faq"', '')  # on /faqs/ the menu link is the page itself
build_page('FAQS', 'FAQS', _faqs_body,
  [{"@type": "FAQPage", "@id": _FQ + "#faq", "url": _FQ, "about": BIZ_REF, "mainEntity": [
     {"@type": "Question", "name": i["q"], "acceptedAnswer": {"@type": "Answer", "text": i["a"]}} for g in _fq for i in g['items']]}],
  footer, 'FAQs | The Bogey Club')
header = _saved_header

# Booking confirmed (/booking-confirmed/): GolfBooking sends paying customers here.
# Not in any menu; set to noindex in AIOSEO. Fires the GA4 event simulator_booking_paid once.
_bkc_body = """<div class="tt">
<style>
.tt .bkc { min-height: 62vh; display: grid; align-content: center; justify-items: center; text-align: center; padding: clamp(96px,14vw,150px) 20px 90px; background: var(--mist); }
.tt .bkc .data { margin-bottom: 16px; }
.tt .bkc .lede { margin: 18px auto 0; max-width: 52ch; }
.tt .bkc .acts { display: flex; gap: 10px; flex-wrap: wrap; justify-content: center; margin-top: 30px; }
.tt .bkc .btn-line { border-color: var(--pine); color: var(--pine); }
</style>
<main id="main" class="bkc">
  <p class="data">Booking confirmed</p>
  <h1 class="h-l">You're booked! See you on the tee</h1>
  <p class="lede">Thanks for booking a bay at The Bogey Club, 17705 Leslie Street, Unit 5, Newmarket. Need to change something? Call us at <a href="tel:+19052354653">(905) 235-4653</a>.</p>
  <div class="acts">
    <a class="btn btn-red" href="https://www.google.com/maps/dir/?api=1&amp;destination=The+Bogey+Club%2C+17705+Leslie+St+Unit+5%2C+Newmarket%2C+ON+L3Y+3E3" target="_blank" rel="noopener">Get directions</a>
    <a class="btn btn-line" href="https://thebogeyclub.com/">Back to the homepage</a>
  </div>
</main>
</div>
<script>
/* GA4 conversion: fire simulator_booking_paid once per booking. Uses the site's existing
   Google tag (Site Kit). A reload of this page in the same tab doesn't count it twice. */
(function () {
  var key = 'tbc_booking_paid:' + location.search;
  try { if (sessionStorage.getItem(key)) return; sessionStorage.setItem(key, '1'); } catch (e) {}
  window.dataLayer = window.dataLayer || [];
  if (typeof window.gtag !== 'function') { window.gtag = function () { window.dataLayer.push(arguments); }; }
  window.gtag('event', 'simulator_booking_paid');
})();
</script>"""
build_page('BOOKING-CONFIRMED', 'BOOKING CONFIRMED', _bkc_body, [], footer, "You're booked! | The Bogey Club")

# Custom-coded pages (src/pages/): the live widget code, plus the site-wide business
# block and the NAP footer appended at the end. Paste each into its page's HTML widget.
NAP_FOOTER = """<footer class="bc-nap" aria-label="The Bogey Club location and hours">
<style>
.bc-nap { background: #233E31; color: rgba(255,255,255,.82); padding: 44px 20px 48px; text-align: center; font-family: system-ui, -apple-system, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; font-size: 15px; line-height: 1.65; }
.bc-nap address { font-style: normal; margin: 0; }
.bc-nap b { display: block; color: #fff; font-size: 17px; font-weight: 600; margin-bottom: 4px; }
.bc-nap a { color: #D7C9A4; text-decoration: underline; text-underline-offset: 3px; }
.bc-nap p { margin: 12px 0 0; color: rgba(255,255,255,.82); }
@media (max-width: 860px) { .bc-nap { padding-bottom: 110px; } }
</style>
<address><b>The Bogey Club</b>17705 Leslie Street, Unit 5, Newmarket, ON L3Y 3E3, Canada<br><a href="tel:+19052354653">(905) 235-4653</a></address>
<p>Bar and staffed bays: 9:00 am to 12:00 am daily<br>Automated bays: open 24/7 (booked online)</p>
<p><a href="https://www.instagram.com/the.bogeyclub/" target="_blank" rel="noopener">Instagram</a> · <a href="https://www.facebook.com/profile.php?id=100087776086796" target="_blank" rel="noopener">Facebook</a></p>
</footer>
"""
for _name, _key, _nap in [('our-simulators', 'SIMULATORS', True), ('karaoke', 'KARAOKE', True),
                          ('the-bogey-club-classic-2026', 'CLASSIC-2026', False)]:
    _c = (ROOT / 'src' / 'pages' / (_name + '.html')).read_text().rstrip() + '\n'
    assert '"@type": "PostalAddress"' not in _c, _name + ': business schema already in the page code'
    _c += ('\n' + NAP_FOOTER if _nap else '') + biz_tag
    (dist / f'ELEMENTOR-PASTE-{_key}.txt').write_text(_c)
# 2025 photo gallery (plain WordPress page): business block + footer for a Custom HTML block
(dist / 'GALLERY-2025-ADD-THIS.txt').write_text(NAP_FOOTER + biz_tag)

print('built dist/ (' + str(len(files)) + ' files + uploads/) and preview.html; fonts:', sorted(have))
PY
