extends RefCounted
class_name DLEngineSynth
## V0.16.23 - Sintetizador do motor do Bionix (Desvio Logico). Substitui os .ogg de motor.
##
## IDEIA: as 3 camadas do motor sao geradas por script, TRAVADAS NA MESMA ALTURA (mesmo periodo de ignicao,
## mesmo tom): 1) ACELERACAO (rugido, arranque)  2) EQUILIBRIO (a aceleracao se acalma)  3) CRUZEIRO (velocidade maxima).
## Como as tres tocam juntas e mudam so de VOLUME (nunca ha corte, troca de arquivo nem recomeco), nao existe emenda
## entre sons. Quem decide o tom e o volume e o proprio jogo (velocimetro + tempo de aceleracao), ver DLEngineAudio.
##
## WEB: cada camada e um AudioStreamWAV mono de 22,05 kHz com loop nativo (1,6 s, ~70 KB). Nada de AudioStreamGenerator,
## nada de thread, nada de JavaScript: o loop e feito pelo proprio motor de audio. Geradas uma vez por sessao (cache).
## Um ciclo de ignicao tem EXATAMENTE PERIOD amostras e o loop tem CYCLES ciclos: a emenda do loop e matematicamente continua.

const MIX_RATE: int = 22050
const PERIOD: int = 276                 # amostras por ciclo de ignicao (22050 / 276 = 79,9 Hz em pitch 1.0)
const CYCLES: int = 128                 # multiplo de SUPER_CYCLES -> loop de 1,6 s
const SUPER_CYCLES: int = 4             # "4 cilindros": variacao suave que se repete a cada 4 ignicoes
const LAYER_ACCEL: int = 0
const LAYER_BALANCE: int = 1
const LAYER_CRUISE: int = 2
const LAYER_COUNT: int = 3
const LAYER_NAMES: Array[String] = ["VeloxEngineAccel", "VeloxEngineBalance", "VeloxEngineCruise"]
const TONAL_GAIN: float = 0.27          # nivel das tabelas (RMS 1) antes do limitador suave

static var _cache: Dictionary = {}

static func has_layer(kind: int) -> bool:
	return _cache.has(kind)

## Camada pronta (gera na primeira vez e guarda em cache para a sessao inteira).
static func get_layer(kind: int) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = build_layer(kind)
	return _cache[kind] as AudioStreamWAV

# ---------------------------------------------------------------------------------------------
# MIXAGEM (funcoes puras: mesma entrada -> mesma saida; o teste offline usa as mesmas contas do jogo)
# ---------------------------------------------------------------------------------------------

## Rotacao normalizada (0 = marcha lenta, cruise_rpm = cruzeiro). Sobe rapido e vai "achatando": e o equilibrio.
static func rpm_for_speed(speed_ratio: float, cruise_rpm: float, curve: float) -> float:
	return cruise_rpm * (1.0 - pow(1.0 - clampf(speed_ratio, 0.0, 1.0), curve))

## Peso de cada camada em funcao do acelerador (1.0 = pe fundo, ~0.25 = cruzeiro). Soma sempre 1.
## x = aceleracao, y = equilibrio, z = cruzeiro. Mudam de forma continua: nao ha ponto de troca.
static func layer_weights(throttle: float) -> Vector3:
	var accel: float = smoothstep(0.62, 0.95, throttle)
	var balance: float = smoothstep(0.30, 0.62, throttle) * (1.0 - accel)
	var cruise: float = 1.0 - smoothstep(0.30, 0.60, throttle)
	var total: float = accel + balance + cruise
	if total < 0.001:
		return Vector3(0.0, 0.0, 1.0)
	return Vector3(accel, balance, cruise) / total

# ---------------------------------------------------------------------------------------------
# SINTESE
# ---------------------------------------------------------------------------------------------

static func _profile(kind: int) -> Dictionary:
	match kind:
		LAYER_ACCEL:
			# rugido: muitos harmonicos, "latido" forte e ruido de admissao filtrado.
			return {"harmonics": 14, "alpha": 1.45, "bump_c": 6.0, "bump_w": 3.0, "bump_g": 2.0, "even": 0.00,
				"pulse": 0.90, "disp": 0.060, "noise_amp": 0.34, "noise_hp": 140.0, "noise_lp": 1200.0, "jitter": 0.10,
				"morph": 0.40, "drive": 1.35, "seed": 1101}
		LAYER_BALANCE:
			# corpo: o rugido se acalma, aparecem os harmonicos pares (som mais "redondo").
			return {"harmonics": 12, "alpha": 1.55, "bump_c": 4.5, "bump_w": 2.4, "bump_g": 1.6, "even": 0.30,
				"pulse": 0.75, "disp": 0.045, "noise_amp": 0.20, "noise_hp": 110.0, "noise_lp": 900.0, "jitter": 0.07,
				"morph": 0.30, "drive": 1.15, "seed": 2203}
		_:
			# cruzeiro: grave estavel, pouco ruido, vibracao lenta de cilindros.
			return {"harmonics": 10, "alpha": 1.35, "bump_c": 4.0, "bump_w": 2.2, "bump_g": 1.2, "even": 0.15,
				"pulse": 0.60, "disp": 0.030, "noise_amp": 0.10, "noise_hp": 90.0, "noise_lp": 450.0, "jitter": 0.04,
				"morph": 0.20, "drive": 1.00, "seed": 3307}

static func build_layer(kind: int) -> AudioStreamWAV:
	var p: Dictionary = _profile(kind)
	var tab_a: PackedFloat32Array = _cycle_table(p, 0)
	var tab_b: PackedFloat32Array = _cycle_table(p, 1)
	var env: PackedFloat32Array = _burst_envelope()
	var total: int = PERIOD * CYCLES
	var span: int = PERIOD * SUPER_CYCLES
	var noise: PackedFloat32Array = _filtered_noise(total, int(p["seed"]), float(p["noise_hp"]), float(p["noise_lp"]))
	var jitter: float = float(p["jitter"])
	var morph_amount: float = float(p["morph"])
	var gain_tab: PackedFloat32Array = PackedFloat32Array()
	var morph_tab: PackedFloat32Array = PackedFloat32Array()
	gain_tab.resize(span)
	morph_tab.resize(span)
	for j in range(span):
		# periodicas em SUPER_CYCLES ciclos: continuas na emenda.
		var ph: float = TAU * float(j) / float(span)
		gain_tab[j] = 1.0 + jitter * (0.6 * sin(ph + float(kind)) + 0.4 * sin(3.0 * ph + 1.3))
		morph_tab[j] = morph_amount * (0.5 + 0.5 * sin(ph + 2.1))
	var noise_amp: float = float(p["noise_amp"])
	var drive: float = float(p["drive"])
	var data: PackedByteArray = PackedByteArray()
	data.resize(total * 2)
	var i: int = 0
	var j: int = 0
	for n in range(total):
		var a: float = tab_a[i]
		var tonal: float = (a + (tab_b[i] - a) * morph_tab[j]) * gain_tab[j]
		var s: float = (tonal + noise[n] * env[i] * noise_amp) * TONAL_GAIN
		s = tanh(s * drive) * 0.92
		data.encode_s16(n * 2, int(s * 32767.0))
		i += 1
		if i >= PERIOD:
			i = 0
		j += 1
		if j >= span:
			j = 0
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = total
	return stream

## Um periodo de ignicao: soma de harmonicos com fase de "pulso" (som de escapamento, nao de seno puro).
## variant 1 = "outro cilindro" (pulso levemente deslocado e harmonicos diferentes); a mistura A<->B e suave.
static func _cycle_table(p: Dictionary, variant: int) -> PackedFloat32Array:
	var h_count: int = int(p["harmonics"])
	var alpha: float = float(p["alpha"])
	var bump_c: float = float(p["bump_c"])
	var bump_w: float = float(p["bump_w"])
	var bump_g: float = float(p["bump_g"])
	var even: float = float(p["even"])
	var pulse: float = float(p["pulse"]) + 0.25 * float(variant)
	var disp: float = float(p["disp"])   # dispersao de fase: arredonda o pulso (menos "serra", menos estalo)
	var seed_value: float = float(int(p["seed"])) * 0.01
	var amps: PackedFloat32Array = PackedFloat32Array()
	var phases: PackedFloat32Array = PackedFloat32Array()
	amps.resize(h_count)
	phases.resize(h_count)
	for h in range(1, h_count + 1):
		var hf: float = float(h)
		var amp: float = pow(hf, -alpha)
		amp *= 1.0 + bump_g * exp(-pow((hf - bump_c) / bump_w, 2.0))
		if h % 2 == 0:
			amp *= 1.0 + even
		if variant == 1:
			amp *= 1.0 + 0.22 * sin(hf * 1.9 + seed_value)
		amps[h - 1] = amp
		phases[h - 1] = hf * pulse + disp * hf * hf + 0.3 * sin(hf * 2.3 + float(variant))
	var tab: PackedFloat32Array = PackedFloat32Array()
	tab.resize(PERIOD)
	var energy: float = 0.0
	for i in range(PERIOD):
		var x: float = TAU * float(i) / float(PERIOD)
		var sum: float = 0.0
		for h in range(1, h_count + 1):
			sum += amps[h - 1] * sin(x * float(h) + phases[h - 1])
		tab[i] = sum
		energy += sum * sum
	var rms: float = sqrt(energy / float(PERIOD))
	if rms > 0.0001:
		for i in range(PERIOD):
			tab[i] = tab[i] / rms
	return tab

## Rajada de ruido a cada ignicao (pico no inicio do ciclo, sem degrau): o "sopro" acompanha o ritmo do motor.
static func _burst_envelope() -> PackedFloat32Array:
	var env: PackedFloat32Array = PackedFloat32Array()
	env.resize(PERIOD)
	var energy: float = 0.0
	for i in range(PERIOD):
		# bump periodico e suave (cosseno elevado ao cubo): sobe e desce sem degrau na emenda de cada ciclo
		var v: float = pow(0.5 + 0.5 * cos(TAU * float(i) / float(PERIOD)), 3.0) + 0.12
		env[i] = v
		energy += v * v
	var rms: float = sqrt(energy / float(PERIOD))
	for i in range(PERIOD):
		env[i] = env[i] / rms
	return env

## Ruido branco (semente fixa) filtrado em faixa (passa-baixa menos passa-baixa) e com RMS 1.
## Duas passadas com o estado levado do fim ao inicio => o filtro e circular e a emenda do loop nao estala.
static func _filtered_noise(total: int, seed_value: int, hp_hz: float, lp_hz: float) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(total)
	for n in range(total):
		raw[n] = rng.randf_range(-1.0, 1.0)
	var a_lp: float = 1.0 - exp(-TAU * lp_hz / float(MIX_RATE))
	var a_hp: float = 1.0 - exp(-TAU * hp_hz / float(MIX_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(total)
	var y_lp: float = 0.0
	var y_hp: float = 0.0
	for _pass in range(2):
		for n in range(total):
			y_lp += a_lp * (raw[n] - y_lp)
			y_hp += a_hp * (raw[n] - y_hp)
			out[n] = y_lp - y_hp
	var energy: float = 0.0
	for n in range(total):
		energy += out[n] * out[n]
	var rms: float = sqrt(energy / float(total))
	if rms > 0.000001:
		for n in range(total):
			out[n] = out[n] / rms
	return out
