extends SceneTree
## Tests du cœur du jeu, sans interface.
## Lancement : godot --headless --path . -s tests/run_tests.gd
## Code de sortie 0 si tout passe, 1 sinon.

const R = preload("res://core/colony_content.gd")

var _failures := 0
var _checks := 0


func _init() -> void:
	_test_content()
	_test_map()
	_test_new_game()
	_test_placement()
	_test_sunlight()
	_test_production()
	_test_synergies()
	_test_cards()
	_test_upgrades()
	_test_care()
	_test_hazards()
	_test_era2()
	_test_era3()
	_test_guides()
	_test_campaign()
	_test_ceres()
	_test_titan()
	_test_network_outposts()
	_test_campaign_save()
	_test_regions()
	_test_night_and_batteries()
	_test_colonists()
	_test_research()
	_test_events()
	_test_offline()
	_test_save()
	_test_advisor()
	_test_reactor()
	_test_sanitize()
	_test_campaign_offline()
	_test_nitrogen()
	_test_test_save()
	_test_choices()
	_test_meteors_and_aurora()
	_test_world_events()
	_test_wonders()
	_test_story()
	_test_europa()
	_test_enceladus()
	_test_number_formatter()
	_test_dilemmas()
	_test_challenges()
	_simulate_campaign()
	_simulate_realtime()
	_simulate_outposts()
	print("\n%d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("ÉCHEC : ", label)


func _near(a: float, b: float, tolerance := 1e-6) -> bool:
	return absf(a - b) <= tolerance * maxf(1.0, maxf(absf(a), absf(b)))


func _engine() -> ColonyEngine:
	return ColonyEngine.new(ColonyState.new())


## Engine sans événements (tests qui sautent dans le temps) et dont la rangée à droite de
## l'atterrisseur est dégagée (les rochers sont placés au hasard).
func _calm_engine() -> ColonyEngine:
	var engine := _engine()
	engine.state.next_resupply = 1e9
	engine.state.next_storm = 1e9
	engine.state.next_dust_devil = 1e9
	engine.dust_rate = 0.0
	engine.breakdown_rate = 0.0
	var lander := engine.map.lander_cell
	for x in range(lander.x + 2, lander.x + 9):
		for y in range(lander.y - 1, lander.y + 3):
			engine.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
	return engine


## Engine avec toutes les recherches faites et beaucoup de matériaux (tests de construction).
func _rich_engine() -> ColonyEngine:
	var engine := _calm_engine()
	# Toutes les recherches, sauf les choix exclusifs (seule l'option la plus neutre pour les tests).
	for r: Defs.Research in engine.research_defs.values():
		if r.rival.is_empty():
			engine.state.research_done.append(r.id)
	engine.state.resources[R.MATERIALS] = 400.0
	return engine


# ---------- Régions ----------

func _test_regions() -> void:
	var jezero := _engine()
	var state := ColonyState.new()
	state.region = "arcadia"
	var arcadia := ColonyEngine.new(state)
	_check(arcadia.map.ice_cells().size() > jezero.map.ice_cells().size() + 20, "Arcadia : beaucoup plus de glace")
	_check(_near(arcadia.effect("solar"), 0.8) and _near(jezero.effect("solar"), 1.0), "Arcadia : moins de soleil")
	_check(arcadia.state.cards_unlocked.has("arcadia"), "Arcadia : fiche de la région")
	_check(arcadia.next_site().id == "ice_impact" and jezero.next_site().id == "delta", "sites propres à chaque région")
	arcadia.state.research_done.append("ice")
	arcadia.state.resources[R.MATERIALS] = 400.0
	var spot := ColonyBot.connected_spot(arcadia, "habitat")
	arcadia.place("habitat", spot)
	var home := arcadia.state.buildings.size() - 1
	_check(_near(arcadia._input_rate(home, R.ENERGY), arcadia.def_of(home).inputs[R.ENERGY] * 1.25), "Arcadia : chauffage +25 %")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(arcadia.state.to_dict())))
	_check(copy.region == "arcadia" and ColonyEngine.new(copy).map.tiles == arcadia.map.tiles, "région sauvegardée")


# ---------- Campagne : plusieurs colonies ----------

func _test_campaign() -> void:
	# Une ancienne sauvegarde (une seule colonie) devient une campagne.
	var old := _engine().state.to_dict()
	var migrated := Campaign.from_dict(old)
	_check(migrated.colonies.size() == 1 and migrated.active == 0, "ancienne sauvegarde convertie en campagne")

	var state := ColonyState.new()
	var campaign := Campaign.from_state(state)
	var mars := campaign.engine()
	mars.state.next_storm = 1e9
	mars.state.next_resupply = 1e9
	mars.state.next_dust_devil = 1e9
	mars.dust_rate = 0.0
	mars.breakdown_rate = 0.0
	for r: Defs.Research in mars.research_defs.values():
		mars.state.research_done.append(r.id)
	var lander := mars.map.lander_cell
	for x in range(lander.x + 2, lander.x + 9):
		for y in range(lander.y - 1, lander.y + 3):
			mars.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
	mars.state.resources[R.MATERIALS] = 400.0
	_check(not campaign.founding_problem(0).is_empty(), "fondation : il faut finir les ères de Mars")
	mars.state.era = 4
	_check(campaign.founding_problem(0).begins_with("Il faut un astroport"), "fondation : il faut un astroport")
	_check(mars.place("spaceport", lander + Vector2i(2, 0)), "pose d'un astroport")
	_check("spaceport" in mars.state.objectives_done, "objectif « Porte des étoiles »")
	mars.state.resources[R.METHANE] = 100.0
	for k in 6:
		mars.state.colonists.append({ "name": "Recrue %d" % k, "role": "pilote", "health": 1.0 })
	var crew_before := mars.state.colonists.size()
	_check(campaign.found_colony(0, "arcadia"), "départ d'un vaisseau de fondation")
	_check(mars.state.colonists.size() == crew_before - Campaign.FOUNDING_CREW, "l'équipage quitte la colonie")
	_check(campaign.shipments.size() == 1 and campaign.colonies.size() == 1, "vaisseau en vol, colonie pas encore fondée")
	var founded := [0]
	campaign.colony_founded.connect(func(_i: int) -> void: founded[0] += 1)
	campaign.advance(Campaign.SURFACE_HOP_SOLS + 0.05)
	_check(founded[0] == 1 and campaign.colonies.size() == 2, "colonie fondée à l'arrivée")
	var outpost := campaign.engines[1]
	_check(outpost.state.colonists.size() == Campaign.FOUNDING_CREW and outpost.state.region == "arcadia", "équipage et région de la nouvelle colonie")
	_check(outpost.state.research_done.size() == mars.state.research_done.size(), "le savoir est partagé")
	_check(outpost.state.name == "Arcadia Planitia" and outpost.map.tiles != mars.map.tiles, "nom et carte propres")
	_check("outpost" in mars.state.objectives_done or mars.campaign_colonies == 2, "objectif « Deuxième foyer »")
	# Arrière-plan : la colonie non affichée avance aussi.
	var sol := outpost.state.sol
	campaign.advance(0.5)
	_check(outpost.state.sol > sol + 0.4, "la colonie en arrière-plan avance")
	# Cargaison.
	mars.state.resources[R.METHANE] = 100.0
	var stock := outpost.state.amount(R.MATERIALS)
	_check(campaign.shipment_problem(0, 1, { R.MATERIALS: 500.0 }, 0).begins_with("Trop lourd"), "cargaison trop lourde")
	_check(campaign.send_cargo(0, 1, { R.MATERIALS: 50.0 }, 0), "envoi d'une cargaison")
	campaign.advance(Campaign.SURFACE_HOP_SOLS + 0.1)
	_check(outpost.state.amount(R.MATERIALS) > stock + 40.0 and campaign.deliveries == 1, "cargaison livrée")
	# Bascule et sauvegarde.
	campaign.switch_to(1)
	_check(campaign.engine() == outpost, "bascule vers la nouvelle colonie")
	campaign.found_colony(0, "jezero") if campaign.founding_problem(0).is_empty() else null
	var copy := Campaign.from_dict(JSON.parse_string(JSON.stringify(campaign.to_dict())))
	_check(copy.colonies.size() == 2 and copy.active == 1 and copy.shipments.size() == campaign.shipments.size(), "campagne sauvegardée")
	_check(copy.colonies[1].name == "Arcadia Planitia", "nom de colonie sauvegardé")


# ---------- Cérès ----------

func _test_ceres() -> void:
	var state := ColonyState.new()
	var campaign := Campaign.from_state(state)
	var mars := campaign.engine()
	mars.state.next_storm = 1e9
	mars.state.next_resupply = 1e9
	mars.state.next_dust_devil = 1e9
	mars.dust_rate = 0.0
	mars.breakdown_rate = 0.0
	for r: Defs.Research in mars.research_defs.values():
		mars.state.research_done.append(r.id)
	mars.state.era = 4
	var lander := mars.map.lander_cell
	for x in range(lander.x + 2, lander.x + 9):
		for y in range(lander.y - 1, lander.y + 3):
			mars.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
	mars.state.resources[R.MATERIALS] = 400.0
	mars.place("spaceport", lander + Vector2i(2, 0))
	for k in 8:
		mars.state.colonists.append({ "name": "Recrue %d" % k, "role": "pilote", "health": 1.0 })
	var route: Dictionary = Campaign.route("mars", "ceres")
	_check(not route.is_empty() and route.transit > 10.0, "route Mars-Cérès : un long voyage")
	# Fenêtre de tir : fermée, puis ouverte.
	campaign.time = route.phase + route.open + 1.0
	_check(not campaign.window_open("mars", "ceres") and campaign.window_wait("mars", "ceres") > 0.0, "fenêtre de tir fermée")
	mars.state.resources[R.METHANE] = 300.0
	_check(campaign.founding_problem(0, "ceres").begins_with("Fenêtre de tir fermée"), "fondation sur Cérès hors fenêtre refusée")
	_check(campaign.founding_problem(0, "arcadia").is_empty(), "fondation sur Mars possible à tout moment")
	campaign.time = route.phase + route.synodic
	_check(campaign.window_open("mars", "ceres"), "fenêtre de tir ouverte")
	var cost := campaign.founding_cost(0, "ceres")
	_check(cost[R.MATERIALS] > Campaign.FOUNDING_MATERIALS and cost[R.METHANE] > Campaign.FOUNDING_FUEL, "fonder sur Cérès coûte plus cher")
	mars.state.resources[R.MATERIALS] = 400.0
	mars.state.resources[R.METHANE] = 300.0
	_check(campaign.found_colony(0, "ceres"), "départ vers Cérès")
	campaign.advance(route.transit - 1.0)
	_check(campaign.colonies.size() == 1, "le vaisseau est encore en route")
	campaign.advance(1.5)
	_check(campaign.colonies.size() == 2 and campaign.planet_of(1) == "ceres", "colonie fondée sur Cérès")
	var ceres := campaign.engines[1]
	_check(ceres.planet().forbidden.has("moxie"), "pas d'électrolyseur de CO₂ sans air")
	_check(_near(ceres.effect("solar"), mars.effect("solar") * 0.3), "Cérès : trois fois moins de soleil")
	var reactor := false
	for building in ceres.state.buildings:
		reactor = reactor or building.id == "reactor"
	_check(reactor, "l'avant-poste arrive avec un petit réacteur")
	_check(ceres.current_objective().planet == "ceres", "objectifs propres à Cérès")
	_check(ceres.era_title().begins_with("Cérès"), "ère propre à Cérès")
	mars.deserted_stops = false
	mars._check_objectives()
	_check("ceres" in mars.state.objectives_done, "objectif « Ceinture d'astéroïdes »")
	var sol := ceres.state.sol
	ceres.advance(30.0)
	_check(not ceres.is_storm() and ceres.dust_of(0) == 0.0, "pas de tempête ni de poussière sans air")
	# Décoller de Cérès coûte bien moins que de Mars.
	_check(campaign.fuel_cost(1, "jezero", {}, 0) < campaign.fuel_cost(0, "ceres", {}, 0) * 0.5, "décollage de Cérès bon marché")
	_check(sol < ceres.state.sol, "Cérès avance")


# ---------- Avant-postes fondés sans les technologies locales ----------

## Campagne prête à fonder : Mars en ère 4 avec astroport, tout recherché sauf `missing`.
func _network_campaign(missing: Array) -> Campaign:
	var campaign := Campaign.from_state(ColonyState.new())
	var mars := campaign.engine()
	mars.state.next_storm = 1e9
	mars.state.next_resupply = 1e9
	mars.state.next_dust_devil = 1e9
	mars.dust_rate = 0.0
	mars.breakdown_rate = 0.0
	for r: Defs.Research in mars.research_defs.values():
		if not missing.has(r.id):
			mars.state.research_done.append(r.id)
	mars.state.era = 4
	var lander := mars.map.lander_cell
	for x in range(lander.x + 2, lander.x + 9):
		for y in range(lander.y - 1, lander.y + 3):
			mars.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
	mars.state.resources[R.MATERIALS] = 400.0
	mars.place("spaceport", lander + Vector2i(2, 0))
	for k in 8:
		mars.state.colonists.append({ "name": "Recrue %d" % k, "role": "pilote", "health": 1.0 })
	return campaign


func _found_on(campaign: Campaign, region: String) -> ColonyEngine:
	var mars := campaign.engines[0]
	var route: Dictionary = Campaign.route("mars", ColonyContent.REGIONS[region].planet)
	campaign.time = route.phase + route.synodic
	mars.state.resources[R.MATERIALS] = 400.0
	mars.state.resources[R.METHANE] = 600.0
	var problem := campaign.founding_problem(0, region)
	_check(campaign.found_colony(0, region), "départ vers %s %s" % [region, problem])
	campaign.advance(route.transit + 0.5)
	return campaign.engines[campaign.engines.size() - 1]


func _test_network_outposts() -> void:
	# Cérès fondée sans « Traitement des saumures » : la recherche est possible sur place.
	var campaign := _network_campaign(["brines", "cryogenics"])
	var ceres := _found_on(campaign, "ceres")
	_check(ceres.planet_id() == "ceres" and ceres.state.era == 1, "avant-poste de Cérès en ère 1")
	_check(ceres.research_era() == 4, "l'ère du réseau ouvre les recherches de l'avant-poste")
	_check(ceres.research_state("brines") == "available", "saumures recherchables depuis Cérès")
	var steps: Array[String] = []
	for i in ColonyAdvisor.era_steps(1, "ceres"):
		steps.append(ColonyAdvisor.TUTORIAL[i].id)
	_check(steps.find("research_brines") >= 0 and steps.find("research_brines") < steps.find("build_brine"),
			"guide de Cérès : rechercher avant de construire")
	ceres.state.resources[R.DATA] = 500.0
	_check(ceres.start_research("brines"), "recherche lancée sur Cérès")
	ceres.advance(4.0)
	campaign.sync_knowledge()
	_check(campaign.engines[0].state.research_done.has("brines"), "la recherche de Cérès profite à Mars")

	# Conseiller : jamais d'électrolyseur de CO₂ sans air, jamais de panneaux sous la brume de Titan.
	var fix := ColonyAdvisor._fix(ceres, R.OXYGEN)
	_check(fix.target != "moxie", "conseil d'oxygène adapté à Cérès")
	var titan_campaign := _network_campaign(["cryogenics"])
	var titan := _found_on(titan_campaign, "titan")
	_check(titan.research_state("cryogenics") == "available", "cryogénie recherchable depuis Titan")
	_check(ColonyAdvisor._energy_step(titan, "").target != "solar", "pas de panneaux conseillés sur Titan")
	_check(ColonyAdvisor._fix(titan, R.OXYGEN).target != "moxie", "conseil d'oxygène adapté à Titan")

	# Cargaison : la destination doit pouvoir loger et stocker.
	var mars := campaign.engines[0]
	var route: Dictionary = Campaign.route("mars", "ceres")
	campaign.time = route.phase + route.synodic * 3.0
	mars.state.resources[R.METHANE] = 600.0
	for k in 20:
		mars.state.colonists.append({ "name": "Renfort %d" % k, "role": "pilote", "health": 1.0 })
	var free := ceres.housing() - ceres.state.colonists.size()
	var crowd := campaign.shipment_problem(0, 1, {}, free + 1)
	_check(crowd.begins_with("Pas assez de logements"), "cargaison refusée sans logement à l'arrivée : " + crowd)
	if ceres.capacity(R.METHANE) <= 0.0:
		_check(campaign.shipment_problem(0, 1, { R.METHANE: 20.0 }, 0).begins_with("Aucun stockage"),
				"méthane refusé sans réservoir à l'arrivée")
	var too_much := ceres.capacity(R.WATER) + 10.0
	mars.state.resources[R.WATER] = mars.capacity(R.WATER)
	if too_much < Campaign.PAYLOAD_UNITS and mars.capacity(R.WATER) > too_much + 10.0:
		_check(campaign.shipment_problem(0, 1, { R.WATER: too_much }, 0).is_empty() and campaign.shipment_warning(1, { R.WATER: too_much }).begins_with("Trop"),
				"cargaison trop grosse pour l'arrivée : permise, avec un avertissement")
	_check(campaign.shipment_problem(0, 1, { R.MATERIALS: 20.0 }, 0).is_empty(), "petite cargaison acceptée")
	var lost := ceres.receive({ R.WATER: ceres.capacity(R.WATER) * 3.0 }, [])
	_check(lost.get(R.WATER, 0.0) > 0.0, "perte signalée quand le stockage déborde")
	# Place libre : le stock déjà présent à l'arrivée compte.
	var water_room := ceres.capacity(R.WATER)
	ceres.state.resources[R.WATER] = water_room * 0.8
	var partial := campaign.shipment_warning(1, { R.WATER: water_room * 0.5 })
	_check(partial.begins_with("Trop"), "avertissement quand l'arrivée est presque pleine : " + partial)
	_check(campaign.shipment_problem(0, 1, { R.WATER: water_room * 0.15 }, 0).is_empty() and campaign.shipment_warning(1, { R.WATER: water_room * 0.15 }).is_empty(),
			"cargaison acceptée sans avertissement dans la place libre")
	# Exportations : comptées au départ, même si l'arrivée déborde (sinon un réseau plein bloque les objectifs).
	mars.state.resources[R.METHANE] = 600.0
	mars.state.resources[R.MATERIALS] = 300.0
	ceres.state.resources[R.MATERIALS] = 0.0
	var exported_before := mars.state.exported_materials
	_check(campaign.send_cargo(0, 1, { R.MATERIALS: 20.0 }, 0), "première cargaison de matériaux partie")
	mars.state.resources[R.METHANE] = 600.0
	_check(campaign.send_cargo(0, 1, { R.MATERIALS: 20.0 }, 0), "seconde cargaison de matériaux partie")
	_check(_near(mars.state.exported_materials, exported_before + 40.0, 0.01), "export compté au départ")
	# Pendant le voyage, Cérès remplit ses entrepôts : il ne reste de place que pour une cargaison.
	ceres.state.resources[R.MATERIALS] = ceres.capacity(R.MATERIALS) - 20.0
	var arrival: float = campaign.shipments[-1].arrive
	campaign.time = arrival + 0.1
	campaign._deliver()
	_check(_near(mars.state.exported_materials, exported_before + 40.0, 0.01),
			"la cargaison perdue à l'arrivée reste comptée dans l'export (%.1f)" % (mars.state.exported_materials - exported_before))
	_check(ceres.state.amount(R.MATERIALS) <= ceres.capacity(R.MATERIALS) + 0.01, "le surplus est perdu, pas stocké")
	# Colonie en veille : on y arrive en pause.
	ceres.state.speed = 2
	ceres.state.resources[R.OXYGEN] = 0.0
	campaign.switch_to(1)
	_check(ceres.state.speed == 0, "arrivée sur une colonie en veille : le temps est en pause")
	ceres.state.resources[R.OXYGEN] = ceres.capacity(R.OXYGEN)
	ceres.state.speed = 1
	campaign.switch_to(0)

	# Expédition vers Ahuna Mons : le rover revient même en arrière-plan.
	campaign.switch_to(0)
	ceres.dust_rate = 0.0
	ceres.breakdown_rate = 0.0
	ceres.state.resources[R.MATERIALS] = 400.0
	var spot := ColonyBot.connected_spot(ceres, "garage")
	_check(spot.x >= 0 and ceres.place("garage", spot), "garage posé sur Cérès")
	_check(ceres.place("tank", ColonyBot.connected_spot(ceres, "tank")), "réservoir de méthane posé sur Cérès")
	var guard := 0
	while not ceres.state.sites_done.has("ahuna") and guard < 6:
		ceres.state.resources[R.METHANE] = ceres.capacity(R.METHANE)
		ceres.state.resources[R.OXYGEN] = ceres.capacity(R.OXYGEN)
		ceres.state.resources[R.WATER] = ceres.capacity(R.WATER)
		ceres.state.resources[R.FOOD] = ceres.capacity(R.FOOD)
		ceres.start_expedition()
		ceres.run_autopilot(ColonyEngine.EXPEDITION_SOLS + 0.5)
		guard += 1
	_check(ceres.state.expeditions >= 1, "expédition rentrée en arrière-plan %s %s" % [ceres.expedition_problem(), ceres.state.expedition])
	_check(ceres.state.sites_done.has("ahuna") and "ceres_ahuna" in ceres.state.objectives_done, "objectif Ahuna Mons")
	ceres.state.exported_materials = 200.0
	ceres._check_objectives()
	_check("ceres_export" in ceres.state.objectives_done, "objectif d'export de Cérès")
	titan.state.sites_done.append("selk")
	titan.state.exported_methane = 200.0
	titan._check_objectives()
	_check("titan_selk" in titan.state.objectives_done and "titan_fuel" in titan.state.objectives_done, "objectifs Selk et carburant de Titan")


# ---------- Savoir partagé : lectures et quiz ----------

## Lire une fiche ou répondre à son quiz dans une colonie vaut pour tout le réseau, tout de suite
## (même en pause) : la récompense ne se gagne qu'une fois.
func _test_shared_reading() -> void:
	var mars := _rich_engine()
	var campaign := Campaign.from_engine(mars)
	var st := ColonyState.new()
	st.region = "ceres"
	campaign._add_colony(st)
	var ceres: ColonyEngine = campaign.engines[1]
	mars.unlock_card("impacts")
	campaign.sync_knowledge()
	_check(mars.read_card("impacts") > 0.0, "première lecture récompensée")
	_check(ceres.state.cards_read.has("impacts") and ceres.read_card("impacts") == 0.0, "relire dans une autre colonie ne rapporte rien")
	mars.unlock_card("aurora")
	campaign.switch_to(1)
	_check(ceres.state.cards_unlocked.has("aurora"), "fiche débloquée partagée au changement de colonie")
	var data := ceres.state.amount(R.DATA)
	mars.answer_quiz("aurora", 0)
	_check(ceres.state.quiz_answers.has("aurora"), "quiz partagé tout de suite")
	ceres.answer_quiz("aurora", 0)
	_check(_near(ceres.state.amount(R.DATA), data), "quiz déjà répondu ailleurs : pas de seconde récompense")


# ---------- Sauvegarde de campagne ----------

func _test_campaign_save() -> void:
	var storage := SaveStorage.new()
	var service := SaveService.new(storage)
	storage.write("{ ceci n'est pas du JSON")
	service.load_campaign()
	_check(service.last_result == SaveService.LoadResult.CORRUPTED, "campagne illisible signalée")
	var campaign := Campaign.from_state(ColonyState.new())
	service.save_campaign(campaign, 1_700_000_000)
	service.save_campaign(campaign, 1_700_000_100)
	storage.write("{ abîmé")
	service.load_campaign()
	_check(service.last_result == SaveService.LoadResult.RESTORED_FROM_BACKUP, "campagne relue depuis la copie de secours")
	service = SaveService.new(SaveStorage.new())
	service.load_campaign()
	_check(service.last_result == SaveService.LoadResult.NEW_GAME, "aucune sauvegarde : nouvelle partie")
	# JSON valide mais sans partie dedans : jamais « chargé », la copie de secours prend le relais.
	var real := Campaign.from_state(ColonyState.new())
	real.colonies[0].sol = 42.0
	for bad in ["{}", "[]", "{\"colonies\": []}", "{\"colonies\": [{}]}", "{\"colonies\": 3}",
			"{\"sol\": \"beaucoup\", \"resources\": {}, \"buildings\": [], \"colonists\": []}"]:
		var store := SaveStorage.new()
		var saver := SaveService.new(store)
		saver.save_campaign(real, 1_700_000_000)
		saver.save_campaign(real, 1_700_000_100)
		store.write(bad)
		var back := saver.load_campaign()
		_check(saver.last_result == SaveService.LoadResult.RESTORED_FROM_BACKUP and _near(back.colonies[0].sol, 42.0),
				"sauvegarde sans partie (%s) : copie de secours" % bad)
		store = SaveStorage.new()
		saver = SaveService.new(store)
		store.write(bad)
		saver.load_campaign()
		_check(saver.last_result == SaveService.LoadResult.CORRUPTED, "sauvegarde sans partie (%s), sans secours : signalée" % bad)
	_test_shared_reading()
	_check(SaveService.is_campaign_data(real.to_dict()) and SaveService.is_campaign_data(real.colonies[0].to_dict()),
			"une vraie campagne et une ancienne sauvegarde restent valides")

	# Données d'une autre version : module inconnu, région inconnue, cargaisons abîmées.
	var data := campaign.to_dict()
	data.colonies[0].buildings.append({ "id": "moteur_warp", "x": 3, "y": 3, "level": 1 })
	data.colonies[0].research_done.append("teleportation")
	data.shipments = [3, { "kind": "cargo", "to": 7, "arrive": 5.0 }, { "kind": "colony", "region": "atlantide", "arrive": 2.0 },
			{ "kind": "cargo", "from": 0, "to": 0, "arrive": 9.0, "cargo": { "water": 10, "or": 5, "food": "beaucoup" },
			"colonists": [{ "name": "Zoé", "health": 4 }, 12] }]
	var loaded := Campaign.from_dict(JSON.parse_string(JSON.stringify(data)))
	_check(loaded.engines[0].state.buildings.size() == campaign.engines[0].state.buildings.size(), "module inconnu ignoré")
	_check(not loaded.engines[0].state.research_done.has("teleportation"), "recherche inconnue ignorée")
	_check(loaded.shipments.size() == 1, "cargaisons invalides écartées")
	var kept: Dictionary = loaded.shipments[0]
	_check(kept.cargo.keys() == ["water"] and kept.colonists.size() == 1 and kept.colonists[0].health == 1.0, "cargaison nettoyée")
	loaded.advance(10.0)
	_check(loaded.shipments.is_empty(), "cargaison relue livrée")

	# Un module en panne ne compte pas dans les débits (bandeau, fiches, objectif Autonomie).
	var engine := _rich_engine()
	var spot := ColonyBot.connected_spot(engine, "solar")
	engine.place("solar", spot)
	var index := engine.state.buildings.size() - 1
	var before: float = engine.average_flows()[R.ENERGY]
	engine.state.buildings[index].broken = true
	_check(engine.average_flows()[R.ENERGY] < before - 1.0 and engine.building_flows(index).is_empty(), "module en panne : aucun débit")


# ---------- Titan ----------

func _test_titan() -> void:
	var campaign := Campaign.from_state(ColonyState.new())
	var mars := campaign.engine()
	mars.state.next_storm = 1e9
	mars.state.next_resupply = 1e9
	mars.state.next_dust_devil = 1e9
	mars.dust_rate = 0.0
	mars.breakdown_rate = 0.0
	for r: Defs.Research in mars.research_defs.values():
		mars.state.research_done.append(r.id)
	mars.state.era = 4
	var lander := mars.map.lander_cell
	for x in range(lander.x + 2, lander.x + 9):
		for y in range(lander.y - 1, lander.y + 3):
			mars.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
	mars.state.resources[R.MATERIALS] = 400.0
	mars.place("spaceport", lander + Vector2i(2, 0))
	for k in 8:
		mars.state.colonists.append({ "name": "Recrue %d" % k, "role": "pilote", "health": 1.0 })
	var route: Dictionary = Campaign.route("mars", "titan")
	_check(route.transit > 60.0, "Mars-Titan : un voyage de plusieurs années (en mois de jeu)")
	_check(not mars.buildable_defs().any(func(d: Defs.Building) -> bool: return d.id == "methane_pump"), "pas de pompe à méthane dans la liste de Mars")
	campaign.time = route.phase + route.synodic
	mars.state.resources[R.MATERIALS] = 400.0
	mars.state.resources[R.METHANE] = 600.0
	_check(campaign.founding_problem(0, "titan").is_empty(), "fondation sur Titan pendant la fenêtre")
	_check(campaign.found_colony(0, "titan"), "départ vers Titan")
	campaign.advance(route.transit + 0.5)
	_check(campaign.colonies.size() == 2 and campaign.planet_of(1) == "titan", "colonie fondée sur Titan")
	var titan := campaign.engines[1]
	_check(titan.effect("solar") < 0.05, "Titan : presque pas de soleil")
	_check(titan.state.buildings.any(func(b: Dictionary) -> bool: return b.id == "reactor"), "l'avant-poste de Titan a son réacteur")
	_check(titan.placement_problem("moxie", titan.map.lander_cell).contains("CO₂") or titan.planet().forbidden.has("moxie"), "pas d'électrolyseur de CO₂ sur Titan")
	# Le sol est de la glace : l'extracteur se pose hors des lacs ; la pompe, elle, exige un lac.
	titan.state.resources[R.MATERIALS] = 400.0
	var dry := ColonyBot.connected_spot(titan, "extractor")
	_check(dry.x >= 0 and titan.map.tile_at(dry) != ColonyMap.Tile.ICE, "extracteur posé sur la glace du sol")
	_check(titan.placement_problem("methane_pump", dry).begins_with("À poser sur une plaque"), "pompe à méthane : il faut un lac")
	_check(titan.current_objective().planet == "titan" and titan.era_title().begins_with("Titan"), "objectifs et ère propres à Titan")
	mars.deserted_stops = false
	mars._check_objectives()
	_check("titan" in mars.state.objectives_done, "objectif « Aux confins »")
	# Exporter du méthane depuis Titan.
	titan.state.buildings.append({ "id": "spaceport", "x": dry.x, "y": dry.y, "level": 1 })
	titan._rebuild()
	titan.state.resources[R.METHANE] = 50.0
	campaign.time = Campaign.route("mars", "titan").phase
	if titan.has_spaceport():
		var fuel := campaign.fuel_cost(1, "jezero", { R.METHANE: 10.0 }, 0)
		_check(fuel < campaign.fuel_cost(0, "titan", { R.METHANE: 10.0 }, 0), "décoller de Titan coûte moins que de Mars")


# ---------- Guides des ères ----------

func _test_guides() -> void:
	var engine := _rich_engine()
	engine.state.tutorial_done = true
	_check(ColonyAdvisor.tutorial_step(engine) == -1, "guide de l'ère 1 passé")
	engine.state.era = 2
	engine.state.research_done.erase("sabatier")
	var step := ColonyAdvisor.tutorial_step(engine)
	_check(step >= 0 and ColonyAdvisor.TUTORIAL[step].id == "research_sabatier", "guide de l'ère 2 : première étape")
	_check(ColonyAdvisor.era_steps(2).size() == 7 and ColonyAdvisor.era_steps(3).size() == 6, "étapes des guides des ères 2 et 3")
	engine.state.research_done.append("sabatier")
	_check(ColonyAdvisor.TUTORIAL[ColonyAdvisor.tutorial_step(engine)].id == "build_sabatier", "guide : étape suivante")
	engine.state.guides_skipped.append(2)
	_check(ColonyAdvisor.tutorial_step(engine) == -1, "guide de l'ère 2 passé")
	engine.state.era = 3
	_check(ColonyAdvisor.TUTORIAL[ColonyAdvisor.tutorial_step(engine)].era == 3, "guide de l'ère 3")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.guides_skipped == [2], "guides passés sauvegardés")
	_check(ColonyAdvisor.era_steps(4).size() == 7, "guide de l'ère 4")
	var outpost_state := ColonyState.new()
	outpost_state.region = "ceres"
	var outpost := ColonyEngine.new(outpost_state)
	outpost.setup_outpost([{ "name": "A", "role": "x", "health": 1.0 }], { R.MATERIALS: 250.0 })
	var first := ColonyAdvisor.tutorial_step(outpost)
	_check(first >= 0 and ColonyAdvisor.TUTORIAL[first].get("planet", "mars") == "ceres", "guide de Cérès dans l'avant-poste")
	_check(ColonyAdvisor.era_steps(1, "titan").size() == 9, "guide de Titan")
	_check(ColonyAdvisor.era_steps(1, "europa").size() == 8, "guide d'Europe")
	_check(ColonyAdvisor.era_steps(1, "enceladus").size() == 7, "guide d'Encelade")


# ---------- Ère 3 ----------

func _test_era3() -> void:
	var engine := _rich_engine()
	engine.state.era = 2
	for objective in engine.objectives:
		if objective.era <= 2 and objective.id != "return":
			engine.state.objectives_done.append(objective.id)
	engine.state.resources[R.MATERIALS] = 400.0
	var lander := engine.map.lander_cell
	engine.place("erv", lander + Vector2i(2, 0))
	engine.state.resources[R.METHANE] = ColonyEngine.RETURN_METHANE
	engine._check_objectives()
	_check(engine.state.era == 3, "l'ère 3 commence après l'ère 2")
	_check(engine.state.cards_unlocked.has("terraforming"), "fiche sur la terraformation")
	_check(engine.state.next_flare < 1e8, "les éruptions solaires sont programmées")
	_check(engine.shelter_capacity() == 0, "aucun abri au départ")
	# Éruption sans abri : tout le monde perd de la santé.
	engine.state.next_flare = engine.state.sol + 0.01
	var flares := [0]
	engine.flare_started.connect(func() -> void: flares[0] += 1)
	engine.advance(0.2)
	_check(flares[0] == 1 and engine.is_flare(), "une éruption commence")
	var hurt := true
	for c in engine.state.colonists:
		hurt = hurt and c.health < 1.0
	_check(hurt, "sans abri, les colons prennent les radiations")
	# Avec un habitat enterré, quatre colons sont protégés.
	engine.state.resources[R.MATERIALS] = 400.0
	_check(engine.place("bunker", lander + Vector2i(4, 0)), "pose d'un habitat enterré")
	_check(engine.shelter_capacity() == 4, "l'habitat enterré abrite 4 colons")
	for c in engine.state.colonists:
		c.health = 1.0
	engine.advance(0.05)
	var safe := 0
	for c in engine.state.colonists:
		if c.health >= 1.0:
			safe += 1
	_check(safe >= mini(4, engine.state.colonists.size()), "les colons abrités sont protégés")
	_check(engine.place("reactor", lander + Vector2i(6, 0)), "pose d'un réacteur à fission")
	var reactor := engine.state.buildings.size() - 1
	_check(_near(engine._output_rate(reactor, R.ENERGY, 0.0), 60.0), "le réacteur produit même sans soleil")
	_check(not "rooted" in engine.state.objectives_done, "« Enracinés » attend les autres objectifs")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.era == 3 and _near(copy.next_flare, engine.state.next_flare), "ère 3 sauvegardée")


# ---------- Ère 2 ----------

func _test_era2() -> void:
	var engine := _rich_engine()
	engine.state.research_done.erase("sabatier")
	engine.state.research_done.erase("rovers")
	engine.state.research_done.erase("erv")
	_check(engine.research_state("sabatier") == "locked", "recherche de l'ère 2 verrouillée en ère 1")
	_check(engine.current_objective().era == 1, "objectif de l'ère 1")
	var eras: Array[int] = []
	engine.era_started.connect(func(era: int) -> void: eras.append(era))
	for objective in engine.objectives:
		if objective.era == 1 and objective.id != "autonomy":
			engine.state.objectives_done.append(objective.id)
	engine.state.autonomy_streak = ColonyEngine.AUTONOMY_GOAL
	engine._check_objectives()
	_check(engine.state.era == 2 and eras == [2], "l'ère 2 commence quand l'ère 1 est accomplie")
	_check(engine.current_objective().id == "methane", "premier objectif de l'ère 2")
	_check(engine.research_state("sabatier") == "available", "recherche de l'ère 2 disponible")
	for id in ["sabatier", "rovers", "erv"]:
		engine.state.research_done.append(id)
	engine.state.resources[R.MATERIALS] = 400.0
	var lander := engine.map.lander_cell
	_check(engine.expedition_problem().begins_with("Construisez"), "expédition : il faut un garage")
	_check(engine.place("garage", lander + Vector2i(2, 0)), "pose du garage")
	_check(engine.place("sabatier", lander + Vector2i(4, 0)), "pose d'un réacteur Sabatier")
	_check("methane" in engine.state.objectives_done, "objectif « Carburant martien »")
	engine.state.resources[R.METHANE] = 40.0
	var data := engine.state.amount(R.DATA)
	_check(engine.start_expedition() and engine.state.expedition.site == "delta", "départ vers le delta de Jezero")
	_check(not engine.start_expedition(), "une expédition à la fois")
	engine.state.sol = engine.state.expedition.until
	engine._finish_expedition()
	_check(engine.state.expeditions == 1 and "delta" in engine.state.sites_done, "retour d'expédition")
	_check(engine.state.cards_unlocked.has("jezero") and engine.state.amount(R.DATA) >= data + 30.0, "fiche et données rapportées")
	_check(engine.next_site().id == "meteorite", "site suivant")
	engine.state.resources[R.MATERIALS] = 400.0
	_check(engine.place("erv", lander + Vector2i(2, 2)), "pose du véhicule de retour")
	_check(engine.placement_problem("erv", lander + Vector2i(6, 0)).begins_with("Un seul"), "un seul véhicule de retour")
	_check(engine.capacity(R.METHANE) >= ColonyEngine.RETURN_METHANE, "le véhicule stocke le méthane du retour")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.era == 2 and copy.sites_done == engine.state.sites_done and copy.expeditions == 1, "ère et expéditions sauvegardées")


# ---------- Poussière, pannes, fin des ravitaillements ----------

func _test_hazards() -> void:
	var engine := _rich_engine()
	var lander := engine.map.lander_cell
	engine.place("solar", lander + Vector2i(2, 0))
	var panel := engine.state.buildings.size() - 1
	var clean := engine._output_rate(panel, R.ENERGY, 1.0)
	engine.dust_rate = ColonyEngine.DUST_RATE
	var hazard_crew := engine.state.colonists.duplicate(true)
	engine.advance(10.0)
	# L'équipage, sans vivres pendant ces dix sols, est remis sur pied : il faut quelqu'un pour sortir.
	engine.state.colonists.assign(hazard_crew)
	_check(engine.dust_of(panel) > 0.05, "la poussière se dépose")
	_check(engine._output_rate(panel, R.ENERGY, 1.0) < clean, "panneau poussiéreux : moins d'énergie")
	engine.state.resources[R.OXYGEN] = 40.0
	var o2 := engine.state.amount(R.OXYGEN)
	var cost := engine.cleaning_cost()
	_check(cost > 0.0 and engine.clean_panels(), "sortie de nettoyage")
	_check(engine.dust_of(panel) == 0.0 and _near(engine.state.amount(R.OXYGEN), o2 - cost), "nettoyage : propre, oxygène dépensé")
	_check(engine.cleaning_problem() == "Les panneaux sont propres.", "rien à nettoyer")

	engine.place("moxie", lander + Vector2i(3, 0))
	var machine := engine.state.buildings.size() - 1
	engine.state.buildings[machine].broken = true
	engine.advance(0.1)
	_check(engine.efficiency(machine) == 0.0 and not engine.building_status(machine).ok, "machine en panne : à l'arrêt")
	var materials := engine.state.amount(R.MATERIALS)
	_check(engine.repair(machine) and not engine.is_broken(machine), "réparation")
	_check(_near(engine.state.amount(R.MATERIALS), materials - 9.0), "réparation : 30 % du prix")
	# Tout réparer : autant de machines que les matériaux le permettent, dans l'ordre.
	engine.place("moxie", lander + Vector2i(3, 2))
	var second := engine.state.buildings.size() - 1
	engine.state.buildings[machine].broken = true
	engine.state.buildings[second].broken = true
	_check(_near(engine.repair_all_cost(), 18.0), "tout réparer : prix total")
	engine.state.resources[R.MATERIALS] = 12.0
	var fixed := engine.repair_all()
	_check(fixed == ([machine] as Array[int]) and engine.is_broken(second) and _near(engine.state.amount(R.MATERIALS), 3.0),
			"tout réparer : seulement ce qu'on peut payer")
	engine.state.resources[R.MATERIALS] = 50.0
	_check(engine.repair_all() == ([second] as Array[int]) and engine.broken_count() == 0, "tout réparer : le reste")
	# En temps réel, le jeu avance par tout petits pas (une image) : la fréquence doit rester la même.
	var rates: Array[float] = []
	for step in [0.02, 0.0005]:
		var sim := _rich_engine()
		sim.state.sol = ColonyEngine.BREAKDOWN_START
		sim.breakdown_rate = 0.5
		for k in 20:
			sim.state.buildings.append({ "id": "moxie", "x": 1 + k, "y": 1, "level": 1 })
		sim._rebuild()
		for k in 20:
			sim._connected[sim.state.buildings.size() - 1 - k] = true
		var elapsed := 0.0
		while elapsed < 1.0:
			sim.advance(step)
			elapsed += step
		rates.append(float(sim.broken_count()))
	# Attendu : 20 × (1 − e^−0,5) ≈ 8 machines en panne, quel que soit le pas.
	_check(rates[0] >= 3.0 and rates[0] <= 14.0 and rates[1] >= 3.0 and rates[1] <= 14.0,
			"pannes indépendantes de la taille des pas (%d et %d sur 20)" % [rates[0], rates[1]])
	engine.breakdown_rate = 50.0
	engine.state.sol = maxf(engine.state.sol, ColonyEngine.BREAKDOWN_START)
	engine.advance(0.5)
	_check(engine.is_broken(machine), "les machines tombent en panne")
	_check(not engine.is_broken(panel), "les panneaux ne tombent pas en panne")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.buildings[machine].get("broken") == true and copy.buildings[panel].has("dust"), "panne et poussière sauvegardées")

	var earth := _calm_engine()
	earth.state.resupply_count = ColonyEngine.RESUPPLY_LIMIT
	earth.state.next_resupply = earth.state.sol + 0.1
	var reports: Array[Dictionary] = []
	earth.resupply_arrived.connect(func(r: Dictionary) -> void: reports.append(r))
	var stock := earth.state.amount(R.MATERIALS)
	earth.advance(0.2)
	_check(_near(earth.state.amount(R.MATERIALS), stock) and earth.resupplies_left() == 0, "après six ravitaillements : plus de matériaux")
	# Sans four et sans matériaux : envoi de secours pour en construire un.
	earth.state.resources[R.MATERIALS] = 5.0
	earth.state.next_resupply = earth.state.sol + 0.1
	earth.advance(0.2)
	_check(_near(earth.state.amount(R.MATERIALS), earth.building_defs["kiln"].cost) and reports.back().rescue,
			"envoi de secours : de quoi construire un four")

	var kiln := _rich_engine()
	_check(kiln.place("kiln", kiln.map.lander_cell + Vector2i(2, 0)), "pose d'un four à régolithe")
	kiln.state.resources[R.ENERGY] = 60.0
	var before := kiln.state.amount(R.MATERIALS)
	kiln.advance(0.2)
	_check(kiln.state.amount(R.MATERIALS) > before, "le four fabrique des matériaux")


# ---------- Améliorations et note ----------

## Infirmerie : récupération trois fois plus rapide, pertes réduites ; entrepôt : plus de stockage.
func _test_care() -> void:
	var engine := _rich_engine()
	engine.state.resources[R.ENERGY] = 40.0
	var water := engine.capacity(R.WATER)
	_check(engine.place("warehouse", ColonyBot.connected_spot(engine, "warehouse")), "entrepôt posé")
	_check(_near(engine.capacity(R.WATER), water + 80.0), "entrepôt : +80 eau de stockage")
	for colonist: Dictionary in engine.state.colonists:
		colonist.health = 0.5
	engine.advance(0.5)
	var alone: float = engine.state.colonists[0].health
	_check(not engine.has_care(), "sans infirmerie : pas de soins")
	for colonist: Dictionary in engine.state.colonists:
		colonist.health = 0.5
	_check(engine.place("medbay", ColonyBot.connected_spot(engine, "medbay")), "infirmerie posée")
	engine.advance(0.05)
	_check(engine.has_care(), "infirmerie raccordée : soins actifs")
	for colonist: Dictionary in engine.state.colonists:
		colonist.health = 0.5
	engine.advance(0.5)
	_check(engine.state.colonists[0].health - 0.5 > (alone - 0.5) * 2.5, "infirmerie : récupération bien plus rapide")


func _test_upgrades() -> void:
	var engine := _rich_engine()
	engine.state.resources[R.DATA] = 100.0
	var lander := engine.map.lander_cell
	for id: String in R.UPGRADES:
		_check(engine.building_defs.has(id) and R.UPGRADES[id].size() == 2, "améliorations d'un module connu : %s" % id)
	_check(engine.max_level(0) == 1 and engine.upgrade_problem(0) != "", "l'atterrisseur ne s'améliore pas")
	_check(engine.place("solar", lander + Vector2i(2, 0)), "pose d'un panneau")
	var panel := engine.state.buildings.size() - 1
	var cost := engine.upgrade_cost(panel)
	_check(_near(cost[R.MATERIALS], 12.0) and _near(cost[R.DATA], 15.0), "coût du niveau 2")
	var materials := engine.state.amount(R.MATERIALS)
	_check(engine.upgrade(panel) and engine.level_of(panel) == 2, "amélioration au niveau 2")
	_check(_near(engine.state.amount(R.MATERIALS), materials - 12.0) and _near(engine.state.amount(R.DATA), 85.0), "amélioration payée")
	_check(_near(engine._output_rate(panel, R.ENERGY, 1.0), 10.0 * 1.3), "triple jonction : +30 %")
	_check(engine.upgrade(panel) and engine.level_of(panel) == 3, "amélioration au niveau 3")
	_check(_near(engine._output_rate(panel, R.ENERGY, 1.0), 10.0 * 1.3 * 1.2), "suivi du soleil : +20 % de plus")
	_check(not engine.upgrade(panel) and engine.upgrade_problem(panel) == "Niveau maximal atteint.", "niveau maximal")
	var housing := engine.housing()
	_check(engine.place("habitat", lander + Vector2i(3, 0)), "pose d'un habitat")
	var home := engine.state.buildings.size() - 1
	engine.state.resources[R.DATA] = 100.0
	engine.upgrade(home)
	engine.upgrade(home)
	_check(engine.housing() == housing + 4 + 2, "extension gonflable : +2 places")
	engine.state.resources[R.DATA] = 0.0
	engine.place("battery", lander + Vector2i(5, 0))
	_check(engine.upgrade_problem(engine.state.buildings.size() - 1).begins_with("Pas assez"), "données insuffisantes")
	var rating := engine.colony_rating()
	_check(rating.score > 0.0 and rating.score <= 100.0 and rating.grade in ["A", "B", "C", "D", "E"], "note de la colonie")
	_check(rating.parts.size() == 4, "note détaillée")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(int(copy.buildings[panel].level) == 3, "niveau sauvegardé")


# ---------- Fiches ----------

func _test_cards() -> void:
	var engine := _calm_engine()
	for card: Defs.Card in engine.cards.values():
		_check(not card.figure.is_empty() and engine.building_defs.has(card.visual), "fiche illustrée : %s" % card.id)
		_check(card.choices.size() == 3 and card.answer >= 0 and card.answer < 3, "quiz valide : %s" % card.id)
	var data := engine.state.amount(R.DATA)
	_check(engine.unread_cards() == 2, "deux fiches de départ à lire")
	_check(_near(engine.read_card("atmosphere"), ColonyEngine.CARD_READ_REWARD), "première lecture récompensée")
	_check(engine.read_card("atmosphere") == 0.0, "relecture sans récompense")
	_check(engine.read_card("moxie") == 0.0, "fiche verrouillée : pas de récompense")
	_check(_near(engine.state.amount(R.DATA), data + ColonyEngine.CARD_READ_REWARD), "données de lecture créditées")
	var card: Defs.Card = engine.cards["atmosphere"]
	_check(engine.answer_quiz("atmosphere", card.answer), "bonne réponse au quiz")
	_check(engine.answer_quiz("atmosphere", (card.answer + 1) % 3), "une seule tentative : la première compte")
	_check(not engine.answer_quiz("oxygen_need", (engine.cards["oxygen_need"].answer + 1) % 3), "mauvaise réponse")
	_check(engine.quiz_score() == 1, "score du quiz")
	_check(_near(engine.state.amount(R.DATA), data + ColonyEngine.CARD_READ_REWARD + ColonyEngine.QUIZ_REWARD), "données du quiz créditées")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.cards_read == engine.state.cards_read and copy.quiz_answers == engine.state.quiz_answers, "lectures et quiz sauvegardés")


# ---------- Synergies ----------

func _test_synergies() -> void:
	var engine := _rich_engine()
	var lander := engine.map.lander_cell
	for synergy: Dictionary in R.SYNERGIES:
		_check(engine.building_defs.has(synergy.building) and engine.building_defs.has(synergy.neighbor),
				"synergie entre modules connus : %s" % synergy.id)
	_check(engine.place("habitat", lander + Vector2i(2, 0)), "pose d'un habitat")
	var first := engine.state.buildings.size() - 1
	_check(engine.synergies_of(first).is_empty(), "habitat seul : pas de synergie")
	var preview := engine.preview_synergies("habitat", lander + Vector2i(4, 0))
	_check(preview.size() == 2, "aperçu : murs mitoyens pour les deux habitats")
	_check(engine.place("habitat", lander + Vector2i(4, 0)), "pose d'un second habitat collé")
	var second := engine.state.buildings.size() - 1
	_check(engine.synergies_of(first).size() == 1 and engine.synergies_of(second).size() == 1, "murs mitoyens actifs")
	var base: float = engine.def_of(first).inputs[R.ENERGY]
	_check(_near(engine._input_rate(first, R.ENERGY), base * 0.75), "murs mitoyens : −25 % d'énergie")
	_check(engine.active_synergy_count() == 2, "deux synergies actives")
	var green := engine.preview_synergies("greenhouse", lander + Vector2i(6, 0))
	_check(green.size() == 1 and green[0].synergy.id == "greenhouse_habitat", "aperçu : serre collée à l'habitat")
	_check(engine.place("greenhouse", lander + Vector2i(6, 0)), "pose de la serre")
	var house := engine.state.buildings.size() - 1
	var food: float = engine.def_of(house).outputs[R.FOOD]
	_check(_near(engine._output_rate(house, R.FOOD, 1.0), food * 1.25 * engine.effect("food")), "serre + habitat : +25 % de nourriture")
	_check(engine.demolish(second), "démolition du second habitat")
	_check(engine.synergies_of(first).is_empty(), "sans voisin, la synergie disparaît")


# ---------- Contenu ----------

func _test_content() -> void:
	var engine := _engine()
	var ids := {}
	for def: Defs.Building in engine.building_defs.values():
		_check(not ids.has(def.id), "module unique : %s" % def.id)
		ids[def.id] = true
		_check(def.research.is_empty() or engine.research_defs.has(def.research), "recherche du module existe : %s" % def.id)
		_check(def.card.is_empty() or engine.cards.has(def.card), "fiche du module existe : %s" % def.id)
		for r: String in def.inputs.keys() + def.outputs.keys() + def.storage.keys():
			_check(r in R.RESOURCES, "ressource connue (%s, %s)" % [def.id, r])
	for r: Defs.Research in engine.research_defs.values():
		_check(r.card.is_empty() or engine.cards.has(r.card), "fiche de la recherche existe : %s" % r.id)
		for req: String in r.requires:
			_check(engine.research_defs.has(req), "prérequis existe : %s" % req)
	for card: Defs.Card in engine.cards.values():
		_check(not card.sources.is_empty(), "fiche sourcée : %s" % card.id)
		for source: Array in card.sources:
			_check(str(source[1]).begins_with("https://"), "source en lien https : %s" % card.id)


func _test_map() -> void:
	var a := ColonyMap.new(7)
	var b := ColonyMap.new(7)
	_check(a.tiles == b.tiles, "carte déterministe pour une même graine")
	_check(a.ice_cells().size() >= 12, "assez de glace sur la carte")
	_check(a.tile_at(Vector2i(0, 0)) == ColonyMap.Tile.RIM, "rebord du cratère dans les coins")
	_check(a.tile_at(Vector2i(-1, 5)) == ColonyMap.Tile.RIM, "hors carte = rebord")
	for y in range(a.lander_cell.y - 1, a.lander_cell.y + 3):
		for x in range(a.lander_cell.x - 1, a.lander_cell.x + 3):
			_check(a.tile_at(Vector2i(x, y)) == ColonyMap.Tile.PLAIN, "abords de l'atterrisseur dégagés")


func _test_new_game() -> void:
	var engine := _engine()
	_check(engine.state.buildings.size() == 1 and engine.state.buildings[0].id == "lander", "partie neuve : atterrisseur")
	_check(engine.state.colonists.size() == 4 and engine.housing() == 4, "partie neuve : 4 colons logés")
	_check(engine.is_linked(0), "l'atterrisseur est raccordé")
	_check(engine.state.cards_unlocked.has("atmosphere"), "fiches de départ")
	_check(engine.current_objective().id == "first_breath", "premier objectif")


# ---------- Construction ----------

func _test_placement() -> void:
	var engine := _calm_engine()
	var lander := engine.map.lander_cell
	_check(engine.placement_problem("moxie", lander + Vector2i(2, 0)).begins_with("Recherche"), "module verrouillé")
	_check(engine.placement_problem("solar", lander).contains("occupé"), "case occupée")
	_check(engine.placement_problem("solar", Vector2i(0, 0)) != "", "rebord du cratère refusé")
	_check(engine.placement_problem("solar", Vector2i(-3, 4)) == "Hors du cratère.", "hors carte refusé")

	var beside := lander + Vector2i(2, 0)
	_check(engine.would_connect("solar", beside), "à côté de l'atterrisseur : raccordé")
	_check(not engine.would_connect("solar", lander + Vector2i(4, 0)), "à distance : non raccordé")
	var materials := engine.state.amount(R.MATERIALS)
	_check(engine.place("solar", beside), "pose d'un panneau")
	_check(_near(engine.state.amount(R.MATERIALS), materials - 15.0), "le panneau coûte 15")
	_check(engine.is_linked(1), "panneau raccordé")

	_check(engine.place("solar", lander + Vector2i(5, 0)), "pose d'un panneau isolé")
	_check(not engine.is_linked(2), "panneau isolé non raccordé")
	_check(not engine.building_status(2).ok, "statut : non raccordé")
	_check(engine.place("link", lander + Vector2i(3, 0)) and engine.place("link", lander + Vector2i(4, 0)), "pose de conduites")
	_check(engine.is_linked(2), "les conduites raccordent le panneau isolé")

	_check(not engine.demolish(0), "l'atterrisseur ne se démolit pas")
	materials = engine.state.amount(R.MATERIALS)
	_check(engine.demolish(3), "démolition d'une conduite")
	_check(_near(engine.state.amount(R.MATERIALS), materials + 2.0), "démolition : la moitié du coût rendue")
	_check(not engine.is_linked(engine.state.buildings.size() - 1), "sans la conduite, le panneau est isolé")

	var rich := _rich_engine()
	var plain := ColonyBot.connected_spot(rich, "habitat")
	_check(rich.placement_problem("extractor", plain).contains("glace"), "extracteur hors de la glace refusé")
	rich.state.resources[R.MATERIALS] = 0.0
	_check(rich.placement_problem("solar", plain).begins_with("Matériaux"), "matériaux insuffisants")


# ---------- Production ----------

func _test_sunlight() -> void:
	var engine := _engine()
	engine.state.sol = 10.0
	_check(engine.sunlight() == 0.0 and engine.is_night(), "minuit : aucun soleil")
	engine.state.sol = 10.5
	_check(_near(engine.sunlight(), PI) and not engine.is_night(), "midi : plein soleil")
	var total := 0.0
	for i in 1000:
		engine.state.sol = 10.0 + i / 1000.0
		total += engine.sunlight()
	_check(absf(total / 1000.0 - 1.0) < 0.01, "ensoleillement moyen de 1 sur un sol")
	engine.state.sol = 10.5
	engine.state.storm_until = 12.0
	_check(_near(engine.sunlight(), PI * ColonyEngine.STORM_SOLAR), "tempête : 20 % de la lumière")


func _test_production() -> void:
	var engine := _rich_engine()
	engine.deserted_stops = false
	engine.state.colonists.clear()
	engine.state.sol = 20.4
	var spot := ColonyBot.connected_spot(engine, "moxie")
	engine.place("moxie", spot)
	var o2 := engine.state.amount(R.OXYGEN)
	engine.advance(0.1)
	_check(engine.state.amount(R.OXYGEN) > o2, "électrolyseur de CO₂ alimenté : l'oxygène augmente")
	_check(_near(engine.efficiency(1), 1.0), "électrolyseur à plein régime")

	var isolated := _calm_engine()
	isolated.state.research_done.append("moxie")
	isolated.state.colonists.clear()
	isolated.place("moxie", isolated.map.lander_cell + Vector2i(5, 0))
	o2 = isolated.state.amount(R.OXYGEN)
	isolated.advance(0.5)
	_check(_near(isolated.state.amount(R.OXYGEN), o2), "électrolyseur non raccordé : rien")

	var flows := _engine().average_flows()
	_check(_near(flows[R.OXYGEN], -0.84 * 4), "bilan : 4 colons respirent 3,36 kg d'oxygène par sol")
	_check(_near(flows[R.ENERGY], 10.0 - 0.5 * 4), "bilan : l'atterrisseur produit 10 kWh, les 4 colons en utilisent 2")

	# Électrolyse de l'eau : vrai rapport de masse 8/9.
	var def: Defs.Building = engine.building_defs["electrolyser"]
	_check(absf(def.outputs[R.OXYGEN] / def.inputs[R.WATER] - 8.0 / 9.0) < 0.01, "électrolyseur d'eau : 8/9 de la masse en oxygène")


func _test_night_and_batteries() -> void:
	var engine := _rich_engine()
	engine.deserted_stops = false
	engine.state.colonists.clear()
	engine.state.sol = 30.8
	engine.place("moxie", ColonyBot.connected_spot(engine, "moxie"))
	engine.state.resources[R.ENERGY] = 1.0
	engine.advance(0.3)
	_check(engine.efficiency(1) < 0.5, "la nuit, sans réserve d'énergie, l'électrolyseur ralentit")
	_check(not engine.building_status(1).ok, "statut : manque d'énergie")
	_check(engine.building_status(1).text.contains("d'énergie"), "statut en bon français")

	var capacity := engine.capacity(R.ENERGY)
	engine.place("battery", ColonyBot.connected_spot(engine, "battery"))
	_check(_near(engine.capacity(R.ENERGY), capacity + 60.0), "batterie : +60 kWh de stockage")


# ---------- Colons ----------

func _test_colonists() -> void:
	var engine := _calm_engine()
	var evacuated: Array[String] = []
	var causes: Array[String] = []
	engine.colonist_evacuated.connect(func(n: String, c: String) -> void:
		evacuated.append(n)
		causes.append(c))
	engine.state.resources[R.OXYGEN] = 0.0
	engine.advance(0.6)
	_check(evacuated.is_empty(), "les réserves de secours laissent le temps de réagir")
	engine.advance(0.15)
	_check(not evacuated.is_empty(), "sans oxygène, un colon finit par être évacué")
	_check(causes[0].contains("oxygène"), "la cause est expliquée")
	_check(evacuated.size() < 4, "les colons ne partent pas tous en même temps")
	_check(engine.state.evacuated == evacuated.size(), "évacuations comptées")

	var healthy := _calm_engine()
	healthy.state.colonists[0].health = 0.5
	healthy.advance(1.0)
	_check(healthy.state.colonists[0].health > 0.5, "bien approvisionné, un colon reprend des forces")


# ---------- Recherche ----------

func _test_research() -> void:
	var engine := _calm_engine()
	var completed: Array[String] = []
	engine.research_completed.connect(func(id: String) -> void: completed.append(id))
	_check(engine.research_state("greenhouse") == "locked", "serre verrouillée sans la glace")
	_check(engine.research_state("moxie") == "available", "électrolyse disponible")
	var data := engine.state.amount(R.DATA)
	_check(engine.start_research("moxie"), "lancement d'une recherche")
	_check(_near(engine.state.amount(R.DATA), data - 6.0), "la recherche coûte ses données")
	_check(not engine.start_research("ice"), "une seule recherche à la fois")
	engine.advance(0.6)
	_check(completed == (["moxie"] as Array[String]), "recherche terminée après sa durée")
	_check(engine.is_unlocked(engine.building_defs["moxie"]), "module débloqué")
	_check(engine.state.cards_unlocked.has("moxie"), "fiche débloquée")

	engine.state.resources[R.DATA] = 0.0
	_check(not engine.start_research("ice"), "pas assez de données")

	# Recherche en attente : elle démarre seule, et ses données sont prélevées à ce moment-là.
	var queue := _calm_engine()
	queue.state.resources[R.DATA] = 100.0
	_check(not queue.queue_research("ice"), "rien à mettre en attente quand rien n'est en cours")
	queue.start_research("moxie")
	var before := queue.state.amount(R.DATA)
	_check(not queue.queue_research("greenhouse"), "file : pas de serre sans la glace devant elle")
	_check(queue.queue_research("ice") and queue.queue_position("ice") == 1, "recherche mise en file")
	_check(_near(queue.state.amount(R.DATA), before), "la file ne coûte rien")
	_check(queue.queue_research("greenhouse") and queue.queue_position("greenhouse") == 2,
			"file : une recherche peut suivre son préalable")
	_check(queue.queue_research("batteries") and queue.queue_position("batteries") == 3, "file : troisième place")
	_check(queue.queue_research("ice") and queue.state.research_queue == (["batteries"] as Array[String]),
			"retirer une recherche retire aussi celles qui en dépendaient")
	queue.queue_research("batteries")
	queue.queue_research("ice")
	queue.queue_research("batteries")
	_check(queue.state.research_queue == (["ice", "batteries"] as Array[String]), "file : ordre des ajouts")
	var copy := ColonyState.from_dict(queue.state.to_dict())
	_check(copy.research_queue == queue.state.research_queue, "file sauvegardée")
	queue.state.resources[R.DATA] = 0.0
	queue.advance(0.7)
	_check(queue.state.research_done.has("moxie") and queue.state.research_active.is_empty()
			and queue.queue_position("ice") == 1, "sans données, la file attend")
	queue.state.resources[R.DATA] = 50.0
	queue.advance(0.05)
	_check(queue.state.research_active == "ice" and queue.queue_position("batteries") == 1, "la tête de file démarre seule")
	_check(_near(queue.state.amount(R.DATA), 50.0 - queue.research_defs["ice"].cost, 0.5), "seule la recherche lancée est payée")
	queue.advance(queue.research_defs["ice"].duration + 0.05)
	_check(queue.state.research_active == "batteries" and queue.state.research_queue.is_empty(), "la file s'enchaîne dans l'ordre")

	# À court de matériaux : le jeu dit d'où ils viendront.
	var poor := _calm_engine()
	_check(ColonyAdvisor.materials_hint(poor).is_empty(), "matériaux suffisants : pas de message")
	poor.state.resources[R.MATERIALS] = 6.0
	var hint := ColonyAdvisor.materials_hint(poor)
	_check(hint.contains("Cargo de la Terre") and hint.contains("120"), "matériaux à sec : prochain cargo annoncé")
	_check(hint.contains("Recyclage des déchets"), "matériaux à sec : recherche du recyclage conseillée")
	poor.state.research_done.append("refab")
	_check(ColonyAdvisor.materials_hint(poor).contains("Atelier de recyclage"), "recyclage débloqué : atelier conseillé")

	# Base déserte : pas de sortie de nettoyage.
	var empty := _calm_engine()
	for i in empty.state.buildings.size():
		empty.state.buildings[i]["dust"] = 0.5
	_check(empty.cleaning_problem().is_empty(), "nettoyage possible avec un équipage")
	empty.state.colonists.clear()
	_check(not empty.cleaning_problem().is_empty() and not empty.clean_panels(), "pas de nettoyage sans colon")

	var bonus := _engine()
	bonus.state.research_done.append("recycling")
	_check(_near(bonus.colonist_needs()[R.WATER], 2.5 * 0.4), "recyclage : 60 % d'eau en moins")


# ---------- Événements ----------

func _test_events() -> void:
	var engine := _engine()
	var warned := [false]
	var started := [false]
	var resupplies: Array[Dictionary] = []
	engine.storm_warning.connect(func() -> void: warned[0] = true)
	engine.storm_started.connect(func() -> void: started[0] = true)
	engine.resupply_arrived.connect(func(r: Dictionary) -> void: resupplies.append(r))
	_check(engine.state.next_storm >= 12.0, "pas de tempête avant le sol 12")

	engine.state.resources[R.OXYGEN] = 60.0
	engine.state.sol = engine.state.next_storm - 1.5
	engine.advance(1.0)
	_check(warned[0] and not started[0], "tempête annoncée un sol à l'avance")
	engine.advance(1.0)
	_check(started[0] and engine.is_storm(), "la tempête éclate")
	_check(engine.state.cards_unlocked.has("storm"), "fiche de la tempête")
	_check(engine.state.next_storm > engine.state.storm_until, "prochaine tempête après celle-ci")

	var supply := _engine()
	supply.state.resupply_count = 0
	supply.place("habitat", ColonyBot.connected_spot(supply, "habitat"))
	var materials := supply.state.amount(R.MATERIALS)
	var arrivals: Array[Dictionary] = []
	supply.resupply_arrived.connect(func(r: Dictionary) -> void: arrivals.append(r))
	supply.state.sol = 7.99
	supply.advance(0.05)
	_check(arrivals.size() == 1, "ravitaillement au sol 8")
	_check(arrivals[0].colonists.size() == 2 and supply.state.colonists.size() == 6, "deux recrues logées dans l'habitat")
	_check(supply.state.amount(R.MATERIALS) > materials, "matériaux livrés")


func _test_offline() -> void:
	var engine := _engine()
	var evacuations := [0]
	engine.colonist_evacuated.connect(func(_n: String, _c: String) -> void: evacuations[0] += 1)
	var storm := engine.state.next_storm
	var report := engine.apply_offline_seconds(3.0 * 3600.0)
	_check(report.sols > 0.0, "hors-ligne : la colonie a continué")
	_check(report.standby == R.OXYGEN or report.standby == R.WATER, "hors-ligne : veille avant de manquer d'air ou d'eau")
	_check(evacuations[0] == 0, "hors-ligne : aucune évacuation")
	_check(engine.state.amount(R.OXYGEN) > 0.0, "veille déclenchée avant l'épuisement")
	_check(_near(engine.state.next_storm, storm + report.sols), "hors-ligne : la tempête est repoussée")

	var long := _rich_engine()
	long.state.colonists.clear()
	var capped := long.apply_offline_seconds(48.0 * 3600.0)
	_check(_near(capped.sols, ColonyEngine.OFFLINE_CAP_SECONDS / ColonyEngine.OFFLINE_SECONDS_PER_SOL, 1e-3),
			"hors-ligne plafonné à 8 h")
	_check(_engine().apply_offline_seconds(10.0).sols == 0.0, "absence très courte : rien à faire")


# ---------- Conseiller ----------

## Réacteur : en veille quand l'énergie est pleine, alerte quand il manque de matériaux.
## Sauvegarde abîmée : niveaux bornés, atterrisseur remis en tête.
func _test_sanitize() -> void:
	var source := _engine()
	source.state.research_done.append("fission")
	source.state.resources[R.MATERIALS] = 400.0
	_check(source.place("reactor", ColonyBot.connected_spot(source, "reactor")), "réacteur posé (sauvegarde abîmée)")
	var data := source.state.to_dict()
	data.buildings[1].level = 9
	data.buildings.reverse()
	var loaded := ColonyEngine.new(ColonyState.from_dict(data))
	_check(loaded.state.buildings[0].id == "lander", "atterrisseur remis en tête")
	_check(loaded.level_of(1) == loaded.max_level(1), "niveau borné au maximum du module")
	_check(loaded.is_linked(1), "le réacteur reste raccordé")
	var no_lander := source.state.to_dict()
	no_lander.buildings.remove_at(0)
	var repaired := ColonyEngine.new(ColonyState.from_dict(no_lander))
	_check(repaired.state.buildings[0].id == "lander", "atterrisseur manquant reposé")


## Absence : l'horloge de la campagne avance même si la colonie affichée se met en veille.
func _test_campaign_offline() -> void:
	var campaign := Campaign.from_state(ColonyState.new())
	var start := campaign.time
	campaign.engine().state.resources[R.OXYGEN] = 0.0
	var report := campaign.apply_offline_seconds(3.0 * 3600.0)
	var expected := 3.0 * 3600.0 / ColonyEngine.OFFLINE_SECONDS_PER_SOL
	_check(not str(report.get("standby", "")).is_empty(), "colonie affichée en veille dès le départ")
	_check(_near(campaign.time - start, expected, 0.001), "l'horloge de la campagne suit le temps écoulé (%.2f sols)" % (campaign.time - start))


## Azote : dôme vide sans azote, compresseur vingt fois moins efficace sur Mars, seconde vague de recrues.
# ---------- Choix exclusifs ----------

func _test_choices() -> void:
	var pairs := 0
	var engine := _rich_engine()
	for r: Defs.Research in engine.research_defs.values():
		if r.rival.is_empty():
			continue
		pairs += 1
		var rival: Defs.Research = engine.research_defs.get(r.rival)
		_check(rival != null and rival.rival == r.id and rival.era == r.era, "choix %s : réciproque, même ère" % r.id)
	_check(pairs == 6, "trois choix exclusifs (%d recherches)" % pairs)
	engine.state.era = 4
	engine.state.resources[R.DATA] = 500.0
	_check(engine.research_state("solid_state") == "available" and engine.research_state("hardened") == "available", "les deux options ouvertes")
	_check(engine.start_research("hardened"), "choix lancé")
	_check(engine.research_state("solid_state") == "excluded", "l'autre option est écartée dès le lancement")
	engine.advance(3.0)
	_check(engine.state.research_done.has("hardened") and engine.research_state("solid_state") == "excluded", "écartée pour de bon")
	_check(not engine.start_research("solid_state"), "option écartée : impossible à lancer")
	# Batteries à électrolyte solide : +50 % de stockage.
	var lander := engine.map.lander_cell
	var batteries := _rich_engine()
	batteries.place("battery", lander + Vector2i(2, 0))
	var before := batteries.capacity(R.ENERGY)
	batteries.state.research_done.append("solid_state")
	_check(_near(batteries.capacity(R.ENERGY) - before, 30.0), "batteries à électrolyte solide : +50 %% (+%.1f)" % (batteries.capacity(R.ENERGY) - before))
	# Forage profond : +50 % d'eau aux extracteurs.
	var drill := _rich_engine()
	var ice := ColonyBot.connected_spot(drill, "extractor")
	for cell in drill.map.ice_cells():
		if drill.placement_problem("extractor", cell).is_empty():
			ice = cell
			break
	drill.place("extractor", ice)
	var extractor := drill.state.buildings.size() - 1
	var water := drill._output_rate(extractor, R.WATER, 1.0)
	drill.state.research_done.append("deep_drill")
	drill._effect_cache.clear()
	_check(_near(drill._output_rate(extractor, R.WATER, 1.0), water * 1.5), "forage profond : +50 % d'eau")
	# Réseau : un choix lancé dans une colonie écarte l'autre option partout.
	var mars := _rich_engine()
	mars.state.resources[R.DATA] = 500.0
	mars.state.era = 4
	var campaign := Campaign.from_engine(mars)
	var st := ColonyState.new()
	st.region = "ceres"
	campaign._add_colony(st)
	campaign.sync_knowledge()
	_check(mars.start_research("closed_loop"), "Mars choisit le recyclage intégral")
	campaign.advance(0.01)
	_check(campaign.engines[1].research_state("deep_drill") == "excluded", "Cérès : le forage profond est écarté")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(mars.state.to_dict())))
	_check(copy.research_active == "closed_loop", "choix en cours sauvegardé")


# ---------- Encelade ----------

func _test_enceladus() -> void:
	var mars := _rich_engine()
	mars.state.era = 4
	var campaign := Campaign.from_engine(mars)
	var st := ColonyState.new()
	st.region = "enceladus"
	st.map_seed = 7920
	campaign._add_colony(st)
	var moon: ColonyEngine = campaign.engines[1]
	var crew := []
	for k in 4:
		crew.append({ "name": "C%d" % k, "role": "x", "health": 1.0 })
	moon.setup_outpost(crew, { R.MATERIALS: 300.0 })
	campaign.sync_knowledge()
	_check(moon.planet_id() == "enceladus" and moon.era_title().begins_with("Encelade"), "colonie sur Encelade")
	_check(moon.state.buildings.any(func(b: Dictionary) -> bool: return b.id == "reactor"), "Encelade : l'équipage arrive avec un réacteur")
	_check(not mars.placement_problem("plume_trap", mars.map.lander_cell + Vector2i(3, 0)).is_empty(), "le collecteur de panache est réservé à Encelade")
	_check(not moon.placement_problem("cryobot", ColonyBot.connected_spot(moon, "extractor")).is_empty(), "pas de sonde cryobot sur Encelade")
	moon.state.next_resupply = 1e9
	moon.breakdown_rate = 0.0
	moon.advance(2.0)
	_check(moon.state.colonists.size() == 4 and moon.state.colonists.all(func(c: Dictionary) -> bool: return c.health > 0.9),
			"Encelade : pas de radiations dangereuses")
	_check(Campaign.route("titan", "enceladus").transit < 5.0, "Encelade et Titan : quelques sols de vol entre lunes de Saturne")
	_check(Campaign.route("mars", "enceladus").transit == Campaign.route("mars", "titan").transit, "Encelade : aussi loin que Titan depuis Mars")
	_check(ColonyContent.PLANETS.enceladus.launch_fuel < ColonyContent.PLANETS.ceres.launch_fuel, "Encelade : décollage le moins cher")


# ---------- Europe ----------

func _test_europa() -> void:
	var mars := _rich_engine()
	mars.state.era = 4
	var campaign := Campaign.from_engine(mars)
	var st := ColonyState.new()
	st.region = "europa"
	st.map_seed = 7920
	campaign._add_colony(st)
	var europa: ColonyEngine = campaign.engines[1]
	var crew := []
	for k in 4:
		crew.append({ "name": "C%d" % k, "role": "x", "health": 1.0 })
	europa.setup_outpost(crew, { R.MATERIALS: 300.0 })
	campaign.sync_knowledge()
	_check(europa.planet_id() == "europa" and europa.era_title().begins_with("Europe"), "colonie sur Europe")
	_check(europa.shelter_capacity() == 4 and europa.housing() == 8, "Europe : l'équipage arrive avec un habitat enterré")
	_check(europa.state.cards_unlocked.has("europa_radiation"), "fiche des radiations de Jupiter")
	_check(not europa.placement_problem("habitat", ColonyBot.connected_spot(europa, "bunker")).is_empty(), "pas d'habitat en surface sur Europe")
	_check(not mars.placement_problem("cryobot", mars.map.lander_cell + Vector2i(3, 0)).is_empty(), "la sonde cryobot est réservée à Europe")
	europa.state.next_resupply = 1e9
	europa.breakdown_rate = 0.0
	europa.advance(1.0)
	var healthy := true
	for colonist in europa.state.colonists:
		healthy = healthy and colonist.health > 0.9
	_check(healthy, "Europe : 4 colons à l'abri, en bonne santé")
	# Deux colons de plus, sans place à l'abri : les radiations les touchent.
	europa.receive({}, [{ "name": "X", "role": "x", "health": 1.0 }, { "name": "Y", "role": "x", "health": 1.0 }])
	var alerts := ColonyAdvisor.alerts(europa)
	_check(not alerts.is_empty() and alerts[0].target == "bunker", "alerte : colons sans abri sur Europe")
	europa.advance(0.5)
	_check(europa.state.colonists[5].health < 0.8 and europa.state.colonists[0].health > 0.9, "radiations : seuls les colons sans abri en souffrent")
	var route := Campaign.route("mars", "europa")
	_check(route.transit > 30.0 and route.transit < Campaign.route("mars", "titan").transit, "Europe : plus loin que Cérès, plus près que Titan")


# ---------- Météorites et aurores ----------

func _test_meteors_and_aurora() -> void:
	var engine := _rich_engine()
	engine.breakdown_rate = 1e-9
	engine.state.era = 2
	var lander := engine.map.lander_cell
	engine.place("moxie", lander + Vector2i(2, 0))
	var moxie := engine.state.buildings.size() - 1
	var hits := []
	engine.meteor_impact.connect(func(i: int) -> void: hits.append(i))
	engine.advance(0.05)
	_check(engine.state.next_meteor > engine.state.sol + ColonyEngine.METEOR_MIN_SOLS - 0.1
			and engine.state.next_meteor < engine.state.sol + ColonyEngine.METEOR_MAX_SOLS, "météorite programmée à l'ère 2")
	engine.state.next_meteor = engine.state.sol + 0.01
	var materials := engine.state.amount(R.MATERIALS)
	engine.advance(0.05)
	_check(hits.size() == 1 and hits[0] == moxie and engine.is_broken(moxie), "météorite : le module est endommagé")
	_check(_near(engine.state.amount(R.MATERIALS), materials + ColonyEngine.METEOR_SALVAGE), "éclats récupérés")
	_check(engine.state.cards_unlocked.has("impacts"), "fiche des impacts")
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(_near(copy.next_meteor, engine.state.next_meteor), "prochaine météorite sauvegardée")
	# Pas de météorite à l'ère 1, ni sur Titan (atmosphère épaisse), ni sans pannes (tests).
	var early := _rich_engine()
	early.breakdown_rate = 1e-9
	early.advance(1.0)
	_check(early.state.next_meteor >= 1e8, "aucune météorite à l'ère 1")
	var st := ColonyState.new()
	st.region = "titan"
	st.era = 3
	var titan := ColonyEngine.new(st)
	titan.advance(1.0)
	_check(titan.state.next_meteor >= 1e8, "aucune météorite sur Titan")
	# Aurore : après une éruption solaire, sur Mars seulement.
	var aurora := _rich_engine()
	aurora.state.era = 3
	aurora.state.next_flare = aurora.state.sol + 0.01
	var seen := [0]
	aurora.aurora_started.connect(func() -> void: seen[0] += 1)
	var data := aurora.state.amount(R.DATA)
	aurora.advance(ColonyEngine.FLARE_SOLS + 0.1)
	_check(seen[0] == 1 and aurora.is_aurora(), "aurore après l'éruption")
	_check(aurora.state.amount(R.DATA) >= data + ColonyEngine.AURORA_DATA - 0.01, "aurore : des données")
	_check(aurora.state.cards_unlocked.has("aurora"), "fiche de l'aurore")
	aurora.advance(ColonyEngine.AURORA_SOLS + 0.1)
	_check(not aurora.is_aurora(), "l'aurore s'éteint")
	var ceres_state := ColonyState.new()
	ceres_state.region = "ceres"
	ceres_state.era = 3
	var ceres := ColonyEngine.new(ceres_state)
	ceres.state.next_flare = ceres.state.sol + 0.01
	ceres.advance(ColonyEngine.FLARE_SOLS + 0.1)
	_check(not ceres.is_aurora(), "pas d'aurore sur Cérès (pas d'atmosphère)")


## Un événement propre à chaque monde : programmé, sans dégâts, un gain et une fiche.
## Grands chantiers : un par monde, unique, achevé au niveau 3 ; une base déserte s'arrête.
func _test_wonders() -> void:
	var engine := _rich_engine()
	engine.state.era = 4
	engine.state.research_done.append("megaprojects")
	engine.state.resources[R.MATERIALS] = 400.0
	_check(engine.wonder_id() == "antenna", "le grand chantier de Mars est l'antenne")
	var ids := []
	for def: Defs.Building in engine.buildable_defs():
		if not def.planet.is_empty():
			ids.append(def.id)
	_check(ids == ["antenna"], "Mars ne propose que son propre grand chantier : %s" % [ids])
	var spot := ColonyBot.connected_spot(engine, "biodome")
	_check(engine.placement_problem("mass_driver", spot).contains("autre monde"), "la catapulte ne se construit pas sur Mars")
	for k in 6:
		engine.state.resources[R.MATERIALS] = 400.0
		engine.place("warehouse", ColonyBot.connected_spot(engine, "warehouse"))
	engine.state.resources[R.MATERIALS] = engine.capacity(R.MATERIALS)
	engine.state.resources[R.DATA] = 500.0
	_check(engine.capacity(R.MATERIALS) >= 800.0, "assez d'entrepôts pour le chantier")
	_check(engine.place("antenna", ColonyBot.connected_spot(engine, "antenna")), "grande antenne posée")
	_check(engine.wonder_level() == 1 and not engine.state.objectives_done.has("mars_wonder"), "chantier commencé, pas achevé")
	_check(_near(engine.objective_progress("mars_wonder"), 1.0 / 3.0), "avancement du chantier : un tiers")
	engine.state.resources[R.MATERIALS] = engine.capacity(R.MATERIALS)
	_check(ColonyBot.connected_spot(engine, "antenna").x < 0, "un seul grand chantier par colonie")
	var index := engine.state.buildings.size() - 1
	for k in 2:
		engine.state.resources[R.MATERIALS] = engine.capacity(R.MATERIALS)
		_check(engine.upgrade(index), "amélioration %d du chantier" % (k + 1))
	_check(engine.wonder_level() == 3 and engine.state.objectives_done.has("mars_wonder"), "chantier achevé : objectif atteint")
	_check(engine.state.cards_unlocked.has("dsn"), "la fiche du chantier est débloquée")
	for planet: String in R.PLANETS:
		var found := 0
		for def: Defs.Building in engine.building_defs.values():
			if def.planet == planet:
				found += 1
				_check(engine.cards.has(def.card) and R.UPGRADES.get(def.id, []).size() == 2, "chantier %s : fiche et deux améliorations" % def.id)
		_check(found == 1, "un grand chantier pour %s" % planet)

	# Base déserte : les machines vitales tournent seules, les autres s'arrêtent, rien ne s'accomplit.
	var empty := _rich_engine()
	empty.state.sol = 20.4
	empty.place("moxie", ColonyBot.connected_spot(empty, "moxie"))
	empty.place("lab", ColonyBot.connected_spot(empty, "lab"))
	empty.state.colonists.clear()
	empty.state.resources[R.OXYGEN] = 5.0
	var data := empty.state.amount(R.DATA)
	var lander_data: float = empty.building_defs["lander"].outputs[R.DATA] * 0.2
	empty.advance(0.2)
	_check(empty.state.amount(R.OXYGEN) > 5.0, "base déserte : l'électrolyseur d'oxygène tourne seul (machine vitale)")
	_check(empty.state.amount(R.DATA) <= data + lander_data + 0.01, "base déserte : le laboratoire est à l'arrêt")
	_check(empty.building_status(2).text.contains("personne") and not empty.building_status(1).text.contains("personne"),
			"base déserte : seul le module non vital se dit à l'arrêt")
	_check(ColonyEngine.is_vital(empty.building_defs["extractor"]) and ColonyEngine.is_vital(empty.building_defs["greenhouse"])
			and not ColonyEngine.is_vital(empty.building_defs["kiln"]), "eau et nourriture sont vitales, pas les matériaux")
	var alerts := ColonyAdvisor.alerts(empty)
	_check(alerts.size() == 1 and alerts[0].level == "danger" and str(alerts[0].advice).contains("vaisseau"), "base déserte : l'alerte annonce le prochain vaisseau")
	# Les recrues arrivent avec deux sols de réserves : elles ne repartent pas aussitôt.
	empty.state.resources[R.WATER] = 0.0
	empty.state.next_resupply = empty.state.sol + 0.05
	empty.breakdown_rate = 0.0
	empty.advance(0.1)
	_check(empty.state.colonists.size() == 2, "le vaisseau amène deux recrues dans la base déserte (%d)" % empty.state.colonists.size())
	_check(empty.state.amount(R.WATER) > empty.colonist_needs()[R.WATER] * 2.0 * 1.5, "elles arrivent avec de l'eau pour deux sols (%.1f)" % empty.state.amount(R.WATER))
	empty.advance(1.0)
	_check(empty.state.colonists.size() == 2, "un sol plus tard, elles sont toujours là")

	# Placement : la raison utile d'abord, et la meilleure case proposée.
	var site := _calm_engine()
	site.state.research_done.append("ice")
	_check(site.placement_problem("extractor", site.map.lander_cell).begins_with("À poser sur une plaque"), "extracteur hors glace : on parle de glace, pas de case occupée")
	var free_spot := site.best_cell("solar", site.map.lander_cell)
	_check(free_spot.x >= 0 and site.placement_problem("solar", free_spot).is_empty() and site.would_connect("solar", free_spot), "meilleure case : libre et raccordée")
	var ice_spot := site.best_cell("extractor", site.map.lander_cell)
	_check(ice_spot.x >= 0 and site.placement_problem("extractor", ice_spot).is_empty(), "meilleure case d'un extracteur : sur la glace")
	site.state.resources[R.MATERIALS] = 0.0
	_check(site.best_cell("solar", site.map.lander_cell) == free_spot, "la meilleure case ne dépend pas des matériaux en caisse")
	_check(site.best_cell("mass_driver", site.map.lander_cell).x < 0, "aucune case pour un module d'un autre monde")

	# Raccordement en un geste : le plus court chemin de conduites, posé d'un coup.
	var net := _calm_engine()
	net.state.research_done.append("ice")
	net.state.resources[R.MATERIALS] = 400.0
	var ice_cell := Vector2i(-1, -1)
	for cell in net.map.ice_cells():
		if ice_cell.x < 0 and net.placement_problem("extractor", cell).is_empty() and not net.would_connect("extractor", cell):
			ice_cell = cell
	_check(ice_cell.x >= 0, "une plaque de glace loin du réseau existe")
	var planned := net.link_path_from(ColonyEngine._footprint(ice_cell, Vector2i(2, 2)))
	_check(not planned.is_empty(), "chemin prévu avant même de poser le module (%d conduites)" % planned.size())
	net.place("extractor", ice_cell)
	var extractor := net.state.buildings.size() - 1
	_check(not net.is_linked(extractor) and not net.state.objectives_done.has("water"), "extracteur posé loin : isolé, objectif en attente")
	var path := net.link_path(extractor)
	_check(path.size() == planned.size() and net.would_connect("link", path[0]), "le chemin part d'une case qui touche le réseau")
	for k in path.size() - 1:
		_check(absi(path[k].x - path[k + 1].x) + absi(path[k].y - path[k + 1].y) == 1, "chemin : conduites voisines deux à deux")
	_check(_near(net.link_cost(path), path.size() * net.building_defs["link"].cost), "prix du chemin")
	net.state.resources[R.MATERIALS] = net.link_cost(path) - 1.0
	var before := net.state.buildings.size()
	_check(not net.lay_links(path) and net.state.buildings.size() == before, "pas assez de matériaux : rien n'est posé")
	net.state.resources[R.MATERIALS] = net.link_cost(path)
	_check(net.lay_links(path), "chemin posé")
	_check(net.is_linked(extractor) and net.state.buildings.size() == before + path.size(), "l'extracteur est relié, avec le nombre de conduites annoncé")
	_check(net.state.objectives_done.has("water"), "objectif « Source vitale » atteint")
	_check(net.link_path(extractor).is_empty(), "module relié : plus de chemin à proposer")

	# Le guide attend la fin de la recherche avant de demander l'extracteur.
	var guide := _calm_engine()
	guide.state.research_active = "ice"
	_check(ColonyAdvisor.is_step_done(guide, "research_ice") and not ColonyAdvisor.is_step_done(guide, "wait_ice"), "glace en cours de recherche : le guide fait patienter")
	guide.state.research_active = ""
	guide.state.research_done.append("ice")
	_check(ColonyAdvisor.is_step_done(guide, "wait_ice"), "recherche finie : le guide passe à l'extracteur")
	guide.state.colonists.clear()
	_check(str(ColonyAdvisor.alerts(guide)[0].title).contains("vaisseau"), "base déserte : le bandeau annonce le vaisseau")


## Récit : chaque message de la Terre arrive une fois, à son moment, et survit à la sauvegarde.
func _test_story() -> void:
	var campaign := Campaign.from_state(ColonyState.new())
	var mars := campaign.engine()
	_check(Story.due(campaign).is_empty() and Story.next(campaign).is_empty(), "nouvelle partie : aucun message")
	_check(not campaign.story_seen.has(Story.INTRO_ID), "nouvelle partie : l'introduction reste à montrer")
	mars.state.objectives_done.append("first_breath")
	mars.state.objectives_done.append("water")
	_check(Story.next(campaign) == "oxygen", "premier oxygène : Claire écrit")
	campaign.story_seen.append("oxygen")
	_check(Story.next(campaign) == "water", "les messages se suivent dans l'ordre du récit")
	campaign.story_seen.append("water")
	_check(Story.next(campaign).is_empty(), "un message ne revient pas")
	mars.state.resupply_count = ColonyEngine.RESUPPLY_LIMIT - 1
	_check(Story.next(campaign) == "last_but_one", "avant-dernier ravitaillement annoncé")
	mars.state.resupply_count = ColonyEngine.RESUPPLY_LIMIT
	campaign.story_seen.append("last_but_one")
	_check(Story.next(campaign) == "last_cargo", "dernier cargo annoncé")
	mars.state.evacuated = 1
	campaign.story_seen.append("last_cargo")
	_check(Story.next(campaign) == "evacuation", "première évacuation : Claire écrit")
	var ids := {}
	for message: Dictionary in Story.MESSAGES:
		_check(not ids.has(message.id) and not str(message.text).is_empty(), "message %s : unique, avec un texte" % message.id)
		ids[message.id] = true
		_check(Story.text(message.id) == message.text, "message %s retrouvé par son identifiant" % message.id)
	_check(Story.INTRO.size() == 4, "introduction en quatre plans")

	# Sauvegarde : les messages vus sont gardés ; une partie d'avant le récit ne les rattrape pas.
	var saved := campaign.to_dict()
	var loaded := Campaign.from_dict(saved)
	_check(loaded.story_seen == campaign.story_seen, "messages vus sauvegardés")
	saved.erase("story_seen")
	var old := Campaign.from_dict(saved)
	_check(Story.next(old).is_empty() and old.story_seen.has(Story.INTRO_ID), "ancienne sauvegarde : le passé n'est pas raconté après coup")
	old.engines[0].state.era = 2
	_check(Story.next(old) == "era2", "ancienne sauvegarde : la suite du récit arrive")


func _test_world_events() -> void:
	for planet: String in ColonyContent.PLANET_ORDER:
		var state := ColonyState.new()
		if planet != "mars":
			state.region = planet
		state.era = 2
		var engine := ColonyEngine.new(state)
		engine.breakdown_rate = 1e-9
		var seen := []
		engine.world_event.connect(func(p: String, id: String, gains: Dictionary) -> void: seen.append([p, gains, id]))
		engine.advance(0.05)
		_check(engine.state.next_world_event > engine.state.sol + ColonyEngine.WORLD_EVENT_MIN_SOLS - 0.1
				and engine.state.next_world_event < engine.state.sol + ColonyEngine.WORLD_EVENT_MAX_SOLS,
				"événement programmé : %s" % planet)
		engine.state.next_world_event = engine.state.sol + 0.01
		var data := engine.state.amount(R.DATA)
		engine.advance(0.05)
		_check(seen.size() == 1 and seen[0][0] == planet, "événement survenu : %s" % planet)
		var event := ColonyContent.world_event(seen[0][2] if not seen.is_empty() else "")
		_check(ColonyContent.WORLD_EVENTS[planet].has(event), "événement du bon monde : %s" % planet)
		_check(engine.state.amount(R.DATA) > data + 5.0 and seen[0][1].has(R.DATA), "événement : des données (%s)" % planet)
		_check(engine.state.cards_unlocked.has(event.card), "fiche de l'événement : %s" % planet)
		_check(engine.state.next_world_event > engine.state.sol + ColonyEngine.WORLD_EVENT_MIN_SOLS - 0.2, "suivant reprogrammé : %s" % planet)
		var copy := ColonyState.from_dict(engine.state.to_dict())
		_check(_near(copy.next_world_event, engine.state.next_world_event), "prochain événement sauvegardé : %s" % planet)
	# Chaque monde a au moins deux événements, chacun avec sa fiche.
	var cards := ColonyContent.cards().map(func(c: Defs.Card) -> String: return c.id)
	for planet: String in ColonyContent.PLANET_ORDER:
		_check(ColonyContent.WORLD_EVENTS[planet].size() >= 2, "deux événements au moins : %s" % planet)
		for event: Dictionary in ColonyContent.WORLD_EVENTS[planet]:
			_check(cards.has(event.card) and str(event.news).contains("%s"), "événement complet : %s" % event.id)
			_check(FileAccess.file_exists("res://art/audio/%s.wav" % event.sound), "son de l'événement : %s" % event.id)
	var early := ColonyEngine.new(ColonyState.new())
	early.breakdown_rate = 1e-9
	early.advance(1.0)
	_check(early.state.next_world_event >= 1e8, "pas de séisme martien à l'ère 1")
	var calm := _calm_engine()
	calm.state.era = 3
	calm.advance(1.0)
	_check(calm.state.next_world_event >= 1e8, "pas d'événement quand les aléas sont coupés")


## La partie de test du menu (versions de développement) se charge en ère 4.
func _test_test_save() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/ere4.json"))
	_check(data is Dictionary, "partie de test lisible")
	if data is Dictionary:
		var campaign := Campaign.from_dict(data)
		_check(campaign.engine().state.era == 4, "partie de test en ère 4")
		_check(campaign.engine().recruits_left() > 0, "partie de test : seconde vague à venir")
	for era in [1, 2, 3]:
		data = JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/ere%d.json" % era))
		_check(data is Dictionary and Campaign.from_dict(data).engine().state.era == era, "partie de test en ère %d" % era)
	for planet in ["ceres", "titan", "europa", "enceladus"]:
		data = JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/%s.json" % planet))
		_check(data is Dictionary and Campaign.from_dict(data).engine().planet_id() == planet, "partie de test sur " + planet)


func _test_nitrogen() -> void:
	var mars := _calm_engine()
	for id in ["spaceport", "buffer_gas"]:
		mars.state.research_done.append(id)
	mars.state.resources[R.MATERIALS] = 400.0
	var panel_ok := mars.place("solar", ColonyBot.connected_spot(mars, "solar"))
	var before := mars.housing()
	_check(mars.place("dome", ColonyBot.connected_spot(mars, "dome")), "grand dôme posé")
	var dome := mars.state.buildings.size() - 1
	_check(not mars.is_pressurized(dome) and mars.housing() == before, "dôme vide : aucune place sans azote")
	var titles: Array[String] = []
	for alert in ColonyAdvisor.alerts(mars):
		titles.append(alert.title)
	_check(titles.has("Grand dôme sans azote"), "alerte dôme sans azote")
	mars.state.resources[R.NITROGEN] = mars.capacity(R.NITROGEN)
	mars.advance(2.0)
	_check(mars.is_pressurized(dome) and mars.housing() == before + 10, "dôme rempli d'azote : 10 places")
	mars.state.resources[R.NITROGEN] = 0.0
	mars.advance(3.0)
	_check(not mars.is_pressurized(dome), "sans azote, le dôme se vide")
	# Un dôme vide le reste après un rechargement de la sauvegarde.
	var reloaded := ColonyEngine.new(ColonyState.from_dict(mars.state.to_dict()))
	_check(not reloaded.is_pressurized(dome) and reloaded.housing() == mars.housing(), "dôme vide : toujours vide après rechargement")
	# Démolir un module posé avant lui ne le remplit pas d'air (le rendement suit son module).
	var housing_before := mars.housing()
	_check(panel_ok and mars.demolish(dome - 1), "démolition d'un module posé avant le dôme")
	dome -= 1
	_check(not mars.is_pressurized(dome) and mars.housing() == housing_before, "après démolition : le dôme vide reste vide")
	mars.state.resources[R.MATERIALS] = 400.0
	_check(mars.place("n2_compressor", ColonyBot.connected_spot(mars, "n2_compressor")), "compresseur posé sur Mars")
	var compressor := mars.state.buildings.size() - 1
	var on_mars: float = mars.building_flows(compressor).get(R.NITROGEN, 0.0)
	var titan_state := ColonyState.new()
	titan_state.region = "titan"
	var titan_engine := ColonyEngine.new(titan_state)
	titan_engine.state.research_done.append("buffer_gas")
	titan_engine.state.resources[R.MATERIALS] = 400.0
	_check(titan_engine.place("n2_compressor", ColonyBot.connected_spot(titan_engine, "n2_compressor")), "compresseur posé sur Titan")
	var on_titan: float = titan_engine.building_flows(titan_engine.state.buildings.size() - 1).get(R.NITROGEN, 0.0)
	_check(on_titan > 0.0 and _near(on_mars * 20.0, on_titan, 0.01), "Titan : vingt fois plus d'azote que Mars (%.2f / %.2f)" % [on_titan, on_mars])
	var ceres_state := ColonyState.new()
	ceres_state.region = "ceres"
	_check(ColonyEngine.new(ceres_state).planet().forbidden.has("n2_compressor"), "pas de compresseur sur Cérès")
	# Seconde vague de recrues : seulement sur Mars, en ère 4.
	mars.state.recruits_sent = R.RECRUITS.size()
	mars.state.era = 3
	_check(mars.recruits_left() == 0, "pas de seconde vague avant l'ère 4")
	mars.state.era = 4
	_check(mars.recruits_left() == R.RECRUITS_ERA4.size(), "seconde vague en ère 4")
	_check(Campaign.CARGO.has(R.NITROGEN), "l'azote voyage en cargaison")


func _test_reactor() -> void:
	var engine := _calm_engine()
	engine.state.research_done.append("fission")
	engine.state.resources[R.MATERIALS] = 400.0
	var spot := ColonyBot.connected_spot(engine, "reactor")
	_check(spot.x >= 0 and engine.place("reactor", spot), "réacteur posé")
	var reactor := engine.state.buildings.size() - 1
	# Énergie pleine : il ne tourne que pour compenser la consommation, et s'économise.
	engine.state.resources[R.MATERIALS] = 100.0
	engine.state.resources[R.ENERGY] = engine.capacity(R.ENERGY)
	engine.advance(2.0)
	var used := 100.0 - engine.state.amount(R.MATERIALS)
	_check(used < 1.5, "réacteur en veille quand l'énergie est pleine (%.2f matériaux en 2 sols)" % used)
	_check(ColonyAdvisor.stalled_reactors(engine) == 0, "pas d'alerte pour un réacteur en veille")
	# Sans matériaux : il s'arrête, et le conseiller le dit.
	engine.state.resources[R.MATERIALS] = 0.0
	engine.state.resources[R.ENERGY] = 0.0
	engine.advance(3.0)
	_check(engine.efficiency_avg(reactor) < 0.5, "réacteur à l'arrêt sans matériaux")
	_check(ColonyAdvisor.stalled_reactors(engine) == 1, "réacteur à l'arrêt détecté")
	var titles: Array[String] = []
	for alert in ColonyAdvisor.alerts(engine):
		titles.append(alert.title)
	_check(titles.has("Réacteur à l'arrêt : plus de matériaux"), "alerte réacteur à l'arrêt : %s" % [titles])
	_check(engine.energy_balance() < engine.average_flows()[R.ENERGY] - 30.0, "bilan énergétique réel sans le réacteur")
	_check(engine.average_flows(true)[R.ENERGY] < engine.average_flows()[R.ENERGY] - 30.0, "bandeau : débit réel sans le réacteur")


func _test_advisor() -> void:
	var engine := _calm_engine()
	var days := ColonyAdvisor.forecast(engine)
	_check(_near(days[R.OXYGEN], 30.0 / 3.36, 1e-3), "prévision : oxygène pour ~9 sols au départ")
	_check(ColonyAdvisor.alerts(engine).is_empty(), "pas d'alerte au départ")

	engine.state.resources[R.OXYGEN] = 3.0
	var alerts := ColonyAdvisor.alerts(engine)
	_check(alerts.size() == 1 and alerts[0].resource == R.OXYGEN and alerts[0].level == "danger", "alerte rouge : oxygène")
	_check(alerts[0].target == "moxie" and alerts[0].tab == ColonyAdvisor.TAB_RESEARCH, "conseil : lancer la recherche")
	engine.state.research_done.append("moxie")
	_check(ColonyAdvisor.alerts(engine)[0].target == "moxie" and ColonyAdvisor.alerts(engine)[0].tab == ColonyAdvisor.TAB_BUILD,
			"conseil suivant : construire l'électrolyseur")
	engine.state.resources[R.OXYGEN] = 7.0
	_check(ColonyAdvisor.alerts(engine)[0].level == "warning", "alerte orange quand il reste ~2 sols")

	var isolated := _calm_engine()
	isolated.place("solar", isolated.map.lander_cell + Vector2i(5, 0))
	_check(ColonyAdvisor.alerts(isolated).back().target == "isolated", "alerte : module isolé, elle mène au module, conduite en main")

	# Déficit d'énergie : le conseil suit la situation (jour, nuit, tempête).
	var dark := _calm_engine()
	dark.state.research_done.append("moxie")
	for k in 3:
		dark.place("moxie", dark.map.lander_cell + Vector2i(2 + k, 0))
	dark.state.sol = 0.5
	_check(ColonyAdvisor._energy_step(dark, "").text.strip_edges() == "Ajoutez des panneaux solaires.", "énergie de jour : des panneaux")
	dark.state.sol = 0.95
	_check(dark.is_night() and ColonyAdvisor._energy_step(dark, "").text.contains("lever du jour"), "énergie de nuit : les panneaux produiront au matin")
	dark.state.research_done.append("batteries")
	_check(ColonyAdvisor._energy_step(dark, "").text.contains("batteries"), "énergie de nuit : des batteries aussi")
	dark.state.storm_until = dark.state.sol + 3.0
	var storm_step := ColonyAdvisor._energy_step(dark, "")
	_check(dark.is_storm() and storm_step.text.contains("encore 3 sols") and storm_step.text.contains("Gardez vos matériaux")
			and storm_step.target == "battery", "énergie en tempête : garder ses matériaux, durée annoncée")

	dark.state.shelter = true
	_check(ColonyAdvisor._energy_step(dark, "").text.contains("Panneaux repliés"), "énergie, panneaux repliés : le conseil le dit")
	dark.state.shelter = false
	dark.state.storm_until = -1.0
	# Réserves trop petites pour une nuit : des batteries avant des panneaux.
	var thirsty := _calm_engine()
	thirsty.state.research_done.append("moxie")
	thirsty.state.research_done.append("batteries")
	thirsty.state.resources[R.MATERIALS] = 400.0
	for k in 6:
		thirsty.place("moxie", thirsty.map.lander_cell + Vector2i(2 + k, 0))
	for k in 6:
		thirsty.place("moxie", thirsty.map.lander_cell + Vector2i(2 + k, 1))
	_check(-thirsty.energy_without_sun() * 0.5 > thirsty.capacity(R.ENERGY), "douze électrolyseurs : la nuit dépasse les réserves")
	var night_step := ColonyAdvisor._energy_step(thirsty, "")
	_check(night_step.target == "battery" and night_step.text.contains("ne couvrent pas une nuit"), "réserves trop petites : des batteries d'abord")

	# Décision de tempête : la durée et ce que tiennent les réserves sont annoncés.
	var shelter := _calm_engine()
	shelter.state.research_done.append("moxie")
	shelter.place("moxie", shelter.map.lander_cell + Vector2i(2, 0))
	shelter.state.dilemma = { "id": "storm_shelter", "until": 5.0 }
	_check(shelter.dilemma_text().contains("3 à 6 sols") and shelter.dilemma_text().contains("tiendraient"), "tempête : durée et tenue des réserves annoncées")

	# La panne avant le symptôme : l'eau baisse, l'extracteur est en panne, le conseil mène à l'entretien.
	var leak := _calm_engine()
	leak.state.research_done.append("ice")
	var ice_cell := leak.map.lander_cell + Vector2i(2, 0)
	for dx in 2:
		for dy in 2:
			leak.map.set_tile(ice_cell + Vector2i(dx, dy), ColonyMap.Tile.ICE)
	_check(leak.place("extractor", ice_cell), "extracteur posé pour le test de panne : " + leak.placement_problem("extractor", ice_cell))
	leak.state.buildings[1]["broken"] = true
	var repair := ColonyAdvisor._fix(leak, R.WATER)
	_check(repair.target == "maintenance" and repair.text.contains("Extracteur de glace"), "eau qui baisse, extracteur en panne : réparer d'abord")

	# Guide de la serre : « Montrer » mène à Construire une fois la recherche faite.
	var serre := _calm_engine()
	var serre_step := 0
	for i in ColonyAdvisor.TUTORIAL.size():
		if ColonyAdvisor.TUTORIAL[i].id == "build_greenhouse":
			serre_step = i
	_check(ColonyAdvisor.step_route(serre, serre_step).tab == ColonyAdvisor.TAB_RESEARCH, "guide de la serre : d'abord la recherche")
	serre.state.research_done.append("greenhouse")
	_check(ColonyAdvisor.step_route(serre, serre_step).tab == ColonyAdvisor.TAB_BUILD, "guide de la serre : puis la construction")

	# Une seule panne : l'alerte nomme la machine et le prix.
	var faulty := _calm_engine()
	faulty.state.research_done.append("moxie")
	faulty.place("moxie", faulty.map.lander_cell + Vector2i(2, 0))
	faulty.state.buildings[1]["broken"] = true
	var named := false
	for alert: Dictionary in ColonyAdvisor.alerts(faulty):
		named = named or (alert.title == "En panne : Électrolyseur de CO₂" and alert.advice.contains("9 matériaux"))
	_check(named, "alerte de panne : machine et prix nommés")

	# Matériaux : l'atelier est conseillé tant qu'on peut le payer, et son objectif s'accomplit.
	var maker := _calm_engine()
	_check(ColonyAdvisor.materials_maker(maker) == null, "pas de conseil d'atelier avant sa recherche")
	maker.state.research_done.append("refab")
	_check(ColonyAdvisor.materials_maker(maker).id == "recycler", "atelier de recyclage conseillé dès qu'il est abordable")
	var advised := false
	for alert: Dictionary in ColonyAdvisor.alerts(maker):
		advised = advised or alert.target == "recycler"
	_check(advised, "alerte : aucun matériau fabriqué sur place")
	maker.state.resources[R.MATERIALS] = 10.0
	_check(ColonyAdvisor.materials_maker(maker) == null, "pas de conseil d'atelier s'il est hors de prix")
	maker.state.resources[R.MATERIALS] = 100.0
	_check(not maker.state.objectives_done.has("homemade"), "objectif « Fait maison » à faire")
	maker.place("recycler", maker.map.lander_cell + Vector2i(2, 0))
	_check(maker.state.objectives_done.has("homemade") and ColonyAdvisor.materials_maker(maker) == null,
			"atelier posé : objectif accompli, conseil retiré")
	_check(_near(maker.building_defs["recycler"].outputs[R.MATERIALS], 4.0), "atelier de recyclage : 4 matériaux par sol")
	maker.state.research_done.append("regolith")
	maker.state.resources[R.MATERIALS] = 100.0
	_check(ColonyAdvisor.materials_maker(maker).id == "kiln", "atelier posé, four recherché : le four est conseillé")

	# Le tutoriel avance tout seul avec le joueur simulé, puis se termine.
	var tuto := _engine()
	_check(ColonyAdvisor.tutorial_step(tuto) == 0, "tutoriel : première étape")
	ColonyBot.play(tuto, 12.0)
	_check(ColonyAdvisor.tutorial_step(tuto) == -1, "tutoriel terminé en jouant normalement")
	var skipped := _engine()
	skipped.state.tutorial_done = true
	_check(ColonyAdvisor.tutorial_step(skipped) == -1, "tutoriel passé")


# ---------- Sauvegarde ----------

func _test_save() -> void:
	var storage := SaveStorage.new()
	var service := SaveService.new(storage)
	var engine := _rich_engine()
	engine.place("solar", ColonyBot.connected_spot(engine, "solar"))
	engine.state.speed = 4
	engine.state.music_enabled = false
	engine.advance(2.3)
	service.save_state(engine.state, 1_700_000_000)

	var loaded := service.load_state()
	_check(service.last_result == SaveService.LoadResult.LOADED, "sauvegarde relue")
	_check(_near(loaded.sol, engine.state.sol), "sauvegarde : temps")
	_check(loaded.buildings == engine.state.buildings, "sauvegarde : modules")
	_check(loaded.colonists.size() == 4 and loaded.colonists[0].name == "Ada", "sauvegarde : colons")
	_check(loaded.research_done == engine.state.research_done, "sauvegarde : recherches")
	_check(_near(loaded.amount(R.MATERIALS), engine.state.amount(R.MATERIALS)), "sauvegarde : ressources")
	_check(loaded.speed == 4 and not loaded.music_enabled, "sauvegarde : préférences")
	var reloaded := ColonyEngine.new(loaded)
	_check(reloaded.is_linked(reloaded.state.buildings.size() - 1), "sauvegarde : raccordements recalculés")

	var bad := ColonyState.from_dict({ "sol": "hier", "resources": { "oxygen": -5, "water": null },
			"buildings": [3, { "id": "lander", "x": "a" }], "colonists": [{ "health": 9 }],
			"settings": { "speed": 3, "music": "oui" } })
	_check(bad.sol == 0.3 and bad.amount(R.OXYGEN) == 0.0, "valeurs invalides : valeurs par défaut")
	_check(bad.buildings.size() == 1 and bad.colonists[0].health == 1.0, "listes invalides filtrées")
	_check(bad.speed == 1 and bad.music_enabled, "préférences invalides : défaut")

	var summary := loaded.summary()
	_check(summary.sol == int(loaded.sol) + 1 and summary.colonists == 4 and summary.modules == loaded.buildings.size() - 1,
			"résumé de sauvegarde")
	storage.write("{cassé")

	_check(not service.load_state().buildings.is_empty() and service.last_result == SaveService.LoadResult.RESTORED_FROM_BACKUP,
			"sauvegarde corrompue : copie de secours restaurée")


func _test_number_formatter() -> void:
	_check(NumberFormatter.format(1234.0) == "1.23K", "format des nombres")
	_check(NumberFormatter.duration(3600.0 * 3) == "3 h", "format des durées")


# ---------- Campagne simulée ----------

## Joueur simulé raisonnable : recherche dans l'ordre, construit ce qui manque le plus,
## étend son réseau de conduites jusqu'à la glace. Mesure le rythme de l'ère « Survie ».
func _simulate_campaign() -> void:
	var engine := _engine()
	var done := {}
	var evacuations := [0]
	engine.objective_completed.connect(func(id: String) -> void: done[id] = engine.state.sol)
	engine.building_placed.connect(func(i: int) -> void:
		if OS.get_environment("TRACE") != "":
			print("    sol %.2f : %s (reste %.0f matériaux, O₂ %+.1f/sol)" % [engine.state.sol, engine.state.buildings[i].id,
					engine.state.amount(R.MATERIALS), engine.average_flows()[R.OXYGEN]]))
	engine.resupply_arrived.connect(func(r: Dictionary) -> void:
		if OS.get_environment("TRACE") != "":
			print("    sol %.2f : ravitaillement, recrues %s" % [engine.state.sol, r.colonists]))
	engine.colonist_evacuated.connect(func(n: String, c: String) -> void:
		evacuations[0] += 1
		var flows := engine.average_flows()
		print("  évacuation de %s au sol %.1f (O₂ %.1f, eau %.1f, nourriture %.1f, énergie %.1f/sol, matériaux %.0f, O₂ stock %.1f) : %s" % [
			n, engine.state.sol, flows[R.OXYGEN], flows[R.WATER], flows[R.FOOD], flows[R.ENERGY], engine.state.amount(R.MATERIALS), engine.state.amount(R.OXYGEN), c.left(20)]))
	# Les objectifs de l'ère 4 demandent plusieurs colonies : testés à part (_test_campaign).
	var mars_objectives := 0
	for objective in engine.objectives:
		if objective.era <= 3:
			mars_objectives += 1
	while engine.state.sol < 260.0 and done.size() < mars_objectives:
		ColonyBot.research(engine)
		ColonyBot.maintain(engine)
		ColonyBot.build(engine)
		engine.advance(0.25)

	# Ère 4, jouée pour de vrai : astroport, fondations, cargaisons et objectifs de Cérès et Titan.
	var campaign := Campaign.from_engine(engine)
	var network_goals := ["spaceport", "outpost", "cargo", "ceres", "titan", "capital", "europa",
			"ceres_breath", "ceres_brine", "ceres_ahuna", "ceres_export", "titan_breath", "titan_pump", "titan_selk", "titan_fuel",
			"europa_breath", "europa_shelter", "europa_ocean", "europa_thera",
			"enceladus", "enceladus_breath", "enceladus_plume", "enceladus_tiger", "enceladus_life",
			"mars_wonder", "ceres_wonder", "titan_wonder", "europa_wonder", "enceladus_wonder"]
	var reached := {}
	var nitrogen_in := [0.0]
	campaign.shipment_arrived.connect(func(shipment: Dictionary) -> void:
		if shipment.kind == "cargo" and shipment.to == 0:
			nitrogen_in[0] += float(shipment.cargo.get(R.NITROGEN, 0.0)))
	var finished := [0]
	campaign.completed.connect(func() -> void: finished[0] += 1)
	_check(not campaign.is_complete(), "campagne pas encore accomplie au début de l'ère 4")
	while campaign.time < 1500.0 and reached.size() < network_goals.size():
		ColonyBot.network(campaign)
		campaign.advance(0.25)
		for colony in campaign.engines:
			for id in colony.state.objectives_done:
				if id in network_goals and not reached.has(id):
					reached[id] = campaign.time
	print("\n--- Ère 4 et réseau (joueur simulé) ---")
	for id in network_goals:
		print("%-14s %s" % [id, "sol %.1f" % reached[id] if reached.has(id) else "non atteint"])
	print("Colonies : %s · livraisons %d" % [campaign.colonies.map(func(c: ColonyState) -> String:
			return "%s (%d colons, exporté %.0f mat. / %.0f kg CH₄)" % [c.region, c.colonists.size(), c.exported_materials, c.exported_methane]), campaign.deliveries])
	print("Azote livré à Mars : %.0f kg · dômes pressurisés : %d" % [nitrogen_in[0], campaign.engines[0].state.buildings.filter(
			func(b: Dictionary) -> bool: return b.id == "dome").size()])
	_check(nitrogen_in[0] > 0.0, "Mars importe de l'azote pour ses dômes")
	for i in campaign.engines.size():
		var colony := campaign.engines[i]
		print("  %s : matériaux %.0f/%.0f, méthane %.0f/%.0f, astroport %s" % [colony.state.region, colony.state.amount(R.MATERIALS), colony.capacity(R.MATERIALS),
				colony.state.amount(R.METHANE), colony.capacity(R.METHANE), colony.has_spaceport()])
		var counts := {}
		for building in colony.state.buildings:
			counts[building.id] = counts.get(building.id, 0) + 1
		var flows := colony.average_flows()
		print("    santé %.2f · énergie %+.1f · eau %+.1f · O₂ %+.1f · vivres %+.1f · données %.0f · %s" % [colony.average_health(),
				flows[R.ENERGY], flows[R.WATER], flows[R.OXYGEN], flows[R.FOOD], colony.state.amount(R.DATA), counts])
	for id in network_goals:
		_check(reached.has(id), "ère 4 jouée : objectif %s" % id)
	_check(reached.get("titan_fuel", INF) < 600.0, "Cérès et Titan complètes avant le sol 600")
	_check(reached.get("europa_thera", INF) < 800.0, "Europe complète avant le sol 800")
	_check(reached.get("enceladus_life", INF) < 1000.0, "Encelade complète avant le sol 1000")
	_check(campaign.is_complete() and finished[0] >= 1 and campaign.worlds_done().size() == 5, "campagne accomplie : les cinq mondes")
	_check(campaign.totals().colonies == campaign.colonies.size() and campaign.totals().cards_total > 0 and campaign.totals().colonists > 0, "bilan de fin de campagne")

	print("\n--- Campagne « Survie » (joueur simulé) ---")
	for objective in engine.objectives:
		print("%-14s %s" % [objective.id, "sol %.1f" % done[objective.id] if done.has(objective.id) else "non atteint"])
	print("Évacuations : %d, colons : %d, modules : %d" % [evacuations[0], engine.state.colonists.size(), engine.state.buildings.size()])
	_check(done.get("first_breath", INF) <= 3.0, "premier oxygène avant le sol 3")
	_check(done.get("water", INF) <= 10.0, "eau avant le sol 10")
	_check(done.get("autonomy", INF) >= 20.0 and done.get("autonomy", INF) <= 70.0, "autonomie entre les sols 20 et 70")
	var era1 := 0.0
	for objective in engine.objectives:
		if objective.era == 1:
			era1 = maxf(era1, done.get(objective.id, INF))
	_check(era1 <= 80.0, "ère 1 accomplie avant le sol 80")
	var era2 := 0.0
	for objective in engine.objectives:
		if objective.era == 2:
			era2 = maxf(era2, done.get(objective.id, INF))
	_check(era2 <= 160.0, "ère 2 accomplie avant le sol 160")
	var era3 := 0.0
	for objective in engine.objectives:
		if objective.era <= 3:
			era3 = maxf(era3, done.get(objective.id, INF))
	_check(era3 <= 250.0, "ère 3 accomplie avant le sol 250")
	_check(evacuations[0] == 0, "un joueur raisonnable ne perd aucun colon")

	# Un joueur qui ne fait rien finit par mettre la colonie en danger, mais pas tout de suite.
	var idle := _engine()
	var first := [-1.0]
	idle.colonist_evacuated.connect(func(_n: String, _c: String) -> void:
		if first[0] < 0.0:
			first[0] = idle.state.sol)
	idle.advance(20.0)
	print("Sans rien faire : première évacuation au sol %.1f" % first[0])
	_check(first[0] >= 5.0 and first[0] <= 15.0, "sans rien faire : danger réel, mais pas avant le sol 5")
	# Ces fonctions anonymes retiennent leur moteur : on les détache pour qu'il soit libéré.
	_disconnect_all(engine)
	_disconnect_all(idle)


## Détache tout ce qui écoute `object` (fonctions anonymes qui le retiennent : référence circulaire).
func _disconnect_all(object: Object) -> void:
	for sig in object.get_signal_list():
		for connection in object.get_signal_connection_list(sig.name):
			object.disconnect(sig.name, connection.callable)


## Ère 1 jouée comme sur le téléphone : vitesse ×4, un tout petit pas par image (60 images/s).
## Les événements aléatoires doivent garder la même fréquence qu'en gros pas (bug des pannes, sol 83).
func _simulate_realtime() -> void:
	var engine := _engine()
	var frame := 4.0 / (60.0 * ColonyEngine.SECONDS_PER_SOL)
	var breakdowns := [0]
	var evacuations := [0]
	engine.breakdown.connect(func(_i: int) -> void: breakdowns[0] += 1)
	engine.colonist_evacuated.connect(func(_n: String, _c: String) -> void: evacuations[0] += 1)
	var machine_sols := 0.0
	var started := Time.get_ticks_msec()
	while engine.state.sol < 80.0 and not engine.state.objectives_done.has("autonomy"):
		ColonyBot.research(engine)
		ColonyBot.maintain(engine)
		ColonyBot.build(engine)
		var machines := 0
		for building in engine.state.buildings:
			if building.id in R.BREAKABLE:
				machines += 1
		var until := engine.state.sol + 0.25
		while engine.state.sol < until:
			engine.advance(frame)
		if engine.state.sol > ColonyEngine.BREAKDOWN_START:
			machine_sols += machines * 0.25
	var expected := machine_sols * ColonyEngine.BREAKDOWN_RATE
	print("\n--- Ère 1 en temps réel (×4, une image = %.5f sol) : %.1f s ---" % [frame, (Time.get_ticks_msec() - started) / 1000.0])
	print("Autonomie au sol %.1f · pannes %d (attendu ≈ %.1f) · évacuations %d" % [
		engine.state.sol, breakdowns[0], expected, evacuations[0]])
	_check(engine.state.objectives_done.has("autonomy") and engine.state.sol <= 75.0, "temps réel : autonomie atteinte")
	_check(evacuations[0] == 0, "temps réel : aucune évacuation")
	_check(breakdowns[0] <= expected * 2.5 + 3.0, "temps réel : pannes à la fréquence prévue")


## Avant-postes de Cérès et de Titan joués par le joueur simulé, seuls, pendant 60 sols :
## ils doivent survivre et atteindre leurs premiers objectifs sans aide du réseau.
func _simulate_outposts() -> void:
	print("\n--- Avant-postes (80 sols, sans aide) ---")
	for region in ["ceres", "titan", "europa", "enceladus"]:
		var mars := _engine()
		for r: Defs.Research in mars.research_defs.values():
			mars.state.research_done.append(r.id)
		var campaign := Campaign.from_engine(mars)
		var state := ColonyState.new()
		state.region = region
		state.map_seed = 7920
		state.sol = 150.0
		campaign._add_colony(state)
		var outpost: ColonyEngine = campaign.engines[1]
		var crew := []
		for k in Campaign.FOUNDING_CREW:
			crew.append({ "name": "Colon %d" % k, "role": "pilote", "health": 1.0 })
		outpost.setup_outpost(crew, { R.MATERIALS: Campaign.FOUNDING_MATERIALS_FAR })
		campaign.sync_knowledge()
		var evacuations := [0]
		outpost.colonist_evacuated.connect(func(_n: String, _c: String) -> void: evacuations[0] += 1)
		var done := {}
		while outpost.state.sol < 230.0:
			ColonyBot.research(outpost)
			ColonyBot.maintain(outpost)
			ColonyBot.build(outpost)
			outpost.advance(0.25)
			for id in outpost.state.objectives_done:
				if not done.has(id):
					done[id] = outpost.state.sol - 150.0
		print("%-6s objectifs %s · évacuations %d" % [region, done, evacuations[0]])
		_check(evacuations[0] == 0, "%s : l'avant-poste survit seul" % region)
		_check(done.has(region + "_breath"), "%s : premier oxygène" % region)
		_check(done.has({ "ceres": "ceres_brine", "titan": "titan_pump", "europa": "europa_ocean", "enceladus": "enceladus_plume" }[region]), "%s : premier module du monde" % region)
		_check(region != "titan" or done.get("titan_pump", INF) <= 25.0, "Titan : la pompe à méthane arrive tôt")


# ---------- Décisions et défis ----------

func _test_dilemmas() -> void:
	# Chaque décision a deux choix complets et un choix par défaut valide.
	for id: String in R.DILEMMAS:
		var def: Dictionary = R.DILEMMAS[id]
		_check(def.choices.size() == 2 and def.get("default", -1) in [0, 1], "décision %s : deux choix et un défaut" % id)
		for option: Dictionary in def.choices:
			_check(not str(option.get("label", "")).is_empty() and not str(option.get("outcome", "")).is_empty(), "décision %s : textes" % id)

	# Une décision arrive d'elle-même (les tests d'équilibrage la coupent avec breakdown_rate = 0).
	var engine := _calm_engine()
	engine.breakdown_rate = 1e-9
	engine.state.sol = ColonyEngine.DILEMMA_START + 1.0
	engine.advance(7.0)
	_check(not engine.state.dilemma.is_empty() or not engine.state.last_dilemma.is_empty(), "une décision a été proposée")

	# Choix payant : le coût est retiré, le gain ajouté.
	engine = _calm_engine()
	engine.state.resources[R.ENERGY] = 50.0
	engine.state.resources[R.DATA] = 0.0
	engine._raise_dilemma("strange_rock", engine.state.sol + 2.0)
	_check(engine.dilemma_text().contains(engine.state.dilemma.name), "le texte cite le colon")
	var report := engine.resolve_dilemma(0)
	_check(not report.is_empty() and engine.state.dilemma.is_empty(), "décision tranchée")
	_check(_near(engine.state.amount(R.ENERGY), 35.0) and _near(engine.state.amount(R.DATA), 30.0), "roche analysée : −15 énergie, +30 données")

	# Choix impossible sans les moyens ; sans réponse, le défaut payable s'applique.
	engine = _calm_engine()
	engine.state.resources[R.MATERIALS] = 0.0
	engine._raise_dilemma("leak", engine.state.sol + 0.5)
	_check(not engine.dilemma_problem(0).is_empty(), "réparer sans matériaux : impossible")
	_check(engine.default_choice() == 1, "défaut impayable : l'autre choix")
	engine.breakdown_rate = 1e-9
	engine.advance(0.6)
	_check(engine.state.dilemma.is_empty() and engine.state.last_dilemma == "leak", "sans réponse : décision appliquée à l'échéance")

	# Repos : santé au maximum ; heures supplémentaires : fatigue sans évacuation.
	engine = _calm_engine()
	engine.state.colonists[0].health = 0.4
	engine._raise_dilemma("overtime", engine.state.sol + 2.0)
	engine.resolve_dilemma(1)
	_check(_near(engine.state.colonists[0].health, 1.0), "repos : santé au maximum")
	engine.state.colonists[0].health = 0.2
	engine._raise_dilemma("overtime", engine.state.sol + 2.0)
	engine.resolve_dilemma(0)
	_check(engine.state.colonists.size() == 4 and engine.state.colonists[0].health >= 0.2, "heures sup : personne n'est évacué")

	# Tempête : panneaux repliés = aucune lumière, aucune poussière.
	engine = _rich_engine()
	_place_solar_row(engine, 3)
	engine._raise_dilemma("storm_shelter", engine.state.sol + 1.0)
	engine.resolve_dilemma(0)
	engine.dust_rate = ColonyEngine.DUST_RATE
	engine.state.sol = floorf(engine.state.sol) + 0.5
	engine.state.storm_until = engine.state.sol + 2.0
	_check(engine.state.shelter and engine.sunlight() == 0.0, "panneaux repliés : plus de lumière")
	var dust_before := engine.average_dust()
	engine.advance(0.5)
	_check(_near(engine.average_dust(), dust_before), "panneaux repliés : pas de poussière")
	engine.state.storm_until = engine.state.sol + 0.01
	engine.advance(0.05)
	_check(not engine.state.shelter, "fin de tempête : panneaux redéployés")

	# Décisions propres à un monde ou à une ère.
	engine = _calm_engine()
	var possible := engine.possible_dilemmas()
	_check(not possible.has("tholins") and not possible.has("plume_grains") and not possible.has("bright_salts"), "Mars : pas de décision d'un autre monde")
	_check(not possible.has("ai_planner"), "ère 1 : pas de décision d'ère 3")
	_check(not possible.has("perchlorates"), "sans serre : pas de décision de serre")
	engine.state.era = 3
	_check(engine.possible_dilemmas().has("ai_planner"), "ère 3 : le planificateur peut arriver")
	for id: String in R.DILEMMAS:
		for planet: String in R.DILEMMAS[id].get("planets", []):
			_check(R.PLANETS.has(planet), "décision %s : monde %s connu" % [id, planet])

	# Anniversaire : le grand repas coûte de la nourriture et redonne des forces.
	engine = _calm_engine()
	engine.state.colonists[0].health = 0.5
	var food := engine.state.amount(R.FOOD)
	engine._raise_dilemma("birthday", engine.state.sol + 2.0)
	engine.resolve_dilemma(0)
	_check(_near(engine.state.amount(R.FOOD), food - 12.0) and _near(engine.state.colonists[0].health, 0.8), "anniversaire : −12 nourriture, santé +30 %")

	# Sauvegarde : la décision en attente est gardée.
	engine = _calm_engine()
	engine._raise_dilemma("ice_vein", 42.0)
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.dilemma.get("id") == "ice_vein" and _near(float(copy.dilemma.until), 42.0), "décision sauvegardée")


## Panneaux solaires collés à l'atterrisseur, vers la droite.
func _place_solar_row(engine: ColonyEngine, count: int) -> void:
	var lander := engine.map.lander_cell
	for k in count:
		engine.place("solar", lander + Vector2i(2 + k, 0))


func _test_challenges() -> void:
	for id: String in R.CHALLENGES:
		var def: Dictionary = R.CHALLENGES[id]
		_check(def.target > 0.0 and def.sols > 0.0 and not def.reward.is_empty(), "défi %s : complet" % id)

	# Pas de défi pendant le guide ; ensuite, un défi arrive.
	var engine := _rich_engine()
	engine.breakdown_rate = 1e-9
	engine.advance(1.5)
	_check(engine.state.challenge.is_empty(), "pas de défi pendant le guide")
	engine.state.tutorial_done = true
	var crew := engine.state.colonists.duplicate(true)
	engine.state.colonists.clear()
	engine.advance(1.5)
	_check(engine.state.challenge.is_empty(), "pas de défi pour une base déserte")
	engine.state.colonists.assign(crew)
	engine.advance(1.5)
	_check(not engine.state.challenge.is_empty(), "un défi est proposé après le guide")

	# Défi « Chantier » : trois modules posés, récompense versée.
	engine = _rich_engine()
	engine.breakdown_rate = 1e-9
	engine.state.tutorial_done = true
	var def: Dictionary = R.CHALLENGES.build
	engine.state.challenge = { "id": "build", "start": engine._challenge_value(def), "progress": 0.0, "until": engine.state.sol + 6.0 }
	var materials := engine.state.amount(R.MATERIALS)
	_place_solar_row(engine, 3)
	var spent := materials - engine.state.amount(R.MATERIALS)
	_check(_near(engine.challenge_progress(), 1.0), "chantier : 3 modules = défi rempli")
	engine.advance(0.05)
	_check(engine.state.challenge.is_empty() and engine.state.challenges_done == 1, "défi réussi")
	_check(_near(engine.state.amount(R.MATERIALS), materials - spent + 20.0, 1e-3), "récompense : +20 matériaux")

	# Délai dépassé : le défi disparaît sans pénalité.
	engine = _rich_engine()
	engine.breakdown_rate = 1e-9
	engine.state.tutorial_done = true
	engine.state.challenge = { "id": "read", "start": 99.0, "progress": 0.0, "until": engine.state.sol + 0.1 }
	engine.advance(0.2)
	_check(engine.state.challenges_done == 0 and engine.state.challenge.get("id", "") != "read" or engine.state.challenge.is_empty(), "défi expiré")

	# Défi « Pleine forme » : suit la santé moyenne de l'équipage.
	engine = _rich_engine()
	for colonist: Dictionary in engine.state.colonists:
		colonist.health = 0.6
	_check(engine._challenge_possible(R.CHALLENGES.healthy), "équipage fatigué : défi santé possible")
	engine.state.challenge = { "id": "healthy", "start": 0.6, "progress": 0.0, "until": engine.state.sol + 6.0 }
	_check(_near(engine.challenge_progress(), 0.6 / 0.9, 1e-3), "défi santé : avancement")
	for colonist: Dictionary in engine.state.colonists:
		colonist.health = 1.0
	_check(_near(engine.challenge_progress(), 1.0) and not engine._challenge_possible(R.CHALLENGES.healthy), "équipage en forme : défi rempli")

	# Sauvegarde du défi en cours.
	engine.state.challenge = { "id": "upgrade", "start": 3.0, "progress": 0.0, "until": 50.0 }
	var copy := ColonyState.from_dict(JSON.parse_string(JSON.stringify(engine.state.to_dict())))
	_check(copy.challenge.get("id") == "upgrade" and _near(float(copy.challenge.start), 3.0), "défi sauvegardé")
