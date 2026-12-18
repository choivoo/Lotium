#!/bin/bash
# 궁극기 컷인 · 장 일러스트(CG) · 타이틀 · 픽셀 VFX 시트
G="$(dirname "$0")/gen.sh"; A=/home/user/Lotium/art
CUT="Wide cinematic ultimate-skill cut-in banner, aspect ratio 3:1, in the style of the attached cut-in reference: dramatic Korean wuxia game splash art, the character lunging diagonally with a powerful pose, speed lines, glowing energy, painterly anime rendering, deep contrast. No text, no letters, no logos. Character and costume must match the attached sprite."
declare -A CU=(
 [jin]="Jin Muhyuk unleashing a sword strike that splits the sky, blue-white sword qi, clouds swirling, stormy blue background."
 [ye]="So Yerin throwing a storm of glowing hidden daggers and plum blossom petals, teal and pink background."
 [baek]="Baek Jin punching forward with a massive golden lion-shaped qi blast, orange flames, cracked earth."
 [yeon]="Yeonhwa drawing her longbow, arrow blazing with golden phoenix fire, sunset red sky."
 [hye]="Hyegwang the monk slamming his staff, giant golden Buddha-palm and bell of light behind him, golden background."
 [king]="Wi Cheonrang the Blood Wolf King swinging a giant saber, crimson wolf spirit howling, blood-red moon."
)
CG="Cinematic story CG illustration, 16:9, painterly Korean wuxia fantasy, semi-realistic anime, rich atmospheric lighting, no text, no characters' faces close-up, scenic wide shot:"
declare -A SC=(
 [title]="title key art: a ruined mountain sect on misty blue mountains at dawn, broken gate with a half-burned signboard, lone young swordsman with blue headband seen from behind, plum petals in the wind."
 [ch0]="a ruined sect compound in the mountains, broken roof tiles, weeds, burning bandit campfires, overcast sky."
 [ch1]="a bandit fortress of wooden palisades and red flags on a rocky mountain ridge, daytime."
 [ch2]="a riverside village at night, thatched roofs burning, villagers fleeing, red masked assassins on rooftops, lanterns."
 [ch3]="the walled compound of the Martial Alliance branch, grand halls with blue tiled roofs, tense courtyard, noon."
 [ch4]="an ancient temple with a five-story pagoda on a snowy mountain, snowfall, temple bell."
 [ch5]="a war camp of red tents and torches at night outside a dark castle, banners with wolf emblem."
 [ch6]="a black fortress with blood-red roofs under a red full moon, storm clouds, ominous."
 [end]="spring at the rebuilt mountain sect, cherry blossoms, new signboard on the gate, five heroes small in the distance, warm sunlight."
)
VFX="Pixel art visual effect sprite sheet for a 2D game, crisp hard pixels in the same chunky pixel scale as the attached pixel sprite, on a perfectly flat pure black #000000 background, ONE horizontal row of 8 animation frames evenly spaced and clearly separated, the effect evolves from start to fade-out across the frames, no text:"
declare -A FX=(
 [slash]="a white-blue crescent sword slash arc."
 [hit]="an impact hit spark burst, yellow-white."
 [blood]="a crimson dark-red qi explosion burst."
 [petal]="a burst of pink plum blossom petals and pink energy."
 [heal]="green healing light rising sparkles."
 [gold]="a golden shockwave ring with sparks."
 [fire]="a fire explosion with orange flames and smoke."
 [ice]="cyan sword-qi wind slash with sparkles."
)
jobs_run() { local N=0; for j in "$@"; do eval "$j" & N=$((N+1)); if (( N % 3 == 0 )); then wait; fi; done; wait; }
L=()
for id in "${!CU[@]}"; do [ -s "$A/cutins/$id.png" ] || L+=("\"$G\" cutins/$id.png \"$CUT ${CU[$id]}\" ref/cutin_ref.jpg sprites/$id.png"); done
for id in "${!SC[@]}"; do [ -s "$A/cg/$id.png" ] || L+=("\"$G\" cg/$id.png \"$CG ${SC[$id]}\" ref/cutin_ref.jpg"); done
for id in "${!FX[@]}"; do [ -s "$A/vfx/$id.png" ] || L+=("\"$G\" vfx/$id.png \"$VFX ${FX[$id]}\" sprites/jin.png"); done
jobs_run "${L[@]}"
