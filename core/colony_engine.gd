class_name ColonyEngine
extends RefCounted
## Simulation de la colonie : flux de ressources, jour et nuit, raccordements, recherche,
## colons, événements (tempêtes, ravitaillements), objectifs et pilote automatique hors-ligne.
## Ne connaît ni les nœuds ni le disque : l'horloge et le stockage sont fournis par l'appelant.

## Émis après toute action du joueur (pas à chaque pas de simulation).
signal changed
signal building_placed(index: int)
signal research_completed(research_id: String)
signal card_unlocked(card_id: String)
## Une fiche lue ou un quiz répondu : le savoir partagé du réseau doit suivre tout de suite.
signal card_read(card_id: String)
signal objective_completed(objective_id: String)
signal colonist_evacuated(colonist_name: String, cause: String)
signal colonist_arrived(colonist_name: String)
signal storm_warning
signal storm_started
signal storm_ended
signal resupply_arrived(report: Dictionary)
## Une ressource vitale vient d'être épuisée.
signal shortage(resource: String)
signal breakdown(index: int)
signal era_started(era: int)
signal flare_warning
signal flare_started
signal flare_ended
signal expedition_returned(site: Dictionary)
signal dust_devil(cleaned: int)
## Météorite : le module touché (endommagé), ou -1 si elle est tombée à côté.
signal meteor_impact(index: int)
signal aurora_started
## Événement propre au monde (ColonyContent.WORLD_EVENTS) : son identifiant, gains réellement reçus.
signal world_event(planet: String, event_id: String, gains: Dictionary)
## Une décision attend le joueur (ColonyContent.DILEMMAS), puis son compte rendu.
signal dilemma_raised(dilemma_id: String)
signal dilemma_resolved(report: Dictionary)
## Défis facultatifs (ColonyContent.CHALLENGES).
signal challenge_started(challenge_id: String)
signal challenge_completed(challenge_id: String)
signal challenge_expired(challenge_id: String)

## Durée d'un sol en jeu, à vitesse ×1 (secondes réelles).
const SECONDS_PER_SOL := 60.0
const SPEEDS: Array[int] = [0, 1, 2, 4]
## Pas de simulation (sols).
const STEP := 0.02
## Pilote automatique (absence, colonies en arrière-plan) : sans événement à suivre, des pas plus
## longs suffisent (dix par sol, le jour et la nuit restent bien marqués).
const AUTOPILOT_STEP := 0.1
## Les panneaux ne reçoivent plus que 20 % de la lumière pendant une tempête.
const STORM_SOLAR := 0.2
const STORM_WARNING_SOLS := 1.0
const RESUPPLY_INTERVAL := 8.0
const RESUPPLY_MATERIALS := 120.0
## Sols de réserves vitales qu'un vaisseau de recrues garantit à l'arrivée.
const RECRUIT_RESERVE_SOLS := 2.0
## Hors-ligne : le temps s'écoule plus lentement (un sol toutes les 20 minutes), 8 h au plus.
const OFFLINE_SECONDS_PER_SOL := 1200.0
const OFFLINE_CAP_SECONDS := 8.0 * 3600.0
## Démolition : une partie des matériaux est récupérée.
const DEMOLISH_REFUND := 0.5
## Données gagnées à la première lecture d'une fiche, et pour une bonne réponse à son quiz.
const CARD_READ_REWARD := 5.0
const QUIZ_REWARD := 10.0
## Coût d'une amélioration (niveau 2, puis 3) : part du coût du module en matériaux, et données.
## Infirmerie : récupération plus rapide, pertes de santé réduites.
const CARE_RECOVERY := 3.0
const CARE_PROTECTION := 0.67
const UPGRADE_MATERIALS: Array[float] = [0.8, 1.2]
const UPGRADE_DATA: Array[float] = [15.0, 30.0]
## Objectif « Colonie modèle » : note B avec au moins autant de modules (hors conduites).
const MODEL_MODULES := 12
const RATING_GRADES := [[85.0, "A"], [70.0, "B"], [55.0, "C"], [40.0, "D"], [0.0, "E"]]
const AUTONOMY_GOAL := 10.0
## Poussière sur les panneaux (0 à 1) : dépôt par sol, beaucoup plus en tempête ; perte maximale.
const DUST_RATE := 0.015
const DUST_STORM_RATE := 0.06
const DUST_LOSS := 0.7
## Sortie de nettoyage : oxygène des combinaisons par panneau nettoyé.
const CLEAN_OXYGEN := 0.3
## Pannes : probabilité par machine et par sol, à partir du sol indiqué ; réparation = part du prix.
const BREAKDOWN_RATE := 0.02
const BREAKDOWN_START := 6.0
const REPAIR_SHARE := 0.3
## Nombre de ravitaillements qui apportent des matériaux et de la nourriture.
const RESUPPLY_LIMIT := 6
## Expédition en rover : méthane consommé et durée en sols.
const EXPEDITION_METHANE := 20.0
const EXPEDITION_SOLS := 2.0
## Ère 2 : colons visés et méthane à réunir pour le retour.
const CITY_CREW := 14
## Objectif « Capitale martienne » (ère 4).
const CAPITAL_CREW := 30
const RETURN_METHANE := 200.0
## Éruptions solaires (ère 3) : préavis, durée, intervalle, santé perdue par sol sans abri.
const FLARE_WARNING_SOLS := 0.5
const FLARE_SOLS := 0.3
const FLARE_DAMAGE := 1.0
## Europe : santé perdue par sol par un colon hors des abris (radiations de Jupiter, en permanence).
const JUPITER_DAMAGE := 0.6
## Météorites (Mars et Cérès, à partir de l'ère 2) : intervalle en sols, éclats récupérés.
const METEOR_ERA := 2
const METEOR_MIN_SOLS := 25.0
const METEOR_MAX_SOLS := 45.0
const METEOR_SALVAGE := 15.0
## Aurore martienne après une éruption solaire : durée (sols) et données des observations.
const AURORA_SOLS := 1.0
const AURORA_DATA := 15.0
const WORLD_EVENT_MIN_SOLS := 30.0
const WORLD_EVENT_MAX_SOLS := 50.0
## Ère 3 : colons visés et note demandée.
const ROOTED_CREW := 20
const ROOTED_SCORE := 85.0
const AUTONOMY_CREW := 8
## Décisions : la première vers le sol 8, puis tous les 10 à 18 sols ; 2 sols pour répondre.
const DILEMMA_START := 6.0
const DILEMMA_MIN_SOLS := 10.0
const DILEMMA_MAX_SOLS := 18.0
const DILEMMA_SOLS := 2.0
## Pause entre deux défis.
const CHALLENGE_PAUSE := 1.0
## Sols après une tempête pendant lesquels le compteur d'autonomie reste en pause.
const AUTONOMY_STORM_GRACE := 2.0

const START_RESOURCES := {
	ColonyContent.ENERGY: 30.0, ColonyContent.OXYGEN: 30.0, ColonyContent.WATER: 80.0,
	ColonyContent.FOOD: 50.0, ColonyContent.MATERIALS: 200.0, ColonyContent.DATA: 10.0,
}

## Explications données au joueur quand un colon est évacué.
const CAUSES := {
	ColonyContent.OXYGEN: "Manque d'oxygène. Construisez des électrolyseurs et donnez-leur assez d'énergie, jour et nuit.",
	ColonyContent.WATER: "Manque d'eau. Recherchez la glace souterraine et posez un extracteur dessus.",
	ColonyContent.FOOD: "Manque de nourriture. Les ravitaillements diminuent : il faut des serres.",
	"radiation": "Radiations d'une éruption solaire. Construisez des habitats enterrés pour abriter tout le monde.",
	"jupiter": "Radiations de Jupiter. Sur Europe, chaque colon doit vivre dans un habitat enterré.",
}

var state: ColonyState
var map: ColonyMap
var building_defs := {}
var research_defs := {}
var cards := {}
var objectives: Array[Defs.Objective] = []

var _connected: Array[bool] = []
## Synergies actives de chaque module (identifiants de ColonyContent.SYNERGIES).
var _synergies: Array = []
var _efficiency: Array[float] = []
## Réglables par les tests (0 = aucune poussière, aucune panne).
var dust_rate := DUST_RATE
## Ce que la campagne dit à la colonie (objectifs de l'ère 4).
var campaign_colonies := 1
var campaign_deliveries := 0
## Place réservée par les cargaisons en route vers cette colonie ({ ressource: quantité }) :
## les producteurs s'arrêtent avant de la prendre.
var incoming := {}
var campaign_planets: Array = ["mars"]
## Ère la plus avancée du réseau de colonies : elle ouvre les recherches dans toutes les colonies.
var campaign_era := 1
## Recherches en cours dans les autres colonies (le savoir est partagé : un choix exclusif lancé
## ailleurs écarte aussi la recherche concurrente ici).
var network_research: Array = []
# Caches (le jeu avance d'un tout petit pas à chaque image : chaque microseconde compte).
## Par module : [niveau, multiplicateurs d'entrée, multiplicateurs de sortie] (synergies et améliorations).
var _factor_cache: Array = []
## Effets cumulés des recherches et de la région, recalculés quand la liste des recherches change.
var _effect_cache := {}
var _effect_research := -1
var _effect_region := ""
## Bilan moyen utilisé pour l'objectif « Autonomie », rafraîchi tous les STEP sols de jeu.
var _autonomy_flows := {}
var _autonomy_age := INF
## Capacités de stockage par ressource (vidées quand un module est posé, démoli ou amélioré).
var _capacity_cache := {}
var _capacity_research := -1
var breakdown_rate := BREAKDOWN_RATE
## Rendement moyen récent de chaque module (lissé sur environ un demi-sol, pour la note).
var _efficiency_avg: Array[float] = []
## Débits nominaux par module (voir _ensure_rates) et définitions correspondantes.
var _rates_in: Array[Dictionary] = []
var _rates_out: Array[Dictionary] = []
var _defs: Array[Defs.Building] = []
var _rates_research := -1
## Panneaux solaires et modules qui peuvent tomber en panne, raccordés ou non (voir _rebuild).
var _solar: Array[int] = []
var _breakable: Array[int] = []
## Modules en veille : toutes leurs sorties sont pleines, ils ne consomment plus rien.
var _idle: Array[bool] = []
## Fin de la remise en route après la dernière tempête (compteur d'autonomie en pause).
var _storm_calm_at := -INF
var _occupied := {}
var _rng := RandomNumberGenerator.new()
## Sans colon, les machines s'arrêtent et aucun objectif ne s'accomplit (les tests de production pure le coupent).
var deserted_stops := true
var _storm_warned := false
var _flare_warned := false
var _shortage_flags := {}
var _autopilot := false
var _last_challenge := ""


func _init(p_state: ColonyState) -> void:
	state = p_state
	for def in ColonyContent.buildings():
		building_defs[def.id] = def
	for r in ColonyContent.research():
		research_defs[r.id] = r
	for card in ColonyContent.cards():
		cards[card.id] = card
	for objective in ColonyContent.objectives():
		if objective.planet == planet_id():
			objectives.append(objective)
	_sanitize()
	map = ColonyMap.new(state.map_seed, state.region)
	_ensure_lander()
	_rng.seed = state.map_seed
	_rng.state = state.event_seed
	if state.buildings.is_empty():
		_new_game()
		if not region().card.is_empty():
			state.cards_unlocked.append(region().card)
	_rebuild()


## Une sauvegarde peut venir d'une autre version : on écarte ce que cette version ne connaît pas.
func _sanitize() -> void:
	if not ColonyContent.REGIONS.has(state.region):
		state.region = "jezero"
	var kept: Array[Dictionary] = []
	var lander := {}
	for building in state.buildings:
		var id: String = str(building.get("id", ""))
		if not building_defs.has(id):
			push_warning("Module inconnu ignoré : %s" % id)
			continue
		# Niveau borné entre 1 et le niveau maximal du module.
		var top: int = 1 + ColonyContent.UPGRADES.get(id, []).size()
		var level: Variant = building.get("level", 1)
		building.level = clampi(int(level) if (level is int or level is float) else 1, 1, top)
		# Un seul atterrisseur, toujours en tête : les raccordements partent de lui.
		if id == "lander":
			if lander.is_empty():
				lander = building
			continue
		kept.append(building)
	if not lander.is_empty():
		kept.insert(0, lander)
	state.buildings = kept
	var known: Array[String] = []
	for id in state.research_done:
		if research_defs.has(id):
			known.append(id)
	state.research_done = known
	if not state.research_active.is_empty() and not research_defs.has(state.research_active):
		state.research_active = ""
		state.research_progress = 0.0
	for id: String in state.research_queue.duplicate():
		if not research_defs.has(id):
			state.research_queue.erase(id)


## Sauvegarde abîmée sans atterrisseur : on le repose à sa place (en écartant ce qui l'encombre).
func _ensure_lander() -> void:
	if state.buildings.is_empty() or state.buildings[0].id == "lander":
		return
	push_warning("Atterrisseur manquant : remis en place.")
	var cells := _footprint(map.lander_cell, building_defs["lander"].size)
	var kept: Array[Dictionary] = [{ "id": "lander", "x": map.lander_cell.x, "y": map.lander_cell.y, "level": 1 }]
	for building in state.buildings:
		var overlaps := false
		for c in _footprint(Vector2i(int(building.get("x", 0)), int(building.get("y", 0))), building_defs[building.id].size):
			if c in cells:
				overlaps = true
		if not overlaps:
			kept.append(building)
	state.buildings = kept


func _new_game() -> void:
	state.buildings = [{ "id": "lander", "x": map.lander_cell.x, "y": map.lander_cell.y, "level": 1 }] as Array[Dictionary]
	state.resources = START_RESOURCES.duplicate()
	for member: Array in ColonyContent.CREW:
		state.colonists.append({ "name": member[0], "role": member[1], "health": 1.0 })
	state.cards_unlocked = ["atmosphere", "oxygen_need"] as Array[String]
	state.next_storm = 12.0 + _rng.randf_range(0.0, 4.0)
	state.event_seed = _rng.state


# ---------- Lecture ----------

func def_of(index: int) -> Defs.Building:
	return building_defs[state.buildings[index].id]


func cell_of(index: int) -> Vector2i:
	return Vector2i(state.buildings[index].x, state.buildings[index].y)


func is_linked(index: int) -> bool:
	return _connected[index]


func efficiency(index: int) -> float:
	return _efficiency[index]


## Rendement récent (moyenne glissante) : bas quand une entrée manque depuis un moment.
func efficiency_avg(index: int) -> float:
	return _efficiency_avg[index]


func is_idle(index: int) -> bool:
	return _idle[index]


## Bilan énergétique réaliste par sol : production réelle (un réacteur sans matériaux ne produit
## rien) moins la demande nominale des modules et des colons. Négatif : il manque de l'énergie.
func energy_balance() -> float:
	var e := ColonyContent.ENERGY
	var balance: float = -colonist_needs().get(e, 0.0) * state.colonists.size()
	for i in state.buildings.size():
		var def := def_of(i)
		if def.outputs.has(e):
			balance += building_flows(i, true).get(e, 0.0)
		elif def.inputs.has(e):
			balance += building_flows(i).get(e, 0.0)
	return balance


## Bilan d'énergie sans les panneaux solaires (nuit, panneaux repliés) : négatif, c'est ce que
## la colonie tire de ses réserves par sol.
func energy_without_sun() -> float:
	var e := ColonyContent.ENERGY
	var balance: float = -colonist_needs().get(e, 0.0) * state.colonists.size()
	for i in state.buildings.size():
		var def := def_of(i)
		if def.solar or not _connected[i] or is_broken(i):
			continue
		if def.outputs.has(e):
			balance += def.outputs[e] * rate_factor(i, e, true)
		elif def.inputs.has(e):
			balance -= def.inputs[e] * rate_factor(i, e, false)
	return balance


func building_at(cell: Vector2i) -> int:
	return _occupied.get(cell, -1)


func capacity(resource: String) -> float:
	if resource == ColonyContent.DATA:
		return INF
	# Une recherche (terminée ici ou reçue d'une autre colonie) peut changer les capacités.
	if state.research_done.size() != _capacity_research:
		_capacity_cache.clear()
		_capacity_research = state.research_done.size()
	if _capacity_cache.has(resource):
		return _capacity_cache[resource]
	var total := 0.0
	for i in state.buildings.size():
		if _connected[i]:
			total += storage_of(i, resource)
	_capacity_cache[resource] = total
	return total


func housing() -> int:
	var total := 0
	for i in state.buildings.size():
		if _connected[i] and is_pressurized(i):
			total += housing_of(i)
	return total


## Un grand dôme ne loge personne tant que son air manque d'azote.
func is_pressurized(index: int) -> bool:
	return not def_of(index).inputs.has(ColonyContent.NITROGEN) or _efficiency_avg[index] >= 0.9


## Grands dômes raccordés dont l'air est complet (azote).
func pressurized_domes() -> int:
	var count := 0
	for i in state.buildings.size():
		if _connected[i] and def_of(i).inputs.has(ColonyContent.NITROGEN) and is_pressurized(i):
			count += 1
	return count


## Recrues que la Terre peut encore envoyer (seconde vague : Mars, ère 4).
func recruits_left() -> int:
	var left := ColonyContent.RECRUITS.size() - state.recruits_sent
	if planet_id() == "mars" and state.era >= 4:
		left = ColonyContent.RECRUITS.size() + ColonyContent.RECRUITS_ERA4.size() - state.recruits_sent
	return maxi(0, left)


func _next_recruit() -> Array:
	var i := state.recruits_sent
	return ColonyContent.RECRUITS[i] if i < ColonyContent.RECRUITS.size() else ColonyContent.RECRUITS_ERA4[i - ColonyContent.RECRUITS.size()]


## Stockage d'un module, améliorations comprises.
func storage_of(index: int, resource: String) -> float:
	var amount: float = def_of(index).storage.get(resource, 0.0)
	for upgrade: Dictionary in _upgrades_of(index):
		amount *= upgrade.get("storage", {}).get(resource, 1.0)
	if resource == ColonyContent.ENERGY and def_of(index).id == "battery":
		amount *= effect("battery")
	return amount


## Logement d'un module, améliorations comprises.
func housing_of(index: int) -> int:
	var total := def_of(index).housing
	for upgrade: Dictionary in _upgrades_of(index):
		total += upgrade.get("housing", 0)
	return total


func is_storm() -> bool:
	return state.storm_until > 0.0 and state.sol < state.storm_until


## Numéro du sol (commence à 1) et heure locale (un sol dure 24 h 39 min).
func sol_number() -> int:
	return int(state.sol) + 1


func time_of_day() -> float:
	return fposmod(state.sol, 1.0)


func is_night() -> bool:
	var t := time_of_day()
	return t < 0.25 or t > 0.75


## Multiplicateur de la lumière reçue par les panneaux (moyenne de 1 sur un sol par beau temps).
func sunlight() -> float:
	var daylight := maxf(0.0, cos(TAU * (time_of_day() - 0.5))) * PI
	return daylight * _storm_factor() * effect("solar")


func effect(key: String) -> float:
	if state.research_done.size() != _effect_research or state.region != _effect_region:
		_effect_cache.clear()
		_effect_research = state.research_done.size()
		_effect_region = state.region
	if _effect_cache.has(key):
		return _effect_cache[key]
	var value: float = region().effects.get(key, 1.0)
	for id in state.research_done:
		var r: Defs.Research = research_defs.get(id)
		if r != null:
			value *= r.effects.get(key, 1.0)
	_effect_cache[key] = value
	return value


func colonist_needs() -> Dictionary:
	var needs := ColonyContent.COLONIST_NEEDS.duplicate()
	needs[ColonyContent.WATER] *= effect("colonist_water")
	return needs


func is_unlocked(def: Defs.Building) -> bool:
	return def.research.is_empty() or state.research_done.has(def.research)


func buildable_defs() -> Array[Defs.Building]:
	var list: Array[Defs.Building] = []
	for def: Defs.Building in building_defs.values():
		if not def.fixed and not planet().forbidden.has(def.id) and (def.planet.is_empty() or def.planet == planet_id()):
			list.append(def)
	return list


## Bilan moyen par sol de chaque ressource, si tous les modules raccordés tournent à plein
## (ensoleillement moyen, tempête comprise). Sert à l'affichage et à l'objectif « Autonomie ».
## Débit moyen d'un module (par sol, sur un jour entier) : soleil moyen, tempête, poussière,
## synergies, améliorations, recherches. Rien s'il est débranché ou en panne.
## `real` : pondéré par son rendement récent (entrées qui manquent).
func building_flows(index: int, real := false) -> Dictionary:
	var flows := {}
	if not _connected[index] or is_broken(index):
		return flows
	var def := def_of(index)
	var sun := _storm_factor() * effect("solar")
	var e := _efficiency_avg[index] if real and not def.inputs.is_empty() else 1.0
	for r: String in def.inputs:
		flows[r] = flows.get(r, 0.0) - _input_rate(index, r) * e
	for r: String in def.outputs:
		flows[r] = flows.get(r, 0.0) + _output_rate(index, r, sun) * e
	return flows


## Bilan moyen par sol. `real` : tient compte du rendement réel des modules (entrées qui manquent).
func average_flows(real := false) -> Dictionary:
	var flows := {}
	for r in ColonyContent.RESOURCES:
		flows[r] = 0.0
	_ensure_rates()
	var sun := _storm_factor() * effect("solar")
	for i in state.buildings.size():
		if not _connected[i] or is_broken(i):
			continue
		var ins: Dictionary = _rates_in[i]
		var e := _efficiency_avg[i] if real and not ins.is_empty() else 1.0
		for r: String in ins:
			flows[r] -= ins[r] * e
		for r: String in _rates_out[i]:
			flows[r] += _output_rate(i, r, sun) * e
	var count := state.colonists.size()
	var needs := colonist_needs()
	for r: String in needs:
		flows[r] -= needs[r] * count
	flows[ColonyContent.DATA] += ColonyContent.COLONIST_DATA * count
	return flows


## Machine vitale : elle produit de l'oxygène, de l'eau ou de la nourriture. Automatique, elle tourne
## même dans une base déserte, pour que de nouveaux colons puissent y vivre.
static func is_vital(def: Defs.Building) -> bool:
	for r: String in def.outputs:
		if r in ColonyContent.VITAL:
			return true
	return false


## Grand chantier de ce monde ("" s'il n'y en a pas).
func wonder_id() -> String:
	for def: Defs.Building in building_defs.values():
		if def.planet == planet_id():
			return def.id
	return ""


## Avancement du grand chantier : 0 (pas construit ou pas raccordé), puis son niveau (3 : achevé).
func wonder_level() -> int:
	for i in state.buildings.size():
		if _connected[i] and not def_of(i).planet.is_empty():
			return level_of(i)
	return 0


## État d'un module, pour l'affichage : { "ok": bool, "text": String }.
func building_status(index: int) -> Dictionary:
	var def := def_of(index)
	if not _connected[index]:
		return { "ok": false, "text": Tr.t("Non raccordé : collez-le à un module relié à l'atterrisseur.") }
	if is_broken(index):
		return { "ok": false, "text": Tr.t("En panne : réparez-le (%s matériaux).") % NumberFormatter.format(repair_cost(index)[ColonyContent.MATERIALS]) }
	if deserted_stops and state.colonists.is_empty() and not def.inputs.is_empty() and not is_vital(def):
		return { "ok": false, "text": Tr.t("À l'arrêt : plus personne pour le faire tourner.") }
	if _idle[index]:
		return { "ok": true, "text": Tr.t("En veille : stockage plein, il ne consomme rien.") }
	if not def.inputs.is_empty():
		var e := _efficiency[index]
		if e < 0.999:
			var missing: String = Tr.t(ColonyContent.RESOURCE_PARTITIVE[_scarcest_input(def)])
			if e <= 0.001:
				return { "ok": false, "text": Tr.t("À l'arrêt : manque %s.") % missing }
			return { "ok": false, "text": Tr.t("Ralenti à %d %% : manque %s.") % [roundi(e * 100.0), missing] }
	if def.solar:
		if is_storm():
			return { "ok": true, "text": Tr.t("Tempête : la poussière masque le soleil.") }
		if is_night():
			return { "ok": true, "text": Tr.t("Nuit : aucune production solaire.") }
	return { "ok": true, "text": Tr.t("En service.") }


# ---------- Améliorations ----------

func level_of(index: int) -> int:
	return int(state.buildings[index].get("level", 1))


## Améliorations déjà faites sur un module.
func _upgrades_of(index: int) -> Array:
	var list: Array = ColonyContent.UPGRADES.get(state.buildings[index].id, [])
	return list.slice(0, level_of(index) - 1)


func max_level(index: int) -> int:
	return 1 + ColonyContent.UPGRADES.get(state.buildings[index].id, []).size()


## Prochaine amélioration d'un module ({} au niveau maximal).
func next_upgrade(index: int) -> Dictionary:
	var list: Array = ColonyContent.UPGRADES.get(state.buildings[index].id, [])
	var level := level_of(index)
	return list[level - 1] if level - 1 < list.size() else {}


func upgrade_cost(index: int) -> Dictionary:
	var step := level_of(index) - 1
	if next_upgrade(index).is_empty():
		return {}
	return { ColonyContent.MATERIALS: roundf(def_of(index).cost * UPGRADE_MATERIALS[step]),
			ColonyContent.DATA: UPGRADE_DATA[step] }


## Raison pour laquelle l'amélioration est impossible ("" si possible).
func upgrade_problem(index: int) -> String:
	if next_upgrade(index).is_empty():
		return Tr.t("Niveau maximal atteint.")
	if not _connected[index]:
		return Tr.t("Raccordez d'abord ce module.")
	var cost := upgrade_cost(index)
	for r: String in cost:
		if state.amount(r) < cost[r]:
			return Tr.t("Pas assez %s.") % Tr.t(ColonyContent.RESOURCE_PARTITIVE[r])
	return ""


func upgrade(index: int) -> bool:
	if not upgrade_problem(index).is_empty():
		return false
	var cost := upgrade_cost(index)
	for r: String in cost:
		_add(r, -cost[r])
	state.buildings[index].level = level_of(index) + 1
	_capacity_cache.clear()
	_invalidate_rates()
	_autonomy_flows = {}
	_check_objectives()
	changed.emit()
	return true


# ---------- Note d'efficacité ----------

## Note de la colonie sur 100, sa lettre et le détail : fonctionnement, raccordement, synergies,
## améliorations. Chaque partie porte un conseil pour progresser.
func colony_rating() -> Dictionary:
	var modules := 0
	var consumers := 0
	var running := 0.0
	var isolated := 0
	var upgradable := 0
	var levels := 0
	for i in state.buildings.size():
		var def := def_of(i)
		if def.fixed or def.id == "link":
			continue
		modules += 1
		if not _connected[i]:
			isolated += 1
			continue
		if not def.inputs.is_empty():
			consumers += 1
			running += _efficiency_avg[i]
		if max_level(i) > 1:
			upgradable += 1
			levels += level_of(i) - 1
	var synergy_target := clampf(modules / 3.0, 2.0, 8.0)
	var parts: Array[Dictionary] = [
		{ "name": "Fonctionnement", "max": 40.0, "value": 40.0 * (running / consumers if consumers > 0 else 1.0),
			"tip": Tr.t("Des modules tournent au ralenti faute d'énergie ou d'eau : ajoutez de la production ou des batteries.") },
		{ "name": "Raccordement", "max": 10.0, "value": maxf(0.0, 10.0 - 5.0 * isolated),
			"tip": Tr.t("Des modules sont isolés : reliez-les à l'atterrisseur par des conduites.") },
		{ "name": Tr.t("Synergies"), "max": 25.0, "value": 25.0 * minf(1.0, active_synergy_count() / synergy_target),
			"tip": Tr.t("Collez les bons modules entre eux : Construire › Synergies.") },
		{ "name": Tr.t("Améliorations"), "max": 25.0, "value": 25.0 * (levels / (2.0 * upgradable) if upgradable > 0 else 0.0),
			"tip": Tr.t("Touchez un module pour l'améliorer (matériaux et données).") },
	]
	var score := 0.0
	var weakest: Dictionary = parts[0]
	for part in parts:
		score += part.value
		if part.value / part.max < weakest.value / weakest.max:
			weakest = part
	var grade := "E"
	for step: Array in RATING_GRADES:
		if score >= step[0]:
			grade = step[1]
			break
	return { "score": score, "grade": grade, "parts": parts, "modules": modules,
			"tip": "" if weakest.value >= weakest.max - 0.01 else weakest.tip }


## Synergies actives d'un module (dictionnaires de ColonyContent.SYNERGIES).
func synergies_of(index: int) -> Array:
	return _synergies[index]


func active_synergy_count() -> int:
	var count := 0
	for i in state.buildings.size():
		if _connected[i]:
			count += _synergies[i].size()
	return count


## Synergies que gagnerait un module posé là, et celles qu'il offrirait à ses voisins.
## Retourne une liste de { "synergy", "target": nom du module bénéficiaire }.
func preview_synergies(def_id: String, cell: Vector2i) -> Array[Dictionary]:
	var def: Defs.Building = building_defs.get(def_id)
	var result: Array[Dictionary] = []
	if def == null:
		return result
	var neighbors := _neighbors_of(cell, def.size)
	var seen := {}
	for synergy: Dictionary in ColonyContent.SYNERGIES:
		if synergy.building == def_id and not seen.has(synergy.id):
			for j: int in neighbors:
				if state.buildings[j].id == synergy.neighbor:
					seen[synergy.id] = true
					result.append({ "synergy": synergy, "target": def.name })
					break
		if synergy.neighbor == def_id:
			for j: int in neighbors:
				if state.buildings[j].id == synergy.building and not _has_synergy(j, synergy.id):
					result.append({ "synergy": synergy, "target": def_of(j).name })
					break
	return result


func _has_synergy(index: int, synergy_id: String) -> bool:
	for synergy: Dictionary in _synergies[index]:
		if synergy.id == synergy_id:
			return true
	return false


## Modules qui touchent directement une emprise (4 voisins).
func _neighbors_of(cell: Vector2i, size: Vector2i) -> Array[int]:
	var result: Array[int] = []
	for c in _footprint(cell, size):
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: int = _occupied.get(c + step, -1)
			if other >= 0 and not result.has(other) and _occupied.get(c, -2) != other:
				result.append(other)
	return result


## Ère qui borne les recherches : celle de la colonie, ou celle du réseau si elle est plus avancée.
func research_era() -> int:
	return maxi(state.era, campaign_era)


func research_state(research_id: String) -> String:
	if state.research_done.has(research_id):
		return "done"
	if state.research_active == research_id:
		return "active"
	var r: Defs.Research = research_defs[research_id]
	if not r.rival.is_empty() and (state.research_done.has(r.rival) or state.research_active == r.rival
			or network_research.has(r.rival)):
		return "excluded"
	if r.era > research_era():
		return "locked"
	for req: String in r.requires:
		if not state.research_done.has(req):
			return "locked"
	return "available"


# ---------- Construction ----------

## Raison pour laquelle le module ne peut pas être posé là, ou "" s'il peut l'être.
## `ignore_cost` : ne tient pas compte du prix (pour montrer où le module pourrait aller).
func placement_problem(def_id: String, cell: Vector2i, ignore_cost := false) -> String:
	var def: Defs.Building = building_defs.get(def_id)
	if def == null or def.fixed:
		return Tr.t("Module inconnu.")
	if not is_unlocked(def):
		return Tr.t("Recherche nécessaire : %s.") % Tr.t(research_defs[def.research].name)
	var ice := 0
	var needs_ice: bool = def.requires_tile == ColonyMap.Tile.ICE and not (def.id == "extractor" and planet().ice_everywhere)
	if needs_ice:
		# La raison qui aide le joueur d'abord : hors de la glace, peu importe que la case soit prise ou rocheuse.
		var under := 0
		for c in _footprint(cell, def.size):
			if map.in_bounds(c) and map.tile_at(c) == ColonyMap.Tile.ICE:
				under += 1
		if under < 2:
			return Tr.t("À poser sur une plaque de glace (au moins 2 cases).")
	for c in _footprint(cell, def.size):
		if not map.in_bounds(c):
			return Tr.t("Hors du cratère.")
		if not map.is_buildable(c):
			return Tr.t("Terrain impossible : rochers ou rebord du cratère.")
		if _occupied.has(c):
			return Tr.t("Emplacement déjà occupé.")
		if map.tile_at(c) == ColonyMap.Tile.ICE:
			ice += 1
	if needs_ice and ice < 2:
		return Tr.t("À poser sur une plaque de glace (au moins 2 cases).")
	if planet().forbidden.has(def.id):
		return Tr.t(planet().forbidden[def.id])
	if not def.planet.is_empty():
		if def.planet != planet_id():
			return Tr.t("Ce grand chantier se construit sur un autre monde.")
		if _count_of(def.id) > 0:
			return Tr.t("Un seul grand chantier par colonie.")
	if def.id == "erv" and _count_of("erv") > 0:
		return Tr.t("Un seul véhicule de retour suffit.")
	if not ignore_cost and state.amount(ColonyContent.MATERIALS) < def.cost:
		return Tr.t("Matériaux insuffisants (%s nécessaires).") % NumberFormatter.format(def.cost)
	return ""


## Conduites à poser pour relier au réseau un module qui occuperait `cells` : le plus court chemin de
## cases libres, de la case qui touchera le réseau jusqu'à celle qui touchera le module. Vide s'il
## touche déjà le réseau ou si aucun chemin n'existe.
func link_path_from(cells: Array[Vector2i]) -> Array[Vector2i]:
	var steps := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var own := {}
	for c in cells:
		own[c] = true
	var came := {}
	var queue: Array[Vector2i] = []
	for c in cells:
		for step: Vector2i in steps:
			var next: Vector2i = c + step
			# Le module touche déjà un module relié : aucune conduite à poser.
			var other: int = _occupied.get(next, -1)
			if other >= 0 and _connected[other] and not own.has(next):
				return []
			if not own.has(next) and not came.has(next) and placement_problem("link", next, true).is_empty():
				came[next] = next
				queue.append(next)
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if would_connect("link", cell):
			# On remonte du réseau vers le module : c'est l'ordre de pose, chaque conduite touche la précédente.
			var path: Array[Vector2i] = [cell]
			while came[cell] != cell:
				cell = came[cell]
				path.append(cell)
			return path
		for step: Vector2i in steps:
			var next: Vector2i = cell + step
			if not own.has(next) and not came.has(next) and placement_problem("link", next, true).is_empty():
				came[next] = cell
				queue.append(next)
	return []


## Conduites à poser pour relier le module `index` (et les modules isolés qui le touchent) au réseau.
func link_path(index: int) -> Array[Vector2i]:
	if index < 0 or index >= state.buildings.size() or _connected[index]:
		return []
	# Tout le groupe isolé compte : une conduite déjà posée contre le module rapproche du réseau.
	var group := { index: true }
	var todo := [index]
	var cells: Array[Vector2i] = []
	while not todo.is_empty():
		var i: int = todo.pop_back()
		for c in _footprint(cell_of(i), def_of(i).size):
			cells.append(c)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other: int = _occupied.get(c + step, -1)
				if other >= 0 and not group.has(other) and not _connected[other]:
					group[other] = true
					todo.append(other)
	return link_path_from(cells)


## Prix des conduites d'un chemin.
func link_cost(path: Array[Vector2i]) -> float:
	return path.size() * building_defs["link"].cost


## Pose les conduites du chemin, du réseau vers le module. Retourne vrai si tout est posé
## (rien n'est posé si les matériaux ne suffisent pas pour le chemin entier).
func lay_links(path: Array[Vector2i]) -> bool:
	if path.is_empty() or state.amount(ColonyContent.MATERIALS) < link_cost(path):
		return false
	for cell in path:
		if not place("link", cell):
			return false
	return true


## Case la plus proche de `near` où le module peut se poser (sans compter son prix) : raccordée de
## préférence, isolée sinon. (-1, -1) s'il n'y en a aucune.
func best_cell(def_id: String, near: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := INF
	for y in ColonyMap.SIZE:
		for x in ColonyMap.SIZE:
			var cell := Vector2i(x, y)
			if not placement_problem(def_id, cell, true).is_empty():
				continue
			# Une case isolée ne l'emporte que s'il n'y a aucune case raccordée.
			var score := Vector2(cell).distance_to(Vector2(near)) + (0.0 if would_connect(def_id, cell) else 1000.0)
			if score < best_score:
				best_score = score
				best = cell
	return best


## Le module serait-il raccordé s'il était posé là ?
func would_connect(def_id: String, cell: Vector2i) -> bool:
	var def: Defs.Building = building_defs.get(def_id)
	if def == null:
		return false
	for c in _footprint(cell, def.size):
		for n in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: int = _occupied.get(c + n, -1)
			if other >= 0 and _connected[other]:
				return true
	return false


func place(def_id: String, cell: Vector2i) -> bool:
	if not placement_problem(def_id, cell).is_empty():
		return false
	var def: Defs.Building = building_defs[def_id]
	_add(ColonyContent.MATERIALS, -def.cost)
	state.buildings.append({ "id": def_id, "x": cell.x, "y": cell.y, "level": 1 })
	_rebuild()
	building_placed.emit(state.buildings.size() - 1)
	# Un grand chantier ne dépend d'aucune recherche propre : sa fiche arrive avec le premier coup de pioche.
	if not def.planet.is_empty():
		unlock_card(def.card)
	_check_objectives()
	changed.emit()
	return true


func demolish(index: int) -> bool:
	if index <= 0 or index >= state.buildings.size() or def_of(index).fixed:
		return false
	_add(ColonyContent.MATERIALS, def_of(index).cost * DEMOLISH_REFUND)
	state.buildings.remove_at(index)
	# Le rendement moyen suit son module (sinon celui du suivant glisserait d'un cran).
	_efficiency_avg.remove_at(index)
	_rebuild()
	_clamp_to_capacity()
	changed.emit()
	return true


# ---------- Recherche ----------

func start_research(research_id: String) -> bool:
	if research_state(research_id) != "available" or not state.research_active.is_empty():
		return false
	var r: Defs.Research = research_defs[research_id]
	if state.amount(ColonyContent.DATA) < r.cost:
		return false
	_add(ColonyContent.DATA, -r.cost)
	state.research_active = research_id
	state.research_progress = 0.0
	state.research_queue.erase(research_id)
	changed.emit()
	return true


## Place d'une recherche dans la file (1 = la prochaine), ou 0 si elle n'y est pas.
func queue_position(research_id: String) -> int:
	return state.research_queue.find(research_id) + 1


## Vrai si la recherche peut rejoindre la file : il faut qu'une recherche tourne déjà, et que ce
## qu'elle exige soit fait, en cours, ou déjà dans la file devant elle.
## Un choix exclusif ne se met pas en file : il se décide au moment de le lancer.
func can_queue(research_id: String) -> bool:
	if state.research_active.is_empty() or state.research_queue.has(research_id):
		return false
	return _queue_ready(research_id, state.research_queue)


func _queue_ready(research_id: String, ahead: Array) -> bool:
	var r: Defs.Research = research_defs[research_id]
	if not r.rival.is_empty() or r.era > research_era() or not research_state(research_id) in ["available", "locked"]:
		return false
	for req: String in r.requires:
		if not state.research_done.has(req) and state.research_active != req and not ahead.has(req):
			return false
	return true


## Ajoute une recherche à la fin de la file, ou l'en retire si elle y est déjà (avec celles qui
## dépendaient d'elle). Les données ne sont prélevées qu'au démarrage de chaque recherche.
func queue_research(research_id: String) -> bool:
	if state.research_queue.has(research_id):
		state.research_queue.erase(research_id)
		_prune_queue()
		changed.emit()
		return true
	if not can_queue(research_id):
		return false
	state.research_queue.append(research_id)
	changed.emit()
	return true


## Retire de la file ce qui ne pourra plus démarrer (une recherche dont on a retiré le préalable).
func _prune_queue() -> void:
	var kept: Array[String] = []
	for id: String in state.research_queue:
		if _queue_ready(id, kept):
			kept.append(id)
	state.research_queue = kept


## Lance la tête de la file dès que rien n'est en cours et que les données suffisent.
func _start_queued() -> void:
	while state.research_active.is_empty() and not state.research_queue.is_empty():
		var head: String = state.research_queue[0]
		if research_state(head) != "available":
			state.research_queue.remove_at(0)
			_prune_queue()
		elif state.amount(ColonyContent.DATA) >= research_defs[head].cost:
			start_research(head)
		else:
			return


func _advance_research(ds: float) -> void:
	if state.research_active.is_empty():
		_start_queued()
		return
	var r: Defs.Research = research_defs[state.research_active]
	state.research_progress += ds / r.duration
	if state.research_progress >= 1.0:
		state.research_done.append(r.id)
		state.research_active = ""
		state.research_progress = 0.0
		research_completed.emit(r.id)
		unlock_card(r.card)
		_start_queued()
		changed.emit()


## Première lecture d'une fiche : rapporte des données. Retourne la récompense (0 si déjà lue).
func read_card(card_id: String) -> float:
	if not state.cards_unlocked.has(card_id) or state.cards_read.has(card_id):
		return 0.0
	state.cards_read.append(card_id)
	_add(ColonyContent.DATA, CARD_READ_REWARD)
	card_read.emit(card_id)
	changed.emit()
	return CARD_READ_REWARD


## Réponse au quiz d'une fiche (une seule tentative). Retourne vrai si la réponse est juste.
func answer_quiz(card_id: String, choice: int) -> bool:
	if state.quiz_answers.has(card_id):
		return state.quiz_answers[card_id]
	if not state.cards_unlocked.has(card_id):
		return false
	var correct: bool = choice == cards[card_id].answer
	state.quiz_answers[card_id] = correct
	if correct:
		_add(ColonyContent.DATA, QUIZ_REWARD)
	card_read.emit(card_id)
	changed.emit()
	return correct


func unread_cards() -> int:
	var count := 0
	for id in state.cards_unlocked:
		if not state.cards_read.has(id):
			count += 1
	return count


func quiz_score() -> int:
	return state.quiz_answers.values().count(true)


func unlock_card(card_id: String) -> void:
	if not card_id.is_empty() and cards.has(card_id) and not state.cards_unlocked.has(card_id):
		state.cards_unlocked.append(card_id)
		card_unlocked.emit(card_id)


# ---------- Temps ----------

func set_speed(speed: int) -> void:
	if speed in SPEEDS:
		state.speed = speed
		changed.emit()


## Fait avancer la colonie de `real_seconds` à la vitesse choisie.
func tick(real_seconds: float) -> void:
	if real_seconds <= 0.0 or state.speed == 0:
		return
	advance(real_seconds * state.speed / SECONDS_PER_SOL)


## Avance de `sols` sols (par petits pas).
func advance(sols: float) -> void:
	var remaining := sols
	while remaining > 1e-9:
		var ds := minf(STEP, remaining)
		_step(ds)
		remaining -= ds


func _step(ds: float) -> void:
	_ensure_rates()
	var sun := sunlight()
	var n := state.buildings.size()
	var demand := {}
	var passive := {}
	var full := {}
	# Base déserte : sans colon, les machines s'arrêtent (seuls panneaux et générateurs continuent).
	var deserted := deserted_stops and state.colonists.is_empty()
	for i in n:
		_idle[i] = false
		if not _connected[i] or is_broken(i):
			continue
		var def := _defs[i]
		if not def.inputs.is_empty() and ((deserted and not is_vital(def)) or _outputs_full(def, full)):
			_idle[i] = true
			continue
		if def.inputs.is_empty():
			for r: String in def.outputs:
				passive[r] = passive.get(r, 0.0) + _output_rate(i, r, sun) * ds
		else:
			var ins: Dictionary = _rates_in[i]
			for r: String in ins:
				demand[r] = demand.get(r, 0.0) + ins[r] * ds
	var count := state.colonists.size()
	var needs := colonist_needs()
	for r: String in needs:
		demand[r] = demand.get(r, 0.0) + needs[r] * count * ds

	# Part de chaque demande que les réserves (plus la production passive) peuvent couvrir.
	var satisfied := {}
	for r: String in demand:
		var want: float = demand[r]
		satisfied[r] = 1.0 if want <= 0.0 else minf(1.0, (state.amount(r) + passive.get(r, 0.0)) / want)

	var delta := {}
	for i in n:
		var e := 0.0
		if _connected[i] and not is_broken(i):
			var def := _defs[i]
			var ins: Dictionary = _rates_in[i]
			e = 1.0
			for r: String in ins:
				e = minf(e, satisfied[r] if satisfied.has(r) else minf(1.0, state.amount(r) / maxf(ins[r] * ds, 1e-6)))
			# Moyenne des entrées disponibles : une panne ou un débranchement ne la fait pas baisser.
			_efficiency_avg[i] = lerpf(_efficiency_avg[i], e, minf(1.0, ds * 2.0))
			if def.inputs.has(ColonyContent.NITROGEN):
				# Air d'un dôme : gardé dans la sauvegarde (un dôme vide le reste après un rechargement).
				state.buildings[i].air = _efficiency_avg[i]
			if _idle[i]:
				# En veille : le rendement suit ce qu'il pourrait faire, sans rien consommer.
				_efficiency[i] = e
				continue
			for r: String in ins:
				delta[r] = delta.get(r, 0.0) - ins[r] * e * ds
			for r: String in def.outputs:
				delta[r] = delta.get(r, 0.0) + _output_rate(i, r, sun) * e * ds
		_efficiency[i] = e
	for r: String in needs:
		delta[r] = delta.get(r, 0.0) - needs[r] * count * ds * satisfied.get(r, 1.0)
	delta[ColonyContent.DATA] = delta.get(ColonyContent.DATA, 0.0) + ColonyContent.COLONIST_DATA * count * ds

	for r: String in delta:
		_add(r, delta[r])
	_settle_dust(ds)
	_update_health(satisfied, ds)
	_advance_research(ds)
	state.sol += ds
	if not _autopilot:
		_events(ds)
	else:
		_finish_expedition()
	_update_autonomy(ds)
	_check_shortages(demand)
	_check_objectives()


## Multiplicateur dû aux synergies et aux améliorations sur une entrée ou une sortie d'un module.
func rate_factor(index: int, resource: String, output: bool) -> float:
	if _factor_cache.size() != state.buildings.size():
		_factor_cache.resize(state.buildings.size())
	var entry: Variant = _factor_cache[index]
	var level := level_of(index)
	if entry == null or entry[0] != level:
		var inputs := {}
		var outputs := {}
		for mod: Dictionary in _synergies[index] + _upgrades_of(index):
			for r: String in mod.get("inputs", {}):
				inputs[r] = inputs.get(r, 1.0) * mod.inputs[r]
			for r: String in mod.get("outputs", {}):
				outputs[r] = outputs.get(r, 1.0) * mod.outputs[r]
		entry = [level, inputs, outputs]
		_factor_cache[index] = entry
	return (entry[2] if output else entry[1]).get(resource, 1.0)


func _input_rate(index: int, resource: String) -> float:
	_ensure_rates()
	return _rates_in[index][resource]


## Débits nominaux de chaque module (synergies, améliorations, recherches, région), hors soleil et
## poussière : recalculés seulement quand un module est posé, démoli, amélioré, ou qu'une recherche aboutit.
func _ensure_rates() -> void:
	var n := state.buildings.size()
	if _rates_research == state.research_done.size() and _rates_in.size() == n:
		return
	_rates_research = state.research_done.size()
	_rates_in.resize(n)
	_rates_out.resize(n)
	_defs.resize(n)
	for i in n:
		var def := def_of(i)
		_defs[i] = def
		var ins := {}
		for r: String in def.inputs:
			var rate: float = def.inputs[r] * rate_factor(i, r, false)
			if r == ColonyContent.ENERGY and def.id in ColonyContent.HEATED:
				rate *= effect("heating")
			ins[r] = rate
		var outs := {}
		for r: String in def.outputs:
			var rate: float = def.outputs[r] * rate_factor(i, r, true)
			# Compresseur d'azote : selon la part d'azote de l'air (Titan 1, Mars 0,05).
			if r == ColonyContent.NITROGEN and def.id == "n2_compressor":
				rate *= planet().get("air_nitrogen", 0.0)
			if r == ColonyContent.FOOD:
				rate *= effect("food")
			elif r == ColonyContent.WATER and def.id == "extractor":
				rate *= effect("ice_water")
			elif r == ColonyContent.MATERIALS and def.id == "kiln":
				rate *= effect("materials")
			outs[r] = rate
		_rates_in[i] = ins
		_rates_out[i] = outs


func _invalidate_rates() -> void:
	_rates_research = -1


func region() -> Dictionary:
	return ColonyContent.REGIONS[state.region]


func planet_id() -> String:
	return region().get("planet", "mars")


func planet() -> Dictionary:
	return ColonyContent.PLANETS[planet_id()]


## Titre de l'ère en cours (chaque monde a les siennes).
func era_title() -> String:
	var eras: Dictionary = ColonyContent.PLANET_ERAS.get(planet_id(), ColonyContent.ERAS)
	return eras.get(state.era, eras.values().back())


func era_count() -> int:
	var count := 1
	for objective in objectives:
		count = maxi(count, objective.era)
	return count


## Sites d'expédition de la région, dans l'ordre.
func region_sites() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in region().sites:
		list.append(site_by_id(id))
	return list


func _output_rate(index: int, resource: String, sun: float) -> float:
	_ensure_rates()
	var rate: float = _rates_out[index][resource]
	var def: Defs.Building = _defs[index]
	if def.solar and resource == ColonyContent.ENERGY:
		rate *= sun * (1.0 - DUST_LOSS * dust_of(index))
		# Générateur à radio-isotopes de l'atterrisseur (Titan, comme Dragonfly) : jour et nuit.
		if def.id == "lander":
			rate += planet().get("lander_rtg", 0.0)
	return rate


## Part de lumière que les panneaux gardent pendant une tempête (panneaux non repliés).
func sunlight_in_storm() -> float:
	return STORM_SOLAR * effect("storm_solar")


func _storm_factor() -> float:
	if not is_storm():
		return 1.0
	# Panneaux repliés : plus aucune lumière, mais ni poussière ni panne.
	return 0.0 if state.shelter else STORM_SOLAR * effect("storm_solar")


# ---------- Colons ----------

## Une infirmerie qui tourne : les colons récupèrent CARE_RECOVERY fois plus vite et perdent
## CARE_PROTECTION fois moins de santé.
func has_care() -> bool:
	for i in state.buildings.size():
		if _connected[i] and def_of(i).care and efficiency(i) > 0.5:
			return true
	return false


func _update_health(satisfied: Dictionary, ds: float) -> void:
	var care := has_care()
	var protection := CARE_PROTECTION if care else 1.0
	# Sans oxygène, les réserves de secours des combinaisons tiennent environ un sol.
	var loss: float = ((1.0 - satisfied.get(ColonyContent.OXYGEN, 1.0)) * 1.2 \
			+ (1.0 - satisfied.get(ColonyContent.WATER, 1.0)) * 0.4 \
			+ (1.0 - satisfied.get(ColonyContent.FOOD, 1.0)) * 0.25) * protection
	var cause := ""
	if loss > 0.0:
		var worst := 1.0
		for r in ColonyContent.VITAL:
			if satisfied.get(r, 1.0) < worst:
				worst = satisfied.get(r, 1.0)
				cause = r
	var dose := FLARE_DAMAGE if is_flare() else 0.0
	var dose_cause := "radiation"
	if planet().get("radiation", false) and dose < JUPITER_DAMAGE:
		dose = JUPITER_DAMAGE
		dose_cause = "jupiter"
	dose *= protection
	var shelter := shelter_capacity() if dose > 0.0 else 0
	for i in range(state.colonists.size() - 1, -1, -1):
		var colonist: Dictionary = state.colonists[i]
		var mine := loss
		var why := cause
		# Les premiers colons trouvent place dans les abris ; les autres prennent les radiations.
		if dose > 0.0 and i >= shelter:
			mine += dose
			why = dose_cause
		if mine <= 0.0:
			colonist.health = minf(1.0, colonist.health + 0.3 * ds * (CARE_RECOVERY if care else 1.0))
		elif not _autopilot:
			# Résistance un peu différente selon les colons : ils ne partent pas tous en même temps.
			colonist.health -= mine * ds * (1.0 + 0.12 * (i % 4))
			if colonist.health <= 0.0:
				state.colonists.remove_at(i)
				state.evacuated += 1
				colonist_evacuated.emit(colonist.name, CAUSES.get(why, ""))


func _arrive(member: Array) -> void:
	state.colonists.append({ "name": member[0], "role": member[1], "health": 1.0 })
	colonist_arrived.emit(member[0])


# ---------- Événements ----------

func _events(ds: float) -> void:
	if not planet().storms:
		state.next_storm = state.sol + 1e6
	if not is_storm() and not _storm_warned and state.sol >= state.next_storm - STORM_WARNING_SOLS:
		_storm_warned = true
		storm_warning.emit()
		if state.dilemma.is_empty() and not state.shelter and breakdown_rate > 0.0 and _solar_indices().size() > 1:
			_raise_dilemma("storm_shelter", state.next_storm)
	if state.storm_until < 0.0 and state.sol >= state.next_storm:
		if state.dilemma.get("id", "") == "storm_shelter":
			resolve_dilemma(default_choice(), true)
		state.storm_until = state.sol + _rng.randf_range(3.0, 6.0)
		state.next_storm = state.storm_until + _rng.randf_range(12.0, 20.0)
		state.event_seed = _rng.state
		storm_started.emit()
		unlock_card("storm")
	elif state.storm_until > 0.0 and state.sol >= state.storm_until:
		state.storm_until = -1.0
		state.shelter = false
		_storm_calm_at = state.sol + AUTONOMY_STORM_GRACE
		_storm_warned = false
		storm_ended.emit()

	if state.sol >= state.next_resupply:
		state.next_resupply += RESUPPLY_INTERVAL
		state.resupply_count += 1
		var supplies := state.resupply_count <= RESUPPLY_LIMIT
		var materials := RESUPPLY_MATERIALS if supplies else 0.0
		# Filet de sécurité : sans four ni de quoi en construire un, la Terre envoie juste ce qu'il faut.
		var kiln_cost: float = building_defs["kiln"].cost
		var rescue := not supplies and not _has_connected("kiln") and state.amount(ColonyContent.MATERIALS) < kiln_cost
		if rescue:
			materials = kiln_cost - state.amount(ColonyContent.MATERIALS)
		var food := maxf(0.0, 30.0 - 6.0 * state.resupply_count) if supplies else 0.0
		_add(ColonyContent.MATERIALS, materials)
		_add(ColonyContent.FOOD, food)
		var arrived: Array[String] = []
		while arrived.size() < 2 and state.colonists.size() < housing() and recruits_left() > 0:
			var member: Array = _next_recruit()
			state.recruits_sent += 1
			_arrive(member)
			arrived.append(member[0])
		if not arrived.is_empty():
			# Le vaisseau apporte de quoi faire vivre l'équipage deux sols, si la base en manque.
			var needs := colonist_needs()
			for r in ColonyContent.VITAL:
				var reserve: float = needs[r] * state.colonists.size() * RECRUIT_RESERVE_SOLS
				if state.amount(r) < reserve:
					_add(r, reserve - state.amount(r))
		if supplies or rescue or not arrived.is_empty():
			resupply_arrived.emit({ "materials": materials, "food": food, "colonists": arrived,
					"last": state.resupply_count == RESUPPLY_LIMIT, "rescue": rescue })

	_dust_devils()
	_breakdowns(ds)
	_meteors()
	_world_event()
	_dilemmas()
	_challenges(ds)
	_finish_expedition()
	_flares()
	if state.aurora_until > 0.0 and state.sol >= state.aurora_until:
		state.aurora_until = -1.0


# ---------- Poussière et pannes ----------

func dust_of(index: int) -> float:
	return float(state.buildings[index].get("dust", 0.0))


## Panneaux (et atterrisseur) raccordés.
func _solar_indices() -> Array[int]:
	var list: Array[int] = []
	for i in _solar:
		if _connected[i]:
			list.append(i)
	return list


func average_dust() -> float:
	var panels := _solar_indices()
	var total := 0.0
	for i in panels:
		total += dust_of(i)
	return total / panels.size() if not panels.is_empty() else 0.0


func _settle_dust(ds: float) -> void:
	var rate := (DUST_STORM_RATE if is_storm() else dust_rate) * effect("dust") * (1.0 if dust_rate > 0.0 else 0.0)
	if rate <= 0.0 or (state.shelter and is_storm()):
		return
	for i in _solar_indices():
		state.buildings[i].dust = minf(1.0, dust_of(i) + rate * ds)


## Panneaux assez sales pour mériter une sortie.
func _dirty_panels() -> Array[int]:
	var list: Array[int] = []
	for i in _solar_indices():
		if dust_of(i) > 0.02:
			list.append(i)
	return list


func cleaning_cost() -> float:
	return CLEAN_OXYGEN * _dirty_panels().size()


func cleaning_problem() -> String:
	if _dirty_panels().is_empty():
		return Tr.t("Les panneaux sont propres.")
	if is_storm():
		return Tr.t("Sortie impossible pendant la tempête.")
	if state.colonists.is_empty():
		return Tr.t("Personne à la base pour sortir.")
	if state.amount(ColonyContent.OXYGEN) < cleaning_cost() + 1.0:
		return Tr.t("Pas assez d'oxygène pour les combinaisons.")
	return ""


## Sortie extravéhiculaire : les colons brossent tous les panneaux.
func clean_panels() -> bool:
	if not cleaning_problem().is_empty():
		return false
	_add(ColonyContent.OXYGEN, -cleaning_cost())
	for i in _dirty_panels():
		state.buildings[i].dust = 0.0
	changed.emit()
	return true


## De temps en temps, un tourbillon de poussière balaie quelques panneaux (comme pour Spirit et Opportunity).
func _dust_devils() -> void:
	if not planet().storms:
		return
	if is_storm() or state.sol < state.next_dust_devil:
		return
	state.next_dust_devil = state.sol + _rng.randf_range(5.0, 9.0)
	var dirty := _dirty_panels()
	var count := mini(dirty.size(), _rng.randi_range(2, 4))
	for k in count:
		var pick: int = dirty.pop_at(_rng.randi() % dirty.size())
		state.buildings[pick].dust = 0.0
	state.event_seed = _rng.state
	if count > 0:
		dust_devil.emit(count)


func is_broken(index: int) -> bool:
	return state.buildings[index].get("broken", false) == true


func broken_count() -> int:
	var count := 0
	for i in state.buildings.size():
		if is_broken(i):
			count += 1
	return count


func repair_cost(index: int) -> Dictionary:
	return { ColonyContent.MATERIALS: maxf(5.0, roundf(def_of(index).cost * REPAIR_SHARE)) }


func repair_problem(index: int) -> String:
	if not is_broken(index):
		return Tr.t("Ce module fonctionne.")
	if state.amount(ColonyContent.MATERIALS) < repair_cost(index)[ColonyContent.MATERIALS]:
		return Tr.t("Pas assez de matériaux.")
	return ""


func repair(index: int) -> bool:
	if not repair_problem(index).is_empty():
		return false
	_add(ColonyContent.MATERIALS, -repair_cost(index)[ColonyContent.MATERIALS])
	state.buildings[index].erase("broken")
	changed.emit()
	return true


## Prix total (en matériaux) pour réparer toutes les machines en panne.
func repair_all_cost() -> float:
	var total := 0.0
	for i in state.buildings.size():
		if is_broken(i):
			total += repair_cost(i)[ColonyContent.MATERIALS]
	return total


## Répare toutes les machines en panne, dans l'ordre, tant que les matériaux suffisent.
## Retourne les modules réparés.
func repair_all() -> Array[int]:
	var fixed: Array[int] = []
	for i in state.buildings.size():
		if is_broken(i) and repair_problem(i).is_empty():
			_add(ColonyContent.MATERIALS, -repair_cost(i)[ColonyContent.MATERIALS])
			state.buildings[i].erase("broken")
			fixed.append(i)
	if not fixed.is_empty():
		changed.emit()
	return fixed


func _breakdowns(ds: float) -> void:
	if breakdown_rate <= 0.0 or state.sol < BREAKDOWN_START or (state.shelter and is_storm()):
		return
	var drew := false
	for i in _breakable:
		if not _connected[i] or is_broken(i):
			continue
		drew = true
		if _rng.randf() < breakdown_rate * effect("breakdowns") * ds:
			state.buildings[i].broken = true
			breakdown.emit(i)
	if drew:
		state.event_seed = _rng.state


## Petites météorites (Mars et Cérès, ère 2 et suivantes) : un module endommagé, des éclats récupérés.
## Comme les pannes, désactivées quand breakdown_rate vaut 0 (tests).
func _meteors() -> void:
	if breakdown_rate <= 0.0 or not planet().get("meteors", false) or state.era < METEOR_ERA:
		return
	if state.next_meteor >= 1e8:
		state.next_meteor = state.sol + _rng.randf_range(METEOR_MIN_SOLS, METEOR_MAX_SOLS)
		state.event_seed = _rng.state
		return
	if state.sol < state.next_meteor:
		return
	state.next_meteor = state.sol + _rng.randf_range(METEOR_MIN_SOLS, METEOR_MAX_SOLS)
	var targets: Array[int] = []
	for i in state.buildings.size():
		if _connected[i] and not is_broken(i) and state.buildings[i].id in ColonyContent.BREAKABLE:
			targets.append(i)
	var hit := -1
	if not targets.is_empty():
		hit = targets[_rng.randi_range(0, targets.size() - 1)]
		state.buildings[hit].broken = true
	state.event_seed = _rng.state
	_add(ColonyContent.MATERIALS, METEOR_SALVAGE)
	unlock_card("impacts")
	meteor_impact.emit(hit)
	changed.emit()


## Un événement naturel propre au monde, tiré parmi les siens (séisme ou éclipse de Phobos sur Mars,
## vapeur ou givre sur Cérès, pluie ou dunes sur Titan…) : sans dégâts, un petit gain et une fiche.
## Dès l'ère 2 sur Mars.
func _world_event() -> void:
	var events: Array = ColonyContent.WORLD_EVENTS.get(planet_id(), [])
	if breakdown_rate <= 0.0 or events.is_empty() or (planet_id() == "mars" and state.era < 2):
		return
	if state.next_world_event >= 1e8:
		state.next_world_event = state.sol + _rng.randf_range(WORLD_EVENT_MIN_SOLS, WORLD_EVENT_MAX_SOLS)
		state.event_seed = _rng.state
		return
	if state.sol < state.next_world_event:
		return
	state.next_world_event = state.sol + _rng.randf_range(WORLD_EVENT_MIN_SOLS, WORLD_EVENT_MAX_SOLS)
	var event: Dictionary = events[_rng.randi_range(0, events.size() - 1)]
	state.event_seed = _rng.state
	var gains := {}
	for r: String in event.reward:
		var before := state.amount(r)
		_add(r, event.reward[r])
		if state.amount(r) - before >= 0.5:
			gains[r] = state.amount(r) - before
	unlock_card(event.card)
	world_event.emit(planet_id(), event.id, gains)
	changed.emit()


# ---------- Décisions ----------

## Décision en attente (définition de ColonyContent.DILEMMAS), ou {}.
func pending_dilemma() -> Dictionary:
	if state.dilemma.is_empty():
		return {}
	return ColonyContent.DILEMMAS.get(state.dilemma.id, {})


## Texte de la décision en attente, avec le prénom du colon cité.
func dilemma_text() -> String:
	var def := pending_dilemma()
	if def.is_empty():
		return ""
	var text := Tr.t(def.text).replace("{name}", str(state.dilemma.get("name", "")))
	# Replier les panneaux, c'est vivre sur ses réserves : on dit combien de temps elles tiennent.
	if state.dilemma.get("id", "") == "storm_shelter":
		var drain := -energy_without_sun()
		text += "\n\n" + Tr.t("Une tempête dure 3 à 6 sols.")
		if drain > 0.0:
			text += " " + Tr.t("Panneaux repliés, vos réserves (%s kWh) tiendraient %s sol%s.") % [
					NumberFormatter.format(floorf(state.amount(ColonyContent.ENERGY))),
					NumberFormatter.format(state.amount(ColonyContent.ENERGY) / drain),
					"s" if state.amount(ColonyContent.ENERGY) / drain >= 2.0 else ""]
	return text


## Choix appliqué sans réponse à temps : le plus prudent, ou l'autre s'il n'est pas payable.
func default_choice() -> int:
	var def := pending_dilemma()
	if def.is_empty():
		return 0
	var pick: int = def.get("default", 1)
	return pick if dilemma_problem(pick).is_empty() else 1 - pick


## Raison pour laquelle un choix est impossible ("" s'il est possible).
func dilemma_problem(choice: int) -> String:
	var def := pending_dilemma()
	if def.is_empty() or choice < 0 or choice >= def.choices.size():
		return Tr.t("Plus rien à décider.")
	var cost: Dictionary = def.choices[choice].get("cost", {})
	for r: String in cost:
		if state.amount(r) < cost[r]:
			return Tr.t("Pas assez %s.") % Tr.t(ColonyContent.RESOURCE_PARTITIVE[r])
	return ""


## Applique un choix. Retourne le compte rendu { "id", "choice", "auto", "text" } ({} si impossible).
func resolve_dilemma(choice: int, auto := false) -> Dictionary:
	if not auto and not dilemma_problem(choice).is_empty():
		return {}
	var def := pending_dilemma()
	if def.is_empty():
		return {}
	var option: Dictionary = def.choices[choice]
	var report := { "id": state.dilemma.id, "choice": choice, "auto": auto, "text": Tr.t(option.outcome) }
	state.last_dilemma = state.dilemma.id
	state.dilemma = {}
	if option.has("cost") and _can_pay(option.cost):
		for r: String in option.cost:
			_add(r, -option.cost[r])
	for r: String in option.get("gain", {}):
		_add(r, option.gain[r])
	if option.has("health"):
		for colonist in state.colonists:
			# Une décision fatigue ou repose, mais n'évacue jamais personne.
			colonist.health = clampf(colonist.health + option.health, minf(colonist.health, 0.3), 1.0)
	if option.has("risk"):
		var risk: Dictionary = option.risk
		if _rng.randf() < risk.chance:
			for r: String in risk.gain:
				_add(r, risk.gain[r])
			report.text = Tr.t(risk.text)
		else:
			report.text = Tr.t(risk.safe)
		state.event_seed = _rng.state
	if option.get("shelter", false):
		state.shelter = true
	dilemma_resolved.emit(report)
	changed.emit()
	return report


## Décisions qui peuvent arriver maintenant (ni spéciales, ni la dernière, adaptées au monde,
## à l'ère et aux modules de la colonie).
func possible_dilemmas() -> Array[String]:
	var choices: Array[String] = []
	for id: String in ColonyContent.DILEMMAS:
		var def: Dictionary = ColonyContent.DILEMMAS[id]
		if def.get("special", false) or id == state.last_dilemma:
			continue
		if def.has("need") and not _has_connected(def.need):
			continue
		if def.has("planets") and not planet_id() in def.planets:
			continue
		if def.get("era", 0) > state.era:
			continue
		if not _gains_fit(def):
			continue
		choices.append(id)
	return choices


## Une décision ne propose pas de gagner une ressource que la colonie ne peut pas stocker.
func _gains_fit(def: Dictionary) -> bool:
	for option: Dictionary in def.choices:
		for r: String in option.get("gain", {}):
			if option.gain[r] > 0.0 and capacity(r) <= 0.0:
				return false
	return true


## Vrai si le coût est payable (un choix automatique sans les moyens ne paie rien).
func _can_pay(cost: Dictionary) -> bool:
	for r: String in cost:
		if state.amount(r) < cost[r]:
			return false
	return true


func _raise_dilemma(dilemma_id: String, until: float) -> void:
	var name := ""
	if not state.colonists.is_empty():
		name = state.colonists[_rng.randi_range(0, state.colonists.size() - 1)].name
	state.dilemma = { "id": dilemma_id, "until": until, "name": name }
	state.event_seed = _rng.state
	dilemma_raised.emit(dilemma_id)


## Une décision tous les 10 à 18 sols (comme les pannes, coupées dans les tests d'équilibrage).
func _dilemmas() -> void:
	if not state.dilemma.is_empty():
		if state.sol >= float(state.dilemma.until):
			resolve_dilemma(default_choice(), true)
		return
	if breakdown_rate <= 0.0 or state.colonists.is_empty():
		return
	if state.next_dilemma >= 1e8:
		state.next_dilemma = maxf(state.sol, DILEMMA_START) + _rng.randf_range(2.0, 6.0)
		state.event_seed = _rng.state
		return
	if state.sol < state.next_dilemma:
		return
	state.next_dilemma = state.sol + _rng.randf_range(DILEMMA_MIN_SOLS, DILEMMA_MAX_SOLS)
	var choices := possible_dilemmas()
	if choices.is_empty():
		return
	_raise_dilemma(choices[_rng.randi_range(0, choices.size() - 1)], state.sol + DILEMMA_SOLS)


# ---------- Défis ----------

## Santé moyenne de l'équipage (0 à 1 ; 1 sans colons).
func average_health() -> float:
	if state.colonists.is_empty():
		return 1.0
	var total := 0.0
	for colonist: Dictionary in state.colonists:
		total += colonist.health
	return total / state.colonists.size()


## Défi en cours (définition de ColonyContent.CHALLENGES), ou {}.
func current_challenge() -> Dictionary:
	if state.challenge.is_empty():
		return {}
	return ColonyContent.CHALLENGES.get(state.challenge.id, {})


## Avancement du défi en cours, de 0 à 1.
func challenge_progress() -> float:
	var def := current_challenge()
	if def.is_empty():
		return 0.0
	var value := _challenge_value(def)
	var start: float = state.challenge.start
	match def.kind:
		"full", "healthy":
			return clampf(value / def.target, 0.0, 1.0)
		"no_breakdown":
			return clampf(float(state.challenge.progress) / def.target, 0.0, 1.0)
		"clean":
			return 1.0 if value <= def.target else clampf((start - value) / maxf(start - def.target, 0.01), 0.0, 0.99)
	return clampf((value - start) / def.target, 0.0, 1.0)


func _challenge_value(def: Dictionary) -> float:
	match def.kind:
		"full":
			var cap := capacity(def.resource)
			return state.amount(def.resource) / cap if cap > 0.0 and not is_inf(cap) else 0.0
		"no_breakdown":
			return float(state.challenge.get("progress", 0.0))
		"clean":
			return average_dust()
		"read":
			return state.cards_read.size()
		"build":
			return state.buildings.size() - _count_of("link")
		"synergy":
			return active_synergy_count()
		"upgrade":
			var levels := 0
			for i in state.buildings.size():
				levels += level_of(i)
			return levels
		"research":
			return state.research_done.size()
		"crew":
			return state.colonists.size()
		"healthy":
			return average_health()
	return 0.0


func _challenge_possible(def: Dictionary) -> bool:
	match def.kind:
		"full":
			var cap := capacity(def.resource)
			return cap > 0.0 and not is_inf(cap) and state.amount(def.resource) / cap < def.target - 0.2
		"no_breakdown":
			return state.sol >= BREAKDOWN_START and _breakable.size() >= 2
		"clean":
			return _solar_indices().size() >= 3 and average_dust() > 0.15
		"read":
			return unread_cards() >= int(def.target)
		"upgrade":
			for i in state.buildings.size():
				if _connected[i] and not next_upgrade(i).is_empty():
					return true
			return false
		"crew":
			return housing() > state.colonists.size() and recruits_left() > 0
		"healthy":
			return not state.colonists.is_empty() and average_health() < def.target - 0.15
		"research":
			if not state.research_active.is_empty():
				return true
			for id: String in research_defs:
				if research_state(id) == "available":
					return true
			return false
	return true


## Un défi après l'autre, dès la fin du guide. Délai dépassé : un autre défi, sans pénalité.
func _challenges(ds: float) -> void:
	if breakdown_rate <= 0.0 or not state.tutorial_done:
		return
	var def := current_challenge()
	if def.is_empty():
		# Pas de défi pour une base déserte.
		if state.sol < state.next_challenge or state.colonists.is_empty():
			return
		var choices: Array[String] = []
		for id: String in ColonyContent.CHALLENGES:
			if id != _last_challenge and _challenge_possible(ColonyContent.CHALLENGES[id]):
				choices.append(id)
		state.next_challenge = state.sol + 1.0
		if choices.is_empty():
			return
		var pick := choices[_rng.randi_range(0, choices.size() - 1)]
		state.event_seed = _rng.state
		state.challenge = { "id": pick, "start": 0.0, "progress": 0.0, "until": state.sol + float(ColonyContent.CHALLENGES[pick].sols) }
		state.challenge.start = _challenge_value(ColonyContent.CHALLENGES[pick])
		challenge_started.emit(pick)
		return
	if def.kind == "no_breakdown":
		state.challenge.progress = 0.0 if broken_count() > 0 else float(state.challenge.progress) + ds
	var id: String = state.challenge.id
	if challenge_progress() >= 1.0:
		state.challenge = {}
		_last_challenge = id
		state.challenges_done += 1
		for r: String in def.reward:
			_add(r, def.reward[r])
		state.next_challenge = state.sol + CHALLENGE_PAUSE
		challenge_completed.emit(id)
		changed.emit()
	elif state.sol >= float(state.challenge.until):
		state.challenge = {}
		_last_challenge = id
		state.next_challenge = state.sol + CHALLENGE_PAUSE
		challenge_expired.emit(id)
		changed.emit()


# ---------- Expéditions (ère 2) ----------

func _count_of(def_id: String) -> int:
	var count := 0
	for building in state.buildings:
		if building.id == def_id:
			count += 1
	return count


## Prochain site à découvrir (ou une prospection une fois tous les sites visités).
func next_site() -> Dictionary:
	for site: Dictionary in region_sites():
		if not state.sites_done.has(site.id):
			return site
	return ColonyContent.PROSPECTION


func site_by_id(site_id: String) -> Dictionary:
	for site: Dictionary in ColonyContent.SITES:
		if site.id == site_id:
			return site
	return ColonyContent.PROSPECTION


func expedition_problem() -> String:
	if not _has_connected("garage"):
		return Tr.t("Construisez un garage à rovers, relié à la colonie.")
	if not state.expedition.is_empty():
		return Tr.t("Le rover est déjà en expédition.")
	if is_storm():
		return Tr.t("Pas d'expédition pendant une tempête.")
	if state.amount(ColonyContent.METHANE) < EXPEDITION_METHANE:
		return Tr.t("Pas assez de méthane (%s kg).") % NumberFormatter.format(EXPEDITION_METHANE)
	return ""


func start_expedition() -> bool:
	if not expedition_problem().is_empty():
		return false
	_add(ColonyContent.METHANE, -EXPEDITION_METHANE)
	state.expedition = { "site": next_site().id, "until": state.sol + EXPEDITION_SOLS }
	changed.emit()
	return true


func _finish_expedition() -> void:
	if state.expedition.is_empty() or state.sol < state.expedition.until:
		return
	var site := site_by_id(state.expedition.site)
	state.expedition = {}
	state.expeditions += 1
	if site.id != ColonyContent.PROSPECTION.id and not state.sites_done.has(site.id):
		state.sites_done.append(site.id)
	for r: String in site.reward:
		_add(r, site.reward[r])
	expedition_returned.emit(site)
	unlock_card(site.card)
	_check_objectives()


# ---------- Éruptions solaires (ère 3) ----------

func is_flare() -> bool:
	return state.flare_until > 0.0 and state.sol < state.flare_until


func flare_soon() -> bool:
	return not is_flare() and state.next_flare - state.sol <= FLARE_WARNING_SOLS


## Colons qui tiennent dans les abris (habitats enterrés raccordés).
func shelter_capacity() -> int:
	var total := 0
	for i in state.buildings.size():
		if _connected[i]:
			total += def_of(i).shelter
	return total


func _flares() -> void:
	if state.era < 3:
		return
	if not _flare_warned and flare_soon():
		_flare_warned = true
		flare_warning.emit()
	if state.flare_until < 0.0 and state.sol >= state.next_flare:
		state.flare_until = state.sol + FLARE_SOLS
		state.next_flare = state.flare_until + _rng.randf_range(10.0, 16.0)
		state.event_seed = _rng.state
		flare_started.emit()
	elif state.flare_until > 0.0 and state.sol >= state.flare_until:
		state.flare_until = -1.0
		_flare_warned = false
		flare_ended.emit()
		# Les particules de l'éruption illuminent l'atmosphère martienne (pas de champ magnétique global).
		if planet_id() == "mars":
			state.aurora_until = state.sol + AURORA_SOLS
			_add(ColonyContent.DATA, AURORA_DATA)
			unlock_card("aurora")
			aurora_started.emit()


func is_aurora() -> bool:
	return state.aurora_until > 0.0 and state.sol < state.aurora_until


func resupplies_left() -> int:
	return maxi(0, RESUPPLY_LIMIT - state.resupply_count)


func _check_shortages(demand: Dictionary) -> void:
	for r in ColonyContent.VITAL:
		if state.amount(r) <= 0.001 and demand.get(r, 0.0) > 0.0:
			if not _shortage_flags.get(r, false):
				_shortage_flags[r] = true
				shortage.emit(r)
		elif state.amount(r) > 5.0:
			_shortage_flags[r] = false


func _update_autonomy(ds: float) -> void:
	_autonomy_age += ds
	if _autonomy_age >= STEP - 1e-9 or _autonomy_flows.is_empty():
		_autonomy_flows = average_flows(true)
		_autonomy_age = 0.0
	var flows := _autonomy_flows
	# Tempête et remise en route, ou machine en panne à réparer : pause tant que rien ne manque.
	if is_storm() or state.sol < _storm_calm_at or broken_count() > 0:
		var stocked := state.colonists.size() >= AUTONOMY_CREW
		for r in ColonyContent.VITAL:
			stocked = stocked and state.amount(r) > 0.0
		if not stocked:
			state.autonomy_streak = 0.0
		return
	var ok: bool = flows[ColonyContent.ENERGY] >= 0.0 and state.colonists.size() >= AUTONOMY_CREW
	for r in ColonyContent.VITAL:
		ok = ok and flows[r] >= 0.0 and state.amount(r) > 0.0
	state.autonomy_streak = state.autonomy_streak + ds if ok else 0.0


func _check_objectives() -> void:
	# Une base déserte n'accomplit rien.
	if deserted_stops and state.colonists.is_empty():
		return
	for objective in objectives:
		if objective.era > state.era or state.objectives_done.has(objective.id) or not _objective_met(objective.id):
			continue
		state.objectives_done.append(objective.id)
		for r: String in objective.reward:
			_add(r, objective.reward[r])
		objective_completed.emit(objective.id)
	# Toute l'ère accomplie : la suivante commence.
	if state.era < era_count():
		for objective in objectives:
			if objective.era == state.era and not state.objectives_done.has(objective.id):
				return
		state.era += 1
		if state.era == 3:
			state.next_flare = state.sol + 6.0
		era_started.emit(state.era)
		if state.era == 3:
			unlock_card("terraforming")


func _objective_met(objective_id: String) -> bool:
	if objective_id.ends_with("_wonder"):
		return wonder_level() >= 3
	match objective_id:
		"first_breath":
			for i in state.buildings.size():
				if _connected[i] and def_of(i).outputs.has(ColonyContent.OXYGEN):
					return true
			return false
		"water":
			return _has_connected("extractor")
		"green":
			return _has_connected("greenhouse")
		"homemade":
			for i in state.buildings.size():
				if _connected[i] and def_of(i).outputs.has(ColonyContent.MATERIALS):
					return true
			return false
		"nights":
			return capacity(ColonyContent.ENERGY) >= 150.0
		"synergies":
			return active_synergy_count() >= 4
		"model":
			var rating := colony_rating()
			return rating.score >= 70.0 and rating.modules >= MODEL_MODULES
		"crew":
			return state.colonists.size() >= 8
		"autonomy":
			return state.autonomy_streak >= AUTONOMY_GOAL
		"methane":
			return _has_connected("sabatier")
		"explorer":
			return state.expeditions >= 3
		"city":
			return state.colonists.size() >= CITY_CREW
		"capital":
			return state.colonists.size() >= CAPITAL_CREW and pressurized_domes() > 0
		"return":
			return _has_connected("erv") and state.amount(ColonyContent.METHANE) >= RETURN_METHANE
		"shelter":
			return shelter_capacity() >= maxi(4, state.colonists.size())
		"nuclear":
			return _has_connected("reactor")
		"garden":
			return _has_connected("biodome")
		"spaceport":
			return has_spaceport()
		"outpost":
			return campaign_colonies >= 2
		"cargo":
			return campaign_deliveries >= 1
		"ceres":
			return campaign_planets.has("ceres")
		"ceres_breath":
			return _has_connected("electrolyser")
		"ceres_brine":
			return _has_connected("brine")
		"ceres_ahuna":
			return state.sites_done.has("ahuna")
		"ceres_export":
			return state.exported_materials >= 200.0
		"titan":
			return campaign_planets.has("titan")
		"europa":
			return campaign_planets.has("europa")
		"europa_breath":
			return _has_connected("electrolyser")
		"europa_shelter":
			return state.colonists.size() >= 8 and shelter_capacity() >= state.colonists.size()
		"europa_ocean":
			return _has_connected("cryobot")
		"europa_thera":
			return state.sites_done.has("thera")
		"enceladus":
			return campaign_planets.has("enceladus")
		"enceladus_breath":
			return _has_connected("electrolyser")
		"enceladus_plume":
			return _has_connected("plume_trap")
		"enceladus_tiger":
			return state.sites_done.has("tiger")
		"enceladus_life":
			return state.sites_done.has("grains")
		"titan_breath":
			return _has_connected("electrolyser")
		"titan_pump":
			return _has_connected("methane_pump")
		"titan_selk":
			return state.sites_done.has("selk")
		"titan_fuel":
			return state.exported_methane >= 200.0
		"rooted":
			for other in ["shelter", "nuclear", "garden"]:
				if not state.objectives_done.has(other):
					return false
			return state.colonists.size() >= ROOTED_CREW and shelter_capacity() >= state.colonists.size() \
					and colony_rating().score >= ROOTED_SCORE
	return false


## Progression d'un objectif, de 0 à 1 (pour l'affichage).
func objective_progress(objective_id: String) -> float:
	if state.objectives_done.has(objective_id):
		return 1.0
	if objective_id.ends_with("_wonder"):
		return clampf(wonder_level() / 3.0, 0.0, 1.0)
	match objective_id:
		"nights":
			return clampf(capacity(ColonyContent.ENERGY) / 150.0, 0.0, 1.0)
		"synergies":
			return clampf(active_synergy_count() / 4.0, 0.0, 1.0)
		"model":
			var rating := colony_rating()
			return clampf(minf(rating.score / 70.0, float(rating.modules) / MODEL_MODULES), 0.0, 1.0)
		"crew":
			return clampf(state.colonists.size() / 8.0, 0.0, 1.0)
		"autonomy":
			return clampf(state.autonomy_streak / AUTONOMY_GOAL, 0.0, 1.0)
		"explorer":
			return clampf(state.expeditions / 3.0, 0.0, 1.0)
		"city":
			return clampf(float(state.colonists.size()) / CITY_CREW, 0.0, 1.0)
		"capital":
			var share := clampf(float(state.colonists.size()) / CAPITAL_CREW, 0.0, 1.0)
			return share if pressurized_domes() > 0 else minf(share, 0.9)
		"return":
			return clampf(state.amount(ColonyContent.METHANE) / RETURN_METHANE, 0.0, 1.0) if _has_connected("erv") else 0.0
		"shelter":
			return clampf(float(shelter_capacity()) / maxi(4, state.colonists.size()), 0.0, 1.0)
		"rooted":
			return clampf(minf(minf(float(state.colonists.size()) / ROOTED_CREW, colony_rating().score / ROOTED_SCORE),
					float(shelter_capacity()) / maxi(1, state.colonists.size())), 0.0, 1.0)
	return 0.0


func current_objective() -> Defs.Objective:
	for objective in objectives:
		if objective.era == state.era and not state.objectives_done.has(objective.id):
			return objective
	return null


# ---------- Hors-ligne ----------

## Pilote automatique sécurisé : la colonie continue avec ses flux, sans événement ni danger,
## et se met en veille dès qu'une ressource vitale va manquer.
## Retourne { "elapsed", "sols", "standby": ressource en cause ou "", "gains": { ressource: delta } }.
func apply_offline(now_unix: int) -> Dictionary:
	var elapsed := float(now_unix - state.last_saved_unix) if state.last_saved_unix > 0 else 0.0
	return apply_offline_seconds(elapsed)


## Arrière-plan d'une campagne : la colonie avance en pilote automatique (sans événements),
## et s'arrête en veille sécurisée si une réserve vitale devient trop basse.
func run_autopilot(sols: float) -> String:
	var low := _vital_low()
	if not low.is_empty():
		return low
	var start := state.sol
	_autopilot = true
	var simulated := 0.0
	while simulated < sols - 1e-9:
		var ds := minf(AUTOPILOT_STEP, sols - simulated)
		_step(ds)
		simulated += ds
		low = _vital_low()
		if not low.is_empty():
			break
	_autopilot = false
	_shift_schedule(state.sol - start)
	return low


## Réserve vitale sous un quart de sol de consommation (veille sécurisée), ou "".
func vital_low() -> String:
	return _vital_low()


func _vital_low() -> String:
	var needs := colonist_needs()
	for r in ColonyContent.VITAL:
		if state.colonists.size() > 0 and state.amount(r) <= needs[r] * state.colonists.size() * 0.25:
			return r
	return ""


## Aucun événement en pilote automatique : les échéances se décalent d'autant.
func _shift_schedule(shift: float) -> void:
	if shift <= 0.0:
		return
	state.next_storm += shift
	state.next_resupply += shift
	state.next_dust_devil += shift
	if state.next_flare < 1e8:
		state.next_flare += shift
	if state.storm_until > 0.0:
		state.storm_until += shift
	if state.flare_until > 0.0:
		state.flare_until += shift
	if state.next_meteor < 1e8:
		state.next_meteor += shift
	if state.aurora_until > 0.0:
		state.aurora_until += shift
	if state.next_world_event < 1e8:
		state.next_world_event += shift
	if state.next_dilemma < 1e8:
		state.next_dilemma += shift
	if not state.dilemma.is_empty():
		state.dilemma.until = float(state.dilemma.until) + shift
	state.next_challenge += shift
	if not state.challenge.is_empty():
		state.challenge.until = float(state.challenge.until) + shift


# ---------- Campagne : astroport, cargaisons ----------

func has_spaceport() -> bool:
	return _has_connected("spaceport")


func withdraw(resource: String, amount: float) -> void:
	_add(resource, -amount)
	changed.emit()


## Retire `count` colons (les derniers arrivés) pour un vol ; renvoie leurs fiches.
func release_colonists(count: int) -> Array:
	var crew := []
	for k in mini(count, state.colonists.size()):
		crew.append(state.colonists.pop_back())
	changed.emit()
	return crew


## Arrivée d'une cargaison : ressources (dans la limite des réserves) et colons.
## Décharge une cargaison. Retourne ce qui a été perdu faute de stockage ({ ressource: quantité }).
func receive(cargo: Dictionary, crew: Array) -> Dictionary:
	var lost := {}
	for r: String in cargo:
		var before := state.amount(r)
		_add(r, cargo[r])
		var waste: float = cargo[r] - (state.amount(r) - before)
		if waste > 0.5:
			lost[r] = waste
	for colonist: Dictionary in crew:
		state.colonists.append(colonist)
		colonist_arrived.emit(colonist.name)
	changed.emit()
	return lost


## Nouvelle colonie fondée par un vaisseau : son équipage, sa cargaison, et pas de ravitaillements
## de matériaux depuis la Terre (le réseau de colonies s'en charge).
func setup_outpost(crew: Array, cargo: Dictionary) -> void:
	state.colonists.clear()
	for colonist: Dictionary in crew:
		state.colonists.append(colonist)
	state.resources[ColonyContent.MATERIALS] = cargo.get(ColonyContent.MATERIALS, 0.0)
	for r in [ColonyContent.OXYGEN, ColonyContent.WATER, ColonyContent.FOOD, ColonyContent.ENERGY]:
		state.resources[r] = capacity(r)
	state.resupply_count = RESUPPLY_LIMIT
	state.recruits_sent = ColonyContent.RECRUITS.size() + ColonyContent.RECRUITS_ERA4.size()
	state.tutorial_done = true
	state.next_storm += state.sol
	state.next_resupply += state.sol
	state.next_dust_devil += state.sol
	if not planet().storms:
		state.next_storm = state.sol + 1e6
	if planet().starter_reactor:
		var spot := _spot_beside_lander(Vector2i(2, 2))
		if spot.x >= 0:
			state.buildings.append({ "id": "reactor", "x": spot.x, "y": spot.y, "level": 1 })
			_rebuild()
	# Europe : l'équipage arrive avec un habitat enterré (les radiations ne laissent pas le choix).
	if planet().get("starter_bunker", false):
		var spot := _spot_beside_lander(Vector2i(2, 2))
		if spot.x >= 0:
			state.buildings.append({ "id": "bunker", "x": spot.x, "y": spot.y, "level": 1 })
			_rebuild()
	if planet().get("radiation", false):
		unlock_card("europa_radiation")
	changed.emit()


## Case libre pour une emprise collée à l'atterrisseur (ou Vector2i(-1, -1)).
func _spot_beside_lander(size: Vector2i) -> Vector2i:
	var lander := map.lander_cell
	for offset in [Vector2i(2, 0), Vector2i(-size.x, 0), Vector2i(0, 2), Vector2i(0, -size.y), Vector2i(2, -1), Vector2i(-size.x, 1)]:
		var cell: Vector2i = lander + offset
		var free := true
		for c in _footprint(cell, size):
			if not map.in_bounds(c) or not map.is_buildable(c) or _occupied.has(c):
				free = false
		if free:
			return cell
	return Vector2i(-1, -1)


func apply_offline_seconds(elapsed: float) -> Dictionary:
	var report := { "elapsed": maxf(0.0, elapsed), "sols": 0.0, "standby": "", "gains": {} }
	var sols := clampf(elapsed, 0.0, OFFLINE_CAP_SECONDS) / OFFLINE_SECONDS_PER_SOL
	if sols < 0.01:
		return report
	var before := state.resources.duplicate()
	var research_before := state.research_done.duplicate()
	var objectives_before := state.objectives_done.duplicate()
	var start := state.sol
	_autopilot = true
	var simulated := 0.0
	while simulated < sols:
		var ds := minf(AUTOPILOT_STEP, sols - simulated)
		_step(ds)
		simulated += ds
		report.standby = _vital_low()
		if not report.standby.is_empty():
			break
	_autopilot = false
	# Aucun événement pendant l'absence : on décale les échéances.
	var shift := state.sol - start
	_shift_schedule(shift)
	report.sols = shift
	for r in ColonyContent.RESOURCES:
		report.gains[r] = state.amount(r) - before.get(r, 0.0)
	# Ce qui s'est passé pendant l'absence : recherches et objectifs terminés, réserves pleines
	# (la production en trop a été perdue).
	report.research = state.research_done.filter(func(id: String) -> bool: return not research_before.has(id))
	report.objectives = state.objectives_done.filter(func(id: String) -> bool: return not objectives_before.has(id))
	report.full = []
	for r in ColonyContent.RESOURCES:
		var cap := capacity(r)
		if r != ColonyContent.DATA and cap > 0.0 and not is_inf(cap) and state.amount(r) >= cap * 0.99 and report.gains[r] >= 0.0:
			report.full.append(r)
	changed.emit()
	return report


# ---------- Interne ----------

func _add(resource: String, value: float) -> void:
	state.resources[resource] = clampf(state.amount(resource) + value, 0.0, capacity(resource))


func _clamp_to_capacity() -> void:
	for r in ColonyContent.RESOURCES:
		state.resources[r] = minf(state.amount(r), capacity(r))


func _has_connected(def_id: String) -> bool:
	for i in state.buildings.size():
		if _connected[i] and state.buildings[i].id == def_id:
			return true
	return false


## Toutes les sorties d'un module sont à pleine capacité (inutile de le faire tourner).
## `memo` : réponses déjà calculées pendant ce pas, par ressource.
func _outputs_full(def: Defs.Building, memo := {}) -> bool:
	if def.outputs.is_empty():
		return false
	for r: String in def.outputs:
		if not memo.has(r):
			memo[r] = state.amount(r) >= capacity(r) - incoming.get(r, 0.0) - 0.01
		if not memo[r]:
			return false
	return true


func _scarcest_input(def: Defs.Building) -> String:
	var worst := ""
	var lowest := INF
	for r: String in def.inputs:
		var ratio := state.amount(r) / maxf(def.inputs[r], 0.001)
		if ratio < lowest:
			lowest = ratio
			worst = r
	return worst


static func _footprint(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			cells.append(cell + Vector2i(x, y))
	return cells


## Recalcule l'occupation des cases et les raccordements (parcours depuis l'atterrisseur).
func _rebuild() -> void:
	_occupied.clear()
	var n := state.buildings.size()
	for i in n:
		for c in _footprint(cell_of(i), def_of(i).size):
			_occupied[c] = i
	_connected.resize(n)
	_connected.fill(false)
	_efficiency.resize(n)
	_idle.resize(n)
	_idle.fill(false)
	var old := _efficiency_avg.size()
	_efficiency_avg.resize(n)
	for i in range(old, n):
		# Un dôme qu'on vient de poser est vide d'air ; au chargement, il retrouve son air sauvegardé.
		var dome := def_of(i).inputs.has(ColonyContent.NITROGEN)
		_efficiency_avg[i] = float(state.buildings[i].get("air", 0.0 if old > 0 else 1.0)) if dome else 1.0
	_invalidate_rates()
	# Synergies : chaque module, une fois par type de synergie, si un voisin direct convient.
	_synergies.resize(n)
	for i in n:
		var active: Array = []
		var neighbors := _neighbors_of(cell_of(i), def_of(i).size)
		for synergy: Dictionary in ColonyContent.SYNERGIES:
			if synergy.building != state.buildings[i].id:
				continue
			for j: int in neighbors:
				if state.buildings[j].id == synergy.neighbor:
					active.append(synergy)
					break
		_synergies[i] = active
	_factor_cache.clear()
	_capacity_cache.clear()
	_autonomy_flows = {}
	_solar.clear()
	_breakable.clear()
	if n == 0:
		return
	var queue: Array[int] = [0]
	_connected[0] = true
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for c in _footprint(cell_of(i), def_of(i).size):
			for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other: int = _occupied.get(c + step, -1)
				if other >= 0 and not _connected[other]:
					_connected[other] = true
					queue.append(other)
	for i in n:
		if def_of(i).solar:
			_solar.append(i)
		if state.buildings[i].id in ColonyContent.BREAKABLE:
			_breakable.append(i)
