"""Pull US Government preparedness pages and keep their text VERBATIM.

These are public-domain works (17 USC 105), so the right thing is to carry the
whole page as published rather than a digest of it. Earlier versions of these
articles were condensed by hand, which made them look authoritative while not
actually being the source text.
"""
import re, html, json, os, subprocess

PAGES = [
    ("Floods",            "Ready.gov (FEMA)", "https://www.ready.gov/floods"),
    ("Winter Weather",    "Ready.gov (FEMA)", "https://www.ready.gov/winter-weather"),
    ("Earthquakes",       "Ready.gov (FEMA)", "https://www.ready.gov/earthquakes"),
    ("Extreme Heat",      "Ready.gov (FEMA)", "https://www.ready.gov/heat"),
    ("Wildfires",         "Ready.gov (FEMA)", "https://www.ready.gov/wildfires"),
    ("Power Outages",     "Ready.gov (FEMA)", "https://www.ready.gov/power-outages"),
    ("Tornadoes",         "Ready.gov (FEMA)", "https://www.ready.gov/tornadoes"),
    ("Hurricanes",        "Ready.gov (FEMA)", "https://www.ready.gov/hurricanes"),
    ("Thunderstorms & Lightning", "Ready.gov (FEMA)", "https://www.ready.gov/thunderstorms-lightning"),
    ("Home Fires",        "Ready.gov (FEMA)", "https://www.ready.gov/home-fires"),
    ("Landslides & Debris Flow", "Ready.gov (FEMA)", "https://www.ready.gov/landslides-debris-flow"),
    ("Drought",           "Ready.gov (FEMA)", "https://www.ready.gov/drought"),
    ("Lightning Safety",  "National Weather Service", "https://www.weather.gov/safety/lightning-tips"),
    ("Avalanche",         "Ready.gov (FEMA)", "https://www.ready.gov/avalanche"),
    ("Tsunamis",          "Ready.gov (FEMA)", "https://www.ready.gov/tsunamis"),
    ("Volcanoes",         "Ready.gov (FEMA)", "https://www.ready.gov/volcanoes"),
    ("Severe Weather",    "Ready.gov (FEMA)", "https://www.ready.gov/severe-weather"),
    ("Water",             "Ready.gov (FEMA)", "https://www.ready.gov/water"),
    ("Food",              "Ready.gov (FEMA)", "https://www.ready.gov/food"),
    ("Build a Kit",       "Ready.gov (FEMA)", "https://www.ready.gov/kit"),
    ("Make a Plan",       "Ready.gov (FEMA)", "https://www.ready.gov/plan"),
    ("Evacuation",        "Ready.gov (FEMA)", "https://www.ready.gov/evacuation"),
    ("Radiation Emergencies", "Ready.gov (FEMA)", "https://www.ready.gov/radiation"),
    ("Hazardous Materials",   "Ready.gov (FEMA)", "https://www.ready.gov/hazardous-materials-incidents"),
    ("Household Chemicals",   "Ready.gov (FEMA)", "https://www.ready.gov/household-chemical-emergencies"),
    ("Emergency Alerts",  "Ready.gov (FEMA)", "https://www.ready.gov/alerts"),
    ("Winter Safety",     "National Weather Service", "https://www.weather.gov/safety/winter-during"),
    ("Tornado Safety",    "National Weather Service", "https://www.weather.gov/safety/tornado-during"),
    ("Thunderstorm Safety","National Weather Service", "https://www.weather.gov/safety/thunderstorm-during"),
    ("Rip Current Safety","National Weather Service", "https://www.weather.gov/safety/ripcurrent"),
    ("Wind Chill",        "National Weather Service", "https://www.weather.gov/safety/cold-wind-chill-chart"),
    ("Flood Safety After","National Weather Service", "https://www.weather.gov/safety/flood-after"),
    ("Bear Safety",       "National Park Service", "https://www.nps.gov/subjects/bears/safety.htm"),
    ("Hiking Safety",     "National Park Service", "https://www.nps.gov/articles/hiking-safety.htm"),
    ("Watching Wildlife Safely", "National Park Service", "https://www.nps.gov/subjects/watchingwildlife/index.htm"),
    ("Lightning Safety",  "National Park Service", "https://www.nps.gov/articles/lightning-safety.htm"),
    ("Flooding",          "Environmental Protection Agency", "https://www.epa.gov/natural-disasters/flooding"),
    ("Wildfires and Air Quality", "Environmental Protection Agency", "https://www.epa.gov/natural-disasters/wildfires"),
    ("Hurricanes",        "Environmental Protection Agency", "https://www.epa.gov/natural-disasters/hurricanes"),
    ("Life Jacket Safety", "US Coast Guard", "https://www.uscgboating.org/recreational-boaters/life-jacket-wear-wearing-your-life-jacket.php"),
    ("Wildlife Safety",   "National Park Service", "https://www.nps.gov/subjects/watchingwildlife/safety.htm"),
    ("Cold Water Safety", "National Weather Service", "https://www.weather.gov/safety/coldwater"),
    ("First Aid",         "MedlinePlus (NIH)", "https://medlineplus.gov/firstaid.html"),
    ("Bleeding",          "MedlinePlus (NIH)", "https://medlineplus.gov/ency/article/000045.htm"),
    ("Shock",             "MedlinePlus (NIH)", "https://medlineplus.gov/ency/article/000039.htm"),
    ("Hypothermia",       "MedlinePlus (NIH)", "https://medlineplus.gov/ency/article/000038.htm"),
    ("Heat Emergencies",  "MedlinePlus (NIH)", "https://medlineplus.gov/ency/article/000056.htm"),
    ("Snake Bites",       "MedlinePlus (NIH)", "https://medlineplus.gov/ency/article/000031.htm"),
    ("Heat Safety",       "National Weather Service", "https://www.weather.gov/safety/heat-during"),
    ("Flood Safety",      "National Weather Service", "https://www.weather.gov/safety/flood-during"),
]

# A 404 served with a 200 looks like a perfectly good page to a scraper. Three
# error pages shipped as "official guidance" before this check existed.
ERROR_PAGE = re.compile(r"(page not found|can't find the page|we can't find|"
                        r"error code|access denied|you don't have permission|"
                        r"the page you're looking for)", re.I)

# Site furniture that survives HTML stripping: video players, result filters,
# share widgets.
JUNK_LINE = re.compile(r"^(embed|embed video|close|copy|show|sort by|relevance|"
                       r"recently updated|date released|title|loading results\.\.\.|tags:|"
                       r"narrow by .*|visit our keyboard shortcuts.*|duration:.*|"
                       r"nps photo|this site|all nps|experience your america\.|"
                       r"download the nps app.*|visit homepage|--+>|share|print|"
                       r"last updated:.*|was this page helpful\??|yes|no|\d+)$", re.I)

STOP = re.compile(r"(Site Index|Accessibility|Privacy Policy|FOIA|No Fear Act|"
                  r"Vulnerability Disclosure|USA\.gov|Office of Inspector General|"
                  r"Contact The National Park Service|NPS FAQ|Disclaimer|"
                  r"Last Updated|Return to top|Federal Emergency Management|"
                  r"Sign up for email|Related Content|Footer|Connect With Us|"
                  r"An official website|Was this page helpful)", re.I)

def extract(url):
    raw = subprocess.run(["curl", "-sL", "-A", "Mozilla/5.0", url],
                         capture_output=True, text=True, timeout=90).stdout
    if not raw or len(raw) < 2000:
        return []
    body = re.sub(r"<(script|style|svg|noscript)[^>]*>.*?</\1>", " ", raw, flags=re.S | re.I)
    body = re.sub(r"<li[^>]*>", "\n• ", body, flags=re.I)
    body = re.sub(r"<h([1-4])[^>]*>", "\n###", body, flags=re.I)
    body = re.sub(r"</(p|h[1-4]|li|div|section|tr)>", "\n", body, flags=re.I)
    text = html.unescape(re.sub(r"<[^>]+>", "", body))
    lines = [re.sub(r"[ \t]+", " ", l).strip() for l in text.splitlines()]
    lines = [l for l in lines if l]

    # Content begins at the first substantial paragraph; everything before it
    # is site chrome and the hazard navigation list.
    start = next((i for i, l in enumerate(lines)
                  if len(l) > 140 and not l.startswith("•")), None)
    if start is None:
        # NWS pages open with a long nav and no lead paragraph. Start at the
        # first heading that is actually followed by content.
        for i, l in enumerate(lines):
            if not l.startswith("###") or i < 10:
                continue
            if any(len(a) > 55 for a in lines[i + 1:i + 6]):
                start = i
                break
    if start is None:
        return []
    if ERROR_PAGE.search(" ".join(lines[:40])):
        return []                       # it's an error page, not the document

    out, seen = [], set()
    for l in lines[start:]:
        if JUNK_LINE.match(l):
            continue
        if STOP.search(l) and len(out) > 6:
            break
        if l in seen and not l.startswith("###"):
            continue
        seen.add(l)
        if l in ("Image", "Menu", "Español"):
            continue
        out.append(l)
    return out

docs = []
for title, source, url in PAGES:
    lines = extract(url)
    if len(lines) < 8:
        print(f"  SKIP {title:<28} ({len(lines)} lines)")
        continue
    sections, head, buf = [], "Overview", []
    for l in lines:
        if l.startswith("###"):
            if buf: sections.append({"heading": head, "text": "\n".join(buf)})
            head, buf = l.lstrip("# ").strip() or "Overview", []
        else:
            buf.append(l)
    if buf: sections.append({"heading": head, "text": "\n".join(buf)})
    def is_navigation(sec):
        lines = [l for l in sec["text"].split("\n") if l.strip()]
        if len(lines) < 4:
            return False
        short = sum(1 for l in lines if len(l.strip()) < 32)
        return short / len(lines) > 0.7      # a list of links, not prose

    sections = [s for s in sections if len(s["text"]) > 60 and not is_navigation(s)]
    chars = sum(len(s["text"]) for s in sections)
    docs.append({"title": title, "source": source, "url": url, "sections": sections})
    print(f"  ok   {title:<28} {len(sections):>2} sections  {chars:>6} chars  [{source}]")

# The EPA guide is a PDF, not a web page, so it joins here rather than in the
# fetch loop. Keeping it inside this script means a rerun doesn't drop it —
# which is exactly what happened the first time it was added by hand.
try:
    from pypdf import PdfReader
    r = PdfReader("/tmp/armypubs2/epa816f153.pdf")
    raw = "\n".join((pg.extract_text() or "") for pg in r.pages)
    raw = re.sub(r"[\uE000-\uF8FF]", "\u2022", raw)
    keep = []
    for l in raw.splitlines():
        t = re.sub(r"\s+", " ", l).strip()
        if not t or re.match(r"^(EPA|Office of Water|www\.epa\.gov|\d+)$", t, re.I):
            continue
        keep.append(t)
    out2, buf2 = [], []
    def flush2():
        if buf2: out2.append(" ".join(buf2).strip()); buf2.clear()
    for t in keep:
        if t.startswith(("\u2022", "\u2212", "\u2013")):
            flush2(); out2.append("\u2022 " + t.lstrip("\u2022\u2212\u2013 ").strip())
        elif out2 and out2[-1].startswith("\u2022 ") and not buf2 and t[:1].islower():
            out2[-1] += " " + t
        else:
            buf2.append(t)
            if re.search(r"[.!?:]$", t) and len(t) < 90: flush2()
    flush2()
    docs.append({"title": "Emergency Disinfection of Drinking Water",
                 "source": "Environmental Protection Agency",
                 "url": "https://www.epa.gov/ground-water-and-drinking-water/emergency-disinfection-drinking-water",
                 "sections": [{"heading": "Overview", "text": "\n".join(out2)}]})
    print("  ok   Emergency Disinfection of Drinking Water  [EPA, from PDF]")
except Exception as e:
    print("  SKIP EPA PDF:", e)

# Resolved from the repo so this runs wherever it is cloned.
path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                    "App", "govdocs.json")
json.dump({"documents": docs}, open(path, "w"), ensure_ascii=False)
print(f"\n{len(docs)} documents, {os.path.getsize(path)/1024:.0f} KB")
