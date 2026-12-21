// ===== 마피아: 밤의 도시 2.0 클라이언트 — 서버(Supabase Edge Function)가 게임을 진행 =====
const API = "https://iihbhfrputcxxsbaphal.supabase.co/functions/v1/mafia";
const $ = s => document.querySelector(s);
let cred = null;          // {code, pid, token}
let st = null;            // 서버가 준 화면 상태
let lastMsg = 0, deadlineLocal = 0, syncing = false, lastPhase = "", lastRole = null, lastNotes = 0;

async function call(op, extra = {}) {
  const body = {op, ...extra};
  if (cred) Object.assign(body, {code: cred.code, pid: cred.pid, token: cred.token, since: lastMsg});
  const r = await fetch(API, {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify(body)});
  const d = await r.json();
  if (d.error) throw new Error(d.error);
  if (d.state) apply(d);
  return d;
}
function apply(d) {
  for (const m of d.msgs || []) { if (m.id > lastMsg) { lastMsg = m.id; addChat(m); } }
  const prev = st; st = d.state;
  deadlineLocal = Date.now() + st.left;
  if (st.phase !== lastPhase) { phaseFx(st, prev); lastPhase = st.phase; }
  if (st.me && st.me.role && st.me.role !== lastRole && st.phase !== "lobby") revealRole(st.me.role);
  lastRole = st.me ? st.me.role : null;
  if (st.me && st.me.notes.length > lastNotes) beep(660, .12);
  lastNotes = st.me ? st.me.notes.length : 0;
  render();
}
async function loop() {
  if (cred && !syncing) { syncing = true; try { await call("sync"); $("#net").textContent = ""; } catch (e) { $("#net").textContent = "⚠ " + e.message; if (/인증|찾을 수/.test(e.message)) leave(true); } syncing = false; }
  setTimeout(loop, document.hidden ? 4000 : 1500);
}

// ---------- 로비 ----------
function myName() { const n = $("#name").value.trim().slice(0, 10) || "손님" + Math.floor(Math.random() * 900 + 100); localStorage.setItem("mf_name", n); return n; }
async function create() {
  try {
    $("#status").textContent = "방 만드는 중…";
    const d = await call("create", {name: myName(), title: $("#title").value.trim(), pub: $("#pub").checked});
    enterRoom({code: d.code, pid: d.pid, token: d.token});
  } catch (e) { $("#status").textContent = "실패: " + e.message; }
}
async function join(code) {
  code = (code || $("#room").value).trim().toUpperCase(); if (!code) return;
  const saved = JSON.parse(localStorage.getItem("mf_cred_" + code) || "null");
  try {
    $("#status").textContent = "입장 중…";
    cred = saved ? {...saved} : {code};
    lastMsg = 0; st = null;
    const d = await call("join", {name: myName()});
    enterRoom({code, pid: d.pid, token: d.token}, true);
  } catch (e) { cred = null; $("#status").textContent = "실패: " + e.message; }
}
function enterRoom(c, already) {
  cred = c; localStorage.setItem("mf_cred_" + c.code, JSON.stringify(c)); localStorage.setItem("mf_last", c.code);
  $("#lobby").hidden = true; $("#game").hidden = false;
  history.replaceState(null, "", "#" + c.code);
  if (!already) { lastMsg = 0; call("sync").catch(() => {}); }
}
async function leave(silent) {
  if (!silent && cred) { try { await call("leave"); } catch (e) {} }
  if (cred) localStorage.removeItem("mf_cred_" + cred.code);
  cred = null; st = null; lastMsg = 0; lastPhase = ""; lastRole = null;
  $("#chat").innerHTML = ""; $("#game").hidden = true; $("#lobby").hidden = false; history.replaceState(null, "", location.pathname + location.search);
  listRooms();
}
async function listRooms() {
  if (cred) return;
  try {
    const r = await fetch(API, {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify({op: "list"})});
    const d = await r.json();
    $("#rooms").innerHTML = (d.rooms || []).length ? d.rooms.map(r => `<div class="room" data-c="${r.code}"><b>${esc(r.title)}</b><span>${r.phase === "lobby" ? "대기 중" : "게임 중(관전)"} · 👤${r.humans}</span></div>`).join("") : `<p class="sub">열린 방이 없습니다. 방을 만들어 보세요!</p>`;
    document.querySelectorAll(".room").forEach(el => el.onclick = () => join(el.dataset.c));
  } catch (e) {}
}

// ---------- 화면 ----------
const PH_NAME = {lobby: "대기실", night: "밤", morning: "아침", day: "낮 · 토론", vote: "투표", defense: "최후의 변론", jury: "찬반 투표", result: "결과", end: "게임 종료"};
const img = role => `img/${role}.jpg`;
const nameOf = id => (st && st.players.find(p => p.id === id) || {}).name || "?";
function esc(s) { return String(s ?? "").replace(/[&<>"]/g, c => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"}[c])); }
function render() {
  if (!st) return;
  const me = st.me || {}; const R = me.role && ROLES[me.role];
  const mine = st.players.find(p => p.id === me.id); const alive = mine && mine.alive;
  const owner = st.owner === me.id;
  document.body.dataset.phase = st.phase;
  $("#roomcode").textContent = st.code; $("#roomtitle").textContent = st.title;
  $("#phase").textContent = (st.day ? `${st.day}일차 ` : "") + PH_NAME[st.phase];
  $("#specs").textContent = st.spectators ? `👁 ${st.spectators}` : "";
  const grid = $("#players"); grid.innerHTML = "";
  for (const p of st.players) {
    const d = document.createElement("div");
    const r = p.role;
    const win = st.phase === "end" && st.winners.includes(p.id);
    d.className = "pl" + (p.alive ? "" : " dead") + (p.id === me.id ? " me" : "") + (me.target === p.id ? " sel" : "") + (st.accused === p.id ? " acc" : "") + (win ? " win" : "");
    d.innerHTML = `<div class="av" style="${r ? `background-image:url(${img(r)})` : ""}">${r ? "" : esc(p.name[0])}</div>
      <div class="nm">${esc(p.name)}${p.bot ? " 🤖" : ""}${p.afk ? " 💤" : ""}${p.id === st.owner ? " 👑" : ""}</div>
      <div class="tg">${r ? ROLES[r].n : p.mate ? "마피아 동료" : ""}${st.votes && st.votes[p.id] ? ` · ${st.votes[p.id]}표` : ""}${p.voted ? " ✔" : ""}${st.muted?.includes(p.id) ? " · 🤐" : ""}</div>
      ${owner && st.phase === "lobby" && p.id !== me.id ? `<button class="kick mini ghost">내보내기</button>` : ""}`;
    d.onclick = e => { if (e.target.classList.contains("kick")) return call("kick", {target: p.id}).catch(() => {}); pick(p); };
    if (!p.alive && p.will) d.title = "유언: " + p.will;
    grid.appendChild(d);
  }
  $("#rolecard").innerHTML = me.spectator ? `<p>👁 관전 중입니다. 다음 게임부터 참가할 수 있습니다.</p>` :
    R ? `<img src="${img(me.role)}"><div><b>${R.n}</b> <span class="team ${R.team}">${TEAM_NAME[R.team]}</span><p>${R.d}</p>${me.role === "survivor" ? `<p>남은 조끼: ${me.vest}</p>` : ""}</div>` : `<p>게임이 시작되면 직업이 배정됩니다.</p>`;
  $("#notes").innerHTML = (me.notes || []).slice().reverse().map(n => `<div>🔎 ${esc(n)}</div>`).join("");
  $("#ann").innerHTML = (st.ann || []).map(a => `<div>${esc(a)}</div>`).join("");
  let hint = "";
  if (me.spectator) hint = "관전 중";
  else if (st.phase === "lobby") hint = owner ? `참가자 ${st.players.length}명. 시작하면 부족한 인원은 AI가 채웁니다 (최소 5명).` : "방장이 시작하기를 기다리는 중…";
  else if (!alive && st.phase !== "end") hint = "당신은 죽었습니다. 죽은 자·관전자와만 대화할 수 있습니다.";
  else if (st.phase === "night") hint = R && R.act && !(R.once && me.usedOnce) ? `[${ACT_LABEL[R.act]}] 대상을 고르세요${me.target ? " — 선택: " + nameOf(me.target) : ""}` : "밤입니다. 조용히 아침을 기다리세요.";
  else if (st.phase === "vote") hint = st.voteBlock?.includes(me.id) ? "오늘은 투표할 수 없습니다." : `처형 투표 — 의심되는 사람을 누르세요${me.target ? " (선택: " + nameOf(me.target) + ")" : ""}`;
  else if (st.phase === "defense") hint = st.accused === me.id ? "최후의 변론! 지금은 당신만 말할 수 있습니다." : `${nameOf(st.accused)}의 최후의 변론`;
  else if (st.phase === "jury") hint = st.accused === me.id ? "당신의 운명이 결정되는 중…" : me.juried ? "투표 완료. 결과를 기다리세요." : `${nameOf(st.accused)} 님을 처형할까요?`;
  else if (st.phase === "day") hint = st.muted?.includes(me.id) ? "협박을 받아 오늘은 말할 수 없습니다." : "자유롭게 토론하세요.";
  else if (st.phase === "end") hint = st.winner;
  $("#hint").textContent = hint;
  $("#jury").hidden = !(st.phase === "jury" && alive && st.accused !== me.id && !me.juried);
  $("#hostbar").hidden = !(owner && st.phase === "lobby");
  $("#again").hidden = !(owner && st.phase === "end");
  $("#skip").hidden = !(st.phase === "day" && alive);
  $("#willbox").hidden = !(alive && st.phase !== "lobby" && st.phase !== "end");
  if (document.activeElement !== $("#will")) $("#will").value = me.will || "";
  const rec = $("#recap");
  if (st.phase === "end" && st.log) {
    rec.hidden = false;
    rec.innerHTML = `<h3>${esc(st.winner)}</h3><div class="rgrid">${st.players.map(p => `<div class="${st.winners.includes(p.id) ? "w" : ""}"><img src="${img(p.role)}"><b>${esc(p.name)}</b><span>${ROLES[p.role].n}</span></div>`).join("")}</div><details><summary>게임 기록</summary>${st.log.map(l => `<div>${esc(l)}</div>`).join("")}</details>`;
  } else rec.hidden = true;
}
function pick(p) {
  if (!st || !st.me) return;
  const mine = st.players.find(x => x.id === st.me.id); if (!mine || !mine.alive) return;
  if (st.phase === "night" && st.me.role) {
    const a = ROLES[st.me.role].act; if (!a) return;
    if (DEAD_TARGET.has(a) ? p.alive : !p.alive) return;
    if (SELF_ONLY.has(a) && p.id !== st.me.id) return;
    st.me.target = p.id; render(); call("act", {target: p.id}).catch(e => toast(e.message));
  } else if (st.phase === "vote" && p.alive && !st.voteBlock.includes(st.me.id)) { st.me.target = p.id; render(); call("vote", {target: p.id}).catch(e => toast(e.message)); }
}
function addChat(m) {
  const box = $("#chat"); const d = document.createElement("div");
  d.className = "msg " + m.ch;
  d.innerHTML = m.sys ? `<i>${esc(m.text)}</i>` : `<b>${m.ch === "mafia" ? "[마피아] " : m.ch === "dead" ? "[망자] " : m.ch === "spec" ? "[관전] " : ""}${esc(m.name)}</b> ${esc(m.text)}`;
  const stick = box.scrollTop + box.clientHeight >= box.scrollHeight - 30;
  box.appendChild(d); if (stick) box.scrollTop = box.scrollHeight;
}
function toast(t) { $("#net").textContent = "⚠ " + t; setTimeout(() => $("#net").textContent = "", 3000); }
setInterval(() => {
  if (!st) return;
  const s = Math.max(0, Math.ceil((deadlineLocal - Date.now()) / 1000));
  $("#timer").textContent = st.phase === "lobby" || st.phase === "end" ? "" : s + "초";
  $("#timer").classList.toggle("hurry", s <= 5 && st.phase !== "lobby" && st.phase !== "end");
}, 250);

// ---------- 연출 ----------
let AC = null;
function ac() { if (!AC) try { AC = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) {} return AC; }
let muted = localStorage.getItem("mf_mute") === "1";
function beep(f, d, type = "sine", vol = 0.15) {
  if (muted) return; const c = ac(); if (!c) return; const o = c.createOscillator(), g = c.createGain();
  o.type = type; o.frequency.value = f; g.gain.setValueAtTime(vol, c.currentTime); g.gain.exponentialRampToValueAtTime(0.001, c.currentTime + d);
  o.connect(g).connect(c.destination); o.start(); o.stop(c.currentTime + d);
}
function noise(d, vol = 0.4) {
  if (muted) return; const c = ac(); if (!c) return; const b = c.createBuffer(1, c.sampleRate * d, c.sampleRate), x = b.getChannelData(0);
  for (let i = 0; i < x.length; i++) x[i] = (Math.random() * 2 - 1) * Math.exp(-i / (c.sampleRate * d / 6));
  const s = c.createBufferSource(), g = c.createGain(); g.gain.value = vol; s.buffer = b; s.connect(g).connect(c.destination); s.start();
}
const BANNER = {night: ["🌙", "밤이 되었습니다"], morning: ["☀️", "아침이 밝았습니다"], day: ["💬", "토론 시간"], vote: ["🗳️", "투표 시간"], defense: ["🎤", "최후의 변론"], jury: ["⚖️", "찬반 투표"], end: ["🏁", "게임 종료"]};
function phaseFx(s, prev) {
  if (!prev) return;
  const b = BANNER[s.phase]; if (!b) return;
  const el = $("#banner"); el.innerHTML = `<div>${b[0]}</div><b>${b[1]}</b>${(s.phase === "morning" || s.phase === "end") && s.ann?.length ? `<p>${s.ann.map(esc).join("<br>")}</p>` : ""}`;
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

// ---------- 이벤트 ----------
window.addEventListener("DOMContentLoaded", () => {
  $("#name").value = localStorage.getItem("mf_name") || "";
  $("#mk").onclick = create;
  $("#jn").onclick = () => join();
  $("#send").onsubmit = e => { e.preventDefault(); const v = $("#msg").value; $("#msg").value = ""; if (v.trim()) call("chat", {text: v}).catch(e => toast(e.message)); };
  $("#bot1").onclick = () => call("bots", {n: 1}).catch(e => toast(e.message));
  $("#start").onclick = () => call("start", {cnt: +$("#cnt").value, fast: $("#fast").checked}).catch(e => toast(e.message));
  $("#again").onclick = () => call("lobby").catch(e => toast(e.message));
  $("#yes").onclick = () => call("jury", {yes: true}).catch(e => toast(e.message));
  $("#no").onclick = () => call("jury", {yes: false}).catch(e => toast(e.message));
  $("#skip").onclick = () => { $("#skip").hidden = true; call("skip").catch(e => toast(e.message)); };
  $("#savewill").onclick = () => call("will", {text: $("#will").value}).then(() => toast("유언 저장됨")).catch(e => toast(e.message));
  $("#leave").onclick = () => { if (confirm("방에서 나갈까요? (게임 중이면 AI가 대신 플레이합니다)")) leave(); };
  $("#copy").onclick = () => { navigator.clipboard?.writeText(location.origin + location.pathname + "#" + st.code); $("#copy").textContent = "복사됨!"; setTimeout(() => $("#copy").textContent = "초대 링크", 1500); };
  $("#mute").textContent = muted ? "🔇" : "🔊";
  $("#mute").onclick = () => { muted = !muted; localStorage.setItem("mf_mute", muted ? "1" : "0"); $("#mute").textContent = muted ? "🔇" : "🔊"; };
  $("#guide").onclick = () => $("#roles").hidden = !$("#roles").hidden;
  $("#roles").onclick = () => $("#roles").hidden = true;
  $("#roles").innerHTML = Object.entries(ROLES).map(([k, r]) => `<div class="ri"><img src="img/${k}.jpg"><div><b>${r.n}</b> <span class="team ${r.team}">${TEAM_NAME[r.team]}</span><p>${r.d}</p></div></div>`).join("");
  document.addEventListener("pointerdown", () => ac()?.resume(), {once: true});
  const code = (location.hash.slice(1) || "").toUpperCase();
  if (code) { $("#room").value = code; if (localStorage.getItem("mf_cred_" + code)) join(code); }
  listRooms(); setInterval(listRooms, 6000);
  loop();
});
