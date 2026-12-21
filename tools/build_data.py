"""스크랩한 1~8편 데이터 + 4편 원고를 합쳐 wizarding/data/films.json 생성."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from f4_content import F4

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = json.load(open(os.path.join(ROOT, 'tools', 'scraped-f1-f8.json')))
old_f4 = {s['title']: s for c in next(f for f in src['films'] if f['id'] == 'f4')['chapters'] for s in c['segments']}

def build_f4():
    chapters = []
    for ci, (title, summary, segs) in enumerate(F4['chapters'], 1):
        cid = f"f4-c{ci:02d}"
        out = []
        for si, (typ, interp, stitle, std, brief, deep) in enumerate(segs, 1):
            sid = f"{cid}-s{si:03d}"
            if std is None:  # 기존 공개 구간 재사용
                o = old_f4[stitle]
                narr = o['narrations']
            else:
                narr = [{"depth": "standard", "text": std}, {"depth": "brief", "text": brief},
                        {"depth": "deep", "text": std + " " + deep}]
            out.append({"id": sid, "order": si, "type": typ, "title": stitle, "status": "PUBLISHED",
                        "spoilerLevel": "none", "interpretive": interp, "narrations": narr})
        chapters.append({"id": cid, "title": title, "summary": summary, "segments": out})
    f = {k: F4[k] for k in ("id", "order", "title", "subtitle", "year", "overview")}
    f["chapters"] = chapters
    f["target"] = sum(len(c["segments"]) for c in chapters)
    return f

films = []
for f in src['films']:
    if f['id'] == 'f4':
        f = build_f4()
    else:
        f = {k: f[k] for k in ("id", "order", "title", "subtitle", "year", "overview", "target")} | {
            "chapters": [{"id": c["id"], "title": c["title"], "summary": c.get("summary") or "", "segments": c["segments"]} for c in f["chapters"]]}
    films.append(f)
os.makedirs(os.path.join(ROOT, 'wizarding', 'data'), exist_ok=True)
json.dump({"films": films}, open(os.path.join(ROOT, 'wizarding', 'data', 'films.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
for f in films:
    print(f['id'], len(f['chapters']), sum(len(c['segments']) for c in f['chapters']), '/', f['target'])
