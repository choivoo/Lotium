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
  if (m.t === "state") { if (!pub || pub.phase !== m.s.phase) myTarget = null; pub = m.s; deadlineLocal = Date.now() + m.s.left; render(); return; }
  if (m.t === "priv" && m.to === me.id) { Object.assign(priv, m.p); if (m.note) priv.notes.push(m.note); render(); return; }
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
       voteBlock: [], muted: [], winner: "", bombs: {}};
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
}
function addBots(k) {
  for (let i = 0; i < k && H.players.length < 20; i++) {
    const used = new Set(H.players.map(p => p.name)); const nm = BOT_NAMES.find(n => !used.has(n)) || "봇" + i;
    H.players.push({id: "bot" + Math.random().toString(36).slice(2, 7), name: nm, bot: true, alive: true});
  }
  pushState();
}
function startGame() {
  if (H.players.length < 4) return alert("4명 이상 필요합니다 (봇 추가 가능)");
  const roles = dealRoles(H.players.length);
  H.players.forEach((p, i) => Object.assign(p, {role: roles[i], alive: true, vest: 2, soldierUsed: false, usedOnce: false, contact: false, scooped: false}));
  H.day = 0; H.winner = "";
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
  ({night: resolveNight, morning: () => { sys("☀️ 토론을 시작하세요."); setPhase("day", T.day); botsChat(); },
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
    p.notes = true;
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
    t.scooped = true; ann.push(`📰 특종! ${t.name} 님의 직업은 '${ROLES[t.role].n}'(이)라고 합니다!`);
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
  H.accused = c[0][0]; sys(`🎤 ${hp(H.accused).name} 님이 최다 득표로 지목되었습니다. 최후의 변론을 하세요.`);
  setPhase("defense", T.defense); botsDefense();
}
function endJury() {
  const a = hp(H.accused); let yes = 0, no = 0;
  for (const p of aliveP()) { if (p.id === a.id) continue; const w = p.role === "judge" ? 3 : 1; if (H.jury[p.id] === true) yes += w; else if (H.jury[p.id] === false) no += w; }
  const ann = [`찬성 ${yes} · 반대 ${no}`];
  if (yes > no) {
    if (a.role === "politician") ann.push(`🎩 ${a.name} 님은 정치인이라 처형되지 않았습니다!`);
    else {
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

// ---------- 봇 ----------
const rnd = a => a[Math.floor(Math.random() * a.length)];
const later = (f, max) => setTimeout(f, 800 + Math.random() * max);
function botsNight() {
  for (const b of H.players.filter(p => p.bot && p.alive)) {
    const a = ROLES[b.role].act; if (!a || ((b.role === "priest" || b.role === "reporter") && b.usedOnce)) continue;
    later(() => {
      if (H.phase !== "night" || !b.alive) return;
      let pool = DEAD_TARGET.has(a) ? H.players.filter(p => !p.alive) : aliveP();
      if (SELF_ONLY.has(a)) pool = Math.random() < 0.5 ? [b] : [];
      if (["kill", "seduce", "silence"].includes(a)) pool = pool.filter(p => ROLES[p.role].team !== "mafia");
      if (!["heal", "vest"].includes(a)) pool = pool.filter(p => p.id !== b.id);
      if (pool.length) hostHandle({t: "h:act", from: b.id, target: rnd(pool).id});
    }, T.night * 600);
  }
}
const LINES = ["저는 시민이에요 진짜로", "어젯밤 수상한 사람 있었나요?", "조용한 사람이 제일 수상해요", "일단 정보부터 모아봐요", "저 믿어주세요…", "경찰분 결과 공유해 주세요", "음… 감이 안 오네", "오늘은 신중하게 투표합시다"];
function botsChat() { for (const b of H.players.filter(p => p.bot && p.alive)) if (Math.random() < 0.5) later(() => H.phase === "day" && b.alive && routeChat(b, rnd(LINES)), T.day * 700); }
function botsVote() {
  for (const b of H.players.filter(p => p.bot && p.alive)) later(() => {
    if (H.phase !== "vote" || !b.alive) return;
    let pool = aliveP().filter(p => p.id !== b.id && (ROLES[b.role].team !== "mafia" || ROLES[p.role].team !== "mafia"));
    const t = tally(); const top = Object.entries(t).sort((x, y) => y[1] - x[1])[0];
    const pick = top && Math.random() < 0.5 && hp(top[0]).id !== b.id ? top[0] : pool.length && rnd(pool).id;
    if (pick) hostHandle({t: "h:vote", from: b.id, target: pick});
  }, T.vote * 700);
}
function botsDefense() { const a = hp(H.accused); if (a.bot) later(() => routeChat(a, rnd(["저 아니에요! 억울합니다!", "저 죽이면 후회할 거예요", "제 직업 말하면 마피아한테 죽어요…"])), 4000); }
function botsJury() { for (const b of H.players.filter(p => p.bot && p.alive && p.id !== H.accused)) later(() => hostHandle({t: "h:jury", from: b.id, yes: Math.random() < 0.55}), T.jury * 600); }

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
