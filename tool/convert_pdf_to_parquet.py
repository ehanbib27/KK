#!/usr/bin/env python3
"""
Convert parsed Kutai JSON to parquet matching app schema.
Outputs assets/data/kosakata_lengkap_new.parquet and kategori_new.parquet
"""
import json, re
from pathlib import Path
import pyarrow as pa
import pyarrow.parquet as pq
from collections import Counter

SRC = Path("/home/work/KK/tool/kutai_parsed_full.json")
OUT_VOCAB_NEW = Path("/home/work/KK/assets/data/kosakata_lengkap_new.parquet")
OUT_KAT_NEW = Path("/home/work/KK/assets/data/kategori_new.parquet")
OUT_JSON = Path("/home/work/KK/tool/kutai_final.json")

data = json.loads(SRC.read_text(encoding="utf-8"))
print(f"Input: {len(data)}")

category_keywords = {
    "keluarga": ["ayah","ibu","anak","adik","kakak","paman","bibi","keluarga","istri","suami","nenek","kakek","keponakan","mertua","ipar","kawin","nikah","hamil","sepupu","silsilah","keturunan","bapak","abah","umak","bini","laki"],
    "alam": ["air","sungai","hujan","angin","tanah","gunung","hutan","pohon","daun","bunga","batu","pasir","danau","laut","langit","api","matahari","bulan","bintang","rawa","lembah","rimba","mahakam","bau","babu"],
    "aktivitas": ["makan","minum","tidur","jalan","berjalan","duduk","berdiri","kerja","mandi","memasak","mengangkut","mengangkat","membawa","memukul","berbicara","melihat","mendengar","pergi","pulang","berlari","bermain","belajar","menulis","membaca"],
    "budaya": ["adat","upacara","sultan","raja","kerajaan","tarian","musik","gamelan","pakaian","kain","songket","tari","belian","anyaman","tradisi","mantra","sesajen"," Lamin","wayang"],
    "makanan": ["nasi","ikan","sayur","daging","kue","bumbu","gangan","sambal","kopi","teh","pisang","beras","lauk","masak","goreng","rebus","ambo","apam","tap","song"],
    "hewan": ["burung","ayam","kucing","anjing","babi","buaya","ular","monyet","kambing","sapi","kerbau","harimau","beruang","gajah","kuda","itik","bebek","tikus","katak","satwa","binatang","ikan"],
    "tempat": ["rumah","kampung","desa","kota","pasar","jalan","muara","tepian","balai","warung","masjid","surau","dapur","kamar","halaman","lamin","pondok"],
    "ungkapan": [],
}

def infer_category(entry):
    text = (entry["arti"] + " " + entry["kata_norm"] + " " + entry["contoh"]).lower()
    scores = {}
    for cat, kws in category_keywords.items():
        if cat=="ungkapan":
            continue
        scores[cat]=sum(1 for kw in kws if kw in text)
    best = max(scores, key=lambda k: scores[k])
    if scores[best]==0:
        # default: if POS is interjeksi, partikel etc -> ungkapan else aktivitas
        if entry["kelasKata"] in ("partikel","interjeksi","pronomina","konjungsi","preposisi"):
            return "ungkapan"
        return "aktivitas"
    return best

def final_clean(e):
    kata_norm = re.sub(r'[^a-z0-9]', '', e["kata_norm"].lower())
    kata_disp = e["kata_display"]
    if not kata_disp:
        kata_disp = kata_norm.capitalize()
    # id lower
    id_val = kata_norm
    pelafalan = e.get("pelafalan","").strip()
    kelas = e["kelasKata"]
    arti = e["arti"].strip()
    arti = re.sub(r"\s+", " ", arti)
    arti = arti.rstrip(";,. ")
    # If arti still contains example marker "—" etc, keep only before?
    if len(arti)>800:
        arti=arti[:800]
    contoh = e.get("contoh","").strip()
    terjemahan = e.get("terjemahan","").strip()
    contoh = re.sub(r"\s+", " ", contoh)[:500]
    terjemahan = re.sub(r"\s+", " ", terjemahan)[:500]
    kategori = infer_category(e)
    return {
        "id": id_val,
        "kata": kata_disp,
        "pelafalan": pelafalan,
        "kelasKata": kelas,
        "kategori": kategori,
        "dialek": "Kutai",
        "arti": arti,
        "contoh": contoh,
        "terjemahan": terjemahan,
        "catatan": "Diekstrak dari Kamus Kutai–Indonesia PDF Balai Bahasa Kaltim."
    }

final_entries=[]
seen=set()
for e in data:
    fe=final_clean(e)
    if not fe["id"] or len(fe["id"])<2: continue
    if len(fe["arti"])<2: continue
    if fe["id"] in seen:
        # keep longer arti
        existing = next((x for x in final_entries if x["id"]==fe["id"]), None)
        if existing and len(fe["arti"])>len(existing["arti"]):
            final_entries=[x for x in final_entries if x["id"]!=fe["id"]]
        else:
            continue
    else:
        seen.add(fe["id"])
    final_entries.append(fe)

final_entries.sort(key=lambda x: x["kata"].lower())
print(f"Final: {len(final_entries)}")
cnt=Counter([x["kategori"] for x in final_entries])
print("Categories:", cnt)

OUT_JSON.write_text(json.dumps(final_entries, ensure_ascii=False, indent=2), encoding="utf-8")

table = pa.table({
    "id": pa.array([x["id"] for x in final_entries], type=pa.string()),
    "kata": pa.array([x["kata"] for x in final_entries], type=pa.string()),
    "pelafalan": pa.array([x["pelafalan"] for x in final_entries], type=pa.string()),
    "kelasKata": pa.array([x["kelasKata"] for x in final_entries], type=pa.string()),
    "kategori": pa.array([x["kategori"] for x in final_entries], type=pa.string()),
    "dialek": pa.array([x["dialek"] for x in final_entries], type=pa.string()),
    "arti": pa.array([x["arti"] for x in final_entries], type=pa.string()),
    "contoh": pa.array([x["contoh"] for x in final_entries], type=pa.string()),
    "terjemahan": pa.array([x["terjemahan"] for x in final_entries], type=pa.string()),
    "catatan": pa.array([x["catatan"] for x in final_entries], type=pa.string()),
})
pq.write_table(table, OUT_VOCAB_NEW)
print(f"Wrote {OUT_VOCAB_NEW}")

categories_data = [
    {"id":"keluarga","nama":"Keluarga & Kekerabatan","deskripsi":"Sapaan, hubungan keluarga, dan rasa persaudaraan.","ikon":"groups"},
    {"id":"alam","nama":"Alam & Mahakam","deskripsi":"Lingkungan, sungai, suasana, dan kehidupan sekitar.","ikon":"water"},
    {"id":"aktivitas","nama":"Aktivitas","deskripsi":"Kegiatan, kebiasaan, dan tindakan sehari-hari.","ikon":"directions_run"},
    {"id":"budaya","nama":"Budaya & Tradisi","deskripsi":"Benda, adat, dan praktik budaya lokal.","ikon":"temple_buddhist"},
    {"id":"makanan","nama":"Makanan & Kuliner","deskripsi":"Bahan pangan, hidangan, dan kebiasaan makan.","ikon":"restaurant"},
    {"id":"hewan","nama":"Hewan & Satwa","deskripsi":"Nama satwa dan istilah fauna di lingkungan Kutai.","ikon":"pets"},
    {"id":"tempat","nama":"Tempat & Wilayah","deskripsi":"Tempat tinggal, ruang, kampung, dan bentang wilayah.","ikon":"landscape"},
    {"id":"ungkapan","nama":"Ungkapan & Pepatah","deskripsi":"Ungkapan sehari-hari dan kata bernuansa kiasan.","ikon":"chat_bubble"},
]
cat_table = pa.table({
    "id": pa.array([c["id"] for c in categories_data], type=pa.string()),
    "nama": pa.array([c["nama"] for c in categories_data], type=pa.string()),
    "deskripsi": pa.array([c["deskripsi"] for c in categories_data], type=pa.string()),
    "ikon": pa.array([c["ikon"] for c in categories_data], type=pa.string()),
})
pq.write_table(cat_table, OUT_KAT_NEW)
print(f"Wrote {OUT_KAT_NEW}")
