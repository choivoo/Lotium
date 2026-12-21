// ===== 온라인 마피아 — 방장(호스트) 브라우저가 게임을 진행, Supabase Realtime으로 중계 =====
const SB_URL = "https://iihbhfrputcxxsbaphal.supabase.co";
const SB_KEY = "sb_publishable_xKbr-m52vYGajaCPav1hEw_8yQcb4QT";
const T = {night: 35, morning: 8, day: 90, vote: 25, defense: 25, jury: 15, result: 6};
if (location.search.includes("fast")) for (const k in T) T[k] = Math.max(3, Math.round(T[k] / 6));
const $ = s => document.querySelector(s);
const me = {id: sessionStorage.getItem("mf_id") || Math.random().toString(36).slice(2, 10), name: "", room: "", host: false};
sessionStorage.setItem("mf_id", me.id);

let chan = null, pub = null, priv = {role: null, notes: [], mates: []}, myTarget = null, deadlineLocal = 0;
let H = null; // 호스트 전용 전체 상태

// ---------- 네트워크 ----------
function send(msg) {
  msg.from = me.id;
  if (chan) chan.send({type: "broadcast", event: "m", payload: msg});
  onMsg(msg); // 자기 자신에게도
}
async function connect(room) {
  const sb = supabase.createClient(SB_URL, SB_KEY);
  chan = sb.channel("mafia-" + room, {config: {broadcast: {self: false}}});
  chan.on("broadcast", {event: "m"}, ({payload}) => onMsg(payload));
  await new Promise((res, rej) => chan.subscribe(s => { if (s === "SUBSCRIBED") res(); else if (s === "CHANNEL_ERROR" || s === "TIMED_OUT") rej(s); }));
}
function onMsg(m) {
  if (m.t.startsWith("h:")) { if (me.host) hostHandle(m); return; }   // 호스트 수신용
  if (m.t === "state") { if (!pub || pub.phase !== m.s.phase) { myTarget = null; phaseFx(m.s); } pub = m.s; deadlineLocal = Date.now() + m.s.left; render(); return; }
  if (m.t === "priv" && m.to === me.id) { if (m.p.role && m.p.role !== priv.role) revealRole(m.p.role); if (m.note) beep(660, .12); Object.assign(priv, m.p); if (m.note) priv.notes.push(m.note); render(); return; }
  if (m.t === "chat" && (m.to === "all" || m.to.includes(me.id))) { addChat(m); return; }
}

// ---------- 로비 ----------
async function enter(host) {
  me.name = $("#name").value.trim().slice(0, 10) || "손님" + me.id.slice(0, 3);
  me.room = host ? Math.random().toString(36).slice(2, 7).toUpperCase() : $("#room").value.trim().toUpperCase();
  if (!me.room) return alert("방 코드를 입력하세요");
  me.host = host;
  $("#status").textContent = "접속 중…";
  try { await connect(me.room); } catch (e) { $("#status").textContent = "접속 실패: " + e; return; }
  $("#lobby").hidden = true; $("#game").hidden = false;
  history.replaceState(null, "", "#" + me.room);
  if (host) hostInit();
  const hello = () => { if (!pub || !pub.players.find(p => p.id === me.id)) send({t: "h:hello", name: me.name}); };
  hello(); const iv = setInterval(() => { if (pub && pub.players.find(p => p.id === me.id)) clearInterval(iv); else hello(); }, 2500);
}

// ---------- 화면 ----------
const PH_NAME = {lobby: "대기실", night: "밤", morning: "아침", day: "낮 · 토론", vote: "투표", defense: "최후의 변론", jury: "찬반 투표", result: "결과", end: "게임 종료"};
function img(role) { return `img/${role}.jpg`; }
function render() {
  if (!pub) return;
  document.body.dataset.phase = pub.phase;
  $("#roomcode").textContent = me.room;
  $("#phase").textContent = (pub.day ? `${pub.day}일차 ` : "") + PH_NAME[pub.phase];
  const mine = pub.players.find(p => p.id === me.id);
  const alive = mine && mine.alive;
  // 플레이어 목록
  const grid = $("#players"); grid.innerHTML = "";
  for (const p of pub.players) {
    const d = document.createElement("div");
    const known = p.role || (p.id === me.id && priv.role) || (priv.mates.includes(p.id) && "mafia_mate");
    d.className = "pl" + (p.alive ? "" : " dead") + (p.id === me.id ? " me" : "") + (myTarget === p.id ? " sel" : "") + (pub.accused === p.id ? " acc" : "");
    const r = p.role || (p.id === me.id ? priv.role : null);
    d.innerHTML = `<div class="av" style="${r ? `background-image:url(${img(r)})` : ""}">${r ? "" : p.name[0]}</div>
      <div class="nm">${esc(p.name)}${p.bot ? " 🤖" : ""}${p.id === pub.host ? " 👑" : ""}</div>
      <div class="tg">${p.role ? ROLES[p.role].n : priv.mates.includes(p.id) && p.id !== me.id ? "마피아 동료" : ""}${pub.votes && pub.votes[p.id] ? ` · ${pub.votes[p.id]}표` : ""}${pub.muted?.includes(p.id) ? " · 🤐" : ""}</div>`;
    d.onclick = () => pick(p);
    grid.appendChild(d);
  }
  // 내 직업
  const rc = $("#rolecard");
  if (priv.role) {
    const R = ROLES[priv.role];
    rc.innerHTML = `<img src="${img(priv.role)}"><div><b>${R.n}</b> <span class="team ${R.team}">${TEAM_NAME[R.team]}</span><p>${R.d}</p></div>`;
  } else rc.innerHTML = `<p>게임이 시작되면 직업이 배정됩니다.</p>`;
  $("#notes").innerHTML = priv.notes.slice(-6).map(n => `<div>🔎 ${esc(n)}</div>`).join("");
  // 공지
  $("#ann").innerHTML = (pub.ann || []).map(a => `<div>${esc(a)}</div>`).join("");
  // 행동 안내
  let hint = "";
  const R = priv.role && ROLES[priv.role];
  if (pub.phase === "lobby") hint = me.host ? `참가자 ${pub.players.length}명. 4명 이상이면 시작할 수 있습니다. 부족하면 봇을 추가하세요.` : "방장이 시작하기를 기다리는 중…";
  else if (!alive && pub.phase !== "end") hint = "당신은 죽었습니다. 죽은 자들과만 대화할 수 있습니다.";
  else if (pub.phase === "night") hint = R && R.act && !(R.once && priv.usedOnce) ? `[${ACT_LABEL[R.act]}] 대상을 고르세요${myTarget ? " — 선택: " + nameOf(myTarget) : ""}` : "밤입니다. 조용히 아침을 기다리세요.";
  else if (pub.phase === "vote") hint = pub.voteBlock?.includes(me.id) ? "오늘은 투표할 수 없습니다." : `처형 투표 — 의심되는 사람을 누르세요${myTarget ? " (선택: " + nameOf(myTarget) + ")" : ""}`;
  else if (pub.phase === "defense") hint = `${nameOf(pub.accused)}의 최후의 변론`;
  else if (pub.phase === "jury") hint = pub.accused === me.id ? "당신의 운명이 결정되는 중…" : `${nameOf(pub.accused)}를 처형할까요?`;
  else if (pub.phase === "day") hint = pub.muted?.includes(me.id) ? "협박을 받아 오늘은 말할 수 없습니다." : "자유롭게 토론하세요.";
  else if (pub.phase === "end") hint = pub.winner;
  $("#hint").textContent = hint;
  $("#jury").hidden = !(pub.phase === "jury" && alive && pub.accused !== me.id);
  $("#hostbar").hidden = !(me.host && pub.phase === "lobby");
  $("#again").hidden = !(me.host && pub.phase === "end");
  $("#skip").hidden = !(pub.phase === "day" && alive);
}
function nameOf(id) { const p = pub && pub.players.find(p => p.id === id); return p ? p.name : "?"; }
function esc(s) { return String(s).replace(/[&<>"]/g, c => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"}[c])); }
function pick(p) {
  if (!pub) return;
  const mine = pub.players.find(x => x.id === me.id); if (!mine || !mine.alive) return;
  if (pub.phase === "night" && priv.role) {
    const a = ROLES[priv.role].act; if (!a) return;
    if (DEAD_TARGET.has(a) ? p.alive : !p.alive) return;
    if (SELF_ONLY.has(a) && p.id !== me.id) return;
    myTarget = p.id; send({t: "h:act", target: p.id});
  } else if (pub.phase === "vote" && p.alive) { myTarget = p.id; send({t: "h:vote", target: p.id}); }
  render();
}
function addChat(m) {
  const box = $("#chat"); const d = document.createElement("div");
  d.className = "msg " + m.ch;
  d.innerHTML = m.sys ? `<i>${esc(m.text)}</i>` : `<b>${m.ch === "mafia" ? "[마피아] " : m.ch === "dead" ? "[망자] " : ""}${esc(m.name)}</b> ${esc(m.text)}`;
  box.appendChild(d); box.scrollTop = box.scrollHeight;
}
setInterval(() => {
  if (!pub) return;
  const s = Math.max(0, Math.ceil((deadlineLocal - Date.now()) / 1000));
  $("#timer").textContent = pub.phase === "lobby" || pub.phase === "end" ? "" : s + "초";
}, 250);

// ================= 호스트 =================
function hostInit() {
  H = {phase: "lobby", day: 0, players: [], deadline: 0, ann: [], actions: {}, votes: {}, jury: {}, accused: null,
       voteBlock: [], muted: [], winner: "", bombs: {}, sus: {}, claims: {}, skip: new Set()};
  setInterval(hostTick, 400);
  pushState();
}
const BOT_NAMES = ["김철수", "이영희", "박민수", "최지우", "정하늘", "강도윤", "윤서아", "임태양", "한별", "오세린", "서지호", "문가람", "신바람", "류하진", "배수빈", "조은솔", "홍길동", "안다온", "남궁별", "황보리"];
function hp(id) { return H.players.find(p => p.id === id); }
function aliveP() { return H.players.filter(p => p.alive); }
function mafiaChatIds() { return H.players.filter(p => p.role && ROLES[p.role].team === "mafia" && (p.role !== "spy" || p.contact)).map(p => p.id); }
function pushState() {
  const reveal = H.phase === "end";
  const s = {phase: H.phase, day: H.day, left: Math.max(0, H.deadline - Date.now()), host: me.id, ann: H.ann, accused: H.accused,
    voteBlock: H.voteBlock, muted: H.muted, winner: H.winner,
    votes: H.phase === "vote" ? tally() : null,
    players: H.players.map(p => ({id: p.id, name: p.name, bot: p.bot, alive: p.alive, role: (!p.alive || reveal) ? p.role : (p.scooped ? p.role : null)}))};
  send({t: "state", s});
}
function sendPriv(id, p, note) { if (hp(id) && !hp(id).bot) send({t: "priv", to: id, p, note}); }
function sys(text, to = "all") { send({t: "chat", ch: "sys", sys: true, text, to}); }
function hostHandle(m) {
  const p = hp(m.from);
  if (m.t === "h:hello") {
    if (p) { p.name = m.name; resendPriv(p); pushState(); return; }
    if (H.phase !== "lobby" || H.players.length >= 20) return;
    H.players.push({id: m.from, name: m.name, alive: true}); sys(`${m.name} 님이 입장했습니다.`); pushState(); return;
  }
  if (!p) return;
  if (m.t === "h:chat") return routeChat(p, m.text);
  if (!p.alive) return;
  if (m.t === "h:act" && H.phase === "night") { H.actions[p.id] = m.target; if (p.role === "mafia" || (ROLES[p.role].team === "mafia" && !H.players.some(x => x.alive && x.role === "mafia"))) sys(`${p.name}: ${hp(m.target)?.name} 지목`, mafiaChatIds()); return; }
  if (m.t === "h:vote" && H.phase === "vote" && !H.voteBlock.includes(p.id)) { H.votes[p.id] = m.target; pushState(); return; }
  if (m.t === "h:skip" && H.phase === "day") {
    H.skip.add(p.id); const humans = aliveP().filter(x => !x.bot);
    sys(`${p.name} 님이 토론 종료에 찬성했습니다. (${humans.filter(x => H.skip.has(x.id)).length}/${humans.length})`);
    if (humans.every(x => H.skip.has(x.id))) H.deadline = Date.now();
    return;
  }
  if (m.t === "h:jury" && H.phase === "jury" && p.id !== H.accused) { H.jury[p.id] = !!m.yes; return; }
}
function resendPriv(p) { if (p.role) sendPriv(p.id, {role: p.role, mates: ROLES[p.role].team === "mafia" && (p.role !== "spy" || p.contact) ? mafiaChatIds() : [], usedOnce: !!p.usedOnce}); }
function routeChat(p, text) {
  text = String(text).slice(0, 200); if (!text.trim()) return;
  const deadIds = H.players.filter(x => !x.alive || x.role === "medium").map(x => x.id);
  if (!p.alive) return send({t: "chat", ch: "dead", name: p.name, text, to: deadIds});
  if (H.phase === "night") { const mc = mafiaChatIds(); if (mc.includes(p.id)) send({t: "chat", ch: "mafia", name: p.name, text, to: mc}); return; }
  if (H.muted.includes(p.id) && H.phase !== "lobby" && H.phase !== "end") return;
  if (H.phase === "defense" && p.id !== H.accused) return;
  send({t: "chat", ch: "day", name: p.name, text, to: "all"});
  if (!p.bot && H.phase !== "lobby") learnFromChat(p, text);
}
function addBots(k) {
  for (let i = 0; i < k && H.players.length < 20; i++) {
    const used = new Set(H.players.map(p => p.name)); const nm = BOT_NAMES.find(n => !used.has(n)) || "봇" + i;
    H.players.push({id: "bot" + Math.random().toString(36).slice(2, 7), name: nm, bot: true, alive: true});
  }
  pushState();
}
function startGame() {
  const want = Math.max(5, +($("#cnt")?.value || 7));
  if (H.players.length < want) { addBots(want - H.players.length); sys(`AI 플레이어가 합류해 ${H.players.length}명이 되었습니다.`); }
  const roles = dealRoles(H.players.length);
  H.players.forEach((p, i) => Object.assign(p, {know: {}, role: roles[i], alive: true, vest: 2, soldierUsed: false, usedOnce: false, contact: false, scooped: false}));
  H.day = 0; H.winner = ""; H.sus = {}; H.claims = {}; H.bombs = {};
  for (const p of H.players) resendPriv(p);
  sys("게임이 시작되었습니다! 각자 직업을 확인하세요.");
  toNight();
}
function setPhase(ph, sec) { H.phase = ph; H.deadline = Date.now() + sec * 1000; pushState(); }
function toNight() {
  H.day += 1; H.actions = {}; H.ann = []; H.accused = null;
  H.voteBlock = []; H.muted = [];
  sys(`🌙 ${H.day}번째 밤이 되었습니다. 능력이 있는 사람은 대상을 고르세요.`);
  setPhase("night", T.night); botsNight();
}
function hostTick() {
  if (!H || H.phase === "lobby" || H.phase === "end" || Date.now() < H.deadline) return;
  ({night: resolveNight, morning: () => { H.skip = new Set(); sys("☀️ 토론을 시작하세요."); setPhase("day", T.day); botsChat(); },
    day: () => { H.votes = {}; sys("🗳️ 투표 시간입니다. 처형할 사람을 고르세요."); setPhase("vote", T.vote); botsVote(); },
    vote: endVote, defense: () => { H.jury = {}; sys("⚖️ 찬반 투표를 진행합니다."); setPhase("jury", T.jury); botsJury(); },
    jury: endJury, result: () => { if (!checkWin()) toNight(); }})[H.phase]();
}
function kill(p, why) {
  p.alive = false;
  if (p.role === "mafia" && !H.players.some(x => x.alive && x.role === "mafia")) {
    const heir = H.players.find(x => x.alive && ROLES[x.role].team === "mafia" && (x.role !== "spy" || x.contact));
    if (heir) { heir.role = "mafia"; resendPriv(heir); sendPriv(heir.id, {}, "마지막 마피아의 뜻을 이어받아 당신이 마피아가 되었습니다."); }
  }
}
function resolveNight() {
  const A = H.actions, ann = [], deaths = [];
  const actors = aliveP().filter(p => A[p.id] && ROLES[p.role].act);
  const blocked = new Set(); const nextVB = new Set(); const muted = new Set();
  for (const p of actors) if (p.role === "madam") { blocked.add(A[p.id]); nextVB.add(A[p.id]); }
  const ok = p => !blocked.has(p.id) || p.role === "madam";
  const by = role => actors.filter(p => p.role === role && ok(p));
  for (const p of by("thug")) nextVB.add(A[p.id]);
  for (const p of by("blackmailer")) muted.add(A[p.id]);
  const heals = new Set(by("doctor").map(p => A[p.id]));
  const guards = {}; for (const p of by("bodyguard")) if (A[p.id] !== p.id) guards[A[p.id]] = p;
  const vests = new Set(); for (const p of by("survivor")) if (p.vest > 0) { p.vest--; vests.add(p.id); sendPriv(p.id, {}, `방탄조끼를 입었다 (남은 조끼 ${p.vest})`); }
  // 마피아 표 집계 (마피아 직업, 없으면 마피아 팀 누구나)
  const killers = H.players.some(x => x.alive && x.role === "mafia") ? by("mafia") : actors.filter(p => ROLES[p.role].team === "mafia" && ok(p) && mafiaChatIds().includes(p.id));
  const mv = {}; for (const p of killers) mv[A[p.id]] = (mv[A[p.id]] || 0) + 1;
  const mt = Object.entries(mv).sort((a, b) => b[1] - a[1] || Math.random() - 0.5)[0];
  const attacks = []; if (mt) attacks.push({t: mt[0], by: "mafia"});
  for (const p of by("killer")) attacks.push({t: A[p.id], by: "killer"});
  for (const at of attacks) {
    const t = hp(at.t); if (!t || !t.alive) continue;
    if (at.by === "mafia" && t.role === "killer") continue;
    if (at.by === "killer" && t.role === "killer") continue;
    const g = guards[t.id];
    if (g && g.alive) { kill(g, "guard"); deaths.push(g); ann.push(`🛡️ 경호원 ${g.name} 님이 ${t.name} 님을 지키다 목숨을 잃었습니다.`); continue; }
    if (heals.has(t.id)) { ann.push(`💉 의사가 습격당한 ${t.name} 님을 살려냈습니다!`); continue; }
    if (vests.has(t.id)) { ann.push(`🦺 ${t.name} 님이 방탄조끼 덕분에 살아남았습니다!`); continue; }
    if (at.by === "mafia" && t.role === "soldier" && !t.soldierUsed) { t.soldierUsed = true; ann.push(`🎖️ 군인 ${t.name} 님이 마피아의 습격을 버텨냈습니다!`); continue; }
    kill(t); deaths.push(t);
    ann.push(at.by === "killer" ? `🔪 ${t.name} 님이 연쇄살인마에게 살해당했습니다. (직업: ${ROLES[t.role].n})` : `💀 ${t.name} 님이 마피아의 습격으로 사망했습니다. (직업: ${ROLES[t.role].n})`);
  }
  for (const p of by("priest")) {
    const t = hp(A[p.id]); if (p.usedOnce || !t || t.alive) continue;
    p.usedOnce = true; t.alive = true; resendPriv(p); resendPriv(t);
    ann.push(`✝️ 성직자의 기도로 ${t.name} 님이 부활했습니다!`);
  }
  for (const p of by("police")) {
    const t = hp(A[p.id]); const isM = ROLES[t.role].team === "mafia";
    sendPriv(p.id, {}, `${H.day}일차 조사: ${t.name} 님은 마피아 팀${isM ? "입니다!" : "이 아닙니다."}`);
    p.know[t.id] = isM;
  }
  for (const p of by("spy")) {
    const t = hp(A[p.id]); sendPriv(p.id, {}, `${t.name} 님의 직업은 ${ROLES[t.role].n}입니다.`);
    if (ROLES[t.role].team === "mafia" && !p.contact) {
      p.contact = true;
      for (const id of mafiaChatIds()) resendPriv(hp(id));
      sys(`🤝 스파이 ${p.name} 님이 마피아와 접선했습니다.`, mafiaChatIds());
    }
  }
  for (const p of by("medium")) { const t = hp(A[p.id]); if (t && !t.alive) sendPriv(p.id, {}, `영혼의 목소리: ${t.name} 님의 직업은 ${ROLES[t.role].n}였습니다.`); }
  for (const p of by("detective")) { const t = hp(A[p.id]); const w = A[t.id] && actors.includes(t) ? hp(A[t.id]) : null; sendPriv(p.id, {}, w ? `${t.name} 님은 밤에 ${w.name} 님에게 갔습니다.` : `${t.name} 님은 밤에 아무 데도 가지 않았습니다.`); }
  for (const p of by("reporter")) {
    const t = hp(A[p.id]); if (p.usedOnce || !t) continue; p.usedOnce = true; resendPriv(p);
    t.scooped = true; addSus(t.id, isM(t) ? 10 : t.role === "jester" ? -20 : -4); ann.push(`📰 특종! ${t.name} 님의 직업은 '${ROLES[t.role].n}'(이)라고 합니다!`);
  }
  for (const p of by("terrorist")) H.bombs[p.id] = A[p.id];
  for (const p of actors) if (blocked.has(p.id) && p.role !== "madam") sendPriv(p.id, {}, "마담의 유혹에 빠져 능력을 쓰지 못했습니다.");
  if (!deaths.length) ann.unshift("🌅 밤사이 아무도 죽지 않았습니다.");
  H.voteBlock = [...nextVB]; H.muted = [...muted];
  for (const id of H.muted) sendPriv(id, {}, "협박을 받았다. 오늘은 말을 할 수 없다…");
  for (const id of H.voteBlock) sendPriv(id, {}, "오늘은 투표를 할 수 없다.");
  H.ann = ann;
  for (const a of ann) sys(a);
  if (checkWin()) return;
  setPhase("morning", T.morning);
}
function tally() {
  const c = {};
  for (const [v, t] of Object.entries(H.votes)) { const p = hp(v); if (!p || !p.alive || !hp(t)?.alive) continue; c[t] = (c[t] || 0) + (p.role === "politician" ? 2 : 1); }
  return c;
}
function endVote() {
  const c = Object.entries(tally()).sort((a, b) => b[1] - a[1]);
  if (!c.length || (c[1] && c[1][1] === c[0][1])) { sys("투표가 동률이거나 없어서 아무도 지목되지 않았습니다."); H.ann = ["투표 무산"]; return setPhase("result", T.result); }
  H.accused = c[0][0]; addSus(H.accused, 1); sys(`🎤 ${hp(H.accused).name} 님이 최다 득표로 지목되었습니다. 최후의 변론을 하세요.`);
  setPhase("defense", T.defense); botsDefense();
}
function endJury() {
  const a = hp(H.accused); let yes = 0, no = 0;
  for (const p of aliveP()) { if (p.id === a.id) continue; const w = p.role === "judge" ? 3 : 1; if (H.jury[p.id] === true) yes += w; else if (H.jury[p.id] === false) no += w; }
  const ann = [`찬성 ${yes} · 반대 ${no}`];
  if (yes > no) {
    if (a.role === "politician") ann.push(`🎩 ${a.name} 님은 정치인이라 처형되지 않았습니다!`);
    else {
      if (!isM(a)) for (const [id, r] of Object.entries(H.claims)) if (r === "police" && hp(id).alive) addSus(id, 3);
      kill(a); ann.push(`⚰️ ${a.name} 님이 처형되었습니다. (직업: ${ROLES[a.role].n})`);
      if (a.role === "jester") { H.ann = ann; ann.forEach(x => sys(x)); return endGame(`🃏 광대 ${a.name} 님의 승리! 처형당하는 것이 목적이었습니다.`, [a]); }
      if (a.role === "terrorist" && H.bombs[a.id] && hp(H.bombs[a.id])?.alive) { const b = hp(H.bombs[a.id]); kill(b); ann.push(`💥 테러리스트가 ${b.name} 님과 함께 폭사했습니다! (직업: ${ROLES[b.role].n})`); }
    }
  } else ann.push(`${a.name} 님은 살아남았습니다.`);
  H.ann = ann; ann.forEach(x => sys(x));
  H.accused = null;
  if (!checkWin()) setPhase("result", T.result);
}
function checkWin() {
  const al = aliveP(); const m = al.filter(p => ROLES[p.role].team === "mafia").length;
  const k = al.some(p => p.role === "killer"); const others = al.length - m;
  const surv = al.filter(p => p.role === "survivor");
  if (k && al.length <= 2 && m === 0) return endGame("🔪 연쇄살인마의 승리!", al.filter(p => p.role === "killer").concat(surv)), true;
  if (!al.length) return endGame("모두 죽었습니다. 승자 없음.", []), true;
  if (m === 0 && !k) return endGame("🎉 시민 팀의 승리! 마피아를 모두 찾아냈습니다.", H.players.filter(p => ROLES[p.role].team === "citizen").concat(surv)), true;
  if (!k && m >= others) return endGame("🩸 마피아 팀의 승리! 마을은 마피아의 손에 넘어갔습니다.", H.players.filter(p => ROLES[p.role].team === "mafia").concat(surv)), true;
  return false;
}
function endGame(text, winners) {
  H.winner = text + (winners.length ? " 승자: " + winners.map(p => p.name).join(", ") : "");
  sys("🏁 " + H.winner);
  setPhase("end", 0);
}
function backToLobby() { H.players = H.players.map(p => ({id: p.id, name: p.name, bot: p.bot, alive: true})); H.phase = "lobby"; H.ann = []; H.day = 0; pushState(); for (const p of H.players) sendPriv(p.id, {role: null, mates: [], notes: []}); }

// ---------- AI 플레이어 ----------
const rnd = a => a[Math.floor(Math.random() * a.length)];
const later = (f, max, min = 1500) => setTimeout(f, min + Math.random() * max);
const isM = p => ROLES[p.role].team === "mafia";
const sus = id => (H.sus[id] || 0);
const addSus = (id, v) => { H.sus[id] = sus(id) + v; };
function others(b) { return aliveP().filter(p => p.id !== b.id); }
function topSus(pool) { return pool.slice().sort((x, y) => sus(y.id) - sus(x.id) || Math.random() - 0.5)[0]; }
function botsNight() {
  const claimed = role => aliveP().filter(p => H.claims[p.id] === role);
  for (const b of H.players.filter(p => p.bot && p.alive)) {
    const a = ROLES[b.role].act; if (!a || ((b.role === "priest" || b.role === "reporter") && b.usedOnce)) continue;
    later(() => {
      if (H.phase !== "night" || !b.alive) return;
      const human1 = arr => H.day === 1 && arr.some(p => p.bot) ? arr.filter(p => p.bot) : arr;
      const non = human1(others(b).filter(p => !isM(p)));
      let t = null;
      if (a === "kill" || (isM(b) && a !== "spy" && !H.players.some(x => x.alive && x.role === "mafia") && mafiaChatIds().includes(b.id))) {
        // 마피아: 능력자 주장자 → 신뢰받는 사람 → 무작위
        const mates = H.players.filter(x => x.bot && x.alive && x.role === "mafia" && x.id !== b.id && H.actions[x.id]);
        t = mates.length ? hp(H.actions[mates[0].id]) : (claimed("police")[0] && !isM(claimed("police")[0]) ? claimed("police")[0] : claimed("doctor").find(p => !isM(p)) || non.slice().sort((x, y) => sus(x.id) - sus(y.id))[0]);
      } else if (a === "kill2") t = rnd(human1(others(b)));
      else if (a === "investigate") { const un = others(b).filter(p => !(p.id in b.know)); t = topSus(un.length ? un : others(b)); }
      else if (a === "heal" || a === "guard") { const pol = claimed("police").filter(p => !isM(p) || isM(b)); t = pol[0] || (a === "heal" && Math.random() < 0.4 ? b : rnd(others(b))); }
      else if (a === "vest") t = Math.random() < 0.45 ? b : null;
      else if (DEAD_TARGET.has(a)) { const d = H.players.filter(p => !p.alive); t = a === "revive" ? d.find(p => !isM(p) && H.claims[p.id]) || (H.day > 2 ? rnd(d) : null) : rnd(d); }
      else if (["seduce", "silence"].includes(a)) t = claimed("police")[0] || rnd(non);
      else if (a === "bomb") t = topSus(others(b));
      else if (a === "scoop") t = H.day >= 2 ? topSus(others(b)) : null;
      else t = topSus(others(b));
      if (t) hostHandle({t: "h:act", from: b.id, target: t.id});
    }, T.night * 500, 2000);
  }
}
const IDLE = ["어젯밤 수상한 움직임 본 사람 있나요?", "조용한 사람이 제일 수상해요", "정보부터 모아봐요", "경찰분 있으면 결과 공유해 주세요", "음… 아직 감이 안 오네요", "오늘은 신중하게 투표합시다", "능력자분들 너무 빨리 밝히지는 마세요"];
function botsChat() {
  const bots = H.players.filter(p => p.bot && p.alive);
  const dead = H.ann.filter(a => /사망|살해|처형/.test(a));
  for (const b of bots) {
    const lines = [];
    // 경찰: 마피아를 찾았으면 공개
    if (b.role === "police") {
      const found = Object.entries(b.know).find(([id, m]) => m && hp(id).alive);
      if (found) { lines.push(() => { H.claims[b.id] = "police"; addSus(found[0], 6); return `저 경찰입니다. ${hp(found[0]).name} 님 조사 결과 마피아입니다! 오늘 꼭 잡아야 해요.`; }); }
      else if (H.day >= 3 && Object.keys(b.know).length) { const [id] = Object.entries(b.know).find(([i, m]) => !m && hp(i).alive) || []; if (id) lines.push(() => { H.claims[b.id] = "police"; addSus(id, -4); return `경찰입니다. ${hp(id).name} 님은 시민 확인했어요.`; }); }
    }
    // 마피아: 가짜 경찰 행세 (진짜 경찰 공개가 없을 때)
    if (isM(b) && H.day >= 2 && Math.random() < 0.3 && !Object.values(H.claims).includes("police")) {
      const v = topSus(others(b).filter(p => !isM(p)));
      if (v) lines.push(() => { H.claims[b.id] = "police"; addSus(v.id, 4); return `사실 제가 경찰이에요. ${v.name} 님 마피아로 나왔습니다.`; });
    }
    if (dead.length && Math.random() < 0.3) lines.push(() => rnd(["안타깝네요… 마피아가 빠르네요", "능력자가 죽었으면 큰일인데", "다음은 누구 차례일지 무섭네요"]));
    const top = topSus(others(b).filter(p => !isM(b) || !isM(p)));
    if (top && sus(top.id) > 0 && Math.random() < 0.6) lines.push(() => { addSus(top.id, 1); return rnd([`${top.name} 님이 제일 수상해요`, `${top.name} 님 해명 좀 해주세요`, `저는 ${top.name} 님한테 투표할게요`]); });
    if (b.role === "jester" && Math.random() < 0.6) lines.push(() => { addSus(b.id, 1); return rnd(["전 아무 말도 안 할래요", "흠… 누가 죽든 상관없어요"]); });
    if (Math.random() < 0.4) lines.push(() => rnd(IDLE));
    lines.forEach((f, i) => later(() => { if (H.phase === "day" && b.alive && !H.muted.includes(b.id)) routeChat(b, f()); }, T.day * 500, 2000 + i * 6000));
  }
}
function botVoteTarget(b) {
  const pool = others(b);
  if (isM(b)) return topSus(pool.filter(p => !isM(p)));
  const known = Object.entries(b.know || {}).find(([id, m]) => m && hp(id).alive);
  if (known) return hp(known[0]);
  return topSus(pool.filter(p => !(b.know && b.know[p.id] === false)));
}
function botsVote() {
  for (const b of H.players.filter(p => p.bot && p.alive && !H.voteBlock.includes(p.id))) later(() => {
    if (H.phase !== "vote" || !b.alive) return;
    let t = botVoteTarget(b);
    if (!t || (sus(t.id) <= 0 && Math.random() < 0.35)) { const c = Object.entries(tally()).sort((x, y) => y[1] - x[1])[0]; if (c && c[0] !== b.id) t = hp(c[0]); }
    if (!t) t = rnd(others(b));
    if (t) hostHandle({t: "h:vote", from: b.id, target: t.id});
  }, T.vote * 600);
}
function botsDefense() {
  const a = hp(H.accused); if (!a.bot) return;
  const real = ROLES[a.role];
  let line;
  if (!isM(a) && a.role !== "citizen" && a.role !== "jester" && Math.random() < 0.7) { H.claims[a.id] = a.role; addSus(a.id, -3); line = `저 ${real.n}입니다! 저 죽이면 시민 팀 손해예요.`; }
  else if (a.role === "jester") line = rnd(["글쎄요… 제가 뭘 했는지 맞혀 보세요.", "저 처형하면 후회하실 텐데요? 후후"]);
  else if (isM(a)) { const fake = rnd(["시민", "군인", "의사"]); line = `저 ${fake}이에요. 마피아 아니라고요!`; addSus(a.id, -1); }
  else line = rnd(["저 시민이에요, 진짜 억울합니다!", "저 아니에요… 다른 사람 보세요."]);
  later(() => routeChat(a, line), 2000, 1500);
}
function botsJury() {
  const acc = hp(H.accused);
  for (const b of H.players.filter(p => p.bot && p.alive && p.id !== H.accused)) later(() => {
    if (H.phase !== "jury") return;
    let yes;
    if (acc.scooped && acc.role === "jester") yes = false;
    else if (isM(b)) yes = !isM(acc);
    else if (b.know && acc.id in b.know) yes = b.know[acc.id];
    else yes = sus(acc.id) >= 2 ? Math.random() < 0.85 : sus(acc.id) <= -2 ? Math.random() < 0.15 : Math.random() < 0.5;
    hostHandle({t: "h:jury", from: b.id, yes});
  }, T.jury * 500);
}
function learnFromChat(p, text) {
  // 사람의 발언에서 단서 추출: "OO 마피아" → 의심 증가, "OO 시민" → 감소
  for (const q of H.players) {
    if (q.id === p.id || !text.includes(q.name)) continue;
    if (/마피아|수상|범인/.test(text)) addSus(q.id, /경찰/.test(text) ? 4 : 1);
    if (/시민 확인|아니에요|믿어/.test(text)) addSus(q.id, -1);
  }
  if (/저.*경찰/.test(text)) H.claims[p.id] = "police";
}

// ---------- 이벤트 ----------
window.addEventListener("DOMContentLoaded", () => {
  if (location.hash.length > 1) $("#room").value = location.hash.slice(1);
  $("#name").value = localStorage.getItem("mf_name") || "";
  $("#mk").onclick = () => { localStorage.setItem("mf_name", $("#name").value); enter(true); };
  $("#jn").onclick = () => { localStorage.setItem("mf_name", $("#name").value); enter(false); };
  $("#send").onsubmit = e => { e.preventDefault(); const v = $("#msg").value; $("#msg").value = ""; if (v.trim()) send({t: "h:chat", text: v}); };
  $("#bot1").onclick = () => addBots(1); $("#bot5").onclick = () => addBots(5);
  $("#start").onclick = () => startGame();
  $("#again").onclick = () => backToLobby();
  $("#yes").onclick = () => { send({t: "h:jury", yes: true}); $("#jury").hidden = true; };
  $("#no").onclick = () => { send({t: "h:jury", yes: false}); $("#jury").hidden = true; };
  $("#copy").onclick = () => { navigator.clipboard?.writeText(location.origin + location.pathname + "#" + me.room); $("#copy").textContent = "복사됨!"; };
  $("#guide").onclick = () => $("#roles").hidden = !$("#roles").hidden;
  $("#roles").innerHTML = Object.entries(ROLES).map(([k, r]) => `<div class="ri"><img src="img/${k}.jpg"><div><b>${r.n}</b> <span class="team ${r.team}">${TEAM_NAME[r.team]}</span><p>${r.d}</p></div></div>`).join("");
});

// ---------- 연출 ----------
let AC = null;
function ac() { if (!AC) try { AC = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) {} return AC; }
function beep(f, d, type = "sine", vol = 0.15) {
  const c = ac(); if (!c) return; const o = c.createOscillator(), g = c.createGain();
  o.type = type; o.frequency.value = f; g.gain.setValueAtTime(vol, c.currentTime); g.gain.exponentialRampToValueAtTime(0.001, c.currentTime + d);
  o.connect(g).connect(c.destination); o.start(); o.stop(c.currentTime + d);
}
function noise(d, vol = 0.4) {
  const c = ac(); if (!c) return; const b = c.createBuffer(1, c.sampleRate * d, c.sampleRate), x = b.getChannelData(0);
  for (let i = 0; i < x.length; i++) x[i] = (Math.random() * 2 - 1) * Math.exp(-i / (c.sampleRate * d / 6));
  const s = c.createBufferSource(), g = c.createGain(); g.gain.value = vol; s.buffer = b; s.connect(g).connect(c.destination); s.start();
}
const BANNER = {night: ["🌙", "밤이 되었습니다"], morning: ["☀️", "아침이 밝았습니다"], day: ["💬", "토론 시간"], vote: ["🗳️", "투표 시간"], defense: ["🎤", "최후의 변론"], jury: ["⚖️", "찬반 투표"], end: ["🏁", "게임 종료"]};
function phaseFx(s) {
  const b = BANNER[s.phase]; if (!b) return;
  const el = $("#banner"); el.innerHTML = `<div>${b[0]}</div><b>${b[1]}</b>${s.phase === "morning" && s.ann?.length ? `<p>${s.ann.map(esc).join("<br>")}</p>` : ""}`;
  el.classList.remove("show"); void el.offsetWidth; el.classList.add("show");
  if (s.phase === "night") { beep(196, 1.2, "triangle"); setTimeout(() => beep(147, 1.6, "triangle"), 400); }
  else if (s.phase === "morning") { if ((s.ann || []).some(a => /사망|살해/.test(a))) noise(0.6); else [523, 659, 784].forEach((f, i) => setTimeout(() => beep(f, .5), i * 150)); }
  else if (s.phase === "jury" || s.phase === "vote") beep(880, .2, "square", .06);
  else if (s.phase === "end") [392, 523, 659, 784].forEach((f, i) => setTimeout(() => beep(f, .6, "triangle"), i * 180));
}
function revealRole(role) {
  const R = ROLES[role]; const el = $("#reveal");
  el.innerHTML = `<div class="card"><img src="img/${role}.jpg"><h2>${R.n}</h2><span class="team ${R.team}">${TEAM_NAME[R.team]}</span><p>${R.d}</p><button>확인</button></div>`;
  el.hidden = false; el.querySelector("button").onclick = () => el.hidden = true;
  beep(330, .3, "triangle"); setTimeout(() => beep(494, .5, "triangle"), 200);
}
window.addEventListener("DOMContentLoaded", () => {
  $("#skip").onclick = () => { send({t: "h:skip"}); $("#skip").hidden = true; };
  document.addEventListener("pointerdown", () => ac()?.resume(), {once: true});
});
