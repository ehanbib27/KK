#!/usr/bin/env python3
import pyarrow.parquet as pq, pandas as pd, re, json, pyarrow as pa

df = pq.read_table('assets/data/kosakata_lengkap.parquet').to_pandas()
print(f"Starting {len(df)} rows")

# v3 improved splitter: many examples in book are like "Kutai sentence — Indonesian translation"
# Our earlier split only caught first dash. Some examples have NO dash but second sentence is Indonesian.
# We'll implement:
# 1. If terjemahan empty and contoh contains " — " or " – ", split on last occurrence (not first) because example itself might contain dash like "baba — etc"
# 2. If still empty, try to detect Kutai vs Indonesian by char: Kutai examples often contain apostrophe ', dialect words, and are shorter.
#    Indonesian translations contain formal words "tidak", "jangan", "adalah", "apabila", "tersebut", "sangat", "sekali", "ini", "itu", "yang", "untuk", "dengan", "agar", "supaya"
# 3. If contoh has pattern "<Kutai> <Indo translation starting with lowercase indo words>" separated by double space or period, split

indo_markers = [" tidak ", " jangan ", " adalah ", " itu ", " ini ", " yang ", " untuk ", " dengan ", " agar ", " supaya ", " telah ", " sudah ", " belum ", " akan ", " kalau ", " apabila ", " tersebut ", " sangat ", " sekali ", " mereka ", " kita ", " kamu ", " saya ", " dia ", " beliau ", " orang ", " dari ", " ke ", " di ", " karena ", " sehingga ", " bahwa ", " atau ", " dan ", " tetapi ", " namun "]

def looks_indonesian(text):
    tl = " " + text.lower() + " "
    score = sum(1 for m in indo_markers if m in tl)
    # Also if contains formal punctuation like comma + space + more words?
    return score

def split_improved(contoh, terjemahan, arti):
    if contoh and terjemahan:
        return contoh, terjemahan
    if not contoh:
        return contoh, terjemahan

    # 1. dash split – try all dash variants, take last that yields two substantial parts
    for dash_pat in [r'\s+—\s+', r'\s+–\s+', r'\s+ - \s+', r'—', r'–']:
        parts = re.split(dash_pat, contoh)
        if len(parts) >= 2:
            # Assume first part(s) are Kutai, last part is Indo if it looks Indonesian
            # Example: "ati-ati makai badik — hati-hati menggunakan badik" -> 2 parts
            # If more than 2 parts, join all but last as contoh, last as terjemahan
            cand_contoh = dash_pat.join(parts[:-1]) if len(parts)>2 else parts[0]
            cand_terjem = parts[-1]
            if len(cand_contoh.strip())>8 and len(cand_terjem.strip())>8:
                if looks_indonesian(cand_terjem) >=1 or len(cand_terjem)>20:
                    return cand_contoh.strip(), cand_terjem.strip()

    # 2. period split – "Kutai sentence. Indonesian sentence."
    sents = [s.strip() for s in re.split(r'\.\s+', contoh) if s.strip()]
    if len(sents) >= 2 and not terjemahan:
        # Check if second sentence looks Indonesian
        second = ' '.join(sents[1:])
        first = sents[0]
        if looks_indonesian(second) >=1 and len(first)>10 and len(second)>10:
            # Additional heuristic: Kutai examples often have apostrophes or specific dialect ending like "hak", "nya", "etam", "awak"
            return first.strip(), second.strip()

    # 3. Try splitting by ";" where second part is Indonesian
    if ";" in contoh and not terjemahan:
        parts = contoh.split(";",1)
        if len(parts)==2 and looks_indonesian(parts[1])>=1 and len(parts[1])>15:
            return parts[0].strip(), parts[1].strip()

    return contoh, terjemahan

new_c=[]
new_t=[]
changed=0
for _, row in df.iterrows():
    c,t = split_improved(str(row['contoh']), str(row['terjemahan']), str(row['arti']))
    if c!=row['contoh'] or t!=row['terjemahan']:
        changed+=1
    new_c.append(c)
    new_t.append(t)

df['contoh']=new_c
df['terjemahan']=new_t
print(f"Changed {changed} rows")
print(f"contoh filled {(df['contoh'].astype(str).str.strip()!='').sum()} / {len(df)}")
print(f"terjemahan filled {(df['terjemahan'].astype(str).str.strip()!='').sum()} / {len(df)}")

# Also try to recover terjemahan when empty but contoh contains obvious Indonesian translation without dash
# We already attempted; final stats

# Save
pq.write_table(pa.Table.from_pandas(df), 'assets/data/kosakata_lengkap.parquet')
pq.write_table(pa.Table.from_pandas(df), 'assets/data/kosakata_lengkap_new.parquet')
df.to_json('assets/data/kosakata_lengkap.json', orient='records', force_ascii=False, indent=2)

print("Saved v3 improved")

# Show examples of improved
print("\nExamples improved (contoh+terjemahan both):")
both = df[(df['contoh'].str.strip()!='') & (df['terjemahan'].str.strip()!='')]
print(both.sample(8)[['kata','arti','contoh','terjemahan']].to_string(index=False))
