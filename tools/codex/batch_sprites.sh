#!/bin/bash
# 전 캐릭터 도트 시트 생성 (참조: ref/sprite_ref.jpg 원본 스타일 + ref/style_jin.png 기준 시트)
G="$(dirname "$0")/gen.sh"
STYLE="Pixel art in EXACTLY the same style as the attached reference images: chibi wuxia character about 3 heads tall, big head, dark brown 1px outline, limited palette, 2-3 tone cel shading, crisp hard pixels with no anti-aliasing, 3/4 side view facing RIGHT. Make a character sheet on a perfectly flat solid magenta #FF00FF background with 6 poses of the SAME character in one horizontal row, evenly spaced, same scale, feet on the same baseline, no overlapping, no text, no shadows: 1 idle standing, 2 walk step (left foot forward), 3 walk step (right foot forward), 4 attack wind-up, 5 attack strike (big motion), 6 hurt recoil. Character:"
declare -A C=(
 [jin]="Jin Muhyuk, young male swordsman hero, black hair in a topknot with long blue headband ribbons, white martial robe with blue collar and blue sash, navy trousers, straight jian sword."
 [ye]="So Yerin, young woman, long black ponytail with red ribbon, teal-green robe with cream inner layer, throws hidden daggers (small dagger in hand), gentle face."
 [baek]="Baek Jin, big burly man, short beard, topknot with red headband, dark navy sleeveless martial robe with red sash, bare muscular forearms, fist fighter (no weapon)."
 [yeon]="Yeonhwa, young huntress archer woman, long chestnut-brown hair with golden ribbon, crimson jacket over cream robe, leather bracers, holds a longbow."
 [hye]="Hyegwang, middle-aged bald Buddhist warrior monk, saffron and dark red kasaya robe, prayer beads, long iron-banded wooden staff."
 [blade]="Black Wind bandit swordsman, wild black hair, black headband, scar on face, red-brown rough vest over black clothes, curved saber, mean face."
 [archer]="bandit archer, wide straw hat, olive-green rough clothes, holds a short bow."
 [bear]="Iron Bear, huge fat bandit boss, wild hair and thick beard, fur and leather armor with iron plates, big two-handed axe. Make him noticeably larger than normal characters."
 [wolf]="Blood Wolf assassin, black hooded outfit with dark red trim, red wolf-shaped half mask, twin short daggers."
 [soldier]="Martial Alliance guard soldier, iron lamellar armor over dark red robe, red headband, holding a spear."
 [boss]="Hyeolsugwi, Blood Wolf sect elite swordsman, long silver-white hair, red mask over lower face, black and dark crimson robe with long black cape, long sword."
 [king]="Wi Cheonrang the Blood Wolf King, final boss, huge muscular warlord, wild black mane, beard, gold-trimmed black armor, blood-red fur cape, giant curved saber. Make him noticeably larger than normal characters."
 [traitor]="Namgung Hwi, elderly traitor elder of the Martial Alliance, grey topknot with silver hairpin, neat grey beard, pale blue scholar robe, iron folding fan."
 [elder]="village elder, white hair in a bun, long white beard, faded green robe, wooden walking staff."
 [villager]="village woman, white head scarf, plain beige and brown clothes, carrying a basket."
)
N=0
for id in "${!C[@]}"; do
  [ -s "/home/user/Lotium/art/sprites/$id.png" ] && continue
  "$G" "sprites/$id.png" "$STYLE ${C[$id]}" ref/sprite_ref.jpg ref/style_jin.png &
  N=$((N+1)); if (( N % 3 == 0 )); then wait; fi
done
wait
