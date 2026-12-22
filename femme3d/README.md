# Femme Soule 3D 댄스 루프
컨셉 아트(© Alliance Arts Inc. / Designed by odyk)를 바탕으로 블렌더 파이썬만으로 만든 팬메이드 3D 모델과 2D 배경 합성 루프입니다. 원작 권리는 원저작자에게 있습니다.

- `lib.py` 모델링 도구, 셀 셰이딩, 외곽선 / `model.py` 캐릭터와 뼈대 / `dance.py` 16프레임 춤과 렌더 / `scene2d.py` 2D 배경 합성 / `export.py` .blend, .glb 저장
- `dist/` 결과물: `femme_dance_loop.mp4`(1920x1080), `femme_dance_loop.gif`, `femme_turntable.mp4`, `femme_soule.blend`, `femme_soule.glb`
- 표정은 `FS_Face` 오브젝트의 셰이프 키 `Blink`, `Sing`, `Blush` (0 = 눈 뜨고 미소)

```
pip install bpy==5.3.1 pillow numpy
python dance.py out/ch clip
FS_FONT_KO=assets/Pretendard-ExtraBold.otf python scene2d.py out/ch out/comp
ffmpeg -stream_loop 7 -framerate 33 -i out/comp/%03d.png -pix_fmt yuv420p loop.mp4
python export.py dist
```
글꼴: Pretendard (SIL Open Font License 1.1)
