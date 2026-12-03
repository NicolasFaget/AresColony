extends SceneTree
## Captures d'écran (vérification visuelle), avec une colonie construite par le joueur simulé.
## Lancement (avec fenêtre, pas en headless) :
##   godot --path . --resolution 720x1400 -s tests/capture.gd -- --save=capture --out=<dossier> --scenario=<nom>
## Scénarios : debut, milieu, nuit, tempete, interaction. La sauvegarde du joueur n'est pas touchée.

var _out := "user://captures"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scenario := "milieu"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--scenario="):
			scenario = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--lang="):
			var manager_node: Node = root.get_node("GameManager")
			manager_node.locale = arg.trim_prefix("--lang=")
			manager_node._apply_locale()
	DirAccess.make_dir_recursive_absolute(_out)

	var manager: Node = root.get_node("GameManager")
	manager.splash_shown = "--splash" not in OS.get_cmdline_user_args()
	manager.take_startup_report()
	var engine: ColonyEngine = ColonyEngine.new(ColonyState.new())
	manager.engine = engine
	manager.campaign = Campaign.from_engine(engine)
	var main: Control
	# Le récit (introduction, messages de la Terre) ne s'invite que dans son propre scénario.
	if scenario != "recit":
		manager.campaign.story_seen.append(Story.INTRO_ID)
		for message: Dictionary in Story.MESSAGES:
			manager.campaign.story_seen.append(message.id)

	match scenario:
		"menu":
			manager.stop_game()
			var menu: Control = load("res://ui/menu.tscn").instantiate()
			root.add_child(menu)
			await _frames(150)
			await _shot("17_menu")
			menu._show_slots()
			await _frames(30)
			await _shot("18_sauvegardes")
		"menu_plein":
			# Trois parties enregistrées (dossier à part : les sauvegardes du joueur ne sont pas touchées).
			manager.stop_game()
			manager.save_dir = "user://capture_slots"
			DirAccess.make_dir_recursive_absolute(manager.save_dir)
			for pair in [["save", "enceladus"], ["save2", "ere4"], ["save3", "titan"]]:
				manager.install_test_save(pair[0], pair[1])
			var menu: Control = load("res://ui/menu.tscn").instantiate()
			root.add_child(menu)
			await _frames(150)
			await _shot("19_menu_plein")
			menu._show_slots()
			await _frames(30)
			await _shot("20_sauvegardes_pleines")
			for m in menu._modal_layer.get_children():
				m.queue_free()
			await _frames(5)
			menu._on_new_game()
			await _frames(30)
			await _shot("21_remplacer")
			for slot in manager.SLOTS:
				manager.delete_slot(slot)
		"debut":
			main = await _open_main()
			await _shot("1_bienvenue")
			_close_modals(main)
			await _frames(20)
			await _shot("2_debut")
		"penurie":
			# À court de matériaux, une recherche en cours et une en attente ; puis deux appuis sur « Construire ici ».
			engine.state.resources[ColonyContent.DATA] = 60.0
			engine.start_research("moxie")
			engine.queue_research("ice")
			engine.queue_research("greenhouse")
			engine.state.resources[ColonyContent.MATERIALS] = 6.0
			engine.state.speed = 0
			main = await _open_main()
			await _shot("Q0_bienvenue")
			_close_modals(main)
			main._select_tab(0)
			await _frames(30)
			await _shot("Q1_construire_a_sec")
			main._select_tab(2)
			await _frames(30)
			await _shot("Q2_recherche_attente")
			engine.state.resources[ColonyContent.MATERIALS] = 200.0
			var before := engine.state.buildings.size()
			# « Montrer » ramène à la ligne visée, même liste défilée ; un appui sur « Placer » ne lance que le placement.
			main._select_tab(0)
			await _frames(20)
			main._pages[0].scroll.scroll_vertical = 900
			await _frames(10)
			main._go_to(0, "solar")
			await _shot("Q2b_montrer_panneau")
			for b in main.find_children("*", "Button", true, false):
				var row := (b as Button).get_parent().get_parent()
				if row is PanelContainer and "def" in row and row.def.id == "solar":
					await _tap((b as Button).get_global_rect().get_center())
			await _frames(20)
			print("appui sur Placer : placement « %s », %d fenêtre(s)" % [main._placing, main._modal_layer.get_child_count()])
			main._placement_confirm.pressed.emit()
			await _frames(3)
			main._placement_confirm.pressed.emit()
			await _frames(10)
			print("double appui : %d module(s) posé(s), placement %s" % [engine.state.buildings.size() - before,
					"fermé" if main._placing.is_empty() else "ouvert"])
			await _shot("Q3_apres_pose")
		"milieu":
			ColonyBot.play(engine, 22.3)
			engine.state.speed = 1
			main = await _open_main()
			_close_modals(main)
			for i in 4:
				main._select_tab(i)
				await _frames(30)
				await _shot("%d_onglet_%s" % [3 + i, ["construire", "colonie", "recherche", "savoir"][i]])
			main._show_card("moxie")
			await _shot("7_fiche")
			_close_modals(main)
			main._show_resource("oxygen")
			await _shot("8_ressource")
			_close_modals(main)
			main._show_building(1)
			await _shot("9_module")
			_close_modals(main)
			main._start_placement("habitat")
			await _frames(30)
			main._world.move_ghost(engine.map.lander_cell + Vector2i(-3, 3))
			await _shot("10_placement")
		"nuit":
			ColonyBot.play(engine, 21.9)
			main = await _open_main()
			_close_modals(main)
			await _frames(30)
			await _shot("11_nuit")
		"tempete":
			ColonyBot.play(engine, 22.4)
			engine.state.storm_until = engine.state.sol + 3.0
			main = await _open_main()
			_close_modals(main)
			await _frames(120)
			await _shot("12_tempete")
		"zoom":
			ColonyBot.play(engine, 22.3)
			engine.state.speed = 1
			main = await _open_main()
			_close_modals(main)
			var rig: Node3D = main._world.rig
			# Centre sur la première conduite (le réseau vers la glace).
			var target := Vector3(engine.map.lander_cell.x, 0, engine.map.lander_cell.y)
			for i in engine.state.buildings.size():
				if engine.state.buildings[i].id == "link":
					target = Vector3(engine.state.buildings[i].x + 0.5, 0, engine.state.buildings[i].y + 0.5)
					break
			rig.camera.size = 7.0
			rig.position = target
			await _frames(500)
			await _shot("13_zoom_reseau")
			# Plein jour, caméra sur un astronaute visible.
			engine.state.sol = floorf(engine.state.sol) + 1.42
			_close_modals(main)
			await _frames(400)
			_close_modals(main)
			for agent: Dictionary in main._world._agents:
				var a: Node3D = agent.node
				if a.visible:
					rig.position = a.position
					break
			rig.camera.size = 3.2
			await _frames(5)
			await _shot("14_zoom_astronautes")
		"alerte":
			engine.state.next_storm = 1e9
			engine.advance(7.4)
			main = await _open_main()
			_close_modals(main)
			await _frames(30)
			await _shot("15_alerte")
			await _tap(main._alert.get_child(0).get_child(2).get_global_rect().get_center())
			await _frames(40)
			await _shot("16_que_faire")
		"synergies":
			for r: Defs.Research in engine.research_defs.values():
				engine.state.research_done.append(r.id)
			engine.state.resources[ColonyContent.MATERIALS] = 600.0
			var lander := engine.map.lander_cell
			for x in range(lander.x - 1, lander.x + 9):
				for y in range(lander.y - 1, lander.y + 6):
					if engine.map.tile_at(Vector2i(x, y)) != ColonyMap.Tile.RIM:
						engine.map.set_tile(Vector2i(x, y), ColonyMap.Tile.PLAIN)
			engine.place("habitat", lander + Vector2i(2, 0))
			engine.place("habitat", lander + Vector2i(4, 0))
			engine.place("greenhouse", lander + Vector2i(6, 0))
			engine.place("moxie", lander + Vector2i(6, 2))
			engine.place("solar", lander + Vector2i(0, 2))
			engine.place("battery", lander + Vector2i(0, 3))
			print("synergies actives : ", engine.active_synergy_count())
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(0.7)
			main._world.rig.focus(main._world.cell_center(lander + Vector2i(3, 1)), 0.0)
			await _frames(30)
			await _shot("29_jonctions_dorees")
			main._start_placement("greenhouse")
			main._world.move_ghost(lander + Vector2i(2, 2))
			main._refresh_placement()
			await _shot("30_apercu_synergie")
			main._stop_placement()
			main._show_synergies()
			await _shot("31_liste_synergies")
			_close_modals(main)
			main._show_building(3)
			await _shot("32_fiche_synergie")
		"fiches":
			ColonyBot.play(engine, 9.0)
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._queue_discovery("storm")
			engine.unlock_card("storm")
			await _frames(40)
			await _shot("40_decouverte")
			_close_modals(main)
			main._discovery = null
			main._discoveries.clear()
			main._select_tab(3)
			await _frames(30)
			await _shot("41_encyclopedie")
			main._show_card("moxie")
			await _frames(10)
			var scroll: ScrollContainer = main._modal_layer.get_child(-1).find_children("*", "ScrollContainer", true, false)[0]
			scroll.scroll_vertical = 420
			await _shot("42_fiche_quiz")
			engine.answer_quiz("moxie", 0)
			_close_modals(main)
			main._show_card("moxie")
			await _frames(10)
			scroll = main._modal_layer.get_child(-1).find_children("*", "ScrollContainer", true, false)[0]
			scroll.scroll_vertical = 420
			await _shot("43_quiz_repondu")
		"nouveautes":
			# Fiches des nouveaux modules et des seconds événements, et leurs annonces.
			ColonyBot.play(engine, 9.0)
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			var n := 0
			for id: String in ["mmrtg", "sam_lab", "refabricator", "bone_loss", "phobos_eclipse", "juling_ice", "titan_dunes", "europa_salt", "e_ring"]:
				main._queue_discovery(id)
				engine.unlock_card(id)
				await _frames(40)
				await _shot("N%d_a_decouverte_%s" % [n, id])
				_close_modals(main)
				main._discovery = null
				main._discoveries.clear()
				main._show_card(id)
				await _frames(10)
				await _shot("N%d_b_fiche_%s" % [n, id])
				var card_scroll: ScrollContainer = main._modal_layer.get_child(-1).find_children("*", "ScrollContainer", true, false)[0]
				card_scroll.scroll_vertical = 2000
				await _frames(4)
				await _shot("N%d_c_quiz_%s" % [n, id])
				_close_modals(main)
				n += 1
			for id: String in ["phobos_eclipse", "juling_ice", "titan_dunes", "europa_salt", "e_ring"]:
				var event := ColonyContent.world_event(id)
				main._news.post_now(Tr.t(event.news) % load("res://ui/pages/colony_page.gd")._reward_text(event.reward))
				await _frames(20)
				await _shot("N%d_news_%s" % [n, id])
				await _frames(215)
				await _shot("N%d_news_fin_%s" % [n, id])
				n += 1
		"chantiers":
			# Fiches des cinq grands chantiers : découverte (avec le modèle) et fiche.
			ColonyBot.play(engine, 9.0)
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			var n := 0
			for id: String in ["dsn", "mass_driver", "titan_sub", "ice_radar", "orbilander"]:
				main._queue_discovery(id)
				engine.unlock_card(id)
				await _frames(40)
				await _shot("G%d_a_decouverte_%s" % [n, id])
				_close_modals(main)
				main._discovery = null
				main._discoveries.clear()
				main._show_card(id)
				await _frames(10)
				await _shot("G%d_b_fiche_%s" % [n, id])
				_close_modals(main)
				n += 1
		"recit":
			# Introduction : les quatre plans, puis l'accueil ; ensuite un message de la Terre.
			main = await _open_main()
			for k in Story.INTRO.size():
				main._intro._start_shot(k)
				for moment in [0.25, 0.8]:
					main._intro._t = 7.0 * moment
					await _frames(6)
					main._intro._t = 7.0 * moment
					await _frames(2)
					await _shot("R%d_plan_%d" % [k, roundi(moment * 100.0)])
			main._intro._leave()
			await _frames(70)
			await _shot("R4_accueil")
			_close_modals(main)
			await _frames(4)
			engine.state.objectives_done.append("first_breath")
			main._check_story()
			await _frames(30)
			await _shot("R5_message")
			_close_modals(main)
			manager.campaign.story_seen.erase("farewell")
			for message: Dictionary in Story.MESSAGES:
				if message.id != "farewell" and not manager.campaign.story_seen.has(message.id):
					manager.campaign.story_seen.append(message.id)
			await _frames(4)
			load("res://ui/components/modal.gd").open(main._modal_layer, { "icon": "news", "title": Tr.t("Message de la Terre"), "body": Tr.t(Story.text("farewell")), "confirm_text": Tr.t("Fermer") })
			await _frames(30)
			await _shot("R6_adieu")
		"niveaux":
			# Colonie dont tous les modules sont au niveau 3 : leur aspect change avec les améliorations.
			ColonyBot.play(engine, 45.0)
			for i in engine.state.buildings.size():
				if engine.max_level(i) >= 3:
					engine.state.buildings[i].level = 3
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			await _frames(40)
			await _shot("L1_colonie_niveau3")
		"absence":
			# Rapport de retour : production en pastilles, réserves pleines, conseil.
			ColonyBot.play(engine, 30.0)
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			await _frames(4)
			main._show_offline_report({ "elapsed": 3.2 * 3600.0, "sols": 9.6, "standby": "",
					"gains": { "energy": 42.0, "oxygen": 31.5, "water": -18.0, "food": 12.0, "materials": 240.0, "data": 55.0 },
					"research": ["batteries"], "objectives": ["water"], "full": ["oxygen", "materials"] })
			await _frames(30)
			await _shot("A1_absence")
			_close_modals(main)
			await _frames(4)
			main._show_offline_report({ "elapsed": 9.0 * 3600.0, "sols": 4.1, "standby": "oxygen",
					"gains": { "energy": 12.0, "oxygen": -29.0, "water": 6.0 }, "research": [], "objectives": [], "full": [] })
			await _frames(30)
			await _shot("A2_absence_veille")
		"retour_espace":
			# Quitter la partie depuis la vue de l'espace (autre colonie, menu) : la scène suivante doit afficher son monde 3D.
			ColonyBot.play(engine, 20.0)
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._show_network()
			await _frames(20)
			print("vue de l'espace ouverte, 3D coupée : ", root.disable_3d)
			main.queue_free()
			await _frames(4)
			print("partie quittée, 3D coupée : ", root.disable_3d)
			main = await _open_main()
			_close_modals(main)
			await _shot("E1_apres_vue_espace")
		"placement":
			# Mode placement : cases vertes (raccordées), jaunes (glace isolée), fantôme sur une case possible.
			ColonyBot.play(engine, 6.0)
			engine.state.research_done.append("ice")
			engine.state.resources[ColonyContent.MATERIALS] = 300.0
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._start_placement("solar")
			await _shot("P1_panneau")
			main._confirm_placement()
			await _shot("P2_panneau_pose")
			main._stop_placement()
			main._go_to(0, "extractor")
			await _frames(60)
			main._start_placement("extractor")
			await _shot("P3_extracteur")
			main._stop_placement()
			# Un panneau posé loin de tout : le jeu prévient, puis l'alerte y ramène, conduite en main.
			main._start_placement("solar")
			var far := Vector2i(-1, -1)
			for y in ColonyMap.SIZE:
				for x in ColonyMap.SIZE:
					var cell := Vector2i(x, y)
					if far.x < 0 and engine.placement_problem("solar", cell).is_empty() and not engine.would_connect("solar", cell) 							and Vector2(cell).distance_to(Vector2(engine.map.lander_cell)) < 7.0 and Vector2(cell).distance_to(Vector2(engine.map.lander_cell)) > 4.5:
						far = cell
			main._world.move_ghost(far)
			main._world.rig.focus(Vector3(far.x, 0, far.y), 0.01)
			await _frames(10)
			main._confirm_placement()
			await _shot("P4_confirmation_isole")
			_close_modals(main)
			main._isolated_ok = true
			await _frames(4)
			main._confirm_placement()
			main._stop_placement()
			await _frames(10)
			main._go_to(0, "isolated")
			await _frames(60)
			await _shot("P5_vers_module_isole")
		"relier":
			# Extracteur posé loin du réseau : le jeu propose de le poser et de tracer les conduites.
			ColonyBot.play(engine, 2.0)
			engine.state.research_done.append("ice")
			engine.state.resources[ColonyContent.MATERIALS] = 300.0
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._go_to(0, "extractor")
			await _frames(60)
			main._start_placement("extractor")
			await _frames(10)
			main._confirm_placement()
			await _shot("C1_poser_et_relier")
			for modal in main._modal_layer.get_children():
				for button: Button in modal.find_children("*", "Button", true, false):
					if button.text == Tr.t("Poser et relier"):
						button.pressed.emit()
			await _frames(30)
			await _shot("C2_relie")
			# Un second extracteur posé sans le relier : sa fiche et l'alerte offrent le raccordement.
			var lone := Vector2i(-1, -1)
			for cell in engine.map.ice_cells():
				if lone.x < 0 and engine.placement_problem("extractor", cell).is_empty() and not engine.would_connect("extractor", cell):
					lone = cell
			engine.place("extractor", lone)
			await _frames(20)
			main._show_building(engine.state.buildings.size() - 1)
			await _shot("C3_fiche_non_raccorde")
			_close_modals(main)
			await _frames(4)
			main._go_to(0, "isolated")
			await _shot("C4_alerte_relier")
		"ameliorations":
			ColonyBot.play(engine, 30.0)
			engine.state.speed = 0
			engine.state.resources[ColonyContent.DATA] = 80.0
			main = await _open_main()
			_close_modals(main)
			main._select_tab(1)
			await _frames(30)
			await _shot("50_note")
			var target := -1
			for i in engine.state.buildings.size():
				if engine.state.buildings[i].id == "greenhouse":
					target = i
			engine.upgrade(target)
			main._show_building(target)
			await _shot("51_amelioration")
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.focus(main._world.footprint_center(engine.cell_of(target), Vector2i(2, 2)), 0.0)
			main._world.rig.zoom(0.7)
			await _frames(30)
			await _shot("52_niveaux")
		"entretien":
			ColonyBot.play(engine, 47.0)
			engine.state.speed = 0
			engine.dust_rate = 0.0
			for i in engine.state.buildings.size():
				if engine.def_of(i).solar:
					engine.state.buildings[i].dust = 0.55
			var kiln := -1
			for i in engine.state.buildings.size():
				if engine.state.buildings[i].id in ["moxie", "extractor"] and kiln < 0:
					engine.state.buildings[i].broken = true
					kiln = i
			engine.state.research_done.append("regolith")
			engine.state.resources[ColonyContent.MATERIALS] = 300.0
			var spot := ColonyBot.connected_spot(engine, "kiln")
			engine.place("kiln", spot)
			engine.state.sol = floorf(engine.state.sol) + 1.45
			engine.advance(0.05)
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(0.75)
			await _frames(30)
			await _shot("60_alerte_entretien")
			main._show_maintenance()
			await _shot("61_entretien")
			_close_modals(main)
			main._select_tab(1)
			if main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(30)
			await _shot("62_colonie")
			_close_modals(main)
			for i in engine.state.buildings.size():
				if engine.state.buildings[i].id == "kiln":
					if not main._window.collapsed:
						main._window.toggle_collapsed()
					main._world.rig.focus(main._world.footprint_center(engine.cell_of(i), Vector2i(2, 2)), 0.0)
					await _frames(30)
					await _shot("63_four")
					break
		"ere2":
			ColonyBot.play(engine, 104.0)
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.45
			engine.advance(0.05)
			main = await _open_main()
			_close_modals(main)
			main._on_era_started(2)
			await _shot("70_ere2")
			_close_modals(main)
			main._select_tab(1)
			if main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(30)
			await _shot("71_colonie_ere2")
			main._show_expeditions()
			await _shot("72_expeditions")
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			for id in ["erv", "sabatier", "garage"]:
				for i in engine.state.buildings.size():
					if engine.state.buildings[i].id == id:
						main._world.rig.focus(main._world.footprint_center(engine.cell_of(i), Vector2i(2, 2)), 0.0)
						await _frames(30)
						await _shot("73_" + id)
						break
		"rover":
			ColonyBot.play(engine, 40.0)
			engine.state.speed = 0
			engine.state.era = 2
			for id in ["sabatier", "rovers"]:
				if not engine.state.research_done.has(id):
					engine.state.research_done.append(id)
			engine.state.resources[ColonyContent.MATERIALS] = 300.0
			engine.place("garage", ColonyBot.connected_spot(engine, "garage"))
			engine.state.resources[ColonyContent.METHANE] = 0.0
			engine.state.sol = floorf(engine.state.sol) + 1.4
			engine.state.expedition = { "site": "delta", "until": engine.state.sol + ColonyEngine.EXPEDITION_SOLS - 0.12 }
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.focus(main._world._rover.position if main._world._rover != null else Vector3(12, 0, 12), 0.0)
			await _frames(5)
			main._world.rig.focus(main._world._rover.position, 0.0)
			main._world.rig.zoom(0.8)
			await _frames(40)
			await _shot("80_rover")
		"ere3":
			ColonyBot.play(engine, 146.0)
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.45
			engine.state.next_flare = engine.state.sol + 0.3
			engine.advance(0.05)
			main = await _open_main()
			_close_modals(main)
			main._on_era_started(3)
			await _shot("90_ere3")
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			for id in ["biodome", "reactor", "bunker"]:
				for i in engine.state.buildings.size():
					if engine.state.buildings[i].id == id:
						main._world.rig.focus(main._world.footprint_center(engine.cell_of(i), engine.def_of(i).size), 0.0)
						await _frames(30)
						await _shot("91_" + id)
						break
			main._select_tab(1)
			main._window.toggle_collapsed()
			await _frames(30)
			await _shot("92_colonie_ere3")
		"biodome":
			engine.state.research_done.append("soil")
			engine.state.resources[ColonyContent.MATERIALS] = 400.0
			var spot := ColonyBot.connected_spot(engine, "biodome")
			engine.place("biodome", spot)
			engine.state.sol = 1.45
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.focus(main._world.footprint_center(spot, Vector2i(3, 3)), 0.0)
			main._world.rig.zoom(0.7)
			await _frames(30)
			await _shot("93_biodome")
		"azote":
			for id in ["spaceport", "buffer_gas"]:
				engine.state.research_done.append(id)
			engine.state.era = 4
			engine.state.resources[ColonyContent.MATERIALS] = 400.0
			var spot := ColonyBot.connected_spot(engine, "dome")
			engine.place("dome", spot)
			engine.state.resources[ColonyContent.MATERIALS] = 400.0
			engine.place("n2_compressor", ColonyBot.connected_spot(engine, "n2_compressor"))
			engine.state.resources[ColonyContent.NITROGEN] = 30.0
			engine.state.sol = 1.45
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.focus(main._world.footprint_center(spot, Vector2i(3, 3)), 0.0)
			main._world.rig.zoom(0.7)
			await _frames(30)
			await _shot("94_azote")
		"choix":
			ColonyBot.play(engine, 60.0)
			engine.state.speed = 0
			engine.state.research_active = ""
			for id in ["cleaning", "recycling"]:
				if not engine.state.research_done.has(id):
					engine.state.research_done.append(id)
			engine.state.resources[ColonyContent.DATA] = 200.0
			main = await _open_main()
			_close_modals(main)
			main._select_tab(2)
			await _frames(30)
			await _shot("B0_choix")
			for row in main._research_page._rows:
				if row.research.id == "hardened":
					row._on_start()
			await _frames(20)
			await _shot("B1_choix_confirmation")
			_close_modals(main)
			engine.start_research("hardened")
			main._research_page.refresh()
			await _frames(10)
			await _shot("B2_choix_ecarte")
		"aurore":
			ColonyBot.play(engine, 60.0)
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.92
			engine.state.aurora_until = engine.state.sol + 1.0
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(60)
			await _shot("B3_aurore")
			engine.state.next_meteor = engine.state.sol
			engine.state.era = maxi(engine.state.era, 2)
			engine.breakdown_rate = ColonyEngine.BREAKDOWN_RATE
			engine.state.speed = 1
			await _frames(8)
			await _shot("B4_meteorite")
			_close_modals(main)
			engine.state.next_world_event = engine.state.sol
			await _frames(6)
			await _shot("B5_seisme_fiche")
			await _frames(240)
			_close_modals(main)
			await _frames(4)
			await _shot("B6_seisme")
		"europe":
			var campaign := Campaign.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/europa.json")))
			manager.campaign = campaign
			manager.engine = campaign.engine()
			engine = manager.engine
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.45
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(30)
			await _shot("C3_europe")
			main._show_card("europa")
			await _frames(10)
			await _shot("C4_fiche_europe")
			_close_modals(main)
			main._show_card("thera")
			await _frames(10)
			await _shot("C5_fiche_thera")
			_close_modals(main)
			main._show_card("europa_plume")
			await _frames(10)
			await _shot("C6_fiche_geyser")
			_close_modals(main)
			main._world.world_event("europa")
			await _frames(25)
			await _shot("C7_geyser")
		"encelade":
			var campaign := Campaign.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/enceladus.json")))
			manager.campaign = campaign
			manager.engine = campaign.engine()
			engine = manager.engine
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.45
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(30)
			await _shot("D1_encelade")
			main._world.world_event("enceladus")
			await _frames(25)
			await _shot("D2_panache")
			main._show_card("enceladus")
			await _frames(10)
			await _shot("D3_fiche_encelade")
			_close_modals(main)
			main._show_card("enceladus_phosphorus")
			await _frames(10)
			await _shot("D4_fiche_phosphore")
		"systeme":
			# Système solaire depuis une partie à quatre colonies : Encelade reste à fonder.
			var campaign := Campaign.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/europa.json")))
			campaign.switch_to(0)
			manager.campaign = campaign
			manager.engine = campaign.engine()
			engine = manager.engine
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._show_network()
			await _frames(30)
			await _shot("F1_systeme")
			main._solar._on_body_tapped("enceladus")
			await _frames(90)
			await _shot("F2_encelade_a_fonder")
		"reseau":
			# Réseau à cinq colonies, vu depuis Mars : fenêtres du réseau, de la cargaison, de la fondation.
			var campaign := Campaign.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/enceladus.json")))
			campaign.switch_to(0)
			manager.campaign = campaign
			manager.engine = campaign.engine()
			engine = manager.engine
			engine.state.speed = 0
			main = await _open_main()
			_close_modals(main)
			main._show_network()
			await _frames(30)
			await _shot("E0_systeme_solaire")
			main._solar._on_body_tapped("saturn")
			await _frames(90)
			await _shot("E0_saturne")
			main._solar._select(0)
			await _frames(90)
			await _shot("E0_mars")
			main._close_network()
			main._show_network_list()
			await _frames(20)
			await _shot("E1_reseau")
			_close_modals(main)
			main._show_cargo()
			await _frames(20)
			await _shot("E2_cargaison")
			_close_modals(main)
			main._show_founding()
			await _frames(20)
			await _shot("E3_fondation")
			_close_modals(main)
			main._show_finale()
			await _frames(20)
			await _shot("E4_fin_campagne")
		"arcadia":
			manager.stop_game()
			var menu: Control = load("res://ui/menu.tscn").instantiate()
			root.add_child(menu)
			await _frames(120)
			menu._choose_region("save3")
			await _frames(20)
			await _shot("95_choix_site")
			menu.queue_free()
			await _frames(5)
			var st := ColonyState.new()
			st.region = "arcadia"
			engine = ColonyEngine.new(st)
			manager.engine = engine
			manager.campaign = Campaign.from_engine(engine)
			ColonyBot.play(engine, 25.0)
			engine.state.speed = 0
			engine.state.sol = floorf(engine.state.sol) + 1.45
			engine.state.research_done.append("ice")
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(1.25)
			await _frames(30)
			await _shot("96_arcadia")
		"splash":
			manager.stop_game()
			var menu: Control = load("res://ui/menu.tscn").instantiate()
			root.add_child(menu)
			for t in [0.5, 1.0, 1.8]:
				await create_timer(t if t == 0.5 else 0.6).timeout
				await _shot("00_splash_%s" % str(t).replace(".", "_"))
		"reseau":
			ColonyBot.play(engine, 152.0)
			engine.state.speed = 0
			engine.state.era = 4
			engine.state.research_done.append("spaceport")
			engine.state.resources[ColonyContent.MATERIALS] = 400.0
			engine.state.resources[ColonyContent.METHANE] = 200.0
			engine.place("spaceport", ColonyBot.connected_spot(engine, "spaceport"))
			var campaign: Campaign = manager.campaign
			campaign.found_colony(0, "arcadia")
			campaign.advance(1.05)
			engine.state.resources[ColonyContent.METHANE] = 200.0
			campaign.send_cargo(0, 1, { ColonyContent.MATERIALS: 80.0, ColonyContent.FOOD: 40.0 }, 2)
			campaign.advance(0.3)
			engine.state.sol = floorf(engine.state.sol) + 1.45
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			await _frames(20)
			await _shot("A0_barre")
			main._show_network()
			await _shot("A1_reseau")
			_close_modals(main)
			main._show_cargo()
			await _shot("A2_cargaison")
			_close_modals(main)
			main._show_founding()
			await _shot("A3_fondation")
			_close_modals(main)
			main.queue_free()
			manager.switch_colony(1)
			await _frames(120)
			var game: Control = current_scene
			for modal in game._modal_layer.get_children():
				modal.queue_free()
			await _frames(30)
			await _shot("A4_arcadia")
		"ceres":
			var mars_state := ColonyState.new()
			var mars := ColonyEngine.new(mars_state)
			ColonyBot.play(mars, 152.0)
			mars.state.era = 4
			for r: Defs.Research in mars.research_defs.values():
				if not mars.state.research_done.has(r.id):
					mars.state.research_done.append(r.id)
			var campaign := Campaign.from_engine(mars)
			var st := ColonyState.new()
			st.region = "ceres"
			st.name = "Cratère Occator"
			st.sol = mars.state.sol
			st.map_seed = 7920
			campaign._add_colony(st)
			var ceres: ColonyEngine = campaign.engines[1]
			ceres.setup_outpost([{ "name": "Ada", "role": "ingénieure", "health": 1.0 }, { "name": "Tom", "role": "médecin", "health": 1.0 },
					{ "name": "Yuki", "role": "chimiste", "health": 1.0 }, { "name": "Kofi", "role": "électricien", "health": 1.0 }],
					{ ColonyContent.MATERIALS: 250.0 })
			campaign.sync_knowledge()
			ceres.state.resources[ColonyContent.MATERIALS] = 400.0
			for id in ["electrolyser", "brine", "solar", "habitat"]:
				var spot := ColonyBot.connected_spot(ceres, id)
				if id == "brine":
					for cell in ceres.map.ice_cells():
						if ceres.placement_problem("brine", cell).is_empty() and ceres.would_connect("brine", cell):
							spot = cell
							break
				print(id, " : ", ceres.place(id, spot), " ", ceres.placement_problem(id, spot))
			ceres.state.speed = 0
			ceres.state.sol = floorf(ceres.state.sol) + 1.45
			campaign.switch_to(1)
			manager.campaign = campaign
			manager.engine = ceres
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(0.8)
			await _frames(30)
			await _shot("B0_ceres")
			main._show_network()
			await _shot("B1_reseau_fenetres")
			_close_modals(main)
			campaign.switch_to(0)
			main._show_founding()
			await _shot("B2_fondation_ceres")
		"titan":
			var mars_state := ColonyState.new()
			var mars := ColonyEngine.new(mars_state)
			ColonyBot.play(mars, 152.0)
			mars.state.era = 4
			for r: Defs.Research in mars.research_defs.values():
				if not mars.state.research_done.has(r.id):
					mars.state.research_done.append(r.id)
			var campaign := Campaign.from_engine(mars)
			var st := ColonyState.new()
			st.region = "titan"
			st.name = "Rives de Ligeia Mare"
			st.sol = mars.state.sol
			st.map_seed = 7920
			campaign._add_colony(st)
			var ceres: ColonyEngine = campaign.engines[1]
			ceres.setup_outpost([{ "name": "Ada", "role": "ingénieure", "health": 1.0 }, { "name": "Tom", "role": "médecin", "health": 1.0 },
					{ "name": "Yuki", "role": "chimiste", "health": 1.0 }, { "name": "Kofi", "role": "électricien", "health": 1.0 }],
					{ ColonyContent.MATERIALS: 250.0 })
			campaign.sync_knowledge()
			ceres.state.resources[ColonyContent.MATERIALS] = 400.0
			for id in ["electrolyser", "methane_pump", "extractor", "habitat"]:
				var spot := ColonyBot.connected_spot(ceres, id)
				if id == "methane_pump":
					for cell in ceres.map.ice_cells():
						if ceres.placement_problem("methane_pump", cell).is_empty() and ceres.would_connect("methane_pump", cell):
							spot = cell
							break
				print(id, " : ", ceres.place(id, spot), " ", ceres.placement_problem(id, spot))
			ceres.state.speed = 0
			ceres.state.sol = floorf(ceres.state.sol) + 1.45
			campaign.switch_to(1)
			manager.campaign = campaign
			manager.engine = ceres
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(0.8)
			await _frames(30)
			await _shot("C0_titan")
			main._show_network()
			await _shot("C1_reseau_titan")
			_close_modals(main)
			campaign.switch_to(0)
			main._show_founding()
			await _shot("C2_fondation_titan")
		"vivant":
			# Colonie vivante : panneaux orientés, nuit éclairée, tempête (panneaux repliés), décisions,
			# défis, fiche d'un colon, mode photo ; décor propre à chaque monde.
			var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/europa.json"))
			for world: Array in [[0, "mars"], [1, "ceres"], [2, "titan"], [3, "europa"]]:
				var campaign := Campaign.from_dict(saved.duplicate(true))
				campaign.switch_to(world[0])
				manager.campaign = campaign
				manager.engine = campaign.engine()
				engine = manager.engine
				engine.state.speed = 1
				engine.state.tutorial_done = true
				engine.state.sol = floorf(engine.state.sol) + 0.62
				main = await _open_main()
				_close_modals(main)
				if not main._window.collapsed:
					main._window.toggle_collapsed()
				await _frames(60)
				await _shot("V_%s_1_jour" % world[1])
				if world[1] == "mars":
					engine.state.sol = floorf(engine.state.sol) + 0.9
					await _frames(150)
					await _shot("V_mars_2_nuit")
					engine.state.sol = floorf(engine.state.sol) + 1.45
					engine.state.storm_until = engine.state.sol + 2.0
					engine.state.shelter = true
					await _frames(200)
					await _shot("V_mars_3_tempete_repliee")
					engine.state.storm_until = -1.0
					engine.state.shelter = false
					engine._raise_dilemma("greenhouse_mold", engine.state.sol + 2.0)
					await _frames(20)
					await _shot("V_mars_4_decision")
					_close_modals(main)
					engine._raise_dilemma("storm_shelter", engine.state.sol + 1.0)
					await _frames(20)
					await _shot("V_mars_5_decision_tempete")
					_close_modals(main)
					engine.state.challenge = { "id": "full_water", "start": 0.0, "progress": 0.0, "until": engine.state.sol + 4.0 }
					main._window.toggle_collapsed()
					main._select_tab(1)
					await _frames(20)
					await _shot("V_mars_6_defi")
					main._window.toggle_collapsed()
					main._show_colonist(0)
					await _frames(20)
					await _shot("V_mars_7_colon")
					_close_modals(main)
				main._show_photo_mode()
				await _frames(60)
				await _shot("V_%s_8_photo" % world[1])
				main._world.rig.photo_orbit(Vector2(0, -50))
				await _frames(30)
				await _shot("V_%s_9_photo_ciel" % world[1])
				main._close_photo_mode()
				main.queue_free()
				await _frames(5)
			var moon := Campaign.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://game/test_saves/enceladus.json")))
			manager.campaign = moon
			manager.engine = moon.engine()
			engine = manager.engine
			engine.state.speed = 1
			engine.state.sol = floorf(engine.state.sol) + 0.55
			main = await _open_main()
			_close_modals(main)
			if not main._window.collapsed:
				main._window.toggle_collapsed()
			main._world.rig.zoom(1.8)
			await _frames(150)
			await _shot("V_encelade_1_geysers")
			main._show_photo_mode()
			main._world.rig.photo_orbit(Vector2(0, -50))
			await _frames(60)
			await _shot("V_encelade_9_photo_saturne")
		"interaction":
			main = await _open_main()
			_close_modals(main)
			await _frames(10)
			var row = main._pages[0].list.get_child(0)
			await _tap(row._button.get_global_rect().get_center())
			print("toucher « Placer » ouvre le placement : ", main._world.is_placing())
			var before := engine.state.buildings.size()
			main._world.move_ghost(engine.map.lander_cell + Vector2i(2, 0))
			await _tap(main._placement_confirm.get_global_rect().get_center())
			print("« Construire ici » pose le module : ", engine.state.buildings.size() == before + 1)
			var rig_before: Vector3 = main._world.rig.position
			await _drag(Vector2(360, 420), Vector2(-150, 60))
			print("glisser déplace la caméra : ", main._world.rig.position != rig_before)
	quit()


func _open_main() -> Control:
	var main: Control = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await _frames(90)
	return main


func _close_modals(main: Control) -> void:
	for modal in main._modal_layer.get_children():
		modal.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(file_name: String) -> void:
	await _frames(25)
	root.get_texture().get_image().save_png(_out.path_join(file_name + ".png"))
	print("capture : ", file_name)


func _tap(at: Vector2) -> void:
	_mouse_button(at, true)
	await _frames(3)
	_mouse_button(at, false)
	await _frames(10)


func _drag(from: Vector2, offset: Vector2) -> void:
	_mouse_button(from, true)
	await _frames(2)
	for i in range(1, 13):
		var motion := InputEventMouseMotion.new()
		motion.position = root.get_final_transform() * (from + offset * i / 12.0)
		motion.relative = offset / 12.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(motion)
		await _frames(1)
	_mouse_button(from + offset, false)
	await _frames(10)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = root.get_final_transform() * at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
