# Ares Colony — conception technique

Tycoon de colonie martienne en gestion active, pour ados et adultes curieux. Godot 4.5+
(testé avec 4.7.2), GDScript, mobile en portrait (base 720×1280, renderer Mobile).
Vision et choix de conception : [docs/CONCEPT_MARS.md](docs/CONCEPT_MARS.md).

État : **jeu complet en démo** : quatre ères sur Mars (Survie, Autonomie, Expansion, Interplanétaire),
deux régions martiennes (Jezero, Arcadia), avant-postes sur Cérès et Titan, français et anglais.
Reste avant publication : fiche Google Play, signature, politique de confidentialité.

## Lancer

- Ouvrir le dossier dans Godot, puis F5. Au premier lancement :
  `godot --headless --path . --import` pour enregistrer les `class_name`.
- Tests (simulation, sauvegarde, équilibrage par un joueur simulé) :
  `godot --headless --path . -s tests/run_tests.gd` (code de sortie 0 si tout passe).
- Étude d'équilibrage (joueurs fictifs « expert », « moyen » et « occasionnel », qui jouent par séances de
  quelques minutes avec des absences hors ligne) :
  `godot --headless --path . -s tools/average_player.gd -- --players=6 --days=30` (rapport dans `build/`).
  Repères : le joueur moyen finit Mars seule en 2 jours et la campagne en 11 à 28 jours (environ 6 h de jeu).
  Deux règles en viennent : une cargaison part même si l'arrivée est pleine (surplus perdu, mais compté
  comme exporté), et une colonie retrouvée en veille attend le joueur en pause.
- Grands chantiers (recherche « Grands chantiers », ère 4) : un module 3 × 3 unique par monde, cher, à améliorer
  deux fois, avec sa fiche et un objectif (`<monde>_wonder`) — Grande antenne (Mars), Catapulte électromagnétique
  (Cérès), Base du sous-marin (Titan), Grand radar à glace (Europe), Institut d'astrobiologie (Encelade).
  Ils donnent un emploi aux matériaux de fin de partie (1 500 à 1 800 par monde). Champ `planet` de `Defs.Building`.
- Récit (`core/story.gd`) : une Terre à bout de souffle finance une dernière mission ; il s'agit de prouver qu'on
  peut vivre ailleurs (pas de « sauver l'humanité » : la Terre ravitaille, et le retour reste possible).
  Introduction en quatre plans 3D (`StoryIntro`, qu'on peut passer), puis quatorze messages de Claire, directrice
  de vol, dus selon l'état de la campagne (premier oxygène, dernier cargo, ères, mondes fondés, adieu final) et
  montrés un par un quand l'écran est libre. `Campaign.story_seen` retient ce qui a été vu ; une sauvegarde
  d'avant le récit ne rattrape pas le passé. Capture : scénario `recit`.
- Améliorations visibles : chaque niveau change le modèle du module (`ModelBuilder.building(id, level)`, ajouts
  dans `_upgrade`), en rapport avec le nom de l'amélioration (second étage, cuve de plus, parabole agrandie…).
  Plus de points dorés au-dessus des modules ; le module se regonfle quand on l'améliore. La fenêtre d'un
  module montre sa vignette à son niveau. Capture : scénario `niveaux`.
- Base déserte : sans colon, les machines vitales (celles qui produisent oxygène, eau ou nourriture,
  `ColonyEngine.is_vital`) tournent seules ; les autres s'arrêtent et aucun objectif ne s'accomplit. Les recrues
  arrivent avec deux sols de réserves (`RECRUIT_RESERVE_SOLS`), pour que la base puisse se relever.
- Placement (suite au test simulé de décembre 2026) : les cases possibles sont colorées (vert : raccordé ;
  jaune : glace encore isolée), le fantôme part de la case possible la plus proche (`ColonyEngine.best_cell`),
  un module isolé demande confirmation une fois, et l'alerte « module isolé » mène au module, conduite en main.
  Pendant un placement, ni fiche de découverte ni message de la Terre.
- Raccordement en un geste : `ColonyEngine.link_path` calcule le plus court chemin de conduites entre un module
  isolé et le réseau, `lay_links` le pose d'un coup. Proposé à la pose d'un module isolé (« Poser et relier »),
  dans la fiche d'un module non raccordé et par l'alerte « module isolé ». Le guide attend la fin de la recherche
  de la glace (étape `wait_ice`) avant de demander l'extracteur.
- Captures d'écran (avec fenêtre) :
  `godot --path . --resolution 720x1400 -s tests/capture.gd -- --save=capture --out=<dossier> --scenario=<nom>`
  avec `menu`, `debut`, `milieu`, `synergies`, `fiches`, `ameliorations`, `entretien`, `ere2`, `ere3`,
  `biodome`, `rover`, `arcadia`, `reseau`, `ceres`, `titan`, `splash` ou `interaction` (touchers simulés),
  et `--lang=en` pour l'anglais.
- Contrôle du menu : `godot --headless --path . -s tests/ui_menu_check.gd` (sauvegardes dans
  `user://ui_check`, jamais celles du joueur).
- Icônes : `python tools/make_icons.py` ; sons : `python tools/make_sounds.py` (aucune dépendance).
- Android : preset « Android » (arm64, sans vibrations) dans `export_presets.cfg`.
- Intégration continue (`.github/workflows/ci.yml`, à chaque envoi sur GitHub) : tests de simulation,
  contrôle du menu, traductions (`tools/i18n_check.py` échoue s'il manque un texte), puis APK de
  débogage téléchargeable dans l'onglet Actions.

## Comment on joue

- **Construire** : choisir un module, toucher le sol pour placer le fantôme (vert : valide et
  raccordé ; jaune : isolé ; rouge : impossible), « Construire ici ». Une pose à la fois : le
  placement se ferme après un module, et ne continue que pour les conduites. À court de matériaux,
  l'onglet dit d'où ils viendront (prochain cargo, recyclage) et chaque bouton grisé dit ce qui manque.
- **Rechercher** : une recherche à la fois ; « Ensuite » ajoute les suivantes à une file numérotée
  (une recherche peut y suivre son préalable). Chacune démarre seule et n'est payée qu'à ce moment ;
  « Retirer » l'enlève, avec celles qui en dépendaient.
- **Raccorder** : un module ne fonctionne que s'il touche, de proche en proche, l'atterrisseur.
  Les conduites (4 matériaux) servent à aller loin, par exemple jusqu'à la glace.
- **Équilibrer** : sept ressources (énergie, oxygène, eau, nourriture, matériaux, données, méthane),
  bilan moyen par sol affiché en haut. Toucher une ressource explique d'où elle vient ; la fiche d'un
  module et le détail d'une ressource utilisent les mêmes débits que le bandeau
  (`ColonyEngine.building_flows`) : soleil moyen, poussière, synergies, améliorations, pannes.
- **Rechercher** : les données (atterrisseur + colons) financent 18 recherches réparties sur quatre ères ;
  chacune débloque une fiche de découverte sourcée (quiz facultatif).
- **Optimiser** : synergies entre modules voisins, améliorations (niveaux 2 et 3), note de colonie.
- **Entretenir** : poussière sur les panneaux, pannes à réparer, expéditions en rover.
- **Survivre** : nuits sans soleil (batteries), tempêtes annoncées un sol à l'avance (20 % de
  lumière), ravitaillements de la Terre tous les 8 sols (matériaux, nourriture qui diminue,
  recrues s'il y a de la place).
- **Temps** : pause, ×1, ×2, ×4. Un sol dure 60 s à ×1.
- **Décider** : de temps en temps, une situation à deux issues (tempête : replier les panneaux ou
  tenir ; heures supplémentaires ; moisissure dans la serre…). Sans réponse à temps, le choix le
  plus prudent s'applique.
- **Défis** : après le guide, un petit défi facultatif à la fois (réserve pleine, sols sans panne,
  fiches à lire…), avec un délai et une récompense ; affiché dans l'onglet Colonie.
- **Colons** : chacun a un prénom et un métier ; ils commentent la vie de la colonie dans le
  bandeau, et toucher un astronaute affiche sa fiche.
- **Photo** : le bouton appareil photo masque l'interface ; on tourne autour de la colonie, le ciel
  du monde apparaît (Jupiter, Saturne, la Terre, les étoiles), et la photo va dans Images › Ares Colony.

## Architecture

```
AresColony/
├── core/                  logique pure : RefCounted, aucun nœud, aucun accès disque
│   ├── definitions.gd     types : module, recherche, fiche, objectif
│   ├── colony_content.gd  contenu de l'ère 1 (modules, recherches, fiches sourcées, objectifs, équipage, humour)
│   ├── colony_map.gd      grille 24×24 du cratère (plaines, rochers, rebord, glace)
│   ├── colony_state.gd    état sauvegardable, lecture tolérante
│   ├── colony_engine.gd   simulation : flux, jour/nuit, raccordements, recherche, colons, événements, hors-ligne
│   ├── save_service.gd, save_storage.gd, number_formatter.gd   (repris de Seabed Tycoon)
├── game/                  pont avec Godot : GameManager (boucle, sauvegarde, cycle de vie), AudioManager, fichiers
├── world/                 monde 3D : terrain, modules, ciel, tempêtes, astronautes, placement, caméra, vignettes
├── ui/                    interface : thème, bandeau des ressources, panneau à onglets, pages, fenêtres
├── art/                   icônes (SVG) et sons (WAV) générés
├── tools/                 générateurs d'icônes et de sons
├── tests/                 run_tests.gd, colony_bot.gd (joueur simulé), capture.gd
└── docs/                  concept
```

Règles de séparation (comme Seabed Tycoon) : `core/` ne connaît ni nœud ni disque ; `world/`
et `ui/` lisent `GameManager.engine` et n'inventent aucune règle ; seul `game/` connaît le cycle
de vie de l'application.

## Simulation (ColonyEngine)

- Pas de 0,02 sol. À chaque pas : production des modules sans entrée (panneaux) ; pour chaque
  ressource demandée, part satisfaisable = (réserve + production passive) / demande ; chaque module
  tourne au minimum des parts de ses entrées ; les colons consomment ; stocks bornés par les capacités.
- Soleil : `max(0, cos(2π(heure − midi))) · π` (moyenne 1 par sol), ×0,2 en tempête, ×1,25 avec
  la recherche « Nettoyage des panneaux ».
- Santé : un manque d'oxygène vide les réserves de secours en environ un sol, puis le colon est
  évacué (jamais de mort). La cause et la parade sont expliquées.
- Synergies (`ColonyContent.SYNERGIES`) : un module qui touche directement un voisin du bon type
  gagne un multiplicateur sur ses entrées ou sorties (une fois par type de synergie). Calculées dans
  `_rebuild()` ; `preview_synergies()` alimente l'aperçu au placement ; jonctions dorées dans le monde.
- Améliorations (`ColonyContent.UPGRADES`) : deux niveaux par module, chacun une vraie technologie ;
  coût = 0,8 puis 1,2 × le prix du module en matériaux, et 15 puis 30 données.
- Note d'efficacité (`colony_rating()`) sur 100 : fonctionnement 40 (rendement lissé des modules
  consommateurs), raccordement 10, synergies 25, améliorations 25. A ≥ 85, B ≥ 70, C ≥ 55, D ≥ 40.
- Difficulté : poussière sur les panneaux (1,5 %/sol, 6 %/sol en tempête, jusqu'à −70 % ; tourbillons
  qui en nettoient quelques-uns tous les 5 à 9 sols ; sortie de nettoyage = 0,3 kg d'O₂ par panneau) ;
  pannes des machines (2 % par machine et par sol dès le sol 6, réparation = 30 % du prix, jamais
  en pilote automatique) ; chaque colon consomme 0,5 kWh/sol ; six ravitaillements avec matériaux,
  ensuite seulement des volontaires : le four à régolithe (recherche « Frittage du régolithe »)
  fabrique les matériaux. Les tests coupent poussière et pannes (`dust_rate`, `breakdown_rate`).
- Ère 2 « Expansion » (dès que l'ère 1 est accomplie) : méthane (7ᵉ ressource), réacteur Sabatier
  (4,5 kg d'eau → 2 kg de CH₄ + 8 kg d'O₂, proportions réelles 36:16:64), réservoirs, garage et
  expéditions (20 kg de méthane, 2 sols, 4 sites réels autour de Jezero puis des prospections),
  véhicule de retour (Mars Direct) à remplir de 200 kg de méthane. Joueur simulé : ère 2 vers le sol 120.
- Ère 3 « Racines » : éruptions solaires (préavis 0,5 sol, durée 0,3 sol, tous les 10 à 16 sols) ;
  les colons au-delà des places d'abri (habitats enterrés, 4 places) perdent 1 de santé par sol.
  Réacteur à fission (60 kWh/sol constants), serre géante (sol vivant). Fin : 20 colons, tous abrités,
  note A. Joueur simulé : ère 3 vers le sol 150.
- Choix exclusifs (`Research.rival`) : un par ère, des recherches à effet seul (jamais un module,
  pour ne bloquer aucun objectif). Lancer l'une écarte l'autre pour toute la partie, dans toutes les
  colonies (`network_research` : un choix en cours ailleurs compte déjà) ; confirmation avant.
  Ère 2 : batteries à électrolyte solide (+50 % de stockage) ou panneaux renforcés (tempêtes ×1,6,
  poussière ×0,5). Ère 3 : recyclage intégral (eau des colons ×0,5) ou forage profond (extracteurs
  +50 %). Ère 4 : impression 3D au régolithe (four +40 %) ou maintenance prédictive (pannes −60 %).
  Le joueur simulé prend batteries, recyclage et maintenance.
- Météorites (Mars et Cérès, dès l'ère 2 ; pas sur Titan, protégée par son atmosphère épaisse) :
  tous les 25 à 45 sols, une machine raccordée tombe en panne et 15 matériaux d'éclats sont
  récupérés ; fiche « impacts » (InSight, décembre 2021). Coupées avec `breakdown_rate = 0`.
- Aurores (Mars seulement, sans champ magnétique global) : à la fin de chaque éruption solaire,
  une aurore verte d'un sol (+15 données, lueur dans le ciel de nuit) ; fiche « aurora »
  (Perseverance, mars 2024).
- Événements propres à chaque monde (`WORLD_EVENTS`, tous les 30 à 50 sols, dès l'ère 2 sur Mars,
  sans dégâts, coupés avec `breakdown_rate = 0`) : séisme martien (+20 données ; InSight, magnitude 5
  en 2022), vapeur d'eau de Cérès (+20 eau, +10 données ; Herschel 2014), averse de méthane sur
  Titan (+25 méthane, +10 données ; Cassini 2010), geyser d'Europe (+15 eau, +25 données ;
  Hubble 2016, hypothèse). Un second événement par monde, tiré au hasard avec le premier :
  éclipse de Phobos (+20 données ; Perseverance 2022), givre du cratère Juling (+15 eau, +15 données ;
  Dawn 2016), dune de Titan (+20 matériaux, +10 données ; Cassini), sel d'Europe (+15 matériaux,
  +20 données ; Hubble 2019), anneau E d'Encelade (+15 eau, +20 données). Chacun débloque sa fiche
  et s'accompagne d'un nuage dans la scène. Le signal `world_event` porte l'identifiant de
  l'événement ; `ColonyContent.world_event(id)` le retrouve.
- Sons : tous synthétisés par `tools/make_sounds.py` (aucun enregistrement). Chaque événement
  naturel (`WORLD_EVENTS[...].sound`) et chaque danger a le sien : séisme, éclipse, geyser, pluie,
  givre, dune, aurore, tempête, éruption, météorite, panne, décision. Récompenses et actions aussi :
  objectif, ère, fiche, quiz (bon, mauvais), recherche, défi, réparation, nettoyage, rover (départ,
  retour), fusée, arrivée de colons. Trois ambiances en boucle (`AudioManager.AMBIENCES`) : vent de
  Mars, vent de Titan, ronron de la base sur les mondes sans air. Les téléphones ne rendent presque
  rien sous 250 Hz : garder l'essentiel de chaque son au-dessus.
- Musique : quatre morceaux enregistrés (`AudioManager.MUSIC`, `art/audio/music_*.mp3`), enchaînés
  dans un ordre tiré au hasard, sans redite immédiate, avec 3 s de silence entre deux. Chacun pèse
  environ 4 Mo dans l'APK.
- Nouvelles : une annonce plus longue que la ligne défile jusqu'à sa fin après une pause
  (`NewsTicker.SCROLL_PAUSE`, `SCROLL_SPEED`) ; avant, la fin (les gains) était coupée.
  `Tr.t` rend insécable l'espace des milliers (« 2 000 W » ne se coupe plus en fin de ligne).
- Fiches : chacune a un chiffre clé, une illustration et un quiz à trois choix, tirés uniquement de
  son texte sourcé. Déblocage = écran plein « Nouvelle découverte » ; première lecture +5 données,
  bonne réponse au quiz +10 (une seule tentative).
- Hors-ligne (pilote automatique) : un sol toutes les 20 minutes d'absence, 8 h au plus, sans
  événement ni perte de santé ; veille sécurisée dès qu'une ressource vitale descend sous un quart
  de sol de consommation. Les échéances (tempêtes, ravitaillements) sont décalées d'autant.
  Sans événement à suivre, le pilote automatique avance par pas de 0,1 sol (`AUTOPILOT_STEP`, cinq
  fois `STEP`) : 8 h d'absence avec cinq colonies se rattrapent en ~0,7 s sur PC (7,7 s avant).
- Air des grands dômes : le rendement moyen d'un dôme est gardé dans la sauvegarde (`air`) ; un
  dôme vide le reste après un rechargement. À la démolition, le rendement moyen suit son module.
- Décisions (`ColonyContent.DILEMMAS`) : la première vers les sols 8 à 12, puis tous les 10 à 18
  sols, 2 sols pour répondre (`DILEMMA_*`). Un choix a un coût (`cost`, à payer), un gain ou une
  perte (`gain`), un effet sur la santé (`health`, jamais d'évacuation), un risque (`risk`), ou
  replie les panneaux (`shelter`). Sans réponse, `default_choice()` : le plus prudent, ou l'autre
  s'il n'est pas payable. La tempête a sa décision, posée au moment de l'alerte : panneaux repliés,
  plus de lumière (`_storm_factor` à 0) mais ni poussière ni panne jusqu'à la fin de la tempête.
  Comme les pannes, coupées quand `breakdown_rate` vaut 0 (tests d'équilibrage).
- Défis (`ColonyContent.CHALLENGES`) : un à la fois après le guide, 1 sol de pause entre deux ;
  la valeur de départ est notée (`challenge.start`), l'avancement se lit dans `challenge_progress()`.
  Délai dépassé : un autre défi, sans pénalité. Coupés aussi quand `breakdown_rate` vaut 0.
- Retour d'absence : le rapport du pilote automatique liste aussi les recherches et objectifs
  terminés et les réserves pleines (surplus perdu) ; l'écran ajoute le conseil le plus utile.

## Équilibrage mesuré (joueur simulé, tests/run_tests.gd)

Mesures d'octobre 2026 (Jezero, `_simulate_campaign`) :

| Objectif | Sol atteint |
|---|---|
| Premier souffle (premier oxygène) | 0,8 |
| Source vitale (extracteur de glace) | 3,1 |
| Main verte (serre) | 8,3 |
| Équipage complet (8 colons) | 40 |
| Ingénierie fine (4 synergies actives) | 42,8 |
| Nuits sereines (150 kWh de stockage) | 43,8 |
| Colonie modèle (note B, 12 modules) | 44,8 |
| Autonomie (10 sols sans déficit réel, 8 colons) | 50,2 |
| Carburant martien (ère 2) | 61,3 |
| Ville (ère 2) | 64 |
| Explorateurs (3 expéditions) | 85,6 |
| Retour assuré (véhicule de retour) | 120,5 |
| Abri, Nucléaire, Jardin (ère 3) | 138,5 à 145,3 |
| Enracinés (fin de l'ère 3) | 145,3 |
| Porte des étoiles (astroport) | 156 |
| Deuxième foyer, Cérès (fondation) | 251 |
| Aux confins (Titan fondé), première livraison | 327 à 328 |
| Capitale martienne (30 colons, un grand dôme pressurisé) | 404 |
| Mine de la ceinture (Cérès exporte 200 matériaux) | 410 |
| Station-service de Saturne (Titan exporte 200 kg de méthane) | 442 |
| Lune de glace (Europe fondée, après la Capitale) | 449 |
| Europe : sonde cryobot, 8 colons abrités, lac de Thera Macula | 531 à 643 |
| Les geysers de Saturne (Encelade fondée, après Europe) | 548 |
| Encelade : collecteur de panache, geysers, grains de l'anneau E | 640 à 658 |

L'ère 4 est jouée pour de vrai par le joueur simulé (`ColonyBot.network`) : astroport, fondation de
Cérès puis de Titan, matériaux de Cérès vers les colonies qui ont de la place, méthane de Mars vers
Cérès (qui n'en produit pas), méthane de Titan vers le réseau. Le trajet Mars ⇄ Titan (78 sols) fait
l'essentiel de la durée de l'ère 4. L'astroport a un hangar de 200 matériaux : sans lui, Mars et
Titan, pleines (400, la seule réserve de l'atterrisseur), ne pouvaient plus recevoir les exports de Cérès.

Europe est fondée après la Capitale martienne : ses 4 colons, puis 4 volontaires pour l'objectif
« Sous la banquise », manqueraient à Mars pour en loger 30 (la seconde vague compte 24 recrues).

Encelade, le dernier monde, est fondée une fois Europe lancée ; Mars lui envoie du méthane pour
ses rovers. Ses 4 colons suffisent à ses objectifs.

Avant-postes seuls, sans aucune cargaison de Mars (80 sols, `_simulate_outposts`) : Encelade respire
au sol 0,75 et pose son collecteur de panache vers le sol 38 ; Europe respire
au sol 0,75 et pose sa sonde cryobot vers le sol 48, sans évacuation ; Cérès respire au
sol 1,5 et raffine la saumure au sol 29 ; Titan respire au sol 0,8 et pompe le méthane au sol 16
(générateur à radio-isotopes de l'atterrisseur, +20 kWh/sol, comme Dragonfly ; pompe à 45 matériaux
et 4 kWh/sol) ; aucune évacuation.

Modules d'appoint : entrepôt pressurisé (sans recherche : +80 eau, +60 nourriture, +40 O₂,
+300 matériaux) ; laboratoire (5 kWh → 5 données/sol) ; atelier de recyclage (4 kWh → 2,5 matériaux
/sol, tombe en panne) ; infirmerie (ère 2, 4 kWh/sol : récupération ×3, pertes de santé ×0,67,
`Building.care`) ; générateur à radio-isotopes (ère 2, 70 matériaux, 8 kWh/sol constants, sans
poussière ni panne, comme l'MMRTG de Curiosity). Le joueur simulé les recherche après le véhicule de
retour et les construit en dernier : la campagne est un peu plus rapide (méthane au sol 55 au lieu
de 62, retour au sol 119 au lieu de 121). Construits trop tôt, avant le garage et le Sabatier, ils
la ralentissaient d'une dizaine de sols. Fiches liées : SAM de Curiosity (laboratoire), Refabricator (recyclage), perte
osseuse (infirmerie), MMRTG (générateur).

Ère 4, joueur simulé : une fois l'astroport posé, Mars monte à 6 réacteurs Sabatier et 900 kg de
réservoirs (le réseau vit de son méthane) ; un avant-poste complet, à partir de 300 matériaux,
ajoute laboratoire, infirmerie, générateur à radio-isotopes, puis un entrepôt si les matériaux
débordent. Les cinq mondes sont terminés au sol 588 au lieu de 669 (Capitale 366 au lieu de 404),
sans évacuation. Les tests affichent pour chaque colonie santé, bilans et modules.

Réacteur à fission : 60 kWh/sol jour et nuit, mais 1 matériau/sol d'entretien (moteurs Stirling,
radiateurs). Sans matériaux, il ralentit, et une alerte « Réacteur à l'arrêt » le signale.

Production : un module dont toutes les sorties sont pleines se met en veille et ne consomme rien
(un réacteur ne mange plus de matériaux quand les batteries sont pleines). La place réservée par une
cargaison en route compte comme pleine. Prévisions, bandeau et alertes utilisent les débits réels
(rendement récent des modules) ; le conseiller juge l'énergie sur le bilan réel (`energy_balance`).

Autonomie : 10 sols d'affilée sans déficit ; les tempêtes (plus 2 sols de remise en route) et les
pannes en cours mettent le compteur en pause au lieu de le remettre à zéro, tant qu'aucune réserve
vitale n'est vide. Une panne ne fait pas baisser le rendement moyen d'un module.

Sans évacuation pour un joueur raisonnable. Un joueur qui ne fait rien perd son premier colon au
sol 9,4 : le danger est réel mais laisse le temps d'apprendre. Les tests vérifient ces
fourchettes ; mettre ce tableau à jour après chaque rééquilibrage.

## Campagne : plusieurs colonies

- `Campaign` (core/campaign.gd) : colonies (un `ColonyEngine` chacune), horloge commune, fusées en
  vol, savoir partagé (recherches, fiches, quiz : `sync_knowledge`). Seule la colonie affichée est
  simulée image par image ; les autres en pilote automatique (`run_autopilot`, veille si une réserve
  vitale baisse). Sauvegarde v2 = `Campaign.to_dict()` ; une ancienne sauvegarde devient une campagne.
- Le besoin de Mars en ère 4 : l'azote (8ᵉ ressource). L'air martien n'en a qu'environ 2,6 %, sous
  moins de 1 % de la pression terrestre ; Titan en est faite (≈ 95 %) ; Cérès a des sels d'ammonium.
  La Terre envoie une seconde vague de 24 volontaires (`RECRUITS_ERA4`, Mars, ère 4) ; l'objectif
  « Capitale martienne » demande 30 colons et un grand dôme pressurisé. Grand dôme (recherche « Air à
  l'azote ») : 10 places, 0,8 kg d'azote/sol de fuites, ne loge personne sous 90 % de rendement
  (`is_pressurized`). Compresseur d'azote : 4 kg/sol × part d'azote de l'air (Titan 1, Mars 0,05,
  interdit sur Cérès) ; la raffinerie de saumure de Cérès en donne 1 kg/sol. Un dôme demande donc
  4 compresseurs martiens (240 matériaux, 24 kWh/sol), ou des livraisons de Cérès (19 sols) et
  Titan (78 sols). Joueur simulé : 175 kg importés, Capitale au sol 404.
- Ère 4 « Interplanétaire » (après « Racines ») : astroport, fondation d'une colonie (4 colons,
  150 matériaux, 60 kg de méthane), cargaisons (soute 300 unités, un colon = 10 ; carburant
  20 kg + 0,1 kg par unité). Saut entre deux sites de Mars : 1 sol.
- Europe (région « Thera Macula », lune de Jupiter) : soleil ×0,09, chauffage ×1,75, pas d'air,
  sol de glace partout, décollage ×0,3. Radiations de Jupiter en permanence : un colon hors des abris
  perd 0,6 de santé par sol (`JUPITER_DAMAGE`) ; l'avant-poste arrive avec un réacteur et un habitat
  enterré, et les habitats de surface et grands dômes y sont interdits. Module propre : la sonde
  cryobot (recherche « Forage thermique », 140 matériaux, 20 kWh/sol → 8 données et 4 kg d'eau par
  sol, sur une fracture). Objectifs : oxygène, 8 colons abrités, sonde cryobot, lac de Thera Macula.
  Routes : Mars 37 sols (fenêtre de 5 sols tous les 27), Cérès 48, Titan 120 (tous les 238 sols).
  Fiches sourcées : Juno (glace d'environ 29 km, 2025), radiations (JPL 2018), oxygène (Juno 2024),
  lac de Thera Macula (hypothèse, 2011).
- Encelade (région « Baghdad Sulcus », lune de Saturne, le dernier monde) : soleil ×0,03,
  chauffage ×2, pas d'air, sol de glace partout, décollage ×0,1 (gravité minuscule), pas de
  radiations dangereuses ; l'avant-poste arrive avec un réacteur. Module propre : le collecteur de
  panache (recherche « Chimie des panaches », 150 matériaux, 15 kWh/sol → 6 kg d'eau et 8 données
  par sol, sur une rayure du tigre). Objectifs : oxygène, collecteur, expédition au pied des geysers,
  grains de l'anneau E. Routes : Titan 3 sols (fenêtre de 4 sols tous les 8), Mars 78 (comme Titan),
  Cérès 92, Europe 120. Fiches sourcées : 101 geysers (Cassini 2014), océan global (2015), dihydrogène
  (Science 2017), phosphates (Nature 2023), panache vu par Webb (2023, événement du monde).
- Une nouvelle colonie : savoir partagé, pas de ravitaillement de matériaux depuis la Terre ni de
  volontaires (le réseau s'en charge), calendrier de la colonie de départ, carte propre.
- Cérès (région « Cratère Occator ») : soleil ×0,3, chauffage ×1,5, pas d'air (ni tempêtes ni poussière,
  pas d'électrolyseur de CO₂ ni de Sabatier), décollage ×0,25 en carburant. Route Mars ⇄ Cérès :
  19 sols de trajet, fenêtre de 6 sols tous les 38 sols (1 sol de voyage ≈ 1 mois réel). L'avant-poste
  arrive avec un petit réacteur. Objectifs propres (PLANET_ERAS, `Objective.planet`).
- Titan (région « Rives de Ligeia Mare ») : soleil ×0,01, chauffage ×2, air épais sans CO₂ ni tempêtes,
  sol de glace d'eau (extracteur partout), lacs de méthane (pompe à méthane sur les cases de lac).
  Routes : Mars ⇄ Titan 78 sols (fenêtre tous les 24 sols), Cérès ⇄ Titan 92 sols (tous les 65).
  Décollage ×0,5. Objectifs propres ; objectif martien « Aux confins ».
- Modules propres à un monde : `PLANETS[...].forbidden` (raison affichée), masqués de la liste.
- Recherches : une colonie peut lancer toute recherche de l'ère la plus avancée du réseau
  (`research_era()`, `campaign_era`) ; un avant-poste d'ère 1 peut donc étudier les saumures ou la
  cryogénie sur place. Les guides de Cérès et Titan commencent par ces recherches.
- Cargaisons : refusées si la colonie d'arrivée ne peut pas loger les colons ou stocker la cargaison
  dans sa place libre (stock actuel et fusées déjà en route compris) ; une perte à l'arrivée est
  annoncée. Les exportations comptent au départ, et ce qui est perdu à l'arrivée en est retiré.
  Sur Cérès, le méthane demande un réservoir (étape du guide).
- Guides : chaque colonie garde ses propres guides passés. Cérès : électrolyseur, extracteur, four,
  saumures, réservoir, garage, astroport, première cargaison. Titan : électrolyseur, extracteur, four,
  cryogénie, pompe, garage, expédition, astroport, première cargaison.
- Colonies en arrière-plan : pas d'événements, mais les rovers rentrent quand même.
- Sauvegarde : une campagne illisible est mise de côté et signalée (`CORRUPTED`) ; modules, régions,
  recherches et cargaisons inconnus d'une autre version sont écartés au chargement ; niveaux bornés,
  atterrisseur toujours en tête (reposé s'il manque). Un JSON valide sans partie dedans (`{}`, liste de
  colonies vide, colonie sans sol, ressources, modules ou colons) compte comme illisible : la copie
  de secours prend le relais (`SaveService.is_campaign_data`).
- Savoir partagé : une fiche lue ou un quiz répondu est partagé tout de suite avec le réseau (même en
  pause) ; recherches et fiches débloquées le sont au pas suivant ou au changement de colonie.
- Mémoire : la campagne écoute ses colonies par des méthodes, pas des fonctions anonymes (elles
  formaient des références circulaires : chaque partie fermée restait en mémoire). Le contrôle du
  menu (`tests/ui_menu_check.gd`) vérifie que la partie fermée est libérée, et échoue (code 1) au
  moindre contrôle raté.
- Absence : l'horloge de la campagne avance du temps écoulé, même si la colonie affichée se met en
  veille (les fusées continuent leur route).
- Vue du Système solaire (bouton planète, `SolarView` + `world/solar_system.gd`) : Soleil, Terre et
  les mondes du jeu dans un SubViewport à part (la colonie n'est plus dessinée pendant ce temps).
  Les planètes tournent à leur vraie période en sols de jeu (Mars 22,6, Cérès 55, Jupiter 142,
  Saturne 354 : les périodes synodiques des routes en découlent) ; tailles, distances et lunes ne
  sont pas à l'échelle. Étiquettes de colonies à toucher (fiche, « Y aller »), fusées en vol sur
  leur trajet, routes vertes quand la fenêtre de tir est ouverte. La liste reste derrière « Liste ».
- Fin de campagne : quand une colonie de chacun des cinq mondes a rempli tous ses objectifs
  (`is_complete`), le signal `completed` ouvre un bilan (sols, colonies, colons, cargaisons, fiches,
  quiz), montré une seule fois (`finale_shown`, sauvegardé). La partie continue ensuite.

## Performances

- Le jeu avance d'un tout petit pas à chaque image : tout ce qui est appelé dans `_step` doit être
  léger. Caches : débits nominaux de chaque module, hors soleil et poussière (`_ensure_rates`,
  recalculés quand un module est posé, démoli, amélioré, ou qu'une recherche aboutit),
  multiplicateurs (`rate_factor`), effets des recherches (`effect`), capacités de stockage
  (`capacity`), listes des panneaux et des modules qui peuvent tomber en panne (`_rebuild`).
  Le bilan d'autonomie est recalculé à chaque pas (le rafraîchir moins souvent retarde l'objectif).
  Mesure : ~1,2 ms par pas sur PC pour 80 modules (3,3 avant les débits en cache).
- Menu : les résumés des emplacements sont gardés en mémoire (`slot_summary`) tant que le fichier
  ne change pas.
- `_simulate_realtime()` (tests) rejoue l'ère 1 image par image à ×4 : mêmes résultats qu'en gros pas.
- Téléphone (Mali-G57) : ~43 images/s en début de partie, ~39 avec 64 modules (limite : le GPU).
- Vie de la colonie (`world/colony_life.gd`) sans surcoût notable : les pièces mobiles (nœuds
  « Rotor… » des modèles, fusionnées à part par `ModelBuilder.bake`) ne bougent que par leur
  transformation ; les lampes (`lamp.gdshader`) lisent un paramètre d'instance `lit` mis à jour
  seulement s'il change ; les flaques de lumière forment une seule MultiMesh ; vapeur et fumée sont
  deux émetteurs à points pour toute la colonie. Le cache des modèles garde des maillages, pas des
  nœuds (sinon fuite à la sortie). Partie de 65 modules : ~183 000 primitives, 419 appels de dessin.
- Le ciel du mode photo (`world/world_scenery.gd`) n'est visible qu'en mode photo.
- Graphismes à trois niveaux (`ColonyWorld.apply_quality`) : 0 fluides (sans ombres, brume ni
  FXAA, shaders `*_lite` à lumière aux sommets, 3D à 0,42, 30 images/s au plus), 1 équilibrés
  (3D à 0,55), 2 très beaux (3D à 0,8, halo, ombres à 2 cascades). En automatique, le jeu mesure
  sa fluidité par tranches de 8 s : il descend sous 24 images/s, monte à 52 et plus, sans revenir
  vers un niveau qu'il a dû quitter (`GameManager.graphics_level` / `graphics_ceiling`, retenus).
- Mesures sur Mali-G57 MC2 (téléphone modeste) : une 3D vide coûte déjà ~14 ms au GPU, et le
  téléphone ralentit en chauffant (26 → 18 images/s en une minute au même réglage). Diagnostic :
  version de développement + fichier `user://bench` (`adb shell run-as <paquet> touch files/bench`)
  → `world/render_bench.gd` essaie des réglages 8 s chacun et écrit `user://bench.log`.
- Moteur de rendu : en graphismes fluides, le téléphone passe au moteur OpenGL (Compatibility),
  ~30 images/s au lieu de ~25 sur Mali-G57 ; sinon Vulkan (Mobile). `GameManager._sync_renderer`
  écrit ou efface `user://override.cfg` (lu au lancement grâce à
  `application/config/project_settings_override`) : le changement vaut au lancement suivant.
- Pas de paramètre de shader par objet (`instance uniform`) : OpenGL n'en accepte que 256 objets.
  Lampes éteintes et poussière des panneaux passent par des copies de matériaux
  (`ModelBuilder.variant` / `set_surface_param`), la lueur de nuit par le paramètre global
  `night_glow` (project.godot, [shader_globals]).
- Le soleil qui bouge n'éclaire pas le ciel (`SKY_MODE_LIGHT_ONLY`) : un second soleil
  (`_sky_sun`, ciel seulement) est recopié de temps en temps, sinon Godot recalcule la lumière du
  ciel à chaque image.
- Photos : Android ne laisse écrire que dans Téléchargements ou Documents (MediaStore de Godot) ;
  elles vont dans `Download/Ares Colony`, en JPEG (encodé une fois, plus rapide que le PNG).

## Langues

- Le français est la langue source ; `i18n/en.json` associe chaque texte français à l'anglais.
  `Tr.t("…")` traduit un modèle (`Tr.t("Sol %d") % n`) et les noms de contenu insérés ; les
  libellés et boutons se traduisent seuls quand leur texte correspond exactement à une clé.
- Après un ajout de texte : `python tools/i18n_check.py` liste ce qui manque dans `en.json`.
  Les textes identiques dans les deux langues (noms propres, sources, unités) vont dans
  `i18n/same.txt`.
- La langue suit celle du téléphone, puis le réglage « Langue / Language ».

## Pièges

- Une lambda GDScript capture la *valeur* d'une variable à sa création : une fenêtre ouverte après
  la création de ses boutons se partage via un tableau (`var holder: Array[Modal] = []`).
- Les pages se rafraîchissent 10 fois par seconde : rien n'y est refait si l'état n'a pas changé
  (`Page.unchanged`), et les couleurs passent par `UiFx.font_color`. Redéfinir une couleur ou
  réordonner des lignes à chaque fois faisait tomber le Mali à 14 images/s sur l'onglet Recherche.
- Les repères de jeu dorés (niveaux, synergies) sont dans le groupe `info_marker`, caché en mode
  photo : de près, ils flottaient comme des losanges lumineux.
- `build/` (captures de débogage) est exclu de l'export Android : sinon l'APK passe de 34 à 123 Mo.
- `trait` est un mot réservé de GDScript (ne pas l'utiliser comme nom de variable).
- `is_connected` est une méthode native de `Object` : d'où `is_linked`.
- Un script lancé par `-s` ne doit pas typer une classe qui utilise un autoload (`GameManager`).
- Sauter dans le temps en test déclenche les ravitaillements en retard : utiliser `_calm_engine()`.
- Le contenu (`colony_content.gd`) mêle valeurs réelles (fiches) et valeurs de jeu simplifiées :
  ne citer dans les fiches que des faits sourcés.

## Prochaines étapes

1. Publication Google Play : AAB signé, fiche FR/EN, politique de confidentialité.
2. Sauvegarde dans le cloud entre appareils (Google Play Games, après la publication) ; pour
   l'instant, la sauvegarde automatique d'Android (`user_data_backup/allow`) garde les parties
   dans le compte Google et les rend après une réinstallation ou sur un nouveau téléphone.
