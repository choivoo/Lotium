# 남은 그림 19장 — ChatGPT 앱으로 만들기

저장소: `choivoo/lotium` · 브랜치: `claude/busy-feynman-782y3q`

## 사용법
1. ChatGPT 앱에서 새 대화를 열고 아래 **[0] 공통 지시문**을 먼저 붙여넣습니다.
2. 그다음 **[1]~[19]**를 하나씩 붙여넣습니다. 각 항목의 **첨부** 이미지를 함께 올립니다.
   - 첨부 이미지는 GitHub 저장소의 해당 경로에서 받으면 됩니다.
3. 다 만들면 **[20] GitHub 업로드 지시문**을 붙여넣습니다.
4. ChatGPT가 GitHub에 직접 올리지 못하면 **[21] 직접 올리는 방법**대로 하면 됩니다.
5. 올린 뒤 Claude에게 "그림 올렸어"라고 말하면 게임에 넣고 다시 배포합니다.
   - 가공(배경 제거, 표정 분리, 크기 조정)은 Claude 쪽 `tools/codex/import_art.py`가 자동으로 합니다.

---

## [0] 공통 지시문 (처음 한 번)
```
지금부터 무협 턴제 RPG "재기(再起)"에 들어갈 그림을 한 장씩 만들 거야.
규칙:
- 한 번에 정확히 한 장만 만든다.
- 그림 안에 글자·로고·워터마크를 절대 넣지 않는다.
- 내가 첨부한 참조 이미지의 화풍과 캐릭터 의상·머리·색을 그대로 따른다.
- 각 그림마다 내가 정한 파일 이름을 기억해 둔다. 마지막에 그 이름으로 정리해서 GitHub에 올릴 거야.
```

---

## 궁극기 컷인 (6장) — 가로 3:1 배너
첨부: `art/ref/cutin_ref.jpg` + 해당 캐릭터 도트 `art/sprites/{id}.png`

공통 문장 (각 항목 앞에 붙임):
> Wide cinematic ultimate-skill cut-in banner, aspect ratio 3:1, in the style of the attached cut-in reference: dramatic Korean wuxia game splash art, the character lunging diagonally with a powerful pose, speed lines, glowing energy, painterly anime rendering, deep contrast. No text, no letters, no logos. Character and costume must match the attached sprite.

| # | 파일 이름 | 첨부 도트 | 추가 문장 |
|---|---|---|---|
| 1 | `art/cutins/jin.png` | `art/sprites/jin.png` | Jin Muhyuk unleashing a sword strike that splits the sky, blue-white sword qi, clouds swirling, stormy blue background. |
| 2 | `art/cutins/ye.png` | `art/sprites/ye.png` | So Yerin throwing a storm of glowing hidden daggers and plum blossom petals, teal and pink background. |
| 3 | `art/cutins/baek.png` | `art/sprites/baek.png` | Baek Jin punching forward with a massive golden lion-shaped qi blast, orange flames, cracked earth. |
| 4 | `art/cutins/yeon.png` | `art/sprites/yeon.png` | Yeonhwa drawing her longbow, arrow blazing with golden phoenix fire, sunset red sky. |
| 5 | `art/cutins/hye.png` | `art/sprites/hye.png` | Hyegwang the monk slamming his staff, giant golden Buddha-palm and bell of light behind him, golden background. |
| 6 | `art/cutins/king.png` | `art/sprites/king.png` | Wi Cheonrang the Blood Wolf King swinging a giant saber, crimson wolf spirit howling, blood-red moon. |

## 장 일러스트 CG (9장) — 16:9
첨부: `art/ref/cutin_ref.jpg` (화풍 참고)

공통 문장:
> Cinematic story CG illustration, 16:9, painterly Korean wuxia fantasy, semi-realistic anime, rich atmospheric lighting, no text, no close-up faces, scenic wide shot:

| # | 파일 이름 | 추가 문장 |
|---|---|---|
| 7 | `art/cg/title.png` | title key art: a ruined mountain sect on misty blue mountains at dawn, broken gate with a half-burned signboard, lone young swordsman with blue headband seen from behind, plum petals in the wind. |
| 8 | `art/cg/ch0.png` | a ruined sect compound in the mountains, broken roof tiles, weeds, burning bandit campfires, overcast sky. |
| 9 | `art/cg/ch1.png` | a bandit fortress of wooden palisades and red flags on a rocky mountain ridge, daytime. |
| 10 | `art/cg/ch2.png` | a riverside village at night, thatched roofs burning, villagers fleeing, red masked assassins on rooftops, lanterns. |
| 11 | `art/cg/ch3.png` | the walled compound of the Martial Alliance branch, grand halls with blue tiled roofs, tense courtyard, noon. |
| 12 | `art/cg/ch4.png` | an ancient temple with a five-story pagoda on a snowy mountain, snowfall, temple bell. |
| 13 | `art/cg/ch5.png` | a war camp of red tents and torches at night outside a dark castle, banners with wolf emblem. |
| 14 | `art/cg/ch6.png` | a black fortress with blood-red roofs under a red full moon, storm clouds, ominous. |
| 15 | `art/cg/end.png` | spring at the rebuilt mountain sect, cherry blossoms, new signboard on the gate, five heroes small in the distance, warm sunlight. |

## 대화창 표정 일러스트 (4장) — 2×2 표정 모음
첨부: `art/ref/portrait_ref.jpg` + 해당 캐릭터 도트 `art/sprites/{id}.png`
(이미 만든 `art/portraits/jin.png`도 같이 첨부하면 화풍이 더 잘 맞습니다)

공통 문장:
> High-quality Korean wuxia mobile-RPG character illustration, in the style of the attached portrait reference (semi-realistic anime, clean lineart, painterly cel shading, warm cinematic light). The costume, hair and colors must match the attached pixel sprite of the same character. Make a 2x2 grid of FOUR bust portraits (head to chest) of the SAME person, each facing slightly right, same framing and scale in every cell, on a perfectly flat solid magenta #FF00FF background with clear gaps between cells, no text, no borders: top-left calm/determined, top-right smiling, bottom-left angry shouting, bottom-right sad or hurt. Character:

| # | 파일 이름 | 첨부 도트 | 추가 문장 |
|---|---|---|---|
| 16 | `art/portraits/bear.png` | `art/sprites/bear.png` | Iron Bear, huge fat bandit boss, wild hair, thick beard, fur armor, brutal grin. |
| 17 | `art/portraits/blade.png` | `art/sprites/blade.png` | bandit swordsman, wild black hair, black headband, face scar, red-brown vest, mean grin. |
| 18 | `art/portraits/elder.png` | `art/sprites/elder.png` | kind old village elder, white hair bun, long white beard, faded green robe. |
| 19 | `art/portraits/wolf.png` | `art/sprites/wolf.png` | Blood Wolf assassin, black hood with dark red trim, red wolf half-mask, sharp eyes. |

> 배경은 반드시 **순수 마젠타(#FF00FF) 단색**이어야 자동으로 배경이 지워집니다.

---

## [20] GitHub 업로드 지시문 (다 만든 뒤)
```
지금까지 만든 그림을 각각 정해 둔 파일 이름(PNG)으로 정리해서
GitHub 저장소 choivoo/lotium 의 브랜치 claude/busy-feynman-782y3q 에 커밋해 줘.
- 경로는 파일 이름 그대로 (예: art/cutins/jin.png, art/cg/ch0.png, art/portraits/bear.png)
- 기존 파일은 덮어쓰지 말고, 없는 파일만 추가
- 커밋 메시지: "ChatGPT로 생성한 컷인·CG·표정 일러스트 추가"
GitHub에 직접 올릴 수 없으면, 모든 그림을 위 경로 구조 그대로 담은 zip 파일 하나로 만들어 줘.
```

## [21] 직접 올리는 방법 (ChatGPT가 못 올릴 때)
1. 그림을 휴대폰에 저장합니다. zip을 받았다면 압축을 풉니다.
2. 브라우저에서 `github.com/choivoo/lotium`을 엽니다.
3. 브랜치를 `claude/busy-feynman-782y3q`로 바꿉니다.
4. `art/cutins` 폴더로 들어가 **Add file → Upload files**를 눌러 컷인 그림을 올리고 **Commit changes**를 누릅니다.
   - 폴더가 없으면 업로드 화면에서 파일 이름 앞에 `art/cutins/`를 붙이면 됩니다.
5. `art/cg`, `art/portraits`도 같은 방법으로 올립니다.
6. Claude에게 "그림 올렸어"라고 말하면 나머지를 처리합니다.
