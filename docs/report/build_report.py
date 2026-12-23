"""Build ScamShield_Project_Report.pdf from report.src.html.

Pass 1 renders without page numbers in the table of contents; the headings are then
located in the PDF text and pass 2 renders again with the real page numbers.
Usage:  python docs/report/build_report.py
"""
import html
import re
import subprocess
import sys
from pathlib import Path

import pdfplumber

HERE = Path(__file__).resolve().parent
SRC = HERE / "report.src.html"
OUT = HERE / "ScamShield_Project_Report.pdf"
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"


def strip_tags(s: str) -> str:
    return html.unescape(re.sub(r"<[^>]+>", " ", s)).replace("\xa0", " ").strip()


def collect(src: str):
    heads = []
    for m in re.finditer(r'<(h1|h2)([^>]*)id="([^"]+)"[^>]*>(.*?)</\1>', src, re.S):
        level, _, hid, inner = m.groups()
        if hid in ("toc-h", "lof-h", "abstract"):
            continue
        chno = re.search(r'<span class="chno">(.*?)</span>', inner, re.S)
        text = strip_tags(re.sub(r'<span class="chno">.*?</span>', "", inner, flags=re.S))
        label = (strip_tags(chno.group(1)) + ": " if chno else "") + text
        heads.append((level, hid, label, text))
    figs = []
    for m in re.finditer(r'<figure id="([^"]+)">.*?<figcaption>(.*?)</figcaption>', src, re.S):
        figs.append((m.group(1), strip_tags(m.group(2))))
    return heads, figs


def toc_html(heads, pages):
    rows = ['<table class="toc">']
    for level, hid, label, _ in heads:
        rows.append(f'<tr class="{level}"><td>{html.escape(label)}</td><td class="n">{pages.get(hid, "")}</td></tr>')
    rows.append("</table>")
    return "\n".join(rows)


def lof_html(figs, pages):
    rows = ['<table class="toc">']
    for fid, cap in figs:
        rows.append(f'<tr class="h2"><td>{html.escape(cap)}</td><td class="n">{pages.get(fid, "")}</td></tr>')
    rows.append("</table>")
    return "\n".join(rows)


def render(html_text: str, pdf: Path) -> None:
    tmp = HERE / "_render.html"
    tmp.write_text(html_text, encoding="utf-8")
    subprocess.run(
        [EDGE, "--headless=new", "--disable-gpu", "--no-pdf-header-footer", "--allow-file-access-from-files",
         f"--print-to-pdf={pdf}", tmp.as_uri()],
        check=True, capture_output=True, timeout=300,
    )
    tmp.unlink(missing_ok=True)


def find_pages(pdf: Path, heads, figs):
    pages = {}
    with pdfplumber.open(pdf) as doc:
        texts = [re.sub(r"\s+", " ", p.extract_text() or "") for p in doc.pages]
    start = 0
    for i, t in enumerate(texts):
        if "List of Figures" in t.title() or "LIST OF FIGURES" in t:
            start = i + 1  # content begins after the list of figures (may span pages)
    # skip any further list-of-figures page
    while start < len(texts) and "Figure 4.1" in texts[start] and "Chapter 1" not in texts[start].title():
        start += 1
    cursor = start
    for level, hid, label, text in heads:
        key = re.sub(r"\s+", " ", text).strip().lower()
        for i in range(cursor, len(texts)):
            if key in texts[i].lower():
                pages[hid] = i + 1
                cursor = i
                break
    cursor = start
    for fid, cap in figs:
        key = re.sub(r"\s+", " ", cap).strip().lower()[:40]
        for i in range(cursor, len(texts)):
            if key in texts[i].lower():
                pages[fid] = i + 1
                cursor = i
                break
    return pages, len(texts)


def main() -> int:
    src = SRC.read_text(encoding="utf-8")
    heads, figs = collect(src)
    pass1 = src.replace("<!--TOC-->", toc_html(heads, {})).replace("<!--LOF-->", lof_html(figs, {}))
    render(pass1, OUT)
    pages, total = find_pages(OUT, heads, figs)
    missing = [h[1] for h in heads if h[1] not in pages] + [f[0] for f in figs if f[0] not in pages]
    if missing:
        print("WARNING: not found in PDF:", missing)
    pass2 = src.replace("<!--TOC-->", toc_html(heads, pages)).replace("<!--LOF-->", lof_html(figs, pages))
    render(pass2, OUT)
    pages2, total2 = find_pages(OUT, heads, figs)
    if pages2 != pages:
        print("Page numbers shifted after pass 2; running one more pass")
        pass3 = src.replace("<!--TOC-->", toc_html(heads, pages2)).replace("<!--LOF-->", lof_html(figs, pages2))
        render(pass3, OUT)
        total2 = find_pages(OUT, heads, figs)[1]
    print(f"Wrote {OUT} ({total2} pages)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
