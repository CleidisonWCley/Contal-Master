extends Control
var pause_menu: MinigamePause

const DynamicQuestionBank := preload("res://scripts/core/question_bank.gd")
const BACKGROUND_PATH := Paths.BG_ROLETA_RISCO
const WARNING_ICON_PATH := Paths.ICON_DANGER
const RESULT_SECONDS_BEFORE_CONTINUE := 0.25
const ORBIT_SPARK_COUNT := 18
const TENSION_SECONDS := 2.85
## Fisica do giro (usada pelo _process E pelo som: uma fonte so, para nunca sair de sincronia).
const SPIN_DECELERATION := 250.0       # graus/s^2 na fase rapida
const TENSION_START_SPEED := 160.0     # graus/s: abaixo disso a roda entra na fase de tensao

## V0.16.21 - SOM DA ROLETA SINCRONIZADO COM O GIRO (roleta.ogg: 14 s, textura plana, sem inicio/fim proprios).
## O jogo desenha a envoltoria: INICIO sobe do silencio | MEIO volume cheio | FIM acompanha a desaceleracao da roda e chega
## a ZERO exatamente quando ela para (fase rapida + TENSION_SECONDS). O tom desce junto: os tiques ficam mais espacados.
## Cronometro (depende da velocidade sorteada): a roda para entre 8,3 s e 10,1 s; o arquivo (14 s) sempre cobre.
## Para ajustar o gosto, mexa so nestas constantes.
const ROULETTE_SFX_FADE_IN_SECONDS := 0.45   # inicio: tempo para subir do silencio ao volume cheio
const ROULETTE_SFX_PLATEAU := 0.5            # meio: volume cheio ate a fase rapida passar da metade da desaceleracao (0..1)
const ROULETTE_SFX_GAIN_TENSION := 0.45      # volume (linear) ao entrar na tensao; da em diante cai ate 0
const ROULETTE_SFX_GAIN_CURVE := 1.0         # >1 = cai mais rapido no fim | <1 = segura o som ate mais perto da parada
const ROULETTE_SFX_PITCH_START := 0.92       # tom no instante do giro (sobe a 1.0 junto com o fade-in)
const ROULETTE_SFX_PITCH_SLOW := 0.85        # tom ao entrar na tensao
const ROULETTE_SFX_PITCH_END := 0.62         # tom no instante em que a roda para

const COLOR_PINK := Color(1.0, 0.02, 0.46, 1.0)
const COLOR_BLUE := Color(0.02, 0.12, 0.82, 1.0)
const COLOR_DARK_PURPLE := Color(0.16, 0.02, 0.36, 1.0)
const COLOR_GOLD := Color(1.0, 0.78, 0.16, 1.0)
const COLOR_GOOD := Color(0.28, 0.22, 0.96, 1.0)
const COLOR_BAD := Color(1.0, 0.12, 0.38, 1.0)
const PRACTICE_GOOD := "good"
const PRACTICE_BAD := "bad"
const PRACTICE_TARGET_COUNT := 16

var events: Array[Dictionary] = []
## V0.16.2 (limite dinamico): a Roleta passa a ter N giros (2/4/8/10, opcao "Duracao dos minigames").
## Cada giro monta uma roda NOVA, sem nenhum evento ja sorteado antes (nesta partida ou nas recentes).
## V0.16.4 (colega) / reaplicado na V0.16.8: a Roleta e o minigame BONUS da campanha e tem SEMPRE 1 giro, independente da
## configuracao de duracao (que vale so para Show do Bilhao, Maleta, Perseguicao, STOP e Forca). O codigo de varios giros
## ficou dormente: basta mudar FIXED_SPINS para reativar.
const FIXED_SPINS: int = 1
var spins_total: int = FIXED_SPINS
var spins_done: int = 0
var net_points_total: int = 0
var seen_event_ids: Array[String] = []
var seen_event_names: Array[String] = []
var spin_counter_label: Label
var sector_labels: Array[Label] = []
var orbit_angles: Array[float] = []
var orbit_speeds: Array[float] = []
var burst_particles: Array[Dictionary] = []

var wheel_angle: float = 0.0
var wheel_velocity: float = 0.0
var spin_start_velocity: float = 0.0     # V0.16.21: velocidade sorteada no giro (base do cronometro do som)
var spin_fast_seconds: float = 0.0       # V0.16.21: duracao da fase rapida deste giro
var _spin_audio_active: bool = false
var state: String = "ready"
var tension_elapsed: float = 0.0
var result_elapsed: float = 0.0
var points_this_stage: int = 0
var selected_event: Dictionary = {}

var low_penalty: int = -30
var high_penalty: int = -50
var low_bonus: int = 30
var high_bonus: int = 50

var background_rect: TextureRect
var wheel_canvas: Control
var root_margin: MarginContainer
var title_label: Label
var score_label: Label
var difficulty_label: Label
var status_label: Label
var spin_button: Button
var result_layer: Control
var result_title_label: Label
var result_name_label: Label
var result_description_label: Label
var result_description_scroll: ScrollContainer   # V0.16.4
var result_panel: PanelContainer
var result_impact_label: Label
var continue_button: Button

func _ready() -> void:
	randomize()
	spins_total = FIXED_SPINS
	_prepare_events()
	_build_scene()
	pause_menu = MinigamePause.attach(self)
	_connect_score_signal()
	_on_score_changed(ScoreManager.get_score())
	if has_node("/root/AudioManager"):
		AudioManager.play_music("musica_rodada_bonus")
	_set_status("Gire a roleta para revelar um imprevisto de auditoria.")
	_update_sector_label_positions()
	_request_wheel_redraw()
	# V0.10: tutorial do Julios ANTES do giro (o botao fica bloqueado pelo overlay modal).
	await TutorialManager.play(self, "roleta_risco")

func _process(delta: float) -> void:
	if _animations_enabled():
		_update_orbit(delta)
		_update_particles(delta)
	if state == "spinning":
		wheel_angle = fposmod(wheel_angle + wheel_velocity * delta, 360.0)
		wheel_velocity = move_toward(wheel_velocity, 0.0, SPIN_DECELERATION * delta)
		_update_sector_label_positions()
		if spin_start_velocity > TENSION_START_SPEED:
			var fast_ratio: float = (wheel_velocity - TENSION_START_SPEED) / (spin_start_velocity - TENSION_START_SPEED)
			var fast_time: float = (spin_start_velocity - wheel_velocity) / SPIN_DECELERATION
			_update_spin_audio(false, fast_ratio, 0.0, fast_time)
		if wheel_velocity <= TENSION_START_SPEED:
			state = "tension"
			tension_elapsed = 0.0
			wheel_velocity = randf_range(64.0, 92.0)
			_set_status("Agora vem a parte tensa... a roleta está parando devagar.")
	elif state == "tension":
		tension_elapsed += delta
		var ratio: float = clampf(tension_elapsed / TENSION_SECONDS, 0.0, 1.0)
		var slow_factor: float = pow(1.0 - ratio, 2.25)
		wheel_angle = fposmod(wheel_angle + wheel_velocity * slow_factor * delta, 360.0)
		_update_sector_label_positions()
		_update_spin_audio(true, 0.0, ratio, spin_fast_seconds + tension_elapsed)
		if tension_elapsed >= TENSION_SECONDS:
			wheel_velocity = 0.0
			_resolve_spin()
	elif state == "result":
		result_elapsed += delta
		if continue_button != null:
			continue_button.disabled = result_elapsed < RESULT_SECONDS_BEFORE_CONTINUE
	_request_wheel_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if state == "ready":
					_on_spin_pressed()
				elif state == "result" and result_elapsed >= RESULT_SECONDS_BEFORE_CONTINUE:
					_on_continue_pressed()

func _draw() -> void:
	pass

func _on_wheel_canvas_draw() -> void:
	_draw_roleta_canvas()

func _draw_roleta_canvas() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var center: Vector2 = _get_wheel_center(viewport_size)
	var radius: float = _get_wheel_radius(viewport_size)
	if _animations_enabled():
		_draw_neon_glow(center, radius)
	_draw_wheel(center, radius)
	if _animations_enabled():
		_draw_orbit_sparks(center, radius)
	_draw_pointer(center, radius)
	if _animations_enabled():
		_draw_burst_particles()

func _prepare_events() -> void:
	var diff: String = DifficultyManager.get_difficulty()
	if diff == "facil":
		low_penalty = -20
		high_penalty = -35
		low_bonus = 40
		high_bonus = 70
	elif diff == "dificil":
		low_penalty = -70
		high_penalty = -115
		low_bonus = 115
		high_bonus = 180
	else:
		low_penalty = -45
		high_penalty = -75
		low_bonus = 75
		high_bonus = 120

	events = _select_practice_events(diff, PRACTICE_TARGET_COUNT)
	if events.is_empty():
		events = _build_default_practice_events()
	events = _reorder_events_for_tension(events)

	if orbit_angles.is_empty():
		_reset_orbit_sparks()

func _reset_orbit_sparks() -> void:
	orbit_angles.clear()
	orbit_speeds.clear()
	for _i in range(ORBIT_SPARK_COUNT):
		orbit_angles.append(randf_range(0.0, TAU))
		orbit_speeds.append(randf_range(-1.25, 1.25))

func _select_practice_events(diff: String, target_count: int) -> Array[Dictionary]:
	var source: Array[Dictionary] = _build_practice_event_pool(diff)
	var history: Array = DynamicQuestionBank.get_seen_ids("roleta_risco", diff)
	var good_events: Array[Dictionary] = []
	var bad_events: Array[Dictionary] = []
	for item in source:
		var prepared: Dictionary = _prepare_practice_event(item)
		# V0.16.2: evento ja sorteado nesta partida NUNCA volta para a roda (se sobrar evento novo).
		if seen_event_ids.has(str(prepared.get("id", ""))):
			continue
		if str(prepared.get("practice", PRACTICE_BAD)) == PRACTICE_GOOD:
			good_events.append(prepared)
		else:
			bad_events.append(prepared)
	var half_count: int = int(target_count / 2)
	var selected: Array[Dictionary] = []
	selected.append_array(_pick_wheel_side(good_events, half_count, history))
	selected.append_array(_pick_wheel_side(bad_events, half_count, history))
	return selected

## Entre os candidatos, primeiro os que o jogador ainda nao viu nas partidas recentes (embaralhados);
## so se faltar, entram os vistos, dos mais antigos para os mais novos.
func _pick_wheel_side(candidates: Array[Dictionary], count: int, history: Array) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	var old: Array[Dictionary] = []
	for item in candidates:
		if history.has(str(item.get("id", ""))):
			old.append(item)
		else:
			fresh.append(item)
	fresh.shuffle()
	old.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return history.find(str(a.get("id", ""))) < history.find(str(b.get("id", ""))))
	var result: Array[Dictionary] = []
	for item in fresh:
		if result.size() >= count:
			break
		result.append(item)
	for item in old:
		if result.size() >= count:
			break
		result.append(item)
	return result

func _prepare_practice_event(raw: Dictionary) -> Dictionary:
	var practice_type: String = str(raw.get("practice", PRACTICE_BAD))
	var is_good: bool = practice_type == PRACTICE_GOOD
	var strength: String = str(raw.get("strength", "low"))
	var effect: int = low_penalty
	if is_good and strength == "high":
		effect = high_bonus
	elif is_good:
		effect = low_bonus
	elif strength == "high":
		effect = high_penalty
	# V0.16.4: sem multiplicador por N giros (1 giro = pontos originais de bonus/penalidade).
	return {
		"id": str(raw.get("id", raw.get("name", ""))),
		"name": str(raw.get("name", "Evento de revisão")),
		"effect": effect,
		"practice": practice_type,
		"description": str(raw.get("description", "Uma decisão na revisão afetou a jornada.")),
		"learning": str(raw.get("learning", "Boas práticas reduzem riscos; más práticas cobram seu preço.")),
		"color": COLOR_GOOD if is_good else COLOR_BAD
	}

func _build_practice_event_pool(_diff: String) -> Array[Dictionary]:
	var bank_events: Array[Dictionary] = DynamicQuestionBank.get_roleta_events()
	if bank_events.size() >= PRACTICE_TARGET_COUNT:
		return bank_events
	# Reserva de emergencia (so usada se o banco nao carregar): 16 eventos copiados de scripts/core/data/matriz_riscos.json.
	var pool: Array[Dictionary] = [
		{"name": "Sigilo preservado", "practice": PRACTICE_GOOD, "strength": "high", "description": "O revisor recusou comentar a revisão com um colega curioso.", "learning": "O sigilo vale em qualquer fase e permanece depois da revisão."},
		{"name": "Presente recusado", "practice": PRACTICE_GOOD, "strength": "low", "description": "Um cliente ofereceu um presente e o revisor recusou e documentou.", "learning": "Recusar e registrar evita a ameaça de interesse próprio."},
		{"name": "Revisor independente", "practice": PRACTICE_GOOD, "strength": "high", "description": "A revisora declarou o vínculo familiar e deixou o trabalho.", "learning": "Declarar e se afastar trata a ameaça de familiaridade e protege a objetividade."},
		{"name": "Equipe experiente", "practice": PRACTICE_GOOD, "strength": "low", "description": "A equipe foi montada com experiência compatível à complexidade.", "learning": "Experiência e recursos compatíveis são requisito da revisão."},
		{"name": "Plano no prazo", "practice": PRACTICE_GOOD, "strength": "high", "description": "O revisado entregou o plano de ação dentro de 30 dias.", "learning": "Cumprir prazos evita impedimentos e nova revisão no ano seguinte."},
		{"name": "Equipe supervisionada", "practice": PRACTICE_GOOD, "strength": "low", "description": "O líder revisou o trabalho dos analistas antes do relatório.", "learning": "Supervisão é responsabilidade do revisor ou do líder da equipe."},
		{"name": "Amostra completa", "practice": PRACTICE_GOOD, "strength": "high", "description": "A amostra incluiu os clientes regulados por CVM, BCB, Susep e Previc.", "learning": "Clientes regulados entram obrigatoriamente na amostra."},
		{"name": "Autorização obtida", "practice": PRACTICE_GOOD, "strength": "low", "description": "O revisado obteve a aprovação dos clientes selecionados.", "learning": "Sem aprovação do cliente, os papéis de trabalho não podem ser revistos."},
		{"name": "Revisão recíproca", "practice": PRACTICE_BAD, "strength": "high", "description": "Duas firmas combinaram revisar uma à outra.", "learning": "Revisão recíproca é vedada e compromete a imparcialidade das duas."},
		{"name": "Ação em cliente", "practice": PRACTICE_BAD, "strength": "low", "description": "O revisor analisou o cliente em que tem investimento.", "learning": "Pode haver o investimento, mas não a revisão desse cliente."},
		{"name": "Cliente captado", "practice": PRACTICE_BAD, "strength": "high", "description": "O revisor ligou a um cliente da firma revisada para oferecer serviços.", "learning": "Usar informação da revisão em benefício próprio viola o sigilo."},
		{"name": "Amizade ocultada", "practice": PRACTICE_BAD, "strength": "low", "description": "O revisor escondeu a amizade íntima com o sócio do revisado.", "learning": "Familiaridade reduz o ceticismo e deve ser declarada e tratada."},
		{"name": "Fala em rede social", "practice": PRACTICE_BAD, "strength": "high", "description": "Um membro da equipe postou que achou falhas sérias em uma firma.", "learning": "Mesmo sem citar nome, divulgar o que se viu na revisão é vedado."},
		{"name": "Autorrevisão", "practice": PRACTICE_BAD, "strength": "low", "description": "O revisor avaliou um trabalho em que já havia atuado.", "learning": "Revisar o próprio trabalho é ameaça de autorrevisão."},
		{"name": "Pressão cedida", "practice": PRACTICE_BAD, "strength": "high", "description": "O revisor suavizou apontamentos após ameaça de perder indicações.", "learning": "Ceder à intimidação compromete a objetividade e a conclusão."},
		{"name": "Equipe sem líder", "practice": PRACTICE_BAD, "strength": "low", "description": "O líder delegou tudo e não revisou o trabalho dos analistas.", "learning": "Falta de supervisão compromete a qualidade da revisão."}
	]
	return pool

func _build_default_practice_events() -> Array[Dictionary]:
	var prepared_events: Array[Dictionary] = []
	for item in _build_practice_event_pool(DifficultyManager.get_difficulty()):
		prepared_events.append(_prepare_practice_event(item))
	var result: Array[Dictionary] = []
	var limit: int = mini(prepared_events.size(), PRACTICE_TARGET_COUNT)
	for i in range(limit):
		result.append(prepared_events[i])
	return result

func _build_scene() -> void:
	_clear_scene_children()

	background_rect = TextureRect.new()
	background_rect.name = "Background"
	background_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var bg_texture: Resource = load(BACKGROUND_PATH)
	if bg_texture is Texture2D:
		background_rect.texture = bg_texture as Texture2D
	add_child(background_rect)

	var dimmer: ColorRect = ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.0, 0.0, 0.0, 0.50)
	add_child(dimmer)

	wheel_canvas = Control.new()
	wheel_canvas.name = "WheelCanvas"
	wheel_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	wheel_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_canvas.z_index = 1
	wheel_canvas.draw.connect(_on_wheel_canvas_draw)
	add_child(wheel_canvas)

	root_margin = MarginContainer.new()
	root_margin.name = "SafeArea"
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.z_index = 10
	root_margin.add_theme_constant_override("margin_left", 36)
	root_margin.add_theme_constant_override("margin_top", 22)
	root_margin.add_theme_constant_override("margin_right", 36)
	root_margin.add_theme_constant_override("margin_bottom", 22)
	add_child(root_margin)

	var main_box: VBoxContainer = VBoxContainer.new()
	main_box.name = "MainLayout"
	main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_box.add_theme_constant_override("separation", 10)
	root_margin.add_child(main_box)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 12)
	main_box.add_child(title_row)

	title_row.add_child(_create_icon(WARNING_ICON_PATH, Vector2(46, 46)))

	title_label = Label.new()
	title_label.name = "TitleLabel"
	title_label.text = "RODADA BÔNUS  ►  ROLETA DO RISCO"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(title_label, 38)
	title_label.add_theme_color_override("font_color", COLOR_GOLD)
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	title_label.add_theme_constant_override("shadow_offset_x", 3)
	title_label.add_theme_constant_override("shadow_offset_y", 3)
	title_row.add_child(title_label)

	title_row.add_child(_create_icon(WARNING_ICON_PATH, Vector2(46, 46)))

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 12)
	main_box.add_child(status_row)

	score_label = _create_chip_label("Pontuação: 0", 18, Color(0.04, 0.05, 0.12, 0.94), Color(1.0, 1.0, 1.0))
	status_row.add_child(score_label)

	difficulty_label = _create_chip_label("Dificuldade: %s" % DifficultyManager.get_label(), 18, Color(0.04, 0.05, 0.12, 0.94), Color(1.0, 1.0, 1.0))
	DifficultyManager.apply_difficulty_chip(difficulty_label, "", 18)
	status_row.add_child(difficulty_label)

	# Com 1 giro nao ha contador "GIRO x/N" (so existe se FIXED_SPINS > 1).
	if FIXED_SPINS > 1:
		spin_counter_label = _create_chip_label("GIRO 1/%d" % spins_total, 18, Color(0.04, 0.05, 0.12, 0.94), Color(1.0, 1.0, 1.0))
		status_row.add_child(spin_counter_label)

	var spacer_top: Control = Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 318)
	main_box.add_child(spacer_top)

	status_label = Label.new()
	status_label.name = "StatusLabel"
	status_label.text = "Gire a roleta para revelar sua rodada bônus."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 32)
	FontScale.set_size(status_label, 18)
	status_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0, 0.96))
	status_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	status_label.add_theme_constant_override("shadow_offset_x", 2)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.add_child(status_label)

	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.name = "ButtonRow"
	button_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 16)
	main_box.add_child(button_row)

	spin_button = Button.new()
	spin_button.name = "SpinButton"
	spin_button.text = "GIRAR!"
	spin_button.custom_minimum_size = Vector2(280, 56)
	FontScale.set_size(spin_button, 23)
	spin_button.add_theme_stylebox_override("normal", _make_button_style(Color(0.88, 0.02, 0.32, 0.98), Color(1.0, 1.0, 1.0), 3))
	spin_button.add_theme_stylebox_override("hover", _make_button_style(Color(1.0, 0.12, 0.45, 1.0), COLOR_GOLD, 3))
	spin_button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.62, 0.02, 0.24, 1.0), Color(1.0, 1.0, 1.0), 3))
	spin_button.pressed.connect(_on_spin_pressed)
	button_row.add_child(spin_button)


	_create_sector_labels()
	_build_result_layer()

func _clear_scene_children() -> void:
	for child in get_children():
		child.queue_free()

func _create_icon(path: String, min_size: Vector2) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.custom_minimum_size = min_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var texture: Resource = load(path)
	if texture is Texture2D:
		icon.texture = texture as Texture2D
	return icon

func _create_chip_label(text_value: String, font_size: int, bg_color: Color, text_color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(230, 38)
	FontScale.set_size(label, font_size)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_stylebox_override("normal", _make_panel_style(bg_color, Color(1.0, 1.0, 1.0, 0.18), 12, 1))
	return label

func _create_sector_labels() -> void:
	sector_labels.clear()
	for i in range(events.size()):
		var label: Label = Label.new()
		label.name = "SectorLabel%s" % [i + 1]
		label.text = _compact_event_name(str(events[i].get("name", "Evento")))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(92, 34)
		label.size = Vector2(92, 34)
		# V0.16.3: rotulos dos gomos ficam num tamanho fixo (cada gomo tem ~92x34 px); o resultado sorteado
		# aparece depois no painel de resultado, que ESCALA com a fonte escolhida.
		FontScale.skip(label)
		FontScale.set_size(label, 10)
		label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.94))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		add_child(label)
		sector_labels.append(label)

func _compact_event_name(value: String) -> String:
	# Os nomes vem do banco (matriz_riscos.json); o Label do gomo quebra a linha sozinho (autowrap).
	return value

func _reorder_events_for_tension(source_events: Array[Dictionary]) -> Array[Dictionary]:
	var good_events: Array[Dictionary] = []
	var bad_events: Array[Dictionary] = []
	for event in source_events:
		if int(event.get("effect", 0)) >= 0:
			good_events.append(event)
		else:
			bad_events.append(event)
	good_events.shuffle()
	bad_events.shuffle()
	var result: Array[Dictionary] = []
	var max_count: int = maxi(good_events.size(), bad_events.size())
	for i in range(max_count):
		if i < good_events.size():
			result.append(good_events[i])
		if i < bad_events.size():
			result.append(bad_events[i])
	return result

func _build_result_layer() -> void:
	result_layer = Control.new()
	result_layer.name = "ResultLayer"
	result_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.z_index = 200
	result_layer.visible = false
	result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result_layer)

	var overlay: ColorRect = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.0, 0.0, 0.0, 0.94)
	result_layer.add_child(overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 360)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.02, 0.12, 0.98), COLOR_GOLD, 20, 3))
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 13)
	margin.add_child(box)

	result_title_label = Label.new()
	result_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(result_title_label, 39)
	box.add_child(result_title_label)

	result_name_label = Label.new()
	result_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(result_name_label, 29)
	result_name_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	box.add_child(result_name_label)

	result_description_label = Label.new()
	result_description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FontScale.set_size(result_description_label, 22)
	result_description_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	box.add_child(result_description_label)
	result_description_scroll = AnswerLayout.install_body_scroll(box, result_description_label)
	result_panel = panel

	result_impact_label = Label.new()
	result_impact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(result_impact_label, 26)
	box.add_child(result_impact_label)

	continue_button = Button.new()
	continue_button.text = "Continuar"
	continue_button.custom_minimum_size = Vector2(260, 58)
	FontScale.set_size(continue_button, 22)
	continue_button.pressed.connect(_on_continue_pressed)
	box.add_child(continue_button)

func _connect_score_signal() -> void:
	var callable: Callable = Callable(self, "_on_score_changed")
	if not ScoreManager.score_changed.is_connected(callable):
		ScoreManager.score_changed.connect(callable)

func _on_spin_pressed() -> void:
	if state != "ready":
		return
	state = "spinning"
	points_this_stage = 0
	selected_event = {}
	burst_particles.clear()
	_set_sector_labels_visible(true)
	if result_layer != null:
		result_layer.visible = false
	wheel_velocity = randf_range(1520.0, 1980.0)
	spin_button.disabled = true
	_set_status("Roleta girando... prepare-se para o impacto!")
	spin_start_velocity = wheel_velocity
	spin_fast_seconds = maxf(spin_start_velocity - TENSION_START_SPEED, 0.0) / SPIN_DECELERATION
	_start_spin_audio()

## Envoltoria do som da roleta. Devolve Vector2(volume linear 0..1, tom).
## Fase rapida: fast_ratio vai de 1 (inicio) a 0 (entrada na tensao). Tensao: tension_ratio vai de 0 a 1 (roda parando).
## spin_time = segundos desde o inicio do giro (so para o fade-in).
static func roulette_sfx_envelope(in_tension: bool, fast_ratio: float, tension_ratio: float, spin_time: float) -> Vector2:
	var body_gain: float
	var pitch: float
	if not in_tension:
		var s: float = clampf(fast_ratio, 0.0, 1.0)
		body_gain = lerpf(ROULETTE_SFX_GAIN_TENSION, 1.0, smoothstep(0.0, ROULETTE_SFX_PLATEAU, s))
		pitch = lerpf(ROULETTE_SFX_PITCH_SLOW, 1.0, smoothstep(0.0, 0.7, s))
	else:
		var r: float = clampf(tension_ratio, 0.0, 1.0)
		body_gain = ROULETTE_SFX_GAIN_TENSION * pow(1.0 - r, ROULETTE_SFX_GAIN_CURVE)
		pitch = lerpf(ROULETTE_SFX_PITCH_SLOW, ROULETTE_SFX_PITCH_END, r)
	var attack: float = smoothstep(0.0, 1.0, clampf(spin_time / ROULETTE_SFX_FADE_IN_SECONDS, 0.0, 1.0))
	return Vector2(body_gain * attack, pitch * lerpf(ROULETTE_SFX_PITCH_START, 1.0, attack))

func _start_spin_audio() -> void:
	if not has_node("/root/AudioManager"):
		return
	var start_env: Vector2 = roulette_sfx_envelope(false, 1.0, 0.0, 0.0)
	AudioManager.start_controlled_sfx("roleta", start_env.x, start_env.y)
	_spin_audio_active = true

func _update_spin_audio(in_tension: bool, fast_ratio: float, tension_ratio: float, spin_time: float) -> void:
	if not _spin_audio_active:
		return
	var env: Vector2 = roulette_sfx_envelope(in_tension, fast_ratio, tension_ratio, spin_time)
	AudioManager.set_controlled_sfx(env.x, env.y)

func _stop_spin_audio(fade_seconds: float) -> void:
	if not _spin_audio_active:
		return
	_spin_audio_active = false
	if has_node("/root/AudioManager"):
		AudioManager.stop_controlled_sfx(fade_seconds)

func _exit_tree() -> void:
	_stop_spin_audio(0.2)   # saiu da cena (menu/pausa/fim) no meio do giro: o som nao fica para tras

func _resolve_spin() -> void:
	_stop_spin_audio(0.08)   # o ganho ja chegou a zero junto com a roda; isto so fecha o som sem estalo
	state = "result"
	result_elapsed = 0.0
	var angle_per_sector: float = 360.0 / float(events.size())
	var result_index: int = int(floor(fposmod(270.0 - wheel_angle, 360.0) / angle_per_sector))
	result_index = clampi(result_index, 0, events.size() - 1)
	selected_event = events[result_index]
	_register_seen_event(selected_event)
	if has_node("/root/AchievementManager"):
		AchievementManager.unlock("boas_praticas")
	points_this_stage = int(selected_event.get("effect", 0))
	net_points_total += points_this_stage
	if points_this_stage >= 0:
		ScoreManager.add_points(points_this_stage)
	else:
		ScoreManager.subtract_points(abs(points_this_stage), true)
	_spawn_result_particles(result_index, points_this_stage >= 0)
	_show_result_overlay()
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("correto" if points_this_stage >= 0 else "errado")

func _show_result_overlay() -> void:
	var event_name: String = str(selected_event.get("name", "Evento"))
	var description: String = str(selected_event.get("description", ""))
	var impact_prefix: String = "+" if points_this_stage > 0 else ""
	var good_result: bool = points_this_stage >= 0
	result_title_label.text = "BOA PRÁTICA DETECTADA!" if good_result else "PÉSSIMA PRÁTICA IDENTIFICADA!"
	result_title_label.add_theme_color_override("font_color", COLOR_GOOD if good_result else COLOR_BAD)
	result_name_label.text = event_name
	result_description_label.text = "%s\n\nAprendizado: %s" % [description, _get_result_learning(good_result)]
	result_impact_label.text = "Resultado: %s%s pontos" % [impact_prefix, points_this_stage]
	if continue_button != null:
		continue_button.text = "Continuar" if spins_done + 1 < spins_total else "Concluir"
	result_impact_label.add_theme_color_override("font_color", COLOR_GOOD if good_result else COLOR_BAD)
	_set_sector_labels_visible(false)
	result_layer.visible = true
	AnswerLayout.fit_feedback(result_panel, result_description_scroll, result_description_label, 720.0)
	_set_status("Resultado definido. Toque em continuar para seguir.")

func _get_result_learning(good_result: bool) -> String:
	var dynamic_learning: String = str(selected_event.get("learning", ""))
	if dynamic_learning != "":
		return dynamic_learning
	if good_result:
		return "boas práticas de independência, sigilo e comunicação reduzem riscos na revisão."
	return "más práticas e falhas de processo cobram pontos, tempo e qualidade."

func _spawn_result_particles(result_index: int, good_result: bool) -> void:
	if not _animations_enabled():
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	var center: Vector2 = _get_wheel_center(viewport_size)
	var radius: float = _get_wheel_radius(viewport_size)
	var angle_per_sector: float = 360.0 / float(events.size())
	var event_angle: float = deg_to_rad(float(result_index) * angle_per_sector + wheel_angle + angle_per_sector * 0.5)
	var origin: Vector2 = center + Vector2(cos(event_angle), sin(event_angle)) * (radius * 0.68)
	var amount: int = 28 if good_result else 36
	var particle_color: Color = Color(1.0, 0.84, 0.25, 1.0) if good_result else Color(1.0, 0.16, 0.14, 1.0)
	for _i in range(amount):
		var angle: float = randf_range(0.0, TAU)
		var speed: float = randf_range(100.0, 260.0) if good_result else randf_range(140.0, 330.0)
		burst_particles.append({
			"position": origin,
			"velocity": Vector2(cos(angle), sin(angle)) * speed,
			"life": randf_range(0.42, 0.78),
			"max_life": 0.78,
			"radius": randf_range(3.0, 7.0),
			"color": particle_color
		})

func _on_continue_pressed() -> void:
	if state != "result" or result_elapsed < RESULT_SECONDS_BEFORE_CONTINUE:
		return
	if has_node("/root/AudioManager"):
		AudioManager.play_click()
	spins_done += 1
	if spins_done < spins_total:
		_start_next_spin()
		return
	# V0.15: desempenho da estacao para o feedback do anfitriao (GameManager.report_stage).
	# V0.16.2: com varios giros, o desempenho e o saldo de TODOS os giros.
	GameManager.report_stage({"tier": "bom" if net_points_total >= 0 else "ruim", "extra": {"event_name": str(selected_event.get("name", "")), "spins": spins_total}})
	GameManager.complete_current_stage(0)

## V0.16.2: guarda o evento sorteado (nesta partida e no historico persistente) para nao voltar tao cedo.
func _register_seen_event(event: Dictionary) -> void:
	var event_id: String = str(event.get("id", event.get("name", "")))
	if event_id != "" and not seen_event_ids.has(event_id):
		seen_event_ids.append(event_id)
	seen_event_names.append(str(event.get("name", "")))
	DynamicQuestionBank.mark_seen("roleta_risco", DifficultyManager.get_difficulty(), {"id": event_id})

## V0.16.2: prepara o giro seguinte com uma roda nova (sem os eventos ja sorteados).
func _start_next_spin() -> void:
	for label in sector_labels:
		if label != null:
			label.queue_free()
	sector_labels.clear()
	events = _select_practice_events(DifficultyManager.get_difficulty(), PRACTICE_TARGET_COUNT)
	if events.is_empty():
		events = _build_default_practice_events()
	events = _reorder_events_for_tension(events)
	wheel_angle = randf_range(0.0, 360.0)
	wheel_velocity = 0.0
	points_this_stage = 0
	selected_event = {}
	burst_particles.clear()
	_create_sector_labels()
	_set_sector_labels_visible(true)
	_update_sector_label_positions()
	if result_layer != null:
		result_layer.visible = false
	if spin_counter_label != null:
		spin_counter_label.text = "GIRO %d/%d" % [spins_done + 1, spins_total]
	if spin_button != null:
		spin_button.disabled = false
	state = "ready"
	_set_status("Giro %d de %d: gire a roleta para revelar o próximo imprevisto." % [spins_done + 1, spins_total])
	_request_wheel_redraw()

func _on_score_changed(new_score: int) -> void:
	if score_label != null:
		score_label.text = "Pontuação: %s" % new_score

func _set_status(value: String) -> void:
	if status_label != null:
		status_label.text = value

func _get_wheel_center(viewport_size: Vector2) -> Vector2:
	return Vector2(viewport_size.x * 0.5, viewport_size.y * 0.515)

func _get_wheel_radius(viewport_size: Vector2) -> float:
	return minf(viewport_size.x, viewport_size.y) * 0.235

func _draw_neon_glow(center: Vector2, radius: float) -> void:
	var ticks: float = float(Time.get_ticks_msec()) * 0.001
	var pulse: float = (sin(ticks * 4.2) + 1.0) * 0.5
	var glow_color: Color = COLOR_PINK if int(ticks * 2.0) % 2 == 0 else COLOR_BLUE
	for i in range(6):
		var layer_radius: float = radius * (1.22 + float(i) * 0.075)
		var alpha: float = (0.10 - float(i) * 0.012) + pulse * 0.045
		var color: Color = Color(glow_color.r, glow_color.g, glow_color.b, clampf(alpha, 0.0, 0.16))
		wheel_canvas.draw_circle(center, layer_radius, color)

func _draw_wheel(center: Vector2, radius: float) -> void:
	if events.is_empty():
		return
	wheel_canvas.draw_circle(center + Vector2(0.0, 12.0), radius * 1.10, Color(0.0, 0.0, 0.0, 0.50))
	wheel_canvas.draw_circle(center, radius * 1.08, Color(0.46, 0.04, 0.10, 1.0))
	wheel_canvas.draw_circle(center, radius * 1.045, COLOR_GOLD)
	wheel_canvas.draw_circle(center, radius * 0.995, COLOR_DARK_PURPLE)
	var angle_per_sector: float = 360.0 / float(events.size())
	for i in range(events.size()):
		var start_angle: float = deg_to_rad(float(i) * angle_per_sector + wheel_angle)
		var end_angle: float = deg_to_rad(float(i + 1) * angle_per_sector + wheel_angle)
		var points: PackedVector2Array = PackedVector2Array()
		points.append(center)
		var steps: int = 16
		for step in range(steps + 1):
			var ratio: float = float(step) / float(steps)
			var angle: float = lerpf(start_angle, end_angle, ratio)
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		var color_value: Variant = events[i].get("color", COLOR_BAD)
		var event_color: Color = COLOR_BAD
		if color_value is Color:
			event_color = color_value
		wheel_canvas.draw_colored_polygon(points, event_color)
		wheel_canvas.draw_polyline(points, Color(1.0, 0.90, 0.18, 0.92), 2.2)

	for i in range(events.size()):
		var divider_angle: float = deg_to_rad(float(i) * angle_per_sector + wheel_angle)
		var outer_point: Vector2 = center + Vector2(cos(divider_angle), sin(divider_angle)) * radius
		wheel_canvas.draw_line(center, outer_point, Color(1.0, 0.86, 0.18, 0.78), 2.4)

	var dot_total: int = maxi(events.size() * 2, 12)
	for i in range(dot_total):
		var dot_angle: float = deg_to_rad(float(i) * 360.0 / float(dot_total) + wheel_angle * 0.25)
		var dot_position: Vector2 = center + Vector2(cos(dot_angle), sin(dot_angle)) * (radius * 1.005)
		wheel_canvas.draw_circle(dot_position, radius * 0.025, Color(1.0, 0.94, 0.12, 1.0))
	wheel_canvas.draw_arc(center, radius * 1.025, 0.0, TAU, 160, COLOR_GOLD, 7.0)
	wheel_canvas.draw_arc(center, radius * 0.92, 0.0, TAU, 160, Color(1.0, 1.0, 1.0, 0.18), 2.0)
	wheel_canvas.draw_circle(center, radius * 0.17, Color(0.56, 0.04, 0.16, 1.0))
	wheel_canvas.draw_circle(center, radius * 0.145, COLOR_GOLD)
	wheel_canvas.draw_circle(center, radius * 0.075, Color(1.0, 0.92, 0.28, 1.0))
	wheel_canvas.draw_circle(center, radius * 0.17, Color(0.18, 0.04, 0.10, 0.92), false, 3.0)

func _draw_pointer(center: Vector2, radius: float) -> void:
	var top: Vector2 = center + Vector2(0.0, -radius - 6.0)
	var points: PackedVector2Array = PackedVector2Array([
		top + Vector2(0.0, 34.0),
		top + Vector2(-22.0, -4.0),
		top + Vector2(22.0, -4.0)
	])
	wheel_canvas.draw_colored_polygon(points, COLOR_GOLD)
	wheel_canvas.draw_polyline(points, Color(0.0, 0.0, 0.0, 0.90), 3.0)

func _draw_orbit_sparks(center: Vector2, radius: float) -> void:
	for i in range(orbit_angles.size()):
		var angle: float = orbit_angles[i]
		var sparkle_radius: float = radius * 1.12 + sin(angle * 2.0) * 8.0
		var spot: Vector2 = center + Vector2(cos(angle), sin(angle)) * sparkle_radius
		var alpha: float = 0.48 + 0.35 * absf(sin(angle * 1.7))
		wheel_canvas.draw_circle(spot, 3.0, Color(1.0, 1.0, 0.62, alpha))

func _draw_burst_particles() -> void:
	for particle in burst_particles:
		var spot: Vector2 = particle["position"]
		var life: float = float(particle.get("life", 0.0))
		var max_life: float = float(particle.get("max_life", 0.78))
		var radius: float = float(particle.get("radius", 4.0))
		var color: Color = COLOR_GOLD
		var color_value: Variant = particle.get("color", COLOR_GOLD)
		if color_value is Color:
			color = color_value
		var alpha: float = clampf(life / max_life, 0.0, 1.0)
		wheel_canvas.draw_circle(spot, radius, Color(color.r, color.g, color.b, alpha))

func _update_orbit(delta: float) -> void:
	for i in range(orbit_angles.size()):
		orbit_angles[i] = fposmod(orbit_angles[i] + orbit_speeds[i] * delta, TAU)

func _update_particles(delta: float) -> void:
	for i in range(burst_particles.size() - 1, -1, -1):
		var particle: Dictionary = burst_particles[i]
		var spot: Vector2 = particle["position"]
		var velocity: Vector2 = particle["velocity"]
		var life: float = float(particle.get("life", 0.0))
		spot += velocity * delta
		velocity *= 0.90
		life -= delta
		if life <= 0.0:
			burst_particles.remove_at(i)
		else:
			particle["position"] = spot
			particle["velocity"] = velocity
			particle["life"] = life
			burst_particles[i] = particle

func _update_sector_label_positions() -> void:
	if sector_labels.is_empty() or events.is_empty():
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	var center: Vector2 = _get_wheel_center(viewport_size)
	var radius: float = _get_wheel_radius(viewport_size)
	var angle_per_sector: float = 360.0 / float(events.size())
	for i in range(sector_labels.size()):
		var label: Label = sector_labels[i]
		var angle: float = deg_to_rad(float(i) * angle_per_sector + wheel_angle + angle_per_sector * 0.5)
		var label_center: Vector2 = center + Vector2(cos(angle), sin(angle)) * (radius * 0.64)
		label.size = Vector2(92, 34)
		label.position = label_center - label.size * 0.5
		label.rotation = 0.0
		label.z_index = 15

func _request_wheel_redraw() -> void:
	if wheel_canvas != null:
		wheel_canvas.queue_redraw()
	else:
		queue_redraw()

func _set_sector_labels_visible(visible_state: bool) -> void:
	for label in sector_labels:
		if label != null:
			label.visible = visible_state

func _animations_enabled() -> bool:
	return not has_node("/root/SettingsManager") or SettingsManager.animations_enabled()

func _make_panel_style(bg_color: Color, border_color: Color, radius: int = 14, border_width: int = 1) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 8
	return style

func _make_button_style(bg_color: Color, border_color: Color, border_width: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = _make_panel_style(bg_color, border_color, 14, border_width)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
