#!/usr/bin/env python3
"""
Parse KamusKutai-Indonesia.pdf (/tmp/kutai.pdf) into structured entries.
Method:
- Use pymupdf dict extraction, split pages into left/right columns via x coordinate.
- Sort lines by y, reconstruct reading order left-col then right-col.
- Merge hyphenated line breaks (- at EOL).
- Detect entries via regex: lemma (dot-separated) + optional /pron/ + POS (n,v,a,p,adv,pron,int,num,konj,prep).
- Keep raw text, then clean into kata, arti, contoh, terjemahan.
Outputs:
- tool/kutai_raw.json (sample page texts)
- tool/kutai_parsed.json (intermediate cleaned entries with raw)
- tool/kutai_parsed_full.json (all entries)
"""
import re, json, sys
from pathlib import Path

PDF_PATH = "/tmp/kutai.pdf"
OUT_RAW = Path("/home/work/KK/tool/kutai_raw.json")
OUT_PARSED = Path("/home/work/KK/tool/kutai_parsed.json")
OUT_FULL = Path("/home/work/KK/tool/kutai_parsed_full.json")

try:
    import pymupdf
except ImportError:
    import subprocess
    subprocess.check_call([sys.executable, "-m", "pip", "install", "--break-system-packages", "-q", "pymupdf"])
    import pymupdf

def extract_pages_columns():
    doc = pymupdf.open(PDF_PATH)
    n_pages = len(doc)
    print(f"PDF pages: {n_pages}")
    pages_text = []
    for idx in range(n_pages):
        page = doc[idx]
        w = page.rect.width
        pdict = page.get_text("dict")
        blocks = []
        for b in pdict["blocks"]:
            if "lines" not in b:
                continue
            for line in b["lines"]:
                x0 = line["bbox"][0]
                y0 = line["bbox"][1]
                text = "".join([s["text"] for s in line["spans"]]).strip()
                if not text:
                    continue
                blocks.append((x0, y0, text))
        # split columns: left if x < w*0.5, else right
        left = [t for t in blocks if t[0] < w*0.5]
        right = [t for t in blocks if t[0] >= w*0.5]
        left_sorted = sorted(left, key=lambda x: x[1])
        right_sorted = sorted(right, key=lambda x: x[1])
        # merge into ordered lines
        lines = [t[2] for t in left_sorted] + [t[2] for t in right_sorted]
        # filter headers/footers
        filtered = []
        for ln in lines:
            if "KAMUS BAHASA KUTAI" in ln.upper():
                continue
            if re.fullmatch(r"\d+", ln.strip()) and len(ln.strip())<4:
                continue
            if re.fullmatch(r"[A-Za-z]\s*•.*", ln):
                continue
            filtered.append(ln)
        # merge hyphenated lines
        merged = []
        i=0
        while i < len(filtered):
            cur = filtered[i]
            # if ends with "-" and next line starts lower, join
            if cur.endswith("-") and i+1 < len(filtered):
                nxt = filtered[i+1]
                if nxt and nxt[0].islower():
                    merged.append(cur[:-1] + nxt)
                    i+=2
                    continue
            merged.append(cur)
            i+=1
        pages_text.append((idx, merged))
    return pages_text

ENTRY_RE = re.compile(
    r"^([a-zA-Z][a-zA-Z\.\-é]{1,30}(?:,\s*[a-zA-Z\.\-]{1,20})*)(?:\s*/([^/]+?)/)?\s+(?:\d+\s+)?(n|v|a|p|adv|pron|int|num|konj|prep|interj|art)\b\s*(.*)$",
    re.IGNORECASE
)

def parse_entries(pages_text):
    # Linearize reading order from start page
    # Find start: page where entry count >=3 and index >15
    start_idx = 0
    for idx, (pno, lines) in enumerate(pages_text):
        cnt = sum(1 for ln in lines if ENTRY_RE.match(ln))
        if cnt>=3 and pno>15:
            start_idx = pno
            break
    print(f"Dictionary start page detected: {start_idx}")
    # collect all lines from start onward
    all_lines = []
    for pno, lines in pages_text:
        if pno < start_idx:
            continue
        if pno>463:
            break
        all_lines.extend(lines)

    entries = []
    current = None
    for line in all_lines:
        m = ENTRY_RE.match(line)
        if m:
            head_raw = m.group(1).strip()
            pron = m.group(2) or ""
            pos = m.group(3)
            rest = m.group(4) or ""
            # filter invalid heads like dictionary meta
            if len(head_raw) < 2:
                # continuation
                if current:
                    current["raw"] += " " + line
                continue
            if head_raw.lower() in ("kamus","bahasa","kutai","indonesia","daftar","isi"):
                continue
            # handle digit glued like "1ang.gar" already filtered by regex? Our regex expects letter start, so may skip those with leading digit - handle separately
            # If head contains comma, take first?
            if current:
                entries.append(current)
            current = {
                "head_raw": head_raw,
                "pronunciation": pron.strip(),
                "pos_raw": pos.lower(),
                "raw": rest,
                "line": line
            }
        else:
            # Check for entry with leading digit glued: e.g. "1ang.gar v ..." or "2ang.gar n ..."
            m2 = re.match(r"^\d+([A-Za-z][A-Za-z\.\-]{1,30})\s+(?:\d*\s*)?(n|v|a|p|adv|pron|int|num|konj|prep|interj|art)\b\s*(.*)$", line, re.IGNORECASE)
            if m2:
                head_raw = m2.group(1)
                pos = m2.group(2)
                rest = m2.group(3)
                if current:
                    entries.append(current)
                current = {"head_raw": head_raw, "pronunciation":"", "pos_raw":pos.lower(),"raw":rest,"line":line}
            else:
                if current:
                    current["raw"] += " " + line
                # else orphan
    if current:
        entries.append(current)
    return entries

def clean_entry(e):
    head_raw = e["head_raw"]
    # kata_norm: remove dots, take first variant before comma, lower
    first_head = head_raw.split(",")[0].strip()
    kata_norm = first_head.replace(".","").replace("·","").replace("•","").lower()
    kata_norm = re.sub(r"[^a-zéèêâô\-]", "", kata_norm)
    kata_norm = kata_norm.strip("-")
    kata_display = kata_norm.capitalize() if kata_norm else first_head
    raw = e["raw"]
    # Separate arti and contoh by ":"
    arti = ""
    contoh = ""
    terjemahan = ""
    raw = raw.strip()
    if ":" in raw:
        # split only on first colon that separates definition from example
        parts = raw.split(":",1)
        arti = parts[0].strip()
        contoh_raw = parts[1].strip()
        contoh = contoh_raw
        # Try to split contoh into Kutai example vs Indonesian translation
        # Heuristic: if contoh contains "—" or "~" placeholder, replace and split sentences
        repl = kata_display
        cr = contoh_raw.replace("—", repl).replace("~", repl)
        # If multiple sentences separated by "; " or ". ", first sentence Kutai, rest Indo if second sentence contains common Indo words
        segs = re.split(r"\s*;\s*|\.\s+", cr)
        segs = [s.strip() for s in segs if s.strip()]
        if len(segs)>=2:
            # assume first is Kutai example, second Indonesian translation maybe
            # but keep whole if second too short
            contoh = segs[0]
            terjemahan = " ".join(segs[1:])
        else:
            contoh = cr
            terjemahan = ""
        # Limit length
        if len(contoh)>500:
            contoh=contoh[:500]
        if len(terjemahan)>500:
            terjemahan=terjemahan[:500]
    else:
        arti = raw

    arti = re.sub(r"\s+", " ", arti).strip()
    arti = arti.strip(" ;,")
    # remove leading numbering
    arti = re.sub(r"^\d+\s+", "", arti)

    pos = e["pos_raw"]
    kelas_map = {"n":"nomina","v":"verba","a":"adjektiva","p":"partikel","adv":"adverbia","pron":"pronomina","int":"interjeksi","num":"numeralia","konj":"konjungsi","prep":"preposisi","interj":"interjeksi","art":"artikula"}
    kelas = kelas_map.get(pos, pos)

    return {
        "head_raw": head_raw,
        "kata_norm": kata_norm,
        "kata_display": kata_display,
        "pelafalan": e["pronunciation"],
        "kelasKata": kelas,
        "kelas_raw": e["pos_raw"],
        "arti": arti,
        "contoh": contoh,
        "terjemahan": terjemahan,
        "raw": e["raw"]
    }

def main():
    pages = extract_pages_columns()
    # Save sample raw
    sample = [{"page": pno, "lines": lines[:30]} for pno, lines in pages[:5]]
    OUT_RAW.write_text(json.dumps(sample, ensure_ascii=False, indent=2), encoding="utf-8")
    entries = parse_entries(pages)
    print(f"Raw heuristic entries: {len(entries)}")
    cleaned = []
    for e in entries:
        c = clean_entry(e)
        if len(c["kata_norm"])<2:
            continue
        if len(c["arti"])<2:
            continue
        if c["kata_norm"] in ("kamus","bahasa","kutai","indonesia"):
            continue
        cleaned.append(c)
    # Deduplicate by kata_norm keeping longest arti
    dedup={}
    for c in cleaned:
        kn = c["kata_norm"]
        if kn not in dedup or len(c["arti"])>len(dedup[kn]["arti"]):
            dedup[kn]=c
    final = list(dedup.values())
    print(f"After dedup: {len(final)}")
    # Save intermediate truncated
    OUT_PARSED.write_text(json.dumps(final[:1000], ensure_ascii=False, indent=2), encoding="utf-8")
    OUT_FULL.write_text(json.dumps(final, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {OUT_FULL}")

if __name__=="__main__":
    main()
