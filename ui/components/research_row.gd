class_name ResearchRow
extends PanelContainer
## Ligne d'une recherche : nom, effet, coût en données, état (verrouillée, disponible, en cours, faite,
## écartée par un choix exclusif).

var research: Defs.Research

var _status: Label
var _bar: ProgressBar
var _button: Button
var _cost: Label
var _summary: Label
var _action: Label


func _init(p_research: Defs.Research) -> void:
	research = p_research


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var title := UiFx.label(research.name, "HeadingLabel")
	_status = UiFx.label("", "SmallLabel")
	_bar = ProgressBar.new()
	_bar.theme_type_variation = "VioletBar"
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 10
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# La description ne s'affiche que pour ce qu'on peut lancer ou ce qui est en cours.
	_summary = UiFx.paragraph(research.summary, "BodyLabel")
	var info := UiFx.vbox(4, [title, _summary, _status, _bar])
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_button = Button.new()
	_button.theme_type_variation = "PurpleButton"
	_button.custom_minimum_size = Vector2(150, 76)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cost = UiFx.label(NumberFormatter.format(research.cost), "NumberLabel")
	_cost.add_theme_color_override("font_color", Color("#1c0f45"))
	_action = UiFx.label(Tr.t("Lancer"), "CaptionLabel", HORIZONTAL_ALIGNMENT_CENTER)
	var content := UiFx.vbox(0, [_action,
			UiFx.hbox(4, [UiFx.image(UiFx.icon("data"), 20, Color("#1c0f45")), _cost])])
	(content.get_child(1) as BoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_action.add_theme_color_override("font_color", Color("#1c0f45"))
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button.add_child(content)
	UiFx.on_tap(_button, _on_start)

	add_child(UiFx.hbox(12, [info, _button]))
	refresh()


func refresh() -> void:
	var engine := GameManager.engine
	var state := engine.research_state(research.id)
	theme_type_variation = "RowLocked" if state in ["locked", "excluded"] else "Row"
	_bar.visible = state == "active"
	_button.visible = state == "available"
	_summary.visible = state in ["available", "active"]
	var busy := not engine.state.research_active.is_empty()
	var queued := engine.state.research_next == research.id
	_action.text = Tr.t("Lancer")
	match state:
		"done":
			_status.text = Tr.t("✓ Terminée")
			UiFx.font_color(_status, Palette.SUCCESS)
		"active":
			_status.text = Tr.t("En cours… (%d %%)") % roundi(engine.state.research_progress * 100.0)
			# Dit une seule fois, ici, plutôt que sous chaque ligne.
			if engine.state.research_next.is_empty():
				_status.text += " " + Tr.t("Une seule à la fois : « Ensuite » prépare la suivante.")
			UiFx.font_color(_status, Palette.FAME)
			_bar.value = engine.state.research_progress * 100.0
		"excluded":
			_status.text = Tr.t("Écartée : vous avez choisi « %s ».") % Tr.t(engine.research_defs[research.rival].name)
			UiFx.font_color(_status, Palette.TEXT_DIM)
		"locked" when research.era > engine.research_era():
			_status.text = Tr.t("Ère %d : accomplissez d'abord l'ère en cours.") % research.era
			UiFx.font_color(_status, Palette.TEXT_DIM)
		"locked":
			var names: Array[String] = []
			for req: String in research.requires:
				names.append(Tr.t(engine.research_defs[req].name))
			_status.text = Tr.t("Nécessite : %s") % ", ".join(names)
			UiFx.font_color(_status, Palette.TEXT_DIM)
		_ when not research.rival.is_empty():
			_status.text = Tr.t("Choix exclusif : écarte « %s ».") % Tr.t(engine.research_defs[research.rival].name)
			UiFx.font_color(_status, Palette.FAME)
			var can := engine.state.research_active.is_empty() and engine.state.amount(ColonyContent.DATA) >= research.cost
			_button.disabled = not can
		_:
			_status.text = Tr.t("Durée : %s sol") % NumberFormatter.format(research.duration)
			UiFx.font_color(_status, Palette.TEXT_MUTED)
			var missing := research.cost - engine.state.amount(ColonyContent.DATA)
			if busy:
				# Une recherche tourne déjà : celle-ci peut attendre son tour.
				_button.disabled = false
				_action.text = Tr.t("Annuler") if queued else Tr.t("Ensuite")
				if queued:
					_status.text = Tr.t("Ensuite : démarre seule à la fin de la recherche en cours.")
					UiFx.font_color(_status, Palette.FAME)
			else:
				_button.disabled = missing > 0.0
				# Bouton grisé : dire pourquoi.
				if missing > 0.0:
					_status.text = (Tr.t("En attente : il manque %s données.") if queued else Tr.t("Il manque %s données.")) \
							% NumberFormatter.format(ceilf(missing))


func _on_start() -> void:
	if not GameManager.engine.state.research_active.is_empty() and research.rival.is_empty():
		AudioManager.play("click" if GameManager.engine.queue_research(research.id) else "fail")
		return
	# Couche des fenêtres de l'écran de jeu (un parent de cette ligne).
	var host: Control = null
	var node := get_parent()
	while node != null and host == null:
		if "_modal_layer" in node:
			host = node.get("_modal_layer")
		node = node.get_parent()
	if research.rival.is_empty() or host == null:
		_start()
		return
	var rival: Defs.Research = GameManager.engine.research_defs[research.rival]
	Modal.open(host, {
		"icon": "data",
		"title": Tr.t("Choisir « %s » ?") % Tr.t(research.name),
		"body": Tr.t("C'est un choix pour toute la partie : « %s » ne sera plus possible.\n\n%s") % [Tr.t(rival.name), Tr.t(rival.summary)],
		"confirm_text": Tr.t("Choisir"),
		"confirm_style": "PurpleButton",
		"cancel_text": Tr.t("Annuler"),
		"on_confirm": _start,
	})


func _start() -> void:
	if GameManager.engine.start_research(research.id):
		AudioManager.play("click")
	else:
		AudioManager.play("fail")
		UiFx.shake(_button)
