"""스크랩한 1~8편 데이터 + 4편 원고를 합쳐 wizarding/data/films.json 생성."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import importlib
CONTENT = {}
for n in range(4, 9):
    try:
        CONTENT[f'f{n}'] = getattr(importlib.import_module(f'f{n}_content'), f'F{n}')
    except ModuleNotFoundError:
        pass

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = json.load(open(os.path.join(ROOT, 'tools', 'scraped-f1-f8.json')))
OLD = {f['id']: {s['title']: s for c in f['chapters'] for s in c['segments']} for f in src['films']}

def build(F):
    chapters = []
    for ci, (title, summary, segs) in enumerate(F['chapters'], 1):
        cid = f"{F['id']}-c{ci:02d}"
        out = []
        for si, (typ, interp, stitle, std, brief, deep) in enumerate(segs, 1):
            sid = f"{cid}-s{si:03d}"
            if std is None:  # 기존 공개 구간 재사용
                o = OLD[F['id']][stitle]
                narr = o['narrations']
            else:
                narr = [{"depth": "standard", "text": std}, {"depth": "brief", "text": brief},
                        {"depth": "deep", "text": std + " " + deep}]
            out.append({"id": sid, "order": si, "type": typ, "title": stitle, "status": "PUBLISHED",
                        "spoilerLevel": "none", "interpretive": interp, "narrations": narr})
        chapters.append({"id": cid, "title": title, "summary": summary, "segments": out})
    f = {k: F[k] for k in ("id", "order", "title", "subtitle", "year", "overview")}
    f["chapters"] = chapters
    f["target"] = sum(len(c["segments"]) for c in chapters)
    return f

films = []
for f in src['films']:
    if f['id'] in CONTENT:
        f = build(CONTENT[f['id']])
    else:
        f = {k: f[k] for k in ("id", "order", "title", "subtitle", "year", "overview", "target")} | {
            "chapters": [{"id": c["id"], "title": c["title"], "summary": c.get("summary") or "", "segments": c["segments"]} for c in f["chapters"]]}
    films.append(f)
os.makedirs(os.path.join(ROOT, 'wizarding', 'data'), exist_ok=True)
json.dump({"films": films}, open(os.path.join(ROOT, 'wizarding', 'data', 'films.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
for f in films:
    print(f['id'], len(f['chapters']), sum(len(c['segments']) for c in f['chapters']), '/', f['target'])
