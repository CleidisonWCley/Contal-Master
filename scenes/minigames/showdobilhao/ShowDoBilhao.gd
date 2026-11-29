extends Control
var pause_menu: MinigamePause

const DynamicQuestionBank := preload("res://scripts/core/question_bank.gd")

const BACKGROUND_PATH := Paths.BG_SHOW_DO_BILHAO
const ICON_PATH := Paths.ICON_MONEY
const FEEDBACK_SECONDS := 2.5
const MONEY_PARTICLE_COUNT := 26

## Reserva de emergencia (so usada se o banco nao carregar): itens copiados de scripts/core/data/quiz_auditoria.json.
const ALL_QUESTIONS := {
	"facil": [
		{
			"pergunta": "Quem é responsável por selecionar o auditor-revisor?",
			"opcoes": {"A": "O CRE", "B": "O auditor-revisado", "C": "A CVM", "D": "O cliente selecionado"},
			"resposta": "B",
			"motivos": {"B": "Cabe ao revisado escolher o revisor, observando porte e experiência no mínimo equivalentes. O CRE administra o programa, mas não escolhe.", "A": "O CRE administra o programa e aprova relatórios, mas não escolhe o revisor.", "C": "A CVM é reguladora e só observa o CRE; não indica revisor.", "D": "O cliente selecionado não participa da escolha do revisor."},
			"pratica": "Antes de indicar o revisor, confira porte, experiência e impedimentos (item 26).",
			"topic": "Escolha do revisor"
		},
		{
			"pergunta": "Após receber a carta de recomendações, quem elabora o plano de ação?",
			"opcoes": {"A": "O auditor-revisor", "B": "O CRE", "C": "O cliente selecionado", "D": "O auditor-revisado"},
			"resposta": "D",
			"motivos": {"D": "O plano de ação descreve como o revisado corrigirá as fragilidades apontadas. O revisor apenas o recebe e encaminha ao CRE.", "A": "O revisor emite a carta e recebe o plano; quem corrige é o revisado.", "B": "O CRE analisa o plano, mas não o redige.", "C": "O cliente selecionado não responde pelo plano de ação."},
			"pratica": "Monte o plano com responsável e data para cada fragilidade, dentro do prazo.",
			"topic": "Plano de ação"
		},
		{
			"pergunta": "Quem encaminha o plano de ação ao CRE?",
			"opcoes": {"A": "O auditor-revisado", "B": "O auditor-revisor", "C": "O CFC", "D": "O cliente selecionado"},
			"resposta": "B",
			"motivos": {"B": "O revisado entrega o plano ao revisor, e é o revisor que faz o encaminhamento ao CRE, junto do relatório e da carta.", "A": "O revisado entrega o plano ao revisor; não o envia direto ao CRE.", "C": "O CFC não recebe o plano nesse fluxo: o caminho é revisado, revisor e CRE.", "D": "O cliente selecionado não faz parte desse fluxo."},
			"pratica": "Confira se relatório, carta e plano seguem juntos ao CRE.",
			"topic": "Plano de ação"
		}
	],
	"normal": [
		{
			"pergunta": "O sistema foi bem projetado e cumprido, sem deficiências relevantes. Qual relatório?",
			"opcoes": {"A": "Sistema adequado", "B": "Com deficiências", "C": "Inadequado", "D": "Limitação de escopo"},
			"resposta": "A",
			"motivos": {"A": "Quando o revisor conclui que o sistema de controle de qualidade foi adequadamente projetado e está sendo plenamente cumprido, emite o relatório de sistema adequado.", "B": "Se o sistema está bem projetado e plenamente cumprido, não há deficiência relevante a reportar.", "C": "Inadequado exige política em desconformidade com as normas ou descumprimento.", "D": "Limitação de escopo é quando o revisor não consegue concluir; aqui ele concluiu."},
			"pratica": "Só conclua 'adequado' com evidência de que o sistema foi bem projetado E está sendo cumprido.",
			"topic": "Tipos de relatório"
		},
		{
			"pergunta": "Políticas de qualidade em desconformidade com as NBC. Qual relatório?",
			"opcoes": {"A": "Sistema adequado", "B": "Com deficiências", "C": "Limitação de escopo", "D": "Sistema inadequado"},
			"resposta": "D",
			"motivos": {"D": "Políticas ou procedimentos em desconformidade com as normas, ou seu descumprimento, levam ao relatório de sistema inadequado.", "A": "Adequado pressupõe políticas em conformidade com as normas.", "B": "Desconformidade com as NBC vai além de falhas pontuais e leva ao 'inadequado'.", "C": "Limitação de escopo trata de falta de condições para concluir, não de política fora da norma."},
			"pratica": "Compare as políticas do revisado com as NBC: desconformidade ou descumprimento aponta para 'inadequado'.",
			"topic": "Tipos de relatório"
		},
		{
			"pergunta": "Condições limitam o trabalho e o revisor não consegue concluir. Qual relatório?",
			"opcoes": {"A": "Sistema adequado", "B": "Com deficiências", "C": "Limitação de escopo", "D": "Sistema inadequado"},
			"resposta": "C",
			"motivos": {"C": "É o relatório com limitação de escopo ao trabalho do revisor: faltam condições de concluir sobre a revisão.", "A": "Sem conseguir concluir, o revisor não pode atestar que o sistema é adequado.", "B": "'Com deficiências' pressupõe conclusão sobre o sistema; aqui faltam condições para concluir.", "D": "Inadequado exige concluir pela desconformidade; aqui o problema é a falta de condições de trabalho."},
			"pratica": "Registre cada limitação que impediu o trabalho: ela sustenta o relatório.",
			"topic": "Tipos de relatório"
		}
	],
	"dificil": [
		{
			"pergunta": "Qual último relatório de revisão IMPEDE o auditor de atuar como revisor?",
			"opcoes": {"A": "Sistema adequado", "B": "Com deficiências", "C": "Sistema inadequado", "D": "Nenhum deles"},
			"resposta": "C",
			"motivos": {"C": "Só os relatórios das alíneas (c) e (d) do item 38 impedem. O relatório com deficiências, sozinho, não é impedimento.", "A": "Relatório adequado não impede ninguém de revisar.", "B": "'Com deficiências', sozinho, não impede; só os das alíneas (c) e (d).", "D": "Existem impedimentos: o inadequado e a limitação de escopo."},
			"pratica": "Antes de aceitar ser revisor, confira o resultado da sua última revisão.",
			"topic": "Impedimentos do revisor"
		},
		{
			"pergunta": "Para ser revisor, o auditor precisa ter feito ao menos uma auditoria nos últimos:",
			"opcoes": {"A": "1 ano", "B": "2 anos", "C": "3 anos", "D": "4 anos"},
			"resposta": "B",
			"motivos": {"B": "O impedimento vale quando não houve nenhum trabalho de auditoria nos dois anos anteriores ao da revisão pretendida.", "A": "1 ano é mais rígido que a norma, que olha os dois anos anteriores.", "C": "3 anos é mais do que a norma exige.", "D": "4 anos é o ciclo de revisão, não a janela de atuação recente."},
			"pratica": "Mantenha o registro das auditorias dos últimos 2 anos para comprovar experiência recente.",
			"topic": "Impedimentos do revisor"
		},
		{
			"pergunta": "Auditor que ainda não passou pela sua primeira revisão pelos pares:",
			"opcoes": {"A": "Pode ser revisor", "B": "Não pode ser revisor", "C": "Pode, com aval do CRE", "D": "Pode, se for firma grande"},
			"resposta": "B",
			"motivos": {"B": "Não ter sido submetido à primeira revisão pelos pares é hipótese de impedimento para atuar como revisor.", "A": "Quem nunca passou pela primeira revisão está impedido de revisar.", "C": "A norma não prevê exceção por aval do CRE.", "D": "O porte da firma não afasta o impedimento."},
			"pratica": "Primeiro seja revisado; só depois aceite atuar como revisor.",
			"topic": "Impedimentos do revisor"
		}
	]
}

var questions: Array = []
var current_question_index: int = 0
var correct_points: int = 10
var wrong_points: int = -12
var input_locked: bool = false
var question_start_msec: int = 0
var correct_answers_count: int = 0
var option_buttons: Array = []
var money_particles: Array = []

var background_rect: TextureRect
var dimmer: ColorRect
var particles_layer: Control
var root_margin: MarginContainer
var layout_box: VBoxContainer          # V0.16.6: coluna principal (medida para caber na altura da tela)
var top_icons: Array = []               # icones de dinheiro do titulo
var layout_fit: DynamicLayout           # V0.16.7: padrao unico de layout dinamico (scripts/ui/DynamicLayout.gd)
var question_counter_label: Label
var title_label: Label
var score_label: Label
var difficulty_label: Label
var question_panel: PanelContainer
var question_text_label: Label
var options_box: VBoxContainer
var feedback_layer: Control
var feedback_title_label: Label
var feedback_body_label: Label
var feedback_body_scroll: ScrollContainer   # V0.16.4: texto do feedback rola se a fonte for muito grande
var feedback_panel: PanelContainer
var feedback_continue_button: Button
var finish_layer: Control
var finish_score_label: Label

func _ready() -> void:
	randomize()
	_build_scene()
	get_viewport().size_changed.connect(_refit_options)
	FontScale.scale_changed.connect(_on_font_scale_changed)
	pause_menu = MinigamePause.attach(self)
	_connect_score_signal()
	_prepare_questions()
	ScoreManager.score_changed.emit(ScoreManager.get_score())
	if has_node("/root/AudioManager"):
		AudioManager.play_music("musica_show_do_bilhao")
	_load_question(0)
	# V0.10: tutorial da Priscila ANTES da rodada valer; o relogio de resposta so comeca depois dele.
	input_locked = true
	await TutorialManager.play(self, "show_do_bilhao")
	if not is_inside_tree():
		return
	question_start_msec = Time.get_ticks_msec()
	input_locked = false

func _process(delta: float) -> void:
	if not _animations_enabled():
		if particles_layer != null:
			particles_layer.visible = false
		return
	if particles_layer != null:
		particles_layer.visible = true
	_update_money_particles(delta)

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		match key_event.keycode:
			KEY_A:
				_press_option_by_index(0)
			KEY_B:
				_press_option_by_index(1)
			KEY_C:
				_press_option_by_index(2)
			KEY_D:
				_press_option_by_index(3)

func _build_scene() -> void:
	background_rect = TextureRect.new()
	background_rect.name = "Background"
	background_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var bg_texture = load(BACKGROUND_PATH)
	if bg_texture is Texture2D:
		background_rect.texture = bg_texture
	add_child(background_rect)

	dimmer = ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.48)
	add_child(dimmer)

	particles_layer = Control.new()
	particles_layer.name = "MoneyParticles"
	particles_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	particles_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(particles_layer)
	_create_money_particles()

	root_margin = MarginContainer.new()
	root_margin.name = "SafeArea"
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 46)
	root_margin.add_theme_constant_override("margin_top", 34)
	root_margin.add_theme_constant_override("margin_right", 46)
	root_margin.add_theme_constant_override("margin_bottom", 34)
	add_child(root_margin)

	var main_box := VBoxContainer.new()
	main_box.name = "MainLayout"
	main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_box.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_box)
	layout_box = main_box

	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 18)
	main_box.add_child(top_row)

	var left_icon := _create_money_icon()
	top_row.add_child(left_icon)
	top_icons.append(left_icon)

	title_label = Label.new()
	title_label.name = "TitleLabel"
	title_label.text = "SHOW DO BILHÃO"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(title_label, 54)
	title_label.add_theme_color_override("font_color", Color(1, 1, 1))
	title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title_label.add_theme_constant_override("shadow_offset_x", 3)
	title_label.add_theme_constant_override("shadow_offset_y", 3)
	top_row.add_child(title_label)

	var right_icon := _create_money_icon()
	top_row.add_child(right_icon)
	top_icons.append(right_icon)

	var status_row := HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 14)
	main_box.add_child(status_row)

	question_counter_label = _create_chip_label("PERGUNTA 1/%d" % SettingsManager.get_current_questions_count(), 18, Color(1.0, 0.82, 0.0), Color(0.05, 0.05, 0.05))
	status_row.add_child(question_counter_label)

	score_label = _create_chip_label("Pontuação: 0", 18, Color(0.05, 0.1, 0.18, 0.92), Color(1, 1, 1))
	status_row.add_child(score_label)

	difficulty_label = _create_chip_label("Dificuldade: Normal", 18, Color(0.05, 0.1, 0.18, 0.92), Color(1, 1, 1))
	status_row.add_child(difficulty_label)

	question_panel = PanelContainer.new()
	question_panel.name = "QuestionPanel"
	question_panel.custom_minimum_size = Vector2(780, 120)
	question_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.12, 0.84), Color(1.0, 0.82, 0.0), 18, 2))
	main_box.add_child(question_panel)

	var question_margin := MarginContainer.new()
	question_margin.name = "QuestionMargin"
	question_margin.add_theme_constant_override("margin_left", 28)
	question_margin.add_theme_constant_override("margin_top", 24)
	question_margin.add_theme_constant_override("margin_right", 28)
	question_margin.add_theme_constant_override("margin_bottom", 24)
	question_panel.add_child(question_margin)

	question_text_label = Label.new()
	question_text_label.name = "QuestionText"
	question_text_label.text = ""
	question_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FontScale.set_size(question_text_label, 28)
	question_text_label.add_theme_color_override("font_color", Color(1, 1, 1))
	question_margin.add_child(question_text_label)

	options_box = VBoxContainer.new()
	options_box.name = "OptionsBox"
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_box.add_theme_constant_override("separation", 12)
	main_box.add_child(options_box)


	# V0.16.7: medidas ORIGINAIS deste minigame; o DynamicLayout reduz tudo junto, em niveis, so se nao couber na altura.
	layout_fit = DynamicLayout.new(self, root_margin, main_box, 34)
	layout_fit.add_gap(main_box, "separation", 16).add_gap(options_box, "separation", 12)
	layout_fit.add_min_height(question_panel, 120.0)
	for icon in top_icons:
		if is_instance_valid(icon):
			layout_fit.add_icon(icon as Control, Vector2(70, 70))
	layout_fit.set_buttons(Callable(self, "_fit_buttons_scaled"))

	_build_feedback_layer()
	_build_finish_layer()

func _create_money_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(70, 70)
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
	label.custom_minimum_size = Vector2(210, 38)
	FontScale.set_size(label, font_size)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_stylebox_override("normal", _make_panel_style(bg_color, Color(1, 1, 1, 0.16), 12, 1))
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
	overlay.color = Color(0, 0, 0, 0.74)
	feedback_layer.add_child(overlay)

	var center := CenterContainer.new()
	center.name = "FeedbackCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	feedback_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "FeedbackPanel"
	panel.custom_minimum_size = Vector2(760, 330)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.12, 0.97), Color(1.0, 0.82, 0.0), 22, 3))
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
	FontScale.set_size(feedback_title_label, 46)
	box.add_child(feedback_title_label)

	feedback_body_label = Label.new()
	feedback_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FontScale.set_size(feedback_body_label, 22)
	feedback_body_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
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
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.14, 0.97), Color(1.0, 0.82, 0.0), 22, 3))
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
	title.text = "Fim do Show!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontScale.set_size(title, 48)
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

func _prepare_questions() -> void:
	var rules := DifficultyManager.get_rules()
	var question_type := str(rules.get("pergunta_tipo", "normal"))
	var raw_questions: Array = DynamicQuestionBank.pick_rounds("show_do_bilhao", question_type, SettingsManager.get_current_questions_count())
	if raw_questions.is_empty():
		raw_questions = ALL_QUESTIONS.get(question_type, ALL_QUESTIONS["normal"]).duplicate(true)
		raw_questions.shuffle()

	questions.clear()
	correct_answers_count = 0
	for raw_question in raw_questions:
		var option_values: Array = raw_question["opcoes"].values()
		option_values.shuffle()
		var correct_key := str(raw_question["resposta"])
		var correct_text := str(raw_question["opcoes"][correct_key])
		var correct_reason := str(raw_question["motivos"].get(correct_key, raw_question.get("explanation", "Resposta correta.")))
		# V0.16.2: motivo de cada alternativa errada, guardado pelo TEXTO (as opcoes sao embaralhadas na tela).
		var reasons_by_text: Dictionary = {}
		for letter in raw_question["opcoes"].keys():
			if str(letter) != correct_key:
				reasons_by_text[str(raw_question["opcoes"][letter])] = str(raw_question["motivos"].get(letter, ""))
		questions.append({
			"motivos_texto": reasons_by_text,
			"pratica": str(raw_question.get("pratica", "")),
			"pergunta": str(raw_question["pergunta"]),
			"opcoes_embaralhadas": option_values,
			"texto_correto": correct_text,
			"motivo_correto": correct_reason,
			"topic": str(raw_question.get("topic", "Geral"))
		})

	correct_points = DifficultyManager.get_correct_points("show_do_bilhao")
	wrong_points = DifficultyManager.get_wrong_points("show_do_bilhao")
	if difficulty_label != null:
		difficulty_label.text = "Dificuldade: %s" % DifficultyManager.get_label()
		DifficultyManager.apply_difficulty_chip(difficulty_label)

func _load_question(index: int) -> void:
	if index >= questions.size():
		_show_finish()
		return

	input_locked = false
	question_start_msec = Time.get_ticks_msec()
	current_question_index = index
	var current_question: Dictionary = questions[current_question_index]

	question_counter_label.text = "PERGUNTA %s/%s" % [current_question_index + 1, questions.size()]
	question_text_label.text = str(current_question["pergunta"])
	_clear_options()

	var letters := ["A", "B", "C", "D"]
	var options: Array = current_question["opcoes_embaralhadas"]
	for i in range(options.size()):
		var option_text := str(options[i])
		var button := Button.new()
		button.name = "Option%s" % letters[i]
		button.text = "%s. %s" % [letters[i], option_text]
		button.custom_minimum_size = Vector2(720, 62)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		FontScale.set_size(button, 22)
		button.add_theme_stylebox_override("normal", _make_button_style(Color(0.08, 0.1, 0.22, 0.86), Color(0.45, 0.45, 0.65)))
		button.add_theme_stylebox_override("hover", _make_button_style(Color(1.0, 0.82, 0.0, 0.24), Color(1.0, 0.9, 0.25), 3))
		button.add_theme_stylebox_override("pressed", _make_button_style(Color(1.0, 0.82, 0.0, 0.33), Color(1.0, 1.0, 1.0), 3))
		button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.08, 0.1, 0.22, 0.56), Color(0.25, 0.25, 0.38)))
		button.add_theme_color_override("font_color", Color(1, 1, 1))
		button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
		button.set_meta("answer_text", option_text)
		button.pressed.connect(_on_option_pressed.bind(option_text, button))
		options_box.add_child(button)
		option_buttons.append(button)
	_refit_options()

## V0.16.4: respostas quebram linha e crescem em altura conforme a fonte (antes: altura fixa cortava o texto na fonte Extra grande).
func _refit_options() -> void:
	if not is_inside_tree():
		return
	if layout_fit != null:
		layout_fit.schedule()

func _fit_buttons_scaled(k: float) -> void:
	AnswerLayout.fit_option_buttons(option_buttons, get_viewport_rect().size.x - 92.0, 62.0 * k, 0.0, 0.0)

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

	var current_question: Dictionary = questions[current_question_index]
	var correct_text := str(current_question["texto_correto"])
	var correct_reason := str(current_question["motivo_correto"])
	var is_correct := selected_text == correct_text
	var elapsed_seconds: float = float(Time.get_ticks_msec() - question_start_msec) / 1000.0
	var awarded_points: int = correct_points
	if is_correct:
		awarded_points = DifficultyManager.get_time_adjusted_points(correct_points, elapsed_seconds)

	_highlight_answer(selected_button, correct_text, is_correct)
	_spawn_coin_burst(selected_button.get_global_rect().get_center())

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

	await _show_feedback(is_correct, selected_text, correct_text, correct_reason, elapsed_seconds, awarded_points)
	if not is_inside_tree():
		return
	feedback_layer.visible = false
	_load_question(current_question_index + 1)

func _highlight_answer(selected_button: Button, correct_text: String, is_correct: bool) -> void:
	for button in option_buttons:
		var answer := str(button.get_meta("answer_text"))
		if answer == correct_text:
			button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.0, 0.48, 0.16, 0.94), Color(0.6, 1.0, 0.62), 3))
		elif button == selected_button and not is_correct:
			button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.55, 0.0, 0.0, 0.94), Color(1.0, 0.55, 0.55), 3))

func _show_feedback(is_correct: bool, selected_text: String, correct_text: String, correct_reason: String, _elapsed_seconds: float, awarded_points: int) -> void:
	feedback_title_label.text = "RESPOSTA CORRETA!" if is_correct else "RESPOSTA INCORRETA"
	feedback_title_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.45) if is_correct else Color(1.0, 0.25, 0.25))
	var explanation: String = _clean_feedback_explanation(correct_text, correct_reason)
	var current_question: Dictionary = questions[current_question_index]
	var practice: String = FeedbackText.practice_line(str(current_question.get("pratica", "")))
	if is_correct:
		feedback_body_label.text = "Você marcou: %s\n\n%s%s\nPontuação adquirida: +%s" % [correct_text, explanation, practice, awarded_points]
	else:
		var why_not: String = FeedbackText.why_not_line(FeedbackText.reason_for_text(current_question.get("motivos_texto", {}), selected_text), "Essa opção não responde corretamente ao conceito pedido.")
		feedback_body_label.text = "Você escolheu: %s\n%s\n\nResposta correta: %s\n%s%s\nPontuação perdida: %s" % [selected_text, why_not, correct_text, explanation, practice, wrong_points]
	feedback_layer.visible = true
	AnswerLayout.fit_feedback(feedback_panel, feedback_body_scroll, feedback_body_label, 760.0)
	await _wait_for_feedback_continue()

func _clean_feedback_explanation(answer_text: String, explanation_text: String) -> String:
	var answer := answer_text.strip_edges()
	var explanation := explanation_text.strip_edges()
	if explanation == "" or explanation.to_lower() == answer.to_lower():
		return "%s é o conceito correto para a situação apresentada." % answer
	return explanation

func _show_finish() -> void:
	input_locked = true
	if has_node("/root/AchievementManager") and correct_answers_count >= questions.size():
		AchievementManager.unlock("mente_milionaria")
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("correto")
	finish_score_label.text = "Saldo Final: %s pontos" % ScoreManager.get_score()
	finish_layer.visible = true

func _on_finish_continue_pressed() -> void:
	if has_node("/root/AudioManager"):
		AudioManager.play_click()
	# V0.15: desempenho da estacao para o feedback do anfitriao (GameManager.report_stage).
	GameManager.report_stage({"total": questions.size(), "correct": correct_answers_count})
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

func _create_money_particles() -> void:
	money_particles.clear()
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0:
		viewport_size = Vector2(1280, 720)
	for i in range(WebLite.scaled_count(MONEY_PARTICLE_COUNT)):
		var label := Label.new()
		label.text = "$"
		FontScale.skip(label)
		label.add_theme_font_size_override("font_size", randi_range(24, 54))
		label.add_theme_color_override("font_color", [Color(1.0, 0.84, 0.0, 0.42), Color(0.0, 1.0, 0.35, 0.32), Color(0.6, 0.9, 1.0, 0.28)].pick_random())
		label.position = Vector2(randf_range(0, viewport_size.x), randf_range(0, viewport_size.y))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		particles_layer.add_child(label)
		money_particles.append({
			"node": label,
			"speed": randf_range(18.0, 70.0),
			"drift": randf_range(-18.0, 18.0),
			"phase": randf_range(0.0, TAU)
		})

func _update_money_particles(delta: float) -> void:
	if money_particles.is_empty():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0:
		return
	for particle in money_particles:
		var label: Label = particle["node"]
		var pos := label.position
		pos.y -= float(particle["speed"]) * delta
		pos.x += sin(Time.get_ticks_msec() * 0.001 + float(particle["phase"])) * float(particle["drift"]) * delta
		if pos.y < -70:
			pos.y = viewport_size.y + randf_range(20, 140)
			pos.x = randf_range(0, viewport_size.x)
		label.position = pos

func _spawn_coin_burst(center: Vector2) -> void:
	if not _animations_enabled():
		return
	for i in range(16):
		var label := Label.new()
		label.text = "$"
		label.position = center
		FontScale.skip(label)
		label.add_theme_font_size_override("font_size", randi_range(22, 38))
		label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.0))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		var target := center + Vector2(randf_range(-120, 120), randf_range(-120, 80))
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(label, "position", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(label, "modulate:a", 0.0, 0.45)
		tween.finished.connect(label.queue_free)

func _start_screen_shake() -> void:
	if not _animations_enabled():
		return
	var original_position := root_margin.position
	var tween := create_tween()
	for i in range(8):
		var offset := Vector2(randf_range(-10, 10), randf_range(-8, 8))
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
