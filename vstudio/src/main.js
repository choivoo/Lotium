import * as THREE from 'three';
import { Avatar } from './vrm.js'; import { LIGHT } from './toon.js'; import { Tracker } from './tracker.js'; import { Solver } from './solver.js';
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)], cv = $('#stage'), video = $('#cam');
const R = new THREE.WebGLRenderer({ canvas: cv, antialias: true, powerPreference: 'high-performance' }); R.outputColorSpace = THREE.SRGBColorSpace;
const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(24, 1, .05, 60), tr = new Tracker(video), so = new Solver(); let av = null, dance = null, moods = null, defModel = false;
// ---------- 설정 저장 ----------
const S = Object.assign({ mirror: true, head: 1, blink: 1, mouth: 1, smooth: .45, body: 1, sway: 1, bg: 'bar', color: '#f3dfe6', frame: 'bust', mood: 'day', arms: false, preview: true, mic: true }, (() => { try { return JSON.parse(localStorage.vstudio || '{}'); } catch { return {}; } })()); const save = () => { try { localStorage.vstudio = JSON.stringify(S); } catch {} };
let toastT; const toast = (m, ms = 3200) => { const t = $('#toast'); t.textContent = m; t.hidden = false; clearTimeout(toastT); if (ms) toastT = setTimeout(() => t.hidden = true, ms); }, hush = () => $('#toast').hidden = true;
// ---------- 화면 구도 ----------
const V = { yaw: 0, pitch: 0, zoom: 1, dy: 0, cx: 0 };
let prMax = 2, slow = 0, slowN = 0;
function frame() {
  const w = innerWidth, h = innerHeight, asp = w / h; cam.aspect = asp; const H = av?.height || 1.6, hy = av?.headY || 1.36; const P = { face: [hy + .09 * H / 1.6, .64], bust: [hy - .13 * H / 1.6, 1.0], full: [H * .52, 1.95] }[S.frame], need = P[1] * H / 1.6 * (asp < .75 ? (S.frame === 'full' ? 1.05 : .75 / asp * .92) : 1) / V.zoom;
  const d = need / 2 / Math.tan(cam.fov * Math.PI / 360), ty = P[0] + V.dy - (h > w && S.frame !== 'full' ? -need * .05 : 0); cam.position.set(Math.sin(V.yaw) * Math.cos(V.pitch) * d, ty + Math.sin(V.pitch) * d, Math.cos(V.yaw) * Math.cos(V.pitch) * d); cam.lookAt(0, ty, 0); cam.updateProjectionMatrix(); cover();
}
function resize() { R.setPixelRatio(Math.min(devicePixelRatio || 1, prMax)); R.setSize(innerWidth, innerHeight, false); frame(); }
addEventListener('resize', resize);
const pts = new Map(); let pinch = 0, moved = 0;
cv.addEventListener('pointerdown', e => { cv.setPointerCapture(e.pointerId); pts.set(e.pointerId, [e.clientX, e.clientY]); moved = 0; });
cv.addEventListener('pointermove', e => { const p = pts.get(e.pointerId); if (!p) return; const dx = e.clientX - p[0], dy = e.clientY - p[1]; moved += Math.abs(dx) + Math.abs(dy); pts.set(e.pointerId, [e.clientX, e.clientY]); if (pts.size === 1) { V.yaw -= dx * .006; V.pitch = Math.min(1.2, Math.max(-.5, V.pitch + dy * .004)); } else { const [a, b] = [...pts.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch) V.zoom = Math.min(5, Math.max(.4, V.zoom * d / pinch)); pinch = d; V.dy = Math.min(1, Math.max(-1, V.dy + dy * .0008 / V.zoom)); } frame(); });
for (const t of ['pointerup', 'pointercancel']) cv.addEventListener(t, e => { pts.delete(e.pointerId); pinch = 0; if (t === 'pointerup' && moved < 6 && document.body.classList.contains('clean')) clean(false); });
cv.addEventListener('wheel', e => { e.preventDefault(); V.zoom = Math.min(5, Math.max(.4, V.zoom * Math.exp(-e.deltaY * .001))); frame(); }, { passive: false }); cv.addEventListener('dblclick', () => { Object.assign(V, { yaw: 0, pitch: 0, zoom: 1, dy: 0 }); frame(); });
// ---------- 배경 ----------
let bgTex = null, userBg = null; const TL = new THREE.TextureLoader();
function cover() { const t = scene.background; if (!t?.isTexture || !t.image) return; const a = innerWidth / innerHeight, b = t.image.width / t.image.height; if (a > b) { t.repeat.set(1, b / a); t.offset.set(0, (1 - b / a) / 2); } else { t.repeat.set(a / b, 1); t.offset.set((1 - a / b) / 2, 0); } }
async function setBg() {
  $$('[data-bg]').forEach(b => b.setAttribute('aria-pressed', b.dataset.bg === S.bg));
  if (S.bg === 'user' && !userBg) S.bg = 'bar'; if (S.bg === 'bar') { bgTex ??= Object.assign(await TL.loadAsync('models/bg_bar.jpg'), { colorSpace: THREE.SRGBColorSpace }); if (S.bg === 'bar') scene.background = bgTex; } else if (S.bg === 'user') scene.background = userBg; else scene.background = new THREE.Color(S.bg === 'green' ? '#00b140' : S.color); cover(); save();
}
async function setMood() {                                                    // 기본 모델 전용: 낮/취한 밤 색감
  $$('[data-mood]').forEach(b => b.setAttribute('aria-pressed', b.dataset.mood === S.mood)); const n = S.mood === 'night'; LIGHT.tint.value.setRGB(...(n ? [.72, .55, .68] : [1, 1, 1])); LIGHT.rim.value.setRGB(...(n ? [.55, .06, .28] : [0, 0, 0])); save();
  if (!av || !defModel) return; if (n && !moods) { const f = async u => { const t = await TL.loadAsync('models/' + u); t.colorSpace = THREE.SRGBColorSpace; t.flipY = false; t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; return t; }; moods = await Promise.all([f('femme_drunk_base.png'), f('femme_drunk_shade.png')]); }
  for (const t of av.toons) { const u = t.toon.uniforms; t.o0 ??= [u.map.value, u.shadeMap.value]; [u.map.value, u.shadeMap.value] = S.mood === 'night' ? moods : t.o0; }
}
// ---------- 모델 ----------
async function load(buf, name, isDef = false) {
  const a = await Avatar.load(buf); if (av) av.dispose(); av = a; so.geo = a.geo; defModel = isDef; scene.add(a.root); a.springs.gain = S.sway; 
  so.apply(a, .016, false); a.update(.016); a.springs.reset(); frame(); await setMood(); $('#mname').textContent = (a.meta.name || name) + ' · ' + a.kind; $('#emos').querySelectorAll('[data-emo]').forEach(b => b.disabled = !a.has(b.dataset.emo)); const miss = ['head', 'neck', 'leftUpperArm'].filter(k => !a.bones[k]); if (miss.length) toast('이 파일에는 사람형 뼈대 정보가 없어 일부만 움직입니다. VRM 파일을 권장합니다.', 6000); return a;
}
async function openFile(f) {
  if (!f) return; if (!/\.(vrm|glb)$/i.test(f.name)) return toast('VRM 또는 GLB 파일만 열 수 있습니다.'); toast('모델을 불러오는 중…', 0);
  try { await load(await f.arrayBuffer(), f.name); hush(); toast(f.name + ' 을 불러왔습니다.'); } catch (e) { console.error(e); toast('이 파일을 열지 못했습니다. 손상되었거나 지원하지 않는 형식입니다.', 6000); }
}
async function loadDefault() { const r = await fetch('models/femme_soule.vrm'); if (!r.ok) throw new Error('HTTP ' + r.status); const n = +r.headers.get('content-length') || 7.6e6, rd = r.body.getReader(), ch = []; let g = 0; for (;;) { const { done, value } = await rd.read(); if (done) break; ch.push(value); g += value.length; $('#bar').style.width = Math.min(100, g / n * 100) + '%'; } await load(await new Blob(ch).arrayBuffer(), 'Femme Soule', true); }
$('#file').onchange = e => { openFile(e.target.files[0]); e.target.value = ''; }; $('#bgfile').onchange = async e => { const f = e.target.files[0]; e.target.value = ''; if (!f) return; const u = URL.createObjectURL(f); try { const t = await TL.loadAsync(u); t.colorSpace = THREE.SRGBColorSpace; userBg = t; S.bg = 'user'; setBg(); } catch { toast('이 이미지를 열지 못했습니다.'); } finally { URL.revokeObjectURL(u); } };
addEventListener('dragover', e => e.preventDefault()); addEventListener('drop', e => { e.preventDefault(); openFile(e.dataTransfer.files[0]); });
// ---------- 카메라 ----------
const camBtn = $('#go'); let busy = false, wake = null;
const camUI = () => { camBtn.textContent = tr.on ? '카메라 끄기' : '카메라 켜기'; camBtn.classList.toggle('on', tr.on); $('#pip').hidden = !(tr.on && S.preview); $('#calib').disabled = !tr.on; };
const why = e => ({ NotAllowedError: '카메라 권한이 막혀 있습니다. 브라우저의 사이트 설정에서 카메라를 허용해 주세요.', NotFoundError: '카메라를 찾지 못했습니다.', NotReadableError: '다른 앱이 카메라를 쓰고 있습니다. 그 앱을 닫고 다시 눌러 주세요.', InsecureContext: '이 브라우저에서는 카메라를 쓸 수 없습니다. 크롬이나 사파리에서 https 주소로 열어 주세요.' }[e.name] || '얼굴 인식을 시작하지 못했습니다. 인터넷 연결을 확인하고 다시 눌러 주세요.');
async function toggleCam() {
  if (busy) return; if (tr.on) { tr.stop(); wake?.release?.(); wake = null; camUI(); return; } busy = true; camBtn.disabled = true;
  try { tr.armsOn = S.arms; await tr.start(m => toast(m, 0)); so.cal = null; hush(); toast('정면을 보고 「정면 맞춤」을 누르면 더 정확해집니다.', 4500); try { wake = await navigator.wakeLock?.request('screen'); } catch {} } catch (e) { console.error(e); toast(why(e), 7000); } finally { busy = false; camBtn.disabled = false; camUI(); }
}
camBtn.onclick = toggleCam; tr.onended = camUI; $('#calib').onclick = () => { so.calibrate(); toast('지금 자세를 정면으로 맞췄습니다.'); };
document.addEventListener('visibilitychange', async () => { if (!document.hidden && tr.on) { video.play().catch(() => {}); try { wake = await navigator.wakeLock?.request('screen'); } catch {} } });
const pip = $('#pip canvas'), pc = pip.getContext('2d');
function drawPip() { const w = pip.width, h = pip.height, vw = video.videoWidth, vh = video.videoHeight; if (!vw) return; const s = Math.max(w / vw, h / vh), ox = (w - vw * s) / 2, oy = (h - vh * s) / 2; pc.save(); if (S.mirror) { pc.translate(w, 0); pc.scale(-1, 1); } pc.drawImage(video, ox, oy, vw * s, vh * s); pc.fillStyle = '#ff7fae'; const dot = (p, r) => { pc.beginPath(); pc.arc(ox + p.x * vw * s, oy + p.y * vh * s, r, 0, 7); pc.fill(); }; tr.res.face?.lm.forEach((p, i) => { if (i % 5 === 0) dot(p, 1); }); pc.fillStyle = '#fff'; if (tr.res.pose) for (const i of [11, 12, 13, 14, 15, 16]) dot(tr.res.pose.s[i], 3); for (const d of tr.res.hands || []) d.s.forEach(p => dot(p, 1.6)); pc.restore(); $('#stat').textContent = tr.res.face ? Math.round(tr.fps) + 'fps' : '얼굴을 찾는 중'; }
// ---------- 메뉴 ----------
const sheet = n => { const o = $(`.sheet[data-s="${n}"]`), was = o && !o.hidden; $$('.sheet').forEach(x => x.hidden = true); $$('[data-open]').forEach(b => b.setAttribute('aria-expanded', !was && b.dataset.open === n)); if (o && !was) o.hidden = false; };
$$('[data-open]').forEach(b => b.onclick = () => sheet(b.dataset.open)); cv.addEventListener('pointerdown', () => sheet(null));
$$('[data-bg]').forEach(b => b.onclick = () => { if (b.dataset.bg === 'user' && !userBg) return $('#bgfile').click(); S.bg = b.dataset.bg; setBg(); }); $('#bgpick').onclick = () => $('#bgfile').click(); $('#bgcolor').oninput = e => { S.color = e.target.value; S.bg = 'color'; setBg(); };
$$('[data-mood]').forEach(b => b.onclick = () => { S.mood = b.dataset.mood; setMood(); }); const fr = () => $$('[data-frame]').forEach(b => b.setAttribute('aria-pressed', b.dataset.frame === S.frame)); $$('[data-frame]').forEach(b => b.onclick = () => { S.frame = b.dataset.frame; Object.assign(V, { yaw: 0, pitch: 0, zoom: 1, dy: 0 }); fr(); frame(); save(); });
const emo = n => { so.emo = so.emo === n ? null : n; $$('[data-emo]').forEach(b => b.setAttribute('aria-pressed', b.dataset.emo === so.emo)); }; $$('[data-emo]').forEach(b => b.onclick = () => emo(b.dataset.emo));
$('#dance').onclick = async e => { const b = e.currentTarget; if (so.dance) so.setDance(null); else { try { dance ??= await (await fetch('models/dance.json')).json(); so.setDance(dance); } catch { toast('춤 데이터를 불러오지 못했습니다.'); } } b.setAttribute('aria-pressed', !!so.dance); };
for (const k of ['head', 'blink', 'mouth', 'smooth', 'body', 'sway']) { const i = $(`#o-${k}`); i.value = S[k]; const f = () => { S[k] = +i.value; if (k === 'sway') { if (av) av.springs.gain = 1.6 - .6 * S.sway; } else so.opt[k] = S[k]; }; i.oninput = () => { f(); save(); }; f(); }
for (const k of ['mirror', 'preview', 'arms', 'mic']) { const i = $(`#o-${k}`); i.checked = S[k]; i.onchange = async () => { S[k] = i.checked; so.opt.mirror = S.mirror; save(); camUI();  if (k === 'arms') { tr.armsOn = S.arms; if (tr.on) { i.disabled = true; try { await tr.arms(S.arms, m => toast(m, 0)); hush(); if (S.arms) toast('어깨와 손이 화면에 들어오게 조금 떨어져 주세요.', 4500); } catch { S.arms = i.checked = tr.armsOn = false; toast('이 기기에서는 팔·손 인식을 켜지 못했습니다.'); } i.disabled = false; } } }; } so.opt.mirror = S.mirror;
const clean = v => { document.body.classList.toggle('clean', v); if (v) { sheet(null); toast('화면을 한 번 누르면 메뉴가 돌아옵니다.', 2200); } }; $('#hide').onclick = () => clean(true);
// ---------- 사진 / 녹화 ----------
async function give(blob, name) { const f = new File([blob], name, { type: blob.type }); if (/iP(hone|ad)|Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1 && navigator.canShare?.({ files: [f] })) { try { await navigator.share({ files: [f] }); return; } catch (e) { if (e.name === 'AbortError') return; } } const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 60000); }
const stamp = () => new Date().toISOString().slice(0, 19).replace(/\D/g, ''); $('#shot').onclick = () => { R.render(scene, cam); cv.toBlob(b => b && give(b, `vstudio_${stamp()}.png`), 'image/png'); };
let rec = null; $('#rec').onclick = async () => {
  if (rec) return rec.stop(); if (!cv.captureStream || !window.MediaRecorder) return toast('이 브라우저는 녹화를 지원하지 않습니다. 기기의 화면 녹화를 써 주세요.', 6000); const st = cv.captureStream(30); let mic = null; if (S.mic) try { mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true } }); mic.getAudioTracks().forEach(t => st.addTrack(t)); } catch { toast('마이크를 쓸 수 없어 소리 없이 녹화합니다.'); }
  const type = ['video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'video/mp4;codecs=avc1.42E01E,opus', 'video/webm;codecs=vp9,opus', 'video/webm', 'video/mp4'].find(t => MediaRecorder.isTypeSupported(t)), ch = [], t0 = performance.now(); rec = new MediaRecorder(st, { mimeType: type, videoBitsPerSecond: 8e6 }); rec.ondataavailable = e => e.data.size && ch.push(e.data); const b = $('#rec'), iv = setInterval(() => { const s = Math.floor((performance.now() - t0) / 1000); b.textContent = `■ ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; }, 250);
  rec.onstop = () => { clearInterval(iv); rec = null; b.textContent = '녹화'; b.classList.remove('live'); mic?.getTracks().forEach(t => t.stop()); st.getTracks().forEach(t => t.stop()); const mt = (type || 'video/webm').split(';')[0]; give(new Blob(ch, { type: mt }), `vstudio_${stamp()}.${mt.includes('mp4') ? 'mp4' : 'webm'}`); }; rec.start(1000); b.classList.add('live');
};
// ---------- 루프 ----------
let last = performance.now(), pn = 0;
function tick(now) {
  requestAnimationFrame(tick); const dt = Math.min(.1, Math.max(.001, (now - last) / 1000)); last = now; if (tr.on) { try { if (tr.poll(now)) { so.feed(tr.res); if (S.preview && !document.body.classList.contains('clean') && pn++ % 2 === 0) drawPip(); } } catch (e) { console.error(e); tr.stop(); camUI(); toast('얼굴 인식이 중단되었습니다. 카메라를 다시 켜 주세요.', 6000); } }
  if (av && !document.hidden) { slow += dt; if (++slowN === 90) { if (slow / 90 > .030 && prMax > 1) { prMax = Math.max(1, Math.min(prMax, devicePixelRatio || 1) - .35); resize(); } slow = slowN = 0; } }   // 느린 기기: 해상도 자동 조절
  if (av) { so.apply(av, dt, tr.on); av.update(dt); } R.render(scene, cam);
}
cv.addEventListener('webglcontextlost', e => { e.preventDefault(); toast('그래픽이 멈췄습니다. 페이지를 새로고침해 주세요.', 0); });
resize(); fr(); camUI(); $('#bgcolor').value = S.color; setBg(); requestAnimationFrame(tick);
loadDefault().then(() => { $('#boot').remove(); }).catch(e => { console.error(e); $('#boot p').textContent = '기본 캐릭터를 불러오지 못했습니다. 새로고침하거나 가지고 있는 파일을 열어 주세요.'; $('#boot').classList.add('fail'); setTimeout(() => $('#boot')?.remove(), 5000); });
window.__vs = { tr, so, V, S, frame, openFile, get av() { return av; } };
// 무료 호스팅 배지가 버튼을 가리지 않도록 메뉴를 배지 위로 올린다
{ const root = document.documentElement, nav = $('nav'), fit = () => { const r = document.getElementById('nl-badge-frame')?.getBoundingClientRect(), on = r && r.height > 4 && r.bottom > innerHeight - 90;
  root.style.setProperty('--badge', (on ? Math.ceil(innerHeight - r.top) : 0) + 'px'); if (nav.offsetHeight) root.style.setProperty('--nav', nav.offsetHeight + 'px'); };
  new MutationObserver(fit).observe(document.body, { childList: true }); new ResizeObserver(fit).observe(nav); addEventListener('resize', fit); setInterval(fit, 1500); fit(); }
