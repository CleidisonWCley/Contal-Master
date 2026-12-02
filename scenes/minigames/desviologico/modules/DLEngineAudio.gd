extends RefCounted
class_name DLEngineAudio
## Audio do motor do Bionix (V0.16.23: motor sintetizado por script), bus de efeitos e perfil de musica do Desvio Logico.
##
## 3 camadas (DLEngineSynth): ACELERACAO, EQUILIBRIO e CRUZEIRO. Tocam juntas, no mesmo tom, durante a rodada inteira;
## so o volume de cada uma muda, de forma continua. Entradas lidas do proprio jogo (nada fixo em segundos de arquivo):
##   - velocidade do velocimetro / velocidade maxima da dificuldade  -> tom (rotacao)
##   - tempo decorrido / duracao da aceleracao da dificuldade        -> acelerador -> qual camada domina
## Por isso, mudar ENGINE_ACCELERATION_DURATION_BY_DIFFICULTY ou BIONIX_MAX_SPEED_KMH no DLConfig ja reajusta o som.

var g: DesvioLogicoGame

func _init(game: DesvioLogicoGame) -> void:
	g = game

# ---- estado ----
var engine_players: Array[AudioStreamPlayer] = []
var engine_acceleration_active: bool = false   # compatibilidade: estado ACELERACAO ativo
var engine_loop_active: bool = false           # compatibilidade: estado CRUZEIRO ativo
var _duck_state: bool = false
var _running: bool = false                     # motor ligado (rodada em andamento)
var _playing: bool = false                     # players ja receberam play()
var _last_us: int = 0
var _pitch_s: float = 1.0
var _throttle_s: float = 1.0
var _master_s: float = 0.0
var _gains_s: Array[float] = [1.0, 0.0, 0.0]
var _applied_pitch: float = -1.0
var _applied_db: Array[float] = [-999.0, -999.0, -999.0]
var _wobble_t: float = 0.0
var _check_ms: int = 0

func _configure_desvio_music_audio_profile() -> void:
	if not g.has_node("/root/AudioManager"):
		return
	if AudioManager.has_method("apply_desvio_music_profile"):
		AudioManager.apply_desvio_music_profile(true)
	if AudioManager.has_method("set_music_volume_offset_db"):
		AudioManager.set_music_volume_offset_db(DLConfig.DESVIO_MUSIC_VOLUME_DB)

func _clear_desvio_music_audio_profile() -> void:
	if not g.has_node("/root/AudioManager"):
		return
	if AudioManager.has_method("apply_desvio_music_profile"):
		AudioManager.apply_desvio_music_profile(false)
	elif AudioManager.has_method("clear_music_volume_offset"):
		AudioManager.clear_music_volume_offset()

# ---------------------------------------------------------------------------------------------
# CONSTRUCAO
# ---------------------------------------------------------------------------------------------

func _build_engine_audio() -> void:
	# Players proprios no Master (sem bus novo, sem AudioManager). Modo Stream (loop nativo do engine): no Godot 4.5
	# o modo Sample do navegador recria o buffer a cada volta do loop e corta o som (ver V0.14.6).
	engine_players.clear()
	for kind in range(DLEngineSynth.LAYER_COUNT):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = DLEngineSynth.LAYER_NAMES[kind]
		player.bus = &"Master"
		player.volume_db = -80.0
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		g.add_child(player)
		engine_players.append(player)
	# As camadas sao geradas uma por quadro (evita um engasgo unico no navegador). Ficam em cache: nas proximas
	# rodadas e minigames ja estao prontas e o preenchimento e imediato.
	_fill_streams_async()

func _fill_streams_async() -> void:
	for kind in range(DLEngineSynth.LAYER_COUNT):
		if not DLEngineSynth.has_layer(kind):
			await g.get_tree().process_frame
			if not is_instance_valid(g) or not g.is_inside_tree():
				return
		if kind < engine_players.size() and is_instance_valid(engine_players[kind]):
			engine_players[kind].stream = DLEngineSynth.get_layer(kind)

func _streams_ready() -> bool:
	if engine_players.size() < DLEngineSynth.LAYER_COUNT:
		return false
	for player: AudioStreamPlayer in engine_players:
		if player == null or not is_instance_valid(player) or player.stream == null:
			return false
	return true

# ---------------------------------------------------------------------------------------------
# CONTROLE (mesmos nomes de antes: o DesvioLogico.gd nao precisa mudar)
# ---------------------------------------------------------------------------------------------

func _start_engine_acceleration_audio() -> void:
	_stop_engine_audio()
	_running = true
	engine_acceleration_active = true
	engine_loop_active = false
	_set_engine_music_duck(true)
	_reset_smoothing()
	_try_start_players()

func _start_engine_loop_audio() -> void:
	# Aceleracao -> cruzeiro NAO troca de som: as camadas ja tocam juntas e o acelerador ja chegou ao cruzeiro.
	engine_acceleration_active = false
	engine_loop_active = true
	_set_engine_music_duck(true)
	if not _running:
		_running = true
		_reset_smoothing()
		_try_start_players()

func _stop_engine_audio() -> void:
	_running = false
	_playing = false
	engine_acceleration_active = false
	engine_loop_active = false
	_set_engine_music_duck(false)
	for player: AudioStreamPlayer in engine_players:
		if player != null and is_instance_valid(player):
			player.stop()
			player.volume_db = -80.0
	_applied_pitch = -1.0
	_applied_db = [-999.0, -999.0, -999.0]

func _set_engine_audio_paused(paused: bool) -> void:
	# ATENCAO (bug V0.16.23 corrigido na 0.16.24): no Godot 4.5 um player com stream_paused = true passa a reportar
	# playing = false. Por isso NAO se pode filtrar por player.playing aqui: quem decide e o NOSSO estado (_playing).
	if _playing:
		for player: AudioStreamPlayer in engine_players:
			if player != null and is_instance_valid(player) and player.stream_paused != paused:
				player.stream_paused = paused
	if paused:
		_set_engine_music_duck(false)
	elif _running:
		_set_engine_music_duck(true)
		_last_us = Time.get_ticks_usec()

func _set_engine_music_duck(active: bool) -> void:
	# Sem ducking e sem trabalho repetido. So age quando o estado muda.
	if active == _duck_state:
		return
	_duck_state = active
	if not g.has_node("/root/AudioManager"):
		return
	if active:
		_configure_desvio_music_audio_profile()
	else:
		AudioManager.clear_music_duck()

func _reset_smoothing() -> void:
	var profile: Dictionary = _profile()
	var weights: Vector3 = DLEngineSynth.layer_weights(1.0)
	_pitch_s = float(profile["pitch_idle"])
	_throttle_s = 1.0
	_master_s = 0.0
	_gains_s = [weights.x, weights.y, weights.z]
	_wobble_t = 0.0
	_last_us = Time.get_ticks_usec()
	_applied_pitch = -1.0
	_applied_db = [-999.0, -999.0, -999.0]

func _try_start_players() -> bool:
	if not _running or _playing:
		return _playing
	if not _streams_ready():
		return false
	# As 3 camadas partem no MESMO quadro e com o mesmo tom: ficam alinhadas amostra a amostra.
	_apply_levels(true)
	for player: AudioStreamPlayer in engine_players:
		player.stream_paused = false
		player.play()
	_playing = true
	return true

# ---------------------------------------------------------------------------------------------
# ATUALIZACAO (todo quadro; so toca em propriedade do player quando o valor mudou de forma audivel)
# ---------------------------------------------------------------------------------------------

func _ensure_engine_audio_state() -> void:
	if g.gameplay_paused:
		return
	var in_motion: bool = g.state == DLConfig.STATE_ACCELERATION or g.state == DLConfig.STATE_DRIVE
	if not (in_motion and _running):
		_set_engine_music_duck(false)
		return
	_set_engine_music_duck(true)
	if not _playing:
		if not _try_start_players():
			return
	var now_us: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now_us - _last_us) / 1000000.0, 0.0005, 0.05)
	_last_us = now_us
	_update_model(dt)
	_apply_levels(false)
	# Rede de seguranca (4x por segundo): o jogo NAO esta pausado, entao nenhuma camada pode ficar pausada nem parada
	# (aba do navegador, menu de configuracoes, qualquer outro codigo). Religa sem reiniciar o motor.
	var now_ms: int = now_us / 1000
	if now_ms >= _check_ms:
		_check_ms = now_ms + 250
		for player: AudioStreamPlayer in engine_players:
			if player.stream_paused:
				player.stream_paused = false
			elif not player.playing:
				player.play()

func _profile() -> Dictionary:
	var table: Dictionary = DLConfig.ENGINE_SOUND_PROFILE_BY_DIFFICULTY
	return table.get(g.difficulty, table["normal"]) as Dictionary

## Alvo do acelerador (1 = pe fundo) a partir do que o jogo esta fazendo agora.
func _throttle_target(speed_ratio: float) -> float:
	var cruise: float = DLConfig.ENGINE_THROTTLE_CRUISE
	if g.state == DLConfig.STATE_ACCELERATION:
		var raw: float = clampf(g.acceleration_elapsed / maxf(g.acceleration_duration, 0.01), 0.0, 1.0)
		var relief: float = smoothstep(DLConfig.ENGINE_BALANCE_START_RATIO, DLConfig.ENGINE_BALANCE_END_RATIO, raw)
		return lerpf(1.0, cruise, relief)
	# Cruzeiro; na freada final o pe sai do acelerador junto com a velocidade.
	var decel: float = clampf(speed_ratio / 0.965, 0.0, 1.0)
	return cruise * smoothstep(0.30, 0.98, decel)

func _update_model(dt: float) -> void:
	var max_speed: float = maxf(g._bionix_max_speed_kmh(), 1.0)
	var speed_ratio: float = clampf(g._bionix_current_speed_kmh() / max_speed, 0.0, 1.0)
	var k_pitch: float = 1.0 - exp(-dt / maxf(DLConfig.ENGINE_SMOOTH_PITCH_S, 0.001))
	var k_gain: float = 1.0 - exp(-dt / maxf(DLConfig.ENGINE_SMOOTH_GAIN_S, 0.001))
	var profile: Dictionary = _profile()
	var rpm: float = DLEngineSynth.rpm_for_speed(speed_ratio, float(profile["cruise_rpm"]), DLConfig.ENGINE_RPM_CURVE)
	var pitch_target: float = lerpf(float(profile["pitch_idle"]), float(profile["pitch_top"]), rpm)
	_wobble_t += dt
	var wobble: float = 0.6 * sin(_wobble_t * 7.3) + 0.4 * sin(_wobble_t * 17.1 + 1.7)
	pitch_target *= 1.0 + DLConfig.ENGINE_WOBBLE_PITCH * wobble
	_pitch_s = lerpf(_pitch_s, pitch_target, k_pitch)
	_throttle_s = lerpf(_throttle_s, _throttle_target(speed_ratio), 1.0 - exp(-dt / 0.10))
	var weights: Vector3 = DLEngineSynth.layer_weights(_throttle_s)
	_gains_s[0] = lerpf(_gains_s[0], weights.x, k_gain)
	_gains_s[1] = lerpf(_gains_s[1], weights.y, k_gain)
	_gains_s[2] = lerpf(_gains_s[2], weights.z, k_gain)
	# Volume geral: cresce com a rotacao e com a carga; some na freada final (o carro para = silencio).
	var rpm_n: float = rpm / maxf(float(profile["cruise_rpm"]), 0.01)
	var load_gain: float = lerpf(DLConfig.ENGINE_LOAD_VOLUME_MIN, 1.0, clampf(_throttle_s, 0.0, 1.0))
	var master_target: float = (0.55 + 0.45 * clampf(rpm_n, 0.0, 1.0)) * load_gain
	master_target *= 1.0 + DLConfig.ENGINE_WOBBLE_VOLUME * (0.5 * sin(_wobble_t * 4.1 + 0.6) + 0.5 * sin(_wobble_t * 9.7))
	if g.state == DLConfig.STATE_DRIVE:
		master_target *= smoothstep(0.0, DLConfig.ENGINE_STOP_FADE_SPEED_RATIO, speed_ratio)
	# Entrada suave ao ligar o motor (sem clique) e saida suave na freada.
	_master_s = lerpf(_master_s, master_target, 1.0 - exp(-dt / 0.09))

func _apply_levels(force: bool) -> void:
	if engine_players.size() < DLEngineSynth.LAYER_COUNT:
		return
	var sfx_db: float = linear_to_db(maxf(_current_sfx_volume(), 0.0001))
	var muted: bool = _current_sfx_volume() <= 0.001
	if force or absf(_pitch_s - _applied_pitch) > 0.0005:
		_applied_pitch = _pitch_s
		for player: AudioStreamPlayer in engine_players:
			player.pitch_scale = maxf(_pitch_s, 0.05)
	for kind in range(DLEngineSynth.LAYER_COUNT):
		var gain: float = maxf(_gains_s[kind] * _master_s, 0.00001)
		var trim: float = float(DLConfig.ENGINE_LAYER_TRIM_DB[kind])
		var db: float = -80.0 if muted else clampf(linear_to_db(gain) + DLConfig.ENGINE_SOUND_VOLUME_DB + trim + sfx_db, -80.0, 0.0)
		if force or absf(db - _applied_db[kind]) > 0.05:
			_applied_db[kind] = db
			engine_players[kind].volume_db = db

func _current_sfx_volume() -> float:
	if g.has_node("/root/SettingsManager"):
		return clampf(SettingsManager.get_sfx_volume(), 0.0, 1.0)
	return 1.0
