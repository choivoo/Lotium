#!/bin/bash
# 대화창 일러스트: 인물별 2x2 표정 4종 (좌상 기본/결의, 우상 웃음, 좌하 분노, 우하 슬픔·부상)
G="$(dirname "$0")/gen.sh"; A=/home/user/Lotium/art
STYLE="High-quality Korean wuxia mobile-RPG character illustration, in the style of the attached portrait reference (semi-realistic anime, clean lineart, painterly cel shading, warm cinematic light). The costume, hair and colors must match the attached pixel sprite of the same character. Make a 2x2 grid of FOUR bust portraits (head to chest) of the SAME person, each facing slightly right, same framing and scale in every cell, on a perfectly flat solid magenta #FF00FF background with clear gaps between cells, no text, no borders: top-left calm/determined, top-right smiling, bottom-left angry shouting, bottom-right sad or hurt. Character:"
declare -A C=(
 [jin]="Jin Muhyuk, handsome 20-year-old male swordsman, black topknot with blue headband ribbons, white martial robe with blue collar."
 [ye]="So Yerin, pretty 19-year-old woman, black ponytail with red ribbon, teal-green robe."
 [baek]="Baek Jin, big burly man in his 30s, short beard, red headband, dark navy sleeveless robe, muscular arms."
 [yeon]="Yeonhwa, 20-year-old huntress, long chestnut hair with golden ribbon, crimson jacket, bow on back, freckles, confident."
 [hye]="Hyegwang, 50-year-old bald warrior monk, saffron and red kasaya, prayer beads, thick eyebrows."
 [bear]="Iron Bear, huge fat bandit boss, wild hair, thick beard, fur armor, brutal grin."
 [traitor]="Namgung Hwi, 60-year-old elder, grey topknot, silver hairpin, neat grey beard, pale blue scholar robe, cold eyes."
 [boss]="Hyeolsugwi, assassin swordsman, long silver-white hair, red cloth mask over lower face, black and crimson robe, cruel red eyes."
 [king]="Wi Cheonrang the Blood Wolf King, huge warlord, wild black mane, beard, gold-trimmed black armor, red fur cape, burning red eyes."
 [elder]="kind old village elder, white hair bun, long white beard, faded green robe."
 [blade]="bandit swordsman, wild black hair, black headband, face scar, red-brown vest, mean grin."
 [wolf]="Blood Wolf assassin, black hood with dark red trim, red wolf half-mask, sharp eyes."
)
N=0
for id in jin ye baek yeon hye boss king traitor bear elder blade wolf; do
  [ -s "$A/portraits/$id.png" ] && continue
  for t in $(seq 1 120); do [ -s "$A/sprites/$id.png" ] && break; sleep 10; done
  SP="sprites/$id.png"; [ -s "$A/$SP" ] || SP=sprites/jin_old4.png
  "$G" "portraits/$id.png" "$STYLE ${C[$id]}" ref/portrait_ref.jpg "$SP" &
  N=$((N+1)); if (( N % 2 == 0 )); then wait; fi
done
wait
