class_name ColonyPage
extends Page
## Onglet « Colonie » : note, objectif en cours, entretien, équipage et santé.
## Chaque bloc montre l'essentiel ; le détail (jauges de la note, équipage) se déplie au toucher.

var _objective_title: Label
var _objective_text: Label
var _objective_bar: ProgressBar
var _objective_caption: Label
var _objective_reward: HBoxContainer
var _crew_title: Label
var _crew: VBoxContainer
var _crew_summary: Label
var _grade: Label
var _score: Label
var _score_bar: ProgressBar
var _rating_bars: Array[ProgressBar] = []
var _rating_values: Array[Label] = []
var _rating_tip: Label
var _care: Button
var _challenge: PanelContainer
var _challenge_title: Label
var _challenge_text: Label
var _challenge_bar: ProgressBar

signal maintenance_requested
signal expeditions_requested

var _era: Label
## Vrai quand le joueur a touché le titre de l'ère : il montre alors sa phrase complète.
var _era_open := false
var _trips: Button
var _challenge_reward: HBoxContainer
var _info: HFlowContainer


func _ready() -> void:
	_era = add_subtitle("")
	_era.mouse_filter = Control.MOUSE_FILTER_STOP
	_era.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
			_era_open = not _era_open
			refresh())

	list.add_child(_rating_panel())

	_objective_title = UiFx.label("", "HeadingLabel")
	_objective_text = UiFx.paragraph("", "BodyLabel")
	_objective_reward = UiFx.hbox(6)
	_objective_bar = ProgressBar.new()
	_objective_bar.show_percentage = false
	_objective_bar.custom_minimum_size.y = 12
	_objective_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_caption = UiFx.label("", "CaptionLabel")
	var objective := UiFx.panel("Row", UiFx.vbox(6, [
		UiFx.hbox(8, [UiFx.image(UiFx.icon("target"), 24, Palette.ACCENT), _objective_caption]),
		_objective_title, _objective_text, _objective_bar, _objective_reward,
	]))
	objective.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(objective)

	_challenge_title = UiFx.label("", "HeadingLabel")
	_challenge_text = UiFx.paragraph("", "SmallLabel")
	_challenge_reward = UiFx.hbox(6)
	_challenge_bar = ProgressBar.new()
	_challenge_bar.show_percentage = false
	_challenge_bar.custom_minimum_size.y = 10
	_challenge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_challenge_bar.theme_type_variation = "MilestoneBar"
	var caption := UiFx.label("Défi facultatif", "CaptionLabel")
	caption.add_theme_color_override("font_color", Palette.MONEY)
	_challenge = UiFx.panel("Row", UiFx.vbox(4, [
		UiFx.hbox(8, [UiFx.image(UiFx.icon("check"), 24, Palette.MONEY), caption]),
		_challenge_title, _challenge_text, _challenge_bar, _challenge_reward,
	]))
	_challenge.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(_challenge)

	_care = Button.new()
	_care.custom_minimum_size = Vector2(0, 60)
	_care.focus_mode = Control.FOCUS_NONE
	_care.pressed.connect(func() -> void:
		AudioManager.play("click")
		maintenance_requested.emit())
	list.add_child(_care)
	_trips = Button.new()
	_trips.theme_type_variation = "PurpleButton"
	_trips.custom_minimum_size = Vector2(0, 60)
	_trips.focus_mode = Control.FOCUS_NONE
	_trips.pressed.connect(func() -> void:
		AudioManager.play("click")
		expeditions_requested.emit())
	list.add_child(_trips)

	_crew_title = UiFx.label("", "HeadingLabel")
	_crew_summary = UiFx.label("", "SmallLabel")
	_crew = UiFx.vbox(8)
	_info = HFlowContainer.new()
	_info.add_theme_constant_override("h_separation", 16)
	_info.add_theme_constant_override("v_separation", 6)
	list.add_child(Foldable.new(UiFx.vbox(2, [_crew_title, _crew_summary]), UiFx.vbox(8, [_crew, _info])))
	add_bottom_padding()
	refresh()


func refresh() -> void:
	var engine := GameManager.engine
	# Le titre court suffit (« Ère 1 · Survie ») ; un toucher montre la phrase entière.
	var era_title := Tr.t(engine.era_title())
	_era.text = era_title if _era_open else era_title.split(" : ")[0]
	_trips.visible = engine.state.era >= 2 or engine.planet_id() != "mars"
	if engine.state.expedition.is_empty():
		var found := engine.state.sites_done.size()
		_trips.text = (Tr.t("Expéditions · %d sites") % found) if found > 1 else (Tr.t("Expéditions · %d site") % found)
	else:
		_trips.text = Tr.t("Rover en route : %s") % Tr.t(engine.site_by_id(engine.state.expedition.site).name)
	_refresh_rating()
	var objective := engine.current_objective()
	if objective == null:
		_objective_title.text = Tr.t("Mission accomplie !")
		var campaign := GameManager.campaign
		if campaign != null and campaign.is_complete():
			_objective_text.text = Tr.t("Les cinq mondes sont accomplis, de Mars à Encelade. Vos colonies continuent de tourner : à vous de les faire grandir.")
		else:
			_objective_text.text = Tr.t("Tous les objectifs de ce monde sont remplis. D'autres colonies ont encore du travail : passez de l'une à l'autre avec le bouton planète, en haut.")
		_objective_bar.value = 100.0
	else:
		_objective_title.text = Tr.t(objective.title)
		_objective_text.text = Tr.t(objective.description)
		_objective_bar.value = engine.objective_progress(objective.id) * 100.0
	_set_reward(_objective_reward, objective.reward if objective != null else {})
	var total := 0
	var done := 0
	for o in engine.objectives:
		if o.era == engine.state.era:
			total += 1
			done += 1 if engine.state.objectives_done.has(o.id) else 0
	_objective_caption.text = Tr.t("Objectif %d / %d") % [mini(done + 1, total), total]

	var challenge := engine.current_challenge()
	_challenge.visible = not challenge.is_empty()
	if not challenge.is_empty():
		var left := maxf(0.0, float(engine.state.challenge.until) - engine.state.sol)
		_challenge_title.text = Tr.t(challenge.title)
		_challenge_text.text = Tr.t(challenge.text)
		_set_reward(_challenge_reward, challenge.reward, Tr.t("%s sol%s") % [NumberFormatter.format(left), "s" if left >= 2.0 else ""])
		_challenge_bar.value = engine.challenge_progress() * 100.0

	_crew_title.text = Tr.t("Équipage %d / %d") % [engine.state.colonists.size(), engine.housing()]
	if engine.state.era >= 3:
		_crew_title.text += Tr.t(" · %d à l'abri") % mini(engine.shelter_capacity(), engine.state.colonists.size())
	while _crew.get_child_count() < engine.state.colonists.size():
		_crew.add_child(_colonist_line())
	while _crew.get_child_count() > engine.state.colonists.size():
		var extra := _crew.get_child(_crew.get_child_count() - 1)
		_crew.remove_child(extra)
		extra.queue_free()
	var health := 0.0
	var tired := 0
	for colonist: Dictionary in engine.state.colonists:
		health += colonist.health
		tired += 1 if colonist.health <= 0.5 else 0
	if engine.state.colonists.is_empty():
		_crew_summary.text = Tr.t("Personne à bord.")
	else:
		_crew_summary.text = Tr.t("Santé %d %%") % roundi(health / engine.state.colonists.size() * 100.0)
		if tired > 0:
			_crew_summary.text += Tr.t(" · %d en mauvaise forme") % tired
	UiFx.font_color(_crew_summary, Palette.WARNING if tired > 0 else Palette.TEXT_MUTED)
	for i in engine.state.colonists.size():
		var colonist: Dictionary = engine.state.colonists[i]
		var line := _crew.get_child(i)
		(line.get_child(1) as Label).text = Tr.t("%s, %s") % [colonist.name, Tr.t(colonist.role)]
		var bar: ProgressBar = line.get_child(2)
		bar.value = colonist.health * 100.0
		bar.theme_type_variation = "ProgressBar" if colonist.health > 0.5 else "MilestoneBar"

	var broken := engine.broken_count()
	# Le bouton ne dit que ce qui demande une action : la poussière quand elle gêne, les pannes quand il y en a.
	var dusty := engine.average_dust() >= ColonyAdvisor.DUST_ALERT
	_care.text = Tr.t("Entretien")
	if dusty:
		_care.text += Tr.t(" · poussière %d %%") % roundi(engine.average_dust() * 100.0)
	if broken > 0:
		_care.text += " · " + Tr.t("%d panne%s") % [broken, "s" if broken > 1 else ""]
	_care.theme_type_variation = "GoldButton" if broken > 0 or dusty else "Button"
	var next := engine.state.next_resupply - engine.state.sol
	var housing_left := engine.housing() - engine.state.colonists.size()
	var left := engine.resupplies_left()
	# Les pastilles ne sont refaites que si ce qu'elles disent a changé (la page se rafraîchit souvent).
	var info_key := str([left, snappedf(next, 0.1), housing_left, engine.recruits_left(), engine.state.evacuated])
	if _info.get_meta("key", "") == info_key:
		return
	_info.set_meta("key", info_key)
	for child in _info.get_children():
		_info.remove_child(child)
		child.queue_free()
	if left > 0:
		_info.add_child(UiFx.chip("rocket", Tr.t("Cargo de la Terre : %s sol%s") % [NumberFormatter.format(next), "s" if next >= 2.0 else ""]))
		_info.add_child(UiFx.chip("materials", Tr.t("dernier cargo") if left == 1 else Tr.t("encore %d cargos") % left,
				Palette.WARNING if left == 1 else Palette.TEXT_MUTED))
	else:
		_info.add_child(UiFx.chip("rocket", Tr.t("Plus de cargo de la Terre"), Palette.TEXT_MUTED))
	_info.add_child(UiFx.chip("person", Tr.t("Aucune place libre") if housing_left <= 0 else Tr.t("%d place%s libre%s") % [
			housing_left, "s" if housing_left > 1 else "", "s" if housing_left > 1 else ""],
			Palette.WARNING if housing_left <= 0 and engine.recruits_left() > 0 else Palette.TEXT_MUTED))
	if engine.state.evacuated > 0:
		_info.add_child(UiFx.chip("warning", Tr.t("%d évacué%s") % [engine.state.evacuated, "s" if engine.state.evacuated > 1 else ""], Palette.WARNING))


## Remplace le contenu d'une rangée de récompense par les pastilles de `reward` (cachée si vide).
func _set_reward(row: HBoxContainer, reward: Dictionary, extra := "") -> void:
	var key := str(reward) + extra
	if row.get_meta("key", "") == key:
		return
	row.set_meta("key", key)
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	row.visible = not reward.is_empty() or not extra.is_empty()
	if not reward.is_empty():
		row.add_child(UiFx.resource_chips(reward))
	if not extra.is_empty():
		row.add_child(UiFx.chip("clock", extra, Palette.TEXT_MUTED))


## Note d'efficacité : grande lettre, score, quatre jauges et le conseil le plus utile.
func _rating_panel() -> Control:
	_grade = UiFx.label("", "TitleLabel", HORIZONTAL_ALIGNMENT_CENTER)
	_grade.add_theme_font_size_override("font_size", 48)
	_grade.custom_minimum_size.x = 72
	_score = UiFx.label("", "CaptionLabel")
	var left := UiFx.vbox(0, [_grade])
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var bars := UiFx.vbox(4)
	for part in ["Fonctionnement", "Raccordement", Tr.t("Synergies"), Tr.t("Améliorations")]:
		var name := UiFx.label(part, "SmallLabel")
		name.custom_minimum_size.x = 150
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var value := UiFx.label("", "CaptionLabel", HORIZONTAL_ALIGNMENT_RIGHT)
		value.custom_minimum_size.x = 52
		_rating_bars.append(bar)
		_rating_values.append(value)
		bars.add_child(UiFx.hbox(8, [name, bar, value]))
	_rating_tip = UiFx.paragraph("", "SmallLabel")
	_rating_tip.add_theme_color_override("font_color", Palette.ACCENT)
	_rating_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_bar = ProgressBar.new()
	_score_bar.show_percentage = false
	_score_bar.custom_minimum_size.y = 10
	_score_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var summary := UiFx.vbox(6, [_score, _score_bar])
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	# Résumé : la note et sa jauge ; les quatre jauges et le conseil au toucher.
	bars.add_child(_rating_tip)
	return Foldable.new(UiFx.hbox(12, [left, summary]), bars)


func _refresh_rating() -> void:
	var rating := GameManager.engine.colony_rating()
	_grade.text = rating.grade
	UiFx.font_color(_grade, { "A": Palette.SUCCESS, "B": Palette.ACCENT, "C": Palette.MONEY,
			"D": Palette.WARNING, "E": Palette.DANGER }[rating.grade])
	_score.text = Tr.t("Efficacité · %d / 100") % roundi(rating.score)
	_score_bar.value = rating.score
	for i in rating.parts.size():
		var part: Dictionary = rating.parts[i]
		_rating_bars[i].max_value = part.max
		_rating_bars[i].value = part.value
		_rating_values[i].text = "%d/%d" % [roundi(part.value), roundi(part.max)]
	_rating_tip.text = (Tr.t("Conseil : ") + rating.tip) if not rating.tip.is_empty() else Tr.t("Colonie exemplaire, rien à redire !")


func _colonist_line() -> Control:
	var name := UiFx.label("", "BodyLabel")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(160, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return UiFx.hbox(10, [UiFx.image(UiFx.icon("person"), 24, Palette.TEXT_MUTED), name, bar])


static func _reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for r: String in reward:
		parts.append(Tr.t("%s %s") % [NumberFormatter.format(reward[r]), Tr.t(ColonyContent.RESOURCE_NAMES[r]).to_lower()])
	return ", ".join(parts)
