extends Control
var pause_menu: MinigamePause

const DynamicQuestionBank := preload("res://scripts/core/question_bank.gd")

const BACKGROUND_PATH := Paths.BG_MALETA_CERTA
const ICON_PATH := Paths.ICON_SUITCASE
const FEEDBACK_SECONDS := 1.15
const MALA_PARTICLE_COUNT := 14

## Reserva de emergencia (so usada se o banco nao carregar): itens copiados de scripts/core/data/dilemas.json.
const ALL_CHALLENGES := {
	"facil": [
		{"problema": "Carlos foi escalado para revisar a firma Horizonte e descobre que o irmão é sócio dela. O que fazer?", "opcoes": ["Declarar o vínculo e se afastar", "Conduzir a revisão normalmente", "Revisar só metade dos trabalhos"], "correta": "Declarar o vínculo e se afastar", "motivos_texto": {"Conduzir a revisão normalmente": "Revisar normalmente ignora a ameaça de familiaridade e a perda de imparcialidade.", "Revisar só metade dos trabalhos": "Dividir o trabalho não elimina o conflito, apenas o esconde."}, "explanation": "Parentesco próximo com sócio do revisado compromete a objetividade e é conflito de interesses: declarar e afastar-se.", "pratica": "Descobriu o parentesco? Declare o vínculo na hora e peça para sair da revisão."},
		{"problema": "Durante a revisão, um cliente da firma Prisma oferece um presente caro à revisora Marina. O que ela faz?", "opcoes": ["Recusar e documentar", "Aceitar e agradecer", "Aceitar se for discreto"], "correta": "Recusar e documentar", "motivos_texto": {"Aceitar e agradecer": "Aceitar cria dívida de gratidão e compromete a independência.", "Aceitar se for discreto": "Discrição não afasta a ameaça; o problema é o vínculo, não a visibilidade."}, "explanation": "Presentes e favores ameaçam a imparcialidade (interesse próprio). A conduta é recusar e documentar o fato.", "pratica": "Recuse o presente e registre o ocorrido nos papéis de trabalho."},
		{"problema": "Em um evento, um colega pergunta a João se ele achou falhas graves na firma que revisou. Qual a conduta?", "opcoes": ["Não comentar o caso", "Citar as falhas sem dar o nome", "Contar, pois a revisão acabou"], "correta": "Não comentar o caso", "motivos_texto": {"Citar as falhas sem dar o nome": "Mesmo sem nome, falhas e conclusões da revisão são informação confidencial.", "Contar, pois a revisão acabou": "A confidencialidade não termina com a conclusão da revisão."}, "explanation": "O dever de sigilo vale em qualquer fase e permanece depois do fim dos trabalhos, mesmo sem citar nomes.", "pratica": "Em eventos, a resposta padrão é: não comento revisões."}
	],
	"normal": [
		{"problema": "A revisora Lia tem ações de uma empresa cliente da firma revisada. Como proceder?", "opcoes": ["Não revisar esse cliente", "Revisar normalmente", "Sair da revisão inteira"], "correta": "Não revisar esse cliente", "motivos_texto": {"Revisar normalmente": "Revisar o trabalho do cliente em que investe fere a independência.", "Sair da revisão inteira": "Não é preciso deixar toda a revisão; basta não atuar nesse cliente."}, "explanation": "Ter o investimento é permitido, mas ela não pode participar da revisão dos trabalhos desse cliente.", "pratica": "Declare o investimento e fique fora dos trabalhos daquele cliente."},
		{"problema": "O sócio da firma revisada avisa: se apontarem muitas falhas, a firma do revisor perderá indicações. O que fazer?", "opcoes": ["Recusar a pressão e documentar", "Atenuar as falhas", "Omitir as falhas leves"], "correta": "Recusar a pressão e documentar", "motivos_texto": {"Atenuar as falhas": "Suavizar conclusões por medo de retaliação compromete a independência.", "Omitir as falhas leves": "Omitir apontamentos para agradar é abrir mão do julgamento profissional."}, "explanation": "É ameaça de intimidação: o revisor mantém a objetividade, não cede e documenta a situação.", "pratica": "Registre a tentativa de pressão e mantenha as conclusões apoiadas em evidências."},
		{"problema": "Marina descobre que seu melhor amigo é sócio responsável pela firma revisada. O que fazer?", "opcoes": ["Declarar e se afastar", "Seguir sem avisar", "Seguir com mais rigor"], "correta": "Declarar e se afastar", "motivos_texto": {"Seguir sem avisar": "Ocultar o vínculo agrava a situação e impede o tratamento adequado.", "Seguir com mais rigor": "Rigor extra não elimina o conflito: a ameaça é a perda de imparcialidade."}, "explanation": "Amizade íntima é ameaça de familiaridade, que reduz o ceticismo e a objetividade. Avaliar, documentar e se afastar.", "pratica": "Amizade íntima com o responsável pela firma? Declare e peça substituição."}
	],
	"dificil": [
		{"problema": "A firma A revisou a B. Agora, B é indicada para revisar A. O que fazer?", "opcoes": ["Vedar e escolher outro revisor", "Aceitar após alguns anos", "Aceitar com aval do cliente"], "correta": "Vedar e escolher outro revisor", "motivos_texto": {"Aceitar após alguns anos": "O intervalo de tempo não afasta a vedação.", "Aceitar com aval do cliente": "Aval de cliente não autoriza o que a norma veda."}, "explanation": "Revisões recíprocas são vedadas, não importa o intervalo entre elas. O revisado deve indicar outro revisor.", "pratica": "Percebeu a reciprocidade? O revisado deve indicar outro revisor."},
		{"problema": "O revisado se recusa a dar informações e a participar das entrevistas. Qual o efeito no relatório?", "opcoes": ["Relatório com limitação de escopo", "Relatório adequado", "O revisor faz o plano de ação"], "correta": "Relatório com limitação de escopo", "motivos_texto": {"Relatório adequado": "Sem evidências suficientes, não se conclui que o sistema é adequado.", "O revisor faz o plano de ação": "O plano de ação é sempre do revisado, nunca do revisor."}, "explanation": "A recusa limita o trabalho a ponto de o revisor não concluir: cabe o relatório com limitação de escopo.", "pratica": "Registre cada recusa do revisado: são elas que sustentam a limitação de escopo."},
		{"problema": "O revisor Paulo participou, no passado, da auditoria de um cliente agora incluído na amostra. O que fazer?", "opcoes": ["Não revisar esse trabalho", "Revisar normalmente", "Revisar e não documentar"], "correta": "Não revisar esse trabalho", "motivos_texto": {"Revisar normalmente": "Autorrevisão compromete a objetividade da conclusão.", "Revisar e não documentar": "Deixar de documentar piora: conflitos devem ser registrados e tratados."}, "explanation": "Ele estaria revisando trabalho do qual participou (autorrevisão); sem tratamento adequado, não deve revisá-lo.", "pratica": "Participou do trabalho no passado? Declare e deixe-o para outro membro da equipe."}
	]
}

var root_margin: MarginContainer
var top_icons: Array = []
var layout_fit: DynamicLayout           # V0.16.7: padrao unico de layout dinamico (scripts/ui/DynamicLayout.gd)
var particles_layer: Control
var title_label: Label
var challenge_counter_label: Label
var score_label: Label
var difficulty_label: Label
var problem_label: Label
var options_box: GridContainer
var feedback_layer: Control
var feedback_title_label: Label
var feedback_body_label: Label
var feedback_body_scroll: ScrollContainer   # V0.16.4: texto do feedback rola se a fonte for muito grande
var feedback_panel: PanelContainer
var feedback_continue_button: Button
var finish_layer: Control
var finish_score_label: Label

var challenges: Array = []
var option_buttons: Array[Button] = []
var mala_particles: Array = []
var current_challenge_index := 0
var correct_points := 10
var wrong_points := -12
var input_locked := false
var challenge_start_msec: int = 0
var correct_answers_count: int = 0

func _ready() -> void:
	randomize()
	_build_scene()
	get_viewport().size_changed.connect(_refit_options)
	FontScale.scale_changed.connect(_on_font_scale_changed)
	pause_menu = MinigamePause.attach(self)
	_connect_score_signal()
	_prepare_challenges()
	_on_score_changed(ScoreManager.get_score())
	if has_node("/root/AudioManager"):
		AudioManager.play_music("musica_maleta_certa")
	_load_challenge(0)
	# V0.10: tutorial do Tiago ANTES da rodada; o relogio do desafio so comeca depois dele.
	input_locked = true
	await TutorialManager.play(self, "maleta_certa")
	if not is_inside_tree():
		return
	challenge_start_msec = Time.get_ticks_msec()
	input_locked = false

func _process(delta: float) -> void:
	if not _animations_enabled():
		if particles_layer != null:
			particles_layer.visible = false
		return
	if particles_layer != null:
		particles_layer.visible = true
	_update_mala_particles(delta)

func _unhandled_input(event: InputEvent) -> void:
	if input_locked or finish_layer.visible or feedback_layer.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_KP_1, KEY_A:
				_press_option_by_index(0)
			KEY_2, KEY_KP_2, KEY_B:
				_press_option_by_index(1)
			KEY_3, KEY_KP_3, KEY_C:
				_press_option_by_index(2)

func _build_scene() -> void:
	_clear_scene_children()

	var background_rect := TextureRect.new()
	background_rect.name = "Background"
	background_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var bg_texture = load(BACKGROUND_PATH)
	if bg_texture is Texture2D:
		background_rect.texture = bg_texture
	add_child(background_rect)

	var dimmer := ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.42)
	add_child(dimmer)

	particles_layer = Control.new()
	particles_layer.name = "MalaParticles"
	particles_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	particles_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(particles_layer)
	_create_mala_particles()

	root_margin = MarginContainer.new()
	root_margin.name = "SafeArea"
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 46)
	root_margin.add_theme_constant_override("margin_top", 32)
	root_margin.add_theme_constant_override("margin_right", 46)
	root_margin.add_theme_constant_override("margin_bottom", 32)
	add_child(root_margin)

	var main_box := VBoxContainer.new()
	main_box.name = "MainLayout"
	main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_box.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_box)

	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 16)
	main_box.add_child(top_row)

	top_row.add_child(_create_mala_icon(Vector2(72, 72)))
	top_icons.append(top_row.get_child(top_row.get_child_count() - 1))

	title_label = Label.new()
	title_label.name = "TitleLabel"
	title_label.text = "QUAL É A MALETA CERTA?"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(title_label, 48)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.16))
	title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	title_label.add_theme_constant_override("shadow_offset_x", 3)
	title_label.add_theme_constant_override("shadow_offset_y", 3)
	top_row.add_child(title_label)

	top_row.add_child(_create_mala_icon(Vector2(72, 72)))
	top_icons.append(top_row.get_child(top_row.get_child_count() - 1))

	var status_row := HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 14)
	main_box.add_child(status_row)

	challenge_counter_label = _create_chip_label("DESAFIO 1/6", 18, Color(0.95, 0.64, 0.12), Color(0.08, 0.06, 0.02))
	status_row.add_child(challenge_counter_label)

	score_label = _create_chip_label("Pontuação: 0", 18, Color(0.04, 0.08, 0.17, 0.94), Color(1, 1, 1))
	status_row.add_child(score_label)

	difficulty_label = _create_chip_label("Dificuldade: Normal", 18, Color(0.04, 0.08, 0.17, 0.94), Color(1, 1, 1))
	status_row.add_child(difficulty_label)

	var problem_panel := PanelContainer.new()
	problem_panel.name = "ProblemPanel"
	problem_panel.custom_minimum_size = Vector2(820, 160)
	problem_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	problem_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.08, 0.17, 0.86), Color(0.31, 0.86, 1.0), 18, 2))
	main_box.add_child(problem_panel)

	var problem_margin := MarginContainer.new()
	problem_margin.name = "ProblemMargin"
	problem_margin.add_theme_constant_override("margin_left", 30)
	problem_margin.add_theme_constant_override("margin_top", 24)
	problem_margin.add_theme_constant_override("margin_right", 30)
	problem_margin.add_theme_constant_override("margin_bottom", 24)
	problem_panel.add_child(problem_margin)

	var problem_box := VBoxContainer.new()
	problem_box.alignment = BoxContainer.ALIGNMENT_CENTER
	problem_box.add_theme_constant_override("separation", 8)
	problem_margin.add_child(problem_box)

	var badge := Label.new()
	badge.text = "PROBLEMA"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(160, 32)
	FontScale.set_size(badge, 18)
	badge.add_theme_color_override("font_color", Color(0.04, 0.08, 0.17))
	badge.add_theme_stylebox_override("normal", _make_panel_style(Color(0.31, 0.86, 1.0), Color(0.85, 1.0, 1.0), 9, 1))
	problem_box.add_child(badge)

	problem_label = Label.new()
	problem_label.name = "ProblemText"
	problem_label.text = ""
	problem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	problem_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FontScale.set_size(problem_label, 27)
	problem_label.add_theme_color_override("font_color", Color(1, 1, 1))
	problem_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	problem_box.add_child(problem_label)

	options_box = GridContainer.new()
	options_box.name = "OptionsBox"
	options_box.columns = 3
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_box.add_theme_constant_override("h_separation", 22)
	options_box.add_theme_constant_override("v_separation", 14)
	main_box.add_child(options_box)

	var hint_label := Label.new()
	hint_label.text = "Escolha a maleta com a solução correta. Atalhos: 1, 2, 3 ou A, B, C."
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(hint_label, 17)
	hint_label.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.92))
	main_box.add_child(hint_label)


	layout_fit = DynamicLayout.new(self, root_margin, main_box, 32)
	layout_fit.add_gap(main_box, "separation", 16).add_gap(options_box, "v_separation", 14)
	layout_fit.add_min_height(problem_panel, 160.0)
	for icon in top_icons:
		if is_instance_valid(icon):
			layout_fit.add_icon(icon as Control, Vector2(72, 72))
	layout_fit.add_optional(hint_label)
	layout_fit.set_buttons(Callable(self, "_fit_buttons_scaled"))

	_build_feedback_layer()
	_build_finish_layer()

func _clear_scene_children() -> void:
	for child in get_children():
		child.queue_free()

func _create_mala_icon(min_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = min_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var texture = load(ICON_PATH)
	if texture is Texture2D:
		icon.texture = texture
	return icon

func _create_chip_label(text_value: String, font_size: int, bg_color: Color, text_color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(220, 38)
	FontScale.set_size(label, font_size)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_stylebox_override("normal", _make_panel_style(bg_color, Color(1, 1, 1, 0.18), 12, 1))
	return label

func _build_feedback_layer() -> void:
	feedback_layer = Control.new()
	feedback_layer.name = "FeedbackLayer"
	feedback_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	feedback_layer.visible = false
	feedback_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(feedback_layer)

	var overlay := ColorRect.new()
	overlay.name = "Overlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.70)
	feedback_layer.add_child(overlay)

	var center := CenterContainer.new()
	center.name = "FeedbackCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	feedback_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "FeedbackPanel"
	panel.custom_minimum_size = Vector2(720, 330)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.12, 0.98), Color(0.31, 0.86, 1.0), 22, 3))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)

	feedback_title_label = Label.new()
	feedback_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(feedback_title_label, 44)
	box.add_child(feedback_title_label)

	feedback_body_label = Label.new()
	feedback_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FontScale.set_size(feedback_body_label, 22)
	feedback_body_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	box.add_child(feedback_body_label)
	feedback_body_scroll = AnswerLayout.install_body_scroll(box, feedback_body_label)
	feedback_panel = panel
	_create_feedback_continue_button(box)

func _create_feedback_continue_button(parent: VBoxContainer) -> void:
	feedback_continue_button = Button.new()
	feedback_continue_button.text = "Continuar"
	feedback_continue_button.custom_minimum_size = Vector2(260, 48)
	feedback_continue_button.focus_mode = Control.FOCUS_ALL
	FontScale.set_size(feedback_continue_button, 20)
	feedback_continue_button.add_theme_stylebox_override("normal", _make_button_style(Color(0.06, 0.16, 0.24, 0.96), Color(0.34, 0.90, 1.0), 2))
	feedback_continue_button.add_theme_stylebox_override("hover", _make_button_style(Color(0.10, 0.28, 0.38, 0.98), Color(0.70, 1.0, 1.0), 2))
	feedback_continue_button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.03, 0.10, 0.16, 1.0), Color(0.34, 0.90, 1.0), 2))
	parent.add_child(feedback_continue_button)

func _wait_for_feedback_continue() -> void:
	if feedback_continue_button == null:
		await get_tree().process_frame
		return
	feedback_continue_button.disabled = false
	feedback_continue_button.call_deferred("grab_focus")
	await feedback_continue_button.pressed

func _build_finish_layer() -> void:
	finish_layer = Control.new()
	finish_layer.name = "FinishLayer"
	finish_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	finish_layer.visible = false
	finish_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(finish_layer)

	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.78)
	finish_layer.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	finish_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 330)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.12, 0.98), Color(1.0, 0.74, 0.12), 22, 3))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Desafio Completo!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(title, 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.0))
	box.add_child(title)

	finish_score_label = Label.new()
	finish_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(finish_score_label, 26)
	finish_score_label.add_theme_color_override("font_color", Color(1, 1, 1))
	box.add_child(finish_score_label)

	var continue_button := Button.new()
	continue_button.text = "Continuar"
	continue_button.custom_minimum_size = Vector2(260, 58)
	FontScale.set_size(continue_button, 22)
	continue_button.pressed.connect(_on_finish_continue_pressed)
	box.add_child(continue_button)

func _connect_score_signal() -> void:
	var callable := Callable(self, "_on_score_changed")
	if not ScoreManager.score_changed.is_connected(callable):
		ScoreManager.score_changed.connect(callable)

func _prepare_challenges() -> void:
	correct_answers_count = 0
	var rules := DifficultyManager.get_rules()
	var challenge_type := str(rules.get("pergunta_tipo", "normal"))
	challenges = DynamicQuestionBank.pick_rounds("maleta_certa", challenge_type, SettingsManager.get_current_questions_count())
	if challenges.is_empty():
		challenges = ALL_CHALLENGES.get(challenge_type, ALL_CHALLENGES["normal"]).duplicate(true)
		challenges.shuffle()

	correct_points = DifficultyManager.get_correct_points("maleta_certa")
	wrong_points = DifficultyManager.get_wrong_points("maleta_certa")
	if difficulty_label != null:
		difficulty_label.text = "Dificuldade: %s" % DifficultyManager.get_label()
		DifficultyManager.apply_difficulty_chip(difficulty_label)

func _load_challenge(index: int) -> void:
	if index >= challenges.size():
		_show_finish()
		return

	input_locked = false
	challenge_start_msec = Time.get_ticks_msec()
	current_challenge_index = index
	var current_challenge: Dictionary = challenges[current_challenge_index]
	challenge_counter_label.text = "DESAFIO %s/%s" % [current_challenge_index + 1, challenges.size()]
	problem_label.text = str(current_challenge["problema"])
	_clear_options()

	var options: Array = current_challenge["opcoes"].duplicate(true)
	options.shuffle()
	for i in range(options.size()):
		var option_text := str(options[i])
		var button := Button.new()
		button.name = "Maleta%s" % [i + 1]
		button.text = "MALETA %s\n%s" % [i + 1, option_text]
		button.custom_minimum_size = Vector2(260, 132)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		FontScale.set_size(button, 21)
		button.add_theme_stylebox_override("normal", _make_maleta_button_style(Color(0.06, 0.12, 0.28, 0.88), Color(0.15, 0.72, 1.0)))
		button.add_theme_stylebox_override("hover", _make_maleta_button_style(Color(0.12, 0.22, 0.42, 0.95), Color(0.65, 0.92, 1.0), 3))
		button.add_theme_stylebox_override("pressed", _make_maleta_button_style(Color(0.18, 0.30, 0.55, 0.98), Color(1.0, 1.0, 1.0), 3))
		button.add_theme_stylebox_override("disabled", _make_maleta_button_style(Color(0.05, 0.08, 0.15, 0.62), Color(0.25, 0.35, 0.48)))
		button.add_theme_color_override("font_color", Color(1, 1, 1))
		button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
		button.icon = load(ICON_PATH)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.set_meta("answer_text", option_text)
		button.pressed.connect(_on_option_pressed.bind(option_text, button))
		options_box.add_child(button)
		option_buttons.append(button)
	_refit_options()

## V0.16.4: respostas quebram linha e crescem em altura conforme a fonte (antes: altura fixa cortava o texto na fonte Extra grande).
func _refit_options() -> void:
	if layout_fit != null and is_inside_tree():
		layout_fit.schedule()

func _fit_buttons_scaled(k: float) -> void:
	# V0.16.9.2: o icone da maleta tem tamanho PROPRIO (antes expandia ate a largura do botao ~115 px e, com texto de 2 linhas
	# em fonte Extra grande, sobrepunha "MALETA n"). A altura do botao reserva exatamente icone + texto, e o texto fica
	# CENTRALIZADO (combina com o icone centralizado no topo).
	var icon_px: float = maxf(26.0, 48.0 * k)
	var button_w: float = (get_viewport_rect().size.x - 92.0 - 44.0) / 3.0
	for button in option_buttons:
		if is_instance_valid(button):
			button.add_theme_constant_override("icon_max_width", int(round(icon_px)))
	AnswerLayout.fit_option_buttons(option_buttons, button_w, 132.0 * k, 0.0, icon_px + 8.0)
	for button in option_buttons:
		if is_instance_valid(button):
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _on_font_scale_changed(_level: String) -> void:
	_refit_options()

func _clear_options() -> void:
	for child in options_box.get_children():
		child.queue_free()
	option_buttons.clear()

func _on_option_pressed(selected_text: String, selected_button: Button) -> void:
	if input_locked:
		return
	input_locked = true
	for button in option_buttons:
		button.disabled = true

	var current_challenge: Dictionary = challenges[current_challenge_index]
	var correct_text := str(current_challenge["correta"])
	var is_correct := selected_text == correct_text
	var elapsed_seconds: float = float(Time.get_ticks_msec() - challenge_start_msec) / 1000.0
	var awarded_points: int = correct_points
	if is_correct:
		awarded_points = DifficultyManager.get_time_adjusted_points(correct_points, elapsed_seconds)

	_highlight_answer(selected_button, correct_text, is_correct)
	_spawn_mala_burst(selected_button.get_global_rect().get_center(), is_correct)

	if is_correct:
		correct_answers_count += 1
		ScoreManager.add_points(awarded_points)
		if has_node("/root/AudioManager"):
			AudioManager.play_sfx("correto")
	else:
		ScoreManager.subtract_points(abs(wrong_points), true)
		if has_node("/root/AudioManager"):
			AudioManager.play_sfx("errado")
		_start_screen_shake()

	await _show_feedback(is_correct, selected_text, correct_text, elapsed_seconds, awarded_points)
	if not is_inside_tree():
		return
	feedback_layer.visible = false
	_load_challenge(current_challenge_index + 1)

func _highlight_answer(selected_button: Button, correct_text: String, is_correct: bool) -> void:
	for button in option_buttons:
		var answer := str(button.get_meta("answer_text"))
		if answer == correct_text:
			button.add_theme_stylebox_override("disabled", _make_maleta_button_style(Color(0.0, 0.46, 0.16, 0.96), Color(0.62, 1.0, 0.65), 3))
		elif button == selected_button and not is_correct:
			button.add_theme_stylebox_override("disabled", _make_maleta_button_style(Color(0.54, 0.02, 0.02, 0.96), Color(1.0, 0.55, 0.55), 3))

func _show_feedback(is_correct: bool, selected_text: String, correct_text: String, _elapsed_seconds: float, awarded_points: int) -> void:
	var current_challenge: Dictionary = challenges[current_challenge_index]
	var explanation: String = _clean_feedback_explanation(correct_text, str(current_challenge.get("explanation", _get_solution_explanation(correct_text))))
	var practice: String = FeedbackText.practice_line(str(current_challenge.get("pratica", "")))   # V0.16.2
	feedback_title_label.text = "MALETA CERTA!" if is_correct else "MALETA ERRADA!"
	feedback_title_label.add_theme_color_override("font_color", Color(0.42, 1.0, 0.48) if is_correct else Color(1.0, 0.26, 0.22))
	if is_correct:
		feedback_body_label.text = "Resposta correta: %s\n%s%s\nPontuação adquirida: +%s" % [correct_text, explanation, practice, awarded_points]
	else:
		var why_not: String = FeedbackText.why_not_line(FeedbackText.reason_for_text(current_challenge.get("motivos_texto", {}), selected_text), "Essa opção não resolve bem o cenário apresentado.")
		feedback_body_label.text = "Você escolheu: %s\n%s\n\nSolução correta: %s\n%s%s\nPontuação perdida: %s" % [selected_text, why_not, correct_text, explanation, practice, wrong_points]
	feedback_layer.visible = true
	AnswerLayout.fit_feedback(feedback_panel, feedback_body_scroll, feedback_body_label, 720.0)
	await _wait_for_feedback_continue()

func _clean_feedback_explanation(answer_text: String, explanation_text: String) -> String:
	var answer := answer_text.strip_edges()
	var explanation := explanation_text.strip_edges()
	if explanation == "" or explanation.to_lower() == answer.to_lower():
		return "%s é a solução que melhor atende ao problema apresentado." % answer
	return explanation

func _get_solution_explanation(correct_text: String) -> String:
	return "%s é a conduta que melhor atende ao cenário apresentado." % correct_text

func _show_finish() -> void:
	input_locked = true
	if has_node("/root/AchievementManager") and correct_answers_count >= challenges.size():
		AchievementManager.unlock("decisao_risco")
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("correto")
	finish_score_label.text = "Pontuação atual: %s pontos" % ScoreManager.get_score()
	finish_layer.visible = true

func _on_finish_continue_pressed() -> void:
	if has_node("/root/AudioManager"):
		AudioManager.play_click()
	# V0.15: desempenho da estacao para o feedback do anfitriao (GameManager.report_stage).
	GameManager.report_stage({"total": challenges.size(), "correct": correct_answers_count})
	GameManager.complete_current_stage(0)


func _press_option_by_index(index: int) -> void:
	if index < 0 or index >= option_buttons.size():
		return
	var button: Button = option_buttons[index]
	if button.disabled:
		return
	_on_option_pressed(str(button.get_meta("answer_text")), button)

func _on_score_changed(new_score: int) -> void:
	if score_label != null:
		score_label.text = "Pontuação: %s" % new_score

func _create_mala_particles() -> void:
	mala_particles.clear()
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0:
		viewport_size = Vector2(1280, 720)
	var texture = load(ICON_PATH)
	for i in range(WebLite.scaled_count(MALA_PARTICLE_COUNT)):
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(randf_range(26, 44), randf_range(26, 44))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if texture is Texture2D:
			icon.texture = texture
		icon.modulate = Color(1, 1, 1, randf_range(0.16, 0.34))
		icon.position = Vector2(randf_range(0, viewport_size.x), randf_range(0, viewport_size.y))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		particles_layer.add_child(icon)
		mala_particles.append({
			"node": icon,
			"speed": randf_range(18.0, 52.0),
			"drift": randf_range(-16.0, 16.0),
			"phase": randf_range(0.0, TAU)
		})

func _update_mala_particles(delta: float) -> void:
	if mala_particles.is_empty():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0:
		return
	for particle in mala_particles:
		var icon: TextureRect = particle["node"]
		var pos := icon.position
		pos.y += float(particle["speed"]) * delta
		pos.x += sin(Time.get_ticks_msec() * 0.001 + float(particle["phase"])) * float(particle["drift"]) * delta
		if pos.y > viewport_size.y + 80:
			pos.y = randf_range(-150, -40)
			pos.x = randf_range(0, viewport_size.x)
		icon.position = pos

func _spawn_mala_burst(center: Vector2, is_correct: bool) -> void:
	if not _animations_enabled():
		return
	var color := Color(1.0, 0.80, 0.12) if is_correct else Color(1.0, 0.24, 0.20)
	for i in range(12):
		var label: TextureRect = UiIcons.make_rect("check" if is_correct else "close", float(randi_range(26, 44)), color)
		label.position = center
		add_child(label)
		var target := center + Vector2(randf_range(-120, 120), randf_range(-100, 85))
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(label, "position", target, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(label, "modulate:a", 0.0, 0.46)
		tween.finished.connect(label.queue_free)

func _start_screen_shake() -> void:
	if not _animations_enabled():
		return
	var original_position := root_margin.position
	var tween := create_tween()
	for i in range(8):
		var offset := Vector2(randf_range(-9, 9), randf_range(-7, 7))
		tween.tween_property(root_margin, "position", original_position + offset, 0.035)
	tween.tween_property(root_margin, "position", original_position, 0.05)

func _animations_enabled() -> bool:
	return not has_node("/root/SettingsManager") or SettingsManager.animations_enabled()

func _make_panel_style(bg_color: Color, border_color: Color, radius: int = 14, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 8
	return style

func _make_button_style(bg_color: Color, border_color: Color, border_width: int = 2) -> StyleBoxFlat:
	var style := _make_panel_style(bg_color, border_color, 12, border_width)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _make_maleta_button_style(bg_color: Color, border_color: Color, border_width: int = 2) -> StyleBoxFlat:
	var style := _make_button_style(bg_color, border_color, border_width)
	style.set_corner_radius_all(16)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style
