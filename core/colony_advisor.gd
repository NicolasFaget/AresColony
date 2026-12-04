class_name ColonyAdvisor
extends RefCounted
## Conseiller de la colonie : prévisions des réserves vitales, alertes avec la marche à suivre,
## étapes du tutoriel guidé. Fonctions pures (lecture seule de l'engine), donc testables.

## Onglets de l'interface ciblés par les conseils.
const TAB_BUILD := 0
const TAB_COLONY := 1
const TAB_RESEARCH := 2

## En dessous de ce nombre de sols de réserve, l'alerte devient rouge ; au-dessus, orange.
const DANGER_SOLS := 1.0
const WARNING_SOLS := 2.5
## Poussière moyenne à partir de laquelle on conseille un nettoyage.
const DUST_ALERT := 0.3

## Tutoriel : identifiant, consigne, onglet et cible à montrer.
const TUTORIAL := [
	{ "id": "research_moxie", "tab": TAB_RESEARCH, "target": "moxie",
		"text": "Vos réserves d'oxygène ne tiendront que quelques sols. Lancez la recherche « Électrolyse du CO₂ »." },
	{ "id": "wait_moxie", "tab": TAB_RESEARCH, "target": "moxie",
		"text": "La recherche prend un demi-sol. Astuce : accélérez le temps avec le bouton de vitesse, en haut à droite." },
	{ "id": "build_moxie", "tab": TAB_BUILD, "target": "moxie",
		"text": "Construisez un électrolyseur de CO₂ collé à l'atterrisseur : il fabrique l'oxygène avec l'air de Mars." },
	{ "id": "build_solar", "tab": TAB_BUILD, "target": "solar",
		"text": "L'électrolyseur consomme de l'énergie. Ajoutez des panneaux solaires, collés au réseau." },
	{ "id": "research_ice", "tab": TAB_RESEARCH, "target": "ice",
		"text": "L'eau va manquer. Recherchez « Glace souterraine » : elle révélera la glace du cratère." },
	{ "id": "wait_ice", "tab": TAB_RESEARCH, "target": "ice",
		"text": "La recherche avance. Quand elle sera finie, la glace apparaîtra en bleu sur la carte." },
	{ "id": "build_extractor", "tab": TAB_BUILD, "target": "extractor",
		"text": "Posez un extracteur sur une plaque de glace (zones bleutées). Le jeu vous proposera de le relier par des conduites." },
	{ "id": "build_greenhouse", "tab": TAB_RESEARCH, "target": "greenhouse",
		"text": "Les ravitaillements de nourriture diminuent. Recherchez puis construisez une serre." },
	# Ère 2 · Expansion.
	{ "id": "research_sabatier", "era": 2, "tab": TAB_RESEARCH, "target": "sabatier",
		"text": "Place à l'expansion ! Recherchez « Réaction de Sabatier » : du méthane avec l'eau et le CO₂ martien." },
	{ "id": "build_sabatier", "era": 2, "tab": TAB_BUILD, "target": "sabatier",
		"text": "Construisez un réacteur Sabatier. Collé à un électrolyseur d'eau, il consomme moins d'eau." },
	{ "id": "research_rovers", "era": 2, "tab": TAB_RESEARCH, "target": "rovers",
		"text": "Recherchez « Rovers pressurisés » pour partir explorer les environs." },
	{ "id": "build_garage", "era": 2, "tab": TAB_BUILD, "target": "garage",
		"text": "Construisez un garage à rovers, relié à la colonie." },
	{ "id": "first_expedition", "era": 2, "tab": TAB_COLONY, "target": "expeditions",
		"text": "Lancez une première expédition (20 kg de méthane) : elle rapporte une fiche et des ressources." },
	{ "id": "research_erv", "era": 2, "tab": TAB_RESEARCH, "target": "erv",
		"text": "Recherchez « Mars Direct » : la fusée du retour se remplira de votre méthane." },
	{ "id": "build_erv", "era": 2, "tab": TAB_BUILD, "target": "erv",
		"text": "Construisez le véhicule de retour, puis réunissez 200 kg de méthane." },
	# Ère 3 · Racines.
	{ "id": "research_shielding", "era": 3, "tab": TAB_RESEARCH, "target": "shielding",
		"text": "Des éruptions solaires vont frapper la colonie. Recherchez « Blindage en régolithe »." },
	{ "id": "build_bunker", "era": 3, "tab": TAB_BUILD, "target": "bunker",
		"text": "Construisez des habitats enterrés : chacun abrite 4 colons pendant une éruption." },
	{ "id": "research_fission", "era": 3, "tab": TAB_RESEARCH, "target": "fission",
		"text": "Recherchez « Réacteur à fission » : de l'énergie même la nuit et pendant les tempêtes." },
	{ "id": "build_reactor", "era": 3, "tab": TAB_BUILD, "target": "reactor",
		"text": "Construisez un réacteur à fission : collé au four à régolithe, il lui donne sa chaleur." },
	{ "id": "research_soil", "era": 3, "tab": TAB_RESEARCH, "target": "soil",
		"text": "Recherchez « Sol vivant » pour cultiver une grande serre sur un vrai sol." },
	{ "id": "build_biodome", "era": 3, "tab": TAB_BUILD, "target": "biodome",
		"text": "Construisez une serre géante : beaucoup de nourriture pour accueillir 20 colons." },
	# Ère 4 · Interplanétaire.
	{ "id": "research_spaceport", "era": 4, "tab": TAB_RESEARCH, "target": "spaceport",
		"text": "Ère 4 : recherchez « Astroport » pour relier vos colonies." },
	{ "id": "build_spaceport", "era": 4, "tab": TAB_BUILD, "target": "spaceport",
		"text": "Construisez l'astroport : un pas de tir et sa fusée." },
	{ "id": "found_outpost", "era": 4, "tab": TAB_COLONY, "target": "network",
		"text": "Fondez une deuxième colonie : bouton planète, en haut de l'écran." },
	{ "id": "first_cargo", "era": 4, "tab": TAB_COLONY, "target": "network",
		"text": "Envoyez une première cargaison vers votre nouvelle colonie." },
	{ "id": "research_buffer_gas", "era": 4, "tab": TAB_RESEARCH, "target": "buffer_gas",
		"text": "La Terre envoie une nouvelle vague de colons. Recherchez « Air à l'azote » pour bâtir de grands dômes." },
	{ "id": "build_dome", "era": 4, "tab": TAB_BUILD, "target": "dome",
		"text": "Construisez un grand dôme : 10 places, sous un air comme sur Terre." },
	{ "id": "fill_dome", "era": 4, "tab": TAB_COLONY, "target": "network",
		"text": "Le dôme est vide tant qu'il manque d'azote. Un compresseur martien en tire peu : faites-en venir de Titan ou de Cérès." },
	# Cérès.
	{ "id": "build_electrolyser", "planet": "ceres", "tab": TAB_BUILD, "target": "electrolyser",
		"text": "Pas de CO₂ sur Cérès : construisez un électrolyseur d'eau pour l'oxygène." },
	{ "id": "build_extractor", "planet": "ceres", "tab": TAB_BUILD, "target": "extractor",
		"text": "L'électrolyseur boit de l'eau : posez un extracteur sur une plaque de glace, avec des conduites." },
	{ "id": "build_kiln", "planet": "ceres", "tab": TAB_BUILD, "target": "kiln",
		"text": "Aucun ravitaillement ici : un four à régolithe fabriquera vos matériaux." },
	{ "id": "research_brines", "planet": "ceres", "tab": TAB_RESEARCH, "target": "brines",
		"text": "Recherchez « Traitement des saumures » pour exploiter l'eau salée de Cérès." },
	{ "id": "build_brine", "planet": "ceres", "tab": TAB_BUILD, "target": "brine",
		"text": "Posez une raffinerie de saumure sur la glace : de l'eau et des sels pour les matériaux." },
	{ "id": "build_tank", "planet": "ceres", "tab": TAB_BUILD, "target": "tank",
		"text": "Construisez un réservoir de méthane : sans lui, le méthane livré par Mars n'a nulle part où aller." },
	{ "id": "build_garage", "planet": "ceres", "tab": TAB_BUILD, "target": "garage",
		"text": "Construisez un garage à rovers. Les expéditions roulent au méthane : faites-en venir de Mars." },
	{ "id": "build_spaceport", "planet": "ceres", "tab": TAB_BUILD, "target": "spaceport",
		"text": "Construisez un astroport : c'est lui qui expédiera les matériaux de Cérès vers vos autres colonies." },
	{ "id": "first_export", "planet": "ceres", "tab": TAB_COLONY, "target": "network",
		"text": "Envoyez une cargaison de matériaux (bouton planète, en haut). Le vol consomme du méthane venu de Mars ; 200 matériaux au total pour l'objectif." },
	# Titan.
	{ "id": "build_electrolyser", "planet": "titan", "tab": TAB_BUILD, "target": "electrolyser",
		"text": "Pas de CO₂ sur Titan : construisez un électrolyseur d'eau pour l'oxygène." },
	{ "id": "build_extractor", "planet": "titan", "tab": TAB_BUILD, "target": "extractor",
		"text": "Le sol de Titan est de la glace d'eau : posez un extracteur n'importe où." },
	{ "id": "build_kiln", "planet": "titan", "tab": TAB_BUILD, "target": "kiln",
		"text": "Aucun ravitaillement ici : un four à régolithe fabriquera vos matériaux. Il est gourmand en énergie." },
	{ "id": "research_cryogenics", "planet": "titan", "tab": TAB_RESEARCH, "target": "cryogenics",
		"text": "Recherchez « Cryogénie du méthane » pour pomper les lacs de Titan." },
	{ "id": "build_methane_pump", "planet": "titan", "tab": TAB_BUILD, "target": "methane_pump",
		"text": "Posez une pompe à méthane au bord d'un lac (les zones sombres)." },
	{ "id": "build_garage", "planet": "titan", "tab": TAB_BUILD, "target": "garage",
		"text": "Construisez un garage à rovers : le cratère Selk vous attend." },
	{ "id": "first_expedition", "planet": "titan", "tab": TAB_COLONY, "target": "expeditions",
		"text": "Lancez une expédition avec votre méthane : ici, le carburant se pompe sur place." },
	{ "id": "build_spaceport", "planet": "titan", "tab": TAB_BUILD, "target": "spaceport",
		"text": "Construisez un astroport, et des réservoirs : Titan sera la station-service du réseau." },
	{ "id": "first_export", "planet": "titan", "tab": TAB_COLONY, "target": "network",
		"text": "Envoyez une cargaison de méthane vers une autre colonie (bouton planète, en haut) : 200 kg au total pour l'objectif." },
	# Europe.
	{ "id": "build_electrolyser", "planet": "europa", "tab": TAB_BUILD, "target": "electrolyser",
		"text": "Presque pas d'air sur Europe : l'oxygène viendra de la glace. Construisez un électrolyseur d'eau." },
	{ "id": "build_extractor", "planet": "europa", "tab": TAB_BUILD, "target": "extractor",
		"text": "Le sol d'Europe est de la glace d'eau : posez un extracteur n'importe où." },
	{ "id": "build_kiln", "planet": "europa", "tab": TAB_BUILD, "target": "kiln",
		"text": "Aucun ravitaillement ici : un four à régolithe fabriquera vos matériaux." },
	{ "id": "build_bunker", "planet": "europa", "tab": TAB_BUILD, "target": "bunker",
		"text": "Les radiations de Jupiter frappent la surface : chaque colon doit vivre dans un habitat enterré. Préparez des places avant d'en faire venir." },
	{ "id": "research_cryobot", "planet": "europa", "tab": TAB_RESEARCH, "target": "cryobot",
		"text": "Recherchez « Forage thermique » pour descendre vers l'océan." },
	{ "id": "build_cryobot", "planet": "europa", "tab": TAB_BUILD, "target": "cryobot",
		"text": "Posez la sonde cryobot sur une fracture rougeâtre : la glace y est plus jeune." },
	{ "id": "build_tank", "planet": "europa", "tab": TAB_BUILD, "target": "tank",
		"text": "Construisez un réservoir de méthane : les rovers d'Europe roulent au méthane livré par Mars." },
	{ "id": "build_garage", "planet": "europa", "tab": TAB_BUILD, "target": "garage",
		"text": "Construisez un garage à rovers : le lac de Thera Macula vous attend." },
	# Encelade.
	{ "id": "build_electrolyser", "planet": "enceladus", "tab": TAB_BUILD, "target": "electrolyser",
		"text": "Pas d'air sur Encelade : l'oxygène viendra de la glace. Construisez un électrolyseur d'eau." },
	{ "id": "build_extractor", "planet": "enceladus", "tab": TAB_BUILD, "target": "extractor",
		"text": "Le sol d'Encelade est de la glace d'eau : posez un extracteur n'importe où." },
	{ "id": "build_kiln", "planet": "enceladus", "tab": TAB_BUILD, "target": "kiln",
		"text": "Aucun ravitaillement ici : un four à régolithe fabriquera vos matériaux." },
	{ "id": "research_plume_sampling", "planet": "enceladus", "tab": TAB_RESEARCH, "target": "plume_sampling",
		"text": "Recherchez « Chimie des panaches » pour récolter l'eau des geysers." },
	{ "id": "build_plume_trap", "planet": "enceladus", "tab": TAB_BUILD, "target": "plume_trap",
		"text": "Posez le collecteur de panache sur une rayure bleutée : les geysers jaillissent de là." },
	{ "id": "build_tank", "planet": "enceladus", "tab": TAB_BUILD, "target": "tank",
		"text": "Construisez un réservoir de méthane : les rovers d'Encelade roulent au méthane livré par le réseau." },
	{ "id": "build_garage", "planet": "enceladus", "tab": TAB_BUILD, "target": "garage",
		"text": "Construisez un garage à rovers : les geysers de Baghdad Sulcus vous attendent." },
]


## Sols restants avant épuisement de chaque ressource vitale (INF si la réserve ne baisse pas).
static func forecast(engine: ColonyEngine) -> Dictionary:
	var flows := engine.average_flows(true)
	var result := {}
	for r in ColonyContent.VITAL:
		var flow: float = flows[r]
		result[r] = engine.state.amount(r) / -flow if flow < 0.0 else INF
	return result


## Le bandeau d'une base déserte dit tout de suite ce qui la relèvera.
static func _deserted_title(engine: ColonyEngine) -> String:
	if engine.planet_id() == "mars" and engine.recruits_left() > 0:
		var wait := maxf(0.0, engine.state.next_resupply - engine.state.sol)
		return Tr.t("Base déserte : vaisseau de recrues dans %s sol%s") % [NumberFormatter.format(wait), "s" if wait >= 2.0 else ""]
	return Tr.t("Base déserte : envoyez des colons par cargaison")


## Ce qu'une base déserte doit attendre : le prochain vaisseau de la Terre, ou une cargaison du réseau.
static func _deserted_advice(engine: ColonyEngine) -> String:
	if engine.planet_id() == "mars" and engine.recruits_left() > 0:
		var wait := maxf(0.0, engine.state.next_resupply - engine.state.sol)
		return Tr.t("Les machines vitales tournent seules. Un vaisseau de la Terre arrive dans %s sol%s avec de nouveaux colons : d'ici là, raccordez de quoi produire de l'eau et de l'oxygène.") % [
				NumberFormatter.format(wait), "s" if wait >= 2.0 else ""]
	return Tr.t("Les machines vitales tournent seules. Envoyez de nouveaux colons par cargaison depuis une autre colonie.")


## Alertes, de la plus urgente à la moins urgente :
## { "level": "danger" | "warning", "resource", "title", "advice", "tab", "target" }.
## Le module qui fabrique des matériaux à construire maintenant : débloqué, abordable, pas encore
## posé, et le plus productif de ceux-là (le four après l'atelier). Null sinon.
static func materials_maker(engine: ColonyEngine) -> Defs.Building:
	var found: Defs.Building = null
	for def in engine.buildable_defs():
		if not def.outputs.has(ColonyContent.MATERIALS) or not engine.is_unlocked(def) \
				or engine.state.amount(ColonyContent.MATERIALS) < def.cost:
			continue
		var built := false
		for building: Dictionary in engine.state.buildings:
			built = built or building.id == def.id
		if not built and (found == null or def.outputs[ColonyContent.MATERIALS] > found.outputs[ColonyContent.MATERIALS]):
			found = def
	return found


## À court de matériaux : d'où ils vont venir (prochain cargo, module ou recherche qui en fabrique).
## Vide tant que la moitié au moins des modules débloqués reste à portée de bourse.
static func materials_hint(engine: ColonyEngine) -> String:
	var have := engine.state.amount(ColonyContent.MATERIALS)
	var unlocked := 0
	var short := 0
	var producers: Array[Defs.Building] = []
	for def in engine.buildable_defs():
		if def.outputs.has(ColonyContent.MATERIALS):
			producers.append(def)
		if def.id == "link" or not engine.is_unlocked(def):
			continue
		unlocked += 1
		if def.cost > have:
			short += 1
	if unlocked == 0 or short * 2 <= unlocked:
		return ""
	var lines: Array[String] = []
	if engine.resupplies_left() > 0:
		var wait := maxf(0.1, engine.state.next_resupply - engine.state.sol)
		lines.append(Tr.t("Cargo de la Terre dans %s sol%s : +%s matériaux.") % [NumberFormatter.format(wait),
				"s" if wait >= 2.0 else "", NumberFormatter.format(ColonyEngine.RESUPPLY_MATERIALS)])
	var built := false
	for building: Dictionary in engine.state.buildings:
		for def in producers:
			built = built or building.id == def.id
	if not built:
		for def in producers:
			if engine.is_unlocked(def):
				lines.append(Tr.t("Pour en fabriquer sur place : %s (%s matériaux).") % [Tr.t(def.name), NumberFormatter.format(def.cost)])
				break
			var research: Defs.Research = engine.research_defs[def.research]
			if research.era <= engine.research_era():
				lines.append(Tr.t("Pour en fabriquer sur place : recherche « %s ».") % Tr.t(research.name))
				break
	return "\n".join(lines)


static func alerts(engine: ColonyEngine) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if engine.state.colonists.is_empty():
		list.append({ "level": "danger", "resource": ColonyContent.OXYGEN, "sols": 0.0,
			"title": _deserted_title(engine),
			"advice": _deserted_advice(engine),
			"tab": TAB_COLONY, "target": "" })
		return list
	var days := forecast(engine)
	for r in ColonyContent.VITAL:
		var left: float = days[r]
		if left > WARNING_SOLS:
			continue
		var fix := _fix(engine, r)
		list.append({
			"level": "danger" if left <= DANGER_SOLS else "warning",
			"resource": r,
			"sols": left,
			"title": Tr.t("%s : épuisé %s") % [Tr.t(ColonyContent.RESOURCE_NAMES[r]),
					Tr.t("maintenant") if left <= 0.01 else Tr.t("dans %s sol%s") % [NumberFormatter.format(left), "s" if left >= 2.0 else ""]],
			"advice": fix.text, "tab": fix.tab, "target": fix.target,
		})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sols < b.sols)

	var stalled := stalled_reactors(engine)
	if stalled > 0:
		var source := "kiln" if not engine.planet().forbidden.has("kiln") else "brine"
		list.insert(0, { "level": "danger", "resource": ColonyContent.ENERGY, "sols": 0.0,
			"title": (Tr.t("%d réacteurs à l'arrêt : plus de matériaux") % stalled) if stalled > 1 else Tr.t("Réacteur à l'arrêt : plus de matériaux"),
			"advice": Tr.t("Un réacteur use 1 matériau par sol en pièces de rechange. Fabriquez des matériaux ou faites-en livrer par cargaison."),
			"tab": TAB_BUILD, "target": source })
	else:
		var balance := engine.energy_balance()
		var stock := engine.state.amount(ColonyContent.ENERGY)
		if balance < -0.05 and stock / -balance <= WARNING_SOLS:
			var step := _energy_step(engine, Tr.t("La colonie consomme plus d'énergie qu'elle n'en produit."))
			list.append({ "level": "warning", "resource": ColonyContent.ENERGY, "sols": stock / -balance,
				"title": Tr.t("Énergie : déficit de %s kWh/sol") % NumberFormatter.format(-balance),
				"advice": step.text, "tab": step.tab, "target": step.target })

	var empty_domes := 0
	for i in engine.state.buildings.size():
		if engine.is_linked(i) and not engine.is_pressurized(i):
			empty_domes += 1
	if empty_domes > 0:
		list.append({ "level": "warning", "resource": ColonyContent.NITROGEN, "sols": INF,
			"title": Tr.t("%d grands dômes sans azote") % empty_domes if empty_domes > 1 else Tr.t("Grand dôme sans azote"),
			"advice": Tr.t("Sans azote, le dôme ne loge personne. Construisez un compresseur d'azote (peu efficace sur Mars) ou faites-en livrer de Titan ou de Cérès."),
			"tab": TAB_BUILD, "target": "n2_compressor" if not engine.planet().forbidden.has("n2_compressor") else "brine" })

	var isolated := 0
	for i in engine.state.buildings.size():
		if not engine.is_linked(i):
			isolated += 1
	if isolated > 0:
		list.append({ "level": "warning", "resource": "", "sols": INF,
			"title": (Tr.t("%d modules isolés") % isolated) if isolated > 1 else Tr.t("1 module isolé"),
			"advice": Tr.t("Un module ne fonctionne que s'il touche un module relié à l'atterrisseur. Touchez ici : le jeu vous y emmène, conduite en main."),
			"tab": TAB_BUILD, "target": "isolated" })

	if engine.state.era >= 3 and (engine.is_flare() or engine.flare_soon()):
		var exposed := maxi(0, engine.state.colonists.size() - engine.shelter_capacity())
		if exposed > 0:
			var researched := engine.state.research_done.has("shielding")
			list.insert(0, { "level": "danger", "resource": "", "sols": 0.0,
				"title": (Tr.t("Éruption solaire ! %d colon%s sans abri") if engine.is_flare() else Tr.t("Éruption solaire imminente : %d colon%s sans abri")) % [
						exposed, "s" if exposed > 1 else ""],
				"advice": Tr.t("Construisez des habitats enterrés : 4 places à l'abri chacun.") if researched
						else Tr.t("Recherchez « Blindage en régolithe » pour construire des abris."),
				"tab": TAB_BUILD if researched else TAB_RESEARCH, "target": "bunker" if researched else "shielding" })
	# Europe : les radiations de Jupiter ne s'arrêtent jamais.
	if engine.planet().get("radiation", false):
		var exposed := maxi(0, engine.state.colonists.size() - engine.shelter_capacity())
		if exposed > 0:
			list.insert(0, { "level": "danger", "resource": "", "sols": 0.0,
				"title": Tr.t("Radiations de Jupiter : %d colon%s sans abri") % [exposed, "s" if exposed > 1 else ""],
				"advice": Tr.t("Construisez des habitats enterrés : 4 places à l'abri chacun."),
				"tab": TAB_BUILD, "target": "bunker" })
	var broken := engine.broken_count()
	if broken > 0:
		var title := Tr.t("%d machine%s en panne") % [broken, "s" if broken > 1 else ""]
		var advice := Tr.t("Une machine en panne ne produit plus rien : réparez-la (matériaux).")
		# Une seule panne : on dit laquelle, et ce que coûte la réparation.
		if broken == 1:
			for i in engine.state.buildings.size():
				if engine.is_broken(i):
					title = Tr.t("En panne : %s") % Tr.t(engine.def_of(i).name)
					advice = Tr.t("Il ne produit plus rien. Réparation : %s matériaux.") % NumberFormatter.format(
							engine.repair_cost(i)[ColonyContent.MATERIALS])
		list.append({ "level": "warning", "resource": "", "sols": INF, "title": title, "advice": advice,
			"tab": TAB_COLONY, "target": "maintenance" })
	# Les cargos de la Terre s'arrêtent un jour : on le dit tant que l'atelier est encore à portée de bourse.
	var maker := materials_maker(engine)
	if maker != null:
		list.append({ "level": "warning", "resource": ColonyContent.MATERIALS, "sols": INF,
			"title": Tr.t("Matériaux : fabriquez-en sur place"),
			"advice": Tr.t("Les cargos de la Terre sont rares et s'arrêteront. Construisez : %s (+%s matériaux par sol, coût %s).") % [
					Tr.t(maker.name), NumberFormatter.format(maker.outputs[ColonyContent.MATERIALS]), NumberFormatter.format(maker.cost)],
			"tab": TAB_BUILD, "target": maker.id })
	var dust := engine.average_dust()
	if dust >= DUST_ALERT:
		list.append({ "level": "warning", "resource": ColonyContent.ENERGY, "sols": INF,
			"title": Tr.t("Panneaux poussiéreux : −%d %% d'énergie") % roundi(ColonyEngine.DUST_LOSS * dust * 100.0),
			"advice": Tr.t("Envoyez une sortie de nettoyage (elle coûte de l'oxygène), ou espérez un tourbillon de poussière."),
			"tab": TAB_COLONY, "target": "maintenance" })
	var outpost := engine.state.recruits_sent >= ColonyContent.RECRUITS.size() and engine.state.resupply_count >= ColonyEngine.RESUPPLY_LIMIT 			and engine.state.amount(ColonyContent.MATERIALS) >= 60.0
	if engine.resupplies_left() <= 1 and not _has_linked(engine, "kiln") and not _has_linked(engine, "brine") and not outpost:
		var researched := engine.state.research_done.has("regolith")
		list.append({ "level": "warning", "resource": ColonyContent.MATERIALS, "sols": INF,
			"title": Tr.t("Dernier envoi de matériaux au prochain ravitaillement") if engine.resupplies_left() == 1
					else Tr.t("La Terre n'envoie plus de matériaux"),
			"advice": Tr.t("Construisez un four à régolithe pour fabriquer vos matériaux.") if researched
					else Tr.t("Recherchez « Frittage du régolithe » pour fabriquer vos propres matériaux."),
			"tab": TAB_BUILD if researched else TAB_RESEARCH, "target": "kiln" if researched else "regolith" })
	var dilemma := engine.pending_dilemma()
	if not dilemma.is_empty():
		var left := maxf(0.0, float(engine.state.dilemma.until) - engine.state.sol)
		list.append({ "level": "warning", "resource": "", "sols": INF,
			"title": Tr.t("Décision : %s") % Tr.t(dilemma.title),
			"advice": Tr.t("À trancher dans %s sol%s, sinon : « %s ».") % [NumberFormatter.format(left), "s" if left >= 2.0 else "",
					Tr.t(dilemma.choices[engine.default_choice()].label)],
			"tab": TAB_COLONY, "target": "dilemma" })
	return list


## Réacteurs raccordés qui tournent à moins de la moitié faute de matériaux.
static func stalled_reactors(engine: ColonyEngine) -> int:
	var count := 0
	for i in engine.state.buildings.size():
		var def := engine.def_of(i)
		if def.inputs.has(ColonyContent.MATERIALS) and def.outputs.has(ColonyContent.ENERGY) \
				and engine.is_linked(i) and not engine.is_broken(i) and engine.efficiency_avg(i) < 0.5:
			count += 1
	return count


## Marche à suivre pour une ressource qui baisse, selon l'avancement de la colonie.
static func _fix(engine: ColonyEngine, resource: String) -> Dictionary:
	# La panne avant le symptôme : un producteur à l'arrêt se répare avant d'en construire un autre.
	for i in engine.state.buildings.size():
		if engine.is_broken(i) and engine.def_of(i).outputs.has(resource):
			return _step(Tr.t("En panne : %s. Réparez-le (%s matériaux) avant de construire autre chose.") % [
					Tr.t(engine.def_of(i).name), NumberFormatter.format(engine.repair_cost(i)[ColonyContent.MATERIALS])],
					TAB_COLONY, "maintenance")
	var energy_short: bool = engine.energy_balance() < 0.0
	match resource:
		ColonyContent.OXYGEN:
			if engine.planet().forbidden.has("moxie"):
				# Pas de CO₂ : l'oxygène vient de l'électrolyse de l'eau.
				if not engine.state.research_done.has("electrolysis"):
					return _step(Tr.t("Recherchez « Électrolyse de l'eau » : ici, l'oxygène vient de la glace."), TAB_RESEARCH, "electrolysis")
				if energy_short:
					return _energy_step(engine, Tr.t("Vos électrolyseurs manquent d'énergie."))
				return _step(Tr.t("Construisez un électrolyseur d'eau de plus (et de quoi l'abreuver)."), TAB_BUILD, "electrolyser")
			if not engine.state.research_done.has("moxie"):
				return _step(Tr.t("Lancez la recherche « Électrolyse du CO₂ »."), TAB_RESEARCH, "moxie")
			if energy_short:
				return _energy_step(engine, Tr.t("Vos électrolyseurs manquent d'énergie."))
			return _step(Tr.t("Construisez un électrolyseur de CO₂ de plus."), TAB_BUILD, "moxie")
		ColonyContent.WATER:
			if not engine.state.research_done.has("ice"):
				return _step(Tr.t("Lancez la recherche « Glace souterraine »."), TAB_RESEARCH, "ice")
			if energy_short:
				return _energy_step(engine, Tr.t("Les extracteurs manquent d'énergie."))
			if engine.planet().ice_everywhere:
				return _step(Tr.t("Posez un extracteur de plus : ici, le sol est de la glace."), TAB_BUILD, "extractor")
			return _step(Tr.t("Posez un extracteur sur une plaque de glace, relié par des conduites."), TAB_BUILD, "extractor")
		_:
			if not engine.state.research_done.has("greenhouse"):
				return _step(Tr.t("Recherchez la serre pressurisée (après la glace)."), TAB_RESEARCH,
						"greenhouse" if engine.state.research_done.has("ice") else "ice")
			if not engine.state.research_done.has("perchlorate"):
				return _step(Tr.t("Construisez une serre, et recherchez le lavage des perchlorates (récoltes ×2)."), TAB_BUILD, "greenhouse")
			return _step(Tr.t("Construisez une serre de plus."), TAB_BUILD, "greenhouse")


## Où mène « Montrer » pour une étape du guide : l'onglet de l'étape, sauf quand elle a deux temps
## (rechercher puis construire) et que le premier est fait.
static func step_route(engine: ColonyEngine, index: int) -> Dictionary:
	var step: Dictionary = TUTORIAL[index]
	if step.id == "build_greenhouse" and engine.state.research_done.has("greenhouse"):
		return { "tab": TAB_BUILD, "target": "greenhouse" }
	return { "tab": step.tab, "target": step.target }


## Manque d'énergie : des panneaux si le soleil suffit, sinon un réacteur (Titan, tempête...).
static func _energy_step(engine: ColonyEngine, why: String) -> Dictionary:
	if engine.effect("solar") >= 0.5:
		var batteries := engine.state.research_done.has("batteries")
		# En tempête, un panneau de plus ne donne presque rien : on ne pousse pas à dépenser les matériaux.
		if engine.is_storm():
			var left := maxf(0.1, engine.state.storm_until - engine.state.sol)
			var storm := Tr.t("Tempête, encore %s sol%s : de nouveaux panneaux ne donneraient presque rien. Gardez vos matériaux.") % [
					NumberFormatter.format(left), "s" if left >= 2.0 else ""]
			if engine.state.shelter:
				storm = Tr.t("Panneaux repliés jusqu'à la fin de la tempête, encore %s sol%s : ils ne produisent rien, en ajouter n'y change rien. Gardez vos matériaux.") % [
						NumberFormatter.format(left), "s" if left >= 2.0 else ""]
			if batteries:
				return _step(storm + " " + Tr.t("Des batteries pleines aident à passer la prochaine."), TAB_BUILD, "battery")
			return _step(storm + " " + Tr.t("Recherchez les batteries pour passer la prochaine."), TAB_RESEARCH, "batteries")
		# Des réserves pleines qui ne couvrent pas une nuit : ce sont des batteries qu'il manque, pas des panneaux.
		var night := -engine.energy_without_sun() * 0.5
		var store := engine.capacity(ColonyContent.ENERGY)
		if night > 0.0 and store < night:
			var short := Tr.t("Vos réserves pleines (%s kWh) ne couvrent pas une nuit (%s kWh).") % [
					NumberFormatter.format(store), NumberFormatter.format(ceilf(night))]
			if batteries:
				return _step(short + " " + Tr.t("Posez des batteries avant d'ajouter des panneaux."), TAB_BUILD, "battery")
			return _step(short + " " + Tr.t("Recherchez les batteries."), TAB_RESEARCH, "batteries")
		if engine.is_night():
			if batteries:
				return _step(why + " " + Tr.t("Ajoutez des panneaux solaires (ils produiront au lever du jour) et des batteries pour la nuit."), TAB_BUILD, "solar")
			return _step(why + " " + Tr.t("Ajoutez des panneaux solaires : ils produiront au lever du jour."), TAB_BUILD, "solar")
		return _step(why + " " + Tr.t("Ajoutez des panneaux solaires."), TAB_BUILD, "solar")
	if engine.state.research_done.has("fission"):
		return _step(why + " " + Tr.t("Le soleil est trop faible ici : construisez un réacteur à fission."), TAB_BUILD, "reactor")
	return _step(why + " " + Tr.t("Le soleil est trop faible ici : recherchez la fission nucléaire."), TAB_RESEARCH, "fission")


static func _step(text: String, tab: int, target: String) -> Dictionary:
	return { "text": text, "tab": tab, "target": target }


# ---------- Tutoriel ----------

## Index de la première étape non accomplie, ou -1 si le tutoriel est terminé ou passé.
## Index (dans TUTORIAL) de la première étape non accomplie du guide de l'ère en cours,
## ou -1 si ce guide est terminé ou passé.
static func tutorial_step(engine: ColonyEngine) -> int:
	var era := engine.state.era
	var planet := engine.planet_id()
	if (planet == "mars" and era == 1 and engine.state.tutorial_done) or engine.state.guides_skipped.has(era):
		return -1
	for i in era_steps(era, planet):
		if not is_step_done(engine, TUTORIAL[i].id):
			return i
	return -1


## Étapes du guide d'une ère sur un monde (index dans TUTORIAL).
static func era_steps(era: int, planet := "mars") -> Array[int]:
	var list: Array[int] = []
	for i in TUTORIAL.size():
		if TUTORIAL[i].get("era", 1) == era and TUTORIAL[i].get("planet", "mars") == planet:
			list.append(i)
	return list


static func is_step_done(engine: ColonyEngine, step_id: String) -> bool:
	var done := engine.state.research_done
	match step_id:
		"research_moxie":
			return done.has("moxie") or engine.state.research_active == "moxie"
		"wait_moxie":
			return done.has("moxie")
		"build_moxie":
			return _has_linked(engine, "moxie") or _has_linked(engine, "electrolyser")
		"build_solar":
			return _has_linked(engine, "solar")
		"research_ice":
			return done.has("ice") or engine.state.research_active == "ice"
		"wait_ice":
			return done.has("ice")
		"build_extractor":
			return _has_linked(engine, "extractor")
		"build_greenhouse":
			return _has_linked(engine, "greenhouse")
		"first_expedition":
			return engine.state.expeditions > 0 or not engine.state.expedition.is_empty()
		"found_outpost":
			return engine.campaign_colonies >= 2
		"first_cargo":
			return engine.campaign_deliveries >= 1
		"fill_dome":
			for i in engine.state.buildings.size():
				if engine.state.buildings[i].id == "dome" and engine.is_linked(i) and engine.is_pressurized(i):
					return true
			return false
		"first_export":
			return engine.state.exported_materials > 0.0 or engine.state.exported_methane > 0.0
		"build_bunker":
			return engine.shelter_capacity() >= mini(engine.state.colonists.size(), 8)
	# Les autres étapes : « research_x » (lancée ou faite) et « build_x » (module raccordé).
	if step_id.begins_with("research_"):
		var research := step_id.trim_prefix("research_")
		return done.has(research) or engine.state.research_active == research
	if step_id.begins_with("build_"):
		return _has_linked(engine, step_id.trim_prefix("build_"))
	return true


static func _has_linked(engine: ColonyEngine, def_id: String) -> bool:
	for i in engine.state.buildings.size():
		if engine.state.buildings[i].id == def_id and engine.is_linked(i):
			return true
	return false
