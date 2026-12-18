# 나노바나나(Google Flow) 캐릭터 일러스트 프롬프트

대화 장면에 쓰는 **2D 상반신 일러스트**용 프롬프트입니다. Flow에서 모델을 **Nano Banana**, 비율을 **3:4**로 두고 생성한 뒤 파일 이름을 아래 표대로 바꿔서 주시면 `godot/assets/portraits/`에 넣습니다. 파일이 있으면 게임이 자동으로 그 그림을 쓰고, 없으면 도트 스프라이트로 대신 보여 줍니다.

## 생성 순서 (얼굴을 일정하게 유지하는 법)
1. 캐릭터마다 **기본(neutral)** 그림을 먼저 만든다. 아래 「공통 스타일」 + 「캐릭터 설명」 + `neutral expression`.
2. 마음에 드는 기본 그림을 **참조 이미지로 첨부**한 채, 「표정 프롬프트」 한 줄만 바꿔서 나머지 표정을 만든다. 첫 줄에 `Same character, same outfit, same art style as the reference image.`를 붙인다.
3. 배경은 투명하거나 단색이면 좋다. 단색이면 제가 배경을 지워서 넣는다.

## 공통 스타일 (모든 프롬프트 앞에 붙이기)
```
High-quality 2D illustration for a wuxia visual novel / tactics RPG dialogue portrait. Waist-up character, facing slightly to the right, clean cel shading with soft painterly highlights, crisp lineart, East Asian martial arts fantasy (murim), muted jade-teal and ink palette with warm skin tones. Plain flat light-gray background, no text, no frame, no watermark. 3:4 portrait.
```

## 캐릭터 설명

| id | 캐릭터 | 설명 프롬프트 |
|---|---|---|
| jin | 진무혁 (주인공) | `Jin Muhyeok, 19-year-old male swordsman, last surviving disciple of the fallen Cheongun Sect. Lean build, sharp determined eyes, black hair tied in a topknot with a blue ribbon. White martial robe with blue collar trim and dark blue sash, a small jade pendant at the waist. Holds a straight jian sword with a red tassel. Quiet, restrained grief and resolve.` |
| ye | 소예린 (사매) | `So Yerin, 17-year-old female martial artist, junior sister of the sect, hidden-weapon and medicine expert. Long black hair in a high ponytail with a red ribbon, bright clever eyes, slight blush. Jade-green robe with cream collar, golden sash, a pouch of herbs and throwing knives on the belt. Warm but sharp-tongued.` |
| baek | 백진 (대사형) | `Baek Jin, 30-year-old male eldest senior brother, bare-handed fist master. Broad shoulders, short beard, thick eyebrows, hair in a topknot with a dark red band. Navy-blue robe with gold collar trim and dark red sash, cloth-wrapped fists and forearms. Steady, protective, big-brother presence.` |
| blade | 흑풍채 칼잡이 | `Black Wind Bandit swordsman, rough young thug with a scar across the cheek, black headband, red bandit robe with gold trim and black sash, cheap saber. Smirking and arrogant.` |
| bear | 철곰 (흑풍채 부두목) | `Cheolgom "Iron Bear", huge bandit lieutenant, thick black beard, bald-ish topknot with a red band, brown leather-and-cloth robe with red trim, giant battle axe on shoulder. Wears a stolen jade pendant at his belt. Loud, brutish laugh.` |
| boss | 혈수귀 (혈랑문 사자) | `Hyeolsugwi "Blood-Hand Ghost", envoy of the Blood Wolf Sect and the man who killed the hero's master. Long white hair, a crimson wolf-shaped half mask over the eyes, dark crimson robe with gold trim, long straight sword. Cold, cruel, elegant villain aura.` |

## 표정 프롬프트 (게임 대사에 쓰이는 것만)

| 파일 이름 | 표정 프롬프트 |
|---|---|
| `jin_neutral.png` | `neutral calm expression` |
| `jin_sad.png` | `sad expression, eyes lowered, quiet grief, slight frown` |
| `jin_determined.png` | `determined expression, firm gaze, mouth set, sword raised slightly` |
| `jin_angry.png` | `cold anger, narrowed eyes, clenched jaw` |
| `jin_shock.png` | `shocked expression, wide eyes, recognition and rage beginning` |
| `ye_neutral.png` | `neutral friendly expression` |
| `ye_worried.png` | `worried expression, eyebrows raised, hand near chest` |
| `ye_shock.png` | `shocked expression, wide eyes, pointing forward` |
| `ye_angry.png` | `angry expression, glaring, throwing knife between fingers` |
| `ye_sad.png` | `teary sad smile, holding a jade pendant` |
| `baek_neutral.png` | `neutral steady expression, arms crossed` |
| `baek_angry.png` | `angry expression, gritted teeth, fist raised` |
| `baek_determined.png` | `confident determined expression, cracking knuckles` |
| `baek_smile.png` | `warm proud smile` |
| `blade_smirk.png` | `mocking smirk, saber resting on shoulder` |
| `bear_laugh.png` | `loud mocking laugh, head tilted back` |
| `bear_smirk.png` | `menacing grin, gripping axe` |
| `boss_smirk.png` | `cold thin smile under the mask` |
| `boss_laugh.png` | `cruel laugh, one hand spread outward` |
| `boss_hurt.png` | `wounded, mask cracked, blood at the lip, glaring` |

### 예시 (완성 프롬프트)
```
High-quality 2D illustration for a wuxia visual novel / tactics RPG dialogue portrait. Waist-up character, facing slightly to the right, clean cel shading with soft painterly highlights, crisp lineart, East Asian martial arts fantasy (murim), muted jade-teal and ink palette with warm skin tones. Plain flat light-gray background, no text, no frame, no watermark. 3:4 portrait.
Jin Muhyeok, 19-year-old male swordsman, last surviving disciple of the fallen Cheongun Sect. Lean build, sharp determined eyes, black hair tied in a topknot with a blue ribbon. White martial robe with blue collar trim and dark blue sash, a small jade pendant at the waist. Holds a straight jian sword with a red tassel. Quiet, restrained grief and resolve.
determined expression, firm gaze, mouth set, sword raised slightly
```

---

## 추가 캐릭터 (대개편: 연화 · 혜광 · 남궁휘 · 혈랑왕 · 촌장)

공통 스타일 프롬프트를 앞에 붙여 사용하세요. 파일은 `godot/assets/portraits/{id}_{표정}.png` 로 저장하면 대화창에 자동 적용됩니다.

| id | 인물 | 외형 프롬프트 |
|---|---|---|
| yeon | 연화 (궁수, 20세 여성) | long chestnut-brown hair with a golden ribbon, crimson hunter's jacket over cream robe, leather bracers, longbow on back, confident sharp eyes, freckles |
| hye | 혜광 (승려, 50대) | bald Buddhist warrior monk, saffron and dark-red kasaya, prayer beads, iron-banded staff, calm but stern face, thick eyebrows |
| traitor | 남궁휘 (무림맹 장로, 배신자) | grey topknot with silver hairpin, neat grey beard, pale-blue scholar robe, folding iron fan, polite smile hiding cold eyes, red wolf tattoo on inner wrist |
| king | 혈랑왕 위천랑 (최종 보스) | huge muscular warlord, wild black mane, bearded, gold-trimmed black armor, blood-red fur cape, curved great saber, burning red eyes |
| elder | 하류촌 촌장 | white hair in a bun, long white beard, faded green robe, wooden walking staff, kind wrinkled face |

표정 파일 (각 인물): `{id}_smile.png`, `{id}_angry.png`, `{id}_determined.png`, `{id}_sad.png`, `{id}_hurt.png` (+ 악역은 `_smirk`, `_laugh`)
