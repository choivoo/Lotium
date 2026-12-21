extends Node
## 절차적으로 합성한 효과음과 적응형 배경음 (외부 에셋 없음, 저작권 문제 없음).

const RATE := 22050
var cache = {}
var players: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var music_state = ""

func _ready() -> void:
	for i in 8:
		var p = AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	add_child(music)

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data = PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _tone(f0: float, f1: float, dur: float, noise := 0.0, wave := "sine", vol := 0.5) -> PackedFloat32Array:
	var n = int(dur * RATE)
	var s = PackedFloat32Array()
	s.resize(n)
	var ph = 0.0
	for i in n:
		var t = float(i) / n
		var f = lerpf(f0, f1, t)
		ph += f / RATE
		var v = sin(ph * TAU)
		if wave == "square":
			v = signf(v) * 0.6
		elif wave == "saw":
			v = fmod(ph, 1.0) * 2.0 - 1.0
		v = lerpf(v, randf() * 2.0 - 1.0, noise)
		var env = minf(1.0, t * 40.0) * pow(1.0 - t, 2.0)
		s[i] = v * env * vol
	return s

func _make(id: String) -> AudioStreamWAV:
	match id:
		"swing": return _wav(_tone(900, 300, 0.12, 0.7, "sine", 0.35))
		"hit": return _wav(_tone(220, 60, 0.16, 0.5, "square", 0.5))
		"crit": return _wav(_tone(600, 120, 0.22, 0.4, "square", 0.55))
		"heavy": return _wav(_tone(150, 40, 0.3, 0.6, "square", 0.6))
		"dodge": return _wav(_tone(300, 900, 0.15, 0.8, "sine", 0.25))
		"perfect": return _wav(_tone(1200, 1800, 0.35, 0.0, "sine", 0.4))
		"parry": return _wav(_tone(1500, 1400, 0.25, 0.1, "square", 0.4))
		"hurt": return _wav(_tone(300, 100, 0.2, 0.3, "saw", 0.45))
		"bond": return _arp([523, 659, 784, 1046], 0.11)
		"quest": return _arp([392, 523, 659, 784, 1046], 0.1)
		"level": return _arp([523, 784, 1046, 1318], 0.09)
		"evolve": return _arp([262, 330, 392, 523, 659, 784, 1046], 0.12)
		"transform": return _wav(_tone(120, 900, 0.6, 0.25, "saw", 0.4))
		"fire": return _wav(_tone(200, 80, 0.35, 0.85, "sine", 0.5))
		"heal": return _arp([659, 880, 1175], 0.1)
		"gust": return _wav(_tone(400, 200, 0.4, 0.9, "sine", 0.35))
		"ui": return _wav(_tone(880, 880, 0.05, 0.0, "sine", 0.25))
		"pick": return _wav(_tone(700, 1100, 0.1, 0.0, "sine", 0.3))
		"boss": return _wav(_tone(80, 40, 1.0, 0.5, "saw", 0.6))
		"jump": return _wav(_tone(300, 500, 0.1, 0.2, "sine", 0.25))
	return _wav(_tone(440, 440, 0.1))

func _arp(notes: Array, step: float) -> AudioStreamWAV:
	var s = PackedFloat32Array()
	for f in notes:
		s.append_array(_tone(f, f, step * 1.6, 0.0, "sine", 0.35))
	return _wav(s)

func play(id: String, pitch := 1.0) -> void:
	if not cache.has(id):
		cache[id] = _make(id)
	for p in players:
		if not p.playing:
			p.stream = cache[id]
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.volume_db = linear_to_db(maxf(0.001, float(Game.settings.sfx)))
			p.play()
			return

## 상태별 음악: explore / combat / boss / town / dungeon / menu
func set_music(st: String) -> void:
	if st == music_state:
		return
	music_state = st
	if not cache.has("m_" + st):
		cache["m_" + st] = _song(st)
	music.stream = cache["m_" + st]
	music.volume_db = linear_to_db(maxf(0.001, float(Game.settings.music) * 0.6))
	music.play()

func _song(st: String) -> AudioStreamWAV:
	var prog = {
		"explore": [[0, 4, 7], [5, 9, 12], [9, 12, 16], [7, 11, 14]], "town": [[0, 4, 7], [9, 12, 16], [5, 9, 12], [7, 11, 14]],
		"combat": [[0, 3, 7], [0, 3, 7], [8, 12, 15], [10, 14, 17]], "boss": [[0, 3, 6], [1, 4, 8], [0, 3, 6], [11, 14, 17]],
		"dungeon": [[0, 3, 7], [5, 8, 12], [3, 7, 10], [2, 5, 8]], "menu": [[0, 4, 7], [7, 11, 14], [9, 12, 16], [5, 9, 12]],
	}.get(st, [[0, 4, 7]])
	var root = {"combat": 110.0, "boss": 98.0, "dungeon": 104.0}.get(st, 131.0)
	var beat = 0.32 if st in ["combat", "boss"] else 0.45
	var s = PackedFloat32Array()
	for ch in prog:
		for b in 8:
			var n: int = ch[b % 3] + (12 if b % 4 == 3 else 0)
			var f: float = root * pow(2.0, n / 12.0) * 2.0
			var seg = _tone(f, f, beat, 0.0, "square" if st in ["combat", "boss"] else "sine", 0.16)
			var bass = _tone(root * pow(2.0, ch[0] / 12.0), root * pow(2.0, ch[0] / 12.0), beat, 0.0, "sine", 0.18)
			for i in seg.size():
				seg[i] += bass[i]
			s.append_array(seg)
	return _wav(s, true)
