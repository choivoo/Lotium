/* Wizarding Chronicles — 정적 SPA (해시 라우팅 + Web Speech TTS) */
(() => {
  const $ = (s, el = document) => el.querySelector(s);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const app = $('#app');

  /* ---------- 저장소 ---------- */
  const KEY = 'wc-state-v1';
  const defaults = {
    depth: 'standard', rate: 1, pitch: 1, volume: 1, voiceId: '', theme: 'dark',
    autoNextChapter: true, continuousFilm: true, segmentPauseMs: 700, sentenceGapMs: 250,
    completed: {}, favorites: {}, last: null,
  };
  let S = Object.assign({}, defaults, JSON.parse(localStorage.getItem(KEY) || '{}'));
  const save = () => localStorage.setItem(KEY, JSON.stringify(S));
  const applyTheme = () => document.documentElement.setAttribute('data-theme', S.theme);
  applyTheme();

  /* ---------- 데이터 ---------- */
  let DB = null;
  const film = (id) => DB.films.find((f) => f.id === id);
  const playable = (ch) => ch.segments.filter((s) => s.status === 'PUBLISHED');
  const filmSegs = (f) => f.chapters.flatMap((c) => playable(c).map((s) => s.id));
  const doneCount = (ids) => ids.filter((i) => S.completed[i]).length;
  const textOf = (seg, depth = S.depth) => {
    const n = seg.narrations;
    return (n.find((x) => x.depth === depth) || n.find((x) => x.depth === 'standard') || n[0]).text;
  };
  const splitSentences = (t) => (t.match(/[^.!?。…]+[.!?。…]+["'”’]?|[^.!?。…]+$/g) || [t]).map((s) => s.trim()).filter(Boolean);
  const fmtSec = (s) => `약 ${Math.max(1, Math.round(s / 60))}분`;
  const estSec = (ch) => Math.round(playable(ch).reduce((a, s) => a + textOf(s, 'standard').length, 0) / 7.2);
  const bar = (v, m) => `<div class="track" role="progressbar" aria-valuenow="${m ? Math.round((v / m) * 100) : 0}"><div class="fill" style="width:${m ? (v / m) * 100 : 0}%"></div></div>`;

  /* ---------- TTS ---------- */
  const synth = window.speechSynthesis;
  let voices = [];
  const loadVoices = () => { voices = synth ? synth.getVoices() : []; };
  if (synth) { loadVoices(); synth.onvoiceschanged = loadVoices; }
  const pickVoice = () => voices.find((v) => v.voiceURI === S.voiceId) || voices.find((v) => /^ko/i.test(v.lang)) || null;

  /* ---------- 플레이어 ---------- */
  // queue: [{filmId, chapterId, segIndex}] 모든 챕터 구간을 평탄화. 전편 연속 재생 시 한 페이지에서 끝까지 이어진다.
  const P = { queue: [], qi: 0, si: 0, sentences: [], playing: false, token: 0, timer: null, keepAlive: null, scope: 'chapter' };

  function buildQueue(f, startChapterId, scope) {
    const chs = scope === 'film' ? f.chapters : f.chapters.filter((c) => c.id === startChapterId);
    const q = [];
    chs.forEach((c) => playable(c).forEach((s, i) => q.push({ filmId: f.id, chapter: c, seg: s, idx: i })));
    return q;
  }
  const cur = () => P.queue[P.qi];

  function stop() {
    P.token++; P.playing = false; clearTimeout(P.timer); clearInterval(P.keepAlive);
    if (synth) synth.cancel();
  }
  function speakCurrent(delay) {
    const my = ++P.token;
    clearTimeout(P.timer);
    P.timer = setTimeout(() => {
      if (my !== P.token || !P.playing) return;
      const sentence = P.sentences[P.si];
      if (!sentence) return nextSegment();
      renderStage();
      if (!synth) { P.timer = setTimeout(onSentenceEnd(my), sentence.length * 120); return; }
      const u = new SpeechSynthesisUtterance(sentence);
      u.lang = 'ko-KR'; u.rate = S.rate; u.pitch = S.pitch; u.volume = S.volume;
      const v = pickVoice(); if (v) u.voice = v;
      u.onend = onSentenceEnd(my);
      u.onerror = (e) => { if (e.error !== 'interrupted' && e.error !== 'canceled') onSentenceEnd(my)(); };
      synth.speak(u);
    }, delay);
  }
  const onSentenceEnd = (my) => () => {
    if (my !== P.token || !P.playing) return;
    P.si++;
    S.last = { filmId: cur().filmId, chapterId: cur().chapter.id, segmentId: cur().seg.id, sentence: P.si }; save();
    if (P.si < P.sentences.length) speakCurrent(S.sentenceGapMs);
    else nextSegment();
  };
  function loadSegment(qi, si = 0) {
    P.qi = qi; P.si = si;
    P.sentences = splitSentences(textOf(cur().seg));
  }
  function nextSegment() {
    const prev = cur();
    S.completed[prev.seg.id] = true; save();
    if (P.qi + 1 >= P.queue.length) {
      // 챕터 단독 재생인데 자동 다음 챕터가 켜져 있으면 다음 챕터로 (같은 페이지에서 큐를 확장)
      const f = film(prev.filmId);
      const ci = f.chapters.findIndex((c) => c.id === prev.chapter.id);
      const nextCh = f.chapters.slice(ci + 1).find((c) => playable(c).length);
      if (P.scope === 'chapter' && S.autoNextChapter && nextCh) {
        P.queue = buildQueue(f, nextCh.id, 'chapter');
        loadSegment(0);
        history.replaceState(null, '', `#/play/${f.id}/${nextCh.id}`);
        renderPlayer(); speakCurrent(S.segmentPauseMs * 2);
        return;
      }
      P.playing = false; clearInterval(P.keepAlive);
      renderPlayer(true);
      return;
    }
    const chapterChanged = P.queue[P.qi + 1].chapter.id !== prev.chapter.id;
    loadSegment(P.qi + 1);
    if (chapterChanged) { history.replaceState(null, '', `#/play/${prev.filmId}/${P.scope === 'film' ? 'all' : cur().chapter.id}`); renderPlayer(); }
    speakCurrent(chapterChanged ? S.segmentPauseMs * 2 : S.segmentPauseMs);
  }
  function play() {
    if (!P.queue.length) return;
    P.playing = true;
    // 크롬은 긴 재생 중 synth가 멈추는 버그가 있어 주기적으로 resume
    clearInterval(P.keepAlive);
    P.keepAlive = setInterval(() => { if (synth && synth.paused === false && P.playing) synth.resume(); }, 5000);
    speakCurrent(0); renderControls();
  }
  function pause() { stop(); renderControls(); renderStage(); }
  function jump(qi) { const was = P.playing; stop(); loadSegment(Math.max(0, Math.min(P.queue.length - 1, qi))); renderPlayer(); if (was) play(); }

  /* ---------- 화면 ---------- */
  const footer = `<footer>비공식 팬 해설 프로젝트입니다. 영화의 이미지·대사를 사용하지 않으며 모든 해설은 독자적으로 작성되었습니다.</footer>`;

  function viewHome() {
    app.innerHTML = `<div class="wrap">
      <p class="font-title accent" style="letter-spacing:.3em">PROJECT</p>
      <h1 class="font-title" style="font-size:2.4rem;margin:.2rem 0">Wizarding Chronicles</h1>
      <p class="muted small" style="letter-spacing:.2em">THE CINEMATIC STORYTELLING EXPERIENCE</p>
      <p>그림 한 장 없이, 목소리와 문장만으로 따라가는 여덟 편의 이야기.<br>영화를 고르면 내레이터가 사건과 인물, 그리고 그 너머의 의미를 들려드립니다.</p>
      ${S.last ? `<p><a class="btn" href="#/play/${S.last.filmId}/${S.last.chapterId}?resume=1">▶ 이어보기 — ${esc(film(S.last.filmId)?.title)}</a></p>` : ''}
      <h2 class="ornament font-title">여덟 편의 이야기</h2>
      <div class="grid">${DB.films.map((f) => { const ids = filmSegs(f); return `
        <a class="card" href="#/film/${f.id}">
          <p class="font-title accent small" style="margin:0">제 ${f.order} 편 · ${f.year}</p>
          <h3 class="font-title" style="margin:.3rem 0">${esc(f.title.replace('해리 포터와 ', ''))}</h3>
          <p class="font-title muted small" style="margin:0">${esc(f.subtitle)}</p>
          <p class="small">${esc(f.overview)}</p>
          ${bar(doneCount(ids), ids.length)}
          <p class="muted small" style="margin:.3rem 0 0">감상 ${doneCount(ids)} / ${ids.length} · 공개 해설 ${ids.length} / 목표 ${f.target}</p>
        </a>`; }).join('')}</div></div>${footer}`;
  }

  function viewFilm(id) {
    const f = film(id); if (!f) return viewHome();
    const ids = filmSegs(f);
    const first = f.chapters.find((c) => playable(c).length);
    app.innerHTML = `<div class="wrap">
      <a class="muted small" href="#/">← 전체 영화</a>
      <p class="font-title accent" style="margin-top:2rem">제 ${f.order} 편 · ${f.year}</p>
      <h1 class="font-title" style="margin:.3rem 0">${esc(f.title)}</h1>
      <p class="font-title muted">${esc(f.subtitle)}</p>
      <p style="line-height:2">${esc(f.overview)}</p>
      ${bar(doneCount(ids), ids.length)}
      <p class="muted small">감상 ${doneCount(ids)} / ${ids.length} 구간 · 공개 해설 ${ids.length} / ${f.target}${ids.length < f.target ? ' (제작 진행 중)' : ''}</p>
      <div class="row" style="margin-top:1rem">
        ${first ? `<a class="btn btn-primary" href="#/play/${f.id}/all">▶ 전편 연속 재생 (처음부터 끝까지)</a>
        <a class="btn" href="#/play/${f.id}/${first.id}">처음부터 감상</a>` : ''}
        ${S.last && S.last.filmId === f.id ? `<a class="btn" href="#/play/${f.id}/${S.last.chapterId}?resume=1">이어보기</a>` : ''}
      </div>
      <h2 class="ornament font-title">챕터</h2>
      <ol class="chapters">${f.chapters.map((c, i) => { const p = playable(c); const d = doneCount(p.map((s) => s.id)); const fav = S.favorites[c.id]; return `
        <li class="card"><span class="num">${i + 1}</span>
          <div style="flex:1;min-width:0"><h3 class="font-title" style="margin:0">${esc(c.title)}</h3>
            <p class="muted small" style="margin:.2rem 0">${p.length ? `해설 ${p.length}구간 · ${fmtSec(estSec(c))} · ${d === p.length ? '<span class="accent">완료</span>' : `${d}/${p.length} 감상`}` : '제작 예정 — 아직 재생할 수 있는 해설이 없습니다'}</p>
            ${p.length ? `<div style="max-width:16rem">${bar(d, p.length)}</div>` : ''}</div>
          ${p.length ? `<button class="btn" data-fav="${c.id}" aria-pressed="${!!fav}">${fav ? '★' : '☆'}</button><a class="btn btn-primary" href="#/play/${f.id}/${c.id}">듣기</a>` : ''}
        </li>`; }).join('')}</ol></div>${footer}`;
    app.querySelectorAll('[data-fav]').forEach((b) => b.onclick = () => {
      const cid = b.dataset.fav; const c = f.chapters.find((x) => x.id === cid);
      if (S.favorites[cid]) delete S.favorites[cid]; else S.favorites[cid] = { filmId: f.id, chapterId: cid, title: c.title, addedAt: Date.now() };
      save(); viewFilm(id);
    });
  }

  function viewPlay(filmId, chapterId, params) {
    const f = film(filmId); if (!f) return viewHome();
    stop();
    P.scope = chapterId === 'all' ? 'film' : 'chapter';
    const startCh = P.scope === 'film' ? f.chapters.find((c) => playable(c).length) : f.chapters.find((c) => c.id === chapterId);
    if (!startCh) return viewFilm(filmId);
    P.queue = buildQueue(f, startCh.id, P.scope);
    let qi = 0, si = 0;
    if (params.get('resume') === '1' && S.last && S.last.filmId === filmId) {
      const k = P.queue.findIndex((x) => x.seg.id === S.last.segmentId);
      if (k >= 0) { qi = k; si = S.last.sentence || 0; }
    }
    loadSegment(qi, si);
    if (P.si >= P.sentences.length) P.si = 0;
    renderPlayer();
    if (params.get('autoplay') === '1') play();
  }

  function renderPlayer(finished = false) {
    const c = cur(); const f = film(c.filmId);
    const chSegs = P.queue.map((x, i) => ({ ...x, i })).filter((x) => x.chapter.id === c.chapter.id);
    const filmIdx = f.chapters.indexOf(c.chapter);
    const next = f.chapters.slice(filmIdx + 1).find((x) => playable(x).length);
    const nextFilm = DB.films.find((x) => x.order === f.order + 1);
    app.innerHTML = `<div class="wrap" style="padding-bottom:2rem">
      <a class="muted small" href="#/film/${f.id}">← ${esc(f.title)}</a>
      <p class="font-title accent" style="margin:1.5rem 0 0">${P.scope === 'film' ? `전편 연속 재생 · ` : ''}챕터 ${filmIdx + 1} / ${f.chapters.length}</p>
      <h1 class="font-title" style="margin:.2rem 0">${esc(c.chapter.title)}</h1>
      <p class="muted">${esc(c.chapter.summary || '')}</p>
      ${P.scope === 'film' ? `<div>${bar(P.qi, P.queue.length)}<p class="muted small">전체 ${P.qi + 1} / ${P.queue.length} 구간</p></div>` : ''}
      <div class="card" style="margin-top:1rem">
        <p style="margin:0" id="seghead"></p>
        <div class="stage" id="stage"></div>
      </div>
      ${finished ? `<div class="card" style="margin-top:1rem;text-align:center">
          <p class="font-title accent">${P.scope === 'film' || !next ? `${esc(f.title)} — 끝` : '챕터 완료'}</p>
          <div class="row" style="justify-content:center">
            ${next && P.scope !== 'film' ? `<a class="btn btn-primary" href="#/play/${f.id}/${next.id}?autoplay=1">다음 챕터</a>` : ''}
            ${nextFilm ? `<a class="btn" href="#/film/${nextFilm.id}">다음 편: ${esc(nextFilm.title)}</a>` : ''}
            <a class="btn" href="#/film/${f.id}">챕터 목록</a></div></div>` : ''}
      <h2 class="ornament font-title">이 챕터의 구간</h2>
      <ul class="seglist">${chSegs.map((x) => `<li data-q="${x.i}" class="${x.i === P.qi ? 'on' : ''}">${S.completed[x.seg.id] ? '✓' : '·'} ${x.idx + 1}. ${esc(x.seg.title)}</li>`).join('')}</ul>
    </div>
    <div class="bar"><div class="row" style="justify-content:center;max-width:48rem;margin:0 auto">
      <button class="btn" id="prev" aria-label="이전 구간">⏮</button>
      <button class="btn btn-primary" id="toggle" style="min-width:7rem"></button>
      <button class="btn" id="next" aria-label="다음 구간">⏭</button>
      <select id="depth" aria-label="해설 깊이"><option value="brief">간략</option><option value="standard">표준</option><option value="deep">심층</option></select>
      <select id="rate" aria-label="속도">${[0.8, 0.9, 1, 1.1, 1.25, 1.5].map((r) => `<option value="${r}">${r}×</option>`).join('')}</select>
      <label class="small muted"><input type="checkbox" id="autonext"> 자동 다음 챕터</label>
    </div></div>`;
    $('#depth').value = S.depth; $('#rate').value = String(S.rate); $('#autonext').checked = S.autoNextChapter;
    $('#prev').onclick = () => jump(P.si > 0 ? P.qi : P.qi - 1);
    $('#next').onclick = () => jump(P.qi + 1);
    $('#toggle').onclick = () => (P.playing ? pause() : play());
    $('#depth').onchange = (e) => { S.depth = e.target.value; save(); const was = P.playing; stop(); loadSegment(P.qi); renderStage(); renderControls(); if (was) play(); };
    $('#rate').onchange = (e) => { S.rate = +e.target.value; save(); };
    $('#autonext').onchange = (e) => { S.autoNextChapter = e.target.checked; save(); };
    app.querySelectorAll('[data-q]').forEach((li) => li.onclick = () => jump(+li.dataset.q));
    renderStage(); renderControls();
    window.scrollTo({ top: 0 });
  }
  function renderStage() {
    const st = $('#stage'); if (!st) return;
    const c = cur();
    $('#seghead').innerHTML = `<span class="chip">${esc(typeLabel[c.seg.type] || c.seg.type)}</span>${c.seg.interpretive ? ' <span class="chip">해석</span>' : ''} <span class="font-title">${esc(c.seg.title)}</span>`;
    st.innerHTML = P.sentences.map((s, i) => `<span class="s ${i < P.si ? 'done' : ''} ${i === P.si && P.playing ? 'on' : ''}">${esc(s)} </span>`).join('');
    app.querySelectorAll('[data-q]').forEach((li) => li.classList.toggle('on', +li.dataset.q === P.qi));
  }
  function renderControls() { const t = $('#toggle'); if (t) t.textContent = P.playing ? '❚❚ 일시정지' : '▶ 재생'; }
  const typeLabel = { event: '사건', world: '세계관', psychology: '심리', conflict: '갈등', foreshadow: '복선', theme: '주제', direction: '연출', symbol: '상징', callback: '회수', 'chapter-end': '챕터 마무리' };

  function viewSettings() {
    const ko = voices.filter((v) => /^ko/i.test(v.lang));
    app.innerHTML = `<div class="wrap"><a class="muted small" href="#/">← 전체 영화</a><h1 class="font-title">설정</h1>
      <label class="f">테마<select id="theme"><option value="dark">밤 (다크)</option><option value="light">양피지 (라이트)</option></select></label>
      <label class="f">해설 깊이<select id="depth"><option value="brief">간략</option><option value="standard">표준</option><option value="deep">심층</option></select></label>
      <label class="f">목소리<select id="voice"><option value="">자동 (한국어)</option>${(ko.length ? ko : voices).map((v) => `<option value="${esc(v.voiceURI)}">${esc(v.name)} (${esc(v.lang)})</option>`).join('')}</select></label>
      <label class="f">속도 <input type="range" id="rate" min="0.6" max="1.6" step="0.05"></label>
      <label class="f">음높이 <input type="range" id="pitch" min="0.6" max="1.4" step="0.05"></label>
      <label class="f">챕터가 끝나면 자동으로 다음 챕터 재생<input type="checkbox" id="autonext"></label>
      <label class="f">구간 사이 쉼(ms)<input type="number" id="pause" min="0" max="3000" step="100" style="width:6rem"></label>
      <p><button class="btn" id="test">목소리 미리 듣기</button> <button class="btn" id="reset">감상 기록 초기화</button></p></div>${footer}`;
    const bind = (id, key, conv = (v) => v, prop = 'value') => { const el = $('#' + id); el[prop] = S[key]; el.onchange = () => { S[key] = conv(el[prop]); save(); applyTheme(); }; };
    bind('theme', 'theme'); bind('depth', 'depth'); bind('voice', 'voiceId'); bind('rate', 'rate', Number); bind('pitch', 'pitch', Number);
    bind('autonext', 'autoNextChapter', Boolean, 'checked'); bind('pause', 'segmentPauseMs', Number);
    $('#test').onclick = () => { if (!synth) return; synth.cancel(); const u = new SpeechSynthesisUtterance('호그와트에 오신 것을 환영합니다.'); u.lang = 'ko-KR'; u.rate = S.rate; u.pitch = S.pitch; const v = pickVoice(); if (v) u.voice = v; synth.speak(u); };
    $('#reset').onclick = () => { if (confirm('감상 기록을 모두 지울까요?')) { S.completed = {}; S.last = null; save(); } };
  }

  function viewLibrary() {
    const favs = Object.values(S.favorites).sort((a, b) => b.addedAt - a.addedAt);
    app.innerHTML = `<div class="wrap"><a class="muted small" href="#/">← 전체 영화</a><h1 class="font-title">보관함</h1>
      ${favs.length ? `<ol class="chapters">${favs.map((x) => `<li class="card"><div style="flex:1"><p class="muted small" style="margin:0">${esc(film(x.filmId)?.title)}</p><h3 class="font-title" style="margin:0">${esc(x.title)}</h3></div><a class="btn btn-primary" href="#/play/${x.filmId}/${x.chapterId}">듣기</a></li>`).join('')}</ol>` : '<p class="muted">챕터 목록에서 ☆를 눌러 보관하세요.</p>'}</div>${footer}`;
  }

  function viewSearch(q = '') {
    app.innerHTML = `<div class="wrap"><a class="muted small" href="#/">← 전체 영화</a><h1 class="font-title">검색</h1>
      <input type="search" id="q" placeholder="인물, 장소, 사건…" value="${esc(q)}" autofocus><div id="res" style="margin-top:1rem"></div></div>${footer}`;
    const run = () => {
      const t = $('#q').value.trim(); const res = $('#res');
      if (t.length < 1) { res.innerHTML = ''; return; }
      const hits = [];
      DB.films.forEach((f) => f.chapters.forEach((c) => playable(c).forEach((s) => {
        const body = textOf(s, 'standard');
        if (s.title.includes(t) || body.includes(t) || c.title.includes(t)) hits.push({ f, c, s, body });
      })));
      res.innerHTML = `<p class="muted small">${hits.length}개 구간</p>` + hits.slice(0, 80).map((h) => { const i = Math.max(0, h.body.indexOf(t) - 30); return `<a class="card" style="display:block;margin-bottom:.6rem" href="#/play/${h.f.id}/${h.c.id}"><p class="muted small" style="margin:0">${esc(h.f.title)} · ${esc(h.c.title)}</p><b class="font-title">${esc(h.s.title)}</b><p class="small" style="margin:.2rem 0 0">…${esc(h.body.slice(i, i + 90))}…</p></a>`; }).join('');
    };
    $('#q').oninput = run; run();
  }

  /* ---------- 라우터 ---------- */
  function route() {
    const [path, qs] = location.hash.replace(/^#/, '').split('?');
    const parts = path.split('/').filter(Boolean);
    const params = new URLSearchParams(qs || '');
    if (parts[0] !== 'play') stop();
    if (parts[0] === 'film') viewFilm(parts[1]);
    else if (parts[0] === 'play') viewPlay(parts[1], parts[2], params);
    else if (parts[0] === 'settings') viewSettings();
    else if (parts[0] === 'library') viewLibrary();
    else if (parts[0] === 'search') viewSearch();
    else viewHome();
  }
  window.addEventListener('hashchange', route);
  document.addEventListener('keydown', (e) => { if (e.code === 'Space' && P.queue.length && location.hash.startsWith('#/play') && e.target.tagName !== 'INPUT') { e.preventDefault(); P.playing ? pause() : play(); } });

  fetch('data/films.json').then((r) => r.json()).then((d) => { DB = d; route(); })
    .catch(() => { app.innerHTML = '<div class="wrap"><p>데이터를 불러오지 못했습니다.</p></div>'; });
})();
