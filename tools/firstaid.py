import pymupdf, re, os, io, json, statistics, shutil
from PIL import Image

# Paths resolve from the repo, so this runs wherever it is cloned. The source
# PDF is not redistributed here — point SRC at your own copy of TC 4-02.1, or
# set FIRSTAID_PDF. Its outputs (App/figures, App/tc4-02-1.json) are committed,
# so nothing below needs running to build the app.
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("FIRSTAID_PDF", os.path.join(REPO, "sources", "4-02x1_2018.pdf"))
FIGDIR = os.path.join(REPO, "App", "figures")
doc = pymupdf.open(SRC)

# Figures, same method that worked for FM 21-76: the page's embedded image
# rects bound each figure exactly.
by_page = {}
for i, page in enumerate(doc):
    rects = []
    for info in page.get_images(full=True):
        try: rects += list(page.get_image_rects(info[0]))
        except Exception: pass
    rects = [r for r in rects if r.width > 120 and r.height > 90]
    names = []
    for n, r in enumerate(sorted(rects, key=lambda r: r.y0)):
        pix = page.get_pixmap(dpi=100, clip=r & page.rect)
        name = f"fa{i+1}_{n}"
        Image.open(io.BytesIO(pix.tobytes("png"))).convert("L").quantize(colors=16)\
             .save(f"{FIGDIR}/{name}.png", optimize=True)
        names.append(name)
    if names: by_page[i] = names

def clean(t):
    t = re.sub(r"([A-Za-z])[’'] ([a-z]\b)", r"\1’\2", t)
    t = re.sub(r"\s+([,.;:!?])", r"\1", t)
    t = re.sub(r"\(\s+", "(", t); t = re.sub(r"\s+\)", ")", t)
    return re.sub(r"[ \t]{2,}", " ", t).strip()

def reflow(lines):
    body = [l for l in lines if l.strip()]
    if not body: return ""
    width = statistics.median(len(l) for l in body)
    out, buf = [], []
    def flush():
        if buf: out.append(" ".join(x.strip() for x in buf).strip()); buf.clear()
    for s in (l.strip() for l in lines):
        if not s: flush(); continue
        if s in ("•","-","–","*"): continue
        if s.startswith(("•","-","–","*")) or re.match(r"^\(?\d+[.)]\s", s):
            flush(); out.append(s); continue
        buf.append(s)
        if len(s) < width*0.80 and re.search(r"[.!?:]$", s): flush()
    flush()
    return re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip()

pages = []
for p in doc:
    t = "\n".join(l for l in p.get_text().splitlines()
                  if not re.match(r"\s*TC 4-02\.1", l)
                  and not re.match(r"\s*\d+\s*$", l)
                  and "January 2016" not in l
                  and not re.match(r"\s*Figure\s+\d+-\d+", l))
    pages.append(t.strip())

# Chapter bodies start on a page whose text opens with "Chapter N".
bounds = []
for i, t in enumerate(pages):
    head = "\n".join(t.splitlines()[:3])
    m = re.search(r"Chapter\s+(\d+)\s*\n+([A-Z][A-Za-z ,\-]{4,60})", head)
    if m and i > 8:
        bounds.append((i, int(m.group(1)), m.group(2).strip().title()))
# keep only the first appearance of each chapter number, in order
seen, clean_bounds = set(), []
for b in bounds:
    if b[1] in seen: continue
    seen.add(b[1]); clean_bounds.append(b)

chapters = []
for idx, (start, num, title) in enumerate(clean_bounds):
    end = clean_bounds[idx+1][0] if idx+1 < len(clean_bounds) else len(pages)
    tagged = []
    for pi in range(start, end):
        for line in pages[pi].splitlines(): tagged.append((pi, line))
    sections, cur, buf = [], "Overview", []
    def close():
        if not buf: return
        figs = [n for p in sorted({p for p,_ in buf}) for n in by_page.get(p, [])]
        text = clean(reflow([l for _, l in buf]))
        if len(text) > 100 or figs:
            for f in figs: text += f"\n[[FIG:{f}]]"
            sections.append({"heading": clean(cur), "text": text, "figures": []})
    for pi, line in tagged:
        s = line.strip()
        if s and len(s) < 60 and re.match(r"^[A-Z][A-Z0-9 ,\-/()'’]+$", s) and len(s.split()) <= 8:
            close(); cur, buf = s.title(), []
        else:
            buf.append((pi, line))
    close()
    if sections: chapters.append({"number": num, "title": title, "sections": sections})

out = {"title": "Army First Aid Manual", "designation": "TC 4-02.1",
       "note": "A United States Government work, not subject to copyright. Published January 2016; approved for public release. Supersedes FM 4-25.11 (2002) and has itself been superseded by ATP 4-02.11 (2026) — check current doctrine for anything critical.",
       "chapters": chapters}
path = os.path.join(REPO, "App", "tc4-02-1.json")
json.dump(out, open(path, "w"), ensure_ascii=False)
figs = len([f for f in os.listdir(FIGDIR) if f.startswith("fa")])
print(f"{len(chapters)} chapters, {sum(len(c['sections']) for c in chapters)} sections, "
      f"{os.path.getsize(path)/1024:.0f} KB text, {figs} figures")
for c in chapters[:8]: print(f"  {c['number']:>2}. {c['title']:<40} {len(c['sections'])} sections")
