# 펨 스튜디오: 카메라로 움직이는 웹 버추얼 엔진
https://femme-vstudio.netlify.app

- `src/vrm.js` VRM 1.0 / 0.x / GLB 해석, 표정, 정규화 뼈대 · `toon.js` 카툰 셰이더와 외곽선 · `spring.js` 머리카락·꼬리 물리 · `tracker.js` 카메라 인식(MediaPipe, 기기 안에서만 처리) · `solver.js` 인식 결과 → 자세 · `main.js` 화면
- 렌더링 바탕은 three.js, 얼굴·포즈·손 인식은 MediaPipe 를 사용합니다. Live2D(.moc3) 파일은 지원하지 않습니다.
- 기본 캐릭터 만들기: `python ../femme3d/export_vrm.py public/models`
- 빌드: `npm i && cp node_modules/@mediapipe/tasks-vision/wasm/vision_wasm_internal.* public/mp/ && node build.mjs`
  인식 모델 3개(face_landmarker, pose_landmarker_lite, hand_landmarker `.task`)는 storage.googleapis.com/mediapipe-models 에서 `public/mp/` 로 받습니다.

캐릭터 원작 © Alliance Arts Inc. / 디자인 odyk. 3D 모델은 팬메이드입니다.
