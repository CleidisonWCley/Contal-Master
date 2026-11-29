extends Node

const MUSIC := {
	"menu": Paths.MUSIC_MENU,
	"loop_start": Paths.MUSIC_LOOP_START,
	"intro_jornada": Paths.MUSIC_INTRO_JORNADA,
	"musica_show_do_bilhao": Paths.MUSIC_SHOW_DO_BILHAO,
	"musica_batalha_naval": Paths.MUSIC_BATALHA_NAVAL,
	"musica_maleta_certa": Paths.MUSIC_MALETA_CERTA,
	"musica_rodada_bonus": Paths.MUSIC_RODADA_BONUS,
	"musica_perseguicao": Paths.MUSIC_PERSEGUICAO,
	"musica_forca_tecnica": Paths.MUSIC_FORCA_TECNICA,
	"musica_stop": Paths.MUSIC_STOP,
	"desvio_logico": Paths.MUSIC_DESVIO_LOGICO,
	"musica_final": Paths.MUSIC_FINAL
}

## V0.12: musica de cada minigame da campanha (chave = key de GameManager.PHASES). A transicao toca a musica
## do PROPRIO minigame (em vez do "loop_start" generico) e ela segue sem corte quando o minigame comeca,
## porque play_music() ignora a chamada se a mesma musica ja esta tocando.
const PHASE_MUSIC := {
	"show_do_bilhao": "musica_show_do_bilhao",
	"batalha_naval": "musica_batalha_naval",
	"maleta_certa": "musica_maleta_certa",
	"roleta_risco": "musica_rodada_bonus",
	"perseguicao": "musica_perseguicao",
	"forca_tecnica": "musica_forca_tecnica",
	"stop": "musica_stop",
	"desvio_logico": "desvio_logico"
}

const SFX := {
	"click": Paths.SFX_CLICK,
	"correto": Paths.SFX_CORRECT,
	"errado": Paths.SFX_WRONG,
	"explosion": Paths.SFX_EXPLOSION,
	"roleta": Paths.SFX_ROULETTE,
	"conquista": Paths.SFX_ACHIEVEMENT,
	"porta": Paths.SFX_DOOR
}

# V0.14.1 (web): UM unico player de musica, pool fixo de efeitos (sem criar/liberar nos a cada som),
# cache de streams, NENHUMA chamada ao AudioServer em loop e nenhum bus criado em tempo de execucao.
# A musica do Desvio Logico e as dos outros jogos passam pelo mesmo caminho (Master): nao existe mais
# "perfil" que possa derrubar as demais. Um watchdog religa a musica se o navegador a interromper.
const DESVIO_MUSIC_VOLUME_OFFSET_DB := 0.0
const SFX_POOL_SIZE := 8
const WATCHDOG_INTERVAL := 0.75
const WATCHDOG_MAX_RESTARTS := 8

var music_player: AudioStreamPlayer
var current_music_key: String = ""
var music_volume_offset_db: float = 0.0
var desvio_music_profile_active: bool = false

var _wants_music: bool = false
var _suspended: bool = false
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _sfx_next: int = 0
var _watchdog_timer: float = 0.0
var _watchdog_restarts: int = 0
var _last_music_db: float = 999.0
var _tempo_target: float = 1.0
var _tempo_speed: float = 0.0  # variacao de pitch_scale por segundo

## V0.15.6: efeitos aquecidos no inicio (o 1o clique/conquista nao carrega arquivo na hora), anti-rajada por efeito e
## cache das ultimas musicas (voltar a uma musica recente nao le/decodifica o arquivo de novo = sem engasgo na troca).
const SFX_MIN_GAP_MSEC := 35
const MUSIC_CACHE_SIZE := 3
var _sfx_last_msec: Dictionary = {}
var _music_cache: Dictionary = {}
var _music_cache_order: Array[String] = []

## V0.16.21 - FADES DE MUSICA.
## Fade-in: a musica nasce em silencio e sobe ate o volume do jogador. O progresso acompanha a POSICAO REAL de
## reproducao (nao o relogio): no navegador o audio so comeca no 1o toque do jogador, e o fade nao pode acabar antes disso.
## Fade-out: acompanha o relogio real. Curva de volume = progresso^2 (suave ao ouvido). Trocar de musica = a atual
## sai (MUSIC_FADE_OUT_SECONDS) e a nova entra (fade-in). Para ajustar o gosto, mexa so nestas constantes.
const MUSIC_FADE_IN_SECONDS := 1.5
const MUSIC_FADE_IN_MENU_SECONDS := 2.5   # entrada do lobby/menu
const MUSIC_FADE_OUT_SECONDS := 0.8
const MUSIC_FADE_IN_STALL_SECONDS := 8.0  # trava de seguranca: posicao parada por 8 s -> libera o volume (nunca fica mudo)

## V0.16.22 - AJUSTES POR FAIXA (opcional: faixa fora destas tabelas toca exatamente como sempre).
## MUSIC_TEMPO: andamento (pitch_scale; 1.0 = original; ate ~1.12 soa como "mais animada", tom sobe junto).
## MUSIC_START_OFFSET: segundo em que a faixa COMECA ao ser iniciada e para onde o LOOP volta (pula introducao lenta).
## MUSIC_FADE_IN_BY_KEY: duracao do fade-in da faixa (padrao: MUSIC_FADE_IN_SECONDS).
## loop_start: introducao suave de 20,0 s (8 compassos a 96 BPM); a musica "entra" de verdade aos 20,0 s. Ela toca no Arquivo
## da Equipe e no modo livre (telas de passagem rapida, onde so se ouviria a introducao). x1.12 = ~107,6 BPM (o menu tem ~108).
const MUSIC_TEMPO := {"loop_start": 1.12}
const MUSIC_START_OFFSET := {"loop_start": 20.0}
const MUSIC_FADE_IN_BY_KEY := {"menu": MUSIC_FADE_IN_MENU_SECONDS, "loop_start": 1.0}
enum MusicFade { NONE, IN_BY_PLAYBACK, IN_BY_CLOCK, OUT }
var _fade_mode: int = MusicFade.NONE
var _fade_pos: float = 1.0                # 0..1; ganho linear = pos^2
var _fade_len: float = 1.0
var _fade_clock_msec: int = 0
var _fade_started_msec: int = 0
var _pending_key: String = ""             # musica que entra quando a atual terminar de sair
var _pending_stream: AudioStream = null
var _pending_fade_in: float = MUSIC_FADE_IN_SECONDS
var _music_start_offset: float = 0.0      # onde a faixa atual comecou (MUSIC_START_OFFSET)

## V0.16.21 - SOM CONTROLADO PELO JOGO (1 por vez). Volume e tom sao ajustados quadro a quadro por quem o inicia
## (ex.: a roleta acompanha a desaceleracao da roda). Se o dono parar de atualizar (cena saiu/travou), sai sozinho.
const CTL_STALE_SECONDS := 0.5
var _ctl_player: AudioStreamPlayer
var _ctl_active: bool = false
var _ctl_gain: float = 0.0
var _ctl_pitch: float = 1.0
var _ctl_fading_out: bool = false
var _ctl_fade_rate: float = 0.0
var _ctl_stale: float = 0.0

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	# V0.14.6: musica longa em modo Stream. No modo Sample (padrao web) o Godot 4.5 decodifica a
	# faixa INTEIRA (30 a 118 MB em float32 estereo, x3 copias no registro) e duplica o buffer a cada
	# reinicio; isso derruba abas em aparelhos fracos. Stream decodifica aos poucos.
	music_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music_player)
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPool_%d" % i
		# Cliques precisam soar tambem com o jogo pausado.
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_pool.append(player)
	# V0.16.21: player do som controlado. Modo Stream = volume e tom mudam ao vivo igual em todas as plataformas
	# (no modo Sample da web nao ha essa garantia). Pausavel de proposito: pausa junto com o jogo.
	_ctl_player = AudioStreamPlayer.new()
	_ctl_player.name = "ControlledSfx"
	_ctl_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_ctl_player)
	_apply_volumes()
	if has_node("/root/SettingsManager"):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	_prewarm_sfx.call_deferred()


## Carrega os efeitos curtos, um por quadro, logo apos o jogo abrir (fora de qualquer momento de jogo).
func _prewarm_sfx() -> void:
	for key in SFX.keys():
		if not is_inside_tree():
			return
		if not _sfx_cache.has(key):
			var stream: AudioStream = load(SFX[key]) as AudioStream
			if stream != null:
				_sfx_cache[key] = stream
		await get_tree().process_frame

func _process(delta: float) -> void:
	_update_tempo(delta)
	_update_music_fade()
	_update_controlled_sfx(delta)
	# Watchdog: se a musica deveria estar tocando e parou (web/aba/contexto de audio), religa.
	_watchdog_timer += delta
	if _watchdog_timer < WATCHDOG_INTERVAL:
		return
	_watchdog_timer = 0.0
	if not _wants_music or _suspended or get_tree().paused or music_player.stream == null:
		return
	if music_player.playing:
		_watchdog_restarts = 0
		return
	if _watchdog_restarts >= WATCHDOG_MAX_RESTARTS:
		return
	_watchdog_restarts += 1
	if music_player.stream_paused:
		music_player.stream_paused = false
	music_player.play(_music_start_offset)

func _on_settings_changed(_settings: Dictionary) -> void:
	_apply_volumes()
	if _ctl_active:
		_apply_ctl()

func _apply_volumes() -> void:
	if music_player == null:
		return
	var base_volume_db: float = 0.0
	if has_node("/root/SettingsManager"):
		base_volume_db = _volume_to_db(SettingsManager.get_music_volume())
	var target: float = clampf(base_volume_db + music_volume_offset_db + _music_fade_db(), -80.0, 6.0)
	if is_equal_approx(target, _last_music_db):
		return
	_last_music_db = target
	music_player.volume_db = target

func _volume_to_db(value: float) -> float:
	value = clamp(value, 0.0, 1.0)
	if value <= 0.001:
		return -80.0
	return linear_to_db(value)

## Chave de musica (MUSIC) do minigame; "menu" se a fase nao tiver musica propria (a "loop_start" e das telas de passagem rapida).
func music_key_for_phase(phase_key: String) -> String:
	return str(PHASE_MUSIC.get(phase_key, "menu"))

func play_music(key: String, force_restart: bool = false) -> void:
	if not MUSIC.has(key):
		push_warning("Música não mapeada: %s" % key)
		return
	_wants_music = true
	var audible: bool = music_player.playing and current_music_key != ""
	if not force_restart and audible and current_music_key == key:
		# Ja e a musica atual. Se ela estava saindo (troca ou parada pedida), cancela a saida e volta a subir.
		if _fade_mode == MusicFade.OUT:
			_clear_pending()
			_begin_music_fade_in_by_clock(MUSIC_FADE_IN_SECONDS)
		return
	if not force_restart and _pending_key == key:
		return
	var stream: AudioStream = _music_cache.get(key, null) as AudioStream
	if stream == null:
		var stream_resource: Resource = load(MUSIC[key])
		if stream_resource == null or not stream_resource is AudioStream:
			push_warning("Arquivo de música inválido: %s" % MUSIC[key])
			return
		stream = stream_resource as AudioStream
		_remember_music(key, stream)
	_enable_music_loop(stream, key)
	var fade_in_seconds: float = float(MUSIC_FADE_IN_BY_KEY.get(key, MUSIC_FADE_IN_SECONDS))
	# Outra musica tocando: ela SAI primeiro (fade-out) e a nova entra depois (fade-in). Sem corte seco.
	if audible and current_music_key != key and _can_fade() and _fade_pos > 0.02:
		_pending_key = key
		_pending_stream = stream
		_pending_fade_in = fade_in_seconds
		if _fade_mode != MusicFade.OUT:   # ja saindo (ex.: fim de minigame): segue na mesma curva, sem reiniciar
			_begin_music_fade_out(MUSIC_FADE_OUT_SECONDS)
		return
	_start_music_now(key, stream, fade_in_seconds)

## Troca de verdade a faixa e comeca em silencio (fade-in). O volume ja esta em silencio ANTES do play().
func _start_music_now(key: String, stream: AudioStream, fade_in_seconds: float) -> void:
	_clear_pending()
	current_music_key = key
	_watchdog_restarts = 0
	music_player.stop()
	if music_player.stream_paused:
		music_player.stream_paused = false
	music_player.stream = stream
	var base_tempo: float = float(MUSIC_TEMPO.get(key, 1.0))
	if not is_equal_approx(music_player.pitch_scale, base_tempo) or not is_equal_approx(_tempo_target, base_tempo):
		set_music_tempo(base_tempo, 0.0)
	apply_desvio_music_profile(key == "desvio_logico")
	_music_start_offset = float(MUSIC_START_OFFSET.get(key, 0.0))
	_begin_music_fade_in_by_playback(fade_in_seconds)
	music_player.play(_music_start_offset)

## So faz fade quando ele vai ser visto/ouvido: jogo pausado ou aba suspensa congelam o relogio dos fades.
func _can_fade() -> bool:
	return not _suspended and not get_tree().paused

func _clear_pending() -> void:
	_pending_key = ""
	_pending_stream = null

func _music_fade_db() -> float:
	if _fade_pos >= 0.999:
		return 0.0
	return maxf(linear_to_db(maxf(_fade_pos * _fade_pos, 0.00001)), -80.0)

func _begin_music_fade_in_by_playback(seconds: float) -> void:
	_fade_mode = MusicFade.IN_BY_PLAYBACK
	_fade_len = maxf(seconds, 0.05)
	_fade_pos = 0.0
	_fade_started_msec = Time.get_ticks_msec()
	_fade_clock_msec = _fade_started_msec
	_apply_volumes()

func _begin_music_fade_in_by_clock(seconds: float) -> void:
	_fade_mode = MusicFade.IN_BY_CLOCK
	_fade_len = maxf(seconds, 0.05)
	_fade_clock_msec = Time.get_ticks_msec()

func _begin_music_fade_out(seconds: float) -> void:
	_fade_mode = MusicFade.OUT
	_fade_len = maxf(seconds, 0.05)
	_fade_clock_msec = Time.get_ticks_msec()

func _update_music_fade() -> void:
	if _fade_mode == MusicFade.NONE or music_player == null:
		return
	var now: int = Time.get_ticks_msec()
	var dt: float = float(now - _fade_clock_msec) / 1000.0
	_fade_clock_msec = now
	match _fade_mode:
		MusicFade.IN_BY_PLAYBACK:
			var play_pos: float = music_player.get_playback_position() if music_player.playing else 0.0
			# Posicao relativa ao ponto de partida da faixa (ela pode comecar no meio: MUSIC_START_OFFSET).
			# Se a plataforma ja devolver a posicao relativa (< offset), usa como veio.
			if play_pos >= _music_start_offset - 0.001:
				play_pos -= _music_start_offset
			_fade_pos = maxf(_fade_pos, clampf(play_pos / _fade_len, 0.0, 1.0))
			if _fade_pos < 1.0 and play_pos < 0.05 and float(now - _fade_started_msec) / 1000.0 > MUSIC_FADE_IN_STALL_SECONDS:
				_fade_pos = 1.0   # a posicao nao anda (plataforma sem esse dado): melhor tocar do que ficar mudo
		MusicFade.IN_BY_CLOCK:
			_fade_pos = minf(1.0, _fade_pos + dt / _fade_len)
		MusicFade.OUT:
			_fade_pos = maxf(0.0, _fade_pos - dt / _fade_len)
	if _fade_mode == MusicFade.OUT:
		if _fade_pos <= 0.0:
			_finish_music_fade_out()
			return
	elif _fade_pos >= 1.0:
		_fade_mode = MusicFade.NONE
	_apply_volumes()

func _finish_music_fade_out() -> void:
	_fade_mode = MusicFade.NONE
	if _pending_key != "" and _pending_stream != null:
		var next_key: String = _pending_key
		var next_stream: AudioStream = _pending_stream
		var next_fade_in: float = _pending_fade_in
		_start_music_now(next_key, next_stream, next_fade_in)
		return
	_clear_pending()
	current_music_key = ""
	music_player.stop()
	set_music_tempo(1.0, 0.0)
	apply_desvio_music_profile(false)
	_fade_pos = 1.0
	_apply_volumes()

func _remember_music(key: String, stream: AudioStream) -> void:
	_music_cache[key] = stream
	_music_cache_order.erase(key)
	_music_cache_order.append(key)
	while _music_cache_order.size() > MUSIC_CACHE_SIZE:
		var oldest: String = _music_cache_order.pop_front()
		if oldest != current_music_key:
			_music_cache.erase(oldest)


func _enable_music_loop(stream: AudioStream, key: String = "") -> void:
	var loop_start_s: float = float(MUSIC_START_OFFSET.get(key, 0.0))   # o loop volta ao ponto de partida, nao a introducao
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
		(stream as AudioStreamOggVorbis).loop_offset = loop_start_s
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
		(stream as AudioStreamMP3).loop_offset = loop_start_s
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD

## Ritmo da musica (1.0 = normal). Troca de forma suave em glide_seconds. Em Godot o pitch_scale muda
## velocidade e tom juntos; com passos pequenos (ate ~1.12) soa como "musica mais animada".
func set_music_tempo(scale: float, glide_seconds: float = 2.0) -> void:
	_tempo_target = clampf(scale, 0.5, 1.5)
	if glide_seconds <= 0.01 or music_player == null:
		_tempo_speed = 0.0
		if music_player != null:
			music_player.pitch_scale = _tempo_target
		return
	_tempo_speed = absf(_tempo_target - music_player.pitch_scale) / glide_seconds

func _update_tempo(delta: float) -> void:
	if music_player == null or _tempo_speed <= 0.0:
		return
	music_player.pitch_scale = move_toward(music_player.pitch_scale, _tempo_target, _tempo_speed * delta)
	if is_equal_approx(music_player.pitch_scale, _tempo_target):
		music_player.pitch_scale = _tempo_target
		_tempo_speed = 0.0

func set_music_volume_offset_db(offset_db: float) -> void:
	if is_equal_approx(offset_db, music_volume_offset_db):
		return
	music_volume_offset_db = offset_db
	_apply_volumes()

func clear_music_volume_offset() -> void:
	set_music_volume_offset_db(0.0)

func clear_music_duck() -> void:
	# Compatibilidade: sem ducking. So reaplica o volume atual (barato, so age se mudou).
	_apply_volumes()

## Compatibilidade com o Desvio Logico: agora so ajusta o offset de volume (sem bus, sem AudioServer).
func apply_desvio_music_profile(active: bool) -> void:
	desvio_music_profile_active = active
	set_music_volume_offset_db(DESVIO_MUSIC_VOLUME_OFFSET_DB if active else 0.0)

## Compatibilidade (loops antigos de motor): nao ha mais loops no AudioManager.
func stop_loop_sfx(_loop_id: String) -> void:
	return

## fade_seconds = 0 (padrao): para na hora, como sempre. > 0: a musica SAI aos poucos e para no fim do fade.
func stop_music(fade_seconds: float = 0.0) -> void:
	_wants_music = false
	_clear_pending()
	if fade_seconds > 0.0 and music_player != null and music_player.playing and _can_fade() and _fade_pos > 0.02:
		_begin_music_fade_out(fade_seconds)
		return
	_fade_mode = MusicFade.NONE
	_fade_pos = 1.0
	set_music_tempo(1.0, 0.0)
	current_music_key = ""
	apply_desvio_music_profile(false)
	if music_player != null:
		music_player.stop()

## Saida suave da musica (fim de minigame). Atalho de stop_music(fade).
func fade_out_music(seconds: float = MUSIC_FADE_OUT_SECONDS) -> void:
	stop_music(seconds)

func stop_all_sfx() -> void:
	for player in _sfx_pool:
		player.stop()
	_end_controlled_sfx()

## Aba escondida / pagina fechando (WebBridge): pausa e retoma a musica sem perder a posicao.
func set_suspended(value: bool) -> void:
	_suspended = value
	if music_player != null and music_player.stream_paused != value:
		music_player.stream_paused = value
	if _ctl_player != null and _ctl_player.stream_paused != value:
		_ctl_player.stream_paused = value
	if not value:
		_watchdog_timer = WATCHDOG_INTERVAL

func play_sfx(key: String) -> void:
	if _suspended:
		return
	if not SFX.has(key):
		push_warning("Efeito sonoro não mapeado: %s" % key)
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - int(_sfx_last_msec.get(key, -1000)) < SFX_MIN_GAP_MSEC:
		return   # rajada do mesmo efeito (duplo clique/evento duplicado): um so soa
	_sfx_last_msec[key] = now_msec
	var stream: AudioStream = _sfx_cache.get(key, null) as AudioStream
	if stream == null:
		stream = load(SFX[key]) as AudioStream
		if stream == null:
			push_warning("Arquivo de efeito não encontrado: %s" % SFX[key])
			return
		_sfx_cache[key] = stream
	var player: AudioStreamPlayer = _next_sfx_player()
	player.stream = stream
	if has_node("/root/SettingsManager"):
		player.volume_db = _volume_to_db(SettingsManager.get_sfx_volume())
	player.play()

func _next_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_pool:
		if not player.playing:
			return player
	var chosen: AudioStreamPlayer = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	return chosen

# ---------------------------------------------------------------- V0.16.21: som controlado pelo jogo
## Inicia o efeito `key` do inicio, com ganho (0..1) e tom iniciais. Um por vez: iniciar outro substitui o atual.
func start_controlled_sfx(key: String, gain: float = 1.0, pitch: float = 1.0) -> void:
	if _suspended or _ctl_player == null:
		return
	if not SFX.has(key):
		push_warning("Efeito sonoro não mapeado: %s" % key)
		return
	var stream: AudioStream = _sfx_cache.get(key, null) as AudioStream
	if stream == null:
		stream = load(SFX[key]) as AudioStream
		if stream == null:
			push_warning("Arquivo de efeito não encontrado: %s" % SFX[key])
			return
		_sfx_cache[key] = stream
	_ctl_player.stop()
	_ctl_player.stream_paused = false
	_ctl_player.stream = stream
	_ctl_gain = clampf(gain, 0.0, 1.0)
	_ctl_pitch = clampf(pitch, 0.1, 4.0)
	_ctl_active = true
	_ctl_fading_out = false
	_ctl_stale = 0.0
	_apply_ctl()   # volume/tom certos ANTES do play(): sem estalo nem pico no primeiro quadro
	_ctl_player.play()

## Ajusta volume (0..1, linear) e tom do som controlado. Chame todo quadro enquanto ele deve soar.
func set_controlled_sfx(gain: float, pitch: float = 1.0) -> void:
	if not _ctl_active or _ctl_fading_out:
		return
	_ctl_stale = 0.0
	_ctl_gain = clampf(gain, 0.0, 1.0)
	_ctl_pitch = clampf(pitch, 0.1, 4.0)
	_apply_ctl()

## Termina o som controlado com uma saida curta (sem corte seco). 0 = para na hora.
func stop_controlled_sfx(fade_seconds: float = 0.15) -> void:
	if not _ctl_active:
		return
	if fade_seconds <= 0.01 or _ctl_gain <= 0.001:
		_end_controlled_sfx()
		return
	_ctl_fading_out = true
	_ctl_fade_rate = _ctl_gain / fade_seconds

func _apply_ctl() -> void:
	if _ctl_player == null:
		return
	var base_db: float = 0.0
	if has_node("/root/SettingsManager"):
		base_db = _volume_to_db(SettingsManager.get_sfx_volume())
	var gain_db: float = linear_to_db(_ctl_gain) if _ctl_gain > 0.0001 else -80.0
	_ctl_player.volume_db = clampf(base_db + gain_db, -80.0, 6.0)
	_ctl_player.pitch_scale = _ctl_pitch

func _end_controlled_sfx() -> void:
	_ctl_active = false
	_ctl_fading_out = false
	if _ctl_player != null:
		_ctl_player.stop()

func _update_controlled_sfx(delta: float) -> void:
	if not _ctl_active:
		return
	if _ctl_fading_out:
		_ctl_gain = maxf(0.0, _ctl_gain - _ctl_fade_rate * delta)
		_apply_ctl()
		if _ctl_gain <= 0.0:
			_end_controlled_sfx()
		return
	# Cada quadro conta no maximo 0.1 s (um engasgo de carregamento nao derruba o som); sem update por ~5 quadros = dono sumiu.
	_ctl_stale += minf(delta, 0.1)
	if _ctl_stale > CTL_STALE_SECONDS:
		stop_controlled_sfx(0.25)
		return
	if not _ctl_player.playing and not _ctl_player.stream_paused:
		_end_controlled_sfx()   # o arquivo acabou

func play_click() -> void:
	play_sfx("click")
