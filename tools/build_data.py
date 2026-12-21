"""스크랩한 1~8편 데이터 + 4편 원고를 합쳐 wizarding/data/films.json 생성."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import importlib, importlib.util
CONTENT = {}
for n in range(1, 9):
    try:
        CONTENT[f'f{n}'] = getattr(importlib.import_module(f'f{n}_content'), f'F{n}')
    except ModuleNotFoundError:
        pass

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = json.load(open(os.path.join(ROOT, 'tools', 'scraped-f1-f8.json')))
OLD = {f['id']: {s['title']: s for c in f['chapters'] for s in c['segments']} for f in src['films']}

def merge(F):
    """fN_more.py 의 보충 원고를 끼워 넣는다.
    EXTRA = {챕터번호: [(앞에_올_구간_제목 또는 None(끝), 구간튜플), ...]}
    NEW   = [(이_챕터번호_뒤에, (제목, 요약, [구간...])), ...]  (원래 챕터 번호 기준)"""
    try:
        m = importlib.import_module(f"{F['id']}_more")
    except ModuleNotFoundError:
        return F['chapters']
    chs = [(t, s, list(g)) for t, s, g in F['chapters']]
    for cno, items in getattr(m, 'EXTRA', {}).items():
        segs = chs[cno - 1][2]
        for before, seg in items:
            idx = next((i for i, x in enumerate(segs) if x[2] == before), len(segs)) if before else len(segs)
            segs.insert(idx, seg)
    out = []
    new = getattr(m, 'NEW', [])
    for i, c in enumerate(chs, 1):
        out.append(c)
        out += [nc for after, nc in new if after == i]
    return out

def build(F):
    chapters = []
    for ci, (title, summary, segs) in enumerate(merge(F), 1):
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
    if f['id'] not in CONTENT and importlib.util.find_spec(f"{f['id']}_more"):
        CONTENT[f['id']] = {k: f[k] for k in ("id", "order", "title", "subtitle", "year", "overview")} | {
            "chapters": [(c["title"], c.get("summary") or "", [(s["type"], s["interpretive"], s["title"], None, None, None) for s in c["segments"]]) for c in f["chapters"]]}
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
