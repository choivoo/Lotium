// 카메라 추적: 기기 안에서만 처리하며 영상은 어디로도 전송하지 않는다.
import { FilesetResolver, FaceLandmarker, PoseLandmarker, HandLandmarker } from '@mediapipe/tasks-vision';
export class Tracker {
  constructor(video) { this.video = video; this.on = false; this.armsOn = false; this.res = {}; this.lastT = -1; this.fps = 0; this.n = 0; this.error = null; }
  async _make(C, file, opt) {
    this.fs ??= await FilesetResolver.forVisionTasks(new URL('mp', location.href).href);
    let err; for (const delegate of ['GPU', 'CPU']) try { return await C.createFromOptions(this.fs, { baseOptions: { modelAssetPath: new URL('mp/' + file, location.href).href, delegate }, runningMode: 'VIDEO', ...opt }); } catch (e) { err = e; console.warn(file, delegate, e); }
    throw err;
  }
  async start(onStep = () => {}) {
    if (!navigator.mediaDevices?.getUserMedia) throw Object.assign(new Error('nocam'), { name: 'InsecureContext' });
    onStep('카메라 허용을 눌러 주세요');
    this.stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: 'user', width: { ideal: 640 }, height: { ideal: 480 }, frameRate: { ideal: 30 } } });
    this.stream.getVideoTracks()[0].addEventListener('ended', () => { this.stop(); this.onended?.(); });
    this.video.srcObject = this.stream; await this.video.play(); onStep('얼굴 인식 준비 중 (처음 한 번만 오래 걸립니다)');
    try { this.face ??= await this._make(FaceLandmarker, 'face_landmarker.task', { numFaces: 1, outputFaceBlendshapes: true, outputFacialTransformationMatrixes: true }); if (this.armsOn) await this.arms(true, onStep); } catch (e) { this.stop(); throw e; }
    this.on = true;
  }
  async arms(v, onStep = () => {}) {
    if (v && !this.pose) { onStep('팔·손 인식 준비 중'); this.pose = await this._make(PoseLandmarker, 'pose_landmarker_lite.task', { numPoses: 1 }); this.hand = await this._make(HandLandmarker, 'hand_landmarker.task', { numHands: 2 }); }
    this.armsOn = v; if (!v) this.res.pose = this.res.hands = null;
  }
  stop() { this.on = false; this.stream?.getTracks().forEach(t => t.stop()); this.stream = null; this.video.srcObject = null; this.res = {}; }
  /** 새 카메라 프레임이 있으면 추론. 팔/손은 번갈아 돌려 부하를 나눈다 */
  poll(now) {
    const v = this.video; if (!this.on || v.readyState < 2 || v.currentTime === this.lastT) return false; this.lastT = v.currentTime;
    const ts = this.ts = Math.max((this.ts || 0) + 1, now); const f = this.face.detectForVideo(v, ts);
    if (f.faceLandmarks?.length) { const bs = {}; for (const c of f.faceBlendshapes?.[0]?.categories || []) bs[c.categoryName] = c.score; this.res.face = { bs, m: f.facialTransformationMatrixes?.[0]?.data, lm: f.faceLandmarks[0] }; } else this.res.face = null;
    if (this.armsOn && this.pose) { if (this.n++ % 2) { const r = this.pose.detectForVideo(v, ts); this.res.pose = r.landmarks?.length ? { w: r.worldLandmarks[0], s: r.landmarks[0] } : null; } else { const r = this.hand.detectForVideo(v, ts); this.res.hands = (r.landmarks || []).map((s, i) => ({ s, w: r.worldLandmarks[i] })); } }
    this.fps += (1000 / Math.max(1, now - (this.pt || now - 33)) - this.fps) * .1; this.pt = now; return true;
  }
}
