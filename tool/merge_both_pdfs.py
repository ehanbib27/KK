#!/usr/bin/env python3
"""
Merge both Kutai PDFs + improve example/translation split (option 3)
- PDF1: /tmp/kutai.pdf  2MB, 468 pages, good embedded text
- PDF2: /tmp/kutai2.pdf 37MB, 473 pages, OCR scan (worse quality)

Strategy:
1. Use PDF1 as primary (cleaner). Parse both, merge deduplicated entries taking longest arti.
2. Improved splitter for contoh/terjemahan:
   - Old logic only split when em-dash present
   - New: try multiple dashes (—, –, -, –) and also colon heuristic
   - Also split contoh that contains both Kutai and Indonesian concatenated
   - For entries where contoh contains another entry start like "nga.da-a.da", try to isolate first sentence as contoh, rest as terjemahan + next entry noise cleanup
   - For empty contoh, if arti contains semicolon examples? Keep arti as is
   - Generate pelafalan from lemma if has slash pattern
3. Rebuild parquet with best quality
"""
import fitz, re, json
import pandas as pd, pyarrow as pa, pyarrow.parquet as pq

def extract_lines(pdf_path):
    doc=fitz.open(pdf_path)
    all_pages=[]
    for p in doc:
        text=p.get_text("text")
        # Basic cleaning
        lines=text.split('\n')
        cleaned=[]
        for ln in lines:
            ln=ln.strip()
            if not ln: continue
            if re.match(r'^\d+\s*$', ln): continue
            if "KAMUS BAHASA KUTAI" in ln.upper(): continue
            if len(ln)<2: continue
            cleaned.append(ln)
        all_pages.append(cleaned)
    return all_pages

print("Extracting PDF1...")
pages1=extract_lines("/tmp/kutai.pdf")
print(f"PDF1 pages {len(pages1)}")
print("Extracting PDF2...")
pages2=extract_lines("/tmp/kutai2.pdf")
print(f"PDF2 pages {len(pages2)}")

ENTRY_RE = re.compile(r'^([a-zA-Z][a-zA-Z.\-é]{1,30}(?:,\s*[a-zA-Z.\-]{1,20})*)\s+(?:\d+\s+)?(n|v|a|p|adv|pron|pref|suf|conj|int|Num|num|konj|prep)\b', re.I)

def parse_pages(all_pages):
    flat=[]
    for idx, lines in enumerate(all_pages):
        for ln in lines:
            flat.append((idx, ln))
    parsed=[]
    i=0
    while i < len(flat):
        page, line = flat[i]
        m=ENTRY_RE.match(line)
        if not m:
            i+=1
            continue
        lemma_raw=m.group(1).strip()
        if len(lemma_raw)>30 or ' ' in lemma_raw:
            i+=1
            continue
        # POS
        pm=re.search(r'\b(n|v|a|p|adv|pron|pref|suf|conj|int|Num|num|konj|prep)\b', line[len(lemma_raw):], re.I)
        if not pm:
            i+=1
            continue
        pos=pm.group(1).lower()
        pos_idx=line.lower().find(pos.lower(), len(lemma_raw))
        rest=line[pos_idx+len(pos):].strip() if pos_idx!=-1 else ""
        rest=re.sub(r'^\s*\d+\s+', '', rest)
        acc=[rest]
        j=i+1
        while j < len(flat):
            nxt_page, nxt_line = flat[j]
            if ENTRY_RE.match(nxt_line):
                break
            acc.append(nxt_line)
            j+=1
            if sum(len(x) for x in acc)>2000:
                break
        full_def=' '.join(acc)
        full_def=re.sub(r'\s+', ' ', full_def).strip()
        full_def=re.sub(r'(\w)-\s+(\w)', r'\1\2', full_def)
        parsed.append({"page":page, "lemma_raw":lemma_raw, "pos":pos, "def_block":full_def, "raw_line":line, "source_pdf":"pdf1"})
        i=j
    return parsed

parsed1=parse_pages(pages1)
print(f"Parsed1 {len(parsed1)}")
parsed2=parse_pages(pages2)
print(f"Parsed2 {len(parsed2)}")

# Merge: primary pdf1, add pdf2 entries not in pdf1 (by normalized kata)
def normalize_kata(lemma_raw):
    kata=lemma_raw.replace('.','').lower()
    kata=re.sub(r'[^a-z\-]','',kata)
    return kata

# dedup function for list
def dedup_entries(entries):
    mp={}
    for e in entries:
        kata=normalize_kata(e["lemma_raw"])
        if not kata or len(kata)<2 or len(kata)>30:
            continue
        e["kata"]=kata
        if kata not in mp or len(e["def_block"]) > len(mp[kata]["def_block"]):
            mp[kata]=e
    return list(mp.values())

uniq1=dedup_entries(parsed1)
uniq2=dedup_entries(parsed2)
print(f"uniq1 {len(uniq1)} uniq2 {len(uniq2)}")

# Merge primary + secondary if new
merged_dict={}
for e in uniq1:
    merged_dict[e["kata"]]=e
for e in uniq2:
    k=e["kata"]
    if k not in merged_dict:
        merged_dict[k]=e
    else:
        # keep longer def_block
        if len(e["def_block"]) > len(merged_dict[k]["def_block"]):
            # but prefer pdf1 quality, so only replace if pdf1 def_block suspiciously short? Let's compare
            # If current is from pdf1 and new is from OCR scan, keep pdf1 unless significantly longer
            if len(e["def_block"]) > len(merged_dict[k]["def_block"])*1.5:
                merged_dict[k]=e

final_raw=list(merged_dict.values())
print(f"Merged raw {len(final_raw)}")

# Now improved splitter (option 3)
enriched=[]
for e in final_raw:
    def_block=e["def_block"]
    arti=def_block
    contoh=""
    terjem=""
    # Try to find colon separator for example
    # Some entries have multiple colons (senses), we want first colon that is followed by example-like text
    # Pattern: "n definition : example"
    # If def_block has colon, split into arti_candidate and rest
    # But arti_candidate might itself contain semicolons with multiple senses, that's ok
    colon_idx=def_block.find(':')
    if colon_idx!=-1 and colon_idx < 600:
        arti_cand=def_block[:colon_idx].strip()
        rest=def_block[colon_idx+1:].strip()
        # Rest may contain both contoh and terjemahan merged with dash, or may contain next entry noise (detect second pos pattern inside)
        # Improved: try to split rest by dash variants
        # Dash list: em dash —, en dash –, hyphen - with spaces
        # Find first occurrence of " — " or " – " or " - " that separates Kutai and Indonesian
        # We look for dash surrounded by spaces
        dash_match=None
        for dash_pat in [r'\s+—\s+', r'\s+–\s+', r'\s+—\s*', r'\s+–\s*']:
            m=re.search(dash_pat, rest)
            if m:
                dash_match=m
                break
        # If not found, try to find pattern where after some words, there is lowercase Indonesian translation? Heuristic: split rest into sentences, first sentence as Kutai example, second as translation if contains more spaces?
        # Also handle case where rest contains second entry start like "nga.da-a.da v ..." – we need to strip that
        if dash_match:
            contoh=rest[:dash_match.start()].strip()
            terjem=rest[dash_match.end():].strip()
            # Clean terjem from possible next entry contamination: if terjem contains pattern matching ENTRY_RE, truncate at that point
            # e.g., " ...  nga.da-a.da v mengada-ada: ..."
            # detect second entry inside terjem
            sec_match=ENTRY_RE.search(terjem)
            if sec_match:
                terjem=terjem[:sec_match.start()].strip()
            # also contoh may contain second entry? unlikely
            # Try to further split contoh if it itself contains another sentence that looks like Indonesian translation without dash:
            # If contoh has ". " and second part contains Indonesian common words like "tidak", "yang", "adalah", and first part contains Kutai markers like apostrophe? Keep simple
            arti=arti_cand
        else:
            # No dash, but rest might still be example (Kutai sentence) without translation
            # Check if rest length reasonable and not too long containing another entry
            # Try to detect if rest contains second entry pattern – truncate
            sec_match=ENTRY_RE.search(rest)
            if sec_match:
                rest=rest[:sec_match.start()].strip()
            # If rest contains typical Indonesian translation markers inside same sentence separated by period, maybe split by period?
            # For now, assign all rest as contoh, no terjemahan
            contoh=rest
            arti=arti_cand
    else:
        # No colon, entire def_block is arti
        arti=def_block

    # Post-process: if contoh still contains clearly Indonesian translation without dash, e.g., "jangan begasak ... jangan berasyikan ..." – could be two sentences?
    # Heuristic: if contoh contains two sentences separated by period, and second sentence looks more Indonesian (contains "tidak", "jangan", "adalah"), split into contoh + terjemahan
    if contoh and not terjem:
        # Split by period
        sentences=re.split(r'\.\s+', contoh)
        if len(sentences)>=2:
            # First sentence as Kutai contoh, rest as terjemahan if second sentence length >20 and contains Indonesian function words
            # Use simple heuristic: if second sentence has words like "tidak","jangan","adalah","itu","yang","karena","supaya"
            indo_markers=["tidak","jangan","adalah","itu","yang","karena","supaya","agar","sudah","belum","akan","kalau"]
            second=' '.join(sentences[1:]).strip()
            if any(w in second.lower() for w in indo_markers) and len(second)>15:
                contoh=sentences[0].strip()
                terjem=second.strip()

    # Truncate for safety
    if len(arti)>800:
        arti=arti[:800]
    if len(contoh)>400:
        contoh=contoh[:400]
    if len(terjem)>400:
        terjem=terjem[:400]

    # Pelafalan extraction: if lemma_raw contains /.../ pattern in original raw line?
    pelafalan=""
    m_ph=re.search(r'/([^/]+)/', e.get("raw_line",""))
    if m_ph:
        pelafalan=m_ph.group(1).strip()[:60]

    if len(arti)<3:
        continue

    enriched.append({
        "id":e["kata"],
        "kata":e["kata"],
        "pelafalan":pelafalan,
        "kelasKata":e["pos"],
        "arti":arti,
        "contoh":contoh,
        "terjemahan":terjem,
        "lemma_raw":e["lemma_raw"],
        "source":e.get("source_pdf",""),
    })

print(f"Enriched {len(enriched)}")

# Category guess
def guess_category(arti):
    l=arti.lower()
    if any(w in l for w in ["ikan","burung","babi","anjing","kambing","harimau","buaya","ular","ayam","kucing","hewan","binatang","sapi","kerbau","angsa"]):
        return "hewan"
    if any(w in l for w in ["kue","nasi","minyak","tepung","gula","daging","bubur","sayur","buah","bumbu","asam","masak","makan","minum"]):
        return "makanan"
    if any(w in l for w in ["gunung","sungai","air","angin","tanah","pohon","hutan","laut","batu","alam","api","hujan","langit","padi","sawah"]):
        return "alam"
    if any(w in l for w in ["anak","ibu","ayah","nenek","saudara","keluarga","paman","bibi","kakek","istri","suami","cucu","bapak","keponakan"]):
        return "keluarga"
    if any(w in l for w in ["adat","upacara","sultan","raja","tari","musik","budaya","pesta","nikah","lamin"]):
        return "budaya"
    if any(w in l for w in ["rumah","kampung","kota","desa","jalan","pasar","tempat","dinding","atap","perahu","gedung"]):
        return "tempat"
    if any(w in l for w in ["pergi","lari","duduk","tidur","kerja","main","belajar","mandi","jalan","ber-"]):
        return "aktivitas"
    return "ungkapan"

for x in enriched:
    x["kategori"]=guess_category(x["arti"])
    x["dialek"]="Kutai"
    x["catatan"]=f"Sumber: Kamus Kutai–Indonesia (Balai Bahasa Kaltim, 2013). Lema: {x['lemma_raw']}"

# Build DataFrame
df=pd.DataFrame([{
 "id":x["id"],
 "kata":x["kata"],
 "pelafalan":x["pelafalan"],
 "kelasKata":x["kelasKata"],
 "kategori":x["kategori"],
 "dialek":x["dialek"],
 "arti":x["arti"],
 "contoh":x["contoh"],
 "terjemahan":x["terjemahan"],
 "catatan":x["catatan"],
} for x in enriched])

print(df["kategori"].value_counts())
print(f"contoh filled {(df['contoh'].str.strip()!='').sum()} / {len(df)} ({(df['contoh'].str.strip()!='').sum()/len(df)*100:.1f}%)")
print(f"terjemahan filled {(df['terjemahan'].str.strip()!='').sum()} / {len(df)}")
print(f"pelafalan filled {(df['pelafalan'].str.strip()!='').sum()}")

# Save
import os
pq.write_table(pa.Table.from_pandas(df), "/home/work/KK/assets/data/kosakata_lengkap.parquet")
pq.write_table(pa.Table.from_pandas(df), "/home/work/KK/assets/data/kosakata_lengkap_new.parquet")
df.to_json("/home/work/KK/assets/data/kosakata_lengkap.json", orient="records", force_ascii=False, indent=2)

categories=[
  {"id":"keluarga","nama":"Keluarga","deskripsi":"Istilah kekerabatan dan keluarga","ikon":"groups"},
  {"id":"alam","nama":"Alam","deskripsi":"Alam, lingkungan, tumbuhan","ikon":"water"},
  {"id":"aktivitas","nama":"Aktivitas","deskripsi":"Kata kerja dan aktivitas harian","ikon":"directions_run"},
  {"id":"budaya","nama":"Budaya","deskripsi":"Adat, budaya, tradisi Kutai","ikon":"temple_buddhist"},
  {"id":"makanan","nama":"Makanan","deskripsi":"Makanan, minuman, bahan masak","ikon":"restaurant"},
  {"id":"hewan","nama":"Hewan","deskripsi":"Nama hewan dan makhluk","ikon":"pets"},
  {"id":"tempat","nama":"Tempat","deskripsi":"Tempat, bangunan, geografi","ikon":"landscape"},
  {"id":"ungkapan","nama":"Ungkapan","deskripsi":"Ungkapan dan kosakata umum","ikon":"chat_bubble"},
]
cat_df=pd.DataFrame(categories)
pq.write_table(pa.Table.from_pandas(cat_df), "/home/work/KK/assets/data/kategori.parquet")
pq.write_table(pa.Table.from_pandas(cat_df), "/home/work/KK/assets/data/kategori_new.parquet")
cat_df.to_json("/home/work/KK/assets/data/kategori.json", orient="records", force_ascii=False, indent=2)

print("Done final merge + improved split")
print(df.sample(5)[["kata","arti","contoh","terjemahan"]].to_string())
