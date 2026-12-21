// @ts-nocheck
// 마피아: 밤의 도시 2.0 — 서버 권한형 게임 서버 (Supabase Edge Function)
// 방 상태는 mafia_rooms.state(JSON)에 저장. 어떤 요청이 오든 먼저 advance()로 시간 경과를 처리한다.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { ROLES, TEAM_NAME, DEAD_TARGET, SELF_ONLY, dealRoles } from "./roles.ts";

const db = createClient(Deno.env.get("SUPABASE_URL"), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"));
const CORS = {"Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS"};
const T = {night: 35, morning: 8, day: 90, vote: 25, defense: 25, jury: 15, result: 6};
const FAST = {night: 8, morning: 3, day: 12, vote: 6, defense: 5, jury: 5, result: 3};
const BOT_NAMES = ["김철수", "이영희", "박민수", "최지우", "정하늘", "강도윤", "윤서아", "임태양", "한별", "오세린", "서지호", "문가람", "신바람", "류하진", "배수빈", "조은솔", "홍길동", "안다온", "남궁별", "황보리"];
const AFK_MS = 45000;

const rid = (n = 8) => Array.from(crypto.getRandomValues(new Uint8Array(n)), b => "abcdefghijkmnpqrstuvwxyz23456789"[b % 32]).join("");
const rnd = a => a[Math.floor(Math.random() * a.length)];
const now = () => Date.now();

// ================= 게임 로직 (S = 방 상태, out = 보낼 메시지) =================
function G(S) {
  const out = [];
  const hp = id => S.players.find(p => p.id === id);
  const aliveP = () => S.players.filter(p => p.alive);
  const isM = p => ROLES[p.role].team === "mafia";
  const ai = p => p.bot || p.afk;
  const sus = id => S.sus[id] || 0;
  const addSus = (id, v) => { S.sus[id] = sus(id) + v; };
  const dur = k => (S.fast ? FAST : T)[k];
  const sys = (text, to = null) => out.push({ch: "sys", sys: true, text, to_ids: to, name: ""});
  const note = (id, text) => { const p = hp(id); if (p) { p.notes.push(`${S.day}일차 · ${text}`); } };
  const log = text => S.log.push(`[${S.day}일차 ${PH[S.phase] || ""}] ${text}`);
  const mafiaChatIds = () => S.players.filter(p => p.role && isM(p) && (p.role !== "spy" || p.contact)).map(p => p.id);
  const sched = (ms, k, id, extra = {}) => S.botq.push({at: now() + ms, k, id, ...extra});
  const others = b => aliveP().filter(p => p.id !== b.id);
  const topSus = pool => pool.slice().sort((x, y) => sus(y.id) - sus(x.id) || Math.random() - 0.5)[0];

  function chat(p, text) {
    text = String(text || "").slice(0, 200).trim(); if (!text) return;
    if (p.spectator) return out.push({ch: "spec", name: p.name + "(관전)", text, to_ids: S.spectators.map(s => s.id).concat(S.players.filter(x => !x.alive).map(x => x.id))});
    const deadIds = S.players.filter(x => !x.alive || x.role === "medium").map(x => x.id).concat(S.spectators.map(s => s.id));
    if (S.phase !== "lobby" && S.phase !== "end" && !p.alive) return out.push({ch: "dead", name: p.name, text, to_ids: deadIds});
    if (S.phase === "night") { const mc = mafiaChatIds(); if (mc.includes(p.id)) out.push({ch: "mafia", name: p.name, text, to_ids: mc}); return; }
    if (S.muted.includes(p.id) && S.phase !== "lobby" && S.phase !== "end") return;
    if (S.phase === "defense" && p.id !== S.accused) return;
    out.push({ch: "day", name: p.name, text, to_ids: null});
    if (!p.bot && S.phase !== "lobby") learn(p, text);
  }
  function learn(p, text) {
    for (const q of S.players) {
      if (q.id === p.id || !text.includes(q.name)) continue;
      if (/마피아|수상|범인/.test(text)) addSus(q.id, /경찰/.test(text) ? 4 : 1);
      if (/시민 확인|아니에요|믿어/.test(text)) addSus(q.id, -1);
    }
    if (/저.*경찰/.test(text)) S.claims[p.id] = "police";
  }
  function setPhase(ph) { S.phase = ph; S.deadline = now() + (dur(ph) || 0) * 1000; }
  function addBots(k) {
    for (let i = 0; i < k && S.players.length < 20; i++) {
      const used = new Set(S.players.map(p => p.name)); const nm = BOT_NAMES.find(n => !used.has(n)) || "봇" + rid(3);
      S.players.push(newPlayer("bot_" + rid(6), nm, true));
    }
  }
  function start(want) {
    want = Math.max(5, Math.min(20, +want || 7));
    S.players = S.players.filter(p => p.bot || now() - p.seen < AFK_MS);
    if (S.players.length < want) { addBots(want - S.players.length); sys(`AI 플레이어가 합류해 ${S.players.length}명이 되었습니다.`); }
    const roles = dealRoles(S.players.length);
    S.players.forEach((p, i) => Object.assign(p, {role: roles[i], alive: true, afk: false, vest: 2, soldierUsed: false, usedOnce: false, contact: false, scooped: false, know: {}, notes: [], will: p.will || ""}));
    Object.assign(S, {day: 0, winner: "", winners: [], sus: {}, claims: {}, bombs: {}, log: [], ann: [], botq: []});
    sys("게임이 시작되었습니다! 각자 직업을 확인하세요.");
    for (const p of S.players) if (p.role !== "spy" && isM(p)) note(p.id, "마피아 동료: " + (mafiaChatIds().filter(i => i !== p.id).map(i => hp(i).name).join(", ") || "없음"));
    toNight();
  }
  function toNight() {
    S.day += 1; S.actions = {}; S.ann = []; S.accused = null; S.voteBlock = []; S.muted = [];
    sys(`🌙 ${S.day}번째 밤이 되었습니다. 능력이 있는 사람은 대상을 고르세요.`);
    setPhase("night");
    for (const b of aliveP().filter(ai)) sched(2000 + Math.random() * dur("night") * 500, "night", b.id);
  }
  function act(p, target) {
    if (S.phase !== "night" || !p.alive) return;
    const a = ROLES[p.role].act; if (!a) return;
    const t = hp(target); if (!t) return;
    if ((ROLES[p.role].once) && p.usedOnce) return;
    if (DEAD_TARGET.has(a) ? t.alive : !t.alive) return;
    if (SELF_ONLY.has(a) && t.id !== p.id) return;
    S.actions[p.id] = target;
    if (p.role === "mafia" || (isM(p) && !S.players.some(x => x.alive && x.role === "mafia") && mafiaChatIds().includes(p.id))) sys(`${p.name}: ${t.name} 지목`, mafiaChatIds());
  }
  function kill(p, why) {
    p.alive = false; p.deathDay = S.day; p.why = why;
    if (p.will) S.wills.push(`📜 ${p.name}의 유언: "${p.will}"`);
    if (p.role === "mafia" && !S.players.some(x => x.alive && x.role === "mafia")) {
      const heir = S.players.find(x => x.alive && isM(x) && (x.role !== "spy" || x.contact));
      if (heir) { heir.role = "mafia"; note(heir.id, "마지막 마피아의 뜻을 이어받아 당신이 마피아가 되었습니다."); }
    }
  }
  function resolveNight() {
    const A = S.actions, ann = [], deaths = [];
    S.wills = [];
    const actors = aliveP().filter(p => A[p.id] && ROLES[p.role].act);
    const blocked = new Set(), nextVB = new Set(), muted = new Set();
    for (const p of actors) if (p.role === "madam") { blocked.add(A[p.id]); nextVB.add(A[p.id]); }
    const ok = p => !blocked.has(p.id) || p.role === "madam";
    const by = role => actors.filter(p => p.role === role && ok(p));
    for (const p of by("thug")) nextVB.add(A[p.id]);
    for (const p of by("blackmailer")) muted.add(A[p.id]);
    const heals = new Set(by("doctor").map(p => A[p.id]));
    const guards = {}; for (const p of by("bodyguard")) if (A[p.id] !== p.id) guards[A[p.id]] = p;
    const vests = new Set(); for (const p of by("survivor")) if (p.vest > 0) { p.vest--; vests.add(p.id); note(p.id, `방탄조끼 착용 (남은 조끼 ${p.vest})`); }
    const killers = S.players.some(x => x.alive && x.role === "mafia") ? by("mafia") : actors.filter(p => isM(p) && ok(p) && mafiaChatIds().includes(p.id));
    const mv = {}; for (const p of killers) mv[A[p.id]] = (mv[A[p.id]] || 0) + 1;
    const mt = Object.entries(mv).sort((a, b) => b[1] - a[1] || Math.random() - 0.5)[0];
    const attacks = []; if (mt) attacks.push({t: mt[0], by: "mafia"});
    for (const p of by("killer")) attacks.push({t: A[p.id], by: "killer"});
    for (const at of attacks) {
      const t = hp(at.t); if (!t || !t.alive) continue;
      if (t.role === "killer") continue;
      const g = guards[t.id];
      if (g && g.alive) { kill(g, "경호 중 사망"); deaths.push(g); ann.push(`🛡️ 경호원 ${g.name} 님이 ${t.name} 님을 지키다 목숨을 잃었습니다.`); continue; }
      if (heals.has(t.id)) { ann.push(`💉 의사가 습격당한 ${t.name} 님을 살려냈습니다!`); continue; }
      if (vests.has(t.id)) { ann.push(`🦺 ${t.name} 님이 방탄조끼 덕분에 살아남았습니다!`); continue; }
      if (at.by === "mafia" && t.role === "soldier" && !t.soldierUsed) { t.soldierUsed = true; ann.push(`🎖️ 군인 ${t.name} 님이 마피아의 습격을 버텨냈습니다!`); continue; }
      kill(t, at.by === "killer" ? "연쇄살인마" : "마피아 습격"); deaths.push(t);
      ann.push(at.by === "killer" ? `🔪 ${t.name} 님이 연쇄살인마에게 살해당했습니다. (직업: ${ROLES[t.role].n})` : `💀 ${t.name} 님이 마피아의 습격으로 사망했습니다. (직업: ${ROLES[t.role].n})`);
    }
    for (const p of by("priest")) {
      const t = hp(A[p.id]); if (p.usedOnce || !t || t.alive) continue;
      p.usedOnce = true; t.alive = true; ann.push(`✝️ 성직자의 기도로 ${t.name} 님이 부활했습니다!`);
    }
    for (const p of by("police")) {
      const t = hp(A[p.id]); const m = isM(t);
      p.know[t.id] = m; note(p.id, `조사: ${t.name} 님은 마피아 팀${m ? "입니다!" : "이 아닙니다."}`);
    }
    for (const p of by("spy")) {
      const t = hp(A[p.id]); note(p.id, `염탐: ${t.name} 님의 직업은 ${ROLES[t.role].n}입니다.`);
      if (isM(t) && !p.contact) {
        p.contact = true;
        for (const id of mafiaChatIds()) note(id, `🤝 스파이 ${p.name} 님이 마피아와 접선했습니다.`);
      }
    }
    for (const p of by("medium")) { const t = hp(A[p.id]); if (t && !t.alive) note(p.id, `교령: ${t.name} 님의 직업은 ${ROLES[t.role].n}였습니다.`); }
    for (const p of by("detective")) { const t = hp(A[p.id]); const w = A[t.id] && actors.includes(t) ? hp(A[t.id]) : null; note(p.id, w ? `미행: ${t.name} 님은 밤에 ${w.name} 님에게 갔습니다.` : `미행: ${t.name} 님은 밤에 아무 데도 가지 않았습니다.`); }
    for (const p of by("reporter")) {
      const t = hp(A[p.id]); if (p.usedOnce || !t) continue; p.usedOnce = true;
      t.scooped = true; addSus(t.id, isM(t) ? 10 : t.role === "jester" ? -20 : -4);
      ann.push(`📰 특종! ${t.name} 님의 직업은 '${ROLES[t.role].n}'(이)라고 합니다!`);
    }
    for (const p of by("terrorist")) S.bombs[p.id] = A[p.id];
    for (const p of actors) if (blocked.has(p.id) && p.role !== "madam") note(p.id, "마담의 유혹에 빠져 능력을 쓰지 못했습니다.");
    if (!deaths.length) ann.unshift("🌅 밤사이 아무도 죽지 않았습니다.");
    S.voteBlock = [...nextVB]; S.muted = [...muted];
    for (const id of S.muted) note(id, "협박을 받았다. 오늘은 말을 할 수 없다…");
    for (const id of S.voteBlock) note(id, "오늘은 투표를 할 수 없다.");
    S.ann = ann.concat(S.wills);
    for (const a of S.ann) { sys(a); log(a); }
    if (checkWin()) return;
    setPhase("morning");
  }
  const tally = () => {
    const c = {};
    for (const [v, t] of Object.entries(S.votes)) { const p = hp(v); if (!p || !p.alive || !hp(t)?.alive) continue; c[t] = (c[t] || 0) + (p.role === "politician" ? 2 : 1); }
    return c;
  };
  function endVote() {
    const c = Object.entries(tally()).sort((a, b) => b[1] - a[1]);
    if (!c.length || (c[1] && c[1][1] === c[0][1])) { sys("투표가 동률이거나 없어서 아무도 지목되지 않았습니다."); S.ann = ["투표 무산"]; return setPhase("result"); }
    S.accused = c[0][0]; addSus(S.accused, 1);
    sys(`🎤 ${hp(S.accused).name} 님이 최다 득표(${c[0][1]}표)로 지목되었습니다. 최후의 변론을 하세요.`);
    log(`${hp(S.accused).name} 지목 (${c[0][1]}표)`);
    setPhase("defense");
    const a = hp(S.accused); if (ai(a)) sched(1500 + Math.random() * 2000, "defense", a.id);
  }
  function endJury() {
    const a = hp(S.accused); let yes = 0, no = 0;
    for (const p of aliveP()) { if (p.id === a.id) continue; const w = p.role === "judge" ? 3 : 1; if (S.jury[p.id] === true) yes += w; else if (S.jury[p.id] === false) no += w; }
    const ann = [`찬성 ${yes} · 반대 ${no}`];
    if (yes > no) {
      if (a.role === "politician") ann.push(`🎩 ${a.name} 님은 정치인이라 처형되지 않았습니다!`);
      else {
        if (!isM(a)) for (const [id, r] of Object.entries(S.claims)) if (r === "police" && hp(id)?.alive) addSus(id, 3);
        S.wills = [];
        kill(a, "처형"); ann.push(`⚰️ ${a.name} 님이 처형되었습니다. (직업: ${ROLES[a.role].n})`);
        ann.push(...S.wills);
        if (a.role === "jester") { S.ann = ann; ann.forEach(x => { sys(x); log(x); }); return endGame(`🃏 광대 ${a.name} 님의 승리! 처형당하는 것이 목적이었습니다.`, [a]); }
        if (a.role === "terrorist" && S.bombs[a.id] && hp(S.bombs[a.id])?.alive) { const b = hp(S.bombs[a.id]); kill(b, "폭사"); ann.push(`💥 테러리스트가 ${b.name} 님과 함께 폭사했습니다! (직업: ${ROLES[b.role].n})`); }
      }
    } else ann.push(`${a.name} 님은 살아남았습니다.`);
    S.ann = ann; ann.forEach(x => { sys(x); log(x); });
    S.accused = null;
    if (!checkWin()) setPhase("result");
  }
  function checkWin() {
    const al = aliveP(); const m = al.filter(isM).length;
    const k = al.some(p => p.role === "killer"); const rest = al.length - m;
    const surv = al.filter(p => p.role === "survivor");
    if (k && al.length <= 2 && m === 0) return endGame("🔪 연쇄살인마의 승리!", al.filter(p => p.role === "killer").concat(surv)), true;
    if (!al.length) return endGame("모두 죽었습니다. 승자 없음.", []), true;
    if (m === 0 && !k) return endGame("🎉 시민 팀의 승리! 마피아를 모두 찾아냈습니다.", S.players.filter(p => ROLES[p.role].team === "citizen").concat(surv)), true;
    if (!k && m >= rest) return endGame("🩸 마피아 팀의 승리! 마을은 마피아의 손에 넘어갔습니다.", S.players.filter(isM).concat(surv)), true;
    return false;
  }
  function endGame(text, winners) {
    S.winner = text; S.winners = winners.map(p => p.id);
    sys("🏁 " + text + (winners.length ? " 승자: " + winners.map(p => p.name).join(", ") : ""));
    log(text);
    S.phase = "end"; S.deadline = 0; S.botq = [];
  }
  function toLobby() {
    S.players = S.players.filter(p => !p.bot && now() - p.seen < AFK_MS).map(p => newPlayer(p.id, p.name, false, p.token, p.seen));
    Object.assign(S, {phase: "lobby", day: 0, ann: [], winner: "", winners: [], botq: [], log: []});
    sys("대기실로 돌아왔습니다.");
  }

  // ---------- AI ----------
  function botNight(b) {
    if (S.phase !== "night" || !b.alive) return;
    const a = ROLES[b.role].act; if (!a || (ROLES[b.role].once && b.usedOnce)) return;
    const claimed = role => aliveP().filter(p => S.claims[p.id] === role);
    const human1 = arr => S.day === 1 && arr.some(p => p.bot) ? arr.filter(p => p.bot) : arr;
    const non = human1(others(b).filter(p => !isM(p)));
    let t = null;
    const leaderless = isM(b) && a !== "spy" && !S.players.some(x => x.alive && x.role === "mafia") && mafiaChatIds().includes(b.id);
    if (a === "kill" || leaderless) {
      const mate = S.players.find(x => x.alive && x.role === "mafia" && x.id !== b.id && S.actions[x.id]);
      const pol = claimed("police").find(p => !isM(p));
      t = mate ? hp(S.actions[mate.id]) : pol || claimed("doctor").find(p => !isM(p)) || non.slice().sort((x, y) => sus(x.id) - sus(y.id))[0];
    } else if (a === "kill2") t = rnd(human1(others(b)));
    else if (a === "investigate") { const un = others(b).filter(p => !(p.id in b.know)); t = topSus(un.length ? un : others(b)); }
    else if (a === "heal" || a === "guard") { const pol = claimed("police").filter(p => !isM(p) || isM(b)); t = pol[0] || (a === "heal" && Math.random() < 0.4 ? b : rnd(others(b))); }
    else if (a === "vest") t = Math.random() < 0.45 ? b : null;
    else if (DEAD_TARGET.has(a)) { const d = S.players.filter(p => !p.alive); t = a === "revive" ? (d.find(p => !isM(p) && S.claims[p.id]) || (S.day > 2 ? rnd(d) : null)) : rnd(d); }
    else if (a === "seduce" || a === "silence") t = claimed("police")[0] || rnd(non);
    else if (a === "scoop") t = S.day >= 2 ? topSus(others(b)) : null;
    else t = topSus(others(b));
    if (t) act(b, t.id);
  }
  const IDLE = ["어젯밤 수상한 움직임 본 사람 있나요?", "조용한 사람이 제일 수상해요", "정보부터 모아봐요", "경찰분 있으면 결과 공유해 주세요", "음… 아직 감이 안 오네요", "오늘은 신중하게 투표합시다", "능력자분들 너무 빨리 밝히지는 마세요"];
  function botDayLines(b) {
    const L = [];
    if (b.role === "police") {
      const f = Object.entries(b.know).find(([id, m]) => m && hp(id)?.alive);
      if (f) L.push(() => { S.claims[b.id] = "police"; addSus(f[0], 6); return `저 경찰입니다. ${hp(f[0]).name} 님 조사 결과 마피아입니다! 오늘 꼭 잡아야 해요.`; });
      else if (S.day >= 3) { const c = Object.entries(b.know).find(([i, m]) => !m && hp(i)?.alive); if (c) L.push(() => { S.claims[b.id] = "police"; addSus(c[0], -4); return `경찰입니다. ${hp(c[0]).name} 님은 시민 확인했어요.`; }); }
    }
    if (isM(b) && S.day >= 2 && b.fakeDay !== S.day && Math.random() < 0.3 && !Object.values(S.claims).includes("police")) {
      b.fakeDay = S.day;
      const v = topSus(others(b).filter(p => !isM(p)));
      if (v) L.push(() => { S.claims[b.id] = "police"; addSus(v.id, 4); return `사실 제가 경찰이에요. ${v.name} 님 마피아로 나왔습니다.`; });
    }
    if (S.ann.some(a => /사망|살해/.test(a)) && Math.random() < 0.3) L.push(() => rnd(["안타깝네요… 마피아가 빠르네요", "능력자가 죽었으면 큰일인데", "다음은 누구 차례일지 무섭네요"]));
    const top = topSus(others(b).filter(p => !isM(b) || !isM(p)));
    if (top && sus(top.id) > 0 && Math.random() < 0.6) L.push(() => { addSus(top.id, 1); return rnd([`${top.name} 님이 제일 수상해요`, `${top.name} 님 해명 좀 해주세요`, `저는 ${top.name} 님한테 투표할게요`]); });
    if (b.role === "jester" && Math.random() < 0.6) L.push(() => { addSus(b.id, 1); return rnd(["전 아무 말도 안 할래요", "흠… 누가 죽든 상관없어요"]); });
    if (Math.random() < 0.4) L.push(() => rnd(IDLE));
    return L;
  }
  function botVote(b) {
    if (S.phase !== "vote" || !b.alive || S.voteBlock.includes(b.id)) return;
    const pool = others(b); let t;
    if (isM(b)) t = topSus(pool.filter(p => !isM(p)));
    else { const k = Object.entries(b.know || {}).find(([id, m]) => m && hp(id)?.alive); t = k ? hp(k[0]) : topSus(pool.filter(p => !(b.know && b.know[p.id] === false) && !(p.scooped && p.role === "jester"))); }
    if (!t || (sus(t.id) <= 0 && Math.random() < 0.35)) { const c = Object.entries(tally()).sort((x, y) => y[1] - x[1])[0]; if (c && c[0] !== b.id) t = hp(c[0]); }
    if (!t) t = rnd(pool);
    if (t) S.votes[b.id] = t.id;
  }
  function botDefense(a) {
    let line;
    if (ROLES[a.role].team === "citizen" && a.role !== "citizen" && Math.random() < 0.7) { S.claims[a.id] = a.role; addSus(a.id, -3); line = `저 ${ROLES[a.role].n}입니다! 저 죽이면 시민 팀 손해예요.`; }
    else if (a.role === "jester") line = rnd(["글쎄요… 제가 뭘 했는지 맞혀 보세요.", "저 처형하면 후회하실 텐데요? 후후"]);
    else if (isM(a) || a.role === "killer") { line = `저 ${rnd(["시민", "군인", "의사"])}이에요. 마피아 아니라고요!`; addSus(a.id, -1); }
    else line = rnd(["저 시민이에요, 진짜 억울합니다!", "저 아니에요… 다른 사람 보세요."]);
    chat(a, line);
  }
  function botJury(b) {
    if (S.phase !== "jury" || !b.alive) return;
    const acc = hp(S.accused); let yes;
    if (acc.scooped && acc.role === "jester") yes = false;
    else if (isM(b)) yes = !isM(acc);
    else if (b.know && acc.id in b.know) yes = b.know[acc.id];
    else yes = sus(acc.id) >= 2 ? Math.random() < 0.85 : sus(acc.id) <= -2 ? Math.random() < 0.15 : Math.random() < 0.5;
    S.jury[b.id] = yes;
  }

  // ---------- 시간 진행 ----------
  function advance() {
    // 오래 안 보이는 사람: 로비에선 퇴장, 게임 중엔 AI가 대행
    for (const p of S.players) if (!p.bot) {
      const gone = now() - p.seen > AFK_MS;
      if (gone && !p.afk && S.phase !== "lobby") { p.afk = true; if (p.alive && S.phase !== "end") sys(`${p.name} 님의 연결이 끊겨 AI가 대신 플레이합니다.`); }
      if (!gone && p.afk) { p.afk = false; if (S.phase !== "end") sys(`${p.name} 님이 돌아왔습니다.`); }
    }
    if (S.phase === "lobby") {
      const before = S.players.length;
      S.players = S.players.filter(p => p.bot || now() - p.seen < AFK_MS);
      if (S.players.length < before) sys("연결이 끊긴 참가자가 퇴장했습니다.");
    }
    const humans = S.players.filter(p => !p.bot && !p.afk);
    const own = hp(S.owner);
    if (!own || own.afk) { const nxt = humans[0]; if (nxt && nxt.id !== S.owner) { S.owner = nxt.id; sys(`👑 방장이 ${nxt.name} 님으로 바뀌었습니다.`); } }
    for (let guard = 0; guard < 40; guard++) {
      S.botq.sort((a, b) => a.at - b.at);
      const q = S.botq[0];
      const tPhase = S.phase !== "lobby" && S.phase !== "end" ? S.deadline : Infinity;
      if (q && q.at <= now() && q.at <= tPhase) {
        S.botq.shift(); const b = hp(q.id); if (!b) continue;
        if (q.k === "night") botNight(b);
        else if (q.k === "line") { if (S.phase === "day" && b.alive && !S.muted.includes(b.id)) { const L = botDayLines(b); if (L.length) chat(b, L[Math.min(q.i, L.length - 1)]()); } }
        else if (q.k === "vote") botVote(b);
        else if (q.k === "jury") botJury(b);
        else if (q.k === "defense" && S.phase === "defense") botDefense(b);
        continue;
      }
      if (tPhase <= now()) { transition(); continue; }
      break;
    }
  }
  function transition() {
    S.botq = [];
    const ph = S.phase;
    if (ph === "night") return resolveNight();
    if (ph === "morning") {
      S.skip = []; sys("☀️ 토론을 시작하세요."); setPhase("day");
      for (const b of aliveP().filter(ai)) { const n = Math.min(3, botDayLines(b).length); for (let i = 0; i < n; i++) sched(2000 + i * 7000 + Math.random() * dur("day") * 400, "line", b.id, {i}); }
      return;
    }
    if (ph === "day") { S.votes = {}; sys("🗳️ 투표 시간입니다. 처형할 사람을 고르세요."); setPhase("vote"); for (const b of aliveP().filter(ai)) sched(1500 + Math.random() * dur("vote") * 600, "vote", b.id); return; }
    if (ph === "vote") return endVote();
    if (ph === "defense") { S.jury = {}; sys("⚖️ 찬반 투표를 진행합니다."); setPhase("jury"); for (const b of aliveP().filter(ai)) if (b.id !== S.accused) sched(1000 + Math.random() * dur("jury") * 500, "jury", b.id); return; }
    if (ph === "jury") return endJury();
    if (ph === "result") { if (!checkWin()) toNight(); return; }
  }

  // ---------- 요청 처리 ----------
  function handle(p, op, a) {
    if (op === "chat") return chat(p, a.text);
    if (op === "will" && !p.spectator) { p.will = String(a.text || "").slice(0, 120); return; }
    if (p.spectator) return;
    const owner = p.id === S.owner;
    if (op === "start" && owner && S.phase === "lobby") { S.fast = !!a.fast; S.cnt = a.cnt; return start(a.cnt); }
    if (op === "bots" && owner && S.phase === "lobby") { addBots(+a.n || 1); return; }
    if (op === "kick" && owner && S.phase === "lobby") { S.players = S.players.filter(x => x.id !== a.target || x.id === p.id); return; }
    if (op === "lobby" && owner && S.phase === "end") return toLobby();
    if (op === "settings" && owner && S.phase === "lobby") { if (a.title) S.title = String(a.title).slice(0, 30); if ("pub" in a) S.pub = !!a.pub; return; }
    if (!p.alive) return;
    if (op === "act") return act(p, a.target);
    if (op === "vote" && S.phase === "vote" && !S.voteBlock.includes(p.id) && hp(a.target)?.alive) { S.votes[p.id] = a.target; return; }
    if (op === "jury" && S.phase === "jury" && p.id !== S.accused) { S.jury[p.id] = !!a.yes; return; }
    if (op === "skip" && S.phase === "day") {
      if (!S.skip.includes(p.id)) S.skip.push(p.id);
      const hs = aliveP().filter(x => !ai(x));
      sys(`${p.name} 님이 토론 종료에 찬성했습니다. (${hs.filter(x => S.skip.includes(x.id)).length}/${hs.length})`);
      if (hs.every(x => S.skip.includes(x.id))) S.deadline = now();
    }
  }

  // ---------- 클라이언트에 보낼 화면 정보 ----------
  function view(pid) {
    const p = hp(pid) || S.spectators.find(s => s.id === pid);
    const end = S.phase === "end";
    const mates = p && p.role && isM(p) && (p.role !== "spy" || p.contact) ? mafiaChatIds() : [];
    return {
      code: S.code, title: S.title, pub: S.pub, owner: S.owner, phase: S.phase, day: S.day, left: Math.max(0, S.deadline - now()),
      ann: S.ann, accused: S.accused, voteBlock: S.voteBlock, muted: S.muted, winner: S.winner, winners: S.winners, fast: S.fast,
      votes: S.phase === "vote" ? tally() : null, spectators: S.spectators.length, skip: S.skip.length,
      log: end ? S.log : null,
      players: S.players.map(x => ({id: x.id, name: x.name, bot: x.bot, afk: !!x.afk, alive: x.alive,
        role: (!x.alive || end || x.scooped || x.id === pid) ? x.role : null,
        mate: mates.includes(x.id) && x.id !== pid, voted: S.phase === "vote" && !!S.votes[x.id], will: !x.alive ? x.will : ""})),
      me: p ? {id: p.id, spectator: !!p.spectator, role: p.role || null, notes: (p.notes || []).slice(-12), usedOnce: !!p.usedOnce,
        target: S.phase === "night" ? S.actions?.[p.id] || null : S.phase === "vote" ? S.votes?.[p.id] || null : null,
        juried: S.phase === "jury" && !!S.jury && p.id in S.jury, will: p.will || "", vest: p.vest} : null,
    };
  }
  return {S, out, advance, handle, view, hp};
}

function newPlayer(id, name, bot, token = null, seen = now()) {
  return {id, name, bot, token: token || rid(16), seen, alive: true, role: null, notes: [], know: {}, will: ""};
}
const PH = {lobby: "대기실", night: "밤", morning: "아침", day: "낮", vote: "투표", defense: "변론", jury: "찬반", result: "결과", end: "종료"};

// ================= DB =================
async function loadRoom(code) {
  const {data} = await db.from("mafia_rooms").select("state,version").eq("code", code).maybeSingle();
  return data;
}
async function saveRoom(code, S, version, out) {
  const humans = S.players.filter(p => !p.bot && !p.afk).length;
  const {data, error} = await db.from("mafia_rooms").update({state: S, version: version + 1, phase: S.phase, humans, title: S.title, is_public: S.pub, updated_at: new Date().toISOString()})
    .eq("code", code).eq("version", version).select("code");
  if (error) throw error;
  if (!data || !data.length) return false;
  if (out.length) await db.from("mafia_msgs").insert(out.map(m => ({room: code, ...m})));
  return true;
}
async function msgsFor(code, pid, since) {
  let q = db.from("mafia_msgs").select("id,ch,name,text,sys,created_at").eq("room", code).gt("id", since || 0).order("id", {ascending: true}).limit(150);
  q = pid ? q.or(`to_ids.is.null,to_ids.cs.{${pid}}`) : q.is("to_ids", null);
  const {data} = await q; return data || [];
}

// ================= HTTP =================
Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response("ok", {headers: CORS});
  const J = (o, s = 200) => new Response(JSON.stringify(o), {status: s, headers: {...CORS, "Content-Type": "application/json"}});
  try {
    const a = await req.json();
    const op = a.op;
    if (op === "list") {
      const since = new Date(now() - 10 * 60000).toISOString();
      const {data} = await db.from("mafia_rooms").select("code,title,phase,humans,updated_at").eq("is_public", true).gt("updated_at", since).gt("humans", 0).order("updated_at", {ascending: false}).limit(30);
      return J({rooms: data || []});
    }
    if (op === "create") {
      const code = rid(5).toUpperCase();
      const pid = "p_" + rid(8);
      const name = String(a.name || "손님").slice(0, 10);
      const S = {code, title: String(a.title || `${name}의 방`).slice(0, 30), pub: a.pub !== false, owner: pid, phase: "lobby", day: 0, deadline: 0,
        players: [newPlayer(pid, name, false)], spectators: [], actions: {}, votes: {}, jury: {}, accused: null, voteBlock: [], muted: [],
        ann: [], winner: "", winners: [], bombs: {}, sus: {}, claims: {}, skip: [], botq: [], log: [], wills: []};
      const {error} = await db.from("mafia_rooms").insert({code, state: S, version: 0, title: S.title, is_public: S.pub, humans: 1});
      if (error) throw error;
      await db.from("mafia_msgs").insert({room: code, ch: "sys", sys: true, text: `${name} 님이 방을 만들었습니다.`});
      return J({code, pid, token: S.players[0].token});
    }
    const code = String(a.code || "").toUpperCase();
    for (let attempt = 0; attempt < 6; attempt++) {
      const row = await loadRoom(code);
      if (!row) return J({error: "방을 찾을 수 없습니다."}, 404);
      const g = G(row.state); const S = g.S;
      S.spectators = S.spectators || [];
      let creds = null;
      let me = S.players.find(p => p.id === a.pid && p.token === a.token) || S.spectators.find(p => p.id === a.pid && p.token === a.token);
      if (op === "join" && !me) {
        const name = String(a.name || "손님").slice(0, 10);
        if (S.phase === "lobby" && S.players.length < 20) { me = newPlayer("p_" + rid(8), name, false); S.players.push(me); g.out.push({ch: "sys", sys: true, text: `${name} 님이 입장했습니다.`, to_ids: null, name: ""}); }
        else { me = {id: "s_" + rid(8), name, token: rid(16), spectator: true, seen: now()}; S.spectators.push(me); g.out.push({ch: "sys", sys: true, text: `${name} 님이 관전을 시작했습니다.`, to_ids: null, name: ""}); }
      }
      if (!me) return J({error: "인증 실패. 다시 입장하세요."}, 403);
      if (op === "join") { creds = {pid: me.id, token: me.token}; me.left = false; }
      if (me.left) return J({error: "나간 방입니다."}, 403);   // 나간 뒤 늦게 도착한 요청 무시
      me.seen = now();
      if (op === "leave") {
        if (S.phase === "lobby" || me.spectator) { S.players = S.players.filter(p => p.id !== me.id); S.spectators = S.spectators.filter(p => p.id !== me.id); g.out.push({ch: "sys", sys: true, text: `${me.name} 님이 나갔습니다.`, to_ids: null, name: ""}); }
        else { me.seen = 0; me.left = true; }
      }
      S.spectators = S.spectators.filter(s => now() - s.seen < AFK_MS);
      g.advance();
      if (!["join", "sync", "leave"].includes(op)) { g.handle(me, op, a); g.advance(); }
      if (!(await saveRoom(code, S, row.version, g.out))) continue;
      return J({...creds, state: g.view(me.id), msgs: await msgsFor(code, me.id, a.since)});
    }
    return J({error: "서버가 바쁩니다. 다시 시도하세요."}, 409);
  } catch (e) {
    return J({error: String(e?.message || e)}, 500);
  }
});
