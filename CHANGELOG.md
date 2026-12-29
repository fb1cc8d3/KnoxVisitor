# Journal des versions

Légende des tests en jeu : ✅ vérifié · ❌ problème · ⏳ pas encore testé

## 0.7.5 — 28/12/2026 (le convoi à plusieurs)

### Ce qui change pour les joueurs
- **Un tracteur dételé, reculé trop loin sous la remorque, sautait d'une case ou deux et s'attelait tout seul** quand on revenait
  le voir, portes déverrouillées. Il reste où on l'a laissé.
- **À plusieurs, ranger dans le coffre de la remorque M1000 ou y prendre un objet prenait le même temps pour tout le monde.**
  Comme pour les autres coffres du jeu, *Adroit* divise maintenant ce temps par deux ; *Maladroit* et des gants gênants le
  doublent.
- **Le personnage se tourne vers la remorque** pendant qu'il y range ou y prend quelque chose. Il restait tourné comme il était.
- **À la manette, la fenêtre du butin s'ouvrait sur le coffre du convoi sans répondre aux boutons.** Elle répond maintenant tout de suite.
- **Avec une mauvaise connexion, le treuil arrêté aussitôt lancé pouvait tourner vingt secondes sans personne**, en attirant
  les zombies. Il s'arrête.
- **Le treuil finissait sa traction moteur arrêté**, après une panne d'essence par exemple. Il s'arrête et dit pourquoi.
- **Le véhicule treuillé ne suivait pas son câble** quand celui-ci était un peu de travers : il finissait jusqu'à une case et quart à côté. Il le suit
  maintenant.
- **Un véhicule treuillé de biais passait sur une personne ou un arbre** placé devant l'autre moitié de son pare-chocs, ou contre son
  flanc. Le treuil s'arrête maintenant devant.
- **Un véhicule pouvait être accroché au treuil de deux tracteurs à la fois.** Un seul câble, maintenant.
- **Mod ajouté à une partie en cours : un véhicule du site dont la place était prise par votre voiture ou votre coffre ne venait
  jamais**, avec son butin. Il attend maintenant que la place se libère, comme le convoi.
- **À plusieurs, un zombie tué par deux joueurs en même temps pouvait finir en squelette dans un jeu et en cadavre ordinaire dans
  l'autre** : l'un au Rayon, l'autre à la hache. Tout le monde voit maintenant la même chose, selon l'arme qui l'a tué.
- **Sur un serveur, la Lame du Visiteur frappait comme une poignée éteinte pendant les trois premières secondes** après l'allumage :
  contre un joueur, un animal ou une porte, et contre les zombies si « un coup de lame allumée tue » est décochée.
- **La Lame tenue à une main frappait presque dix fois moins fort que prévu, au hasard**, dans ces mêmes cas. Elle frappe maintenant
  comme le katana du jeu.
- **Sur un serveur où l'armure des zombies peut tout arrêter** (*Défense maximum des armures de zombies* à 100), **un zombie en gilet
  pare-balles touché par le Rayon ou la Lame se relevait aussitôt.** Il meurt.
- **Une balise de détresse créée par un administrateur éteignait pour toujours celle du copilote**, où qu'elle soit. Seule la vraie
  compte maintenant.

### Technique
- Vieux convoi (`S.refitOldConvoy`, qui avance le tracteur d'un convoi d'avant la 0.6.0) : il prenait aussi un convoi neuf dételé dont
  la sellette avait dépassé le pivot d'une case. `S.CONVOY.refitMin` : 2,5 cases ; un vieux convoi en a 4, un convoi neuf 1,84 au
  plus. `refitPlaces` essaie d'autres places si le jeu refuse celle du tracteur neuf, au lieu de le perdre ; jamais vu en jeu,
  seulement au banc hors jeu.
- Rotation des accessoires et de la soucoupe (`E.normRot`, `KV_Props.lua`) : dans le jeu, `-90 % 360` donne -90, pas 270 ; un angle négatif était
  refusé. Le mod n'en donne aucun : seul un autre mod aurait pu le voir.
- Coffre M1000 : l'action du mod remplace, à plusieurs, celle du jeu (`ISInventoryTransferAction`), qui lisait déjà les traits et
  les gants. `CC.duration` fait de même, et `Act:update` tourne le personnage (`KV_ConvoyCargoClient.lua`).
- Manette : `RC.showTrunk` donne la main à la fenêtre (`joypad.focus`, `updateJoypadFocus`), comme `ISOpenVehicleDoor` du jeu.
- Treuil : le jeu garantit qu'une commande arrive, pas que deux commandes arrivent dans l'ordre. « winchDone » lu avant « winchPull »
  laissait une traction sans joueur jusqu'à `TIMEOUT_MS`. Chaque traction a maintenant un numéro.
  `W.whyNotHook` refuse aussi un véhicule déjà tenu par un autre tracteur (`W.holder`) ; `W.whyStopPull` regarde le moteur.
- Obstacles du treuil : `W.leadingPoints` ne rendait que les coins et milieux de côté à moins de 0,3 case du plus avancé ; de biais, un
  seul coin. Elle rend un point toutes les 0,45 case de chaque côté qui avance. Sur un flanc, une case que l'épave touche déjà ne
  compte pas, et un arbre ou une personne compte à sa vraie place (`WC.blocked`) : garée le long d'un arbre, elle part quand même.
- Traction de travers : le repère physique du véhicule est en « float », à 64 000 cases de zéro, où ces nombres avancent par pas de 0,0078 case. À
  60 images par seconde, la petite part de travers de chaque pas était arrondie à zéro. `WC.moveBy` rend ce que l'arrondi a mangé, et le pas
  suivant le reprend. C'est aussi la cause des pas trop longs mesurés le 17/12/2026 (5,77 cases pour 5).
- Véhicules du site : une case prise au premier passage (`KV_sq` = 2) ou un autre véhicule donnent un nouvel essai toutes les
  10 minutes de jeu, au lieu de clore l'unité (`S.runUnit`).
- Rayon : dans le jeu d'un joueur, le coup d'un autre joueur, relayé par le serveur, ne pose ni n'efface plus la marque du rayon ; une
  mort de la main d'un autre se lit à l'arme qu'il tient (`otherPlayer`, `KV_Effect.lua`).
- Lame à plusieurs : le serveur calcule les dégâts avec SA copie de l'arme, et l'allumage n'y change que l'état. Il règle maintenant les
  lames en main quatre fois par seconde (`BS.settleHands`), sauf une lame allumée sans charge. Vu en jeu entre deux joueurs : 0,16 de
  dégâts avant, 17 après.
- Lame à une main : le jeu tire bien plus bas les dégâts d'une arme à deux mains tenue à une main, sauf si son minimum et son maximum
  sont égaux (katana : 8 et 8). `B.STATS.on` passe de 7–10 à 8,5–8,5 : même moyenne à deux mains, environ 6,5 par coup à une main au lieu
  de 0,4 à 6.
- Mort donnée par le serveur (`KV.killArmored`) : le zombie est d'abord retiré au joueur dont le jeu le fait bouger (`setOwner(nil)`,
  `setOwnerPlayer(nil)`). Sinon ce jeu renvoie l'état d'avant, et le zombie revit pour tous en un dixième de seconde.
- Balise : la vraie porte une marque dans ses données (`S.REAL`), posée avec elle. Une balise posée par une version d'avant la reçoit
  quand sa case est chargée (`S.checkGone`).
- Essais hors jeu : `dev/test_coffre.lua` (18 cas, 83 mutations), `dev/test_rampes.lua` (19 cas), `dev/test_treuil.lua` (50 cas,
  78 mutations), `dev/test_balise.lua` (1 450 contrôles), `dev/test_effect.lua` (30 mutations), `dev/test_blade.lua` (17 cas,
  85 mutations) et `dev/test_site.lua` (84 cas ; 60 vieux
  convois garés au hasard, 8 mutations nouvelles).

## 0.7.4 — 28/12/2026 (les sons)

### Ce qui change pour les joueurs
- **Les sons du mod suivent enfin le réglage *Volume des sons* du jeu.** Ils l'ignoraient : à 2 sur 10, ils arrivaient à
  pleine force, et même à 0 on les entendait. C'est un défaut du jeu, qui touche les sons de tous les mods. Ils se taisent
  maintenant à 0, et baissent avec le reste. À 8 sur 10, ils sont donc un peu moins forts qu'avant.
- **La Lame du Visiteur s'allumait et s'éteignait sans bruit** depuis une mise à jour du jeu. Elle siffle de nouveau, y compris
  quand on la range allumée, une seule fois chez vous et chez les joueurs proches.
- **Des petits bruits s'entendaient très loin à pleine force : cellules, visée et refroidissement du Rayon, raté de la Lame, Cœur.**
  Ils portent maintenant à leur distance prévue.
- **À plusieurs, les rampes et le treuil du convoi s'entendaient en double** (en triple à trois, et ainsi de suite). Une seule
  fois chacun, maintenant.
- **Parties commencées avant la 0.6.0** : le tracteur de l'ancien convoi, remplacé par le M1070, reprend le bruit de moteur
  qu'il avait. Il revenait presque trois fois moins bruyant.
- **Le Rayon et la Lame ne faisaient aucun bruit quand on les rangeait à l'étui ou à la ceinture**, ni quand on les en décrochait.
  Ils prennent les bruits des armes du jeu.
- **En chinois, plusieurs phrases disaient le contraire** : la police chinoise du jeu n'a pas le caractère « 没 » (« pas ») et ne
  dessine rien à sa place. « Aucun endroit où accrocher le câble » se lisait « il y a un endroit… ». Ces textes emploient maintenant des mots qu'elle sait écrire.
- **Espagnol** : le convoi vous tutoie comme le reste du mod, et l'option « un coup de Lame tue » est une phrase correcte.

### Technique
- Vieux convoi : `setEngineFeature` réduit le bruit qu'on lui donne (× 0,37037) et `getEngineLoudness` rend le bruit déjà réduit ;
  `giveState` compense (`KV_SiteServer.lua`), et `dev/test_site.lua` imite cette règle.
- Lame : `KV.Blade.playLit` joue le son nommé par l'objet (`getSoundByID`) avec `character:playSound`, qui l'envoie aux joueurs
  proches. En 42.23, le jeu ne joue plus le son `Activate` / `Deactivate` d'une arme : `HandWeapon` a ses propres
  `playActivateSound` et `playDeactivateSound`, qui ne servent que la lampe fixée à l'arme.
  « Déséquiper » éteint la Lame dans le jeu, sans passer par le mod : `KV_BladeClient.lua` joue alors le bruit manquant.
- Convoi : `emitter:playSound` d'un joueur envoie le son aux autres, qui jouent déjà le leur. `playSoundImpl(nom, false, nil)`
  reste dans le jeu de chacun (rampes, treuil, raclement).
- Portée : le jeu affaiblit un son à partir de `distanceMin`, 10 cases d'origine. Un son réglé à 10 cases ou moins (`distanceMax`)
  n'était donc jamais affaibli. `distanceMin = 1` ajouté à 15 sons.
- Volume : `lua/client/KnoxVisitor/KV_Volume.lua`. Le jeu joue un fichier `.wav` dans un groupe à part
  (`FMODManager.channelGroupInGameNonBankSounds`), dont il ne règle jamais le volume. On recopie le réglage dans le volume par son
  du jeu (`GameSound:setUserVolume`), qui ne compte que si `SystemDisabler.setEnableAdvancedSoundOptions(true)`. Le jeu
  remet cette option à faux en quittant la partie : son bouton *Advanced* ne doit pas apparaître dans les options (lu dans le code).
- `AttachSound` et `DetachSound` ajoutés aux deux armes : la barre rapide ne joue rien si l'objet n'en nomme pas.
- Nouvel essai hors jeu `dev/test_volume.lua` : 22 sons, 5 mutations sur 5.
- Essais hors jeu : `dev/test_blade.lua` (83 mutations sur 83, dont le silence des armes et la portée de tous les sons),
  `dev/test_rampes.lua` (118 sur 118) et `dev/test_treuil.lua`, où un émetteur refuse désormais tout son envoyé aux autres.

### Tests en jeu
- 42.23.0, solo, serveur dédié à deux et partie hébergée, sans erreur Lua du mod ; détail dans
  [docs/essais.md](docs/essais.md). Les sons ont été enregistrés et mesurés, joueur par joueur.

## 0.7.3 — 28/12/2026 (le Cœur reste un Cœur, même sans relancer le jeu)

### Ce qui change pour les joueurs
- **Un Cœur du Visiteur ramassé pouvait devenir un générateur rouge**, et il n'y en a qu'un par monde. Il fallait avoir joué
  une partie **sans** Knox Visitor où un générateur avait tourné ou avait été ramassé, puis ouvrir une partie avec le mod sans
  quitter le jeu. En solo seulement : en multijoueur, dédié ou hébergé, le serveur est un programme à part, démarré avec le
  mod. Le Cœur ramassé reste maintenant un Cœur.
- Reste une limite dans ce cas : tant que le jeu n'est pas relancé, les zombies entendent le Cœur à 20 cases au lieu d'une.
  Après avoir ajouté le mod, quittez le jeu et relancez-le.
- **La touche et le volume choisis pour la Lame ne se perdent plus.** Il suffisait d'ouvrir les Options du jeu quand le mod
  n'était pas actif (au menu principal, dans une partie ou sur un serveur sans lui) et de cliquer sur *Accepter* : ils
  revenaient aux valeurs d'origine. C'est un défaut du jeu, qui touche tous les mods ; la Lame garde maintenant sa propre copie.
- **Un Cœur dont le ramassage échouait en route** (erreur d'un autre mod) ne revenait plus si un feu le détruisait ensuite. Il
  revient. Et deux joueurs qui le ramassent au même instant n'en obtiennent qu'un.
- **Journée de jeu longue** (4 heures réelles, ou en temps réel) : on pouvait quitter la caisse K-7 sans le Rayon ni la Lame, et
  les véhicules du site, le pilote et ses affaires apparaissaient jusqu'à une minute après votre arrivée. Ils sont là en
  4 secondes au plus. Rien ne change avec une journée d'une heure et demie ou moins.
- **Zombies en gilet pare-balles, option du jeu *Défense maximum des armures de zombies* à 100** (85 d'origine) :
  le Rayon et la Lame ne les tuaient jamais au torse, même en vingt coups. Un coup tue maintenant aussi ceux-là.
- **« Jusqu'à 3 zombies par coup » de Lame** n'est vrai qu'avec l'option du jeu *Armes multi-coups*, coupée en Apocalypse : sinon c'est
  un seul. Les textes le disent.
- **Monde réglé sans véhicules** (option du jeu *Véhicules* coupée, ou *Taux d'apparition des véhicules* sur *Aucun*) : le site
  posait quand même les siens, huit en taille L. Il n'en pose plus : le camion du convoi y est un décor fixe, avec sa moitié de
  soucoupe ; ni treuil, ni remorque à fouiller. Un site déjà commencé garde ses véhicules.
- **Serveur qui nettoie les objets au sol** (option du jeu *Basculer la liste des objets supprimés en objets conservés*) : la balise
  du copilote et ses affaires disparaissaient un jour de jeu plus tard, et la quête s'arrêtait pour tout le monde. De même pour
  les objets du site posés au sol (jerrycans, bûches, tôles…). Ils restent, comme ce que pose un joueur. Rien ne change sans
  cette option.

### Technique
- `KV_SiteServer.lua` (`S.vehiclesOff`, `S.newConvoyMode`) : le jeu ne lit `EnableVehicles` et `CarSpawnRate` que pour ses
  propres véhicules, pas dans `addVehicleDebug`. Le mode du convoi reste figé au début du site.
- `KV_Core.lua` (`KV.layDown`, `KV.keepOnGround`) : `setIgnoreRemoveSandbox(true)` après `AddWorldInventoryItem`, comme
  `ISDropWorldItemAction` et `ItemSpawner` ; un mod qui pose lui-même un objet au sol n'est pas protégé
  (`ItemRemovalListBlacklistToggle`). Une balise déjà posée est protégée dès que sa case est relue.
- `KV_Core.lua` (`KV.armorStops`, `KV.killArmored`) : à 100, les dégâts du jeu valent 0, la santé descendue à presque rien ne passe
  pas à zéro, et le mod la rendait. Là où le jeu décide (solo, serveur), le mod tue. Un coup ignoré pour une autre raison garde ses dégâts.
- `KV_SiteServer.lua` (`logOnce`) : tant que la place de la caisse K-7 ou d'un véhicule du site est prise, le journal le dit une
  fois par partie, et non plus à chaque nouvel essai (deux lignes par seconde avec un jour d'une minute).
- `IsoGenerator.getGeneratorItemType` lit une liste privée « tuile → objet », faite au premier générateur allumé ou ramassé et
  gardée jusqu'à la fermeture du jeu ; changer de mods depuis le menu recharge le Lua et les scripts, pas cette liste.
- `KV_VisitorCoreServer.lua` (`takeAsCore`) : le temps de `ISTakeGenerator.complete`, `instanceItem` rend un Cœur à la place du
  type que donne cette liste. Rien ne change quand la liste est bonne.
- `KV_VisitorCore.lua` (`Core.isRayGenerator`) : c'est Ray Generator qui reconnaît le sien ; sans lui, sa tuile est celle d'un
  générateur à essence.
- `KV_VisitorCoreServer.lua` (`Core.wrapTakeGenerator`) : la marque « en train d'être pris » est ôtée même après une erreur ; un
  Cœur déjà retiré de sa case ne se prend plus.
- Quand on accepte les Options sans le mod, le jeu (42.23) vide `ModOptions.ini` si aucun mod actif n'a de réglages
  (`MainOptions` ne l'a alors pas lu) ; sinon il y recolle les lignes des mods inactifs sans fin de ligne, et ne sait plus les
  relire. `KV_BladeClient.lua` (`readOptions`, `keepOptions`) garde sa propre copie, `KnoxVisitorBlade_options.ini`, et relit les deux avant le jeu.
- `KV_Core.lua` (`KV.everyMinute`) : à chaque minute de jeu, et au moins toutes les 4 secondes réelles. Une minute de jeu dure
  3,75 s avec une journée de 1 h 30, 10 s avec une journée de 4 h, 60 s en temps réel. Pour le site, la balise, le pilote et les
  tenues ; pas pour la charge de la Lame ni les fumées du Cœur, qui comptent en temps de jeu.
- `dev/test_site.lua` : 82 cas, dont une journée en temps réel, un monde sans véhicules et le nettoyage des objets au sol (8
  mutations de plus) ; `dev/test_balise.lua` : 97 mutations sur 97.
- `dev/test_core.lua` : 22 cas, 101 mutations sur 101 ; `dev/test_reglages.lua` (nouveau) : 7 mutations sur 7.

### Tests en jeu
- ✅ Solo, 28/12/2026, banc de pz-modkit, filmé, avec le témoin en 0.7.2 : [docs/essais.md](docs/essais.md). Touche et volume de la
  Lame : gardés après des Options acceptées dans une partie sans le mod.
- ✅ Serveur dédié et partie hébergée, même jour, filmés : deux joueurs ramassent le même Cœur au même instant, un seul l'obtient ;
  reposé, il reste un Cœur.
- ✅ Journée en temps réel, même jour, filmée : caisse K-7 posée 1 à 6 s après l'arrivée du joueur, les véhicules du site en 5 à 10 s, le
  Rayon et la Lame donnés en 2 à 4 s devant la caisse. Solo (site), serveur dédié et partie hébergée.
- ✅ Monde sans véhicules, même jour, filmé : site neuf, aucun véhicule et le camion fixe (serveur dédié, solo) ; site déjà
  commencé avec ses huit véhicules, il les garde, sans camion fixe par-dessus (serveur dédié).
- ✅ *Taux d'apparition des véhicules* sur *Aucun*, même jour, trois modes, filmé : site neuf, aucun véhicule et le camion fixe.
- ✅ Nettoyage des objets au sol (tout sauf la liste, après 1 h), même jour, trois modes, filmé : zone quittée, 3 heures de jeu
  plus tard, un marteau posé sans protection a disparu ; les 8 objets du copilote sont là, la balise bipe.
- ✅ Zombies en gilet, armure à 100, même jour, trois modes, filmé : un coup sans aucun dégât (donné au moteur du jeu par le banc)
  tue avec le Rayon et avec la Lame, et compte pour le joueur. À 85, il ne tue pas. Un vrai tir visé : pas essayé.

## 0.7.2 — 28/12/2026 (convoi sans double, véhicules du site bien garés et enfin fouillables)

Relecture du mod par situations de jeu, le 26/12/2026 (arrêt brutal, joueur mort, objet tenu en main…), puis chaque
soupçon essayé hors jeu ou sur le banc de pz-modkit (jeu 42.23.0). Une partie en cours prend la version telle quelle.

### Ce qui change pour les joueurs
- **Après un arrêt brutal** (coupure, plantage) qui perd les données du site alors que la carte est enregistrée, un
  convoi déjà emmené revenait en double à sa place, avec son chargement ; pareil pour les autres véhicules du site et
  pour la caisse K-7 enlevée. Ce qui a quitté sa place n'est plus reposé. Vaut aussi pour les sites déjà construits,
  dès que le joueur y repasse.
- **Serveur dédié tué peu après la construction du site** : les véhicules du site revenaient en double, l'un dans
  l'autre (16 au lieu de 8). Les exemplaires d'avant le plantage sont retirés dans la minute qui suit la nouvelle pose ;
  jamais un véhicule occupé, ni un véhicule qui n'est plus à sa place.
- **Multijoueur** : un générateur tenu dans les mains se range dans la remorque. Le serveur le refusait sans un mot ;
  or un générateur ramassé au sol ne tient que dans les mains : on ne pouvait pas le charger. Un vêtement ou un sac
  porté est refusé avec un message : « Retirez-le d'abord. ».
- **Un joueur mort** à côté de la caisse K-7 ne reçoit plus le Rayon et la Lame à la place du suivant : ils étaient
  comptés comme donnés à son compte.
- Un joueur mort presque nu, puis relevé en zombie sur le site, n'est plus rhabillé en soldat.
- **Les véhicules du site étaient toujours vides** : ambulance, voiture de police, pick-up et van camouflés. Boîte à
  gants, sièges et coffre ont maintenant le butin du même véhicule du jeu. Sur un site déjà construit aussi, dès que la partie est
  relancée, tant que personne ne les a ouverts.
- **Le tracteur du convoi** aussi était toujours vide : boîte à gants, siège du passager et caisse ont le butin de l’armée du
  jeu, de même.
- **La fenêtre Mécanique** de ces quatre véhicules montre leur dessin, comme pour ceux du jeu ; elle n'en avait pas.
- **Véhicules du site de travers** : garés 7 à 10° de biais et une demi-largeur à côté de leur place, le pick-up du
  poste touchait une caisse et l'ambulance passait à travers une clôture. Ils sont droits et sur leur place (sites
  construits à partir de cette version).
- **Convoi jamais posé** quand la voiture d'un joueur occupait sa place à l'ajout du mod. Le mod réessaie toutes les
  10 minutes de jeu et le pose une fois la place libre et tous les joueurs à plus de 25 cases.
  Un objet laissé au sol, des traces d'animaux ou du verre cassé ne tiennent plus la place : un simple casque bloquait le
  convoi, ou un véhicule du site, pour toujours.
  L'attente est gardée quand la partie est rechargée. Un convoi déjà perdu ainsi dans une partie d'avant la 0.7.2 ne
  revient pas : le mod ne peut pas le distinguer d'un convoi emmené.
- **Mod ajouté à une partie en cours** : le convoi se posait sur la base d'un joueur bâtie à sa place, dans les murs. Il
  attend maintenant que la place soit libre, et ne se pose jamais sur un joueur.
- **Un véhicule du site** (pick-up, ambulance, voiture du barrage) pouvait apparaître sur un joueur debout à sa place : mod
  ajouté à une partie en cours, ou journée de jeu très longue. Il attend maintenant que la place soit libre, et ne se
  pose pas non plus sur ce qu'on y aurait construit entre-temps.
- **Option *Site du crash* rallumée en pleine partie**, dans un monde créé avec l'option coupée : le site ne se construisait
  pas avant un redémarrage du serveur. Son endroit est maintenant choisi dans les 10 minutes de jeu.
- **Épave du jeu sur la place du convoi** : si un joueur se tenait là au premier essai, elle n'était pas enlevée, et le
  convoi ne venait jamais.
- **La marque du site sur la carte** n'était pas ajoutée quand vous aviez déjà posé un symbole à moins de 3 cases.
- **La fenêtre Mécanique du tracteur** se fermait toute seule quand il était garé de biais : le jeu mesure la distance
  jusqu'au milieu du véhicule, trop loin pour un aussi long camion. La fenêtre des sièges faisait pareil devant le capot.
- **Cœur du Visiteur** : allumé juste avant un départ de plusieurs semaines, il restait éteint au retour. Il se rallume
  maintenant dans tous les cas, sauf si vous l'avez éteint vous-même. Et un groupe à essence allumé sur la même case
  finissait par perdre ses fumées : il fume maintenant comme les autres.
- **Treuil** : une épave démontée au chalumeau pendant qu'il la tirait le laissait tourner sans fin sur le serveur. Et un
  second joueur qui accrochait la même épave pendant la traction arrêtait le treuil à moitié : c'est refusé (« Le treuil
  tourne déjà. »). En solo, mettre la partie en pause plus de 3 secondes arrêtait la traction (« n'avance plus »).
- **Multijoueur** : un talkie-walkie allumé, rangé dans la remorque, laissait le personnage à l'écoute de sa fréquence.
- **Multijoueur** : une arme portée à la ceinture ou dans le dos, rangée dans la remorque, y restait accrochée pour les
  autres joueurs. Un joueur mort ne prend plus rien dans la remorque.
- **Site construit avant la 0.7.2, puis arrêt brutal** : un convoi encore à sa place, mais sans marque, est reconnu ; un
  second convoi n'est plus posé dessus. Un véhicule du site resté seul à sa place est gardé, jamais retiré.
- **Multijoueur** : une bougie ou une lanterne allumée rangée dans la remorque y restait allumée. Elle s'éteint en
  entrant, comme dans tout autre coffre.
- **Multijoueur** : parti lame allumée en main puis revenu, vous aviez une Lame du Visiteur qui brillait mais n'abîmait
  presque plus les portes et ne coupait plus les arbres, jusqu'à ce que vous l'éteigniez et la rallumiez.
- **Multijoueur** : une Lame du Visiteur allumée, glissée des mains dans une caisse, y restait allumée. La personne suivante
  l'avait allumée sans l'avoir voulu ; ou bien elle la voyait briller alors que, pour le serveur, elle était éteinte et
  ne faisait presque pas de dégâts.
- **La Lame du Visiteur lâchée** restait dessinée allumée au sol, éteinte pourtant, jusqu'à ce que quelqu'un la prenne en main :
  toujours en multijoueur, et en solo si on la tenait à une main. Elle montre maintenant sa poignée seule. De même, pour les
  autres joueurs, quand elle tombe des mains (mort, chute par-dessus une clôture) ou qu'on la glisse allumée à la ceinture.
- **La Lame du Visiteur allumée s'éteignait quand on changeait de prise** : à deux mains, ou dans l'autre main. Elle reste
  allumée, comme une lampe torche. Glissée allumée dans une caisse, son infobulle la disait encore allumée, avec son temps restant.
- **Multijoueur** : deux joueurs touchent ensemble un zombie (Rayon, Lame ou arme d'un autre mod Knox), le jeu ignore le premier coup et le second le
  tue : le second ne voyait pas ce zombie dans ses tués avant de se reconnecter.
- **Multijoueur** : une Lame presque vide, rallumée juste avant de s'éteindre toute seule, restait allumée aux yeux des autres
  joueurs.
- **Multijoueur** : un autre joueur qui repoussait un zombie en visant, le Rayon en main, faisait un éclair vert sans tirer.
- **Multijoueur** : la remorque du convoi suit la limite d'objets par conteneur du serveur (*ItemNumbersLimitPerContainer*),
  comme tout autre coffre, et ne s'ouvre plus pendant un échange entre joueurs. Garée dans l'abri d'autrui, elle suit
  aussi l'option *SafehouseAllowLoot* : décochée, on pouvait quand même la vider depuis le pied des rampes.
- **Multijoueur** : « Tout prendre » dans la remorque s'arrêtait après un objet, sans un mot, si l'on avait déjà
  double-cliqué cet objet. Un objet déjà parti est sauté et la suite arrive.
- **Multijoueur** : un treuil dont la zone se déchargeait en pleine traction pouvait rester « en marche » : ni tirer, ni
  décrocher.
- **Treuil** : un câble laissé accroché passait parfois à une autre voiture garée là, la vôtre par exemple, quand la zone se
  déchargeait puis revenait ; tirer déplaçait la mauvaise voiture. Il se décroche, comme prévu.
- **Banquette du tracteur** : les deux sièges arrière ne pouvaient pas être démontés ni remontés, sans aucun message.
- **Fenêtre des sièges du tracteur** : cliquer sur la sortie de sa porte faisait d'abord passer par la banquette, et ne
  faisait rien si un objet lourd y était posé. On descend maintenant directement. De l'autre côté, on passe par le siège
  avant s'il est libre et pas démonté.
- **Avec un mod qui utilise la bibliothèque Starlit** : pas d'infobulle sur le Rayon ni sur la Lame du Visiteur, et une
  erreur à chaque image tant que la souris restait dessus. L'infobulle du jeu et nos lignes s'affichent maintenant.
- **Avec un mod qui utilise la bibliothèque tsarslib**, chargée après Knox Visitor : la fenêtre Mécanique se refermait
  toujours à l'arrière de la remorque du convoi.
- **Partie commencée avant la 0.6.0** : le site du crash déjà construit recevait, une fois, un bout de second barrage,
  quelques zombies et parfois une voiture de police, et une épave garée sur la nouvelle sortie du convoi disparaissait.
- **Après un plantage du serveur** suivi d'un changement de l'option *Taille du site* : un second site, avec sa caisse K-7,
  se construisait sur le premier. La taille construite est gardée, aussi quand la carte se charge peu à peu pendant
  l'approche, et après deux plantages de suite. Dans ce cas, le bord du plus grand site a pu commencer avant : quelques zombies en plus, jamais de caisse.
- **Rayon du Visiteur** : rangé plein pendant des heures, repris et vidé d'un trait, il retrouvait jusqu'à 6 charges d'un
  coup à la minute de jeu suivante. La recharge compte maintenant à partir du tir.
- **Multijoueur** : le générateur pris dans la remorque pouvait réapparaître sur le plateau après un aller-retour rapide.
- **Écran partagé** : l'alerte de pliage du convoi se déclenchait mal quand deux joueurs conduisaient.
- **Écran partagé** : en multijoueur, les réponses du serveur (rampes, treuil, coffre, charge de la Lame, zombies tués)
  allaient toujours au joueur 1, même quand le joueur 2 avait agi. Le câble du treuil est dessiné dans la part d'écran de
  chaque joueur, sans déborder sur celle de l'autre.
- **Option *Papiers de l'histoire dans le butin* changée sur un serveur en marche** : elle ne comptait qu'au redémarrage suivant. Elle est maintenant
  prise en compte en 10 minutes de jeu, pour les meubles pas encore ouverts.

- **Infobulles** de la Lame, du Cœur et de la balise : des lignes trop longues sortaient de l'écran. Elles sont coupées, dans les 9
  langues.

### Technique
- `KV_SiteServer.lua` : chaque case du convoi, d'un véhicule ou de la caisse porte une marque, `KV_unit_<unité>`,
  enregistrée avec son morceau de carte (`S.markUnit`, au passage qui suit la pose ; les sites d'avant la 0.7.2 dès que
  leurs cases sont chargées). `S.runUnit` ne pose rien sur une unité marquée ; une seule case suffit. La caisse K-7
  enlevée garde sa place (`d.k7`), et la liste « déjà donné » est aussi sur sa case (`S.mergeGiven`).
- `KV_ConvoyCargoClient.lua` (`CC.whyNot`) et `KV_ConvoyCargoServer.lua` : objet tenu en main accepté (`isHandItem`),
  sorti des mains avant le transfert (`removeFromHands`, `sendEquip`), comme `ISTransferAction`. Texte
  `IGUI_KV_CargoWorn` dans les 9 dossiers de langue.
- `KV_Convoy.txt` (`part SeatRearLeft`, `part SeatRearRight`) : `area` de la porte avant, le tracteur n'a pas les zones du
  gabarit. `KV_ConvoySeatsClient.lua` (`C.exitSeat`) : enveloppe de `ISVehicleSeatUI.exitSeat`, pour le tracteur seulement.
- `KV_SiteServer.lua` (`S.trustSquare`, `d.guess`) : un site cru neuf prend la taille de la première case déjà construite dans
  une autre taille. Sur 216 approches simulées (9 endroits, 4 côtés, 2 façons de charger la carte), aucun second site ;
  avant, 34 sur 36 de S vers L. Les cases du bord bâties par erreur reprennent la vraie taille : après un second plantage
  elles étaient les premières trouvées (41 cas sur 48 donnaient deux sites, 0 maintenant). `Ray.shot` (`KV_Ray.lua`, `S.onShot`) : `OnWeaponSwingHitPoint`, après le tir du jeu.
- `KV_SiteServer.lua` (`S.lateSquare`, `d.rev`) : le plan L a changé en 0.6.0 ; sur un site d'avant la 0.7.2 dont le convoi
  est posé, une case neuve d'un bloc déjà construit ne reçoit ni barrage, ni zombies, et ses épaves restent. Un bloc jamais
  chargé se construit comme avant. Un site seulement aperçu de loin avant la mise à jour (convoi pas posé) n'est pas fini : il
  est noté `d.rev` avant la pose du convoi (`S.processUnits`), et reçoit tout son barrage. `KV_size` sur chaque case : la taille construite, relue par `S.markStarted`.
- `KV_ConvoyCargoClient.lua` (`CC.serverRefuses`) : les refus muets de `ISInventoryTransferAction:isValid` (échange ouvert,
  limite d'objets), que notre action remplace. `KV_ConvoyWinchServer.lua` (`WS.check`) : « il tourne » effacé d'un tracteur
  sans traction. `KV_BladeClient.lua` : la lame allumée est notée tout de suite (`BC.checkPlayer`).
- `S.checkK7` ignore un joueur mort ; `D.sweep` (`KV_Dress.lua`) ignore `isReanimatedPlayer()`.
- `KV_RayTooltip.lua` (`RT.relay`), `KV_BladeClient.lua` (`BC.tooltipRelay`) : `__index` de l'objet relais est une table,
  comme pour un objet du jeu. `KV_ConvoyMechanics.lua` : enveloppes comparées à la fonction en place (`M.windowUpdate`,
  `M.seatsUpdate`), plus à un drapeau : reposées à `OnGameStart` quand un autre mod a remplacé la fonction entière.
- `KV_ConvoyRamps.lua` (`R.forbidden`) : `SafeHouse.isSafehouseAllowLoot` à la case du centre du véhicule, comme
  `TransactionManager` (vérifié avec les vraies classes du jeu), lu par le joueur et par le serveur.
- `KV_Effect.lua`, `KV_Blade.lua` (`doom`) : un zombie déjà à 0,0001 est noté quand même, sans santé à rendre.
- Soupçon levé : « Prendre » un générateur par le menu, au pied des rampes, marche en multijoueur (action du jeu).
- `KV_VehicleLoot.lua` (nouveau) : `VehicleDistributions` range le butin par nom de script ; un véhicule copié n'y est
  pas. Chaque `KV_…` y reçoit la table de son modèle. `KV_ArmyTractor` n'a pas de modèle dans le jeu : il
  reçoit la table `VehicleDistributions.ArmyHeavy` du jeu (camion lourd de l'armée), qu'aucun véhicule n'utilisait.
- `KV_Vehicles.txt` : `carMechanicsOverlay = Base.<modèle>` pour les quatre véhicules (`ISCarMechanicsOverlay.CarList`).
- `KV_SitePlan.lua` (`stepUnits`) : `addVehicleDebug` met le centre du véhicule au coin nord-ouest de la case, et le
  tourne de ± 0,2 rad au hasard. La case donnée est maintenant celle du milieu de la bande ; `KV_SiteServer.lua` remet
  l'angle (`setAngles`), ce qui n'était fait que pour le convoi.
- `KV_SiteServer.lua` : convoi bloqué → `retry` (`S.RETRY_MINUTES`, `S.CONVOY_CLEAR`) ; la case d'une marque est
  enregistrée tout de suite (`flagForHotSave`) ; une marque de la caisse K-7 sur une case voisine ne suffit plus.
- `KV_SiteServer.lua` (`S.dropOrphans`, chaque minute) : un serveur dédié écrit un véhicule dans `vehicles.db` dès sa
  création, mais sa carte seulement quand elle se décharge, et le ModData global seulement à l'arrêt normal (mesuré en
  tuant un vrai serveur ; `flagForHotSave` n'y change rien). Un véhicule `KV_` sans la marque `KV_site`, à la place d'une
  unité posée depuis (`d.placed`) et collé à son double marqué, est retiré (`permanentlyRemove`).
- `KV_SiteServer.lua` (`S.notePlaced`) : chaque pose note le numéro propre du véhicule (`getKeyId()`), qui distingue le
  nôtre d'un double d'avant le plantage ; sans double, un véhicule sans marque est gardé et marqué. `d.convoyWaited` est
  dans les données du site. Un double reconnu par son voisinage doit être à la place d'origine et vide (`holdsItems`).
- `KV_VisitorCoreServer.lua` : `KV_on` est noté à l'allumage et à l'extinction (`ISActivateGenerator.complete`), plus
  seulement au passage de chaque dizaine de minutes.
- `KV_ConvoyWinchServer.lua` : `WS.hooks` garde le véhicule accroché, plus son id : le jeu redonne les ids d'une zone
  rechargée dans un autre ordre (`VehicleIDMap`, essayée hors jeu).
- `KV_ConvoyWinchServer.lua` : la traction garde l'id de son véhicule (`job.id`) : retiré du monde, un véhicule perd le
  sien. `W.whyNotHook` refuse un tracteur qui tire. `KV_ConvoyCargoServer.lua` : `removeAttachedItem`, joueur mort refusé.
- `KV_ConvoyWinchClient.lua` (`WC.drawFor`, `WC.view`) : un dessin par joueur local, coupé au bord de sa part d'écran.
- `KV_Core.lua` (`KV.localPlayer`) : le joueur local visé par une réponse, d'après `onlineID`.
- `KV_ConvoyCargoServer.lua` (`CS.UNLIT`) : bougie ou lanterne changée en son objet éteint (usure, état et favori gardés).
- `KV_Blade.lua` (`B.applyState`) : la valeur « portes » de l'objet est relue avant de croire le travail fait. Le jeu
  sauvegarde l'état et le modèle, pas les dégâts aux portes et aux arbres, le critique ni les sons ; sur un serveur
  resté allumé, l'objet revenu est neuf mais garde son numéro.
- `KV_VisitorCore.lua` (`Core.otherFumes`) : un générateur à rayons (mod Ray Generator, option « pas de fumées ») n'est
  plus pris pour un générateur à essence : le bâtiment restait toxique un instant quand le Cœur s'y allumait.
- `KV_SiteServer.lua` (`kindOf`, `LOOSE`) : `getObjects()` rend aussi les objets au sol (`IsoWorldInventoryObject`), les
  traces (`IsoAnimalTrack`) et le verre (`IsoBrokenGlass`) ; sans nom de sprite, ils passaient pour des murs.
- `KV_SiteServer.lua` (convoi) : murs et joueurs regardés dès le premier essai ; les épaves partent toutes avant qu'on
  cherche un véhicule ; après une attente, celle qu'un joueur a remorquée au pied des rampes reste. Une remorque revenue
  après un arrêt brutal n'est plus gardée pour le chargement que le mod y a mis (`onlyOurCargo`).
- `KV_SiteServer.lua` : la distance aux joueurs est regardée après `S.clearWreck`, les murs avant (`convoyWaits`, chaque
  raison une fois par session dans le journal). `onlyOurCargo` regarde aussi dans les boîtes du chargement.
- `KV_SiteClient.lua` (`hasMarker`) : notre symbole dans une de nos couleurs, ou notre note.
- `KV_ConvoyMechanics.lua` (`M.beside`) : `ISVehicleMechanics.update` ferme la fenêtre à plus de 6 cases du centre ; pour le
  tracteur, la distance est prise jusqu'à son bord (`M.REACH`). `M.installSeats` : même règle pour `ISVehicleSeatUI.update`.
- `KV_ConvoyCargoClient.lua` (`Act:isValid`, `self.gone`) : un objet qui n'est plus dans sa source finit l'action sans
  rien demander, comme `dontAdd` dans `ISInventoryTransferAction`. Refusée avant son début, une action fait vider toute la
  file au jeu (`ISTimedActionQueue:tick`, « bugged action, cleared queue »).
- `KV_BladeServer.lua` : la Lame prise en main s'éteint d'abord (`ISEquipWeaponAction.complete`, sur le serveur), et celle
  qu'on pose au sol ou dans la remorque aussi (`BS.putAway`). D'un conteneur à un autre, le serveur du jeu déplace l'objet
  sans appeler de Lua. Son porteur est prévenu après la prise en main : chez un joueur, le jeu n'applique cet état qu'à un
  objet déjà en main. `ISUnequipAction.complete` (solo et serveur) remet le modèle : le jeu y éteint l'arme sans y toucher.
  `KV_BladeClient.lua` (`checkBag`) : une Lame allumée hors des mains s'éteint environ une fois par
  seconde. `KV_ClientFX.lua` : `OnWeaponSwing` d'un autre joueur sort sur `isDoShove()`. `KV_ConvoyCargoView.lua` : l'état montré est lié au véhicule et à l'objet de la pièce.
- `KV_BladeClient.lua` (`BC.settleAttached`) : chaque jeu remet la poignée seule à une Lame accrochée à un autre joueur. Le
  serveur envoyait parfois l'objet accroché avant d'avoir remis son modèle (vu en jeu une fois sur sept, serveur dédié).
- `KV_BladeClient.lua` (`BC.settleGround`, `OnObjectAdded`) : chaque jeu éteint une Lame qui arrive allumée au sol. À la mort,
  le jeu du serveur vide les mains, pose l'objet et l'envoie dans la même image ; le serveur ne l'éteignait qu'à la
  suivante, et tous la voyaient encore verte au sol (vu en jeu le 28/12/2026, serveur dédié, puis corrigé).
- `KV_BladeClient.lua` (`BC.changingGrip`, `BC.installGrip`) : `ISEquipWeaponAction.complete` vide les mains puis les
  remplit, et `OnEquipPrimary` part entre les deux. Pendant cette action, le passage suivant décide ; une Lame qui tombe
  s'éteint toujours tout de suite. Essayé avec les vraies classes et la vraie action du jeu 42.23.0, en solo.
- `KV_Blade.lua`, `KV_Effect.lua` (`doom`) : tous les attaquants d'un même tick sont gardés, plus seulement le premier.
- `KV_SiteServer.lua` : un véhicule du site rend `"retry"` si un joueur est sur sa place (`S.playerWithin`), comme le convoi ;
  `S.everyTenMinutes` choisit l'endroit s'il manque alors que l'option est cochée.
- `KV_ConvoyWarn.lua` (`W.counts`) : un compteur par joueur local.
- `KV_ConvoyWinchClient.lua`, `KV_ConvoyWinchServer.lua` (`W.PAUSE_MS`) : `getTimestampMs()` avance pendant la pause du
  solo ; plus d'une seconde entre deux images ne compte plus dans les délais du treuil.
- `KV_ConvoyCargoClient.lua` : `updateEquippedRadioFreq` après le transfert d'une radio, comme `ISTransferAction`.
- `docs/convoi.md`, `docs/ou-trouver.md`, `docs/essais.md`, `docs/technique.md`, README anglais et français. Le détail du
  convoi, de la balise et du pilote est passé du README à un guide du joueur, `docs/guide.md` et `docs/guide.fr.md`.

### Tests en jeu
Essais filmés, jeu 42.23.0.

- Hors jeu ✅ : les 20 bancs ; `dev/test_site.lua` 79 cas (scénarios « arrêt brutal », « revenants », « convoi », « convoi
  qui attend », « base bâtie avant le mod », « objet au sol », « site fini, puis mis à jour »…), 76 mutations nouvelles ou revues tuées sur 76 ;
  `dev/test_coffre.lua` 18 cas, 77 mutations sur 77 ; `dev/test_core.lua` 20 cas, 93 sur 93 ; `dev/test_treuil.lua` 44 cas,
  59 sur 59 ; `dev/test_meca.lua` 11 cas, 28 sur 28 ; `dev/test_convoi.lua` 16 cas, 22 sur 22 ;
  `dev/test_banquette.lua` 21 cas, 36 sur 36 ;
  `dev/test_vue.lua` (nouveau) 9 contrôles, 7 sur 7.
- ✅ **Serveur dédié, partie hébergée et solo** (28/12/2026) : Lame allumée à la mort, éteinte au sol pour tous ; glissée à la
  ceinture, poignée seule chez l'autre joueur ; remorque : Lame, couteau et générateur tenu en main rangés, « Tout prendre » sans
  doublon.
- ✅ **Serveur dédié** : épave démontée pendant la traction, second joueur refusé ; six objets dans une remorque limitée à cinq, le
  sixième refusé ; remorque dans l'abri d'autrui ; talkie-walkie et bougie rangés ; banquette démontée puis remontée ; sortie par
  la fenêtre des sièges ; fenêtres Mécanique et des sièges d'un tracteur garé de biais ; Lame à deux mains, dans l'autre main,
  glissée dans une caisse, et presque vide rallumée douze fois : le serveur et les deux joueurs sont d'accord.
- ✅ **Solo** : cinq secondes de pause pendant la traction, elle reprend ; câble laissé accroché, zone déchargée : au retour les
  véhicules ont échangé leurs numéros et le câble est décroché ; Cœur presque vide allumé avant trois semaines d'absence : rallumé
  au retour, et il reste éteint quand on l'éteint à la main.
- ✅ **Partie commencée en 0.7.1, passée en 0.7.2** (serveur dédié) : les 8 véhicules du site et la caisse K-7 sans double, le
  Cœur allumé, le câble décroché.
- ✅ **Avec Starlit, puis tsarslib** (solo) : infobulles de la Lame et du Rayon sans erreur ; fenêtre Mécanique de la remorque et du
  tracteur encore ouvertes après quatre secondes.
- ⏳ Essayés hors jeu seulement : l'écran partagé (il faut une manette), l'éclair du Rayon quand l'autre pousse en visant, un site
  de la 0.5.12, la place du convoi prise par une base ou par un objet au sol, un véhicule du site sur la place d'un joueur,
  « Tout prendre » pendant qu'un objet de la remorque arrive.
- ❌ **En 0.7.1, solo** : 8 exemplaires de chaque véhicule, 0 objet, contre 121 à 162 pour ceux du jeu.
- ❌ **En 0.7.1, serveur dédié** : générateur tenu en main, refusé en silence.
- ✅ **Serveur dédié, partie hébergée et solo** : le générateur sort de la remorque puis s'y range, mains vides ensuite.
  Un vêtement porté : « Retirez-le d'abord. » (dédié).
- ✅ **Serveur dédié, site construit en jeu** : convoi enlevé et données du site effacées (l'effet d'un arrêt brutal) :
  rien n'est reposé (6 véhicules avant et après). Témoin, marques effacées en plus : le convoi revient (8 véhicules).
- ✅ **Serveur dédié, partie hébergée et solo**, site neuf à l'endroit C, taille L : les 6 véhicules et le convoi sont
  droits (cap exact) et sur leur place ; plus rien sous le pick-up du poste ni sous l'ambulance.
- ✅ **Serveur dédié tué pour de vrai** (deux fois) : le site se reconstruit et ses véhicules sont en double (16) ; avec la
  correction, le même monde relancé perd les 8 revenants en une minute et garde les 8 bons. Un convoi emmené avant
  l'arrêt ne revient pas.
- ✅ **Trois modes** : butin de 8 exemplaires de chaque véhicule comparable à celui de son modèle (pick-up 145 à 201
  objets pour 159 à 206, van 144 à 220 pour 182 à 214, ambulance 145 à 166 pour 159 à 179, police 143 à 157 pour 133
  à 143) ; le dessin de la fenêtre Mécanique est trouvé.
- ✅ **Serveur dédié et solo** : bougie allumée rangée dans la remorque, éteinte à l'arrivée.
- ✅ **Serveur dédié** : une voiture sur la place du convoi, convoi en attente ; voiture partie, rien ne se pose tant
  que le joueur est à côté ; joueur à 34 cases, le convoi arrive au passage suivant.
- ❌ **Avant, serveur dédié** : bob parti Lame allumée puis revenu : portes 1, arbres 0, critique 5 côté serveur (au lieu
  de 15, 10, 40). ✅ **Avec la correction** : 15, 10, 40.
- ✅ **Butin du tracteur**, serveur dédié, 20 tracteurs posés un par un : 54 objets dans les boîtes à gants, 58 sur les
  sièges du passager, 252 dans les caisses (munitions 5.56 et matériel de l'armée). Avant : 0.
- Lame revenue, Lame lâchée (16 cas, 79 mutations sur 79) et fumées (20 cas) : `dev/test_blade.lua`, `dev/test_core.lua`.
- Écran partagé : essayé hors jeu seulement (il faut une manette).
- Aucune erreur Lua du mod dans les trois modes.

## 0.7.1 — 21/12/2026 (des soldats aussi solides que les autres zombies)

Trouvé le 21/12/2026 avec pz-modkit 0.5.120, qui lit la santé des zombies posés sur le banc : les soldats du site et le
pilote avaient **toujours 1,0** de santé, quel que soit le réglage « Résistance » des zombies. Le jeu donne à ses
propres zombies 3,5 (Très résistants), 1,5 (Normaux), 0,5 (Fragiles) ou de 0,5 à 3,5 (Aléatoire), plus 0 à 0,3. Avec le
réglage par défaut, les soldats étaient donc un tiers plus fragiles que les autres zombies ; avec « Très résistants »,
près de quatre fois plus. Le mod les créait avec la forme courte de `addZombiesInOutfit` (6 arguments), qui donne
toujours 1,0.

### Ce qui change pour les joueurs
- Les soldats du site (camouflage, combinaisons NBC kaki, combinaisons jaunes, uniformes, tireurs camouflés) et le
  pilote ont la santé que le jeu donne à ses zombies selon l'option « Résistance » du bac à sable : aussi solides que
  les autres zombies du monde.
- Vaut pour les zombies créés à partir de cette version (site construit, pilote). Le mod ne retouche pas ceux qu'une
  partie en cours a déjà.
- La Lame du Visiteur tue toujours d'un coup : essayée le même jour sur un zombie de 3,8 dans les trois modes.

### Technique
- `KV_Dress.lua` : `D.spawn` (soldats du site et pilote) passe par la forme longue de `addZombiesInOutfit` :
  rampant, tombé sur le ventre, faux mort, à terre, invulnérable, assis = non, puis la santé. `D.gameHealth()` la
  calcule comme le jeu pour ses zombies : base selon `ZombieLore.Toughness` (`D.TOUGH_BASE` = 3,5 / 1,5 / 0,5 ;
  aléatoire de 0,5 à 3,5) plus `ZombRandFloat(0, 0.3)`.
- `dev/test_pilote.lua` : le faux `addZombiesInOutfit` veut les 13 arguments et une santé de « Très résistants »
  (440 contrôles). `dev/test_site.lua` : réglé sur « Fragiles », il vérifie la forme longue et la santé de chaque
  soldat ; trois nouvelles mutations (santé 1,0, forme courte, Résistance pas lue), toutes tuées. Les 19 bancs hors jeu
  sont verts.
- Lint de pz-modkit 0.5.120 : 0 erreur, 0 avertissement.

### Tests en jeu
Les trois essais sont filmés. Avant la correction (0.7.0, le même jour, dans les trois modes) : 1,00 pour chaque
soldat et pour le pilote.

- ✅ **Serveur dédié**, à deux joueurs, monde neuf, Résistance « Très résistants » réglée sur le serveur avant
  l'arrivée d'un joueur :
  - site L construit à son arrivée : 181 zombies (180 et le pilote), santé de 3,50 à 3,80 (moyenne 3,65), aucun à
    1,00 ;
  - 181 nés et 181 habillés à la naissance, aucun nu (camouflage 122, NBC kaki 28, combinaisons jaunes 19, uniformes
    9, tireurs camouflés 2, pilote 1) ;
  - aucune erreur Lua sur le serveur ni dans les deux jeux.
- ✅ **Partie hébergée** : cinq soldats et le pilote posés par `KnoxVisitor.Dress.spawn` sur le serveur de l'hôte, à
  côté de cinq zombies faits par le jeu ; tous habillés :
  - Très résistants : soldats de 3,59 à 3,79, pilote 3,59 (jeu : 3,50 à 3,78) ;
  - Fragiles : de 0,54 à 0,79, pilote 0,76 (jeu : 0,52 à 0,74) ;
  - Aléatoire : de 0,83 à 2,97, pilote 0,58 (jeu : 1,22 à 2,78) ;
  - aucune erreur Lua.
- ✅ **Solo**, partie neuve, même essai :
  - Très résistants : soldats de 3,53 à 3,79, pilote 3,66 et 3,74 (jeu : 3,51 à 3,79) ;
  - Fragiles : de 0,54 à 0,78, pilote 0,62 (jeu : 0,58 à 0,69) ;
  - Aléatoire : de 1,45 à 3,32, pilote 1,74 (jeu : 1,01 à 2,75) ;
  - aucune erreur Lua.

## 0.7.0 — 19/12/2026 (l'ovni inventorié, et net en jeu)

Demande du joueur, le 19/12/2026 : améliorer l'ovni avec Blender, la moitié A du cratère comme la moitié B sur la
remorque. Un premier essai en jeu, avec les réglages par défaut, a d'abord montré une soucoupe floue. Le jeu réduit
les textures des objets du monde à 256 px (option « taille maximale des textures », `maxTextureSize=1`) et celles des
véhicules à 512 px (`maxVehicleTextureSize=2`). La grande texture de 1 024 px de la soucoupe tombait donc à 256 px :
environ 17 pixels par mètre sur la moitié A, 12 sur la moitié B. Sur la remorque, la moitié B n'avait que 256 px.
Trois versions ont été faites dans Blender et montrées dans une page à côté de la 0.6.9, chacune avec cette « base
commune » : A « Nette », B « Lisible », C « Inventoriée ». Choix du joueur : **C**, avec la base commune.

Les sites et les convois des parties en cours prennent la nouvelle soucoupe : chaque morceau garde son nom et sa case
(voir « Technique »). Les piquets et le cordon de la version C n'apparaissent que sur les sites construits à partir de
cette version.

### Ce qui change pour les joueurs
- La soucoupe est nette en jeu, avec les réglages par défaut : chaque morceau du cratère a sa propre texture (de 64 à
  256 px) : 95 pixels par mètre pour la moitié des morceaux (57 au moins), au lieu de 17 sur la moitié A et 12 sur
  la moitié B. La moitié B sur la remorque a sa propre texture de
  512 px, deux fois plus fine qu'avant.
- L'armée a inventorié l'épave : « J 07 » et « 07 » au pochoir noir sur la moitié A, « J 08 » et « 08 » sur la moitié
  B, des étiquettes jaunes sur les bobines, un panneau découpé dans la coque de A pour analyse (posé au sol, à
  côté), un cordon sur huit piquets à ruban autour de A.
- Coque plus lisible : anneaux de tôle plus sombres vers le bord, bord gris acier, hublots cerclés, cordons de
  soudure, rivets, spires des bobines (cuits dans la texture : le nombre de triangles ne change presque pas).
- Sur la remorque, la moitié B devient une pièce cachée du véhicule, la **Moitié de soucoupe (convoi)** : on ne la
  voit pas dans la fenêtre de mécanique et on ne peut pas la démonter.

### Technique
- `dev/blender/soucoupe_formes.py`, `soucoupe.py` : `--ovni=0|A|B|C` (défaut C, 0 = la 0.6.9). En C : panneau découpé
  dans le dessus de A (`sample_cutter`), détails du modèle de cuisson (`details` : cadres des hublots, soudures,
  rivets, spires), pochoirs et étiquettes (`markings`, police `font5x7`, posés seulement sur la peau qui reste),
  piquets, cordon et panneau au sol (`army_survey`, jamais devant la bâche ni sur la place de B). Couleurs de chaque
  version dans `VERSIONS`. La peinture à 2 048 px, sans grain, est gardée dans `sources/soucoupe_2048.png`.
- `dev/blender/soucoupe_textures.py` (nouveau, lancé par `dev/soucoupe/refaire.py` après la découpe) : une texture par
  morceau du cratère et de la moitié B du camion statique, `textures/KnoxVisitor/Saucer/<morceau>.png`. Pour chaque
  morceau : îles d'uv rangées en rangées, pixels repris de la peinture à 2 048 px, grain ajouté à la taille finale,
  uv du `.x` récrites. Total : 102 textures (76 de 256 px, 12 de 128, 14 de 64), 7,6 Mo ; `Saucer.png` (1,6 Mo)
  quitte le mod. Mesures par morceau dans `dev/soucoupe/textures_morceaux.json`.
- `decoupe_soucoupe.py`, `decoupe_props.py` : chaque modèle cite sa texture (`texture = KnoxVisitor/Saucer/<morceau>`).
  La case centre de chaque groupe est fixée par le calage (`sources.json`, `origines` : celles de la 0.6.9). Les
  piquets de C élargissaient la moitié A d'une case : sa case centre se déplaçait et tous ses noms changeaient. Or le
  nom est sauvé avec chaque objet du monde : un site d'une partie en cours aurait montré le morceau d'une autre case,
  ou la tuile 2D. Les 70 morceaux de la 0.6.9 gardent leur nom ; C en ajoute 9 (79 en tout).
- `dev/test_saucer.lua` : 19 cas (73 mutations). Nouveau cas : les 70 noms des versions d'avant
  (`dev/soucoupe/morceaux_poses.txt`) ont encore leur modèle, et les cases centre n'ont pas bougé. Contrôle aussi la
  texture de chaque morceau (carrée, au plus 256 px). `refaire.py` tolère 0,05 % de pixels différents dans l'image
  de contrôle (1 sur 35 627 : bord d'île rééchantillonné).
- `dev/blender/convoi.py` (`export_moitie_b`) : la moitié B quitte la caisse de la remorque. Elle devient
  `KV_ConvoySaucer.fbx` (1 730 triangles, statique, deux couches d'uv égales) avec sa texture `KV_ConvoySaucer.png`
  (512 × 512 : le carré sali de l'atlas). `KV_Convoy.txt` : modèle `KV_ConvoySaucer` (shader `vehiclewheel`) et pièce
  cachée `KV_CargoSaucer` (offset 0 ; un convoi d'une partie en cours reçoit l'objet au chargement : vu en jeu, c'est
  le jeu qui le pose, `init = KnoxVisitor.ConvoyAxlePart.init` reste en secours). `KV_Items.txt` : objet `ConvoySaucerView` (0,1 kg), nommé dans les 9 langues.
  `convoi_mesures.controle` vérifie ces blocs ; `--moitie-b-dans-caisse` refait la remorque d'avant.
- `dev/blender/convoi_commun.py` (`save_blend`, utilisé par `soucoupe.py` et `convoi.py`) : les `.blend` du dépôt
  gardaient le chemin du dossier personnel de la machine qui les a faits. C'est le dossier du navigateur de fichiers
  de l'interface de départ de Blender, que Blender écrit dans le fichier (dans le fichier compressé, donc invisible à
  une recherche de texte). Ce dossier est maintenant vidé avant chaque enregistrement, et les trois `.blend`
  (soucoupe, tracteur, remorque) sont réenregistrés sans lui ; leur contenu ne change pas.
- Tracteur inchangé ; remorque recuite dans ses trois peintures (finition B). Images du README refaites
  (`rendu_cratere.png`, `rendu_soucoupe.png`, `rendu_convoi.png`, `rendu_tracteur.png`), notes `pz_style` 100.

### Tests en jeu
Les trois essais sont filmés, avec les réglages de textures par défaut (`maxTextureSize=1`,
`maxVehicleTextureSize=2`).

- ✅ **Serveur dédié**, à deux joueurs, sur le monde de l'essai de la 0.6.9 gardé :
  - le cratère d'avant a ses 33 morceaux de A et 12 de D, tous avec leur modèle (aucune tuile 2D), peints par les
    nouvelles textures ;
  - les deux remorques posées en 0.6.x (celle du site et celle du champ) ont la pièce `KV_CargoSaucer`, avec son objet,
    sur le serveur comme chez les joueurs. Aucune ligne de `init` au journal : le jeu a posé l'objet lui-même au
    chargement ;
  - dans le jeu d'un joueur, la moitié B est chargée à 512 px, la remorque et le tracteur à 512 px, les morceaux du
    cratère à 256 px au plus ;
  - « J 08 » est lisible sur la remorque, dans les trois peintures ;
  - aucune erreur Lua sur le serveur ni dans les deux jeux.
- ✅ **Partie hébergée**, sur le monde de l'hôte gardé :
  - même constat pour le cratère (33 + 12, aucun sans modèle) et pour la remorque du site ;
  - un convoi neuf posé en 0.7.0 reçoit l'objet de la moitié B à sa création, chez l'hôte comme chez l'invitée ;
    filmé de près dans les trois peintures ;
  - aucune erreur Lua.
- ✅ **Solo**, partie neuve, site construit par la 0.7.0 :
  - la moitié A a 42 morceaux (les 33 d'avant, plus les piquets, le cordon et le panneau découpé), D en a 12, aucun
    sans modèle ;
  - le convoi du site est posé avec sa moitié B (objet présent, texture de 512 px) ;
  - aucune erreur Lua du mod.

## 0.6.9 — 19/12/2026 (un convoi plus détaillé)

Demande du joueur, le 19/12/2026 : améliorer le modèle 3D du convoi avec Blender. Comparé aux photos du vrai M1070,
le modèle avait les bonnes cotes, mais vu par la caméra du jeu il restait lisse : calandre plate aux lames peintes,
toit de la cabine vide, plateau et col de la remorque nus. Trois versions de l'équipement ont été faites dans
Blender, rendues à la caméra du jeu et montrées dans une page à côté du convoi d'avant : A « L'essentiel », B
« Complet », C « En campagne ». Choix du joueur : B. Seuls les modèles et les planches changent : ni `KV_Convoy.txt`
ni le Lua. Les convois d'une partie en cours prennent le nouveau modèle.

### Ce qui change pour les joueurs
- Tracteur : calandre à lames en relief, trappe d'observation et deux phares de travail sur le toit, petits
  rétroviseurs bombés sous les grands, poignées de montée devant les portes, grilles d'aération, chapes du
  pare-chocs, sangles du réservoir, coffre à outils, deux antennes fouet, flexibles d'air spiralés (rouge et noir)
  au dos de la cabine.
- Remorque : poches de ridelles et anneaux d'arrimage le long du plateau, bavettes, coffre à chaînes et prises au
  nez du col, flexibles le long du col.
- Tout est du décor : rien ne se démonte ni ne se prend, et les portes, le capot, les rampes et l'attelage marchent
  comme avant.
- La nuit, phares allumés, seuls les feux s'allument. Avant, quelques points blancs ou rouges s'allumaient aussi au
  bord des portières, du capot et de la cabine du tracteur. Ce défaut était là depuis la 0.6.1 ; il a été trouvé
  pendant les essais de cette version.

### Technique
- `dev/blender/convoi_equipement.py` (nouveau) : l'équipement des trois versions, appelé à la fin de
  `m1070.build_body` et de `m1000.build_body`. B est la version par défaut ; `convoi.py --equipement=A|C` donne les
  autres, `--equipement=0.6.8` le convoi d'avant.
- `m1070.py` : la calandre du modèle du jeu est creusée de 3 cm, avec 14 lames et 6 montants en relief
  (`convoi_equipement.calandre_jeu`). Un premier creux sans lames sortait tout noir à la cuisson : les lames du
  modèle détaillé n'étaient pas peintes sur le fond du creux.
- `dev/blender/convoi_uv_degats.py` : nouvelle fonction `feux_des_faces`, appelée par `convoi.py`. La texture des feux
  venait du seul masque de zones cuit. Au bord d'une île, ce masque mêle la zone et le fond noir, et le mélange tombe
  parfois pile sur une couleur de feu : le pare-chocs (255, 0, 0) au quart donne exactement le phare droit (64, 0, 0),
  le pare-brise (0, 127, 0) à moitié exactement le feu arrière gauche (0, 64, 0). Les feux ne s'allument plus que sur
  les faces de feux : celles dont la matière porte une zone de feu, et celles sans zone allumées à moitié au moins
  (les lentilles des phares du modèle du jeu). Jamais sur une face d'une autre zone, ni sur une porte, le capot, une
  rampe ou une pièce séparée. Mesure faite sur les FBX exportés : avant, 9 faces de la portière droite en rouge, 12
  de la gauche en blanc, 3 du capot, 6 de la cabine (en 0.6.8 : 4 et 4 aux portières) ; après, 0 hors des
  feux. Les phares, les feux arrière et le gyrophare
  gardent toutes leurs faces pleines (142 et 4 au tracteur, 4 à la remorque).
- Contrôles du modèle repassés : portes ouvertes à 70° (0 sommet dans la cabine), volets du capot, rampes dans leur
  boîte, tambours dans les jantes creuses, col de la remorque en virage (0 point du tracteur dedans).
- Triangles dessinés en jeu : caisse du tracteur 3 219 → 3 931, caisse de la remorque 1 562 → 2 152, tout le convoi
  13 865 → 15 167. La peinture perd un peu de finesse : 32,7 → 30,1 pixels par case au tracteur, 38,0 → 35,5 à la
  remorque.
- Tracteur et remorque recuits dans leurs trois peintures (finition B) : tous leurs FBX et toutes leurs planches
  changent. Les images du README (`rendu_convoi.png`, `rendu_tracteur.png`) sont refaites.
- `dev/blender/rendus.py` : `rendu_convoi.png` gardait l'échelle de l'ancien convoi et coupait l'avant du tracteur
  et l'arrière de la remorque. L'image (900 × 560) se cadre maintenant sur le convoi entier et le pick-up.
- `dev/blender/rendus_equipement.py` (nouveau) : les rendus de la page de choix (vues de la caméra du jeu et gros
  plans, texture réduite à 512 px).

### Tests en jeu
Banc multijoueur de pz-modkit, le 19/12/2026, avec les six mods de la série et Deadhide. Le serveur pose un convoi
neuf (`S.placeConvoy`). Les trois modes sont filmés, sur un écran propre (ni pointeur, ni fenêtre du butin, ni
tableau de bord).
- ✅ Solo, partie neuve, dans le champ près du site :
  - les trois peintures, puis le tour de l'équipement : cabine, dos de la cabine, col, chargement, arrière ;
  - portières et capot ouverts puis refermés : rien ne les traverse ;
  - rampes baissées puis relevées par le menu du mod, puis le convoi roule à 6 km/h (régulateur) ;
  - au crépuscule, phares allumés : seuls les phares s'allument, plus rien sur les portières ;
  - 0 erreur Lua.
- ✅ Serveur dédié (bob et alice), monde neuf. Le convoi est posé sur la route à l'est du site, cap à l'est.
  - Le serveur change les peintures, ouvre puis ferme portières et capot, et alice voit tout chez elle.
  - bob baisse puis relève les rampes : le serveur écrit « lower by bob », puis « raise by bob », et alice voit le
    même état que lui.
  - bob conduit à 6 km/h, sans alerte de rampe.
  - 0 erreur Lua (un serveur dédié ne lit pas les traductions des mods : 3 lignes connues).
- ✅ Partie hébergée (admin et alice), même scène : l'hôte change les peintures, baisse et relève les rampes, conduit ;
  alice filme ; 0 erreur Lua.
- Vu pendant les essais, sans lien avec le modèle : les marques rouges sur le capot d'un convoi neuf sont l'usure que
  le jeu peint sur un capot abîmé (55 %). Elles disparaissent à 100 %.
- Le premier film du dédié ne montrait pas les rampes. Le script d'essai faisait marcher bob depuis le tracteur, et
  la marche dépassait l'attente : rien n'était demandé au serveur. Le script pose maintenant le conducteur au pied
  des rampes, et le film a été refait.

## 0.6.8 — 19/12/2026 (des roues plus réalistes pour le convoi)

Demande du joueur, le 19/12/2026 : les roues du convoi doivent paraître plus réalistes. Trois versions ont été faites
dans Blender, posées sur le convoi dans le jeu et montrées dans une page avec les roues d'avant : A « Crantées »
(crampons en relief, jante creusée dans le pneu), B « Creuses » (la même forme, crampons peints), C « Peintes »
(l'ancien cylindre, texture refaite). Choix du joueur : A. Seuls les modèles et les planches changent : ni
`KV_Convoy.txt` ni le Lua. Les convois d'une partie en cours prennent les nouvelles roues.

### Ce qui change pour les joueurs
- Tracteur : de vrais pneus tout-terrain. Deux rangées de douze crampons en relief, décalées, sur une épaule
  arrondie ; la jante est creusée de 7,5 cm dans le pneu, avec un moyeu qui ressort. La roue de secours est la même.
- Remorque : des pneus plus petits, sculptures peintes, jante creusée de 4 cm, avec son moyeu.
- Un pneu avant du tracteur démonté laisse voir un tambour plus petit qu'avant et le bout de l'essieu. Le tambour a
  été réduit pour rester dans la jante creuse quand la roue braque.

### Technique
- `dev/blender/convoi_roues.py` (nouveau) : la forme des roues des trois versions. On y trouve le profil de
  révolution (pneu, épaule, flanc, cône de la jante, moyeu), les crampons et les cotes de chaque véhicule (`COTES`) ;
  les modèles de roue et d'essieu sont lissés à 50°. A est la version par défaut. `convoi.py --roues=B|C` donne les
  autres versions, `--roues=0.6.7` les roues d'avant.
- `m1070.py`, `m1000.py` : les roues passent par `convoi_roues.tire`. Au premier essai, les tambours de frein de la
  carrosserie perçaient les jantes creuses (un anneau vert sombre), et le tambour avant, braqué à 0,9 rad,
  sortait du moyeu d'environ 1 cm. Les tambours arrière s'arrêtent maintenant 1 cm avant le fond de la jante (1,175 m
  de l'axe pour le tracteur, 1,55 m pour la remorque). Le tambour avant est plus petit (`MOYEU_AV_CREUX` : rayon 0,13,
  épaisseur 0,05 au lieu de 0,20 et 0,065).
- `convoi.py` : nouveau contrôle `controle_jante_creuse`. Il échantillonne les faces des tambours, roue braquée ou
  non, contre le profil de la jante. Marge la plus faible : 1,06 cm (tracteur), 1,28 cm (remorque). L'ancien
  contrôle `controle_moyeux` prend l'enveloppe convexe de la roue, qui bouche le creux : il ne voyait pas le défaut.
- Triangles dessinés en jeu :

  | Modèle | Avant | Après |
  |---|---|---|
  | Roue du tracteur | 84 | 580 |
  | Essieu du tracteur | 168 | 968 |
  | Essieu de la remorque | 158 | 542 |
  | Toutes les roues du convoi | 1 546 | 7 354 |
  | Tout le convoi, roue de secours comprise | 8 057 | 13 865 |

  Pour comparer, le pick-up du jeu en a 1 102.
- Tracteur et remorque recuits dans leurs trois peintures (`convoi.py remorque` puis `tracteur`, finition B) : tous
  leurs FBX et toutes leurs planches changent. Le contrôle de `KV_Convoy.txt` et `dev/check_vehicles.py` passent
  (0 erreur).
- `dev/blender/rendus.py` : les images du README (`rendu_convoi.png`, `rendu_tracteur.png`) sont refaites. Elles dataient de
  la 0.6.0. Le rendu pose maintenant les pièces du script : portes et capot fermés, roue de secours, cheminée,
  rampes levées, générateur. Les pièces `Tire*` ne sont pas reprises : elles en ajoutaient une demi-roue de trop.
- `dev/blender/rendus_roues.py` (nouveau) : les rendus de la page de choix (versions côte à côte, texture réduite à
  512 px comme dans le jeu).

### Tests en jeu
Banc multijoueur de pz-modkit, le 19/12/2026, avec les six mods de la série et Deadhide. Le serveur pose un convoi
neuf (`S.placeConvoy`). Les trois modes sont filmés, sur un écran propre.
- ✅ Solo, partie neuve, dans un champ près du site :
  - les roues A sont vues de près, dans les trois peintures, sur le tracteur et sur la remorque ;
  - le convoi roule à 6 km/h (régulateur) sur 15 cases ;
  - le pneu avant gauche est démonté (on voit le petit tambour et le bout de l'essieu), puis remonté ;
  - 0 erreur Lua.
- ✅ Serveur dédié (bob et alice), monde neuf : le site du crash de ce monde est tombé sur le champ du solo, alors
  le convoi est posé sur la route à l'est du site, cap à l'est.
  - Le serveur change les peintures, et alice les voit passer.
  - bob conduit à 6 km/h pendant qu'alice filme.
  - Le serveur démonte le pneu avant droit puis le remonte, et alice le voit chez elle.
  - 0 erreur Lua (un serveur dédié ne lit pas les traductions des mods : 3 lignes connues).
- ✅ Partie hébergée (admin et alice), même scène : l'hôte change les peintures et démonte le pneu, admin conduit,
  alice filme ; 0 erreur Lua.
- Avant le choix, en solo : les versions A, B et C et les roues d'avant, capturées au zoom 1 et 0,5 sur le tracteur et
  la remorque (images de la page de choix).

## 0.6.7 — 19/12/2026 (le générateur et les caisses de la remorque comme ceux du jeu)

Demande du joueur, le 19/12/2026 : le générateur posé sur la remorque du convoi et les caisses qu'elle porte doivent
ressembler à ceux du jeu. Trois versions de chacun ont été refaites dans Blender, rendues sur la remorque et montrées
dans une page. Choix du joueur : le générateur A « Le rouge du jeu » et les caisses B « En relief, vertes et grises ».
Rien d'autre ne change : le coffre, son contenu et le générateur visible marchent comme avant, et les convois d'une
partie en cours prennent les nouveaux modèles.

### Ce qui change pour les joueurs
- Le générateur qu'on voit sur le plateau de la remorque, tant qu'un générateur est dans le coffre, a la forme du
  générateur rouge du jeu : capot rouge fermé, deux arceaux noirs, ouïes, panneau avec deux prises et un cadran,
  bouchon sur le dessus. Il reste à la même place et disparaît toujours quand un joueur le prend.
- Les neuf caisses de l'armée de la remorque ont la forme des caisses militaires du jeu : couvercle qui déborde,
  quatre coins renforcés, socle, nervures et loquets noirs. Elles restent vertes et gris-olive, en damier.
- Les arêtes des caisses et du générateur, et les petites pièces des deux véhicules (feux, catadioptres, plaques), ne
  sont plus teintées de camouflage.

### Technique
- Le générateur 3D des fichiers du jeu (`WorldItems/Generator`) n'est cité par aucun script. Essai en jeu : un modèle
  de pièce de véhicule qui pointe vers lui, avec `shader = vehicle`, prend sa forme mais est peint avec la texture de
  la remorque. Il aurait fallu le copier dans le mod : rien n'est copié du jeu, tout est refait.
- `dev/blender/convoi_generateur.py` (nouveau) : le générateur, 134 triangles au lieu de 216. Même pièce
  `KV_CargoGenerator`, même modèle `KV_ConvoyGenerator`, même offset ; ses îles d'uv fines ont plus de place (`uvk`).
  Les autres versions de la page : `--generateur=B|C` ; celui de la 0.6.1 : `--generateur=0.6.1`.
- `dev/blender/convoi_chargement.py` : `caisse_jeu`, les caisses d'après les tuiles `location_military_generic_01`,
  448 triangles pour les neuf au lieu de 142, à la même part de la texture qu'en 0.6.6. Les autres versions :
  `--caisses=A|C` ; celles d'avant : `--caisses=0.6.6`. Dans ces deux fichiers, chaque biseau est borné à 30 % de la
  plus petite cote de sa pièce : un biseau plus large qu'une face la repliait.
- `dev/blender/convoi_commun.py` : `bmesh.ops.bevel` donnait la matière 0, le camouflage, à chaque face de biseau du
  modèle détaillé (valeur par défaut de Blender), et la cuisson recopiait ce vert sur les arêtes. Avec `material=-1`,
  la face de biseau prend la matière de ses voisines.
- Tracteur et remorque recuits dans leurs trois peintures (`convoi.py remorque` puis `tracteur`, finition B) : tous
  leurs FBX et toutes leurs planches changent. Le contrôle de `KV_Convoy.txt` et `dev/check_vehicles.py` passent
  (0 erreur) ; aucun script ni fichier Lua ne change. Remorque : 4 082 triangles (3 858 avant).
- `dev/blender/rendus_generateurs.py` (nouveau) : la maquette des quatre générateurs du jeu (version C de la page).
- Les 19 bancs `dev/test_*.lua` sont verts.

### Tests en jeu
Banc multijoueur de pz-modkit, le 19/12/2026, avec les six mods de la série et Deadhide. Un convoi neuf est posé par
le serveur dans un champ près du site (`S.placeConvoy`). Les trois modes sont filmés.
- ✅ Solo, partie neuve :
  - le générateur se voit sur le plateau ;
  - les trois peintures (sable, OTAN, vert) passent sur les deux véhicules ;
  - le joueur sort le générateur du coffre (3,1 s) et il disparaît du plateau ;
  - aucune erreur Lua du mod (une seule, d'une sonde d'essai).
- ✅ Serveur dédié (bob et alice), monde neuf :
  - les deux jeux voient le générateur ;
  - les peintures sont changées par le serveur, et bob les voit passer ;
  - alice prend le générateur au pied des rampes (transfert par le serveur, 2,4 s) : il disparaît chez bob et chez
    elle ;
  - 0 erreur Lua (un serveur dédié ne lit pas les traductions des mods : 3 lignes connues).
- ✅ Partie hébergée (admin et alice) : peintures changées par l'hôte, générateur pris par alice et disparu chez les
  deux ; 0 erreur Lua.
- Avant le choix, en solo : les caisses B et le générateur B vus en jeu au zoom normal, couvercle et coins visibles.

Reste : les images du convoi dans le README (`rendu_convoi.png`, `rendu_tracteur.png`) datent de la 0.6.0.
`dev/blender/rendus.py` montre aujourd'hui les portes de la cabine ouvertes ; elles seront refaites avec le modèle
du convoi.

## 0.6.6 — 19/12/2026 (plus de caisses militaires au bord du cratère)

Demande du joueur, le 19/12/2026 : plus de caisses militaires dans la zone du crash. Trois dispositions de 12 caisses
ont été posées en jeu, à l'endroit H, et montrées dans une page : A, éparpillées autour du cratère ; B, trois tas de
récupération ; C, un dépôt en rangées au pied du mirador. Trois contenus étaient proposés : vides, butin léger, ou le
lot complet des caisses du site. Choix du joueur : « le cas B avec un butin élevé ». Rien d'autre ne change dans le
camp.

### Ce qui change pour les joueurs
- Des tas de caisses de l'armée au bord du cratère, de 2 × 2 caisses (S : 2 caisses par tas). Taille L : trois tas,
  au nord-ouest, au nord-est et au sud-ouest de la soucoupe. M : deux tas, au nord-ouest et au sud-est. S : deux tas,
  au nord-ouest et au nord-est.
- Chaque caisse d'un tas a le lot complet des autres caisses du site, à tour de rôle : fusil d'assaut, pistolet et
  gilet pare-balles, ou tenue de combat complète. Un site L passe de 19 à 31 caisses (lots 1, 2 et 3 : 11, 10 et 10),
  un M de 9 à 17, un S de 4 à 8.
- Un site déjà construit reçoit ses tas une fois, au premier chargement de la zone. Une case où un joueur a construit
  ou posé un meuble reste comme elle est ; une caisse prise par un joueur ne revient pas.

### Technique
- `shared/KnoxVisitor/KV_SiteLayouts.lua` : 4, 8 et 12 caisses `pile = true` en fin de liste des tailles S, M et L ;
  les caisses d'avant gardent leur lot.
- `shared/KnoxVisitor/KV_SitePlan.lua` : la caisse d'un tas garde `pile` dans le plan.
- `server/KnoxVisitor/KV_SiteServer.lua` :
  - `S.processSquare` marque la case d'un tas (`KV_pile`) quand il la construit ;
  - une case construite par une version d'avant (marque `KV_sq`) reçoit sa caisse par `S.addPileLate`, une seule fois
    (`KV_pile`), si `S.pileSquareFree` la trouve libre : pas d'objet solide, pas de véhicule. Sont acceptés le sol, un
    objet par terre (`IsoWorldInventoryObject`) et un objet du site qui ne bloque pas. Une case occupée est marquée
    sans caisse ;
  - journal : `site: 1 pile crate(s) added at X,Y (square built before 0.6.6)`, ou `square X,Y of a crate pile is
    taken, left as it is`.
- `docs/images/plan_site_*.png` : plans S, M et L redessinés avec le code de la 0.6.6
  (`docs/outils/readme/images_readme.py plans`).
- `dev/test_site.lua` (60 cas) :
  - « finition » : les caisses des tas sont toutes posées dans les 27 plans, en miroir, en véhicules et dans les
    4 rotations, avec les trois lots ;
  - nouveau cas « tas de caisses (0.6.6) » : un site neuf pose ses 12 caisses et marque leurs cases. L'endroit H,
    construit sans les tas puis rechargé par la 0.6.6, reçoit 10 caisses : la case d'un joueur et une case bloquée
    sont gardées, et rien n'est reposé au chargement suivant ;
  - 11 mutations nouvelles, toutes tuées. Les autres bancs `dev/test_*.lua` sont verts.

### Tests en jeu
Banc multijoueur de pz-modkit, le 19/12/2026, avec les six mods de la série et Deadhide. Les trois modes sont filmés.
- ✅ Partie hébergée (admin et alice), le monde de l'aperçu, construit avant la 0.6.6 (endroit H, taille L) :
  - au chargement, le serveur ajoute les 12 caisses des tas (12 lignes au journal) ;
  - le serveur et les deux jeux voient une caisse sur chacune des 12 cases, avec 9 à 11 objets (4 caisses de chaque
    lot) ; les trois lots sont ouverts dans la fenêtre du butin ;
  - un objet posé par terre est bien parmi les objets de sa case (`getObjects`), et `S.pileSquareFree` accepte la case ;
  - 0 erreur Lua.
  - Le préfixe du journal était écrit deux fois (`site: site:`) : corrigé, puis contrôlé dans `test_site`.
- ✅ Serveur dédié (bob et alice), monde neuf (endroit H, taille L) :
  - le site se construit avec ses 12 caisses en tas, toutes marquées. Le plan compte 31 caisses (lots 1, 2 et 3 :
    11, 10 et 10), dont 4 de chaque lot dans les tas ;
  - le serveur et les deux jeux voient les 12 caisses avec leur lot ; aucune ligne « added » au journal ;
  - `LoadGridsquare` relancé sur les 12 cases : rien n'est reposé ;
  - 0 erreur Lua (un serveur dédié ne lit pas les traductions des mods : 3 lignes connues).
- ✅ Solo, partie neuve (site L à 11440,8416, tourné autrement que H) :
  - 12 caisses en tas, marquées, 31 caisses en tout (11, 10, 10) ; les trois lots ouverts dans la fenêtre du butin ;
  - zone déchargée (personnage à 3 000 cases) puis rechargée depuis la sauvegarde : une caisse par case, contenu
    intact, rien de reposé ;
  - 0 erreur Lua. Une ligne du jeu (`ImportedSkeleton.collectBoneFrames`, `F_ALICE_PackODD`) arrive quand les soldats
    du site apparaissent, avant toute caisse : elle ne vient pas du mod.

## 0.6.5 — 19/12/2026 (plus de grillage sous les rampes baissées du convoi du site)

Vu sur le banc multijoueur de pz-modkit le 19/12/2026 : à l'endroit H, les rampes baissées de la remorque du site
traversaient le cordon de grillage et le vantail plié du portail. Trois solutions ont été montrées en jeu dans une page :
A, retirer ce qui est sous les rampes ; B, garer le convoi 5 cases plus à l'est, l'arrière dans l'entrée ; C, le reculer
de 3 cases. Choix du joueur : « Go pour le A ». B et C n'auraient changé que les sites neufs : un monde déjà commencé
garde sa remorque où elle est. Rien d'autre ne change : le convoi, sa place, son chargement et le reste du camp.

### Ce qui change pour les joueurs
- Un site neuf ne pose plus rien sous les rampes baissées : ni grillage, ni sacs de sable, ni gabion, ni panneau.
- Un site déjà construit perd une fois ces morceaux du camp, au premier chargement de sa remorque, si elle est encore à
  sa place. Ce qu'un joueur a construit là reste. Selon l'endroit, ce sont le grillage, le vantail plié du portail ou un
  muret de sacs de sable.

### Technique
- `shared/KnoxVisitor/KV_SitePlan.lua` : `P.RAMP_LANDING` (3) rangées derrière la voie du convoi, sur ses 4 colonnes,
  réservées `ramps` (convoi en véhicules, voie nord-sud) : aucun objet, aucun bord, aucun poteau ; `plan.convoy.landing`
  donne ces cases. Un panneau dont une case tombe dessus n'est pas posé.
- `server/KnoxVisitor/KV_SiteServer.lua` : `S.clearRampLanding(remorque)` retire des cases de `plan.convoy.landing` les
  objets `KV_site` du grillage heras, des sacs de sable, des gabions et des panneaux (`S.rampLandingSprites`), si le
  pied des rampes tombe sur la réserve à une case près (`S.rampLandingSquares`). Il marque ensuite la remorque
  (`KV_rampLanding`, envoyé aux joueurs). Remorque déplacée ou case pas encore chargée : rien de marqué, nouvel essai au
  chargement suivant. Journal : `convoy: N fence piece(s) removed under the ramps of trailer ID`.
- `shared/KnoxVisitor/KV_ConvoyCargoPart.lua` : `P.fillOnce` l'appelle après `S.refitOldConvoy`.
- `dev/test_site.lua` (59 cas) :
  - « piste libre » : chacun des 54 plans L comparé avec et sans la réserve ; seuls des morceaux du cordon
    disparaissent, et seulement sur la réserve (204 morceaux sur les 18 plans en véhicules) ;
  - nouveau cas « rampes et cordon (0.6.5) » : l'endroit H construit sans la réserve, puis rechargé par la 0.6.5
    (13 morceaux retirés, une seule fois ; objet d'un joueur gardé ; remorque déplacée laissée) ;
  - 15 mutations nouvelles, toutes tuées. Les autres bancs `dev/test_*.lua` sont verts.

### Tests en jeu
Banc multijoueur de pz-modkit, le 19/12/2026, avec les six mods de la série et Deadhide. Les trois modes sont filmés.
- ✅ Partie hébergée (admin et alice), le monde de l'aperçu, construit avant la 0.6.5 (endroit H) :
  - au chargement de la remorque, le serveur retire 13 morceaux du cordon et marque la remorque (journal :
    `convoy: 13 fence piece(s) removed under the ramps of trailer 254`) ;
  - sur les 12 cases sous les rampes, le serveur et les deux jeux ne comptent plus aucun morceau ; le reste du cordon
    est là ;
  - rampes relevées puis baissées : elles tombent sur un sol libre ;
  - 0 erreur Lua du mod (deux erreurs viennent des sondes du banc).
- ✅ Serveur dédié (bob et alice), monde neuf (endroit H) :
  - le site construit par la 0.6.5 ne pose rien sur les 12 cases (serveur et deux jeux) ;
  - la remorque est marquée sans rien retirer : aucune ligne au journal ;
  - rampes baissées, relevées, baissées ; 0 erreur Lua.
- ✅ Solo, partie neuve (endroit D, convoi tourné vers l'ouest) :
  - réserve de 12 cases vide ; la remorque est reconnue à sa place et marquée ;
  - rampes baissées, relevées, baissées ; 0 erreur Lua.

## 0.6.4 — 18/12/2026 (le chargement de la remorque se fouille au pied des rampes ; touche V au pied des rampes)

Publiée sur GitHub le 18/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.5.12.

Trouvé par le joueur pendant ses essais à la main du convoi (banc multijoueur de pz-modkit, 18/12/2026). D'abord, il
n'arrivait pas à refermer les rampes une fois au sol : au pied des rampes baissées, la touche V n'ouvrait aucun menu
(le jeu n'y trouve aucun véhicule : les rampes baissées dépassent la forme de la remorque). Ensuite, « Le coffre de
la remorque ne fonctionne pas ?? » : il se fouillait seulement le long du flanc gauche, à hauteur de la soucoupe,
parce qu'en multijoueur le jeu refuse de déplacer un objet d'un véhicule à plus de 5 cases de son centre. Son choix :
« le coffre devrait être au niveau des rampes ». Le chargement se fouille donc à l'arrière, et en multijoueur c'est le
serveur qui déplace ses objets. Rien ne change pour le contenu du chargement, ni pour un monde déjà commencé : le
convoi garde sa place, ses rampes et ce qu'il transporte.

### Ce qui change pour les joueurs
- Touche **V** au pied des rampes baissées : le menu de la remorque s'ouvre (**Relever les rampes**).
- Le chargement (« Remorque ») se fouille à l'arrière : au pied des rampes et au bout du plateau, là où on les baisse,
  toujours avec au moins une rampe baissée. Il ne se fouille plus sur le flanc.
- Les rampes baissées, la fenêtre du butin s'ouvre sur le chargement. Le texte « Le chargement se fouille sur le
  flanc… » disparaît. « Le chargement est fermé… » n'est plus dit au joueur qui vient baisser les rampes.
- Le menu des rampes s'ouvre seulement à l'arrière (5 cases du pied des rampes), plus le long du flanc.
- Multijoueur : prendre ou ranger un objet du chargement fait le geste du jeu, puis le serveur déplace l'objet. Le
  chargement s'échange seulement avec l'inventaire du joueur et les sacs qu'il porte : vers le sol ou un autre
  meuble, « Le chargement s'échange seulement avec votre inventaire. » (nouveau texte, 9 langues). Deux joueurs qui
  prennent le même objet : un seul l'a.
- Solo : le transfert du jeu, comme avant.
- Un refus dit avant le geste s'affiche enfin : vers le sol, rampes qui bougent, convoi qui roule… Le chargement
  s'arrêtait sans un mot ; les rampes aussi, pour un refus pendant que le joueur se tourne vers la remorque (depuis la
  0.6.1 ; un refus juste après la marche avait déjà son texte).

### Technique
- `scripts/KnoxVisitor/KV_Convoy.txt` : l'area `TruckBed` passe du flanc gauche (`1.95 -0.80 0.70 2.60`) à l'arrière
  (`0.0 -9.30 3.60 2.80`) : elle contient l'area `KV_RampFoot`, va jusqu'au bout du plateau et ne touche aucune roue.
- `shared/KnoxVisitor/KV_ConvoyRamps.lua` : `R.AREA_AT`, `R.CARGO_COMMAND`, `R.CARGO_REPLY`, `R.CARGO_REACH` (3 cases),
  `R.MSG.inventory` ; `R.MSG.cargoSide` retiré.
- `client/KnoxVisitor/KV_ConvoyRampsClient.lua` : `RC.installPick` enveloppe `ISVehicleMenu.getVehicleToInteractWith`
  (le véhicule du jeu d'abord ; sinon la remorque dont le joueur, à pied, est dans la zone du coffre ou à 2,5 cases du
  pied des rampes) ; `RC.showTrunk` ouvre la fenêtre du butin sur le coffre à la fin d'un abaissement ;
  `RC.handlingRamps` ; menu à 5 cases du pied des rampes seulement (`R.near`).
- `client/KnoxVisitor/KV_ConvoyCargoClient.lua` (nouveau) : en multijoueur, `ISInventoryTransferAction.new` enveloppée ;
  un transfert avec le coffre d'une de nos remorques devient l'action `KV_ConvoyCargoTransfer` (geste du jeu, puis
  demande `convoyCargo` au serveur, fin à sa réponse, arrêt sans réponse en 5 s).
- `server/KnoxVisitor/KV_ConvoyCargoServer.lua` (nouveau) : vérifie (convoi arrêté, rampe baissée, joueur à pied à
  3 cases au plus du centre de la zone, objet encore là, ni porté ni favori pour ranger, place) puis déplace l'objet
  comme `ISTransferAction:transferItem` et répond `convoyCargoDone`.
- `Translate/*/IG_UI.json` : `IGUI_KV_RampsCargoSide` remplacée par `IGUI_KV_CargoInventory`.
- Le jeu retire une action que son `isValid` refuse avant son début **sans appeler `stop()`** (mesuré en jeu le
  18/12/2026 : `isValid` appelé deux fois, puis plus rien). Le texte du refus partait dans `stop()`, jamais appelé :
  l'action du chargement et celle des rampes le disent maintenant dans `isValid` quand elles n'ont pas commencé
  (`self.started`), et dans `stop()` après. Le jeu ne demande `isValidStart` qu'à une action qui en suit une autre
  dans la file (`ISTimedActionQueue:onCompleted`) : celui des rampes, après la marche, couvrait ce moment-là seulement.
  pz-modkit 0.5.119 signale ce cas (`action-refusal-text`).
- `dev/test_rampes.lua` mis à jour (18 cas, 116 mutations sur 116) ; `dev/test_coffre.lua` nouveau (11 cas, 56
  mutations sur 56 : serveur et deux joueurs avec leurs objets, jamais un objet en double). Les deux bancs retirent
  maintenant, comme le jeu, une action refusée avant son début sans appeler `stop()`.

### Tests en jeu
Banc multijoueur de pz-modkit, le 18/12/2026, avec les six mods de la série et Deadhide. Les trois modes sont filmés.
- ✅ Serveur dédié (bob et alice) :
  - V au pied des rampes relevées : **Abaisser** ; baissées : **Relever** (au bout du plateau, le jeu ne trouve aucun
    véhicule ; notre choix trouve la remorque) ;
  - l'abaissement fini, la fenêtre du butin s'ouvre sur le chargement ;
  - une boîte de .308 prise puis rangée (0,8 s, le serveur note qui a pris quoi), un marteau équipé depuis le
    chargement ;
  - vers le sol : refusé, rien ne bouge, et le texte s'affiche ;
  - la même pomme prise par les deux joueurs : un seul l'a ;
  - le serveur et les deux jeux voient les mêmes objets ; 0 erreur Lua.
- ✅ Partie hébergée (admin et alice) : les mêmes gestes. La pomme est prise par les deux jeux à 2 ms d'écart :
  admin l'a, alice non, et le serveur et les deux jeux comptent les mêmes 9 objets. 0 erreur Lua.
- ✅ Solo : abaisser, fenêtre du butin, prendre, ranger, équiper (transfert du jeu, 1 s) ; 0 erreur Lua.

Reste, depuis la 0.6.1 (pas changé ici) : au convoi du site du crash, l'arrière de la remorque touche le cordon de
grillage. On atteint le pied des rampes du côté du convoi (essayé en hébergé : la marche arrive, les rampes s'abaissent,
le chargement s'ouvre), mais les rampes baissées traversent le grillage.

## 0.6.3 — 18/12/2026 (la Lame se vide au bon rythme quand le serveur accélère le temps)

Publiée sur GitHub le 18/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.5.12.

Trouvé pendant la campagne d'essais de la série Knox et de Deadhide (banc multijoueur de pz-modkit, 18/12/2026), en
mesurant d'abord le Ray Saber : quand le temps du serveur va vite (tous les joueurs endormis, ou un administrateur
qui l'accélère), le jeu saute des appels de la minute de jeu. Mesuré : 93,9 % des minutes sur un serveur dédié à ×40,
et de 92 à 97 % pendant les essais de la Lame, solo compris. La Lame perdait une minute de charge par appel : une
minute sautée ne comptait pas. Pire, l'écart de deux minutes passait pour un allumage, et la lame recevait une minute
de recharge. À ×40, elle tenait ainsi environ 10 % plus longtemps que l'option (calcul). À vitesse normale, aucun
appel n'est sauté : rien ne change.

### Ce qui change pour les joueurs
- Allumée, la Lame se vide en 60 minutes de jeu (l'option), même quand le serveur accélère le temps ; elle ne gagne
  plus de recharge tant qu'elle reste allumée.
- Rien ne change à vitesse normale, ni pour la recharge d'une lame éteinte.

### Technique
- `server/KnoxVisitor/KV_BladeServer.lua` (`everyMinute`) : l'heure de chaque lame vue allumée en main est notée
  (`litAt`). Au passage suivant, la lame perd le temps écoulé depuis, arrondi au millième de minute, de 0 à 10 minutes
  (`BS.MAX_MINUTES_PER_CALL`). Une lame qu'on vient d'allumer, pas encore vue allumée, garde le calcul d'avant :
  recharge comptée jusqu'à la minute d'avant, puis une minute. Une lame éteinte, rangée ou posée sort de la table.
- `shared/KnoxVisitor/KV_Blade.lua` (`drainMinute`) : nouveau paramètre `minutes` ; sans lui, le calcul d'avant.
- `dev/test_blade.lua` : un cas (31 minutes avec un appel sauté sur trois, un trou de 20 minutes compté 10, lame
  éteinte 5 minutes puis rallumée) et quatre mutations (12 cas, 47 mutations sur 47).
- La leçon est gardée dans pz-modkit 0.5.104 (skill `mp-test` : effets « par minute » sur un serveur rapide).

### Tests en jeu
- ✅ Serveur dédié (bob et alice, les 6 mods), temps à ×40 : 26 minutes de charge perdues en 25,4 minutes de jeu, pour
  92,5 % des appels. Une lame vidée s'éteint, puis se recharge à 1/120 par minute. La charge arrive chez bob : 0,500
  chez lui, une minute après 0,517 au serveur. C'était ⏳ depuis la 0.5.2. Filmé.
- ✅ Partie hébergée (admin et alice), ×40 : 24 minutes en 24,4 minutes de jeu, pour 92,3 % des appels ; charge reçue
  par l'hôte. Filmé.
- ✅ Solo, ×40 : 24 minutes en 24,3 minutes de jeu, pour 97,0 % des appels (le solo saute aussi des minutes). Filmé.
- Aucune erreur Lua du mod, ni sur le serveur ni dans les jeux.

## 0.6.2 — 17/12/2026 (le tracteur d'un vieux convoi garde l'usure de son moteur)

Publiée sur GitHub le 17/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.5.12.

Trouvé pendant la campagne d'essais de la série Knox et de Deadhide (banc multijoueur de pz-modkit, 17/12/2026) : un
monde commencé en 0.5.12, rechargé en 0.6.1. Le tracteur d'un convoi d'avant la 0.6.0 est remplacé par le M1070 neuf,
qui reprend ce qu'avait l'ancien : objets, contenu des coffres, essence, peinture, clé… Mais l'état des pièces qui ne
portent jamais d'objet (moteur, chauffage, habitacle, gyrophare) n'était pas recopié : un moteur usé à 63 % repartait
à 100 %. Les autres pièces (pneus, sièges, portes, capot, batterie) gardaient déjà le leur. Rien ne change pour un
convoi posé en 0.6.0 ou après, ni pour un convoi déjà remplacé.

### Ce qui change pour les joueurs
- Un tracteur d'avant la 0.6.0, remplacé au chargement, garde l'usure de son moteur, de son chauffage, de son
  habitacle et de son gyrophare.

### Technique
- `server/KnoxVisitor/KV_SiteServer.lua` (`giveState`) : l'état est recopié aussi quand la pièce n'accepte aucun objet
  (`getItemType()` nil ou vide, le test de `media/lua/server/Vehicles/Vehicles.lua`) ; une pièce démontée par un joueur
  reste démontée, sans état recopié.
- `dev/test_radio.lua` : un cas (moteur 63, chauffage 40, batterie démontée) et deux mutations (13 cas, 17 mutations
  sur 17).
- La contenance de la benne d'un tracteur remplacé change avec l'état de sa pièce (dédié : 40 avant, 27 après, pièce à
  60 %) : c'est le calcul du jeu quand une pièce est reposée, rien n'est perdu ; pas changé.

### Tests en jeu
- ✅ Serveur dédié (bob et alice, les 6 mods) : monde de la 0.5.12, moteur mis à 63 et chauffage à 40, rechargé en
  0.6.2 : tracteur avancé de 4 cases et attelé, 63 et 40 sur le serveur et chez bob (fenêtre de mécanique filmée) ;
  objets et essence recopiés comme avant.
- ✅ Partie hébergée (admin et alice) : la même chose, 63 et 40 chez l'hôte et chez alice ; aucune erreur.
- ✅ Solo : le banc ne recharge pas une partie solo (partie neuve à chaque fois) ; `dev/test_site.lua` et
  `dev/test_radio.lua` couvrent le remplacement.

## 0.6.1 — 17/12/2026 (rampes de la M1000, coffre de 200 en multijoueur, roue de secours, cheminée, générateur, radio amateur, banquette à 4 places, fenêtre de mécanique, jerrycan, gyrophare, treuil, capot, marque de la Zone Juliette sur la carte)

Publiée sur GitHub le 17/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.5.12.

Les rampes de la semi-remorque M1000 étaient dessinées relevées, sans pouvoir bouger. Elles s'abaissent maintenant
une par une, et le coffre de la remorque ne s'ouvre que si une rampe est baissée. Choix du joueur (16/12/2026) :
mouvement B (la gauche, puis la droite, 1,5 s chacune), icône de porte, sons C, coffre de 200. Un convoi neuf arrive
avec la rampe gauche baissée. Un convoi déjà posé dans un monde garde ses deux rampes relevées : rien ne change pour
lui avant qu'un joueur les abaisse.

**Coffre et multijoueur** (trouvé au banc le 16/12/2026, en essayant le générateur visible) : en multijoueur, le jeu
refuse tout transfert d'objet d'un conteneur de véhicule quand le joueur est à plus de 5 cases du centre du
véhicule. Mesuré : 4,87 cases accepté, 5,21 refusé, sur le serveur comme chez le joueur. Le refus est muet : l'objet
ne bouge pas, sans message. Le pied des rampes est à 10 cases du centre de la remorque : le coffre qu'on devait y
fouiller (choix du 16/12) ne pouvait rien rendre en multijoueur. En 0.6.0 déjà, le coffre du flanc gauche allait de
4,2 à 5,8 cases : selon l'endroit où l'on se tenait, rien ne sortait. Le coffre se fouille donc sur le **flanc gauche,
à hauteur de la soucoupe** (3,1 cases au plus) ; les rampes se manœuvrent toujours à leur pied ; la règle « coffre
ouvert si une rampe est baissée » reste. Le solo n'avait pas ce défaut.

**Corrections d'avant l'essai du joueur** (deuxième brainstorm du convoi, choix du joueur du 17/12/2026 : corrections
F1 à F4 et réponse Q4) : la traction du treuil est protégée, aucun refus n'est plus muet, un câble d'une autre
session ne se dessine plus, et le treuil suit les options de remorquage du serveur ; la paire du convoi se rattelle
toujours. Le banc en jeu a trouvé deux défauts de plus, corrigés : un joueur invisible pour les autres pouvait
s'asseoir dans le véhicule tiré sans que la traction s'arrête, et un jeu qui ne tenait plus le véhicule le déplaçait
encore chez lui seul (4 cases d'écart).

**Essai filmé du 17/12/2026 au soir** (solo sur le banc, joué par des sondes comme un joueur : menus, marche, actions).
Il a trouvé deux défauts du treuil, corrigés. Le premier est celui que le joueur avait vu en reculant vers une épave :
le treuil devait s'arrêter à 4 cases de lui, mais l'arrière du tracteur est à 4,3 cases du treuil, et le jeu compte
une case comme touchée dès que le tracteur en couvre une partie. Une traction menée jusqu'au bout finissait donc
toujours sur « Le véhicule bute », contre le tracteur lui-même, et jamais sur « tout près ». Le second : retirer
une seconde après la fin d'une traction était refusé avec « Le treuil tourne déjà. », treuil arrêté.

Le câble C a ensuite **figé le jeu** dès le début d'une traction, pendant son essai filmé. Pour faire défiler les
torons, le dessin prenait le reste de la division de l'horloge du jeu (en millisecondes, plus de mille milliards) :
l'opérateur `%` du Lua du jeu (Kahlua) se trompe dès que le quotient dépasse 2^31 (mesuré en jeu :
`2.5e9 % 3.5` donne 1, `1e10 % 3.5` donne près de 2,5 milliards), et la boucle des torons partait pour des milliards
de tours. Le reste se calcule maintenant avec `math.floor`, sur une horloge ramenée à une minute, et la boucle est
bornée.

**La marque de la Zone Juliette sur la carte** : un joueur a trouvé qu'elle ne se voyait pas assez. Le « ! » vert
rétrécissait avec le zoom et disparaissait dès qu'on dézoomait : à la carte du comté, il ne restait ni symbole ni
note. Trois versions ont été essayées au banc (captures à trois zooms, zone visitée ou non) ; choix du joueur
(17/12/2026) : C, sans clignotement, anciennes marques refaites.

### Ce qui change pour les joueurs

- **Marque de la Zone Juliette** : un « ! » rouge et la note « Zone Juliette » en rouge, qui gardent la même taille
  à tous les zooms, dans un cercle rouge de 40 cases autour du camp (jamais plus petit que 36 pixels, il ne clignote
  pas). Les marques vertes déjà posées dans une partie sont refaites en rouge dès le chargement ; une marque que le
  joueur a recolorée est laissée telle quelle. Effacer la note efface aussi le cercle.
- **Abaisser les rampes / Relever les rampes** : deux choix du menu radial de la remorque, à 5 cases au plus de
  l'arrière. Le personnage marche jusqu'au pied des rampes. Les rampes bougent l'une après l'autre (gauche puis
  droite pour abaisser, droite puis gauche pour relever), 1,5 s chacune, et tous les joueurs proches voient le même
  mouvement.
- **Sons** : chaîne décrochée, grincement de la charnière, puis choc de la rampe au sol, qui attire les zombies à
  environ 8 cases. Pour relever : grincement, puis chaîne accrochée.
- **Le coffre** (« Remorque ») s'ouvre seulement quand une rampe est baissée. Il se fouille debout le long du flanc
  gauche de la remorque, à hauteur de la soucoupe ; il apparaît alors dans la fenêtre du butin, et disparaît quand
  les rampes sont relevées. Sa capacité passe de 100 à **200** (160 quand la pièce est très abîmée). En multijoueur,
  on peut enfin en sortir les objets (voir plus haut).
- **Le générateur se voit sur le plateau** tant qu'il est dans le coffre (entre les caisses et les rampes) ; quand un
  joueur l'a pris, il disparaît pour tout le monde, et il revient si quelqu'un remet un générateur dans le coffre.
  C'est un petit groupe électrogène rouge dans un cadre noir, le même dans les trois livrées.
- **Roue de secours** : le tracteur porte une vraie roue de secours sur son flanc droit (même pneu que les roues),
  qu'on démonte avec une clé en croix et Mécanique 1, puis qu'on remonte ou qu'on met sur une roue. Démontée, il
  reste son support peint, avec le plateau d'acier clair et la tête rouillée (version C). Un tracteur posé avant la
  0.6.1 reçoit la sienne une seule fois. Elle ne se gonfle pas en place : le jeu ne sait gonfler qu'un pneu de roue.
- **Cheminée** : la cheminée derrière la cabine est le modèle du pot d'échappement ; démonté, il n'en reste que le
  tronçon du bas. Ses couleurs sont les mêmes dans les trois livrées (plus sombre que la caisse en sable).
- **Radio amateur** : la radio de bord du tracteur est une radio amateur (Radioamateur Premium Technologies, 10 à
  500 MHz, portée 7 500 cases), et non plus un poste FM. Allumée et réglée sur 243,0 MHz, elle fait entendre la balise
  du copilote : le « chaud et froid » s'affiche au conducteur comme au passager, et la fenêtre de discussion montre
  l'émission. La radio de bord de tout véhicule qui en a une (police, pompiers) compte aussi. Un tracteur posé avec la
  0.6.0 reçoit la radio amateur à la place de son poste FM, une fois ; une radio enlevée par un joueur n'est pas
  rendue.
- **Rouler rampes baissées** : le conducteur lit « Rampes baissées : relevez-les avant de rouler. ». À partir de
  3 km/h, il lit aussi « Les rampes raclent la route ! ». Le raclement s'entend, et il attire les zombies à 10 cases.
- **Refus**, écrits au-dessus du personnage : « Arrêtez d'abord le convoi. », « Les rampes bougent encore. »,
  « Approchez-vous de l'arrière de la remorque. ».
- **Fenêtre de mécanique** : deux pièces de carrosserie, « Rampe gauche » et « Rampe droite », qu'on ne peut pas
  démonter ; la « Roue de secours » dans les pneus.
- **Le tracteur dessiné dans la fenêtre de mécanique** : à gauche de la liste, le schéma du M1070 vu de dessus, comme
  pour les véhicules du jeu, au lieu d'un cadre vide. Chaque pièce prend la couleur de son état (vert à rouge) et
  clignote en rouge une fois démontée ; la souris sur une pièce la nomme et la choisit dans la liste. La roue de
  secours et l'essieu du milieu (« Essieu du milieu », traduit dans les 9 langues) ont leur dessin.
- **Banquette de l'équipage : 4 places** au lieu de 2. Les deux places de plus sont sur la banquette derrière les
  sièges ; chacune se prend par la porte avant de son côté (porte ouverte, déverrouillée s'il le faut), et l'on passe
  d'une place à l'autre comme dans une voiture. Chaque place a son siège dans la fenêtre de mécanique (« Siège arrière
  gauche / droit »), et l'on peut y dormir. Un tracteur déjà posé reçoit les deux sièges au chargement.
- **Gyrophare** : le gyrophare orange du toit de la cabine s'allume. Assis dans le tracteur, menu radial
  « Gyrophares », puis la molette de la fenêtre « Contrôle des gyrophares » du jeu (3 rythmes) : la lentille
  clignote en orange et éclaire en orange le tracteur et le sol autour, chez tous les joueurs. Comme la rampe des
  véhicules de police, il tire sur la batterie moteur arrêté. La sirène est celle du jeu, avec ses 4 boutons dans la
  même fenêtre : on l'entend de loin, et les zombies aussi (elle les attire, comme celle d'une voiture de police). Un
  tracteur déjà posé a son gyrophare et sa sirène dès le chargement.
- **Un jerrycan au point de carburant** : sur un site neuf, un jerrycan attend au pied des fûts du point de carburant
  (camp L) et de ceux du poste d'écoute, avec 0 à 5 L d'essence. Un site déjà posé dans un monde n'en reçoit pas.
- À la construction du site, les épaves que le jeu a posées au pied des rampes sont enlevées, comme celles de la sortie.
- **Le treuil du tracteur** tire les véhicules hors de la route : les épaves comme les véhicules normaux. Menu radial
  d'un véhicule à moins de 20 cases du treuil : « Accrocher le câble du treuil » (le personnage va au bout du véhicule
  le plus proche du tracteur). Puis, moteur du tracteur en marche, près des commandes (flanc gauche, derrière la
  cabine) : « Treuil : tirer le véhicule ». Le véhicule glisse vers le tracteur, 5 cases par traction à 0,8 case
  par seconde, et s'arrête à 6 cases du treuil (un peu plus d'une case derrière le tracteur) ou contre un obstacle
  (mur, arbre, autre véhicule, personne). « Décrocher le câble du treuil » aux commandes ou au bout du véhicule. Le câble se voit chez tous
  les joueurs ; le treuil qui tourne s'entend et attire les zombies à 20 cases. Le tracteur et la remorque ne se tirent
  pas. Un câble ne reste pas accroché d'une partie à l'autre.
- **Le câble ressemble à un câble** (remarque du joueur, puis son choix du 17/12/2026 : version C « tressé, avec
  crochet », entre trois versions montrées en jeu) : il va du treuil au rouleau du bout du châssis, puis descend vers
  le véhicule. Lâche, il pend jusqu'à toucher la route ; il se tend pendant la traction, et ses torons défilent vers
  le treuil. Son ombre est au sol, et un crochet est dessiné au bout. Avant, c'était un trait droit et sombre du
  treuil au crochet, en travers du plateau.
- **Retirer tout de suite** : à la fin d'une traction, le même joueur peut tirer encore aussitôt. Un autre joueur
  attend toujours la fin de la traction en cours (« Le treuil tourne déjà. »).
- **Le treuil ne sert que tracteur seul** (choix du joueur du 17/12/2026 : attelé, le câble passerait par la
  remorque) : détachez d'abord la remorque M1000 (« Détacher » au menu radial du tracteur). Avec un tracteur attelé,
  « Accrocher » et « Tirer » restent au menu mais sont refusés avec « Détachez d'abord la remorque du tracteur. ».
- **Une traction protégée** : elle s'arrête, et le dit, si quelqu'un monte dans le véhicule tiré (« Quelqu'un est
  dans ce véhicule. »), si le tracteur roule (« Arrêtez d'abord les véhicules. »), si le joueur
  s'éloigne des commandes (« Approchez-vous des commandes du treuil. ») ou si le véhicule n'avance plus (« Le
  véhicule n'avance plus : le treuil s'arrête. », quand il est coincé ou que le jeu du joueur ne le tient plus). Un
  joueur qui s'assoit au volant du véhicule tiré le garde : le serveur ne le lui reprend pas. Un joueur qui quitte la
  partie pendant une traction ne bloque plus le treuil.
- **Aucun refus muet** : chaque arrêt dit pourquoi, une seule fois (le même texte n'est pas redit dans la seconde et
  demie). Marche impossible : « Impossible de se frayer un chemin jusqu'au bout du véhicule. » ou « … jusqu'aux
  commandes du treuil. », et pour les rampes le texte du jeu (« Impossible de se frayer un chemin vers la
  remorque. »). Rampes demandées convoi en marche : « Arrêtez d'abord le convoi. » tout de suite ; action arrêtée en
  route (convoi qui démarre, joueur trop loin) : sa raison.
- **Le chargement se trouve** : « Abaisser / Relever les rampes » sont aussi au menu radial près de la zone du coffre
  (le personnage marche jusqu'au pied des rampes) ; dans cette zone, rampes relevées, le joueur lit « Le chargement est
  fermé : abaissez une rampe, à l'arrière. » (une fois par entrée) ; à la fin d'un abaissement, « Le chargement se
  fouille sur le flanc de la remorque, côté conducteur. ».
- **Câble d'une autre partie** : un câble dont le crochet est plus loin que la longueur du câble (ancien id de
  véhicule, après un redémarrage) n'est ni dessiné ni entendu ; le son « accroché » n'est joué que pour un câble posé
  sous les yeux du joueur, pas pour un tracteur qui arrive avec le sien.
- **Options du serveur** : le treuil suit les options de remorquage du serveur, comme le menu du jeu
  (`DisableVehicleTowing`, `DisableTrailerTowing`, `DisableBurntTowing`) : « Ce serveur interdit de remorquer ce
  véhicule. ». En solo, rien n'est interdit. Le tracteur et la remorque du convoi, eux, se rattellent toujours (une
  M1000 dételée sur un serveur qui interdit le remorquage aurait été perdue) : la tranche « Atteler » du jeu reste à
  leur menu, pour eux seuls.
- **Le capot s'ouvre** : le capot du tracteur se lève en deux volets, depuis une bande fixe au milieu du dessus,
  quand on l'ouvre au menu radial (« Ouvrir le capot ») ou depuis la fenêtre de mécanique, et se referme de même.
  Dessous, on voit le moteur et la baie. On peut le démonter (clé à molette, Mécanique 3), comme celui d'une voiture.
  Comme pour les voitures du jeu, fermer la fenêtre de mécanique referme le capot qu'elle a ouvert. En multijoueur,
  les autres joueurs voient le capot et les portières s'ouvrir et se fermer (le jeu ne le montre qu'à celui qui fait
  le geste). Le numéro « 07 », qui était peint sur les flancs du capot, est maintenant sur le pare-chocs avant, à
  droite de la plaque OVERSIZE LOAD. Un tracteur déjà posé a son capot animé dès le chargement.

### Technique

- Marque de la carte, version C : `client/KnoxVisitor/KV_SiteClient.lua`. `Site.markMap` pose le symbole et la note
  en rouge (`Site.MAP_RED`), à taille fixe (`setApplyZoom(false)`), au même point (ancres en bas et en haut).
  `Site.refreshRing` pose le cercle (`getMarkersAPI():addGridSquareMarker`, 40 cases, `setMinScreenRadius(36)`,
  `setBlink(false)`) autour de chaque note « Zone Juliette », après avoir retiré les siens ; appelée par
  `ISWorldMap.ShowWorldMap` (enveloppée une fois) : le jeu ne sauvegarde pas les marqueurs. `Site.upgradeMarks` refait
  les marques d'avant (note `IGUI_KV_MapNote` qui suit le zoom, 14 cases sous un `Exclamation` vert à moins de 3 cases)
  au premier `OnTick` après `OnGameStart`, à chaque ouverture de la carte et à la lecture du rapport ; multijoueur :
  une marque partagée est refaite seulement si `canClientModify`, puis `sendModifySymbol`. `dev/test_site.lua` :
  2 cas (58 en tout) et 20 mutations nouvelles.

- Câble du treuil, version C : `client/KnoxVisitor/KV_ConvoyWinchClient.lua`, `WC.draw` avec `WC.strand` (points
  d'un brin à l'écran, flèche en parabole, butée à 3 cm du sol, ombre au sol), `WC.rope` (acier, puis un toron en biais
  tous les 3,5 pixels au zoom 1, décalé avec le temps pendant la traction) et `WC.hook` ; épaisseur suivant le zoom
  (`getCore():getZoom`). Flèche : 2 % de la longueur tendu, 12 % lâche (1,4 m au plus). `W.ROLLER` (rouleau du bout
  du châssis, `shared/KnoxVisitor/KV_ConvoyWinch.lua`) ne sert qu'au dessin. Mesuré à l'essai : 119 à 120 images par
  seconde avec le câble dessiné.
- Câble C, gel du jeu : `WC.rest(a, b)` (`a - math.floor(a / b) * b`) remplace `%`, faux dans Kahlua dès que le
  quotient dépasse 2^31 ; la phase des torons se prend sur `WC.STRAND_PERIOD_MS` (une minute) de l'horloge, et la
  boucle des torons s'arrête à `WC.STRANDS_MAX` (2 000). `dev/test_treuil.lua` refuse tout `%` dans le code du treuil
  (commentaires et chaînes ignorés) et dessine le câble à l'heure réelle de l'horloge (1 797 526 210 000 ms).
- Treuil, après l'essai filmé : `W.CLOSE` passe de 4 à 6 cases (`shared/KnoxVisitor/KV_ConvoyWinch.lua`, calcul
  expliqué au-dessus de `W.KEY`). Le treuil est à 0,18 case derrière le centre du tracteur, son arrière à 4,28 cases
  du treuil ; `getVehicleContainer` compte une case comme couverte par le tracteur quand son centre est à moins de la
  demi-longueur plus 0,35 environ, et `WC.blocked` regarde 0,25 case plus loin : le contact venait vers 5,4 cases. Dans
  `server/KnoxVisitor/KV_ConvoyWinchServer.lua`, `WS.pull` : une traction finie qui attend encore sa seconde de remise
  (`endAt`) est close tout de suite quand le même joueur retire, sans rendre le véhicule que son jeu tient encore ; une
  traction « n'avance plus » (`stalled`) ou celle d'un autre joueur garde le refus.
- `dev/jdis.py` (lecteur du bytecode des méthodes du jeu, présent depuis la 0.1) est retiré du dépôt ; les mentions
  plus anciennes « lu avec `dev/jdis.py` » restent telles quelles (voir `docs/developper.md`).
- `shared/KnoxVisitor/KV_ConvoyRamps.lua` (nouveau) : réglages, état des rampes dans le ModData de la remorque
  (`KV_rampL`, `KV_rampR`), plan du mouvement, textes, test d'accès du coffre. Il contient aussi `R.keepCapacity`.
  Le jeu recalcule la capacité d'une pièce nommée `TrailerTrunk` à chaque changement d'état ou d'objet : il la ramène
  à l'état de la pièce, borné entre 80 et 100, quelle que soit la capacité du script. C'est mesuré au banc, et la
  remorque du jeu fait pareil. Le mod remet donc le double de cette valeur, sur le serveur et dans chaque jeu, sans
  rien envoyer sur le réseau.
- `server/KnoxVisitor/KV_ConvoyRampsServer.lua` (nouveau) : le serveur décide de chaque demande, dans cet ordre :
  convoi en marche, puis distance, puis rampes qui bougent encore. Il tient la vitesse de chaque convoi, parce
  qu'un véhicule conduit par un autre joueur lit 0 km/h. Il fait aussi le bruit pour les zombies.
- `client/KnoxVisitor/KV_ConvoyRampsClient.lua` (nouveau) : menu radial, action, animation et sons joués par chaque
  jeu, messages au conducteur. L'événement `OnRefreshInventoryWindowContainers` ajoute le coffre à la fenêtre du
  butin si le jeu ne l'a pas mis lui-même (il ne cherche les véhicules que sur les 3 × 3 cases autour du joueur).
- `client/KnoxVisitor/KV_ConvoyCargoView.lua` (nouveau) : montre ou cache, dans chaque jeu, le modèle de la pièce
  cachée `KV_CargoGenerator` selon qu'un générateur est dans le coffre ; appelé par la boucle des essieux
  (`KV_ConvoyAxle.lua`). Objet `KnoxVisitor.ConvoyCargoView` (`KV_Items.txt`, nommé dans les 9 langues), posé par
  init comme les essieux : le jeu ne dessine le modèle d'une pièce que si un objet y est installé.
- Modèle `KV_ConvoyGenerator` (nouveau, 216 triangles, fait de zéro dans `dev/blender/m1000.py`) : posé à mi-chemin
  entre le dos des caisses et l'avant des rampes relevées, jamais touché par elles pendant leur mouvement. Il est
  peint dans l'atlas de la remorque, que tout son jeu de fichiers suit (6 FBX et 5 planches refaits ensemble).
- `shared/KnoxVisitor/KV_ConvoySpare.lua` et `client/KnoxVisitor/KV_ConvoySpareClient.lua` (nouveaux) : la roue de
  secours donnée une fois aux vieux tracteurs (marque `KV_spare`), et les choix Gonfler / Dégonfler retirés de son
  menu (`setTireInflation(-1)` lève une exception du jeu).
- Radio amateur : le tracteur prend le gabarit `Radio_HAM` du jeu (`KV_Convoy.txt`, pièce `Radio` reprise avec `create`,
  `init` et `update`). `shared/KnoxVisitor/KV_ConvoyHam.lua` (nouveau) : au chargement, sur le serveur ou en solo, un
  objet que la pièce refuse (le poste FM de la 0.6.0) est remplacé par une `HamRadio1`, comme le jeu pose une radio
  (`setInventoryItem`, puis `Vehicles.InstallComplete.Radio`, qui règle l'appareil et envoie l'objet) ; sans marque, car
  une pièce vide ou une radio amateur ne sont pas touchées. `KV_SiteServer.lua`, `giveState` : le vieux poste FM d'un
  tracteur d'avant la 0.6.0 n'est plus recopié sur le neuf. `client/KnoxVisitor/KV_BeaconClient.lua`, `C.listening` : la
  radio de bord du véhicule où le joueur est assis compte (pièce `Radio`, objet posé, appareil allumé sur 243,0) ; le
  jeu envoie lui-même son réglage à tous les jeux.
- Fenêtre de mécanique : `client/KnoxVisitor/KV_ConvoyMechanics.lua` (nouveau) inscrit le tracteur dans les tables du
  jeu (`ISCarMechanicsOverlay.CarList`, préfixe `kvm1070_`, et un rectangle de survol par pièce dans `PartList`),
  ajoute les entrées de `KV_SpareTire` et `KV_MidAxle`, et ne touche à aucun autre véhicule. 28 images (263 × 600,
  blanc sur transparent, teintées par le jeu) dans `media/ui/vehicles/mechanic overlay/`, tirées du modèle du tracteur
  vu de dessus (50 px par case). Traduction `IGUI_VehiclePartKV_MidAxle` dans les 9 langues.
- Banquette : `KV_Convoy.txt`, tracteur à `seats = 4` avec le gabarit `PassengerSeat4` du jeu ; places `RearLeft` et
  `RearRight` sur la banquette de la cabine, prises par la porte avant de leur côté (porte, zone, position dehors).
  Une première version, sans position dehors comme la petite voiture à deux portes du jeu, cassait la reconnexion en
  multijoueur : un joueur qui quittait la partie assis à l'arrière revenait assis dans son jeu, mais dehors pour le
  serveur et pour l'autre joueur. Pièces `SeatRearLeft` / `SeatRearRight` (le jeu lit le siège quand on dort dans un
  véhicule). `shared/KnoxVisitor/KV_ConvoySeats.lua` (nouveau) : un siège donné une fois à une pièce restée vide
  (marque `KV_seat_<pièce>`) ; au banc, le jeu avait déjà posé les sièges des vieux tracteurs lui-même.
  `client/KnoxVisitor/KV_ConvoySeatsClient.lua` (nouveau) : quand la porte est bloquée, le jeu fait monter par une
  autre place et met en file un changement de place qui note sa place de départ trop tôt, alors que le joueur est
  encore dehors ; l'action est ensuite refusée sans un mot. Pour le tracteur seulement, la place de départ est lue une
  fois le joueur assis.
- Gyrophare : `KV_Convoy.txt`, tracteur, `template = lightbar` (la pièce du jeu) et un bloc `lightbar` à l'orange des
  véhicules de rangers du jeu (`1.0;0.73;0.2` des deux côtés) et `soundSiren = VehicleSiren`. Le shader du tracteur allume les
  pixels du masque aux gris « LightBar » (0,25 et 0,75) avec la couleur de la texture des feux : la lentille du
  gyrophare (`dev/blender/m1070.py`) prend la zone `bar_L` ; `KV_ArmyTractor_mask.png` et `_lights.png` refaits (200
  pixels de la lentille, quelques pixels de bord autour ; les FBX et les couleurs ne changent pas). Ces gris ne passent
  plus par le choix de la zone la plus proche (`convoi_commun.snap_mask`) : à l'essai, des pixels de bord mélangés
  ailleurs sur la caisse devenaient gris « LightBar » et auraient clignoté ; ils sont peints après la cuisson, face par
  face (`convoi_uv_degats.peindre_exactes`).
- Sirène : `VehicleSiren`, le son des 23 rampes de feux du jeu. Sans `soundSiren`, une sirène mise par la fenêtre ne
  ferait aucun bruit mais attirerait quand même les zombies (banc du 17/12, partie hébergée : 12 zombies posés à 28
  cases ; sirène coupée, ils restent vers 29,6 cases pendant une minute ; en mode 1, ils sont à 4,5 cases en 90 s).
- Jerrycan : `KV_SitePlan.lua` (`P.JERRYCAN`, sorte de case `jerrycan`), placé dans `KV_SiteLayouts.lua` (camp L) et
  `KV_SitePost.lua` ; `KV_SiteServer.lua`, `S.groundFluid` : le `Base.JerryCan` du jeu (né plein, 20 L) est vidé puis
  rempli de 0 à 5 L avant d'être posé. Au sol, c'est l'objet du sol qui tient le liquide (`item:getFluidContainer()`
  rend nil) ; le joueur qui le ramasse retrouve son essence.
- Treuil : `shared/KnoxVisitor/KV_ConvoyWinch.lua` (nouveau : réglages, refus, pas de la traction, bord qui avance),
  `server/KnoxVisitor/KV_ConvoyWinchServer.lua` (nouveau : câble dans le ModData du tracteur, traction confiée au jeu
  du joueur par `authorizationServerOnSeat`, reprise 1 s après la fin, traction abandonnée close au bout de 20 s,
  câble d'avant un démarrage décroché), `client/KnoxVisitor/KV_ConvoyWinchClient.lua` (nouveau : menu radial enveloppé
  comme celui des rampes, actions, glissement par `setWorldTransform` et `updatePhysicsNetwork`, obstacles, câble
  dessiné, sons). 20 textes `IGUI_KV_Winch*` dans les 9 langues (16, puis 4 avec les corrections F1 à F4). Mesures du banc et preuves : `docs/convoi.md`, « Le
  treuil ». Trois fautes trouvées au banc puis corrigées avant le commit : la raison de l'arrêt lue à la mauvaise
  place (« stopped » au lieu de « pulled » ou « close », et pas de message), le véhicule repris par le serveur avant
  la dernière position du joueur (0,09 case d'écart pour de bon), et `getCell():getVehicles()` lu comme une liste
  (relevé par le lint de pz-modkit).
- Treuil, tracteur seul : `W.hitched` (`getVehicleTowing`) ; `W.tractorFor` passe les tracteurs attelés et, si un
  tracteur attelé est le seul à portée, rend la raison `IGUI_KV_WinchHitched` (la tranche « Accrocher » reste alors au
  menu) ; `W.whyNotPull` refuse un tracteur attelé, dans le jeu comme sur le serveur ; l'action « Tirer » s'arrête si
  le tracteur est attelé en route (`isValid`) et le dit, sauf si le serveur a déjà refusé (un seul message).
- Treuil, chemin d'une traction : le jeu allonge les petits pas faits à chaque image (`setWorldTransform`) : 5,77 cases
  pour 5 demandées en dédié, 1,2 case par seconde au lieu de 0,8 en partie hébergée, alors qu'un seul pas d'une case
  tombe à 1,000 (position suivie à chaque image au banc, l'après-midi du 17/12/2026). L'action compte désormais le
  chemin sur la position du crochet depuis son départ, et règle le pas de chaque image sur le temps écoulé moins ce
  chemin : 4,99 cases à 0,80 case par seconde dans les trois modes.
- Treuil, traction protégée (F1) : `W.whyStopPull` (personnage assis, tracteur attelé, véhicule occupé, tracteur qui
  roule, joueur à plus de 6 cases des commandes) est lu par `isValid` de l'action à chaque image ; la raison est
  gardée et dite une fois, à la fin. Le véhicule qui n'avance plus de 0,2 case en 3 s (`W.STALL_MIN`, `W.STALL_MS`)
  finit la traction en « stalled ». Sur le serveur, `WS.check` clôt tout de suite la traction d'un joueur déconnecté
  (`WS.online`, `getOnlinePlayers`) ; véhicule occupé ou tracteur qui roule : `WS.stopEarly` arrête le treuil, envoie
  `winchNo` et la raison au joueur qui tire, et laisse le véhicule à son jeu `W.RELEASE_MS` (1 s) comme après
  `winchDone`. `WS.close` arrête le treuil avant de rendre le véhicule, ne le rend pas s'il a un conducteur (le jeu le
  donne à celui qui conduit), et protège l'appel par `pcall`.
- Treuil, véhicule tenu (trouvé au banc) : dans le jeu d'un joueur, `setWorldTransform` déplace la copie locale du
  véhicule même quand ce jeu ne le tient plus, sans que le serveur ni les autres le voient, et un véhicule garé n'est
  jamais renvoyé par le serveur. `WC.holds` lit `getAuthorizationDescription()` (« auth=Local » dans le jeu qui le
  tient ; l'énumération d'autorité n'est pas lisible en Lua) : la traction ne bouge le véhicule que tenu, attend au
  plus `W.HOLD_WAIT_MS` (1 s) qu'il le soit, et finit en « stalled » quand il ne l'est plus. Le serveur envoie alors
  `winchAt` (où il a le véhicule) et la copie du jeu y revient (`WC.onAt`).
- Aucun refus muet (F2) : `WC.halo` et `RC.say` ne redisent pas le même texte au même joueur local dans les 1,5 s
  (`SAY_GAP_MS`) : l'arrêt vu par le jeu et la clôture du serveur arrivent souvent ensemble. `WC.walk` et
  `RC.onPathFail` donnent un texte à la marche impossible (`ISPathFindAction:setOnFail`, comme l'attelage du jeu).
  Rampes : `RC.onChoose` refuse tout de suite un convoi en marche ; `isValid` garde la raison et `stop` la dit ;
  `RC.cargoCheck` / `RC.cargoDecide` (zone `TruckBed`, rampes relevées, une fois par entrée) ; `perform` d'un
  abaissement dit où se fouille le chargement ; `R.nearCargo` et `R.AREA_AT` (centre de la zone du coffre) mettent
  les tranches au menu près du coffre.
- Câble d'une autre session (F3) : `W.cableOk` (crochet à la longueur du câble plus 1 case du treuil au plus) ;
  `WC.refresh` ne garde que ces câbles et ne joue le son « accroché » que pour un tracteur déjà vu au tour d'avant
  (`WC.known`).
- Options du serveur (F4) : `W.towingOption` (« Burnt » ou « Trailer » dans le nom du script, comme `TowMenu` du jeu)
  et `W.forbidden` (multijoueur seulement, sur le serveur et dans le jeu du joueur) ; `W.whyNotTarget` refuse avec
  `IGUI_KV_WinchForbidden`. Q4 : `client/KnoxVisitor/KV_ConvoyHitch.lua` enveloppe une fois
  `ISVehicleMenu.doTowingMenu` et, quand `DisableVehicleTowing` ou `DisableTrailerTowing` est vraie, ajoute pour notre
  paire seulement la tranche du jeu (`ContextMenu_Vehicle_AttachTrailer`, `ISVehicleMenu.onAttachTrailer`) ; le
  serveur du jeu ne lit aucune option à l'attelage (`server/Vehicles/VehicleCommands.lua`). Une option changée par
  `changeoption` ne vaut d'abord que sur le serveur (les jeux la lisent après `reloadoptions` ou une reconnexion) : le
  refus du serveur couvre cet écart.
- 6 textes de plus dans les 9 langues : `IGUI_KV_WinchForbidden`, `IGUI_KV_WinchStalled`, `IGUI_KV_WinchNoWayHook`,
  `IGUI_KV_WinchNoWayControls`, `IGUI_KV_RampsClosed`, `IGUI_KV_RampsCargoSide`.
- Mesure de carburant (F13, solo, route plate, 30 km/h, 12 s, environ 100 cases) : tracteur seul 0,0634 L (3 497
  tours par minute), convoi attelé 0,0698 L (+10 %, 4 005 tr/min), convoi coffre plein (160 kg) 0,0706 L (+11 %),
  pick-up du site 0,0348 L. `getMass()` de la remorque reste 686, coffre vide ou plein : le jeu ne compte pas le
  chargement, et la consommation suit surtout le régime du moteur. Rien ne change dans cette version : une
  consommation ×1,5 (Q6) serait un choix de jeu, pas une correction.
- Capot (choix du joueur du 17/12/2026, version C « Papillon ») : `KV_Convoy.txt`, tracteur, modèle
  `KV_ArmyTractorHood` (shader `vehicle`, `static = false`) dessiné par la pièce `EngineDoor` du gabarit du jeu
  (`model Default`, offset `0.0 2.54 2.88`, rotate 0) ; anims Close, Open, Closed, Opened sur `KV_Hood_closing`, comme
  le capot de la voiture moderne du jeu (rates 2,5 et 2,0). Le FBX (56 triangles) a deux os, `HoodLeft` et
  `HoodRight`, un par volet, à sa charnière le long de la bande du milieu, et une seule action de 48 images (ouvert à
  75° à l'image 0, fermé à la dernière). `dev/blender/m1070.py` découpe le nez (volets, bande, flancs bas, calandre)
  et ajoute la doublure, la baie et un moteur de 156 triangles ; `convoi.py` cuit les volets fermés, recuit
  l'occlusion du dessous volets ouverts (`recuire_capot`), exporte et relit le capot (`controle_capot`,
  `relire_capot`). Caisse : 2519 → 2743 triangles ; densité de la caisse peinte 45,1 → 42,9 px par case (poids d'uv
  du dedans : 45/30/35 %). Le « 07 » passe sur le pare-chocs (`convoi_finitions.NUMERO_07`). Contrôles :
  `dev/test_convoi.lua` (cas capot, FBX lu hors jeu), `dev/check_vehicles.py` (règle 11 : une grappe de peau par
  os), `convoi_mesures.controle` (pièce EngineDoor). Fenêtre de mécanique : le schéma A ne change pas.
- Capot et portières vus par les autres joueurs : `client/KnoxVisitor/KV_ConvoyDoorsClient.lua` (nouveau). Les
  actions du jeu (`ISOpenVehicleDoor`, `ISCloseVehicleDoor`) jouent l'animation d'une pièce dans le seul jeu de celui
  qui fait le geste (le jeu l'écrit lui-même : « TODO: sync part animation + sound ») ; les autres reçoivent l'état
  de la porte sans le mouvement, et le jeu ne remet la pose qu'en refaisant le modèle (zone déchargée puis rechargée).
  Mesuré au banc le 17/12 : alice ne voyait pas le capot que bob ouvrait. Chaque jeu regarde donc l'état de
  `EngineDoor`, `DoorFrontLeft` et `DoorFrontRight` des tracteurs proches et joue Open ou Close quand il change. Le
  geste fait dans ce jeu-ci est noté par `start` des deux actions (enveloppé une fois, appel du jeu d'abord) et n'est
  pas rejoué s'il arrive dans les 15 s (`MINE_MS`) et dans le même sens ; la première vue d'une porte ne joue rien, une
  pièce démontée oublie son état, un `playPartAnim` refusé arrête le guetteur pour ce tracteur avec une ligne au
  journal. Appelé par la boucle des essieux (`KV_ConvoyAxle.lua`, fin de `A.tick`), comme le guetteur des rampes.
- `server/KnoxVisitor/KV_SiteServer.lua` : `S.clearRampFoot` enlève les épaves sur les 5 × 5 cases du pied des rampes
  à la pose d'un convoi.
- `scripts/KnoxVisitor/KV_Convoy.txt` :
  - remorque : pièces `KV_RampLeft` et `KV_RampRight` animées (45 images, 30 i/s), manœuvrées dans la zone
    `KV_RampFoot` ; zone `TruckBed` du coffre sur le flanc gauche (x 1,60 à 2,30, z -2,10 à 0,50) ; pièce cachée
    `KV_CargoGenerator` ;
  - tracteur : pièce `KV_SpareTire` (zone, modèle `KV_ArmyTractorWheel` statique, `rotate` 0) et modèle
    `KV_ArmyTractorMuffler` de la pièce `Muffler`.
- Modèles : `dev/blender/rampes_anim.py` (nouveau) fabrique les deux rampes animées, retirées du modèle de la
  remorque ; `m1070.py` et `convoi.py` font le support C de la roue de secours dans la caisse et la cheminée à part
  (44 triangles), la caisse garde un tronçon de 16 triangles.
- Bancs hors jeu : `dev/test_rampes.lua` passe 17 cas et attrape 106 mutations sur 106, dont la zone du coffre à plus de
  4,7 cases du centre, sur une roue, ou les rampes manœuvrées depuis le coffre, et les refus qui ne sont plus muets
  (convoi qui démarre pendant que le personnage se tourne, chemin impossible, coffre fermé dit une fois par entrée,
  côté du chargement dit à la fin d'un abaissement seulement). `dev/test_secours.lua` (nouveau) passe
  13 cas. `dev/test_radio.lua` (nouveau) passe 12 cas et attrape 15 mutations sur 15 (poste FM remplacé une fois, radio
  enlevée pas rendue, `giveState`, script, radio du jeu jusqu'à 243,0 MHz) ; `dev/test_balise.lua` vérifie la radio de
  bord (allumée, éteinte, autre fréquence, enlevée, sans appareil, autre pièce, joueur descendu) : 1 436 contrôles et 95
  mutations sur 95. `dev/test_site.lua` passe 56 cas et vérifie les épaves du pied des rampes et les jerrycans (à côté
  des fûts, jamais dessous, un par case, 0 à 5 L, pas reposés au rechargement). `dev/test_banquette.lua` (nouveau) passe
  20 cas et attrape 27 mutations sur 27 (sièges donnés une fois, place de départ, script : 4 places, positions dans la
  banquette dessinée, porte avant de chaque côté, pièces de siège). `dev/test_meca.lua` (nouveau) passe 8 cas et attrape
  15 mutations sur 15 (images en 263 × 600, rectangles dans le schéma, chaque pièce du tracteur que le jeu dessine a le
  sien, gabarits du jeu compris ; rien en double ni d'écrasé). `dev/test_convoi.lua` vérifie la rampe de feux du
  tracteur (gabarit, orange, `VehicleSiren`, rien sur la remorque) : 14 cas. `dev/test_treuil.lua` (nouveau) fait
  jouer un serveur et deux joueurs, ou un solo, avec le réseau du jeu (60 ms, positions au plus toutes les 100 ms) :
  37 cas et 50 mutations attrapées sur 50, dont les fautes du banc, le câble C (par le rouleau, lâche il pend et
  touche la route, tendu en traction, torons qui défilent en traction seulement, crochet au bout, aucun `%` dans le
  code du treuil, dessin à l'heure réelle de l'horloge du jeu), une épave tirée par l'arrière dans l'axe du
  tracteur (fin « tout près », à plus d'une case de son arrière, jamais « bute » ; avec l'arrêt à 4 cases : « bute »),
  le retrait tout de suite après la fin (même joueur accepté, autre joueur refusé), le tracteur attelé (refus du jeu et du serveur,
  menu, attelé en route, message dit une fois), un jeu qui allonge les petits pas de 15 % (5 cases réelles, en 6,0 à
  6,6 s), la traction protégée (conductrice ou passager montés en route, tracteur qui roule, joueur parti des
  commandes ou de la partie, véhicule coincé), un jeu qui ne voit pas la conductrice (le serveur le lui dit), un
  serveur en retard, un jeu qui ne tient plus le véhicule ou ne le reçoit jamais (rien ne bouge, même position
  partout), le câble d'une autre session et les options du serveur ; le banc fait jouer l'autorité du véhicule
  (`getAuthorizationDescription`, copie locale déplacée sans elle) ; `dev/test_hitch.lua` passe 11 cas et attrape
  25 mutations sur 25, dont la tranche « Atteler » de la paire du convoi (seulement si le serveur interdit le
  remorquage, seulement pour nos deux véhicules, en multijoueur, menu du jeu gardé, enveloppé une fois) ; `dev/test_portes.lua` (nouveau) fait jouer
  deux jeux qui regardent le même tracteur, ou un solo : 13 cas et 8 mutations attrapées sur 8 (geste d'ici rejoué,
  pose figée jouée à la première vue, geste trop vieux ou dans l'autre sens, pièce démontée, guetteur pas appelé,
  `start` enveloppé deux fois) ; `dev/test_site.lua` connaît `OnPreUIDraw`,
  l'ensemble `getVehicles` et les clés `ContextMenu_*` du jeu. Les autres bancs restent
  verts, `dev/check_vehicles.py` et `dev/blender/convoi_mesures.py` aussi, et le lint de pz-modkit ne trouve aucune
  erreur.

### Tests en jeu (banc pz-modkit, 16 et 17/12/2026)

- ✅ **Serveur dédié** (bob et alice) :
  - convoi neuf : rampe gauche baissée, sans son ;
  - abaisser et relever : 1,5 s par rampe, une seule animation et une seule suite de sons dans chaque jeu ;
  - coffre dans la fenêtre du butin, puis retiré ; capacité 200, et 160 pour une pièce à 70 % ;
  - refus « Les rampes bougent encore. » et « Arrêtez d'abord le convoi. » ;
  - messages au conducteur seulement ; raclement entendu dans les deux jeux, bruit à partir de 3 km/h (aucun à
    2 km/h) ;
  - un zombie à 8,4 cases vient au pied des rampes ; le témoin, sans bruit, ne bouge pas ;
  - état gardé après un redémarrage du serveur ; vieux convoi relevé ;
  - coffre (17/12) : depuis le pied des rampes, tout transfert refusé (le défaut) ; sur le flanc gauche, bob sort
    une boîte de munitions (le serveur passe de 3 à 2 objets) et pose le générateur au sol ;
  - générateur visible : caché chez bob et alice quand il quitte le coffre, revenu quand un générateur y est remis ;
    avec le vrai modèle (17/12), rouge sur le plateau OTAN, plateau propre une fois pris ;
  - menu des rampes : rien depuis le flanc du coffre ; près de l'arrière, « Abaisser » mène au pied des rampes et
    baisse la rampe droite ;
  - cheminée : cachée quand le serveur retire le pot d'échappement, revenue quand il le remet ;
  - radio amateur (17/12) : au chargement, le serveur remplace le poste FM des 4 tracteurs de la 0.6.0 par une
    HamRadio1, vue par les deux jeux (10 à 500 MHz, portée 7 500) ; bob au volant la règle sur 243,0 : alice, passagère,
    voit l'émission dans sa fenêtre de discussion, et tous deux « écoutent » la balise ; réglée sur 98,0 par alice
    (vu par le serveur et par bob), plus personne ; de retour sur 243,0, de nouveau ;
  - banquette (17/12) : au chargement, le jeu ajoute les deux sièges aux 4 tracteurs de la 0.6.0 ; alice monte du
    dehors à la place 3 par la porte droite, bob à la place 2 par la gauche, chacun vu à sa place par l'autre et par
    le serveur ; passages 1 → 3 et 2 → 0 ; sortie directe de la place 3 ; alice quitte la partie assise à la place 3 et
    revient à la même place pour le serveur et pour bob ; qualité du lit lue sur le siège arrière ;
  - fenêtre de mécanique (17/12) : le schéma du tracteur dessiné chez bob, les 27 pièces que le jeu dessine ont leur
    rectangle, les 4 sièges dans la liste ;
  - jerrycan (17/12, monde neuf) : deux jerrycans posés au pied des fûts (1,6 et 2,4 L d'essence), lus au sol sur le
    serveur et dans les deux jeux ; bob en ramasse un et a 2,4 L d'essence dans son inventaire ;
  - gyrophare (17/12, de nuit) : le tracteur déjà posé a sa rampe de feux au chargement ; bob au volant la met sur 1 :
    mode 1 sur le serveur et chez alice ; lentille orange (255, 200, 62) et sol éclairé en orange chez bob, tracteur et
    sol orange chez alice ; éteint, lentille sombre et sol plus sombre ; fenêtre « Contrôle des gyrophares » ouverte ;
    serveur redémarré, le gyrophare est resté allumé (mode 1 sauvegardé avec le tracteur) ;
  - treuil (17/12) : bob accroche une épave brûlée à 17 cases (il y marche), démarre, descend et tire : 5 cases, le
    serveur et alice la voient glisser (alice à 0,3 s), puis « Le véhicule est tout près » à 4,0 cases du treuil ; un
    pick-up du convoi tiré de 5 cases, même position chez bob, chez alice et sur le serveur (7649,60 ; 10821,99) ;
    décroché aux commandes ; une ambulance tirée deux fois bute contre l'arrière du pick-up garé (« stuck », 0,9 case
    avant) ; menu radial : « Treuil : tirer le véhicule » et « Décrocher le câble du treuil » aux commandes ; câble
    décroché au redémarrage du serveur ;
  - treuil, tracteur attelé (17/12, après-midi) : « Accrocher » au menu, refusé par le jeu avec « Détachez d'abord la
    remorque du tracteur. », rien d'accroché ; la même demande envoyée sans le menu, refusée par le serveur (même
    message) ; remorque détachée par l'action du jeu (le serveur ne voit plus d'attelage), épave accrochée et tirée ;
    remorque rattelée par l'action du jeu, câble accroché : « Tirer » reste au menu, refusé par le jeu puis par le
    serveur, l'épave ne bouge nulle part. Traction suivie à chaque image : 5,77 cases pour 5 (corrigé, voir
    Technique), puis 4,99 cases à 0,80 case par seconde, même place sur le serveur, chez bob et chez alice ;
  - capot (17/12) : tracteur posé pour l'essai ; bob l'ouvre par l'action du jeu, les deux volets levés ; fermer la
    fenêtre de mécanique le referme, comme pour les voitures du jeu ; capot enlevé sur le serveur : baie et moteur
    visibles chez les deux ; remis : modèle revenu, poses justes ; alice partie loin puis revenue : le jeu remet la
    pose du capot ouvert ;
  - capot et portières vus par l'autre (17/12) : sans le guetteur, alice ne voyait pas bouger le capot que bob
    ouvrait ; avec lui, elle le voit s'ouvrir et se fermer en direct, et bob ne rejoue rien (geste noté chez lui) ;
    portière avant gauche fermée puis rouverte par alice : bob joue Close puis Open, alice rien de plus ;
  - sirène du jeu (17/12) : bob au volant la met sur 1 ; mode 1, `hasSiren`, `isSirenSounding` et `isSirening` vrais
    sur le serveur, chez bob et chez alice (moteur en marche), comme pour la voiture du shérif du jeu ;
  - corrections F1 à F4 (17/12, soir) :
    - options du serveur lues sur le serveur et dans les deux jeux ; épave brûlée avec `DisableBurntTowing` vraie :
      refusée par le serveur quand le jeu de bob ne connaissait pas encore l'option (changée par `changeoption`), et
      par le jeu une fois l'option rechargée ; la tranche reste au menu ;
    - `DisableVehicleTowing` et `DisableTrailerTowing` vraies : la tranche « Atteler » de la paire du convoi est au
      menu du tracteur et de la remorque, le serveur accepte l'attelage ; témoin sans notre tranche : menu vide ;
    - alice, visible, s'assoit dans le véhicule tiré : arrêt à 0,97 case, un seul message « Quelqu'un est dans ce
      véhicule. », la voiture reste à alice, même position partout ;
    - alice invisible (pas envoyée aux autres jeux) : ❌ avant la correction, le jeu de bob a tiré la voiture de
      5 cases avec alice dedans ; ✅ après, le serveur clôt la traction et le dit à bob, un message, arrêt à 1,16 case,
      même position partout ;
    - traction close par le serveur : 0,1 case d'écart d'abord (véhicule repris tout de suite), puis la même position
      partout avec `WS.stopEarly` ;
    - tracteur qui roule pendant une traction : vu d'abord par le serveur, un message « Arrêtez d'abord les
      véhicules. », mêmes positions ;
    - bob quitte la partie pendant une traction : le serveur le voit environ 10 s après la fermeture du jeu, clôt tout
      de suite (« player left »), aucune erreur ; alice tire ensuite ;
    - câble d'une autre session (crochet à 25,7 cases) pas dessiné ; le vrai câble l'est ;
    - chemin impossible : « Impossible de se frayer un chemin jusqu'aux commandes du treuil. » (alice debout sur les
      commandes) ;
    - véhicule repris par le serveur pendant la traction : ❌ avant, la copie de bob a avancé seule de 4 cases ; ✅
      après, « Le véhicule n'avance plus : le treuil s'arrête. », copie remise en place, tous à 7683,30 ;
    - rampes : « Le chargement est fermé : abaissez une rampe, à l'arrière. » une fois par entrée dans la zone du
      coffre, rien rampe baissée ; tranches au menu depuis la zone du coffre ; abaisser depuis là donne « Le chargement
      se fouille sur le flanc de la remorque, côté conducteur. » ; convoi tourné vers le nord : zone du coffre et
      portière du conducteur du même côté (ouest) ;
  - aucune erreur du mod ; dans les journaux, seulement le bruit déjà connu (traductions manquantes du serveur) et une
    erreur d'un modèle de voiture du jeu (`ModernCarWithDoors_Martin.fbx`, voir `docs/convoi.md`).
- ✅ **Partie hébergée** (hôte et alice) :
  - vieux convois relevés, capacité 160 pour une pièce à 10 % ;
  - l'hôte abaisse, alice relève : le coffre apparaît puis disparaît dans le butin de l'hôte ;
  - alice lit « Les rampes bougent encore. » ;
  - coffre (17/12) : alice sort une boîte de munitions et pose le générateur, caché chez l'hôte et chez elle, puis
    revenu ; avec le vrai modèle, rouge sur le plateau sable, rampes baissées, plateau propre une fois pris ;
  - banquette (17/12) : alice (invitée) monte du dehors à la place 3, l'hôte à la place 2, chacun vu à sa place par
    l'autre ; alice quitte la partie assise à la place 3 et revient à la même place pour l'hôte ; l'hôte passe de 2 à 0,
    alice sort directement de la place 3 ;
  - fenêtre de mécanique (17/12) : le schéma du tracteur dessiné chez alice, 27 pièces sur 27 avec leur rectangle ;
  - jerrycan (17/12) : posés à la construction du site (3,1 et 2,4 L) ; alice en ramasse un, 2,4 L d'essence dans son
    inventaire, chez elle comme chez l'hôte ;
  - roue de secours : alice la démonte (clé en croix, Mécanique 1 ; air gardé, 31/35), l'hôte voit le support
    peint ; elle la remonte, la roue est dessinée à sa place chez l'hôte ;
  - radio amateur (17/12) : poste FM des 2 tracteurs remplacé au chargement de l'hôte ; alice au volant règle 243,0,
    l'hôte passager écoute aussi ; l'hôte l'éteint, plus personne ;
  - gyrophare (17/12, de nuit) : le tracteur déjà posé a sa rampe de feux ; l'hôte au volant la met sur 1, mode 1 chez
    lui et chez alice ; lentille et sol orange chez l'hôte, tracteur et sol orange chez alice ; batterie 0,58 → 0,54 en
    12 heures de jeu moteur arrêté ; éteint partout. Sirène sans `soundSiren` (version de la nuit, retirée) : muette,
    elle attirait quand même les zombies (12 à 28 cases, à 4,5 cases en 90 s ; coupée, 29,6 cases pendant une minute) ;
  - treuil (17/12) : alice (invitée) accroche une épave brûlée posée pour l'essai et la tire de 5 cases ; l'hôte la voit
    glisser (`Remote`), puis le véhicule revient au serveur, à la même place partout (7643,75 ; 10814,45) ;
  - treuil, tracteur attelé (17/12, après-midi) : l'hôte, tracteur du convoi attelé : « Accrocher » refusé par le jeu
    et par le serveur (« Détachez d'abord la remorque du tracteur. ») ; dételé par l'action du jeu, épave tirée
    (1,2 case par seconde avant la correction, puis 4,99 cases à 0,80 case par seconde, même place partout) ;
    rattelé, câble accroché : « Tirer » refusé par le jeu et par le serveur, l'épave ne bouge pas ;
  - capot (17/12, partie relancée) : tracteur posé chez l'hôte ; l'hôte ouvre le capot, tous deux le voient ouvert
    (le guetteur joue Open chez alice, rien chez l'hôte) ; fenêtre de mécanique fermée : alice le voit se refermer ;
  - sirène du jeu (17/12) : moteur arrêté, mode 1 et `isSirenSounding` sur le serveur de l'hôte, chez l'hôte et chez
    alice ; coupée partout ;
  - corrections F1 à F4 (17/12, soir) : options changées par `/changeoption` puis `/reloadoptions` ; tranche
    « Atteler » de la paire du convoi avec les options vraies ; épave brûlée refusée par le jeu et par le serveur ;
    traction close par le serveur (`WS.stopEarly`) : alice prévenue, mêmes positions ; véhicule repris pendant la
    traction : « n'avance plus » et mêmes positions ; traction normale de l'hôte (« close ») ; rampes (coffre fermé,
    côté du chargement) ;
  - aucune erreur.
- ✅ **Solo** :
  - convoi neuf posé : quatre épaves enlevées au pied des rampes, capacité 160 pour une pièce à 61 % ;
  - abaisser la droite, tout relever (3 s), tout abaisser ; coffre dans le butin ;
  - les deux messages en roulant, raclement toutes les 2,5 s ;
  - coffre sur le flanc, générateur caché puis revenu, menu des rampes depuis le pied (17/12) ; vrai modèle vu sur
    le plateau sable, rampe gauche baissée, puis plateau vide une fois pris ;
  - roue de secours démontée puis remontée, support visible sans elle (livrée OTAN) ; pot d'échappement retiré ;
  - radio amateur (17/12) : convoi neuf, le tracteur naît avec la HamRadio1 (rien de remplacé) ; au volant, réglée
    sur 243,0 : l'émission et le « chaud et froid » (« bip. bip. bip. », balise à 260 cases) au-dessus du conducteur ;
  - banquette (17/12) : tracteur neuf né avec ses 4 sièges ; montée du dehors à la place 3, passages 3 → 1 → 2, lit
    lu sur chaque siège, sortie de la place 2 ;
  - fenêtre de mécanique (17/12) : schéma dessiné, 27 pièces sur 27 ;
  - jerrycan (17/12) : deux posés avec le site (2,9 et 2,6 L) ; ramassé, 2,6 L d'essence dans l'inventaire ;
  - gyrophare (17/12) : tracteur neuf né avec sa rampe de feux (état 100) ; au volant, mis sur 1, lentille orange ;
  - treuil (17/12) : tracteur et épave posés pour l'essai ; accroché, moteur démarré, tiré de 5 cases (« pulled ») ;
  - treuil, tracteur attelé (17/12, après-midi) : convoi posé et attelé par le mod (`placeConvoy`) ; « Accrocher »
    refusé (jeu et serveur du solo, un message) ; dételé par l'action du jeu, moteur démarré, épave tirée de 4,99 cases
    à 0,80 case par seconde ; rattelé, câble accroché : « Tirer » refusé, l'épave ne bouge pas ;
  - capot (17/12) : ouvert par l'action du jeu (volets levés), refermé de même ; le guetteur ne rejoue rien ;
  - sirène du jeu (17/12) : mise sur 1 (`isSirenSounding`), puis coupée ;
  - corrections F1 à F4 (17/12, soir) : traction normale (« pulled ») ; traction arrêtée (véhicule occupé), un seul
    message ; rampes : coffre fermé et côté du chargement (convoi tourné vers l'est : zone du coffre au nord, côté
    conducteur) ;
  - aucune erreur du mod.
  - Le refus « convoi en marche » ne peut pas arriver en solo : le seul joueur conduit, et le menu n'est pas
    proposé depuis un siège.
- ✅ **Essai filmé** (17/12/2026 au soir, solo, banc ; treuil arrêté à 6 cases, la seconde correction est venue après) :
  - treuil sur une épave : accroché, moteur démarré, tirée de 3,39 cases ; arrêt « Le véhicule est tout près : le
    treuil s'arrête. » à 6,01 cases du treuil, dit une fois ; sons accroche, moteur du treuil, décroche ;
  - treuil sur une voiture : moteur coupé, « Démarrez le moteur du tracteur… » une fois ; redémarré, tirée de
    4,99 cases ; ❌ retirée une seconde après : « Le treuil tourne déjà. » (corrigé ensuite, hors jeu seulement) ;
  - rampes : abaissées (3 sons, puis le côté du chargement), coffre et ses 4 objets dans la fenêtre du butin,
    relevées ; rampes relevées, « Le chargement est fermé… » une fois en longeant le flanc ;
  - capot : ouvert (son, fenêtre de mécanique), démonté à la clé à molette (Mécanique 3), remonté (état gardé),
    fermé ;
  - gyrophare : fenêtre du jeu, feux allumés, sirène qui sonne, tout éteint ;
  - 119 à 120 images par seconde ; aucune erreur du mod.
- ✅ **Second essai filmé** (17/12/2026 vers 18 h, solo, banc, partie neuve ; câble C, arrêt à 6 cases, retrait tout
  de suite, gel du `%` corrigé) :
  - câble C sur une épave : par le rouleau, pendant puis tendu, torons qui défilent pendant la traction ; « tout
    près » à 6,01 cases du treuil ; retirée 1,5 s après : acceptée, « tout près » redit ;
  - voiture : moteur coupé, refus dit une fois ; tirée de 5 cases ; retirée une seconde après : acceptée (« pulled
    again at once » au journal), puis « bute » contre l'épave restée devant (voulu) ;
  - visuels de près : cheminée, gyrophare, roue de secours, générateur, rampes ; assis à la place 2, fenêtre de la
    radio ; fenêtre de mécanique ouverte de dehors (4 sièges, gyrophare, radio, roue de secours) ;
  - conduite attelée au régulateur : 47,5 km/h à 12 s, pointe 51,9 km/h, 450 cases en 36 s ; rampes baissées puis
    « raclent la route » ; dételé et ratelé par les actions du jeu ;
  - 119 à 120 images par seconde ; aucune erreur du jeu ni du mod.
- ✅ **Troisième essai filmé** (17/12/2026 au soir, banc : solo, serveur dédié, partie hébergée ; marque C de la carte,
  câble C, retrait tout de suite, tracteur attelé pendant une traction, capot par l'action du jeu) :
  - marque de la Zone Juliette (solo ; dédié, bob ; hébergé, l'hôte) : rapport lu, « Zone Juliette marquée sur la
    carte » ; « ! » et note rouges à taille fixe, cercle rouge autour du camp ; aucun cercle avant la lecture, un seul à
    l'ouverture de la carte (zooms 16,5 à 11) et un seul à la réouverture ; aucune marque en double ;
  - marque de la 0.6.0 refaite : en solo, une marque verte posée comme le faisait la 0.6.0 devient rouge et de taille
    fixe (échelle 2,0), sa note revient au point du « ! » (échelle 1,1), à la première ouverture de la carte ; en dédié
    et en hébergé, chez alice : marque verte posée, carte sauvegardée, jeu fermé puis revenu dans la partie : marque
    déjà rouge et de taille fixe avant toute ouverture de la carte (en hébergé, deux marques d'un essai précédent,
    refaites toutes les deux) ;
  - câble C en dédié et en hébergé : épave tirée de 3,39 cases, « tout près » à 6,00 cases du treuil ; retirée tout de
    suite, « tout près » redit ; voiture : moteur coupé, refus ; tirée de 5 cases ; retirée aussitôt, acceptée, puis
    « bute » contre l'épave restée devant (voulu) ; câble vu par alice pendant la traction de l'hôte ;
  - tracteur attelé pendant une traction (dédié et hébergé) : bob (ou l'hôte) tire une voiture avec le tracteur du
    convoi dételé ; alice rattelle la remorque par l'action du jeu pendant la traction : arrêt aussitôt, « Détachez
    d'abord la remorque du tracteur. » chez celui qui tirait, voiture arrêtée 1,6 case après son départ, même place
    2,5 s plus tard. En solo, ce cas ne peut pas arriver : le joueur qui tire ne peut pas atteler (sa file d'actions
    attend la fin de la traction) ;
  - capot (solo) : démonté par l'action du jeu (état 56 gardé, dans l'inventaire), remonté de même (56) ;
  - aucune erreur du mod. Au premier passage en dédié, les sondes du banc n'avaient pas la clé des tracteurs : moteur
    jamais parti, traction refusée à juste titre (« Démarrez le moteur du tracteur… »).
- ⏳ À voir par le joueur dans une vraie partie : les messages du treuil et des rampes (un par arrêt, au bon
  moment), une traction arrêtée par un autre joueur qui monte dans le véhicule.
- ⏳ À écouter et regarder par le joueur : la sirène et le bruit du capot ; le capot vu de près, ouvert et fermé ;
  les sons des rampes et du raclement ; les sons du treuil ; le câble dessiné
  par-dessus le monde (il passe devant la cabine et se voit dans le brouillard) ; l'aspect de la fenêtre de mécanique
  (le survol des pièces à la souris) ; les passagers de la banquette vus du dehors (la cabine aux vitres opaques ne les
  montre pas sur les captures) ; les images par seconde près du convoi ; le générateur vu de près (scintillement aux
  coins du cadre).

## 0.6.0 — 16/12/2026 (le convoi refait : un vrai M1070 et sa semi-remorque M1000)

Publiée sur GitHub le 16/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.5.12.

L'ancien convoi (« M-994 » et « M-377 ») était inventé. Il est remplacé par le tracteur porte-char de l'armée
américaine en 1993, l'Oshkosh **M1070**, attelé à sa semi-remorque porte-char **M1000**. Les deux sont modelés d'après
30 photos de Wikimedia Commons et les cotes des manuels techniques de l'armée ([sources](docs/sources.md)). Le convoi
porte toujours la moitié B de la soucoupe, posée en long. Le travail a été fait par une équipe : un designer (écarts
aux photos), un mécanicien (cotes, physique, peintures, chargement), un modélisateur 3D et un routier (sortie du site
et essais de conduite au banc). Choix du joueur : le M1070 version B, la M1000 version B, la moitié B en long, le
chargement A, les trois peintures, la cabine C ; la cage, les chapeaux et la roue de secours du col de cygne retirés.

Les convois déjà posés dans un monde prennent les nouveaux modèles et la peinture OTAN ; au premier chargement, leur
tracteur avance de 4 cases et s'attelle (la semi-remorque M1000 est plus longue), et le coffre de la remorque est rempli
une seule fois. Les sites pas encore construits reçoivent le nouveau convoi.

### Ce qui change pour les joueurs

- **Un vrai M1070** :
  - nez étroit et calandre haute, ailes en tablette, visière avec feux orange, gyrophare ;
  - deux treuils derrière la cabine, plaque « OVERSIZE LOAD » ;
  - gros pneus à petites jantes, 4 essieux.
- **Une vraie M1000** :
  - col de cygne étroit qui monte vers l'arrière, avec marches et rambarde ;
  - plateau de 10,6 m sur 5 lignes de roues ;
  - rampes relevées en plaque ajourée (7 fentes, penchées vers l'avant, choix du joueur), planches rayées aux coins
    de l'arrière.
- **Tous les essieux tournent** : le troisième essieu du tracteur et la cinquième ligne de la remorque restaient
  immobiles (vidéo du joueur : « la roue du milieu ne fonctionne pas »). Ils tournent maintenant avec les autres, en
  avant comme en arrière, chez tous les joueurs qui les voient.
- **La cabine s'ouvre** : les deux portes avant du tracteur s'ouvrent vers l'extérieur, comme les portières des
  voitures du jeu, et prennent la peinture du camion. Derrière, une vraie cabine (version C, choisie par le joueur) :
  deux sièges, planche de bord et volant, console, deux postes radio et leur combiné, levier de vitesses, banquette de
  l'équipage, tapis de sol, carte pliée, deux casques, gourde et sac. Une porte démontée laisse voir l'intérieur ; une
  vitre démontée se voit sur la porte.
- **Trois peintures**, tirées au hasard pour chaque convoi, la même sur le tracteur et la remorque : camouflage OTAN,
  vert armée et sable.
- **Un vrai chargement** : à la place de la cage, 9 caisses de l'armée en gradins sur le plateau. Le coffre de la
  remorque contient de vrais objets du jeu : un générateur (presque sans essence), deux boîtes de munitions .308 (une
  boîte de cartouches dans chacune) et une mallette militaire (clé à molette et tournevis).
- **L'histoire** : les trois petits passagers ne mettent plus de chapeaux, et la cage du camion n'existe plus. Ils
  sont « sous garde, sur le camion », puis ils « ont disparu ». Cela change le rapport du poste Juliette, le carnet du
  visiteur et le cahier radio, dans les 8 langues.
- **Un convoi lourd** : environ 20 cases de long et 3,3 de large, bridé vers 50 km/h (52 km/h au plus en solo).
  Avant, il accélérait deux fois plus vite qu'un pick-up (0 à 50 km/h en 4,3 s) ; le moteur et la masse sont refaits
  pour qu'il soit plus lent qu'un pick-up : environ 16 s de 0 à 50 km/h attelé, 11 s sans remorque (pick-up du
  jeu : 9,4 s). Sur un serveur, l'option « limite de vitesse » (70 par défaut) ralentit tous les véhicules, le
  convoi compris : environ 41 km/h au plus.
- **Atteler et dételer** marchent par le menu du jeu, depuis le tracteur comme depuis la remorque : le personnage va
  à pied à côté de la sellette. Avant, le jeu répondait « Impossible de se frayer un chemin vers la remorque ».
  Dételée, la remorque reste à plat sur ses roues.
- **Virages serrés** :
  - l'alerte de pliage vient dès 50° ;
  - au-delà de 75° en marche avant (60° en marche arrière), les freins se serrent : le demi-tour ne décroche plus la
    remorque.
- **Marche arrière** : tenue à 10 km/h (la remorque se mettait en travers). Mesuré au volant, attelé : le convoi
  reculait jusqu'à 26,8 km/h malgré le limiteur de la première version, il reste maintenant à 10 km/h. Le tracteur
  seul a la même limite (essayé au volant).
- **Sortie du site** : à la construction, le passage du convoi vers la route est dégagé (arbres, végétation, épaves
  brûlées ou écrasées) ; une voiture intacte, peut-être celle d'un joueur, reste là. Le barrage de police est posé du
  côté extérieur du virage. La place du convoi est décalée à A (2 cases au nord) et à C (5 cases à l'ouest).
- **Un convoi déjà posé** (monde commencé avant la 0.6.0) : au premier chargement, la remorque reçoit son coffre et le
  même chargement qu'un convoi neuf, une seule fois (choix du joueur). Un coffre qui contient déjà quelque chose n'est
  pas touché. La M1000 est plus longue que l'ancienne remorque : rechargée telle quelle, son col de cygne entrait dans la
  cabine et le convoi restait dételé. Le tracteur avance donc de 4 cases, à sa place de la 0.6.0, et s'attelle ; il
  garde tout ce qu'il avait (essence, batterie, pièces et leur état, pièces enlevées, boîte à gants, peinture, rouille,
  moteur, fils). Pas tant que quelqu'un est dans la cabine, que le moteur tourne, qu'une clé est sur le contact ou que
  la place devant est prise : nouvel essai au chargement suivant.
- **Moins de rouille** à la pose : 5 à 15 % au lieu de 20 à 40 % (le jeu tachait le convoi et la soucoupe au hasard).
- **Peinture « En service »** (finition B, choix du joueur le 16/12/2026) : rivets, joints de tôle, pochoirs (« 07 »,
  « USA », « U.S. ARMY », codes de pare-chocs inventés à la place de l'ancien « 3-69 », qui reprenait une vraie
  désignation de bataillon), poussière, crasse dans les creux et arêtes usées.
- **Rouille, bosses et sang du jeu au bon endroit** : avant, la rouille tombait au hasard (la soucoupe comprise), et le
  sang et les bosses n'allaient que sur le capot. Maintenant la rouille va sur les bas de caisse, les arêtes, le
  réservoir et les pare-chocs ; le sang sur le côté touché (à l'avant : capot, calandre et pare-chocs ; sur les
  flancs : ailes, portes, cabine, réservoir ; à l'arrière) ; les bosses sur le capot, les ailes avant, la calandre et
  les portes quand ces pièces sont abîmées, et le pare-brise se fissure. Les bosses prennent la teinte de la peinture
  (choix du joueur). La moitié B de la soucoupe et le chargement restent propres. Capot démonté, le nez devient gris
  foncé, comme la calandre des voitures du jeu.
- **Un pneu ôté ne laisse plus de trou** (choix du joueur, 16/12/2026) : sauf à l'avant du tracteur, le jeu dessine
  toute une ligne de roues par roue du véhicule ; sans son pneu, la ligne entière disparaissait et laissait un vide
  sous la caisse. On voit maintenant des moyeux sombres et le pont de l'essieu, jamais tachés de sang, cabossés ni
  rouillés. Le camion repose sur le moyeu, comme une voiture du jeu sur sa jante. Les essieux animés (3e du tracteur,
  5e ligne de la remorque) ne se démontent pas.

### Technique

- Moyeux sombres et rampes V2 (16/12/2026, choix du joueur dans le brainstorm du convoi ; détail :
  [docs/convoi.md](docs/convoi.md#moyeux-sombres-et-rampes-v2-16122026)) :
  - `m1070.py`, `m1000.py`, `moyeux(g)` : tambours, tubes et ponts sous chaque roue qu'on peut démonter (rien aux
    essieux animés, toujours dessinés) ; tambours avant de rayon 0,20, cachés dans la roue à tout braquage jusqu'à
    0,9 rad ;
  - nouvelle catégorie `tambour` (`convoi_commun.py`, `convoi_livrees.py`) : zone calme de la 2e couche d'uv et noir du
    masque (`convoi_uv_degats.py`), donc ni sang, ni bosses, ni rouille du jeu ; teinte cuite sombre (48, 53, 40),
    sans la poussière de la finition B (`convoi.py`, `assombrir_tambours`) ;
  - `convoi.py`, `controle_moyeux` : chaque sommet d'un moyeu doit rester dans sa roue montée, braquée de −0,9 à
    +0,9 rad, 2 et 5 cm plus haut ou plus bas ; sinon la construction s'arrête ;
  - `m1000.py`, rampes V2 : plaque de 0,46 × 2,30 entre deux longerons, 7 fentes cuites, ressort d'assistance,
    penchées de 7° vers l'avant (`RAMP_TILT`) ; `ramp_M` corrigée (pas une vraie rotation : les anciennes rampes
    étaient un peu cisaillées) ; plus de fanion ; planches rayées fixes aux coins du tablier ; faces marquées
    `kv_rampe` pour des rampes animées ; `controle_rampes` ;
  - `KV_Convoy.txt` : boîte physique des rampes recalée (y 1,08 à 3,40, z −8,21 à −7,64) ;
  - cache des passes signé (nombre de triangles et uv de la caisse) : un cache cuit pour une autre géométrie est
    refusé ; `rendus_p2.py` : les rendus « comme le jeu » n'avaient aucune roue (`hide_render` copié), nouvelles
    options `--sans` et `--braquage` ;
  - tracteur 3 583 triangles (+220), remorque 3 642 (+136) ; peinture du tracteur à 45,3 pixels par case.
- README (anglais et français, 16/12/2026) : trois lignes de plus sur le convoi : le chargement (le jeu ne porte pas un
  véhicule sur un autre), l'essence (le générateur du coffre fait marcher une pompe) et le serveur (retirer la batterie
  pour garder le tracteur démarré aux fils) ; l'objet des essieux animés est cité par son nom (« Essieu de l'armée
  (convoi) »), comme le demande `check_readme` de pz-modkit.

- Rouille, bosses et sang (chantier P2, 16/12/2026 ; détail : [docs/convoi.md](docs/convoi.md#rouille-bosses-et-sang-chantier-p2-16122026)) :
  - les deux caisses au shader `vehicle_norandom_multiuv`, avec une 2e couche d'uv (nouveau
    `dev/blender/convoi_uv_degats.py`) : chaque panneau va dans la zone des planches `Veh_Rust`, `Veh_Damage1/2` et
    `Veh_Blood_*` qui lui correspond (zones mesurées sur des véhicules du jeu), à 0,17 uv par case ;
  - zones du masque des panneaux (ailes avant et arrière, capot, « Head », coffre) : le jeu ne met le sang et les bosses
    que sur les zones colorées ; ce que chaque zone reçoit a été mesuré au banc sur des pick-ups du jeu ;
  - nouveau `dev/blender/convoi_finitions.py` (`convoi.py --finition=A|B|C`) et `dev/blender/rendus_p2.py` ;
  - `dev/check_vehicles.py`, règle 12 : un modèle `*multiuv*` sans 2e couche d'uv est une erreur ;
  - essai au banc en dédié, en hébergé et en solo : ✅, aucune erreur du mod.
- `dev/blender/m1070.py`, `m1000.py` : refaits avec les cotes des manuels techniques.
  - Tracteur : 9,185 m, essieux à z 3,11 / −0,83 / −2,355 / −3,88, voie 2,08.
  - Remorque : col de 1,22 m de large, dessus de 2,05 à 2,60 m, charnière à 3,28 m du pivot.
  - Sellette et pivot inchangés : 9 cases entre eux.
- Nouveau `dev/blender/convoi_chargement.py` : `convoi.py --chargement=A|B|C|non`.
- `dev/blender/convoi_livrees.py` : `convoi.py --livrees=otan,vert,sable`. Une seule cuisson des passes, puis trois
  peintures. Les îles des roues sont identiques dans les trois, car les roues lisent toujours la texture 0.
- Atlas carrés de 1024 pour le tracteur et pour la remorque, avec la moitié B dans le coin haut droit.
- `KV_Convoy.txt` :
  - cotes du tracteur et 3 blocs `skin` par véhicule (0 = OTAN, nom de texture d'avant : les convois déjà posés
    gardent leur index) ;
  - coffre `TrailerTrunk` (capacité 100) ;
  - moteur 3 600, freins 80, `maxSpeed` 32 (ce n'est pas des km/h : la pointe vaut `maxSpeed` + 20, soit 52 km/h ;
    50 donnait 69 au volant), `maxSpeedReverse` 15 (10 km/h au volant), tracteur de masse 1 200, remorque de
    masse 500 ;
  - essieux animés : pièces `KV_MidAxle` (tracteur) et `KV_LastAxle` (remorque), modèle à squelette au shader
    `vehicle`, animations `Roll1` à `Roll14` et `Back1` à `Back8`, objet `KnoxVisitor.ConvoyAxle` (nouveau, dans
    `KV_Items.txt`, nom traduit dans les 9 langues), `specificItem = false`.
- Essieux animés, trois conditions trouvées au banc le 14/12/2026 (sans l'une d'elles, l'essieu reste invisible ou la
  pose plante) :
  - le modèle d'une pièce n'est dessiné qu'avec un objet installé : `KV_ConvoyAxlePart.lua` (nouveau, `shared/`)
    le pose à la création et au chargement du véhicule, sur le serveur ou en solo, puis le transmet ;
  - un modèle à squelette au shader `vehiclewheel` n'est pas dessiné : shader `vehicle`, comme les portières animées du
    jeu ;
  - sans `specificItem = false`, le jeu cherche « KnoxVisitor.ConvoyAxle2 » (le nom suivi du `mechanicType`) et
    `VehicleUtils.createPartInventoryItem` plante (`Vehicles.lua:1180`).
- `KV_ConvoyAxle.lua` (nouveau, `client/`) : choisit le palier d'animation d'après la vitesse, environ 6 fois par
  seconde, dans chaque jeu (le jeu ne transmet pas les animations des pièces) ; vitesse estimée par le déplacement pour
  un véhicule conduit par un autre joueur et pour la remorque (leur vitesse se lit 0).
- `KV_SiteServer.lua` :
  - `pickLivery` / `applyLivery` (`setSkinIndex` puis `transmitSkinIndex`, nom dans `modData.KV_livery`) ;
  - remplissage du coffre (`S.fillConvoyCargo`), **sans** `sendAddItemToContainer` : le coffre part avec le paquet
    complet de la remorque neuve ; envoyés objet par objet dans la même image, les objets arrivaient chez les joueurs
    avant la remorque (« sendItemsToContainer: invalid vehicle id », une fois par objet) ;
  - `S.clearWreck` : épaves du jeu (`Burnt`, `Smashed`) enlevées sur la place du convoi et sur son passage ; un
    véhicule intact est laissé et noté **une fois** dans le journal (`S.wayNoted` ; 36 lignes pour une seule voiture
    au banc) ;
  - `rust = { 5, 15 }` ; `front = 4.341`.
- `KV_ConvoyHitch.lua` : `walkToTrailer` est enveloppé, et le joueur va à côté de la sellette, sur une case libre. La
  distance est celle du jeu : `ISDetachTrailerFromVehicle:perform` refuse au-delà de 4, mesurés par `DistTo(x, y)`,
  qui depuis Lua additionne les écarts en x et en y aux cases entières. Une place à 2,34 cases en vrai valait 4,30
  pour le jeu : le dételage échouait sans un mot (partie hébergée). Places choisies à 3,7 au plus, mesurées ainsi.
- `KV_ConvoyCargoPart.lua` (nouveau, `shared/`, 15/12/2026) : `init` de la pièce `TrailerTrunk` (`KV_Convoy.txt`).
  Une remorque d'avant la 0.6.0 reçoit la pièce sans objet : l'objet est posé et envoyé aux joueurs. Sans la marque
  `KV_cargo`, la remorque attend 100 ticks (environ 10 s sur un serveur, le temps que les joueurs proches la reçoivent),
  puis le serveur remplit son coffre s'il est vide (`S.fillConvoyCargo(remorque, true)` : chaque objet envoyé), la
  marque et l'envoie. Un convoi neuf est marqué à la pose ; une remorque déchargée avant l'heure attend le chargement
  suivant. Le jeu d'un joueur ne fait rien.
- `S.refitOldConvoy` (`KV_SiteServer.lua`, 15/12/2026), appelé au même moment pour chaque remorque chargée : jusqu'à la
  0.5, la remorque était à 5 cases du tracteur, la 0.6.0 les veut à 9. Rechargé, le pivot de la remorque tombe 4 cases
  devant la sellette, et le jeu ne les rattelle pas (banc : dételés chez le serveur et chez le joueur). La remorque ne
  peut pas reculer (clôture du site L à 2 rangées derrière elle), et la place de la 0.6.0 est celle de la 0.5 allongée de
  5 rangées vers l'avant : c'est le tracteur qui avance. Aucun code du jeu ne déplace un véhicule : le tracteur est
  remplacé (`permanentlyRemove`, puis `S.spawnConvoyVehicle`, sellette sous le pivot), il reçoit dans le même tick les
  objets et l'état de l'ancien, puis il est attelé (`S.hitchConvoy`). Repéré par `getForwardVector` (x et z = x et y du
  monde, mesuré au banc ; `getAngleY` donne 0 pour un cap nord) et `getAttachmentWorldPos`. Refusé : convoi attelé ou
  sellette sous le pivot (convoi neuf), remorque pliée de plus de 10°, tracteur qui tire autre chose, quelqu'un dans la
  cabine, moteur en marche, clé sur le contact, place devant pas chargée, prise par un véhicule ou par un objet plein.
- `KV_ConvoyWarn.lua` : alerte à 50°, butée douce à 75° / 60°. Le limiteur de marche arrière en Lua (freins serrés
  au-delà de 10 km/h, relâchés sous 8) est retiré : `setForceBrake` ne retient pas un convoi tant que le conducteur
  tient la touche de recul (26,8 km/h au volant, 15/12/2026). La vitesse arrière est tenue par le script du tracteur :
  `maxSpeedReverse`, une clé que le jeu lit (`VehicleScript`, `CarController`) et qu'aucun véhicule du jeu n'emploie,
  dans une autre unité que `maxSpeed` : 7,5 a donné 5,0 km/h, 15 donne 10,0 km/h, sans écart.
- `KV_SitePlan.lua` : étape « sortie du convoi » (couloir de 5 cases, coin intérieur, bande de la queue ; cas du site
  I, en travers de la piste). `KV_SitePost.lua` : places du convoi décalées à A et C. `KV_SiteRoadblock.lua` : barrage
  du côté extérieur du virage.
- Traductions : M-994 / M-377 → M1070 / M1000 (`IG_UI`, 9 langues). Textes sans chapeaux ni cage (`Print_Text`, 8
  langues). `docs/histoire.md`.
- La cabine (chantier P1, version C choisie le 15/12/2026) :
  - `dev/blender/m1070.py` : trou de porte, encadrement et intérieur A, B ou C ; C est la version par défaut,
    `convoi.py --portes=non` refait la cabine fermée d'avant ;
  - `convoi.py` : les portes quittent la caisse cuite (mêmes uv, mêmes zones du masque) et deviennent deux FBX à
    squelette, `KV_ArmyTractorDoorFrontLeft.fbx` et `...DoorFrontRight.fbx` : un os à la charnière avant, une action
    de fermeture de 15 images (ouverte à 70°, puis fermée), contrôlées à l'écriture et relues ; `rendus_portes.py`
    fait les images du choix ;
  - `KV_Convoy.txt` : pièces `DoorFrontLeft` et `DoorFrontRight` avec le modèle de la porte et les quatre animations
    des portières du jeu (`Close`, `Open`, `Closed`, `Opened`) ; leur objet (`Base.FrontCarDoor2`) vient du gabarit
    `Door` du jeu ;
  - tracteur : 3 363 triangles (2 720 avant), peinture à 46,8 pixels par case (55,3 avant).
- `dev/check_vehicles.py` : règle 11 (modèle d'une pièce : shader `vehicle`, `itemType`, `specificItem = false` avec un
  `mechanicType`) ; l'objet d'une pièce peut venir d'un gabarit du jeu (les portes) ; règle 8 : un modèle à squelette
  au shader `vehiclewheel` est une erreur.
- `convoi.py`, contrôle des essieux animés : la durée de l'animation se lit dans sa pile et sa dernière clé (Blender
  écrit toujours 1 s dans `TimeSpanStop`).
- Documentation : README (anglais et français), page Workshop (texte seulement, rien d'envoyé), `docs/convoi.md`
  (section « La refonte de la 0.6.0 », « Le convoi en jeu » réécrit), `het.md`, `technique.md`, `sources.md`,
  `essais.md`, `developper.md`.
- Bancs hors jeu (14/12/2026, après toutes les corrections) : `test_axle.lua` (nouveau) 13 cas, 39 mutations sur 39
  tuées ; `test_convoi.lua` 13 cas, 21 mutations sur 21 (15/12/2026 : limiteur retiré, `maxSpeed` et
  `maxSpeedReverse` du tracteur contrôlés) ; `test_hitch.lua` 10 cas, 19 mutations sur 19 ; `test_site.lua` 55 cas, 453 mutations
  tuées (les 410 du passage complet du 15/12/2026, puis les 43 nouvelles du convoi d'avant la 0.6.0 : 13 pour le
  coffre, 30 pour le tracteur) ; `test_balise.lua` 1 429 / 0 ; `test_pilote.lua` 440 / 0 ; `test_blade`,
  `test_core`, `test_effect`, `test_saucer`, `test_lore` verts ; `check_vehicles.py` sans erreur (cabine comprise) ; lint de
  pz-modkit 0.5.90 (15/12/2026) : aucune erreur, aucun avertissement ; Kahlua : 45 fichiers, pire 128 locales.

### Tests en jeu

Banc multijoueur local de pz-modkit, sans zombies. La conduite passe par une sonde (régulateur de vitesse ; poussée
pour la marche arrière, le régulateur n'acceptant pas de vitesse négative).

- ✅ **Serveur dédié** (deux joueurs, monde gardé, site I puis A) :
  - un convoi posé avant le redémarrage reçoit les objets de ses essieux, sur le serveur et dans les deux jeux ;
  - à 10 km/h, les deux essieux animés tournent dans le jeu qui conduit et dans celui qui regarde (à l'image : essieu
    animé 0,015 à 0,017 d'écart entre deux captures, roue physique 0,018 à 0,021, cabine 0,0045) ; en marche arrière,
    ils tournent à l'envers et le limiteur (retiré depuis) se déclenche à −10,1 km/h ;
  - coffre identique sur le serveur et dans les deux jeux (4 objets, mêmes numéros) ; même peinture partout ;
  - dételée, la remorque reste presque à plat (1,7°) ; réattelée ;
  - sortie de I : 1 489 cases construites, 0 arbre, 0 objet qui arrête ; 861 cases balayées par le convoi, 0 obstacle,
    0 véhicule ;
  - site déplacé à A, deux épaves et une voiture intacte posées sur le passage : épaves enlevées (une ligne de journal
    chacune), voiture laissée ; nouveau convoi posé (sable), attelé, coffre plein ; 568 cases de sortie et 519
    balayées, 0 obstacle ;
  - aucune erreur.
- ✅ **Partie hébergée** (site G) : peinture, objets des essieux et coffre identiques chez l'hôte et l'invité, aucun
  « invalid vehicle id » ; les quatre essieux visibles en roulant ; limiteur (retiré depuis) à −10,3 km/h ; dételage d'abord raté
  (4,30 pour le jeu), réussi après la correction (3,65) ; réattelée ; sortie : 729 cases construites, 588 balayées,
  0 obstacle ; aucune erreur.
- ✅ **Solo** (site G) : coffre de 4 objets, quatre essieux visibles en roulant, limiteur (retiré depuis) à −10,6 km/h, dételage (3,37)
  et réattelage ; aucune erreur.
- ✅ **La cabine (version C)**, essayée sur une copie du mod le 14/12/2026, puis dans le mod au serveur dédié le
  15/12/2026 :
  - serveur dédié : portes dessinées avec leur objet, sans jour une fois fermées ; elles suivent les trois peintures ;
    ouvertes et fermées par le menu du jeu, vers l'extérieur ; porte démontée : on voit l'intérieur par le trou, pas à
    travers la cabine ; vitre démontée : la vitre de la porte devient sombre ; monter et descendre des deux côtés ;
  - partie hébergée et solo : portes ouvertes et refermées, montée et descente des deux côtés ;
  - aucune erreur du mod ;
  - une porte fermée par un joueur reste dessinée ouverte dans le jeu de l'autre : une voiture du jeu fait pareil
    (42.23), ce n'est pas le mod.
- ✅ Un monde commencé en 0.5.11 (convoi posé et attelé), rechargé en 0.6.0 (15/12/2026) : **serveur dédié** à deux
  joueurs et **partie hébergée** (hôte + un invité) : le tracteur avance de 4 cases (7652,10824 → 7652,10820, cap N) et
  s'attelle (« moved 4.0 squares ahead … hitched ») ; puis le coffre est rempli une fois (générateur, 2 boîtes de
  munitions, mallette) ; le joueur voit le même convoi attelé et le même coffre (mêmes numéros d'objets) ; aucune erreur
  sur le serveur ni dans les jeux. Serveur redémarré ensuite : le jeu rattelle le convoi tout seul, rien n'est refait,
  le coffre reste tel quel. Solo : le banc ne sait pas recharger un vieux monde en solo (partie neuve à chaque fois) ;
  le banc hors jeu le couvre (`test_site`, convoi est-ouest).
- ✅ **Au volant, par le joueur** (15/12/2026, solo sur le banc, Dixie Highway, trois convois, un par peinture) :
  - accélération attelée (`maxSpeed` 50) : environ 10 s de 0 à 50 km/h, 5,0 à 5,5 s de 0 à 30 ; pointe de 67 à
    69 km/h, au régime maximum (4 500 tr/min) ; trop vite pour un convoi annoncé à 50 km/h : bridé ensuite (36,
    puis 32) ; avec 36, tracteur seul : 0 à 50 km/h en 8,6 s ;
  - marche arrière attelée : d'abord jusqu'à 26,8 km/h malgré le limiteur en Lua (❌), puis tenue à −10,0 à −10,2 km/h
    pendant 20 s avec `maxSpeedReverse = 15` (essayé à 7,5 : −5,0 km/h) ; tracteur seul : −10,0 à −10,25 km/h
    pendant 15 s ;
  - virage serré : message à 50°, freins serrés de 65 à 81°, jamais dételée ; dételage et rattelage par le menu ;
    démarrage aux fils (Électricité 1, Mécanique 2) ;
  - aucune erreur du mod.
- ✅ **Vitesse bridée, au régulateur** (15/12/2026 au soir, banc, `maxSpeed` 32, mesuré seul sur le banc à la
  demande du joueur ; vitesse vraie = distance parcourue / temps) :
  - solo : 52,0 km/h au plus, attelé comme seul ; 0 à 30 km/h en 4,9 s et 0 à 50 en 16,4 s attelé, 3,4 s et 11,1 s
    seul ;
  - serveur dédié (bob au volant) et partie hébergée (l'hôte au volant) : 41,5 km/h au plus, attelé comme seul. Ce
    n'est pas le mod : l'option `SpeedLimit` du serveur (70 par défaut) ralentit tous les véhicules (témoin : une
    fourgonnette du jeu, `maxSpeed` 60, fait 79,9 km/h en solo et 55,3 sur le serveur dédié) ; avec `SpeedLimit` à
    120, le convoi fait 52,0 km/h sur le serveur dédié, comme en solo ;
  - la marche arrière ne se commande pas depuis le Lua (le régulateur ignore une vitesse négative) : pas remesurée
    avec 32 ; `maxSpeedReverse` ne dépend pas de `maxSpeed` (−10 km/h au volant avec 36 comme avec 50) ;
  - aucune erreur du mod sur le serveur ni dans les jeux, dans les trois modes.
- ✅ **Moyeux, rampes V2 et lignes du README** (16/12/2026, banc, modèles de la 0.6.0, serveur dédié à deux joueurs,
  partie hébergée avec une invitée, solo) :
  - trois pneus ôtés comme le fait le jeu (tracteur : avant gauche et dernier essieu ; remorque : ligne 3) : même état
    sur le serveur et dans les jeux ; moyeux sombres vus par chaque joueur, rien ne flotte ni ne dépasse ; propres sur
    un convoi couvert de sang ; physique réveillée (moteur et régulateur), le tracteur penche de 3,8° et repose sur le
    moyeu avant, qui n'entre pas dans la route ; pneus remis ;
  - rampes : rien ne scintille (deux captures à quelques secondes d'écart, de face et de dos) ;
  - plein à une pompe alimentée par le générateur : dédié (3 → 37 L), hébergé (l'invitée, 3 → 55 L ; le serveur ne
    compte l'essence qu'à la fin de l'action), solo (0 → 55 L, réseau coupé ; générateur éteint : plus de courant à la
    pompe) ;
  - batterie retirée au tournevis, tracteur démarré aux fils : dans l'inventaire du joueur, pièce vide sur le serveur
    et dans les jeux, dans les trois modes ;
  - aucune erreur du mod ; chez l'hôte, deux lignes du jeu (« player is not found », paquet `ObjectChange`) pendant que
    l'invitée démontait la batterie : le mod n'envoie aucun paquet de ce genre.

## 0.5.12 — 16/12/2026 (le Cœur du Visiteur ne fume plus du tout)

Un joueur l'a signalé sur le Workshop (14/12/2026) : par moments, le Cœur du Visiteur fumait. L'icône de la fumée
apparaissait un instant, et en dormant à côté, son personnage est mort.

Le jeu rend toxique, à chaque heure pleine, le bâtiment de tout générateur allumé à l'intérieur. Le mod effaçait
ces fumées une fois par minute de jeu, mais l'heure pleine tombe juste après ce passage : elles restaient donc
**une minute de jeu par heure**. Dans un bâtiment toxique, le personnage perd de la santé à la tête et au haut du
torse. Sur un serveur, c'est le serveur qui blesse le personnage et décide de sa mort : au banc, un personnage
resté à côté du Cœur perdait 11,9 points au torse à chaque heure pleine (temps accéléré), et il est mort.

### Ce qui change pour les joueurs

- **Le Cœur ne fume plus du tout**, ni à l'heure pleine ni quand on l'allume : plus d'icône de fumée, plus de
  blessure. On peut dormir à côté.
- Un vrai générateur à essence dans le même bâtiment fume toujours, comme avant.
- Avec l'option « Cœur du Visiteur » désactivée, le Cœur reste un générateur ordinaire, qui fume.
- Rien d'autre ne change.

### Technique

- **Masque horaire** (`KV_VisitorCoreServer.lua`) : le générateur du jeu ne rend son bâtiment toxique que si sa case
  n'est pas « extérieur ». `EveryHours` tourne une image avant le passage de l'heure des générateurs (mesuré en solo
  et sur un serveur) : la case de chaque Cœur allumé est marquée « extérieur » à `EveryHours`, puis rendue deux
  ticks plus tard. Le jeu ne pose plus le drapeau.
- Ce qui viendrait quand même est effacé : à l'allumage (`ISActivateGenerator.complete`), au rallumage du chien de
  garde, à chaque tick, à chaque minute, et juste avant la mise à jour de chaque personnage (`OnPlayerUpdate`, fichier
  partagé : dans une image, le jeu fait générateur, `OnPlayerUpdate`, blessure, puis `OnTick`).
- Mesures et témoins du 15/12/2026 (jeu 42.23.0) : `docs/coeur.md`.
- `dev/test_core.lua` : 20 cas (4 nouveaux) et 88 mutations ; `dev/test_site.lua` : 51 cas. Lint de pz-modkit
  0.5.94 : aucune erreur, aucun avertissement.

### Tests en jeu

Sur le banc de pz-modkit, le 15/12/2026, un Cœur allumé dans un bureau de Muldraugh, les personnages à côté, sans
mode dieu, temps accéléré (×40) :

- ✅ **Serveur dédié** : 10 heures de jeu, le drapeau n'a plus jamais été posé ; la santé de bob vue par le serveur
  est restée à 100 (tête et torse) ; son jeu n'a jamais vu le bâtiment toxique. Témoin (effacement à chaque tick
  seulement) : −11,9 au torse de bob à chaque heure pleine sur le serveur, et bob est mort.
- ✅ **Partie hébergée** : 9 heures, aucune baisse pour l'hôte ni pour alice. Témoin (masque retiré pendant 7 heures
  de jeu) : le drapeau revient, et l'hôte et alice perdent 11,8 au torse à chaque heure pleine ; masque remis, plus
  rien les 4 heures suivantes.
- ✅ **Solo** : 7,7 h de sommeil à côté du Cœur, réveil à l'heure prévue, santé intacte, jamais de fumée. Témoin
  (comportement de la 0.5.11 remis à chaud) : le drapeau revient à chaque heure pleine pendant le sommeil.
- Aucune erreur Lua dans les trois modes.

Essai refait le 16/12/2026 avec Knox Ray Generator 0.2.5 (même correction) : trois maisons voisines, l'une avec le
Cœur, l'autre avec un générateur à rayons, la troisième avec un générateur à essence (témoin), tous allumés par
l'action du jeu, sans mode dieu, temps accéléré (×40) :

- ✅ **Serveur dédié** (Muldraugh) : 10 heures de jeu, puis une nuit (bob 7,7 h de sommeil à côté du Cœur, alice
  6,3 h à côté du générateur à rayons, réveils à l'heure prévue). Santé vue par le serveur toujours à 100 ; maisons
  du Cœur et des rayons jamais toxiques (0 tick) ; chaque jeu n'a reçu pour elles qu'un « toxique » suivi d'un
  « sain » 0,1 s plus tard, à l'allumage, puis plus rien. Témoin : la maison à essence est restée toxique (un
  paquet par heure pleine) ; alice, envoyée dedans, a perdu 11,7 au torse à chaque tick, jusqu'à 0,2.
- ✅ **Partie hébergée** (Rosewood) : 9 heures, puis une nuit (admin et alice, 7,7 h de sommeil chacun), même
  résultat ; témoin : alice à 0,2 au torse dans la maison à essence.
- ✅ **Solo** (Muldraugh) : deux sommeils de 6,3 h, l'un à côté du Cœur, l'autre à côté du générateur à rayons,
  réveils à l'heure prévue, 0 mise à jour en maison toxique, santé intacte ; témoin : 100 → 56 au torse en une heure
  dans la maison à essence.
- Aucune erreur Lua dans les trois modes.

## 0.5.11 — 13/12/2026 (le fusil du camp a son chargeur et ses munitions)

L'essai de la 0.5.10 au banc (13/12/2026, site L : 7 caisses 1, 6 caisses 2, 6 caisses 3) a montré que les caisses
étaient posées exactement comme prévu, mais que le butin ne servait pas : `Base.556Bullets` et `Base.Bullets9mm` sont
des **cartouches à l'unité**, pas des boîtes. La caisse 1 donnait donc un fusil d'assaut **sans chargeur** et deux
cartouches, et le pistolet de la caisse 2 n'avait rien à mettre dans son chargeur. La veste de camouflage désert
allait aussi avec un pantalon vert.

Rien d'autre ne change : le site, le camp, la tente médicale, les caisses J-07 et K-7. Les caisses déjà posées dans
un monde gardent ce qu'elles avaient ; le nouveau butin vaut pour les caisses posées après la mise à jour (site
neuf, ou coin du site pas encore chargé).

### Ce qui change pour les joueurs

- **Caisse 1** : fusil d'assaut, **un chargeur M16** et **une boîte de cartouches 5,56**, masque à gaz et deux
  filtres, trois pansements.
- **Caisse 2** : pistolet et son chargeur, **une boîte de cartouches 9 mm** (avant : deux cartouches dans la caisse
  1), gilet pare-balles, sac ALICE, corde, barbelés, ruban adhésif, piles.
- **Caisse 3** : la veste de camouflage est **verte**, comme le pantalon.

### Technique

- `KV_SiteServer.lua` : `S.CRATE_LOOT` (crate1 : `556Clip`, `556Box` ; crate2 : `Bullets9mmBox` ; crate3 :
  `Jacket_ArmyCamoGreen`). Noms vérifiés dans les scripts du jeu 42.22.2 (`find_item` de pz-modkit).
- `docs/ou-trouver.md` : le contenu des trois lots et des casiers, qui n'avait pas suivi la 0.5.10.
- `dev/test_site.lua` (51 cas) et `dev/test_core.lua` (16 cas) : verts. Lint de pz-modkit 0.5.89 : aucune erreur.

### Tests en jeu

Sur le banc de pz-modkit, le 13/12/2026, site L (sonde des caisses, et une sonde qui vérifie, pour chaque arme à feu
d'une caisse, que son chargeur et une boîte de cartouches de son calibre sont dans la même caisse) :

- ✅ **Serveur dédié** (endroit I, 38 conteneurs) : 7 caisses 1, 6 caisses 2, 6 caisses 3, 2 casiers, comme le code ;
  13 armes sur 13 complètes (fusil + chargeur M16 + boîte de 5,56 ; pistolet + chargeur + boîte de 9 mm), les mêmes
  au serveur, chez bob et chez alice ; aucune erreur Lua.
- ✅ **Partie hébergée** (endroit I) : pareil chez l'hôte et chez alice ; aucune erreur Lua.
- ✅ **Solo** (endroit H) : 12 armes sur 12 complètes, veste verte ; aucune erreur Lua.
- Tente médicale, J-07 et K-7 inchangées dans les trois modes.

## 0.5.10 — 12/12/2026 (le camp de la zone Juliette donne du matériel militaire)

Une position tenue par 40 à 180 soldats laissait des caisses presque vides : un masque à gaz, de la corde, des
conserves. Le camp donne maintenant ce qu'un camp de l'armée laisse derrière lui, réparti en trois lots.

- **Caisse 1** : fusil d'assaut, cartouches 5,56 (deux lots), cartouches 9 mm (deux lots), masque à gaz et deux
  filtres, trois bandages.
- **Caisse 2** : pistolet et son chargeur, gilet pare-balles de l'armée, sac ALICE, corde, fil de fer barbelé, ruban
  adhésif, deux batteries.
- **Caisse 3** : casque de l'armée, veste de camouflage, pantalon de combat, rangers, deux bouteilles d'eau, deux
  conserves, une lampe de poche — de quoi s'équiper entièrement sur place.
- **Casiers du poste** : la tenue de rechange du soldat (casque et gilet en plus).

Tous les noms d'objets sont vérifiés dans les scripts du jeu (42.22.2), rien n'est inventé ; les caisses de la tente
médicale, la caisse J-07 et la caisse K-7 ne changent pas.

### Ce qui change pour les joueurs

- Le camp de la zone Juliette devient une raison d'y aller : armes, munitions et tenue militaire complète.

### Technique

- `KV_SiteServer.lua` : `S.CRATE_LOOT` (crate1, crate2, crate3, locker).
- `dev/test_site.lua` : 51 cas, verts (le plan et le camp ne changent pas).

**Tests** :

- Hors jeu ✅ : `test_site` (51 cas), `test_core` (16 cas).
- En jeu ⏳ : à refaire au banc pour voir les caisses remplies sur un site de taille L.

## 0.5.9 — 12/12/2026 (la marque du Rayon expire)

Un zombie touché par un tir que le jeu **ignore** (gilet pare-balles, cible invulnérable) portait la marque du Rayon
(`KV_rayHit`) sans limite. S'il mourait une heure plus tard d'un incendie, d'une voiture ou d'un autre zombie, il
devenait un squelette avec l'éclair de désintégration, sans aucun rapport avec le tir. Trouvé en relisant le code
pendant l'audit du 12/12/2026 ; le banc de `dev/test_effect.lua` figeait ce comportement, il est mis à jour.

- En **solo et sur le serveur**, un tir ignoré efface maintenant la marque : le jeu a tout rendu, il n'y a rien à
  garder.
- Chez un **joueur en multijoueur**, la marque reste le temps que la mort décidée par le serveur arrive, puis expire
  au bout de 4 s (`KV.RAY_HIT_MS`) : une mort plus tardive n'est plus prise pour celle du Rayon.
- Une marque enregistrée par une partie d'avant (sans heure) est traitée comme fraîche, pour ne pas changer le
  comportement des sauvegardes en cours.
- `KV_SiteServer.lua` : `S.giveRay`, jamais appelée depuis la 0.1.0, est retirée.
- `mod/workshop.txt` : la version annoncée passe à 0.5.9 (elle était restée à 0.5.7 en 0.5.8, ce que
  `dev/test_lore.lua` signale).

### Ce qui change pour les joueurs

- Un zombie touché par un tir sans effet ne devient plus un squelette s'il meurt plus tard d'autre chose.

### Technique

- `KV_Core.lua` : `KV.RAY_HIT_MS` (4000 ms).
- `KV_Effect.lua` : `KV_rayHitAt` posé à chaque tir, effacé avec la marque ; `restoreIgnored` efface tout quand le jeu
  a ignoré le tir et que c'est ce côté qui décide ; `onZombieDead` ne croit plus une marque plus vieille que
  `KV.RAY_HIT_MS`.
- `dev/test_effect.lua` : horloge simulée (`getTimestampMs`, +16 ms par image), cas « marque périmée : cadavre
  normal », cas « marque fraîche : squelette », et les cas d'un tir ignoré distinguent le tireur du serveur.

**Tests** :

- Hors jeu ✅ : `dev/test_effect.lua` (14 cas), `test_blade` (11), `test_core` (16), `test_site` (51), `test_saucer`
  (18), `test_convoi` (8), `test_pilote` (440 contrôles), `test_balise` (1429 contrôles), `test_lore` (14 102
  vérifications).
- En jeu ⏳ : à refaire au banc (serveur dédié à deux joueurs) pour la marque chez le tireur.

## 0.5.8 — 12/12/2026 (deux `%` signalés par pz-modkit : faux positifs)

pz-modkit signalait un `%` de ce mod comme un index qui pourrait être négatif, à cause du `%` de Kahlua qui garde le
signe de son opérande : `(start - 1 + k) % #list + 1` dans `S.pickTarget`, et les 25 `%` du plan du site. Les deux sont
des faux positifs. Dans `S.pickTarget`, `start` vaut de 1 à `#list + 1` et `k` va de 0 à `#list - 1` : la somme ne peut
pas être négative. Dans le plan, `e.x` et `e.y` sont des coordonnées du monde, que le jeu tient toujours à 0 ou plus.

La correction utile était donc dans l'outil, pas dans le mod : pz-modkit 0.5.85 ne signale plus un `%` dont l'opérande
est la somme des coordonnées d'un même objet, ni l'appel d'une fonction du mod qui remet une valeur négative dans
l'intervalle (`KV.hash` le fait déjà, avec son `if h < 0 then h = h + 1000003 end`). Les 9 signalements du plan ont
disparu sans qu'une ligne du plan change. Le seul `%` que l'outil ne sait pas prouver garde un marqueur sur place.
Rien ne change pour les joueurs : aucune ligne exécutée ne change, ni le monde, ni le solo, ni les parties en cours.

### Ce qui change pour les joueurs

- Rien.

### Technique

- `KV_BeaconServer.lua` (`S.pickTarget`) : `-- pz-modkit: ignore kahlua-modulo` et la raison, au-dessus du calcul.

**Tests** :

- Hors jeu ✅ : les bancs de `dev/`, inchangés (aucune ligne exécutée ne change).
- En jeu : sans objet pour cette version ; les essais de la 0.5.7 restent valables.

## 0.5.7 — 09/12/2026 (les zombies tués comptent tout de suite en multijoueur)

Sur un serveur, quand le jeu du joueur n'applique pas lui-même le coup mortel du Rayon ou de la Lame du Visiteur, c'est le serveur qui tue le zombie : il le comptait bien, mais l'écran du personnage (« Zombies tués ») du joueur ne l'apprenait qu'à sa prochaine connexion. Vu une fois sur le banc de pz-modkit, au milieu de 45 zombies : 3 tués pour le serveur, 1 dans le jeu du joueur (celui de la batte de baseball). Ailleurs (20 coups : joueur seul, autre joueur à côté, 40 zombies autour), le jeu appliquait le coup et comptait lui-même ; le correctif ne change rien quand les deux comptes sont déjà égaux. Trouvé en ré-essayant la série Knox avec la dernière version de pz-modkit ; sa règle `kills-not-sent` (0.5.46) le repère maintenant. Rien ne change dans le monde, ni en solo : une partie en cours prend la version telle quelle.

### Ce qui change pour les joueurs

- En multijoueur (serveur dédié ou partie hébergée), un zombie tué par le Rayon ou la Lame du Visiteur compte tout de
  suite dans l'écran du personnage, sans attendre la reconnexion.

### Technique

- `KV_Core.lua` : `KV.sendKills` (serveur seulement : `sendServerCommand`, commande `kills`) et `KV.receiveKills`
  (pose le nombre avec `setZombieKills`, seulement s'il est plus grand).
- `KV_Effect.lua` (Rayon) et `KV_Blade.lua` (Lame) : le coup mortel retient le tueur (`doom(zombie, attacker)`) ; à
  l'image suivante, si le zombie est mort, le serveur envoie au tueur son nombre de tués.
- `client/KnoxVisitor/KV_KillsClient.lua` (nouveau) : reçoit la commande dans le jeu du joueur.
- `docs/technique.md` : le compte du tueur, au Rayon et à la Lame.
- `dev/test_effect.lua` : nouveau cas 14 ; `dev/test_blade.lua` charge aussi `KV_Core.lua` et `KV_KillsClient.lua`.

**Tests** :

- Hors jeu ✅ : tous les bancs de `dev/` passent.
- En jeu (42.22.2, banc pz-modkit) : Lame ✅ sur serveur dédié à 2 joueurs (1 tué sur 1 compté dans le jeu du joueur) ;
  Rayon ⏳ (le banc ne sait pas viser : essai à la main). Le reste du mod revérifié le 09/12/2026 sur serveur dédié
  (site, reliques, caisse, pilote et parachute, convoi, Cœur, rapport de Juliet, balise 243 MHz) ✅ ; partie hébergée
  et solo avec toute la série : aucune erreur ✅.

## 0.5.6 — 07/12/2026 (le pilote reconnu au numéro de sa tenue)

Le pilote et les zombies du site étaient reconnus au nom de leur tenue (`getOutfitName()`). Ce nom n'est pas fiable sur
un serveur : quand le jeu réutilise un objet zombie, il remet le numéro de tenue à zéro mais garde le nom de l'ancien
zombie, et un habillage qui attend ses vêtements laisse le nom vide. Un zombie quelconque pouvait donc mourir avec le
parachute du pilote, et le vrai pilote mourir sans. Trouvé par pz-modkit 0.4.2 (nouveau contrôle du multijoueur), après
que le même piège a été vu en jeu dans un autre mod. Le mod reconnaît maintenant une tenue à son numéro, que le jeu
garde toujours juste. Rien ne change dans le monde : une partie en cours prend la version telle quelle.

### Ce qui change pour les joueurs

- Le parachute de Knox Parachute est sur le cadavre du pilote, et seulement sur le sien, en solo comme en
  multijoueur.
- Le balayage du site rhabille les bons zombies : un zombie nu est jugé d'après sa vraie tenue, plus d'après le nom
  d'un ancien zombie.

### Technique

- `KV_Dress.lua` : `D.numberOfId` (bits 16 à 30 du numéro de tenue ; bit 31 = femme, numéro négatif en Lua),
  `D.outfitNumbers` (le numéro de nos tenues, donné par le jeu : `IsoZombie.new(nil)` puis `dressInPersistentOutfit`,
  une fois par partie, sans zombie ajouté au monde), `D.outfitOf`, `D.isIn` ; le balayage lit `D.outfitOf`, et un
  zombie sans numéro est rhabillé dans la tenue tirée. Tant que les numéros ne sont pas connus : le nom, comme avant.
- `KV_PilotServer.lua` : `onZombieDead` reconnaît le pilote avec `KV.Dress.isIn`.
- Les appels de `getOutfitName()` qui restent (juste après notre habillage) sont marqués pour pz-modkit
  (`-- pz-modkit: ignore outfit-name`, avec la raison).
- `docs/technique.md`, `docs/sources.md`, `docs/essais.md`, README (version), `workshop.txt` (version).

### Tests

- Hors jeu ✅ : `test_pilote` 440 contrôles (vrais numéros signés ; objet réutilisé au nom périmé « KV_Pilot » : pas
  de parachute ; pilote homme et femme au nom vide : parachute), 45 mutations tuées sur 45 ; `test_site` 51 cas, les
  23 mutations de `KV_Dress.lua` tuées (4 nouvelles sur le numéro) ; les 10 bancs passent.
- En jeu ✅ (07/12/2026, banc pz-modkit) :
  - serveur dédié : numéros trouvés (pilote 90), aucun zombie ajouté ; pilote tué : parachute sur son cadavre, chez
    le serveur et chez le joueur ; zombie ordinaire : pas de parachute ;
  - solo : mêmes numéros, pilote femme (numéro négatif) avec son parachute, zombie ordinaire sans ;
  - aucune erreur Lua du mod dans les journaux.
- En jeu ⏳ : partie hébergée (même code serveur que le serveur dédié).

## 0.5.5 — 06/12/2026 (l'espagnol aussi pour l'Argentine)

Un joueur dont le jeu est en espagnol d'Argentine voyait le mod en anglais. La langue « Español (Argentina) » du jeu
(`AR`) ne reprend pas l'espagnol d'elle-même : son `language.json` n'a pas de clé `base`, comme `ES_MX` et `ES_CL`,
que le mod recopie déjà. Il manquait le dossier `AR`. Trouvé par pz-modkit (`check_translations`), corrigé par son
outil `fix_translations`. Rien d'autre ne change, ni dans le monde ni dans une partie en cours.

### Ce qui change pour les joueurs

- Jeu en espagnol d'Argentine : le mod est en espagnol (objets, options, papiers, balise).
- Serveur réglé en espagnol d'Argentine : la chaîne et la radio de la balise sont en espagnol, chez tous les joueurs.

### Technique

- `Translate/AR/` : copie exacte de `ES` (8 fichiers), comme `ES_MX` et `ES_CL`.
- `KV_BeaconServer.lua` : `AR` dans `S.LANGS` (le serveur lit nos fichiers dans sa langue depuis la 0.5.4).
- `dev/test_lore.lua` : `AR` contrôlé comme copie exacte de `ES` ; `dev/test_balise.lua` : un serveur `AR` lit nos
  fichiers espagnols.
- README (langues), `docs/technique.md`, `docs/sources.md`, `docs/essais.md`, `workshop.txt` (version).

### Tests

- Hors jeu ✅ : les 10 bancs passent (`test_lore` 14 102 vérifications, `test_balise` 1 429 contrôles), mutations de
  `test_balise` et `test_lore` comprises.
- En jeu ⏳ : pas encore essayé avec un jeu en espagnol d'Argentine.

## 0.5.4 — 06/12/2026 (la balise parle la langue du serveur)

Un serveur, dédié ou hébergé, ne charge pas les traductions des mods. Jusqu'ici, la chaîne de la balise s'appelait donc
« Distress beacon » et la radio disait « beep... ... beep... ... beep... » pour tout le monde en multijoueur, même sur
un serveur français (repli anglais de la 0.5.2). Le serveur lit maintenant lui-même les fichiers de traduction du mod,
comme la radio de Dragon Bloodline 0.10.0. Rien ne change dans le monde : une partie en cours prend la version telle
quelle (la chaîne est refaite à chaque chargement).

### Ce qui change pour les joueurs

- **En multijoueur, la chaîne et le texte de la balise sont dans la langue du serveur**, chez tous les joueurs (le nom
  de la chaîne vient du serveur) : « Balise de détresse » / « bip... ... bip... ... bip... » sur un serveur français,
  « Baliza de socorro » sur un serveur espagnol, etc. Une langue que le mod n'a pas : anglais, comme avant.
- **Serveur dédié** : sa langue est celle de Java, pas `language=` d'`options.ini`. Ajoutez par exemple
  `-Duser.language=fr -Duser.country=FR` à la ligne de lancement du serveur (le journal dit alors « translator:
  language is FR »). En partie hébergée, c'est la langue du jeu de l'hôte.
- **Solo** : rien ne change (la traduction du jeu, comme avant).
- Le journal d'un serveur n'a plus les deux lignes « Missing translation "IGUI_KV_BeaconChannel" » et
  « "IGUI_KV_BeaconRadio" » au démarrage.

### Essais en jeu (06/12/2026, banc multijoueur local et solo)

- ✅ **Serveur dédié en français** : au serveur, chaîne « Balise de détresse », texte « bip... ... bip... ... bip... »,
  fichier FR lu une fois, accents justes ; chez le joueur (jeu en français), `getZomboidRadio():getChannelName(243000)`
  = « Balise de détresse ». La balise de cette partie était déjà ramassée : pour l'essai seulement, une émission posée
  au serveur (contrôle de chaque minute suspendu, puis remis) ; le talkie-walkie du joueur a reçu les 6 lignes
  « bip... ... bip... ... bip... ».
- ✅ **Serveur dédié en espagnol** : « Baliza de socorro ». ✅ **En allemand** : « Distress beacon », « beep... ... beep...
  ... beep... » (anglais), aucun fichier ouvert.
- ✅ **Partie hébergée** (hôte en français) : hôte et invité voient « Balise de détresse » ; la balise de cette partie
  émet pour de vrai, l'invité a reçu 11 lignes en français.
- ✅ **Solo** : `getTextOrNull` rend la traduction du jeu, aucun fichier lu ; la balise émet.
- Sur le serveur, `getTextOrNull("IGUI_KV_BeaconChannel")` rend nil (pas d'erreur) et `getText` rend la clé.
- Aucune erreur Lua du mod dans les journaux (serveurs, hôte, invité, solo). Note pour les essais : un invité lancé en
  `-debug` est refusé par une partie hébergée (« La connexion en mode debug n'est autorisée qu'aux admins »).

### Technique

- `KV_BeaconServer.lua`, `S.text(clé, anglais)` : 1. `getTextOrNull` (traduction du jeu, sans ligne d'erreur) ; 2. sinon,
  si la langue de la machine (`Translator.getLanguage():name()`) est l'une des 8 du mod (`S.LANGS`, hors `EN`),
  `S.own(langue)` lit `media/lua/shared/Translate/<langue>/IG_UI.json` par `getModFileReader("KnoxVisitor", …, false)`
  (chemin depuis le dossier `42` du mod), une seule fois par langue (fichier absent ou illisible : retenu comme absent),
  dans un `pcall` ; `S.parseJson` lit l'objet JSON plat (`\"`, `\\`, `\n`, `\t`) ; 3. sinon l'anglais.
- Même méthode que `DBL_Radio.lua` (Dragon Bloodline 0.10.0, vérifiée sur serveur dédié et en partie hébergée).

### Bancs

- `dev/test_balise.lua` : 1 426 contrôles (+41), **92 mutations tuées sur 92** (+12). Le jeu simulé a maintenant
  `getTextOrNull`, `Translator` et `getModFileReader` (vrais fichiers du mod ; le FR est celui que les mutations
  modifient). Cas : serveur sans traductions en français (nom, radio, lu une seule fois, appels conformes, chaîne
  enregistrée déjà traduite), en espagnol du Mexique avec `getTextOrNull` qui rend la clé, en russe (UTF-8) ; anglais,
  allemand, coréen : anglais sans ouvrir de fichier ; fichier absent, fichier illisible (pas relu), sans `Translator` ;
  traduction du jeu d'abord ; `S.LANGS` = les dossiers `Translate` ; les 8 `IG_UI.json` lus par `S.parseJson` ;
  `EN` = textes de repli du code ; échappements JSON.
- Les autres bancs passent sans changement (`test_site` 51 cas, `test_lore` 12 473 vérifications, `test_effect`,
  `test_blade`, `test_saucer`, `test_core`, `test_pilote`, `test_convoi`) ; `kahlua_limits.py` : 40 fichiers, 128 locales
  au plus ; `check_vehicles.py` : 0 erreur.

## 0.5.3 — 05/12/2026 (convoi : un message avant que la remorque se décroche)

**L'essai du soir, le 05/12/2026**, sur le banc multijoueur local (serveur dédié, puis partie hébergée, deux jeux sur
le Mac), a regardé pourquoi la remorque du convoi se décrochait toute seule dans les virages serrés. Ce n'est pas un
défaut du mod : c'est la règle de **toutes** les remorques du jeu, que le convoi atteint vite parce que sa remorque est
très longue. Le jeu casse l'attelage après un choc dans le lien ; or le lien ne laisse pas l'angle entre le tracteur
et la remorque dépasser 90°. Garder l'attelage de force a été essayé, puis écarté (plus bas). Cette version **prévient
le conducteur** et le documente. Rien ne change dans le monde : une partie en cours la prend telle quelle.

### Ce qui change pour les joueurs

- **Un message au-dessus du tracteur, avant que la remorque se décroche**, comme les autres messages du mod :
  - en avançant, quand l'angle entre le tracteur et la remorque passe **65°** : « La remorque va se décrocher :
    redressez ! » (à 8 km/h, plein braquage : environ 1,5 s avant la butée) ;
  - en marche arrière **au-dessus de 10 km/h**, dès **15°** : « Reculez doucement : la remorque se met en
    travers ! » ;
  - une seule fois par manœuvre (de nouveau après être redescendu sous 50°, ou en marche arrière sous 8° ou presque
    arrêté), au plus un message toutes les 4 s ; seulement pour le conducteur du convoi (le tracteur M-994 ou la
    remorque M-377 attelée à un autre véhicule).
- **Décrochée, la remorque s'attelle de nouveau par le menu radial**, comme toute remorque du jeu (pas de réattelage
  automatique : le jeu refuse d'atteler deux véhicules qui ne sont pas alignés, et une remorque qui se remet en place
  toute seule surprendrait).
- **Garez le convoi sur un sol plat et dégagé.** En partie hébergée, une remorque posée de travers sur un sol encombré
  (penchée de 3 à 4°) s'est décrochée à l'arrêt, 2 s après le démarrage du conducteur ; sur le même endroit dégagé,
  elle est restée attelée (penchée de 0,2°).
- Les 8 langues ont les deux messages.

### Multijoueur

- **Le message ne s'affiche que chez le conducteur** : chaque jeu regarde le véhicule que son joueur conduit ; aucun
  message réseau. C'est aussi le jeu du conducteur qui décide du décrochage (la règle du jeu ne fait rien sur le
  serveur) ; il prévient le serveur, qui dételle chez tout le monde.
- **Le serveur note chaque décrochage du convoi dans son journal**, pour les rapports de bug : `[KnoxVisitor] site:
  convoy: the game unhitched the trailer by itself (shock in the hitch, the rule of every game trailer), driver …, …
  at x,y; hitch it again with the vehicle menu`. Rien d'autre (en solo, le jeu n'envoie pas cette commande).

### Essais (05/12/2026, soir)

- **Sans le message, mesures du jeu** (serveur dédié, J1 conduit) : à 8 km/h, plein braquage à gauche, l'angle monte
  sans se stabiliser : 60° à 4,3 s, 87° à 6,1 s, remorque décrochée à 6,3-6,4 s (penchée de 23° au moment du choc).
  En marche arrière en braquant : la remorque se met en travers et se décroche à 2,4 s. Le tracteur, lui, reste à plat
  dans les virages serrés (8 km/h et 45-50 km/h) : la correction de la 0.5.0 tient ✅.
- **Garder l'attelage de force, écarté** : relancer sans cesse les 2 s de grâce du jeu après l'attelage
  (`BaseVehicle.constraintChanged`, chez le conducteur, toutes les 30 images). Plus de décrochage, mais en butée vers
  85° la remorque claquait d'un coup (retour à 10° en 0,6 s, pointe à 16 km/h, les deux caisses penchées de 11°).
- ✅ **Serveur dédié, avec le message** : en avançant, message à 65°, 1,7 s avant le décrochage ; en marche arrière,
  message à 15° et −11 km/h, 1,2 s avant ; texte vu au-dessus du tracteur sur une capture ; ligne du journal du serveur
  écrite au décrochage ; J2 ne reçoit aucun message.
- ✅ **Partie hébergée** (l'hôte conduit) : message à 65° et 7,8 km/h ; l'invité n'en reçoit aucun ; la ligne du
  journal est écrite par le serveur hébergé quand le jeu de l'hôte décroche la remorque.
- **Aussi vus ce soir** : ✅ partie hébergée : le mod se charge, le site et la balise sont là, le Rayon de l'hôte tue
  côté serveur (2 zombies, squelette, tirages 20 et 71) et l'invité voit le squelette ; ✅ coup de crosse : le jeu
  passe toujours les mains nues (`Base.BareHands`), jamais le Rayon, sur serveur dédié et en partie hébergée (la
  sécurité de la 0.5.2 n'est qu'une prudence).
- Aucune erreur Lua du mod dans les journaux (jeux et serveurs).
- Hors jeu : nouveau banc `dev/test_convoi.lua` (8 cas : calcul de l'angle ; sur la courbe mesurée en jeu, un message
  entre 65 et 67° et au moins 1,2 s avant le décrochage ; aucun sous 65° ni à l'arrêt ; un par manœuvre ; 4 s entre
  deux ; marche arrière ; seulement le conducteur, seulement le convoi ; un seul accrochage au rechargement) ;
  10 mutations sur 10 attrapées. `dev/test_site.lua` (51 cas), `dev/test_lore.lua` (12 473 vérifications, avec les
  deux nouvelles clés) et `dev/kahlua_limits.py` passent.

### Technique

- **La règle du jeu** (jar 42.22.2, lu au désassembleur) : `Bullet.onVehicleConstraintImpulse` ne fait rien sur un
  serveur (@0-6) ; chez le joueur qui simule les deux véhicules, il casse l'attelage au-dessus d'une impulsion de
  1 500, ou de 500 si un des deux véhicules penche de plus de 36,87° (`getUpVectorDot` ≤ 0,8), sauf dans les 2 000 ms
  qui suivent `constraintChanged` ; puis `BaseVehicle.breakConstraintOnServer` → commande `vehicle` /
  `detachTrailerSpontaneous` → `VehicleCommands.lua` du jeu (lignes 353-360) : `breakConstraint` chez tout le monde.
  Aussi `BaseVehicle.checkTrailerVerticalAlignment` (remorque penchée de plus de 36,87°). Le lien
  (`add6DofConstraint`) limite le lacet à ±90°, le roulis relatif à ±3° et le tangage à ±45°.
- Nouveau fichier `lua/client/KnoxVisitor/KV_ConvoyWarn.lua` : l'angle vu de dessus (vecteurs avant, composantes x et
  z, comme `BaseVehicle.canAttachTrailer`), un contrôle toutes les 6 mises à jour du joueur (`OnPlayerUpdate`), le
  message par `HaloTextHelper.addBadText` et une ligne `[KnoxVisitor] convoy: warning …` dans `console.txt`.
- `KV_SiteServer.lua` : `S.onVehicleCommand` (journal du serveur, ci-dessus). Commentaire de `S.hitchConvoy` corrigé :
  `addPointConstraint(nil, …)` sans joueur ne fait que sauter un avertissement de distance (@5-77, qui n'aurait écrit
  qu'une ligne au journal) et surtout ne donne pas la main sur les deux véhicules à un joueur (@401-467).
- `KV_Convoy.txt` : le commentaire de `updateconstraint` dit maintenant qu'il n'est lu que par l'éditeur de véhicules
  du jeu (`EditVehicleState`), sans effet sur l'attelage.
- Traductions : `IGUI_KV_ConvoyTooTight` et `IGUI_KV_ConvoyReverse` dans `IG_UI.json` (EN, FR, ES, ES_CL, ES_MX, PTBR,
  RU, CN).

## 0.5.2 — 05/12/2026 (multijoueur : corrections de l'essai local)

**Essai des corrections, le 05/12/2026 après-midi** (de 15 h 34 à 16 h 30 environ) : même banc que le matin (serveur
dédié local et deux jeux sur le Mac, J1 administrateur, J2 invité), avec les versions corrigées. Aucune erreur Lua des
mods dans les journaux des deux jeux ni dans celui du serveur.
- ✅ **Squelette chez les autres** : J1 tue 3 zombies le Rayon en main ; J2, qui regarde, voit les 3 cadavres en
  squelette (journal : `killed by admin holding the ray (another player): skeleton here too`), comme le tireur et le
  serveur.
- ✅ **Même tirage** : 53, 2 et 4, les mêmes chez le tireur et au serveur ; J2 arrive au même résultat (désintégré :
  non, oui, oui).
- ✅ **Éclair chez celui qui regarde** : J2 tire 2 fois avec le Rayon ; chez J1, une lumière verte (0,25 ; 1,00 ;
  0,35), de rayon 5, apparaît à la place de J2 à chaque tir. Sur 9 vrais tirs, le jeu de celui qui regarde reçoit
  `OnWeaponSwing`, avec la visée et le Rayon.
- ✅ **Balise, en partie** : la chaîne 243 MHz s'appelle « Distress beacon » chez le joueur et au serveur (le matin :
  la clé `IGUI_KV_BeaconChannel`). ⏳ Le texte diffusé (« beep... ») : la balise avait été ramassée le matin dans
  cette partie.
- ✅ **Lame** : plus aucune erreur `SyncItemModDataPacket` en 30 minutes de jeu environ. ⏳ L'arrivée de la charge chez
  le porteur : la charge est restée pleine.
- **Correction du constat de l'après-midi** : on avait cru les 3 zombies tués par des coups de crosse (charges
  « restées à 6 »). C'étaient de vrais tirs : tant que la visée reste tenue (ici par le script d'essai), le jeu tire
  tout seul, et la partie d'essai recharge vite (journées de 2 h, recharge du Rayon à 5 minutes : une charge toutes
  les 25 secondes réelles environ). 2e essai, vers 17 h : 3 tirs tuent avec squelette et les charges baissent (6, 5,
  4, 3) ; chez le tireur comme au serveur, `isDoShove()` est faux au moment du coup. Le jeu ne fait d'ailleurs pas de
  dégâts sur une poussée (`IsoGameCharacter.Hit` : `ignoreDamage` quand l'attaquant `isDoShove()`).

**Premier essai multijoueur réel, le 05/12/2026 au matin** : un serveur dédié et deux jeux lancés sur le même Mac, sans Steam,
pilotés par un mod d'essai (plan : [docs/multijoueur/test_multijoueur.md](docs/multijoueur/test_multijoueur.md)).
Vus ✅ chez les deux joueurs : la connexion, le même site, la caisse K-7 (un Rayon et une Lame par compte, un seul
Cœur), la Lame allumée de l'autre, le convoi conduit par le joueur 2, le Cœur et le générateur à rayons dans la même
maison, le retour d'un joueur qui s'était déconnecté. L'essai a aussi trouvé cinq défauts de Knox Visitor, tous chez
le joueur qui regarde ou sur un serveur dédié. Cette version les corrige. Rien ne change en solo, et une partie en
cours la prend telle quelle.

### Ce qui change pour les joueurs (multijoueur)

- **Le zombie tué au Rayon devient un squelette chez tout le monde.** Avant, chez les autres joueurs, il restait un
  cadavre normal ; seul le tireur voyait le squelette. ✅ en jeu.
- **La désintégration est la même pour tous** : le tireur et ceux qui regardent voient le même effet (éclair plus
  long ou non). Avant, le tireur et le serveur ne tiraient pas le même résultat. ✅ en jeu.
- **L'éclair vert du tir se voit aussi chez les autres joueurs**, quand le tireur vise avec le Rayon. Avant, seul le
  tireur le voyait. ✅ en jeu.
- **La balise sur un serveur dédié** : si le serveur n'a pas les textes du mod, la chaîne s'appelle « Distress
  beacon » et la radio affiche « beep... ... beep... ... beep... » (en anglais). Avant, les joueurs voyaient la clé
  `IGUI_KV_BeaconChannel` dans la liste des chaînes, et la clé du texte sur la radio. ✅ en jeu pour le nom ; ⏳ pour
  le texte de la radio.
- **La charge de la Lame n'est plus envoyée qu'à son porteur.** Avant, le serveur l'envoyait à tous les joueurs
  proches : chez eux elle était fausse, et le jeu d'un joueur qui ne connaissait pas le porteur (un administrateur
  invisible) pouvait écrire une erreur Java (à l'essai du matin : une fois chez J2, dans la première partie
  seulement). ✅ en jeu : plus d'erreur ; ⏳ la charge reçue par le porteur.

### Détail technique

- **Squelette chez les autres** (`KV_Effect.lua`, `killedByRemoteRay`) : chez un joueur, la mort envoyée par le
  serveur (`DeadZombiePacket`, priorité « immédiate ») arrive avant le coup relayé, qui sort alors sur `isDead()` : la
  marque `KV_rayHit` n'était jamais posée. Le paquet de mort donne le tueur (`IsoGameCharacter.Kill` appelle
  `setAttackedBy` avant `OnZombieDead`) : un zombie tué par un autre joueur qui tient le Rayon (`getAttackedBy`,
  `getPrimaryHandItem`) devient squelette chez lui aussi. Le cadavre ne peut pas être changé après coup (`IsoDeadBody`
  n'a pas de `setSkeleton` ; le `BECOME_SKELETON` du jeu viderait son inventaire chez les joueurs). Cas rare laissé :
  un zombie achevé d'un coup de pied par un joueur qui a le Rayon en main sera squelette chez les autres, normal chez
  lui et au serveur. `onZombieDead` ne crée plus de ModData pour chaque zombie mort (`hasModData` d'abord).
- **Le tirage** (`rollPercent`) ne dépend plus que de l'identifiant réseau du zombie (`getOnlineID`). Les dégâts du
  coup y entraient, et ils diffèrent : 1,29 chez le tireur contre 3,47 au serveur pour un même tir, à l'essai. Un même
  zombie retire le même résultat à chaque tir : sans conséquence, la désintégration n'est qu'un effet visuel.
- **L'éclair** (`KV_ClientFX.lua`) : chez les autres, le jeu ne déclenche pas `OnWeaponSwingHitPoint`, seulement
  `OnWeaponSwing` (vu à l'essai). À `OnWeaponSwing` d'un autre joueur (`isLocalPlayer` faux) qui vise (`isAiming`)
  avec le Rayon, l'éclair part chez celui qui regarde. Un joueur qui ne vise pas pousse : pas d'éclair. Le tireur
  garde l'éclair de `OnWeaponSwingHitPoint`.
- **Les textes de la balise** (`KV_BeaconServer.lua`) : `S.text(clé, texte anglais de secours)` pour le nom de la
  chaîne et le texte de l'émission, quand `getText` rend la clé, une chaîne vide ou `nil`. Journal du serveur dédié :
  « Missing translation "IGUI_KV_BeaconChannel" » et « "IGUI_KV_BeaconRadio" ».
- **La charge de la Lame** (`KV_BladeServer.lua`, `KV_BladeClient.lua`, `KV_Blade.lua`) :
  `sendServerCommand(porteur, "KnoxVisitor", "bladeCharge", { id, c, t })` ; le porteur la reçoit
  (`OnServerCommand`) et l'écrit dans sa lame, cherchée aussi dans les sacs (`ItemContainer.getItemById`). Jusqu'à la
  0.5.1 : `syncItemModData`, que le jeu envoie à tous les joueurs proches (`sendToRelative`) ; chez un joueur qui ne
  connaissait pas le porteur, `SyncItemModDataPacket.parse` levait une `NullPointerException`. L'état allumé / éteint
  part toujours à tous (`syncItemFields`, `syncItemActivated`).
- **Par prudence, un coup de crosse donné le Rayon en main n'est jamais compté comme un tir** (`isDoShove`, le même
  test que le jeu) : pas de santé descendue, pas de marque, et la marque d'un tir précédent est effacée. Sur le
  serveur, l'état vient du paquet de coup. ✅ en jeu : les tirs tuent toujours avec squelette (3 sur 3). ⏳ Un coup
  de crosse qui touche avec le Rayon comme arme n'a pas pu être provoqué (la poussée simple passe les mains nues).
- Dans les autres mods de la série, le même essai a donné : Knox Retro Ray Gun 0.5.2 (squelette, tirage et éclair,
  comme ici), Knox Ray Saber 0.2.6 (charge du sabre, comme la Lame), Knox Parachute 0.1.10 (le corps du parachutiste
  vu par l'autre joueur).

### Documents
- README (EN, FR) : section Multijoueur (l'essai local et ses corrections).
- Page Workshop : version 0.5.2 ; « Multiplayer: not yet tested » remplacé par l'essai local réel et ses corrections.
- `docs/technique.md`, `docs/multijoueur.md`, `docs/essais.md`, `docs/sources.md` ; `docs/multijoueur/test_multijoueur.md`
  (nouvelles versions des 5 mods, défauts constatés et « corrigé en … » à leur étape) ; en-tête de
  `docs/multijoueur/audit_04-12-2026.md`.

### Bancs
- `test_effect` : 13 cas (+3), **22 mutations tuées sur 22** (+10). Scénario J : chez un autre joueur, squelette si le
  tueur tient le Rayon ; pas pour une autre arme, le joueur local, un tueur inconnu, ni sur le serveur. Scénario K :
  même tirage chez le tireur et au serveur, quels que soient les dégâts. Scénario L : coup de crosse en solo, au
  serveur et chez le tireur, en visant ou non, option coupée ; un tir juste après tue toujours.
- `test_blade` : 11 cas, **43 mutations tuées sur 43** (+3) : la charge arrive chez le porteur, plus chez l'autre
  joueur, plus de `syncItemModData` ; le jeu simulé connaît `sendServerCommand`, `OnServerCommand` et `getItemById`.
- `test_balise` : 1 385 contrôles (+3), **80 mutations tuées sur 80** (+1) : nom et texte de secours quand `getText`
  rend la clé.
- `test_site` : 51 cas (`OnWeaponSwing` ajouté aux événements connus ; le joueur simulé connaît `isDoShove`).
- `kahlua_limits.py` : 39 fichiers, 128 locales au plus.

#### ⏳ Reste à essayer en jeu

1. Serveur dédié, dans une partie où la balise n'a pas encore été ramassée : la radio réglée sur 243,0 MHz affiche
   « beep... ... beep... ... beep... » (ou sa traduction), jamais la clé `IGUI_KV_BeaconRadio`.
2. J1 allume sa Lame et la laisse se vider un peu : son infobulle suit la charge du serveur (la charge reçue).

## 0.5.1 — 04/12/2026 (stabilisation et langues)

⏳ En jeu : la balise emportée dans un coffre se tait ; un joueur `-debug` sans droit ne voit pas [KV debug] ; à deux,
un seul crépitement par zombie tué au Rayon ; l'option du Rayon coupée.

**Essai du joueur du 04/12/2026 (soir)**, solo, `-debug`, endroit G, taille L, avec les 5 autres mods (monde créé à
17 h 42, rechargé à 18 h 43) : « la balise bipe bien » ✅ (talkie-walkie sur 243,0 MHz ; point du copilote tiré en
2668,11545, à 360 cases du site, pas encore visité). Vu dans le journal, sans erreur du mod :
- le site construit, 180 zombies habillés à la naissance ; le Rayon, la Lame et le Cœur du Visiteur trouvés ;
- **sauvegarde rechargée** : 165 zombies du site sans tenue au chargement, rhabillés à la première image dans leur
  propre tenue (même compte qu'avant la sauvegarde : ArmyCamoGreen 122, ArmyServiceUniform 9, Ghillie 2,
  HazardSuit 19, KV_HazmatArmy 28), puis 0 nu à chaque balayage ;
- le convoi : tracteur démarré aux fils, conduit jusqu'à 14 km/h environ, en avant et en arrière, remorque dételée
  puis réattelée, jamais basculé (`up 1.00`) ; ce que le joueur a vu dans les virages n'est pas noté.

Même partie rechargée à 19 h 09 : « affaires du copilote ok » ✅. Le journal : `copilot's things at 2668,11545` avec
la voile de Knox Parachute (`KnoxParachute.ParachuteUsed`), les 6 objets de la trousse et la balise (8 objets), posés
à l'arrivée du joueur. Rechargée encore à 19 h 17 : la balise ramassée, `beacon picked up by …: the signal stops for
everyone` ✅ ; aucune erreur du mod.

⏳ Pas encore vu : la balise dans un coffre, le cahier de la caisse J-07,
l'option du Rayon coupée, les langues, le multijoueur.

Pas de nouveau contenu sur le site : cette version corrige et règle. Elle reprend une relecture complète de la 0.5.0
(aucune erreur Lua possible trouvée, 5 problèmes importants et 11 mineurs) et un audit du multijoueur des 5 mods de la
série (rien de bloquant ; pour Knox Visitor, 2 points mineurs).

### Équilibre : option « Rayon du Visiteur : un tir tue un zombie »
- Nouvelle option de partie, **activée par défaut** (rien ne change pour les parties en cours), comme celle de la Lame
  et celle du pistolet de Knox Retro Ray Gun. Coupée, le Rayon fait les dégâts normaux d'un pistolet (0,9 à 1,4) ; un
  zombie qu'il tue devient quand même un squelette, avec la même chance de désintégration.
- Infobulles du Rayon et de la chance de désintégration ajustées (EN, FR).
- Banc : `test_effect` 10 cas (+1), 12 mutations tuées sur 12 (+3).
- ⏳ En jeu : option coupée, il faut plusieurs tirs ; le dernier laisse un squelette.

### Anciennes sauvegardes
- **La pile de la balise** compte maintenant depuis la **mise en route de la balise** (`beacon.since`), et non plus
  depuis le début de la partie. Avant, une sauvegarde de plus de 30 jours mise à jour en 0.5.0 recevait une balise
  déjà morte, sans aucun message. Une balise de la 0.5.0 reçoit son heure à son premier contrôle. Infobulle et README
  mis à jour (EN, FR).
- **Le cahier de l'opérateur radio** n'arrive que dans un poste construit avec la 0.5.0 ou plus : la caisse J-07 d'un
  poste déjà construit ne change pas. Le README et la page Workshop le disent maintenant (pas de rattrapage : un poste
  déjà construit n'est jamais retouché).

### La balise
- **Emportée sans passer par un inventaire** (glissée du sol directement dans un coffre ou une caisse) : elle est
  maintenant « trouvée », et le signal s'arrête pour tout le monde. Avant, elle continuait de biper jusqu'à la mort de
  sa pile. Le serveur regarde, quand la case est chargée, si la balise est encore au sol (`getWorldObjects`).
- **Option « Site du crash » coupée après le début du site** : la chaîne 243,0 MHz est maintenant créée quand même.
  Avant, le « chaud et froid » marchait mais la radio restait muette. Sans site, la chaîne reste muette.

### Multijoueur
- **Le crépitement d'un zombie tué au Rayon** est joué chez chaque joueur seulement (`getFreeEmitter` +
  `playSoundImpl`, qui ne passe pas par le réseau) : avant, à deux, on l'entendait deux fois.
- **Menu [KV debug]** : sur un serveur, seuls les administrateurs le voient (hôte compris). Un joueur lancé avec
  `-debug` sans être admin le voyait, et « TEST: sit at the wheel » s'exécutait chez lui. En solo, rien ne change
  (`-debug`).
- **Contre un jeu modifié** : le serveur n'appelle jamais `isValid` d'une action (seulement `serverStart`, `animEvent`
  et `complete`). Le refus de décharger le Rayon et celui de la masse sur le Cœur ou sur la soucoupe y sont maintenant
  aussi. Rien ne change pour un joueur normal.

### Documents
- `docs/multijoueur/` : le plan d'essai à deux joueurs des 5 mods (`test_multijoueur.md`), la recherche sur
  l'hébergement (`hebergement.md`) et l'audit du code (`audit_04-12-2026.md`).

### Textes (EN, FR)
- Infobulles « Zombies du site » et « Zombies du poste d'écoute » : plus de masques à gaz, de gilets pare-balles ni
  d'opérateurs radio (faux depuis la 0.4.1 : les soldats portent la tenue de l'armée du jeu).
- Infobulle « Papiers de l'histoire dans le butin » : le cahier (caisse J-07 seulement) est nommé.
- Infobulle de la Lame (EN) : « Unlit, the blade stays weak » au lieu de « Off », qui se lisait comme l'option.
- Infobulle du Cœur : « (option de partie, active par défaut) ».
- Page Workshop : soldats, salle radio en toile (plus de dortoir brûlé), radios qui captent 243,0 MHz, options de la
  pile et du Rayon, et la version annoncée était encore la 0.2.0.
- README : la 0.5.0 n'est plus « en préparation » ; « une seule clôture entre le camp et le poste » (et non « au sud
  du poste ») ; la tuile `fencing_burnt_01_53` n'est plus posée ; la balise emportée.
- Commentaires du code sur les tenues remis à jour (ce sont eux qui avaient donné les infobulles fausses).
- Repérées par la traduction : « An Army logbook » (majuscule), « picked from 9 places », nom de l'option de la Lame
  (« un coup de lame allumée tue un zombie », « one hit with the lit blade kills a zombie »).

### Bancs
- `test_lore` : nouveau contrôle des textes montrés au joueur (plus de « masque à gaz », « gilet pare-balles »,
  « opérateurs radio », « dortoir » dans les infobulles et la page Workshop) et de la version de la page Workshop,
  qui doit être celle de `mod.info`. 2 399 vérifications, 12 mutations tuées sur 12.
- `test_balise` : pile comptée depuis la mise en route (sauvegarde de 45 jours, balise de la 0.5.0 sans heure),
  balise glissée dans un coffre, chaîne créée quand l'option est coupée. 1 382 contrôles, 79 mutations tuées sur 79.
- `test_core` et `test_saucer` : menu de debug caché pour un joueur `-debug` sans droit, `complete()` de la masse
  refusé. 16 cas / 70 mutations, 18 cas / 73 mutations.
- `test_site` : décharger le Rayon refusé aussi par `serverStart`, `animEvent` et `complete`. 51 cas, **380 mutations
  tuées sur 380** (passe complète, 7 en parallèle).
- `test_pilote` échouait depuis la 0.4.1 (10 échecs, pas vus à la sortie) : il prenait chaque ligne de
  `fileGuidTable.xml` pour un vêtement du mod, alors que la 0.4.1 y redéclare les vêtements du jeu de nos tenues. Il
  sépare maintenant les deux, et vérifie en plus que chaque vêtement du pilote y est redéclaré. Le mod ne change pas.
  432 contrôles, 0 échec ; 44 mutations tuées sur 44 ; sans la ligne de la combinaison de vol, il échoue.

### Quatre langues de plus

**Quatre langues de plus : espagnol, portugais du Brésil, russe et chinois simplifié.** Traductions faites par IA,
annoncées comme telles sur la page Workshop (« corrections welcome ») ; `modversion` ne change pas (0.5.1).

- `Translate/ES`, `PTBR`, `RU` : les 132 textes des fichiers EN, papiers compris, mêmes paramètres (`%1`, `%%`) et
  balises (`<br>`, `\n` des papiers). Noms repris de la traduction du jeu : villes (« Вест-Пойнт », « 西点镇 »…),
  véhicules (« Скорая помощь », « 骑士·林羚 (州警) »), Fort Knox, « Новая механика стрельбы » (nom russe de l'option
  « Chances d'infliger des dégâts »), autocinéma Onyx. Noms de rues en anglais, comme sur la carte du jeu. Registre du
  jeu : tutoiement en espagnol, « você » en portugais, vouvoiement en russe, point décimal partout (« 243.0 MHz »),
  ponctuation demi-chasse en chinois. Le nom du mod reste en anglais.
- `Translate/CN` : tout sauf les **papiers**, qui restent en anglais. Vérifié dans le jeu 42.22.2 : la fenêtre d'un
  papier n'écrit qu'avec les polices SDF (`PZAPI/ui/organisms/PrintMedia.lua` ; feuille en `SdfOldRegular`,
  `SdfCaveat`, `SdfOldBold` ; vue « texte » et titre en `SdfRegular`), qu'aucune langue ne remplace et qui n'ont aucun
  caractère chinois : la feuille serait vide et la vue texte en « ? » (`AtomUIText.updateInternalValues`). Les papiers
  chinois du jeu ont le même défaut. README (Langues, Limites connues) et page Workshop le disent.
- `Translate/ES_MX`, `ES_CL` : copies de `ES` (sans langue de base dans leur `language.json`, ces joueurs verraient
  l'anglais).
- `Mod.json` (FR, ES, PTBR, RU, CN et copies) : la description de la liste des mods est traduite, aussi en français ;
  le nom reste « Knox Visitor ».
- Les règles de l'histoire dans chaque langue : les papiers n'expliquent jamais pourquoi l'armée était là, l'avion est
  « perdu », jamais « abattu » ; WHIPPOORWILL 2, K-7, J-07, 58-K, 243.0 MHz, dates et heures du cahier gardées.
- Tampons des papiers traduits (« NO RECLAMADO », « RESERVADO », « НЕ ВЫКУПЛЕНО »…) et déplacés pour rester sur la
  feuille ; en russe, « ДЛЯ СЛУЖЕБНОГО ПОЛЬЗОВАНИЯ » est sur deux lignes (sur une seule, il dépasse la feuille).
- Bancs : `dev/test_lore.lua` vérifie les 8 dossiers de langue (mêmes clés, `Mod.json`, copies, phrases protégées
  et mots interdits de chaque langue, affichage dans chaque langue, pas de papiers en chinois). La limite « 900 octets
  par papier » est remplacée par la vraie : le banc refait le retour à la ligne du jeu avec ses polices (coupure à une
  espace quand la ligne atteint `autoWidth`, `lineHeight` × `scaleY`) et vérifie que le texte s'arrête avant le tampon
  ou le dessin placé dessous ; sans les polices du jeu, 900 caractères (et non octets). Conseils de chargement :
  1 280 pixels de large au plus avec la police du jeu (une seule ligne à l'écran) au lieu de 160 octets. 12 365
  vérifications, **23 mutations tuées sur 23** (+12). `dev/test_site.lua` : `Mod.json` n'est pas compté comme une clé
  du jeu.
- Contrôle `check_translations.py` (skill) : il signalait déjà en erreur les tampons déplacés de la version française
  (positions x différentes de EN) ; il permet maintenant de déplacer un élément de mise en page, et l'absence des
  papiers dans une langue que leurs polices n'écrivent pas (chinois). 0 erreur.

Contrôles hors jeu : `check_translations.py . --game …` 0 erreur ; `check_readme.py` 0 erreur ; `test_lore` 12 365
vérifications, mutations 23 / 23 ; `test_site` 51 cas ; `test_balise` 1 382 contrôles ; `test_pilote` 432 contrôles ;
`test_saucer` 18 cas ; `test_core` 16 cas ; `test_blade` 11 cas ; `test_effect` 10 cas.

#### ⏳ À essayer en jeu

1. Options > Langue > Español (España), puis Español (México) : noms, infobulles, options de partie, la balise
   (« bip... »), un papier ouvert (feuille et vue texte, tampon sur la feuille) ; description traduite dans la liste
   des mods.
2. Même chose en Português (Brasil) et en Russian : les papiers russes (lettres cyrilliques sur la feuille, tampon de
   la note sur deux lignes).
3. Chinese (Simplified) : tout en chinois sauf les papiers, en anglais et lisibles ; des caractères peuvent manquer
   (police du jeu), comme dans les menus du jeu.

## 0.5.0 — 04/12/2026

**En bref** : le cahier de l'opérateur radio (7e papier, caisse J-07 du poste, taille L), la balise de détresse du
copilote sur 243,0 MHz (chaîne de radio, « chaud et froid », voile et trousse au bout, pile), une seule clôture au sud
du poste, le convoi qui ne penche plus dans les virages (attelage abaissé, remorque allégée), le tracteur refait
(version B « Peinture d'époque ») et la remorque repeinte comme lui (« Tout en OTAN »). **Essai du joueur du
04/12/2026** : « je testé et c'est ok » ✅ (journal : convoi attelé conduit jusqu'à 37 km/h, virages compris, sans
erreur du mod). ⏳ Pas encore vue en jeu : la remorque repeinte (choisie le même matin). Bancs : `test_site` 51 cas,
378 mutations sur 378 ; `test_balise` 1 373 contrôles, 75 sur 75 ; `test_lore` 2 330 vérifications, 11 sur 11.

### La remorque repeinte (« Tout en OTAN »)

**Choix du joueur** (page à choix, 04/12/2026, parmi « aujourd'hui », « Tout en OTAN » et « vert uni ») : le métal
peint de la remorque (flancs, col de cygne, longerons, feux, rampes, tubes des béquilles, cadre de la cage) prend le
camouflage trois tons du tracteur B (même motif, mêmes couleurs, bords nets, fini mat, poussière) ; les rampes passent
de la tôle à damier à la peinture, les jantes au vert 383 du tracteur. Le bois, la tôle à damier du plateau, l'acier,
le caoutchouc, les chaînes, la moitié B, les fanions et la plaque ne changent pas. Même forme, mêmes uv, 2 994
triangles, `pz_style` 100. `convoi.py -- remorque` fait « otan » par défaut ; `--peinture=actuel` refait celle de la
0.4.0. Au passage, un défaut du constructeur corrigé : depuis le tracteur B, ses réglages de peinture débordaient sur
la remorque si on la refaisait (chaque véhicule repart maintenant des matériaux d'origine). Contrôles :
`check_vehicles` 0 erreur, `convoi_mesures` OK, `test_site` 51 cas OK.

### Le cahier de l'opérateur radio (feuille de route de l'histoire, étape 5)

Un **7e papier** : le **Cahier de l'opérateur radio** du poste Juliette, du 4 au 6 juillet 1993, en taille L
seulement (le poste d'écoute n'existe qu'en L). Il est **toujours** dans la caisse J-07 de la salle radio, avec la
note de l'armée. Ce qu'il raconte, heure par heure : la veille du 4 au soir, le dernier message de WHIPPOORWILL 2
(« contact bas et lent »), un seul parachute, la chute sur le poste à 22 h 52, les gens qui sortent des bois, les trois
petits passagers dans la cage du camion, une **balise qui bipe sur 243,0 MHz** quelque part dans les bois,
l'hélicoptère qui ne vient pas, la cage ouverte le 6 au matin, et la fin. Comme les autres papiers, il ne dit jamais
pourquoi le poste était là, ni où sont partis les passagers ; il écrit « tombé », jamais « abattu ».

- Objet `KnoxVisitor.RadioLog` (littérature, lecture rapide, modèle de livre du jeu), texte FR/EN dans
  `Print_Text.json`, mise en page de registre (papier ligné, marge rouge, écriture à la main) dans `Print_Media.json`.
- Icône `Item_KV_RadioLog.png` au style C « le fil vert » (le choix du joueur pour les papiers) : registre olive de
  l'armée, étiquette au pochoir, le crayon vert de l'opérateur posé dessus (`docs/outils/visuels/papiers_style_a.py`,
  fonction `cahier` ; les six autres icônes sont identiques à l'octet près).
- Placement : `KnoxVisitor.SITE_LORE_ITEMS` accepte une caisse (`where = "J07"`) ; le serveur ajoute le cahier en
  remplissant la caisse J-07 (`KV_SiteServer.lua`).
- Bancs : `test_lore` 2 258 vérifications OK (2 330 avec la balise) (7 papiers ; le cahier : du 4 au 6 juillet, 243,0, 22 h 52, jamais
  « abattu », mots interdits, 10 lignes, 888 octets au plus 900) ; `test_site` 51 cas OK (le cahier dans la J-07 et
  nulle part ailleurs) ; 2 mutations de plus, tuées.

⏳ En jeu : en taille L, ouvrir la caisse J-07 de la salle radio, lire le cahier (Inspecter), FR et EN.

### La balise (243,0 MHz) (feuille de route de l'histoire, étape 4)

**Quoi.** Le copilote de WHIPPOORWILL 2 s'est posé loin du site, et on ne le retrouve jamais. Sa **balise de détresse
bipe encore sur 243,0 MHz** (la vraie fréquence de détresse militaire). Une radio réglée sur 243,0 l'entend, et le
joueur suit le signal « au chaud et froid » jusqu'à l'endroit où il s'est posé : sa **voile pliée**, sa **trousse de
survie rangée en rang**, du plus grand au plus petit, et la **balise posée sur la voile**. Pas de corps, pas de papier.
Quand un joueur ramasse la balise, le signal s'arrête pour tout le monde.

**Pourquoi.** L'histoire validée par le joueur (relecture L3, § 1, § 3.4 et § 8 étape 4) : les deux hommes s'éjectent,
le poste voit un seul parachute ; le pilote se pose près du site (0.3.0) ; le copilote plus loin, jamais retrouvé ; sa
balise bipe encore le 9 juillet. Le cahier de l'opérateur radio (ci-dessus) l'entend le 5 et le 6 juillet.

**Ce qui a été fait** (`shared/KnoxVisitor/KV_Beacon.lua`, `server/KnoxVisitor/KV_BeaconServer.lua`,
`server/KnoxVisitor/KV_BeaconSpots.lua`, `client/KnoxVisitor/KV_BeaconClient.lua`) :
- **La chaîne de radio « Balise de détresse »** sur 243000 kHz, catégorie militaire, identifiant fixe `KV-BCN-243`,
  créée comme la chaîne d'urgence du jeu (`ISDynamicRadio.lua`) à l'événement `OnLoadRadioScripts` ; elle diffuse
  « bip... ... bip... ... bip... » tant que la balise bipe, plus rien ensuite. Prouvé dans le jar (`dev/jdis.py`) :
  l'événement part à **chaque** chargement d'un monde, sur le serveur et en solo (`ZomboidRadio.Init` @327-347 ; chez
  un joueur en multijoueur, `Init` s'arrête avant, @57-93) ; les chaînes ne sont pas dans la sauvegarde
  (`DynamicRadioChannel.LoadAiringBroadcast` ne fait rien) : **une partie existante a la chaîne dès son prochain
  chargement** ; `RadioScriptManager.AddChannel(chaîne, false)` ne remplace pas une chaîne déjà sur 243,0 (@4-24 : le
  mod relit sa chaîne par `getRadioChannel(uuid)` et le dit au journal) ; une émission s'arrête après sa dernière ligne
  (`RadioChannel.update` @42-67), le serveur en pose une nouvelle chaque minute de jeu ; sur un serveur, chaque ligne
  part à tous les joueurs (`ZomboidRadio.SendTransmission` → `GameServer.sendIsoWaveSignal` @39-111, paquet
  `WaveSignal`), et chacun la distribue à ses propres appareils (`WaveSignalPacket.processClient` →
  `DistributeTransmission`). Chaîne créée seulement si l'option « Site du crash » est active au chargement.
- **Les radios qui vont jusqu'à 243,0** (`media/scripts/generated/items/radio.txt`, réglage par pas de 0,2 MHz :
  `RWMChannel.lua:138`, `ISSliderPanel:setCurrentValue`) : les talkie-walkies `WalkieTalkie3` (25-300 MHz),
  `WalkieTalkie4` (10-500), `WalkieTalkie5` (militaire, 0,2-1000), la radio à dos `ManPackRadio`, les radios amateurs
  `HamRadio1`, `HamRadio2`, `HamRadioMakeShift`. Pas les talkie-walkies 1, 2 et bricolé, ni les postes FM ; pas les
  télés (une chaîne de radio ne va qu'aux radios : `DistributeTransmission` @199-211).
- **Le « chaud et froid »**, chez chaque joueur : toutes les 3,5 à 6 secondes réelles, si une radio est allumée sur
  243,0 dans son inventaire (ou en main), ou posée à 3 cases au plus (pas une télé), un bip s'affiche au-dessus de lui
  (`addLineChatElement`, affichage local : `ChatElement.addChatLine`) et un petit bip sonore joue pour lui seul (même
  méthode locale que le bourdonnement de la Lame). 6 niveaux, sans direction : plus de 1 500 cases « ...bip... »,
  800 à 1 500 « ..bip.. ..bip.. », 300 à 800 « bip... bip... », 100 à 300 « bip. bip. bip. », 10 à 100
  « BIP BIP BIP », moins de 10 « BIP-BIP-BIP », plus clair, plus fort et plus serré en approchant. Jamais plus d'un bip
  par période.
- **La place du copilote**, une par monde : à **250 à 500 cases** du centre du site, choisie parmi jusqu'à 8 points par
  endroit (69 en tout) vérifiés sur la carte vanilla par le nouvel outil `dev/cartes/balise.py` (`.lotpack`,
  `.lotheader`, `objects.lua` : forêt de préférence, sinon herbe ; ni route, ni chemin, ni eau, ni bâtiment à moins de
  60 cases, ni zone de ville, de route, de ferme ou d'histoire du jeu à moins de 20 cases, ni cellule d'un mod de carte
  B42 connu), selon le nombre du monde (graine) : le même à chaque chargement, même après un plantage. En jeu, un point
  qui a des pièces de bâtiment autour de lui (mod de carte inconnu) est sauté.
- **Les objets**, posés **une fois**, quand les 13 × 13 cases autour du point sont chargées : la première case qui
  convient en spirale (comme le pilote ; une case avec un arbre seulement s'il n'y a rien de mieux). La voile pliée :
  le **Parachute à replier** de Knox Parachute s'il est actif, sinon un **drap** du jeu (`Base.Sheet`) ; la trousse en
  rang : kit de premiers secours militaire, gourde, torche, couteau de chasse, allumettes, sifflet (objets du jeu) ; la
  **Balise de détresse** (`KnoxVisitor.DistressBeacon`, nouvel objet : l'aspect du talkie-walkie militaire du jeu,
  aucune image à nous) posée sur la voile. Drapeau dans le ModData du site et marque `KV_beacon` sur la case **avant**
  les objets : rien en double après un rechargement ou un plantage. Quand la balise est ramassée, la marque passe à 2 :
  après un plantage qui a perdu le ModData global, la balise redevient muette dès que la case est relue.
- **La fin du signal** : chaque minute de jeu, le serveur regarde l'inventaire des joueurs (sacs portés compris) ; dès
  que l'un d'eux a la balise, elle est trouvée pour tous (choix : le serveur regarde lui-même, plutôt qu'un message du
  joueur, comme pour les Rayons du Visiteur). Nouvelle option **« Pile de la balise »** (jours de jeu depuis le début
  de la partie, 0 à 365, 30 par défaut, 0 = jamais) : au bout, la balise se tait pour de bon.
- **Multijoueur** : le serveur décide de tout ; l'état `{ on, x, y, seq }` part à tous les joueurs à chaque changement,
  et à un joueur qui arrive et le demande (« beaconHello », redemandé toutes les 30 s tant que rien ne vient) ; un état
  plus ancien (numéro plus petit) est ignoré.
- **Sans site** (option coupée avant la construction) : ni chaîne, ni balise. Un site commencé garde sa balise.
- Son `KV_BeaconBeep.wav` synthétisé par `dev/son_balise.py` (aucun son de tiers) ; textes FR/EN.

**Bancs** : nouveau `dev/test_balise.lua` (jeu simulé strict, serveur et joueurs séparés, radio du jeu imitée d'après le
jar) : 1 373 contrôles OK — les 69 points contre les centres des trois tailles et 45 vrais plans, la chaîne (une fois
par chargement, fréquence prise, site coupé), le point (une fois, selon le monde, le même après un plantage, pièces
autour), les objets (une fois, fenêtre chargée, cases refusées, plantage), l'émission seulement quand la balise bipe,
les 6 niveaux et la cadence, radios posées et télés, trouvée (solo et à 2), la pile, multijoueur (2 joueurs, un en
retard, messages dans le désordre), sans site, radios du jeu ; **75 mutations, toutes tuées**. `test_site` 51 cas OK
(l'événement `OnLoadRadioScripts` ajouté à son jeu simulé ; ses scénarios chargent aussi les fichiers de la balise),
passage complet de ses 367 mutations : toutes tuées. `dev/cartes/balise.py --verifier` : à jour avec la carte.

⏳ En jeu (rien n'a encore été essayé) :
1. Nouvelle partie, `-debug`. Dans `console.txt` : `beacon: channel 243.0 MHz registered` puis, à la première minute,
   `beacon: copilot's point for spot X: x,y`.
2. Prendre un talkie-walkie militaire (WalkieTalkie5) avec une pile, l'allumer, ajouter une présélection à 243,0 MHz
   et s'y régler : la radio affiche « bip... ... bip... ... bip... », le nom de la chaîne est « Balise de
   détresse ».
3. Au-dessus du personnage, un bip toutes les 6 secondes environ, gris et faible loin du point ; s'en approcher (se
   téléporter vers `x,y` du journal par étapes : 2 000, 1 000, 500, 200, 50 cases) : le texte change, devient plus
   clair, plus serré ; le petit bip sonore monte. Aucun bip si la radio est éteinte, sur une autre fréquence, ou dans un
   sac ; une radio amateur posée à côté marche aussi.
4. Au point : la voile (drap, ou Parachute à replier avec Knox Parachute), la trousse en rang au sud, la balise sur la
   voile ; une ligne `beacon: copilot's things at x,y`. Vérifier que les objets se ramassent et que la balise se voit
   bien sur la voile (hauteur 0,1).
5. Ramasser la balise : la radio se tait, plus de bip ; ligne `beacon picked up by …`. Sauvegarder, recharger : toujours
   muette, rien en double au point.
6. Option « Pile de la balise » à 1 : après un jour de jeu, ligne `battery dead after 1 days`, plus de signal.
7. Multijoueur (Héberger + un 2e ordinateur) : les deux joueurs entendent la balise chacun à son niveau ; un joueur qui
   se connecte plus tard aussi ; quand l'un ramasse la balise, l'autre n'entend plus rien.
8. Une partie commencée avant la 0.5.0 : la chaîne et la balise arrivent au chargement suivant.

### La double clôture du poste (D15)

**Choix du joueur** (page de choix, 03/12/2026) : **B « le cordon seul »**. En taille L, le grillage du poste d'écoute
et le cordon du camp couraient côte à côte sur 18 cases, à 2 cases l'un de l'autre (défaut D15 de l'étude de la
finition du camp, classé « faible »). Le grillage du poste est retiré le long du cordon (côté v = 27, u = 7 à 24) ; deux
raccords de grillage (u = 7 et u = 25, v = 25 et 26) referment le poste contre le cordon, qui garde ses panneaux
d'avertissement. Le poste en miroir (endroit A) suit tout seul (`P.postLayer`). `KV_SitePost.lua` seulement.

Banc `test_site` : 51 cas OK ; nouveau contrôle des données du poste (plus de grillage le long du cordon, 4 raccords,
côté nord entier) ; le grillage compte 69 morceaux au lieu de 83 ; 2 mutations de plus (372), tuées.

En jeu (⏳) : nouvelle partie, site en taille L ; au sud du poste, une seule ligne (le cordon), le poste fermé par ses
deux raccords, aucun trou dans le grillage. Un site déjà construit garde ses deux lignes.

### Les virages du convoi

**Ce que le joueur a vu** (vidéo du 03/12/2026, 28 s, convoi attelé, faite avec l'ancienne boîte d'appui de la
remorque) : ❌ dans un virage serré à petite vitesse, pendant que la remorque pivote, le **tracteur penche d'environ
10°** sur le côté, puis se redresse en sortant du virage ; dans un autre virage serré, le **col de cygne semble passer
contre l'arrière de la cabine**. En ligne droite, en marche arrière, à l'attelage et au dételage : rien. Le tracteur
seul roule bien.

**Pourquoi** (lu dans le jeu 42.22.2 avec `dev/jdis.py`, calculé avec `dev/check_vehicles.py`) :
- **L'attelage.** `BaseVehicle.addPointConstraint` @216-284 pose `Bullet.add6DofConstraint` (« Trailer » dans un des
  noms) entre le point de l'attache du tracteur et celui de la remorque : attache + décalage du modèle, dans le repère
  de l'origine de chaque véhicule (`getAttachmentLocalPos` @25-52). Translation bloquée, angles limités à ±45°, ±90°,
  ±3°. Attache molle 2 s (ERP 0,02 @344-348), puis ERP 0,2 (`checkTrailerAttachTime` @58-83). Le jeu n'ajoute aucune
  force à une remorque : `CarController.updateTrailer` @0-290 lui donne seulement moteur 1e-4, frein 0, braquage 0. La
  bibliothèque physique du jeu (`libPZBullet.dylib`) contient `btGeneric6DofConstraint` : d'après Bullet
  (`calculateAngleInfo`, `matrixToEulerXYZ`), l'angle limité à ±3° est un **roulis autour de l'axe avant du
  tracteur**. Il vaut : roulis du tracteur − roulis de la remorque ÷ cos(lacet) + tangage du tracteur × tan(lacet) ;
  le tangage de la remorque n'y entre pas (vérifié par le calcul : `dev/convoi/virages.py`, partie 1). À 75° de
  lacet, 1° de roulis de la remorque compte pour 3,9°, et 1° de tangage du tracteur pour 3,7°.
- **Le centre de masse physique est l'origine du véhicule.** `centerOfMassOffset` n'est jamais envoyé au moteur
  physique : `VehicleScript.toBullet` ne l'écrit que comme centre de la boîte du châssis (@349-469) ou de la boîte
  `extents` s'il n'y a aucune boîte (@472-587). `Bullet.addVehicle` (`CarController.<init>` @240-285) ne reçoit que la
  position, la rotation et le nom. La bibliothèque n'a pas `calculatePrincipalAxisTransform`. Les journaux du joueur
  du 03/12/2026 le confirment : tracteur seul penché de 0,08° et 0,03°, attelé 0,29° et 0,10°, remorque attelée 0,25°,
  origine du tracteur 0,458 seul et 0,449 attelé. Avec le centre de masse à l'origine, le calcul donne 0,075°,
  0,025°, 0,284°, 0,094°, 0,25°, 0,459 et 0,450. Avec `centerOfMassOffset`, il donnerait 0,032°, 0,011°, 0,145°,
  0,048°, 0,09°, 0,459 et 0,454 (`dev/convoi/virages.py`, partie 2).
- **Donc la remorque pesait sur la sellette bien plus que prévu.** Son origine est 3,30 cases derrière le pivot :
  **63 %** de ses 468 kg allaient sur la sellette (2 870 N), et non un tiers. Les roues arrière du tracteur portaient
  5 010 et 5 280 N, soit **725 N sous le plafond** de 6 000 N par roue (force de suspension maximale de Bullet). Dans le
  calcul à ressorts plafonnés, la 1re roue arrive au plafond à 2 750 N·m de roulis. Au-delà de 5 300 N·m, le tracteur
  attelé **n'a plus d'équilibre** : il se couche jusqu'à ce que quelque chose l'arrête. Le tracteur seul tient jusqu'à
  7 300 N·m.
- **Et l'attelage était haut.** Il était à 1,06 case du sol, 0,61 au-dessus du centre de masse physique du tracteur.
  Les 26 véhicules du jeu qui ont une attache « trailer » l'ont entre −0,61 et +0,20 de leur origine (0,49 du sol en
  médiane). Les forces de côté des pneus du tracteur agissent à 0,28 du sol (`rollInfluence` 0,4). Une poussée de
  côté de la remorque fait donc rouler le tracteur avec un bras de 0,79. Les 4 roues de la remorque tiennent au
  moins 6 850 N de côté (`wheelFriction` 4 × leur charge). C'est peut-être jusqu'à 1,5 fois plus, si le code natif
  multiplie aussi par l'adhérence du pneu (`BaseVehicle.updatePartStats` @142-196, `updateBulletStatsWheel` @124-137 ;
  le code natif n'est pas lisible). Cela donne au pire **5 400 à 8 100 N·m, au-dessus des 5 300 N·m** où le tracteur
  n'a plus d'équilibre. Cela colle avec ce que montre la vidéo : un tracteur qui se couche pendant que la remorque
  pivote, puis se redresse. La même hauteur fait aussi tanguer le tracteur quand la remorque tire (bras 1,06), et ce
  tangage compte × tan(lacet) dans le roulis limité de l'attache.
- **Le col contre la cabine : les dessins se croisent, pas la physique.** Les boîtes de collision des deux véhicules
  restent séparées d'au moins **0,23 case** (0,24 avec l'ancien attelage) sur tout le lacet de −90° à +90°, avec ±3°
  de roulis et ±5° de tangage (`dev/check_vehicles.py`, règle 10 ; au plus près : à 34°, la boîte arrière du tracteur
  et celle de la moitié B). Mais les **modèles** se croisent : la plaque du col de cygne (1,00 case de chaque côté, son
  avant 0,55 devant le pivot, y 1,02 à 1,26) tourne autour du pivot et entre, dès **13° de lacet**, dans les deux
  coffres derrière la cabine (y 1,00 à 1,24), puis vers 45° dans le bas de la roue de secours et son support, jusqu'à
  0,2 case (`dev/convoi/virages.py`, partie 3 ; tout ce qui est à moins de 1,14 case du pivot à cette hauteur est
  touché). C'est ce que montre la vidéo. Le script ne peut pas le régler sans déplacer l'attelage, donc le dessin : ❌
  reste à refaire dans Blender (voir plus bas).
- Non prouvé sans faire tourner le jeu : l'enchaînement exact pendant la vidéo (quelle force, à quel lacet). Les
  chiffres montrent seulement que la marge était nulle.

**Correction** (`KV_Convoy.txt`, deux réglages) :
- **Attelage abaissé de 0,62 des deux côtés** : attache `trailer` du tracteur `0.0 1.02 -1.70` → `0.0 0.40 -1.70`, et
  celle de la remorque `0.0 1.02 3.30` → `0.0 0.40 3.30`. L'attelage est maintenant à la hauteur de l'origine du
  tracteur (0,45 du sol, comme les véhicules du jeu). Comme les deux points descendent de la même hauteur, les deux
  véhicules attelés restent **à la même place qu'avant** : le col reste posé sur la sellette dessinée (y 1,02), et
  `convoi_mesures.py` le contrôle (`PIVOT_Y`). Le menu d'attelage ne compare que x et y (`canAttachTrailer` @125-150).
  Bras de roulis 0,79 → **0,18**, bras de tangage 1,06 → 0,45.
- **Remorque 400 → 200** (comme la remorque du jeu ; 268 kg en jeu) : 1 650 N sur la sellette, roues arrière du
  tracteur à 4 480 et 4 650 N (**1 350 N de marge**). La 1re roue arrive au plafond à 4 400 N·m, et le tracteur garde
  son équilibre jusqu'à 6 200 N·m. Le tangage du tracteur attelé passe de 0,28° à 0,19°. La pose de la remorque,
  attelée ou dételée, ne dépend pas de sa masse.
- Au pire (toute l'adhérence de côté de la remorque, 3 920 à 5 880 N), le roulis vaut maintenant **690 à 1 040 N·m**,
  soit 11 à 17 % du seuil (avant : 102 à 152 %).
- Rien d'autre ne change. L'origine du tracteur reste à 0,45 du sol (0,454 attelé), donc on monte toujours dedans.
  L'appui avant de la remorque reste en bas à y −0,03 : dételée, elle repose presque à plat (environ 0,5°). Attelée,
  l'appui est à 2,6 cm de la route (avant : 2,2). Les commentaires du script disent maintenant que `centerOfMassOffset`
  ne sert qu'au jeu (boîte `extents`).

**Contrôles** :
- `dev/check_vehicles.py` : la règle 5 met le centre de masse à l'origine et donne les deux seuils de roulis.
  Nouvelle **règle 9** : hauteur de l'attelage au-dessus de l'origine, au plus 0,25 (jeu : −0,61 à +0,20). Nouvelle
  **règle 10** : boîtes des deux véhicules attelés séparées de −90° à +90° de lacet. Sur l'ancien script, deux
  ATTENTION (roue à 89 % du plafond, attelage à +0,62) ; sur le nouveau, **0 erreur, 0 attention**.
- `dev/blender/convoi_mesures.py` : OK.
- Banc `test_site` : 51 cas OK.

**Essais en jeu à faire** (⏳, sur un nouveau monde ou avec le menu de debug « Convoy ») :
- ⏳ **Virages serrés à petite vitesse** (5 à 10 km/h), à gauche puis à droite, jusqu'à ce que la remorque fasse un
  angle d'environ 80° : le tracteur reste droit, sans pencher, sans tressauter.
- ⏳ **Virages serrés à vitesse moyenne** (20 à 30 km/h), dans les deux sens, puis un S : pas de bascule. Vu de près,
  le col reste posé sur la sellette.
- ⏳ **Atteler et dételer** par le menu radial : la remorque vient se poser sans saut. Dételée, elle reste presque à
  plat sur ses béquilles à roues.
- ⏳ **Marche arrière** attelé, droit puis en tournant un peu.
- ⏳ **Monter dans le tracteur attelé** (touche E) et en descendre ; une ligne `convoy near` donne les angles
  (attendu : environ −179,8 / 179,9 pour le tracteur attelé).
- ⏳ La remorque n'accroche pas le sol dans les virages (pas de bruit de frottement, pas de saut de l'avant).
- ❌ puis réglé par le tracteur refait (version B, plus bas) : dès 13° de lacet, la plaque du col traverse les coffres derrière la cabine, puis le bas
  de la roue de secours (dessins seulement).

**Fait ensuite** (tracteur B, plus bas ; le joueur l'a choisi parmi 3 versions) : sortir l'arrière de la cabine du cercle que
balaie la plaque du col (1,14 case autour du pivot, de y 1,00 à 1,26). Pistes : coffres déplacés sous la cabine ou le
long des longerons (sous y 0,98), roue de secours remontée ou posée à plat sur le support ; ou plaque du col arrondie
et rétrécie à l'avant, comme les vrais cols de cygne ; ou les deux, en plus petit. Contrôle prêt :
`dev/convoi/virages.py`, partie 3 (« premier recouvrement : aucun » attendu).

### Le tracteur refait (version B « Peinture d'époque »)

**Demande du joueur** : « on améliorera l'esthétique du camion plus tard ». Trois versions faites dans Blender (A
« Finition », B « Peinture d'époque », C « Silhouette ») et le tracteur d'aujourd'hui, montrés sur une page à choix ;
**le joueur a choisi B** (03/12/2026). Le modèle de A (calandre en creux, pare-chocs et crochets, rétroviseurs sur bras,
marchepieds, échappement avec pare-chaleur, jerricans, contours des portes, pochoirs des deux côtés, plaque de pont
jaune au numéro inventé) peint dans le camouflage trois tons de l'armée américaine de 1993 : vert, brun, noir (46, 40,
14 %), mat et poussiéreux, bords nets. Mêmes dimensions, roues, sellette, boîtes physiques et conduite.

**Le col de cygne dans la cabine** (vidéo du joueur du 03/12/2026) : la plaque du col (±1,00 de large, y 1,02 à 1,26)
traversait les coffres derrière la cabine dès 13° de lacet, puis la roue de secours vers 45°, et les ailes arrière
(haut à y 1,10) étaient sous le col même en ligne droite. Maintenant : plus de roue de secours debout, le coffre et les
jerricans contre la cabine, ailes arrière abaissées au plateau (haut à 0,995) ; le constructeur compte les points du
tracteur sur le chemin du col de −90° à +90° : 0 (1 242 avant).

Chiffres : caisse 626 triangles (1 138 en tout, budget 1 200), texture 512 × 512, 55,5 px par case (51,6 avant),
`pz_style` 100. Contrôles : `check_vehicles` 0 erreur (pneus : deux couches d'uv), `convoi_mesures` OK, `test_site` 51
cas OK. `convoi.py -- tracteur` fait B par défaut ; `--style=actuel` refait le tracteur de la 0.4.0.

En jeu (⏳) : le tracteur posé (menu de debug) : couleurs sous la lumière du jeu, pochoirs, pneus noirs ; virages serrés
attelé : le col ne traverse plus l'arrière de la cabine. La remorque garde sa peinture actuelle (la repeindre pareil
serait un autre travail).

## 0.4.1 — 04/12/2026

**Des soldats en sous-vêtements au site, et des vêtements qui changeaient sans cesse** (journal, deux vidéos et une
capture du joueur, 03/12/2026, 0.4.0, endroit H, taille L). Le journal disait toutes les 7 secondes environ : « site
sweep: 186 zombie(s) in the site, 127 naked, 88 re-dressed at once ». Après une première correction, une ligne de
diagnostic a donné la clé : « outfit KV_ArmyNBC without its piece Hat_NBCmask; visible clothes:
Base.Briefs_SmallTrunks_WhiteTINT » : le soldat ne portait qu'une culotte. Le joueur : « certains zombies sont toujours
avec juste leurs culottes […] tu peux les remplacer par d'autres zombies militaires de base ».

- **La cause** (jeu 42.22.2, `dev/jdis.py`) : dans la version 42, chaque GUID de vêtement est préfixé par le mod qui le
  déclare (« game-… » pour le jeu, « KnoxVisitor-… » pour nous : `ZomboidFileSystem.loadFileGuidTable` @54-61,
  @174-219, `FileGuidTable.setModID` @27-38), et une tenue de notre `clothing.xml` cherche ses vêtements avec **notre**
  préfixe (`OutfitManager.parse` @87-110, `ClothingItemReference.setModID` @0-46). Les vêtements du jeu de nos tenues
  n'étaient pas déclarés dans notre `fileGuidTable.xml` : `OutfitManager.getClothingItem` rendait nil et la tenue
  était sautée sans message (`ClothingItemReference.randomize` @75-92, `HumanVisual.dressInOutfit` @236-248). Restait
  la culotte au hasard de `IsoZombie.dressInNamedOutfit` (@68 ; `UnderwearDefinition.addRandomUnderwear` @14-25 : rien
  dans 29 % des tirages, les « graines qui laissent nu » vues le 02/12). Touchés : `KV_ArmyCombat`, `KV_ArmyNBC` et le
  pilote (`KV_Pilot` : le jeu lui ajoutait un haut au hasard, d'où le débardeur du 02/12). `KV_HazmatArmy` (un seul
  vêtement, le nôtre) n'était pas touché. Un autre mod du Workshop fait la même déclaration (« Explosives »).
- **Correction 1** : les 34 vêtements du jeu de nos tenues sont déclarés dans `media/fileGuidTable.xml` du mod, avec
  leur chemin et leur GUID du jeu (le fichier du jeu n'est pas copié). Le pilote porte enfin sa combinaison de vol.
- **Correction 2 (demande du joueur)** : les soldats du site, du poste, du barrage et de la zone `KV_Site` portent la
  **tenue militaire de base du jeu** (`ArmyCamoGreen`, 63 % des zombies avec les officiers) ; plus de masques à gaz.
  `KV_ArmyCombat` et `KV_ArmyNBC` restent définies pour les zombies des sauvegardes.
- **Correction 3** (`KV_Dress.lua`) : un zombie en sous-vêtements seulement compte comme nu (liste des sous-vêtements
  du jeu, emplacements `underwear*` et `socks`) ; le balayage du site rhabille un zombie nu d'une tenue retirée dans la
  tenue de base du jeu, et ne rhabille plus jamais un zombie habillé ; `D.reseed` garde le premier tirage habillé au
  lieu du dernier ; une ligne de journal, une fois par partie, liste les vêtements d'un soldat habillé sans sa pièce.
  Après relecture du code : le balayage ne touche que nos tenues et celles de la zone (une tenue du jeu faite pour les
  sous-vêtements, Naked ou Stripper, reste telle quelle) ; un zombie d'une sauvegarde est d'abord rhabillé dans sa
  propre tenue, complète maintenant (en multijoueur, les joueurs l'habillent par le même numéro), et passe à la tenue
  de base du jeu seulement s'il reste nu.

Banc `test_site` : 51 cas OK ; nouveaux contrôles : chaque vêtement de nos tenues déclaré dans le `fileGuidTable` du
mod (34 du jeu + la combinaison) ; soldats en tenue de base partout, aucun masque à gaz ; un zombie en culotte d'une
tenue retirée rhabillé en soldat de base ; un soldat habillé jamais rhabillé ; aucun nu à la naissance même si la
pièce n'est jamais vue. Mutations : 374 sur 374 tuées (passage complet) ; 7 de plus pour la 0.4.1, 8 réécrites,
2 retirées parce qu'elles ne changeaient plus rien (opérateurs radio et officiers : tous les soldats ont la même tenue).

**Essai du 04/12/2026 (matin)**, nouvelle partie, endroit E, taille L, avec Knox Parachute : « Pilote, camion et zombie
ok » ✅. Le journal : après le chargement du site, le balayage compte **0 nu** à chaque minute (290 zombies : 183
soldats en tenue de base, 14 officiers, 2 Ghillie, 37 combinaisons jaunes, 54 kaki) ; les zombies de la région arrivés
sans tenue sont habillés aussitôt ; le pilote posé à sa place (6436, 10972), son parachute dans l'inventaire ; aucune
erreur du mod. ⏳ Encore à voir : une sauvegarde de la 0.4.0 rechargée (ses zombies en culotte rhabillés) ; en
multijoueur.

## 0.4.0 — 03/12/2026

**En bref** : une zone militaire très gardée (plus d'épaves ni de bâtiment brûlé, que des militaires, tous les types :
casques, masques à gaz, combinaisons kaki et jaunes, zombies nus rhabillés), l'ambulance du jeu, un barrage de police
et de l'armée à l'entrée de la piste, la moitié B moins blanche, les bords de la piste comme les chemins du jeu, et le
convoi réparé (trop lourd pour le moteur physique du jeu, origine du tracteur au ras du sol). Vu en jeu : les zombies
rhabillés ✅, le pilote ✅, le tracteur seul qui roule ✅, le barrage et la zone ✅, **le convoi attelé : on y monte, il
roule, on le dételle et on le réattelle** ✅ (essai du 03/12/2026, soir), dételée la remorque reste presque à plat
sur deux petites roues de support (idée du joueur) ✅. Refaits le soir même après l'essai : l'avant de la remorque
(**béquilles à roues jumelées**, version A choisie par le joueur parmi trois) et les **pneus rayés** du convoi (cause
trouvée dans le jeu : le shader des roues lit une 2e couche d'uv), vus en jeu le soir même ✅. Pas encore vus : les nouveaux bords de piste, la
moitié B assombrie ⏳.

Banc hors jeu (`dev/test_site.lua`) : 51 cas OK, 370 mutations sur 370 tuées (passage complet sur le code de la
0.4.0) ; `dev/check_vehicles.py` 0 erreur (avec la règle des deux couches d'uv des roues).

### Essai du 03/12/2026 (soir) : le convoi attelé roule

- ✅ **On monte dans le tracteur attelé** (touche E : marche, porte, montée). Les messages d'erreur vus à l'ouverture de
  la porte venaient du journal de debug `convoy enter:` lui-même (une action de porte n'a pas de numéro de place ;
  `KV_ConvoyDrive.lua`), pas du jeu : corrigé, le journal saute ce cas.
- ✅ **Le convoi attelé roule** : jusqu'à 22 km/h dans l'essai, marche arrière, virages. Masses en jeu (journal) :
  tracteur **1 452 kg**, remorque **468 kg**, comme prévu par `dev/check_vehicles.py` ; tracteur attelé droit
  (0,2° au lieu de 5,2°), origine à 0,18–0,20 étage (au lieu de -0,06).
- ✅ **Dételer et réatteler** par le menu radial du véhicule.
- ❌ puis ✅ **Dételée, l'avant de la remorque piquait du nez** (3,8°) : la boîte invisible des béquilles touchait le
  sol 20 cm sous leurs pieds, qui s'enfonçaient dans la route. Première correction (boîte au niveau des pieds,
  environ 2°) : « l'avant descend encore ». **Correction retenue, idée du joueur** : deux **petites roues de support**
  à la place des béquilles et la boîte « appui avant » au même niveau : attelée, 3 cm au-dessus de la route ;
  dételée, presque à plat. Le joueur : « c'est bien mieux ».
- ❌ puis ✅ **Les petites roues ne se voyaient pas** (« il n'y a pas les petites roues ») : elles étaient dans le
  modèle, mais sous le col (x ±0,60, le col fait ±0,70), qui les cachait. Déplacées sous le **bord avant du plateau
  bas**, sur les côtés (`dev/blender/convoi_remorque.py` : x ±0,88, z 1,00, rayon 0,15, bas à y -0,03), appui avant
  élargi. Remorque 2 954 triangles (budget 3 000), `pz_style` 100. Photo suivante du joueur, sous un autre angle et
  encore à l'ancienne place : « je les vois, les mini roues » ✅, puis « c'est très très mal fait » ❌ : en jeu, le pneu
  paraît clair (beige) au lieu de noir, la patte est un fil, l'ensemble a l'air d'un jouet collé sous le plateau. Les
  pneus arrière du tracteur ont le même genre de défaut (couleurs du camouflage), alors que le rendu Blender, fait
  avec les mêmes fichiers, les montre noirs : la cause n'est pas encore trouvée (piste écartée : des coordonnées de
  texture hors de l'image, il n'y en a aucune). À refaire, avec 3 versions au choix du joueur.
- ✅ **L'avant de la remorque refait** (4 agents à la demande du joueur) : trois versions faites dans Blender (A
  béquilles à roues jumelées, B béquilles à patins, C roues pivotantes), montrées sur une page à choix ; **le joueur a
  choisi A**. Deux béquilles télescopiques aux coins avant du plateau bas, un peu en dehors des flancs (x ±1,00 à
  ±1,10) : tube carré olive, tube intérieur en acier, traverse, boîte de manivelle et manivelle repliée, et au pied
  deux roues pleines noires (rayon 0,14, moyeu acier). Point le plus bas à y -0,03 ; appui avant `offset = 0.0 0.07
  0.99`, `extents = 2.35 0.20 0.28`. Caoutchouc et acier dans un bloc sombre de l'atlas, 1,8 fois plus dense, sans
  boue, là où le calque de rouille du jeu (`Veh_Rust`) est vide ; la remorque est réduite à 512 × 256 dans le jeu
  (`maxVehicleTextureSize`) et les roues restent noires à cette taille. Remorque 2 994 triangles (budget 3 000),
  `pz_style` 100, aucun contact avec le tracteur jusqu'à 90° de virage (calcul dans Blender). Vu en jeu, attelée et
  dételée : « C'est bon, cela fonctionne bien » (essai du 03/12/2026, 19 h) ✅.
- ❌ puis ✅ **Pneus rayés** (photo du joueur) : les pneus arrière du tracteur prenaient les couleurs du camouflage
  (vert, beige, traits bleus). Cause trouvée et corrigée le soir même : voir plus bas « Les pneus camouflés du convoi ».
  Vus en jeu : pneus noirs ✅ (même essai).
- ⏳ **L'esthétique du camion** sera reprise plus tard (demande du joueur).
- ❌ **Virages serrés attelé** (vidéo du joueur, 28 s) : pendant le virage, le **tracteur penche** nettement sur le
  côté puis se redresse, et le col de la remorque passe contre l'arrière de la cabine. À reprendre plus tard (demande
  du joueur). Pistes, non vérifiées : l'attache est haute (1,02 au-dessus de l'origine du tracteur) et la remorque
  pèse un tiers du tracteur, ce qui fait basculer le tracteur ; l'attache limite le roulis entre les deux véhicules à
  ±3°, et en virage serré une pente de la remorque peut compter comme du roulis ; les boîtes physiques ne se
  touchent pas en ligne droite (calcul sur `KV_Convoy.txt` : 0,75 m d'écart), à revoir en virage ⏳.


**Une zone militaire très gardée** (essai du joueur du 02/12/2026, captures : « Le bâtiment brûlé n'a rien à faire là,
tout comme les épaves de voitures. Cela doit être une zone militaire très sécurisée. […] il faudrait que des militaires,
en combinaison contre les maladies. Il faudrait aussi une ambulance. »).

Déjà fait (branche `v0.4/zone`) :
- **plus de dortoir brûlé** au poste d'écoute (ses murs brûlés et ses deux tas de cendres) ; sa zone de zombies devient
  « COUR » ;
- **plus d'épaves** : ni le pick-up brûlé du parc du poste (`Base.PickupBurnt`), ni la camionnette brûlée des tailles M
  et L (`Base.PickUpVanBurnt`) ;
- **le grillage nord du poste est réparé** : plus de morceaux brûlés là où la moitié B a glissé (la trace de la glissade
  reste, c'est celle du crash) ;
- **plus de civils** parmi les zombies du site : les scientifiques, médecins et infirmières du plan sont en combinaison de
  protection, le cuisinier et le mécanicien en soldats ; parts : 63 % de soldats, 37 % de combinaisons (avant : 60 %,
  25 %, et 15 % de civils). L'infobulle de l'option « Zombies du site » le dit.

**Plus de zombies nus** (vidéo du joueur du 02/12/2026 : autour du convoi, beaucoup de zombies du poste en
sous-vêtements) — nouveau `server/KnoxVisitor/KV_Dress.lua`, par lequel passent tous nos zombies (site, poste, pilote) :
- la cause, lue dans le jeu 42.22.2 (`dev/jdis.py`) : `addZombiesInOutfit` crée le zombie, lance `OnZombieCreate`, le
  note dans la réserve de la population avec sa tenue **de ce moment** (0 en solo, celle de la zone sur un serveur),
  tire son sexe, puis l'habille (`LuaManager$GlobalObject.addZombiesInOutfit` @129-320 ;
  `VirtualZombieManager.createRealZombieAlways` @39-44 puis `ZombiePopulationManager.registerZombie` @184-193). La ligne
  « Spawning new … Zed, Dressed in … » de la console est écrite avant l'habillage (@186-302) : elle ne prouve rien. Le
  zombie reste **nu** si un vêtement de sa tenue n'est pas encore chargé (`IsoZombie.dressInNamedOutfit` @51-67 :
  chargement asynchrone ; seul un zombie déjà affiché est rhabillé quand il arrive, `IsoZombie.clothingItemChanged`
  @5-71, `IsoGameCharacter.setAddedToModelManager` @36, `ModelManager.Add` @85 puis @246 : les nôtres naissent hors de
  l'écran) ⏳ (déclencheur exact non prouvé sans le jeu : la console le dira), ou si sa tenue n'existe pas pour son sexe
  (`PersistentOutfits.pickOutfitFemale` @12-17 rend 0, `IsoZombie.dressInPersistentOutfitID` @24-28 s'arrête) ;
- **Ghillie : 0 % de femmes** au poste (avant 10 %) : la tenue n'existe qu'en homme dans le `clothing.xml` du jeu ;
- le zombie est habillé **dans `OnZombieCreate`**, avant sa fiche de réserve : la fiche a la bonne tenue (avant : 0 ou
  celle de la zone ; un zombie revenu de la réserve par elle était rhabillé au hasard, en civil) ; son sexe, tiré par le
  mod, est passé à `addZombiesInOutfit` (100 ou 0 %) ; après l'appel, il reprend le même numéro de tenue que sa fiche
  (`dressInPersistentOutfitID`, même aspect avant et après la réserve) ;
- un zombie né nu est **rhabillé** quelques instants plus tard avec le même numéro (`dressInPersistentOutfitID`,
  `resetModelNextFrame`), jusqu'à 6 fois ; le numéro est comparé avant (le jeu réutilise les objets zombie,
  `createZombieOutsideWorld` @173-230) ;
- **une ligne « dress: » par minute de jeu** dans la console : nés, habillés à la naissance, nés nus, sans tenue pour
  leur sexe, rhabillés, habillés par le jeu, encore nus, perdus ;
- multijoueur : tout sur le serveur ; les joueurs reçoivent le numéro de tenue avec le zombie (`ZombiePacket.set`
  @15-18) et habillent par lui (`NetworkZombieSimulator.parseZombie` @156-164) ; le rhabillage garde le même numéro.
  Il habille aussi la copie du serveur, qui compte pour le cadavre (`IsoZombie.DoZombieInventory` @22-33 ne rhabille
  pas) et pour reconnaître **le pilote**, qui passe maintenant par le même chemin.

**Les zombies de la région en tenue de l'armée sur le site** — nouveau `shared/KnoxVisitor/KV_SiteZone.lua` et
section 7 de `KV_SiteServer.lua` :
- le jeu habille un zombie ordinaire selon la zone de sa case : en solo à son premier affichage, sur un serveur dès sa
  création (`ZombiesZoneDefinition.dressInRandomOutfit` @8-106, `pickPersistentOutfit` @0-35, `getDefinitionZoneAt`
  @0-84) ; un mod peut ajouter une définition à la table Lua `ZombiesZoneDefinition` (relue après chaque fichier Lua :
  `LuaManager.RunLuaInternal` @266-267) ;
- définition **`ZombiesZoneDefinition.KV_Site`** : d'abord `KV_ArmyCombat` 70, `HazardSuit` 31, total 101 (maintenant
  les quatre tenues de [Tous les types de militaires](#tous-les-types-de-militaires), total 200) ; deux sexes chacune ;
  total > 100 : le tirage se fait sur le total, toujours une de nos tenues (`getRandomOutfitInSetList` @36-61) ;
  `maleChance = 70` (environ 15 % de femmes). La zone « Army » du jeu ne suffirait pas : 15 sur 100, le reste en civil
  (`media/lua/shared/NPCs/ZombiesZoneDefinition.lua:1248-1277`) ;
- le serveur (et le solo) pose à `OnLoadedMapZones` une zone `ZombiesType` nommée `KV_Site` sur le rectangle du plan
  (camp et poste) **plus 8 cases** (`getWorld():registerZone` : `IsoWorld.registerZone` @0-18 →
  `IsoMetaGrid.registerZone` @12-204) ; les zones sont **enregistrées avec la carte** (`map_zone.bin` :
  `IsoMetaGrid.saveZone` @36-69) et reviennent avant `OnLoadedMapZones` (`IsoWorld.init` @3157-3178,
  `IsoMetaGrid.loadZone` @70-331) : il cherche d'abord la sienne (nom et type, `getZonesIntersecting`), retire les
  doublons et l'ancienne taille (`removeZone`), et n'en pose pas si le site est coupé avant d'avoir commencé ;
- rien chez les joueurs (ils habillent par le numéro reçu : `ModelManager.dressInRandomOutfit` @29-61) ;
- limite : un zombie déjà vu ailleurs (sa tenue est dans sa fiche) garde sa tenue en entrant ; le nombre de zombies de
  la région ne peut pas être baissé depuis Lua (densité lue une fois, en natif : `MapCollisionData.init` @317-336).

Choix du joueur sur les pages, faits ensuite dans cette version : [l'ambulance](#lambulance) et [tous les types de
militaires](#tous-les-types-de-militaires) (masques à gaz, combinaisons NBC kaki de l'armée).

Essais en jeu à faire (⏳) :
- ⏳ **aucun zombie nu** au site et au poste (autour du convoi aussi), en solo ; la console a des lignes
  `[KnoxVisitor] dress:` (s'il y a « waiting for clothes » puis « re-dressed », le cas des vêtements en retard existait) ;
- ⏳ **les zombies de la région en tenue de l'armée dans le site** : une ligne `[KnoxVisitor] site: zone KV_Site at …`
  au début d'un nouveau monde ; sur le site et à quelques cases autour, seulement des soldats et des combinaisons (sauf
  ceux qui suivent le joueur depuis ailleurs) ; dehors, des tenues ordinaires ;
- ⏳ après une sauvegarde et un rechargement : toujours une seule ligne de zone (pas de « zone … at » de nouveau), mêmes
  tenues ;
- ⏳ le pilote (avec Knox Parachute) habillé et reconnu à sa mort (parachute sur le cadavre) ;
- ⏳ en multijoueur (serveur dédié) : mêmes tenues chez les joueurs, aucun nu.

Bancs :
- `test_site` **47 cas OK** (44 avant), dont 3 nouveaux : « tenues » (chaque tenue tirée par le site, le poste, le
  pilote et la zone existe pour le sexe tiré, dans le `clothing.xml` du jeu ou du mod ; zone : total > 100, deux sexes),
  « habillage » (vêtements en retard simulés : des zombies nés nus, tous rhabillés, fiche = tenue, retour de la réserve
  identique, objet réutilisé pas touché, journal ; serveur et joueur), « zone KV_Site » (1 500 zombies de la région dans
  la zone : 68 % de soldats, 32 % de combinaisons, 17 % de femmes ; dehors : ordinaires ; la zone Army du jeu : surtout
  des civils ; une seule zone après rechargement ; taille changée, site coupé, site commencé puis coupé ; serveur
  seulement). Le jeu simulé suit maintenant l'ordre du jeu dans `addZombiesInOutfit`, les numéros de tenue, les
  vêtements chargés en retard, et charge les définitions de zones du jeu. **17 nouvelles mutations, toutes tuées**
  (lancées une à une) ; 30 anciennes qui touchent aux zombies refaites : tuées ; ⏳ le passage complet des 300 ;
- `test_pilote` **418 contrôles OK**, **44 mutations tuées sur 44** (2 nouvelles : pilote sans `KV_Dress`,
  `KV_Dress.lua` pas chargé ; « deux zombies » et « autre forme d'appel » refaites sur le nouvel appel) ;
- `kahlua_limits.py mod` : 33 fichiers, 128 locales au plus.

Avant (même branche) : `test_site` 44 cas OK (comptes revus : 7 véhicules au lieu de 9, glissade de 13 cases sans le
dortoir, que des soldats et des combinaisons sur les 27 plans) ; 2 mutations de plus (« scientifiques civils revenus »,
« plus de combinaisons ») et « peu de soldats » remise à jour : tuées.

### La moitié B moins blanche (version A, choisie par le joueur le 03/12/2026)

Vidéo du joueur du 02/12/2026 : sur la remorque du convoi, la moitié B de la soucoupe paraît **presque blanche** à côté
de l'herbe et des camions camouflés. Quatre versions montrées sur une page (A métal terni, B brûlée, C sous une bâche
de l'armée, D ton seul) ; le joueur a choisi **A**.

Pourquoi elle paraissait blanche :
- la moitié droite de `KV_ArmyLowboyTrailer.png` était la **copie exacte** du carré de la moitié B de `soucoupe.png` :
  un gris neutre clair (dessus de la coque à 145-155 de luminance ; médiane 88, p95 147) ;
- le shader des véhicules (`media/shaders/vehicle.frag`) **borne la lumière à 1**, puis `col *= lumière` : un véhicule
  n'est jamais plus clair que sa texture et, de jour, il est éclairé presque à plat. Mesuré sur la vidéo : à l'écran,
  la valeur ≈ celle de la texture (pick-up camouflé du jeu : 135 pour une texture à 137 ; moitié B : 141). À côté de
  l'herbe jaune (tuile `blends_natural_01_48` : 98) et du tracteur olive (médiane 69), ce gris neutre paraissait blanc ;
- rien d'autre n'y était pour quelque chose : masque noir (zone « Roof » : ni feu, ni reflet de vitre), feux à alpha 0,
  `forcedColor` sans effet sur une texture opaque, reflet de carrosserie qui ne peut qu'assombrir.

Ce qui change (`dev/blender/convoi_moitie_b.py`, appelé par `convoi.py` pour la remorque) :
- **la copie de la moitié B est salie à la construction**, sur la remorque seulement : passes cuites sur la moitié B
  légère (normale, hauteur, position, occlusion avec la caisse et les chaînes, ~5 s), puis clairs comprimés, gris froid
  réchauffé, occlusion de la remorque, coulures sur les côtés, traînées sur le dessus, film de crasse, poussière de
  route en bas, voile de poussière dessus, grain ; numpy à graines fixes (même texture à chaque construction) ;
  `--cache` / `--repeindre` gardent aussi ces passes ;
- **la tôle larmée de la remorque** (col de cygne, plateau arrière, rampes, pente) un peu assombrie (−16 %, gris un peu
  plus chaud) : une fois la moitié B assombrie, c'était la partie la plus claire du convoi ;
- **ne changent pas** : `soucoupe.png` et `Saucer.png` (cratère, camion statique des mondes 0.1.0), le maillage (FBX
  identiques), le masque et les feux de la remorque (mêmes uv, fichiers identiques), le tracteur. Les remorques
  d'essai T1 à T3 ont la même texture.

Mesures (luminance 0-255 ; texels du maillage de la moitié B, 143 257 ; tôle : 38 352 texels) :

| | p5 | médiane | p95 | p99 |
|---|---|---|---|---|
| Moitié B avant | 55 | 88 | 147 | 154 |
| Moitié B après | 44 | **71** | **99** | 104 |
| Tôle larmée avant | 81 | 109 | 136 | 147 |
| Tôle larmée après | 68 | **92** | **114** | 123 |
| Pour comparer : tracteur (médiane, p95) | | 69 | 110 | |

`pz_style.py` : texture de la remorque 100/100 contre `metal` (avant aussi : l'outil ne voit pas ce défaut, qui est
relatif) ; rendus `convoi_rgba.png` 100. `docs/images/rendu_convoi.png` refait. Bancs : `test_site` 51 cas OK,
`check_vehicles.py` 0 erreur ; `convoi_mesures.py` OK (il signalait un écart déjà là avant ce changement : le
décalage `offset = 0.0 -0.40 0.0` du modèle du tracteur, ajouté plus haut en 0.4.0 ; le contrôle l'accepte maintenant,
`MODEL_OFFSET`, les modèles FBX ne changent pas).

En jeu (⏳) : la moitié B au site et sur la route, de jour et au crépuscule, à côté de l'herbe et des pick-ups
camouflés ; elle doit paraître en métal gris sale, pas blanche, et ressembler encore à la soucoupe du cratère (en plus
sale) ; la tôle de la remorque pas plus claire que le reste.

### L'ambulance

Le joueur : « Pour l'ambulance, tu peux utiliser l'ambulance dans le jeu. Pour les autres véhicules militaires aussi. »
- **L'ambulance du jeu** (`Base.KV_VanAmbulance`, `KV_Vehicles.txt`) : copie exacte de `VanAmbulance`
  (`vehicle_van_ambulance.txt`, 42.22.2 : même modèle, même texture, mêmes pièces, gyrophare compris) avec une seule
  ligne en plus, `neverSpawnKey = true` après son `template!`, comme les deux camions camouflés : pas de clé, il faut
  faire les fils. Nom affiché : « Ambulance ».
- **Où** : en taille M et L, à la place de la camionnette brûlée de la 0.1.x, dans le camp. Les autres véhicules de
  l'armée étaient déjà ceux du jeu (pick-up et fourgon camouflés, copies exactes sans clé).
- Banc : l'ambulance est vérifiée comme copie exacte de celle du jeu (quand le jeu est installé) ; 4 véhicules au site
  L (ambulance comprise), 8 avec le poste et le convoi ; 1 mutation de plus (« épave revenue ») tuée.
- ⏳ En jeu : l'ambulance garée au camp (M et L), sans clé, gyrophare, porte arrière.

### Le barrage de police

Le joueur : « À l'entrée du site, sur le bord de la route, il pourrait y avoir un barrage de police pour éviter que les
gens viennent voir. » Trois rendus (étude « zone militaire » du 02/12/2026, à l'endroit I, avec la carte, les sprites et
les véhicules du jeu) ; le joueur a choisi **C « Contrôle mixte police-armée »**. Nouveau
`shared/KnoxVisitor/KV_SiteRoadblock.lua` (étape 9c du plan, après tous les zombies) :
- **où** : là où la piste du site quitte la route existante (premier point de `Site.ROUTES[endroit][taille].road`,
  toujours la case de la route la plus proche de la piste sur la carte vanilla : bord de la route goudronnée à A-H, du
  chemin de terre à I ; vérifié dans les `.lotpack` par le nouveau `dev/cartes/raccords.py`). **Rien sur la route** : le
  barrage commence à la première case après elle ;
- **quoi** : en travers de la bouche de la piste, sur ses 5 cases, **des cônes seulement** (`street_decoration_01_26` sur
  la piste, les hauts `_27` sur les bas-côtés : « Road Cone » du jeu, `HitByCar`, ni `solid` ni `StopCar`, un véhicule
  les renverse) ; sur les bas-côtés seulement, **4 murets de sacs** (`carpentry_02_12`/`_13`, sur le bord côté site de
  la première rangée) et **2 barrières de chantier** `construction_01_8`/`_9` tournées vers la route ; garés le long
  de la piste, l'avant vers la route, **la voiture de la police d'État du Kentucky** d'un côté et **le pick-up camouflé
  de l'armée** (`Base.KV_PickUpTruckCamo`) de l'autre ; **2 policiers** (tenue `PoliceState` du jeu, 20 % de femmes)
  et **2 soldats** (`KV_ArmyCombat`) zombies, habillés par `KnoxVisitor.Dress.spawn` ;
- **la voiture** : `Base.KV_CarLightsKST`, **copie exacte** de `CarLightsKST` du jeu
  (`regionalPoliceVehicles/vehicle_car_lights_kst.txt`, gyrophare et radio compris) avec une seule ligne en plus,
  `neverSpawnKey = true` : **pas de clé**, il faut faire les fils. `CarLightsKST` n'a pas de `template!` (rien ne
  recharge le véhicule après cette ligne : `VehicleScript.Load` @1607-1627 et @1742-1795, `LoadTemplate` @89-537). Nom
  affiché du jeu : « Chevalier Nyala de patrouilleurs » / « State Trooper Chevalier Nyala »
  (`IGUI_VehicleNameKV_CarLightsKST`) ;
- **le convoi de l'armée sort toujours** : véhicules garés à 3,5 cases de l'axe de la piste, au coin de case qui met
  leur axe là (`addVehicleDebug` pose au coin nord-ouest de la case et tourne de ±0,2 radian au hasard) ; leur boîte
  reste à 2,24 cases au moins de l'axe : la remorque (3,45 cases de large) passe, même décalée de 0,4 case ;
- **tourné selon la piste** : décrit dans un repère « route au sud, piste vers le nord » (u = côté, a = distance à la
  route), tourné selon le premier segment de la piste par les rotations du plan (`P.rot`, `P.rotEdge`, `P.rotDir`,
  `P.rotPoint`) : les 4 sens de piste des 9 endroits ; la police toujours du même côté vu de la route ;
- **raccord à l'étroit** : un morceau qui ne tient pas est laissé de côté, jamais déplacé sur la route, et noté dans la
  ligne `[KnoxVisitor] site: roadblock at x,y (track toward W): N pieces, skipped: …` (une par plan). Sur la carte
  vanilla : **A en L** (le poste d'écoute et son convoi vont jusqu'à 3 cases de la route) : ni voiture, ni pick-up, un
  policier de moins (14 morceaux sur 17) ; **I en S** (la piste tourne en diagonale à 7 cases de la route) : pas de
  pick-up (16 sur 17). Les 25 autres plans ont les 17 morceaux ;
- **au moment de construire** : un morceau n'est posé que sur un sol naturel de la carte (`blends_natural_01_*`) : rien
  sur la chaussée d'une route élargie par un mod de carte, un trottoir, un plancher ou l'eau (une seule ligne
  `roadblock: … not placed` par session) ; comme tout le site, rien sur une case où un joueur a construit, arbres et
  herbes hautes enlevés (une case autour des véhicules) ;
- **une seule fois** : tuiles et zombies avec leur case (marque `KV_sq`), véhicules en unités « vehicle » du plan
  (`roadblock_police`, `roadblock_army` : noté « fait », et pas de second véhicule sur la place) ; multijoueur : tout
  par le serveur ;
- **mondes d'avant la 0.4.0** (site commencé sans barrage) : **pas de barrage du tout**, même sur les cases du raccord
  encore jamais construites. Choix sûr : un barrage à moitié posé, ou une voiture et des zombies qui apparaissent sous
  les yeux du joueur là où il a peut-être garé sa voiture ou construit, seraient pires que rien. Le barrage est figé au
  début du site (`d.roadblock`) ; chaque case construite avec lui reçoit la marque `KV_rb`, qui le retrouve après un
  arrêt brutal (ModData global perdu) ; au début, le serveur cherche aussi une case déjà construite parmi les cases
  chargées (`S.builtSquare`) avant de croire à un nouveau site, et une case suit le plan d'après si le plan change à ce
  moment-là ;
- option « Zombies du site » à 0 : pas de zombie au barrage non plus.

Bancs :
- `test_site` **49 cas OK** (47 avant). Nouveau scénario « barrage de police » : les 27 plans (9 endroits × S, M, L,
  les 4 sens de piste) comme le serveur les fait : chaque morceau à sa place dans le repère de la piste, rien sur la
  route existante ni sur un obstacle de la carte vanilla (`dev/cartes/raccords_carte.lua`, boîtes des véhicules
  comprises), la bande de la piste de 5 cases, des cônes seulement sur la voie, les véhicules sans clé l'avant vers la
  route, le **convoi réel** (boîtes de `KV_Convoy.txt`, 2 835 positions, décalé de ±0,4) qui ne touche ni barrière, ni
  muret, ni véhicule garé, le camp inchangé ; puis le serveur à I en L (posé une fois, rechargement, arrêt brutal,
  ModData perdu), un monde d'avant la 0.4.0 (aussi après un arrêt brutal), une route élargie sous un cône et sous la
  voiture, un serveur avec un joueur connecté et un joueur arrivé plus tard. Contrôles revus : véhicules et zombies
  comptés avec le barrage, cônes du barrage permis sur la bouche de la piste (C7, « piste libre »), copie exacte de la
  voiture de police (jeu installé). **26 nouvelles mutations, toutes tuées** ; **passage complet : 328 mutations
  tuées sur 328** (sur les sources de ce commit) ; une ancienne remise à jour (« site déjà construit pas reconnu après un
  arrêt brutal » : `S.markStarted(d, true, sq)`) ;
- `test_pilote` 418 contrôles OK ; `test_lore` 2 016 vérifications OK ; `verif_endroits.py` ALL OK ;
- `kahlua_limits.py mod` : 35 fichiers, 128 locales au plus ; `dev/cartes/raccords.py --verifier` : à jour ;
  `check_readme.py` : 0 ❌.

En jeu (⏳) :
1. ⏳ Nouvelle partie : au raccord de la piste sur la route, le barrage (cônes, murets, barrières, la voiture de la
   police d'État et le pick-up, 2 policiers et 2 soldats) ; `console.txt` : `[KnoxVisitor] site: roadblock at …`.
2. ⏳ Rien sur la route ; la police du bon côté, les véhicules l'avant vers la route, sur l'herbe du bas-côté.
3. ⏳ La voiture de police et le pick-up sans clé (faire les fils) ; gyrophare et sirène de la voiture.
4. ⏳ Le convoi du site sort par la piste en renversant les cônes, sans toucher les véhicules garés.
5. ⏳ Une partie commencée avant la 0.4.0 : pas de barrage, pas de ligne `roadblock at` dans `console.txt`.
6. ⏳ Multijoueur : le même barrage chez tous les joueurs, aussi pour un joueur qui arrive plus tard.

### Tous les types de militaires

Le joueur, sur la page des tenues (variantes A, B et C) : « J'aimerais beaucoup tous les types de militaires ». Les
zombies du site mélangent maintenant quatre tenues, toujours **63 % d'armée et 37 % de combinaisons** :

| Tenue | Part (site) | Ce que c'est |
|---|---|---|
| `KV_ArmyCombat` | 45 % (officiers compris en M et L) | soldats en casque et gilet pare-balles (déjà là) |
| `KV_ArmyNBC` (nouvelle) | 18 % | les mêmes soldats avec le **masque à gaz NBC** du jeu (`Hat_NBCmask`) au lieu du casque |
| `KV_HazmatArmy` (nouvelle) | 22 % | **combinaison NBC de l'armée**, kaki-olive : le maillage de la combinaison du jeu, une texture à nous |
| `HazardSuit` (jeu) | 15 % | la combinaison jaune du jeu, comme avant |

Par taille, avec les nombres par défaut : **S** (40) 18 casques, 7 masques, 9 kaki, 6 jaunes ; **M** (80) 36 casques
(dont 5 officiers), 14 masques, 18 kaki, 12 jaunes ; **L** (120) 54 casques (dont 5 officiers), 22 masques, 26 kaki,
18 jaunes. **Au poste d'écoute** (L, 60 zombies) : la même règle sur ses propres nombres, 16 masques à gaz parmi ses
soldats en casque, et ses 3 combinaisons de « LA CHARGE » : 2 kaki, 1 jaune (opérateurs radio, officiers et Ghillie ne
changent pas).

- **Où** : les zones de zombies ne bougent pas. Une fois les zombies placés, dans chaque catégorie, une partie change de
  tenue (`P.MIX` de `KV_SitePlan.lua`) : les **combinaisons jaunes restent au plus près de la soucoupe** (le cœur du
  cratère), les plus éloignées deviennent kaki (le bord de la zone du cratère, les zones des scientifiques et des
  médecins) ; les **masques à gaz sont tirés au hasard fixe parmi les soldats en casque de toutes les zones** : chaque
  patrouille en a, jamais les officiers ni les opérateurs radio. Même plan sur chaque machine (aucun hasard du jeu).
- **Le masque NBC exclut le casque** : le jeu interdit les deux ensemble (`BodyLocations.lua:129-135` : `FULL_HAT`
  exclut `HAT`, les masques et les lunettes) ; `KV_ArmyNBC` est donc `KV_ArmyCombat` avec le masque à la place du casque
  et sans les lunettes (10 %). La combinaison, elle, exclut tout masque (`FULL_SUIT_HEAD`, `:221`) : pas de masque sur
  les combinaisons.
- **La combinaison NBC de l'armée** (objet `KnoxVisitor.HazmatSuitArmy`, FR « Combinaison NBC de l'armée », EN « Army
  NBC Suit ») : vêtement `clothing/clothingItems/KV_HazmatSuitArmy.xml` (copie de `HazmatSuit.xml` du jeu : maillages
  `Bob_Hazmat`/`Kate_Hazmat`, mêmes masques du corps) avec un GUID neuf dans le nouveau `media/fileGuidTable.xml` du mod ;
  texture `textures/Clothes/Hazmat/KV_HazmatSuitArmy.png` (256 × 256) et icône `Item_KV_HazmatSuitArmy.png` (32 × 32),
  repeintes d'après celles du jeu par `dev/blender/tenue_nbc.py` (Blender) : jaune → caoutchouc kaki-olive (plis
  gardés), gants et bottes noirs, visière fumée, logo effacé, poussière en bas ; l'icône a 100/100 au contrôle de style
  (`pz_style.py`). L'objet est une copie exacte de `Base.HazmatSuit` (défenses, bouteille d'oxygène, étiquettes, infobulle
  du jeu) : le jeu en a besoin pour mettre la combinaison sur le cadavre (sans lui : « Could not find item type »). On
  la trouve sur les cadavres, ni recette ni butin.
- **La zone `KV_Site`** (zombies de la région sur le site) : les quatre tenues aux mêmes parts, sur 200 (`KV_ArmyCombat`
  90, `KV_ArmyNBC` 36, `KV_HazmatArmy` 44, `HazardSuit` 30) ; là, jaunes et kaki sont mêlés partout (le tirage du jeu ne
  connaît pas la distance à la soucoupe).
- **Journal** : une ligne `[KnoxVisitor] site: zombie outfits: site … ; post …` au calcul du plan, avec le compte par
  tenue.
- Multijoueur : rien de neuf ; le serveur crée les zombies par `KnoxVisitor.Dress.spawn`, les joueurs reçoivent le
  numéro de tenue. Deux tenues de plus décalent **une fois** les numéros de tenue d'une partie en cours (comme
  `KV_Pilot` en 0.3.0) : quelques zombies gardés en réserve changent d'aspect une fois.

Bancs :
- `test_site` **49 cas OK** (47 avant) : sur les 27 plans, le plan sans mélange ne diffère que par les tenues mélangées
  (même case, même rang, mêmes femmes), parts exactes (masques 18/63 de l'armée, kaki 22/37 des combinaisons), 45/18/22/15 %
  à 2,5 points près, jaunes toutes plus près de la soucoupe que les kaki, masques mêlés aux casques ; poste : 16
  masques, 2 kaki, 1 jaune ; nouveau cas « vêtements » (fileGuidTable du mod = GUID du vêtement, neuf ; maillage et
  masques de `HazmatSuit` ; texture trouvée par `textureChoices` sans tenir compte des majuscules ; objet copie de
  `Base.HazmatSuit` ; icône 32 px ; un seul objet relié au vêtement ; tenues homme et femme, GUID neufs ; `KV_ArmyNBC` =
  `KV_ArmyCombat` au masque et aux lunettes près ; `KV_HazmatArmy` = `HazardSuit` du jeu avec notre combinaison) ; zone :
  parts du site, 1 500 zombies de la région tirés à 4 points près. Les mutations peuvent maintenant casser les fichiers
  de données (`clothing.xml`, scripts, `fileGuidTable.xml`, vêtement) : **26 nouvelles mutations, toutes tuées**
  (lancées une à une) ; les 26 anciennes qui touchent aux zombies et aux zones relancées, dont 3 refaites sur le
  nouveau texte : tuées ; 328 en tout, ⏳ le passage complet. Un zombie sans tenue (nu) est maintenant un échec du cas
  « solo L », plus une erreur Lua du banc ;
- `test_pilote` 418 contrôles OK, 44 mutations tuées sur 44 (« pas de vêtement à nous » devient « un seul, la
  combinaison NBC, que le pilote ne porte pas ») ; `test_lore` 2016 vérifications OK, 11 mutations tuées sur 11 ;
  `test_blade`, `test_core`, `test_effect`, `test_saucer` OK ; `kahlua_limits.py mod` : 34 fichiers, 128 locales au
  plus ; `check_readme.py` : 0 erreur.

En jeu (⏳) :
- ⏳ au site (nouveau monde, taille L) : soldats en casque, soldats en **masque à gaz**, combinaisons **kaki** et
  **jaunes** (les jaunes au cratère) ; aucun nu ; la ligne `zombie outfits:` dans `console.txt` ;
- ⏳ la combinaison kaki **bien texturée** sur un homme et une femme (pas de damier rose : texture trouvée), et posée
  au sol ; sur le cadavre, l'objet « Combinaison NBC de l'armée » avec son icône kaki, qu'on peut porter (bouteille
  d'oxygène comme celle du jeu) ;
- ⏳ un soldat en masque à gaz : masque visible, pas de casque, gilet pare-balles ; masque et gilet sur le cadavre ;
- ⏳ au poste d'écoute : quelques masques à gaz, 2 combinaisons kaki et 1 jaune près de la moitié B ;
- ⏳ en multijoueur (serveur dédié) : mêmes tenues chez les joueurs.

### Essai du 02/12/2026 (soir) et corrections

- ✅ **Le tracteur seul roule** (*Place army tractor alone here*) : jusqu'à 48 km/h, marche arrière, virages
  (`convoy drive:` dans `console.txt`). ❌ **Attelé à la remorque, il ne bouge pas** : moteur à 1 950 tr/min, vitesse 0,
  position identique au centième. La panne vient donc de la remorque ou de l'attelage (suite ci-dessous, ⏳).
- Le tracteur posé par le menu de debug est maintenant **démarré aux fils** (triche du jeu `cheatHotwire`) : au premier
  essai, sans clé ni compétences, il ne démarrait pas.
- Le journal de conduite n'appelle plus le `CarController` (pas exposé à Lua : un message d'erreur à chaque ligne) ; il
  n'écrit que quand quelque chose change, et donne aussi l'état de la remorque (vitesse, position, masse, masse réduite
  par le jeu pendant le remorquage).
- ✅ `dress:` : nos 180 zombies du site habillés à leur naissance. ❌ Pourtant, sur la capture du joueur, des zombies
  **nus** dans le camp. **Balayage du site** (`KV_Dress.lua`, `D.sweep`) : chaque minute de jeu, tout zombie vivant du
  rectangle du site sans aucun vêtement visible (`IsoGameCharacter.getItemVisuals()` vide), le nôtre comme ceux de la
  région, est rhabillé (son propre numéro de tenue s'il en a un, sinon une tenue de la zone KV_Site) ; une ligne
  `dress: site sweep:` quand il y en a, et en `-debug` le compte des tenues toutes les 10 minutes. Banc : 3 mutations.

### Les zombies nus : la vraie cause (essai du 02/12/2026, soir)

Le compte du balayage du site (`dress: site sweep:`) : **37 zombies nus sur 184, tous en `KV_ArmyCombat` (27 sur 84)
ou `KV_ArmyNBC` (10 sur 38)** ; aucun en tenue du jeu (`HazardSuit`, `ArmyServiceUniform`, `ArmyCamoGreen`, `Ghillie`)
ni en `KV_HazmatArmy`. Et le rhabillage avec le même numéro ne changeait rien (« 0 re-dressed at once ») : le numéro
de tenue contient la **graine** du tirage des vêtements (`PersistentOutfits.dressInOutfit` @14-64, `OutfitRNG.setSeed`),
donc même tirage, même échec, à chaque fois. Environ 30 % des graines de ces deux tenues donnent un zombie avec un nom
de tenue mais aucun vêtement (cause exacte dans le jeu ⏳ ; ces deux tenues sont `ArmyCamoGreen` + casque et gilet
pare-balles toujours).
- **Correction** (`KV_Dress.lua`, `D.reseed`) : un zombie né « habillé pour de faux » (nom de tenue, aucun vêtement
  visible) reçoit **un nouveau tirage de la même tenue** (`dressInPersistentOutfit` : autre graine), jusqu'à 8 fois,
  dans `OnZombieCreate`, **avant** sa fiche de réserve et l'envoi aux joueurs : la graine gardée habille, aussi en
  multijoueur. Le balayage de chaque minute fait pareil pour les zombies déjà là. Le journal compte les nouveaux
  tirages (`with another seed`).
- **Banc** : le jeu simulé laisse nu une graine sur trois de ces deux tenues ; 90 naissances : aucun nu, fiches justes ;
  1 mutation de plus (pas de nouveau tirage), tuée.

### Essai du 02/12/2026 (fin de soirée)

- ✅ **Zombies nus : réglé.** À la construction du site, 33 zombies sur 166 sont nés avec une graine ratée et ont été
  retirés aussitôt (`dressed at birth (33 with another seed)`) ; ensuite le balayage compte **0 nu**, minute après minute.
- ✅ **Le pilote** apparaît à sa place ; à sa mort, son cadavre a le parachute de Knox Parachute. ❌ Mais il ne portait
  qu'un débardeur (capture du joueur) : sa tenue, copiée d'`AirCrew`, laisse le jeu ajouter un haut au hasard, et sa
  graine était ratée. **Correction** : chaque tenue à nous a une pièce qu'elle porte toujours (`D.SIGNATURE` : gilet
  pare-balles, masque à gaz, combinaison NBC, combinaison de vol) ; sans elle, nouveau tirage, comme pour un zombie nu.
  Banc : 30 pilotes, jamais sans combinaison ; 1 mutation de plus, tuée.
- ✅ **Le tracteur seul roule très bien.** ❌ **Attelé, la portière ne s'ouvre pas** : « la barre de progression a lieu
  mais à la fin il ne se passe rien ». `ISOpenVehicleDoor.complete` n'ouvre qu'une porte non verrouillée, sans message.
  Le journal montre aussi le tracteur attelé penché (environ 5° vers l'avant, une fois 16° de côté). **Essai** : les
  portes du tracteur sont déverrouillées de nouveau après l'attelage (`S.unlockCabDoors`, une ligne au journal si elles
  l'étaient), et le journal de debug du convoi vu à pied donne l'état des portes et le véhicule visé par le joueur. ⏳

### Monter dans le tracteur attelé (essai du 02/12/2026, nuit)

- ❌ Nouvelle partie, convoi attelé posé par le menu de debug : toujours impossible de monter. Le journal montre les
  deux portes **non verrouillées** et jamais ouvertes : ce n'est donc pas le verrou.
- Lu dans le jeu : la touche E dans la zone d'une porte appelle `Vehicles.Use.Door` → `ISVehicleMenu.onEnter` →
  `processEnter` (`isEnterBlocked` : une ligne de l'intérieur vers l'extérieur, les autres véhicules comptent) →
  `onEnterAux` : marcher jusqu'au siège, ouvrir la porte (`ISOpenVehicleDoor`), monter (`ISEnterVehicle`). Plusieurs
  arrêts sont **muets** : une montée « bloquée » sans autre siège libre ; `ISEnterVehicle.start` qui ne fait rien si le
  joueur est à plus de 2 cases de la position « outside » du siège ; une action devenue non valide.
- **Journal (mode `-debug`)** : chaque étape sur un véhicule du convoi écrit une ligne `convoy enter:` (porte utilisée,
  menu, marche jusqu'au siège, ouverture de la porte, montée : début, fin, arrêt, devenue non valide), avec la zone du
  siège, `isEnterBlocked`, `isExitBlocked`, le siège occupé, la porte, et la distance à la position « outside ».
- **Option d'essai** *[KV debug] > Convoy > TEST: sit at the wheel of the nearby army tractor* : s'asseoir au volant
  sans passer par la porte (comme `ISEnterVehicle`, sans sa marche ni sa limite de 2 cases), pour savoir si le convoi
  attelé roule pendant qu'on cherche la panne de la porte. Banc : 3 contrôles, 2 mutations de plus, tuées. ⏳
- **Trop lourds : la vraie piste.** Les anciens journaux montrent qu'à 20 h 53 le joueur était bien monté dans le
  tracteur attelé (qui ne bougeait pas, ventres au sol). Depuis que nos boîtes de collision comptent (21 h 32), personne
  n'a pu y monter, et le tracteur attelé penche de 5°, **avec la remorque de 1 400 comme avec celle d'essai de 500** :
  une pente qui ne dépend pas de la charge, donc l'arrière posé sur sa boîte. Chaque roue du moteur physique porte au
  plus environ 6 000 N (valeur fixe du moteur, aucune clé de script ne la change) ; d'autres l'ont mesuré : au-delà de
  1,8 à 1,9 t sur 4 roues, la caisse s'affaisse (bus Citaro B42, MIT). Notre tracteur faisait 1 800 + ses pièces
  (environ 2,1 t en jeu) : à la limite seul, au-delà une fois la remorque attelée. **Correction** : tracteur 1 200
  (force moteur 7 000 au lieu de 9 000, même rapport force / masse), remorque 400 au lieu de 1 400, comme le
  semi-remorque Tesla B42 qui roule attelé (MIT : 1 250 et 400). Le journal à pied donne maintenant les masses en jeu
  des deux véhicules et l'état des deux portes. Banc : masses bornées (tracteur 1 300, remorques 500), 2 mutations de
  plus, tuées. ⏳
- **Pourquoi la porte ne s'ouvrait pas : trouvé dans le code du jeu.** Pour marcher jusqu'au siège, le jeu vise l'étage
  `plancher(hauteur de l'origine du véhicule / 2,449)`, sans aucune marge (`PathFindBehavior2.pathToVehicleSeat`
  @506-526 ; pour le capot, le coffre ou une roue il prend l'étage arrondi du véhicule, d'où la différence). L'origine
  de notre tracteur n'était qu'à 0,06 case du sol (les véhicules du jeu : 0,21 à 0,46). Attelé, l'arrière affaissé
  sur sa boîte de collision le penche de 5,2° (calcul : la boîte touche le sol à 5,22°, mesuré 5,2°) : l'origine passe
  à -0,14, l'étage visé devient -1, la marche échoue et le jeu annule « ouvrir la porte, monter, refermer » sans un
  mot (`ISPathFindAction:update` → `forceStop` → file vidée). À 20 h 53, l'ancienne boîte touchait le sol à 0,6°
  seulement : l'origine restait au-dessus du sol, on montait, mais le ventre frottait. Analyse faite par un agent,
  points clés revérifiés dans le jar.
- **Correction** (en plus des masses) : l'origine du tracteur remonte de 0,40 sans que rien ne bouge dans le monde :
  décalage du modèle -0,40 (le jeu l'ajoute aux roues, aux attaches et aux places), centre de masse et boîtes de
  collision abaissés de 0,40. Origine à environ 0,46 du sol : on peut monter même penché d'une dizaine de degrés.
  Calcul des charges par roue (plafond 612 kg) : avant, attelé, 785 kg (et 632 kg avec la remorque d'essai T1, ce qui
  explique sa pente identique) ; maintenant 460 kg seul + remorque, 25 % de marge. Le journal donne aussi `debugZ`
  (hauteur de l'origine en étages). Banc : origine du tracteur au moins 0,30 au-dessus du sol, 1 mutation de plus,
  tuée. ⏳
- **Nouvel outil `dev/check_vehicles.py`** (`python3 -I dev/check_vehicles.py`) : contrôle tous les scripts de
  véhicules du mod avec les règles du moteur trouvées pendant ces essais — aucun `template = X` entier après les
  boîtes, au plus 10 boîtes et 4 roues, une pièce `Tire<roue>` par roue, hauteur de l'origine des véhicules à places,
  charge de la roue la plus chargée (seul, et attelé à chaque remorque du mod qui peut s'y atteler), attaches citées
  dans les deux sens, garde au sol d'apparition. Sur les anciennes valeurs, il trouve les trois pannes (boîtes
  effacées, origine à 0,10, roue à 785 kg attelé) ; sur la version actuelle : 0 erreur.

### La panne du camion attelé : trouvée (⏳ à confirmer en jeu)

**Nos boîtes de collision n'étaient jamais utilisées.** Dans un script de véhicule, une ligne `template = X` qui
reprend un modèle entier (sans « / » : `template = Tire`, `Engine`, `Brake`, `Battery`…) recopie aussi la **physique**
du modèle : `VehicleScript.LoadTemplate` @537 appelle `copyPhysicsFrom` @1-44, qui **vide nos `physics box`** et remet
`useChassisPhysicsCollision` à la valeur du modèle (vrai). Or ces lignes venaient après nos boîtes, dans le tracteur
comme dans la remorque. Le jeu prenait donc la boîte du châssis (`extents`, centrée sur `centerOfMassOffset`) : son
dessous est à y 0, à 0,10 case seulement au-dessus du bas des roues. Seul, le tracteur roulait de justesse ; attelé, la
charge du pivot écrasait ses ressorts et les deux caisses frottaient le sol (vitesse 0, moteur à 1 950 tr/min). Piste
trouvée par la recherche GitHub (Tesla Semi et remorque 53 pieds B42, dépôt MIT `Minidoracat/MinidoracatTeslaFor42`,
lu seulement ; un bus B42 `kipavy/pz-citaro`, MIT, décrit le même « ventre qui frotte »), vérifiée dans le jar.
- **Correction** : dans le tracteur, la remorque et la remorque d'essai T1, `useChassisPhysicsCollision = false` et
  les boîtes viennent maintenant **après** toutes les lignes `template` ; garde au sol 0,52 case pour le tracteur,
  0,46 pour le plateau de la remorque ; béquilles relevées (dessous à y 0,30 au lieu de 0,12).
- **Banc** : `test_site` refuse toute ligne `template = X` entière après les boîtes ou leur drapeau, dans
  `KV_Convoy.txt` relu avec les mutations de données ; 1 mutation de plus, tuée.
- Les trois remorques d'essai restent au menu de debug : si le convoi normal roule, elles ne servent plus et seront
  retirées avant la sortie.

### Trois remorques d'essai (menu de debug seulement) — retirées avant la sortie

**Retirées le 03/12/2026** : la cause de la panne est trouvée (roues arrière du tracteur au plafond du moteur physique,
origine au ras du sol ; voir plus haut) et `dev/check_vehicles.py` contrôle maintenant ces règles. Les scripts
`KV_ArmyLowboyTrailerT1` à `T3`, leurs noms, leurs 3 options du menu de debug et `S.TEST_TRAILERS` sont enlevés ;
le menu garde le tracteur seul, la remorque seule et « s'asseoir au volant », et le journal `convoy enter:`.
Ce qui suit est l'historique de l'essai.


Le joueur ne peut pas essayer tout de suite (« n'hésite pas à itérer par toi-même ») ; la physique des véhicules est
dans le code natif du jeu (Bullet), illisible ici. Plutôt qu'un seul changement à l'aveugle, trois remorques d'essai,
chacune pour une cause possible, à poser par *[KV debug] > Convoy > TEST 1 / 2 / 3* (le site garde la remorque normale) :
- **T1 « légère »** (`KV_ArmyLowboyTrailerT1`) : masse 500 au lieu de 1 400 (les remorques du jeu : 200 à 500), force
  d'arrêt 0,5 au lieu de 4 (`stoppingMovementForce`, envoyée au moteur physique par `VehicleScript.toBullet` @127,
  sans autre usage en Java), freins 0, ressorts 40 ;
- **T2 « un seul bloc »** : T1 + une seule boîte de collision (`useChassisPhysicsCollision = true`, comme les
  remorques du jeu à bétail, à chevaux et publicitaire), 0,5 case au-dessus du sol, 1 case derrière le tracteur ;
- **T3 « attelée en arrière »** : T2 + pivot 1,3 case plus en arrière (origines à 4 cases au lieu de 5) : rien de la
  remorque au-dessus du tracteur.
Le tracteur de ces convois est démarré aux fils. La remorque qui roule dira quoi changer dans la vraie remorque.
⏳ En jeu : poser chaque convoi d'essai dans un champ plat et avancer ; `console.txt` : lignes `convoy drive:` avec
l'état de la remorque.

### Le camion du convoi qui ne roulait pas

Essai du joueur du 02/12/2026 (vidéo) : le tracteur M-994 du site, attelé, **démarre mais ne bouge pas**. Le joueur :
« Tu peux te baser sur la logique in game du fonctionnement des véhicules pour faire fonctionner le camion. » La cause
n'est pas encore sûre : la physique des véhicules est dans le code natif du jeu (Bullet), illisible ici. Ce qui a été
vérifié dans le jar (`VehicleScript.toBullet` @144-300 et @472-805) : les roues sont 0,52 case sous le châssis du
tracteur (0,31 pour un step van du jeu), donc le châssis ne touche pas le sol au repos ; l'attelage d'une remorque est
une liaison à 6 degrés (`BaseVehicle.addPointConstraint` @263-281, `Bullet.add6DofConstraint`, lacet ± 90°, roulis
± 3°). Changements, d'après les véhicules et la remorque du jeu :
- **remorque** : plus de boîte de collision au-dessus de la sellette (col de cygne, 0,06 case au-dessus du châssis du
  tracteur) ni juste derrière le tracteur (0,15 case) : comme la flèche des remorques du jeu, rien ne touche le
  tracteur ; ses boîtes commencent 0,57 case derrière lui. `updateconstraint = false` sur son attache, comme
  `vehicle_trailer.txt` ; `isSmallVehicle = false` ;
- **tracteur** : `isSmallVehicle = false`, `engineRPMType = van`, `stoppingMovementForce = 1.0` (comme
  `vehicle_stepvan_template.txt`) ; `zoffset` sur ses attaches, comme les véhicules du jeu ;
- **menu de debug** (*[KV debug] > Convoy*) : *Place army tractor alone here* et *Place lowboy trailer alone here*,
  pour essayer le tracteur seul ;
- **journal de conduite** (mode `-debug` seulement, `client/KnoxVisitor/KV_ConvoyDrive.lua`) : quand le joueur
  conduit le tracteur, une ligne `[KnoxVisitor] convoy drive:` toutes les 2 secondes environ (vitesse, régime, moteur,
  pédales, position, physique, remorque).

Bancs : `test_site` 44 cas OK (menu du convoi : 6 options, tracteur seul et remorque seule posés), 1 mutation de plus
tuée ; `convoi_mesures.py` OK ; `kahlua_limits` 32 fichiers.

En jeu (⏳) :
1. *[KV debug] > Convoy > Place army tractor alone here* dans un champ plat : démarrer, avancer, reculer, tourner.
2. *Place army convoy (hitched) here* au même endroit : avancer avec la remorque, tourner.
3. Le convoi du site (nouvelle partie) : sortir de sa place.
4. Après chaque essai, `console.txt` : les lignes `convoy drive:`.

### Les bords de la piste (version A, choisie par le joueur le 03/12/2026)

Vidéo du joueur (essai de la 0.4.0) : là où la piste de terre traverse l'herbe en diagonale (endroit I), ses bords
font des **dents carrées en escalier**, une dent par case. La cause : une diagonale de la piste est faite de cases
entières (3 rangées), et chaque case du bord ne recevait que des **bandes** d'herbe (+8 à +11), jamais une
**demi-case** : elle gardait sa pointe. Étude des bords (rendus de 4 versions sur la vraie carte de l'endroit I, avec les
sprites du jeu ; le joueur a choisi **A « demi-cases vanilla »**) :
- **la règle de la carte du jeu**, lue dans les 4 065 `.lotpack` de Muldraugh (42.22.2) : **343 151** cases de terre
  (`blends_natural_01_64/69/70/71`) portent une **demi-case d'herbe** (`17`-`20`, `33`-`36`, `49`-`52`), contre
  **6 479** cases qui portent une demi-case de terre (`65`-`68`). Le chemin en diagonale de la carte en
  10012-10026 × 9194-9202 : `64 + 52`, `64 + 51`… Sur une diagonale, le bord passe alors en ligne droite par le milieu
  des cases ;
- **ce qui change** (`KV_SitePlan.lua`) : la piste, le parc et les ornières suivent la même règle que l'aire
  (`grassEdges`, partagée avec `helipadFloor`) : **deux côtés d'herbe qui se suivent → la demi-case d'herbe** (+1 N+W,
  +2 E+S, +3 S+W, +4 E+N), **un côté seul → la bande**. Une diagonale de la piste a **4 rangées** au lieu de 3 (une de
  plus du côté `(sy, -sx)`, dans les bas-côtés déjà nettoyés) : les demi-cases mangent une demi-rangée de chaque bord,
  la terre visible garde la largeur d'avant (environ 2,1 cases en travers), assez pour le camion. Les bosses des
  ornières et les coins du parc ont aussi leurs coins coupés en biais. Seule la diagonale de l'endroit I s'allonge :
  43 cases de plus en S, 38 en M, 13 en L ;
- **pas de nouveau message en multijoueur** : le serveur pose toujours un sol par case, avec ses fondus, par le même
  paquet ; une demi-case remplace deux bandes (moins de fondus) ;
- **les cases déjà construites ne sont jamais refaites** (marque `KV_sq`) : un site déjà posé garde ses bords en
  escalier ; il faut un nouveau site (nouvelle partie) pour voir la piste corrigée.

Banc `test_site` : toujours 51 cas OK. Nouveaux contrôles :
- sur les 27 plans et les 4 rotations de I, chaque case de terre de la piste, du parc et des ornières a exactement les
  morceaux d'herbe de la règle, et chaque côté d'herbe est couvert une fois (côtés `FloorAttachment` des tuiles du jeu) ;
- chaque pas d'une diagonale a ses 4 rangées, les 2 du milieu en terre pleine, et chaque case du bord dont les deux
  voisines du dehors sont de l'herbe porte sa demi-case (263 sur 263) ;
- la 4ᵉ rangée reste libre comme le reste de la piste.

5 mutations de plus, toutes tuées : bandes seules comme en 0.3.x, diagonale de 3 rangées, demi-case une fois sur deux,
demi-cases tournées du mauvais côté, bande en plus de la demi-case.

⏳ En jeu (nouvelle partie, endroit I de préférence) : les bords de la diagonale sont des lignes droites, sans dents ; la
piste reste assez large pour le camion et le convoi ; les coins des ornières et du parc sont coupés en biais.

### Les pneus camouflés du convoi (essai du 03/12/2026, branche `v0.4/pneus`)

Photos du joueur : les pneus arrière du tracteur **rayés de camouflage** (vert, beige, bleu des vitres), la petite roue
de support de la remorque **beige** ; les rendus Blender les montraient noirs. Lu dans le jeu 42.22.2 (`dev/jdis.py`) :
- **la cause des pneus rayés** : un FBX statique est chargé avec les attributs 0 position, 1 normale, 2 + k couche
  d'uv k, sans tangente (`ImportedStaticMesh.processAiScene` @35-95) ; le shader des roues `vehiclewheel` (variante
  statique) lit ses uv à l'**attribut 3** (`vehiclewheel_static.vert` : « location = 2 is tangent », fait pour les roues
  vanilla en `.txt`, `VertexBufferObject.<init>` @42-87). Nos roues n'avaient qu'une couche d'uv : l'attribut 3 gardait
  le tampon du dernier modèle dessiné qui l'avait (`BeginDraw` @39-298, `FinishDraw` @0-44), le pneu prenait des bandes
  de tout l'atlas. Les mipmaps ne sont pas en cause : les textures de véhicule n'en ont pas (`TextureID.generateHwId`
  @66-264, drapeaux 256 + 4 sans le 64) et, au zoom 1 à 1,5, elles sont agrandies ;
- **correction** : les FBX des roues et des essieux (tracteur et remorque) ont **deux couches d'uv identiques**
  (`convoi_commun.export_fbx(..., uv_sets=2)`), comme 121 des 146 FBX de véhicules du jeu ; les textures, la caisse et
  les triangles ne changent pas (même couche 0 ; la nouvelle cuisson ne bougeait que le grain : textures et caisses
  gardées). `dev/check_vehicles.py` a une **règle 8** :
  un modèle `vehiclewheel` en FBX doit avoir deux couches d'uv, la 2e égale à la 1re ;
- **la roue de support beige** : ce n'est pas un défaut de lecture (la caisse lit ses uv à l'attribut 2, juste). Son
  caoutchouc est peint avec la boue du bas de caisse (brun 67, 62, 49 dans l'atlas), la rouille `Veh_Rust` du shader
  (20 à 40 % à la pose) s'y mêle et la texture de la remorque est vue en 512 × 256 en jeu (option
  `maxVehicleTextureSize`, 512 par défaut : `TextureID.limitMaxSize` @31-105) ; un rendu « comme le jeu », éclairci
  comme la photo, donne le même beige-brun. La géométrie du support est refaite sur d'autres branches : la règle des
  petites pièces sombres est en tête de `dev/blender/convoi_remorque.py` (bande sombre ≥ 0,07 case, caoutchouc sans
  boue, ou modèle à part au shader `vehiclewheel`).

Contrôles : `check_vehicles` 0 erreur (4 modèles de roue OK), `test_site` 51 cas OK, `convoi_mesures` OK ; rendus
refaits (`docs/images/rendu_convoi.png`, `rendu_tracteur.png`, note `pz_style` 100).

✅ En jeu (essai du 03/12/2026, 19 h) : pneus du tracteur et de la remorque noirs (« C'est bon, cela fonctionne
bien »). ⏳ Encore à regarder : près d'autres véhicules ou de zombies (avant, le motif changeait selon le dernier modèle
dessiné).

## 0.3.0 — 02/12/2026 (pas encore essayée en jeu)

Faite sur la branche `v0.3/pilote` (partie de la 0.2.0), réunie avec la 0.2.1 le 02/12/2026.

**Le pilote** (décision du joueur du 02/12/2026 : « il faut juste un zombie avec l'item parachute dans son
inventaire.. pas très loin de la zone du crash. C'est tout.. » ; « Le parachute doit être non utilisé. Il doit juste
être sur un zombie militaire. ») :
- **un seul zombie par monde**, un aviateur de l'armée : nouvelle tenue `KV_Pilot` (`media/clothing/clothing.xml`,
  homme et femme), faite d'après la tenue `AirCrew` du jeu avec des vêtements du jeu seulement : combinaison de vol,
  chaussures noires, ceinture, chaussettes épaisses, **casque de vol et plaque d'identité toujours** (80 % dans
  `AirCrew`), alliance à 30 % (homme), sans montre ni lunettes. 15 % de femmes, comme les soldats `KV_ArmyCombat` ;
- **pas très loin du site** : dans un carré de 13 × 13 cases derrière le camp (du côté opposé à l'entrée, à la piste et
  au poste d'écoute), à environ 40 à 60 cases du centre (jusqu'à 70 à l'endroit D en taille L), sur la première case
  libre dans un ordre fixe en spirale : herbe ou terre en plein air, sans arbre, rocher, eau, route, pièce, véhicule,
  ni case du site ;
- **à sa mort**, son cadavre contient **un** parachute de Knox Parachute, **plié et prêt à servir**
  (`KnoxParachute.Parachute`, pas le parachute à replier), aussi s'il meurt en brûlant (l'événement part alors deux
  fois) ; ses vêtements restent ;
- **seulement avec Knox Parachute** (lien doux, par le nom de l'objet ; Knox Visitor marche toujours seul) : sans lui,
  pas de pilote ; s'il est ajouté plus tard à la partie, le pilote vient à son tour ;
- **une seule fois par monde**, aussi après un plantage qui perd le ModData global (la case du pilote garde une
  marque) ; un pilote disparu n'est jamais recréé ;
- **multijoueur** : le serveur fait tout ; les joueurs reçoivent le zombie et son cadavre (avec le parachute) par le jeu.

Rien d'autre : ni voile dans les arbres, ni carte de genou, ni ligne dans le rapport, ni objet, vêtement, texte ou
image à nous (l'étude du 02/12/2026 en proposait ; le joueur a choisi plus simple).

**Partie en cours** : la nouvelle tenue décale **une fois** les numéros des tenues du jeu (le jeu les numérote dans
l'ordre alphabétique à chaque chargement et ne sauvegarde que leurs graines : `PersistentOutfits.init` @82-101,
`initOutfitList` @9-62, `load` @47-85). Des zombies déjà en mémoire dans la partie peuvent donc changer de vêtements une
fois en passant à la 0.3.0, avec ou sans Knox Parachute (seulement l'aspect ; certains peut-être sans vêtements).
`KV_ArmyCombat` a fait pareil en 0.1.0.

### Ce qui change

- `media/lua/server/KnoxVisitor/KV_PilotServer.lua` (nouveau) : la place (`P.zone`, `P.SPIRAL`, `P.look`,
  `P.choose`), la création (`P.tryPlace`, `P.spawn`, chaque minute de jeu, après `d.started`), la mort
  (`P.onZombieDead`). S'arrête tout de suite chez un joueur en multijoueur. Ce qu'il lit du site :
  `Site.server.data()` (ModData global `KnoxVisitor_Site` : `started`, `spot`, et son nouveau champ `pilot`) et
  `Site.server.plan().squares`.
- `media/clothing/clothing.xml` : la tenue `KV_Pilot` (homme et femme, GUID neuf `1786d824-…`).
- Journal (`console.txt`) : `[KnoxVisitor] pilot: pilot at x,y (window x,y): 1 zombie` ; `already in the world …` ;
  `no free square in the window …: no pilot` ; `pilot down: parachute in his inventory` ; `error: …` (une fois par
  session).

Vérifié dans le jar avec `dev/jdis.py` (jeu 42.22.2) :
- sur le serveur et en solo, `OnZombieDead` part **après** le remplissage de l'inventaire et **avant** que le cadavre
  le reprenne : `IsoGameCharacter.die` @15-27 (`Kill` → `IsoZombie.onKilled`) puis @56 (`becomeCorpse`) ;
  `IsoZombie.onKilled` @38-45 (`DoZombieInventory`, sauf chez un joueur) puis @48-52 (`OnZombieDead`) ;
  `IsoDeadBody.<init>` @697-702 ; envoyé aux joueurs par `DeadCharacterPacket.writeCharacterInventory` @12 ; un zombie
  qui brûle lance l'événement une fois de plus (`IsoGameCharacter.ReduceHealthWhenBurning` @229-251) ;
- la **tenue survit à la réserve de la population**, pas la ModData : `ZombiePopulationManager.removeChunkFromWorld`
  @275-297 et @364-382 (`n_addZombie(…, getPersistentOutfitID(), …)`), retour par `addZombieStanding` @210-220 →
  `VirtualZombieManager.createRealZombieAlways` @0-16 → `PersistentOutfits.applyOutfit` @64-70 ;
  `IsoGameCharacter.getOutfitName` @0-34 lit le nom de la tenue du `HumanVisual`.

### Bancs d'essai (hors jeu, Lua 5.5)

| Banc | Cas | Mutations |
|---|---|---|
| `lua dev/test_pilote.lua` (nouveau) | 402 contrôles | 42 tuées sur 42 |
| `lua dev/test_site.lua` (charge aussi le nouveau fichier ; sans Knox Parachute, il ne fait rien) | 44 cas OK (avec la 0.2.1) | 281 en 0.2.1 (pas relancées : 2 h ; le pilote ne change aucun fichier du site) |
| `lua dev/test_saucer.lua` | 18 cas OK | — (pas relancées) |
| `test_effect`, `test_blade`, `test_core`, `verif_endroits.py`, `convoi_mesures.py` (version réunie avec la 0.2.1) | 9, 11, 16 cas OK ; ALL OK ; OK | — |
| `lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media` (avec le dossier media du jeu) | 2 004 vérifications OK | — (pas relancées) |

`test_pilote.lua` charge les vrais fichiers du site (et ceux de la soucoupe et des accessoires) et le vrai
`KV_PilotServer.lua` dans un jeu simulé strict (solo, serveur, joueurs) : la place aux 9 endroits contre 45 vrais plans
(S, M, et L avec le convoi en véhicules, en accessoire ou sans : jamais sur le plan ni sur l'emprise L, 3 cases de
marge, du côté opposé à l'entrée) ; la spirale et 13 refus (arbre, arbre de la carte, rocher, minerai, clôture, pièce
sans toit, sous un toit, eau, route, sans sol, case du site, case du plan, véhicule), la végétation basse acceptée,
12 refus cumulés, la fenêtre pas chargée (attendre, une case regardée par minute), aucune case (renoncer) ; rien avant
le début du site ; une seule fois (minutes, redémarrage, pilote disparu, ModData global perdu, erreur juste après la
création) ; Knox Parachute absent (aucune case regardée, aucun objet demandé) puis ajouté ; la mort en solo et sur le
serveur, normale ou en brûlant (événement en plus avant ou après le remplissage), revenu de la réserve, les autres
tenues (`KV_ArmyCombat`, `AirCrew`, sans tenue), Knox Parachute retiré avant sa mort ; un serveur et 2 joueurs (le
zombie et le cadavre chez les deux, rien créé chez eux) ; la tenue (homme et femme, même GUID neuf, objets du jeu
seulement, casque et plaque toujours, alliance 30 %, ni `fileGuidTable.xml` ni `clothingItems` dans le mod) ; le
contrat avec `KV_SiteServer.lua` ; les règles de Kahlua. `python3 -I dev/kahlua_limits.py mod` : 31 fichiers, 128
locales au plus ; `check_readme.py` sans ❌.

### ⏳ À essayer en jeu

Lancer avec `-debug`, **Knox Parachute 0.1.6 actif** ; garder `~/Zomboid/console.txt` (lignes `[KnoxVisitor] pilot:`).

1. ⏳ **Solo, nouveau monde** (taille L) : aller au site ; la ligne `pilot: pilot at x,y` arrive quand on approche ;
   aller à `x,y` (derrière le camp, du côté opposé à l'entrée) : un zombie en combinaison de vol, casque de vol, plaque
   d'identité ; il ne naît ni dans un arbre, ni dans l'eau, ni sur la piste.
2. ⏳ **Le tuer** : sur son cadavre, un « Parachute » plié (pas « à replier »), et ses vêtements ; le prendre et
   s'en servir (sauter d'un toit).
3. ⏳ **Le tuer en le brûlant** (cocktail Molotov) : un seul parachute sur le cadavre.
4. ⏳ **Une seule fois** : s'éloigner à plus de 100 cases puis revenir (le pilote revient de la réserve, toujours
   habillé pareil, et son cadavre a toujours le parachute) ; quitter et recharger ; quitter brutalement (fermer le
   jeu) et recharger : aucune seconde ligne `pilot at`, jamais deux pilotes.
5. ⏳ **Sans Knox Parachute** : un nouveau monde, aller au site : pas de pilote, aucune ligne `pilot:`. Puis ajouter
   Knox Parachute à cette partie et recharger : le pilote vient (ligne `pilot at`).
6. ⏳ **Partie commencée avant la 0.3.0** (site déjà construit) : le pilote vient ; des zombies déjà vus peuvent avoir
   changé de vêtements une fois (attendu, voir plus haut).
7. ⏳ **Multijoueur** (« Héberger » + un 2e ordinateur, Knox Parachute sur les deux) : les deux joueurs voient le même
   pilote, habillé pareil ; tué par l'un, les deux voient un seul parachute sur le cadavre ; `console.txt` sans erreur
   des deux côtés (côté joueur, aucune ligne `pilot:`).

## 0.2.1 — 02/12/2026 (pas encore essayée en jeu)

Deux nouveautés, faites à part puis réunies le 02/12/2026 (après la sortie de la 0.2.0) : [les endroits pris par un mod de carte](#les-endroits-pris-par-un-mod-de-carte) et [la cage aux trois chapeaux](#la-cage-aux-trois-chapeaux) sur la remorque du convoi.

Bancs de la version réunie (02/12/2026) : `test_site` 44 cas OK, `test_saucer` 18, `test_lore` 2 004 vérifications,
`test_effect` 9, `test_blade` 11, `test_core` 16, `kahlua_limits` 128 locales au plus, `verif_endroits.py` ALL OK,
`convoi_mesures.py` OK. Mutations : la passe complète de l'évitement (281 tuées sur 281) vaut pour la version réunie,
car la cage ne change aucun fichier Lua. La cage est gardée par le joueur (« j'ai aucun souci », 02/12/2026).

### Les endroits pris par un mod de carte

Ils sont écartés. Un mod de carte remplace des cellules entières (256 × 256
cases) ; si l'endroit choisi en faisait partie, le site se construisait en morceaux au milieu d'une ville ou d'un fort
(`docs/mods_de_carte.md` : 13 mods de carte B42 connus recouvrent un des 9 endroits).

- **Le contrôle** (`KV_Site.lua`, `Site.spotProblem`, `Site.FREE_ROOM_R = 60`) : une pièce de bâtiment à moins de
  60 cases du centre d'un endroit l'écarte. Le jeu lit au début de la partie les pièces de toutes les cellules des
  dossiers de carte actifs, mods compris (`IsoMetaGrid:countRoomsIntersecting`, désassemblé : il parcourt les
  cellules et leurs morceaux de 8 × 8 cases, sans les pièces « emptyoutside »). Ça voit aussi les mods de carte
  inconnus, s'ils posent des bâtiments.
- **Le choix** (`KV_SiteServer.lua`, `S.choose`) : les endroits écartés sont retirés avant de hacher la graine ; un
  endroit écarté est écrit dans `console.txt` (`spot X skipped (map mod?): N building room(s) within 60 squares`). Si
  tous l'étaient, le choix normal reste. Sur la carte vanilla, rien n'est écarté : la liste est la même qu'avant, donc
  **l'endroit d'un monde ne change pas** (`dev/cartes/verif_endroits.py` : le bâtiment le plus proche est à 103 cases).
  Un endroit déjà noté n'est jamais refait.
- **Le moment** : le choix se fait maintenant à l'événement `OnLoadedMapZones`, et plus à `OnInitGlobalModData`. À
  `OnInitGlobalModData`, les fils qui lisent les `.lotheader` tournent encore (`IsoWorld.init` : `CreateStep1` @2076,
  `GlobalModData.init` @2863, `CreateStep2` qui les attend @3089, `OnLoadedMapZones` @3251). `S.choose` ne choisit
  rien avant (`S.mapReady`), et la première minute de jeu rattrape si l'événement n'est pas venu.
- Pas de zones de `objects.lua` (routes, villes) : le Lua du jeu n'enregistre pas ces types
  (`metazoneHandler.lua` l. 93) ; un mod qui ne pose que des routes ou des arbres n'est pas vu (README, Mods de carte).

Bancs : `test_site` 44 cas, **281 mutations tuées sur 281** (passe complète du 02/12/2026 ; nouveau : « mods de carte », 1 cas : ville d'un mod sur l'endroit, bord exact à 60/61
cases, tout pris, grille illisible, événement absent, endroit déjà noté, serveur et joueur), 8 mutations de plus
(endroit jamais écarté, carré réduit, carré trop petit d'une case, zéro pièce = ville, tout pris = aucun endroit, choix
à `OnInitGlobalModData`, choix avant la lecture de la carte, pas de rattrapage) ; `kahlua_limits` : 128 locales au
plus ; `verif_endroits.py` : ALL OK.

En jeu :
- ⏳ nouvelle partie sans mod de carte : `console.txt` a `chosen spot X` et **aucune** ligne `skipped` ; l'endroit est
  le même qu'en 0.2.0 avec la même graine ;
- ⏳ nouvelle partie avec un mod de carte qui couvre un endroit (par exemple Grapeseed : E et I ; Tikitown : D) : ligne
  `spot X skipped (map mod?)` pour ces endroits, site construit ailleurs ;
- ⏳ serveur dédié : même chose dans le journal du serveur.

### La cage aux trois chapeaux

Feuille de route V2 de l'histoire, étape 2 « Le convoi » : sur le plateau arrière de la remorque M-377, à côté de la
moitié B, **une petite cage ouverte et trois petits chapeaux**. **Aucun texte**, aucun pochoir : c'est un indice muet.

**Choix du joueur** (02/12/2026, page des trois maquettes Blender : A « Le chenil de l'armée », B « La caisse à
claire-voie », C « La cage de labo ») : **la cage C, peinte en vert olive de l'armée** au lieu du galvanisé, les
chapeaux **petits comme sur la maquette**, **rangés en rang sur la porte rabattue, du plus grand au plus petit**.

- **La cage** : bac à rebord sur deux patins, montants carrés, 24 barreaux sur les côtés, le fond et le dessus, porte à
  barreaux rabattue vers le bas et posée sur la tôle comme une rampe, loquet tiré. Peinture olive passée, arêtes
  usées, éclats, un peu de rouille en bas. Elle est du côté gauche de la remorque, comme les bobines de la moitié B.
- **Les chapeaux** : un feutre brun foncé (le plus grand), un chapeau mou beige, un petit chapeau de dame brique avec sa
  fleur de tissu. Taille d'un chapeau d'enfant de 3 ans (le feutre fait 0,23 case de long ; le feutre vanilla d'adulte
  en fait 0,40). Ce sont des pièces du décor : on ne peut pas les prendre.
- **Dans le modèle de la remorque** : la cage et les chapeaux roulent avec elle. Rien ne change dans `KV_Convoy.txt`
  (même boîte, mêmes roues, mêmes attaches), ni dans le Lua, ni dans les traductions. **Multijoueur** : rien de
  nouveau (même modèle chez chaque joueur, pas de paquet, pas de ModData).
- **Place** : x −0,85 à +0,15, z −5,75 à −5,01 (porte jusqu'à x +0,79), haut y 1,75 ; à 0,2 case au moins de la moitié
  B, à 1,2 case de la chaîne la plus proche ; détails dans [docs/convoi.md](docs/convoi.md#la-cage-du-plateau-arrière-021).

**Fichiers** :
- `dev/blender/convoi_cage.py` (nouveau) : la cage et les chapeaux (modèles léger et détaillé) ;
- `convoi_remorque.py` : `build_body()` appelle la cage ;
- `convoi_commun.py` :
  - les catégories `od_peint`, feutres, tissus et trous ;
  - leurs motifs de couleur ;
  - dans la peinture, ni rouille, ni éclats, ni boue sur le feutre et le tissu ;
  - les pièces fines marquées `strip=True` sont dépliées en une seule bande (sans cela, la densité de la remorque
    tombait à 58 px par case) ;
- `convoi_mesures.py` : budget de la remorque porté à 3 000 triangles (caisse ≤ 800) ;
- `convoi.py` : compte la cage dans `infos.json` ;
- refaits par `convoi.py -- remorque` puis `-- rendus` :
  - `KV_ArmyLowboyTrailer.fbx` (avec ses roues et ses essieux, car les uv sont rangés de nouveau) ;
  - `KV_ArmyLowboyTrailer.png`, `_mask.png` et `_lights.png` ;
  - `convoi_remorque.blend` et `infos.json` ;
  - `docs/images/rendu_convoi.png` et `dev/blender/rendus/convoi_rgba.png`.

**Mesures** :
- **Triangles** : cage 302 + chapeaux 128 (40 + 40 + 48) = **430** ; remorque avec ses roues **2 882** (2 452 en
  0.2.0 ; décor ≤ 3 000).
- **Texture** : même texture 1 024 × 512 ; densité de la remorque **61,7 px par case** (68 en 0.2.0 ; le tracteur est
  à 51,6). La peinture reste opaque (alpha 255). Le masque n'a que le fond et les deux feux stop.
- **FBX relu** par `calibrage.py -- --nous` : aucune transformation d'objet, mêmes réglages globaux, 2 490 triangles
  dans la caisse, boîte inchangée.
- **Style** (`pz_style.py`) : rendu du convoi **100 / 100** ; texture de la remorque **100 / 100** (et 100 contre
  `metal`) ; saturation de base des nouvelles couleurs ≤ 33 %.

**Bancs (hors jeu)** :
- `test_site` : 43 cas OK ;
- `test_saucer` : 18 cas OK ;
- `test_lore` : 2 004 vérifications OK (aucun texte ajouté) ;
- `kahlua_limits` : 30 fichiers, 128 locales au plus ;
- `convoi_mesures.py` : OK.

**⏳ À essayer en jeu** (nouvelle partie en taille L, ou *[KV debug] > Convoy*) :
1. ⏳ La cage est posée sur le plateau arrière, sans clignotement contre la tôle, et ne traverse ni la moitié B, ni les
   rampes, ni les fanions.
2. ⏳ La porte et les chapeaux sont **du même côté que les bobines de la moitié B**. Ce point vérifie aussi le sens
   gauche/droite du FBX, déjà en attente depuis la 0.2.0.
3. ⏳ Les trois chapeaux se voient et se reconnaissent aux zooms 1 et 2 ; les barreaux (0,021 case) ne scintillent pas
   trop.
4. ⏳ Regarder la cage dans les 4 sens du convoi :
   - vue de l'arrière-gauche : tout se voit ;
   - vue de l'avant-gauche : la moitié B cache le bas ;
   - vue de l'avant-droite : presque tout est caché, c'est voulu.
5. ⏳ Conduire la remorque : la cage suit ; dételer, atteler.
6. ⏳ Les calques de sang, de rouille et de bosses du jeu : en voit-on sur un chapeau ?
7. ⏳ À 2 joueurs : les deux voient la même cage, et un joueur qui se connecte après coup aussi.

## 0.2.0 — 02/12/2026

Contient **la 0.1.1** (le mod se charge en mode debug : plan du site découpé en étapes), **la 0.1.2** (la zone du
crash refaite, la finition du camp en version B « Grillage de Louisville », la porte grande ouverte et le couloir libre
de la piste au cratère) et **la 0.1.3** (la guérite et le mirador en version A « Barrage de Louisville », les textes de
l'histoire validés, le carnet seulement dans la caisse K-7, « un seul crash pour tout le serveur »), fusionnées le
02/12/2026 : leurs entrées suivent. Le convoi qui roule va avec le nouveau camp (voir
[Le convoi dans le camp de la 0.1.2](#le-convoi-dans-le-camp-de-la-012)) et avec la guérite et le mirador (voir
[Le convoi avec la guérite et le mirador de la 0.1.3](#le-convoi-avec-la-guérite-et-le-mirador-de-la-013)).
Contient aussi **la soucoupe refaite dans Blender**, fusionnée le même jour (voir
[La soucoupe refaite dans Blender](#la-soucoupe-refaite-dans-blender-02122026)). `test_site` : 43 cas, 273 mutations tuées sur 273.

**Essai en jeu du 02/12/2026** (solo, `-debug`, nouvelle partie, jeu 42.22.2, avec Knox Parachute 0.1.6 et Knox Ray
Saber 0.2.4) — `console.txt` : aucune erreur venant du mod.
- ✅ le site choisi (endroit I, taille L) se construit en entier : 120 + 60 zombies, toits, mirador (150 tuiles,
  6 étapes) ;
- ✅ le convoi est posé **attelé** au bord de la piste, l'avant vers la route (`convoy: tractor at 7652,10824 and
  trailer at 7652,10829 heading N, hitched`) ;
- ✅ la caisse K-7 donne le Rayon, la Lame et le Cœur ; le Rayon tue (squelette, une désintégration sur un tirage de
  2 sur 10) ; la Lame tue d'un coup et se décharge (100 % → 81 %) ;
- ✅ la soucoupe refaite dans Blender et le convoi : « nettement mieux », d'après le joueur ; « pas encore comme je
  voudrais » : des retouches viendront plus tard (rien de précis demandé pour l'instant) ;
- ⏳ pas encore vu : la conduite et l'attelage à la main, la nuit et les feux, la sauvegarde puis le rechargement, le
  menu de debug (soucoupe en 4 rotations), le multijoueur à 2 joueurs (liste complète plus bas).

**Le convoi de l'armée qui roule.** Au poste d'écoute (site L), le camion statique de la 0.1.0 devient un vrai convoi
(design B « Le lourd », choisi par le joueur) :
- **le tracteur M-994** (`Base.KV_ArmyTractor`) : 6x6 à nez plat, treuil, pare-buffle, roue de secours, deux coffres,
  gyrophare éteint, camouflage trois tons terni ;
- **la remorque surbaissée M-377** (`Base.KV_ArmyLowboyTrailer`) : 3 essieux jumelés, rampes relevées, chaînes,
  fanions, plaque « OVERSIZE LOAD » jaune passé, et **la moitié B de la soucoupe** dans son modèle.

Les deux se conduisent ; la remorque s'attelle au tracteur (menu radial du véhicule du jeu). Noms inventés (M-994 et
M-377 ne sont pas de vrais véhicules militaires connus : recherche du 01/12/2026). Détails et preuves :
[docs/convoi.md](docs/convoi.md).

**Modèles faits dans Blender.** Les modèles 3D du tracteur et de la remorque ne sont plus provisoires : ils sont
refaits dans **Blender 5.3.0** (règle du joueur du 01/12/2026), d'après la fiche de
[docs/convoi.md](docs/convoi.md#fiche-pour-le-modèle-blender) et le design B du prototype Python, en mieux fini
(biseaux, calandre, vitres, portes, pochoirs lisibles, jantes, sculptures des pneus, occlusion et usure cuites).
Ils sont en **FBX**, comme les véhicules du jeu, réglés sur des véhicules vanilla étudiés dans Blender
([calibrage](docs/convoi.md#calibrage-de-lexport-fbx)). Une seule commande refait tout :
`blender -b --factory-startup -P dev/blender/convoi.py -- tout` (environ 1 min).

### La soucoupe refaite dans Blender (02/12/2026)

**Validée par le joueur** le 02/12/2026 sur la page avant/après (« les nouveaux rendus sont top, tu peux les
implémenter »). L'affiche et l'icône du mod la montrent maintenant aussi (voir plus bas).

**Pourquoi** : sur les captures du joueur (site L, endroit I, rotation 180), la moitié A du cratère ressemblait à une
soucoupe entière sous un drap froissé percé d'un trou noir : la bâche (groupe D) couvrait aussi la place vide de la
moitié B, partie sur la remorque, et la cassure regardait de l'autre côté. « Il y a une moitié de soucoupe sur le
camion, il ne peut rester que l'autre moitié sur le sol. »

**Même design** (V2 « La Brisée », version « Sous la bâche »), mêmes mesures et mêmes places dans la scène, **refait dans
Blender 5.3.0** (`dev/blender/soucoupe.py`, `soucoupe_formes.py`, `soucoupe_rendus.py`, `soucoupe.blend`) :
- **la cassure se lit** : peau du dessus arrachée sur 0,3 à 1 m le long de la cassure, structure à nu vue de haut
  (membrures percées, pont en caillebotis, anneau de cuivre dont les bouts dépassent, bobines, câbles qui pendent),
  dents de tôle, plaques retroussées et bouts de membrures tordus, épaisseur de la tôle sur chaque bord ; dôme de A
  brisé (verre en dents de scie, armature tordue, cabine ouverte, socle vide du cristal), chicot sur B ; deux
  déchirures dans la peau de A, une dans B ;
- **la bâche ne couvre plus qu'un bout de A** (simulation de tissu), tenue par des piquets, des cordes et 2 sacs
  de sable ; elle est dans le groupe A : rien ne flotte à la place de B au site L ;
- **les débris** vont de la cassure vers la glissade (halo et cristal, plaques tordues, éclats du dôme, une bobine),
  hors du disque de A ; des éclats et un faisceau de câbles tombés devant la cassure suivent la moitié A ;
- **la coque est usée et sale** : panneaux, joints, hublots, crasse, terre en bas, suie et tôle brûlée près des
  cassures, usure des arêtes, occlusion cuite (texture 1 024 × 1 024, une seule, comme avant) ;
- **la moitié B est la même partout** : au cratère (sites S et M), sur le camion statique (`demi_b.py` relit
  `sources/moitie_b.x`, les sangles du camion sont recalculées dessus) et sur la remorque du convoi (carré de B de la
  texture repris tel quel ; remorque refaite par `convoi.py -- remorque`) ; elle est un peu moins large (3,3 cases
  au lieu de 3,45) ;
- modèles léger (jeu) et détaillé (cuisson) faits par les mêmes fonctions ; faces que la caméra du jeu ne voit jamais
  enlevées ; normales des sommets lisses avec arêtes vives au-delà de 40° ; un petit exporteur `.x` au format des
  sources ; la découpe (`refaire.py --camion`) garde le calage de la grille de la 0.1.x.

| Mesure | 0.1.x | 0.2.0 |
|---|---|---|
| Triangles des sources A / B / D | 1 446 / 1 122 / 1 459 | 2 710 / 1 746 / 250 |
| Morceaux (A / B / D) ; triangles après découpe | 108 (26 / 26 / 56) ; 8 385 | 70 (33 / 25 / 12) ; 8 938 |
| Camion statique et sa moitié B | 85 morceaux sur 62 cases | 83 morceaux sur 61 cases |
| Remorque avec la moitié B et ses roues | 1 763 triangles | 2 452 triangles |
| `pz_style.py` (rendu à la caméra du jeu : cratère, soucoupe entière, remorque ; texture) | 100, 100, 100 ; 100 | 100, 100, 100 ; 100 |

Emprises : A + B + D = 61 cases comme avant (10 nouvelles, 10 libérées ; A 33, B 25, D 12 au lieu de 56), 34
bloquantes au lieu de 33 ; places des groupes et pare-chocs du camion inchangés. Le plan du site les lit dans les
données générées : `test_saucer` (18 cas, 69 mutations tuées sur 69) et `test_site` (41 cas, 246 mutations tuées sur
246) passent sans changement ; `kahlua_limits.py` : 128 locales au plus ; `check_readme.py` : 0 erreur.
Images : `rendu_cratere.png` et `rendu_soucoupe.png` (rendus Blender, personnage du jeu pour l'échelle),
`rendu_camion.png`, `soucoupe_controle.png` et `props_controle.png` (0 pixel de différence entre les sources et les
morceaux recollés) refaites ; méthode dans [docs/soucoupe.md](docs/soucoupe.md#020--la-soucoupe-refaite-dans-blender).

**La coupe toujours face à la caméra** : avant, la moitié A tournait avec le site ; en rotation 180 et 270 (endroits
B, I, A, C, F) on voyait son dos, comme sur les captures du joueur à l'endroit I. Au cratère sans la moitié B (taille
L), la moitié A garde maintenant toujours la rotation 0 (sa coupe regarde la caméra) ; sa place dans la scène tourne
toujours avec le site, et les débris aussi (`KV.Saucer.groupRot`, `KV_SitePlan.lua` `stepReserved`). En S et M, la
soucoupe entière tourne d'un bloc, comme avant. Bancs : test_saucer 72 mutations tuées sur 72, test_site 3 mutations
de plus. ⏳ en jeu : la coupe face à soi aux endroits I et B.

**L'affiche, l'aperçu et l'icône du mod** montrent la nouvelle soucoupe (ils montraient l'ancienne) :
- **affiche** (`poster.png`, 512 × 512, et `docs/images/affiche.png`) et **aperçu** du Workshop (`mod/preview.png`,
  256 × 256) : rendu Blender du cratère du site L (moitié A sous sa bâche, débris, sol brûlé), à la caméra du jeu,
  sans personnage (`dev/blender/soucoupe.py -- affiche` → `dev/blender/rendus/affiche_fond.png`) ; titre « KNOX
  VISITOR », haut et bas assombris, tons moyens assombris (le rendu doux des pages de choix est trop clair pour une
  affiche) et vignette posés par `docs/outils/readme/images_readme.py affiche` ;
- **icône** (`icon.png`, 64 × 64) : la moitié A seule, rendue par Blender vue à 45° sur fond transparent
  (`icone_fond.png`), réduite 8 fois, un peu plus contrastée, les éclats détachés enlevés, contour sombre d'un pixel ;
  `pz_style.py` : 99/100 (99 avant).
- sans les rendus Blender, `images_readme.py` refait l'affiche et l'icône avec le moteur maison, comme en 0.1.

### Le convoi dans le camp de la 0.1.2

La 0.1.2 a refait la zone du crash et le camp, avec la demande du joueur : une porte de 7 cases grande ouverte et un
couloir libre d'au moins 5 cases, en ornières, de la piste jusqu'au cratère, « pour vraiment faire croire que le camion
a pu charger la moitié de l'OVNI ». Le convoi qui roule va avec ce camp :
- il reste **garé dehors**, au bord de la piste, à l'ouest de l'entrée en L (à l'est quand le poste est en miroir, à
  l'endroit A), dans sa place réservée de 4 × 18 cases, l'avant vers la route ; 2 rangées libres au moins entre les
  battants rabattus de la porte et l'arrière de la remorque ;
- ses deux boîtes (`extents` de `KV_Convoy.txt`, au lacet exact, posées comme `S.placeConvoy` les pose) ne touchent ni
  la porte, ni ses battants et leur gabion, ni le couloir et ses abords, ni la piste ; **rien ne passe dessous** (ni
  grillage, ni muret, ni gabion, ni cône, ni nid, ni panneau, ni décor, ni autre véhicule, ni zombie) ;
- aucun objet ni aucune clôture des données du camp ou du poste ne tombe sur sa place (le plan les retirerait sans
  rien dire) ;
- **la règle C10** de la 0.1.2 (pas de zombie sur une case qui touche un véhicule) compte toute la place du convoi, en
  véhicules comme en accessoire. Mais la zone « LA CHARGE » du poste (u = −6 à −1) n'avait que des cases qui touchent
  cette place : ses 4 zombies naissaient contre la remorque, en dernier recours (en 0.1.2, les 32 zombies sur 2 700
  « contre un véhicule » aux 27 plans venaient tous de là). **Correction** : la zone prend une colonne de plus de
  chaque côté (u = −7 à 0, `KV_SitePost.lua`) ; plus aucun zombie contre le convoi (0 sur 12 960 aux 72 plans du cas
  « convoi et camp ») ni contre un autre véhicule (0 sur 2 700 aux 27 plans) ; `docs/images/plan_site_l.png` refait
  (`images_readme.py plans` : seuls ces zombies bougent ; les plans S et M sortent identiques) ;
- à part cette zone, le code du site n'a pas eu à changer : `KV_SitePlan.lua`, `KV_SiteLayouts.lua`, `KV_SitePost.lua`
  et `KV_SiteServer.lua` se sont fusionnés sans conflit (la place du convoi, le point du pare-chocs et `S.placeConvoy` de
  la 0.2.0 ; le cratère, l'aire, la baraque et son toit, la finition et l'ordre des poses de la 0.1.2). Les conflits
  étaient dans le banc `test_site`, le README, ce journal et `mod.info` (version 0.2.0 et description du convoi
  gardées).
- README (le convoi garé à côté de la porte, sa place dans le camp, la règle C10, les bancs), `docs/convoi.md` (la voie
  dans le camp de la 0.1.2) et `mod/workshop.txt` (la 0.2.0 contient la 0.1.1 et la 0.1.2 ; modèles faits dans
  Blender, plus « provisoires ») mis à jour.

### Le convoi avec la guérite et le mirador de la 0.1.3

Fusion de la 0.1.3 (`main`, commit `c5762d5`) le 02/12/2026. La guérite est dans le cordon, à côté du couloir ; le
mirador près de l'anneau du cratère ; le convoi est garé dehors, au bord de la piste. Ils vont ensemble sans rien
changer au code :
- **contrôlé sur les 72 plans L en véhicules** du cas « convoi et camp » (9 endroits × 4 rotations, poste en miroir
  ou non ; en miroir, le convoi passe à l'est de l'entrée, du même côté que la guérite) : aucune case de la guérite ou
  du mirador (cases réservées, murs, grilles, crasse, lampe, pilier, meubles, pieds, marches et étages, toits) sur la
  place du convoi ou sous ses deux boîtes, ni sur une case voisine : **3 cases libres au moins** entre eux et sa
  place ; rien dans le couloir, ni dans la porte de 7 cases et ses battants ; le mirador entier (150 morceaux) à chaque
  fois ;
- **le convoi est le même avec ou sans eux** (même place, même pare-chocs, même sens ; comparé au même plan avec
  `buildings = false`) et sa réserve n'est que sa place ;
- **leurs zombies** : aucun sur les cases de la guérite ou du mirador ; ceux qu'ils déplacent (2 400 sur les 72 plans,
  comparés au plan sans bâtiments) ne naissent jamais contre le convoi ; 120 + 60 zombies posés, comme sans eux ;
- **la zone « LA CHARGE »** avait été corrigée des deux côtés de la même façon (u = −7 à 0) : `KV_SitePost.lua` s'est
  fusionné sans conflit ;
- le code s'est fusionné sans conflit : `KV_SitePlan.lua` (réserve `building`, étape 5c `P.stepBuildings` juste après
  `stepConvoy`), `KV_SiteServer.lua` (`S.placeBuilding`, marques `KV_bld` et `KV_bsq`, à côté de `S.placeConvoy`),
  `KV_SiteLayouts.lua`, `KV_SiteBuildings.lua`, les traductions. Conflits : le banc `test_site` (les deux listes de
  mutations, gardées), le README, ce journal, `mod.info` (version 0.2.0 ; la description validée de la 0.1.3 avec le
  convoi en plus), `mod/workshop.txt` (version 0.2.0 qui contient la 0.1.1 à la 0.1.3, étiquette `Vehicles` gardée ;
  le convoi dans « The broken saucer » et dans « Multiplayer ») et `docs/images/plan_site_l.png` (refait avec le code
  fusionné par `images_readme.py plans` : identique à celui de la 0.1.3, guérite, mirador et zone « LA CHARGE »
  compris ; S et M aussi) ;
- README : la version, le plan L, la guérite et le mirador avec le convoi, les zombies, le multijoueur (tableau et
  état), les bancs ; la section « La série Knox Visitor » est celle de la 0.1.3, mot pour mot celle des quatre autres
  mods.

### Ce qui change

- **Scripts** `media/scripts/KnoxVisitor/KV_Convoy.txt` (module `Base`) : briques de pièces vanilla (pneus, freins,
  suspensions, moteur, batterie, réservoir, pot, capot, chauffage, radio, phares, portes, vitres, pare-brise, sièges,
  boîte à gants, coffre), pièces « robustes » (`mechanicType = 2`), **aucune clé** (`neverSpawnKey`, comme les
  camions de la 0.1.0 : on démarre aux fils), attaches `trailer` (sellette, pivot) et `trailerfront` (crochets
  avant). Premières valeurs : tracteur 1 800, moteur 9 000, freins 160, vitesse 55 ; remorque 1 400.
- **Noms affichés** FR/EN : « Tracteur de l'armée M-994 », « Remorque surbaissée M-377 » (clés
  `IGUI_VehicleNameKV_ArmyTractor`, `IGUI_VehicleNameKV_ArmyLowboyTrailer` : `ISVehicleMenu.getVehicleDisplayName`).
- **Le site** (`KV_SiteServer.lua`) : `S.CONVOY` aux nouveaux noms ; `S.placeConvoy` refait :
  - la remorque puis le tracteur, posés au coin de leur case, à 5 cases l'un de l'autre (sellette et pivot au même
    point), puis `setAngles` (efface l'écart de ±11° que `addVehicleDebug` ajoute au hasard) ;
  - état de départ : essence **10 à 25 %**, batterie 55 à 80 % (elle marche), pièces usées 55 à 80 %, rouille 20 à
    40 %, portes **fermées mais pas verrouillées** (l'équipage a fui ; il n'y a de clé nulle part), pas d'alarme ;
  - **attelage par le serveur**, sans joueur, si le jeu dit que c'est possible (`canAttachTrailer`, puis
    `addPointConstraint(nil, …)`) ; sinon les deux restent **dételés, alignés, la sellette sous le pivot** (un clic
    dans le menu suffit) et le journal le dit ;
  - en mode « vehicles », **l'accessoire statique `truckV1` n'est plus posé** et la moitié B n'est jamais en double
    (ni au sol, ni au cratère) ;
  - replis : scripts absents → le camion statique `truckV1` de la 0.1.0 ; remorque impossible à poser → le camion
    statique à la place ; tracteur impossible à poser → la remorque seule (journal).
- **Le plan** (`KV_SitePlan.lua`) : l'unité « convoy » donne le point du pare-chocs (milieu de la voie réservée) et
  le sens de marche dans le monde ; le convoi tient dans sa voie, hors de la piste, aux 9 endroits, en miroir ou non.
- **Monde commencé en 0.1.0** : il **garde son camion statique**, et rien ne plante. Le mode du convoi est maintenant
  figé au début du site (`d.convoy`) ; un site commencé sans ce champ (0.1.0) reste en « props », pour ne jamais poser
  des véhicules sur un camion déjà là, ni laisser un camion statique à moitié construit. Pour voir le convoi qui
  roule : une nouvelle partie, ou le menu de debug.
- **Multijoueur** : le serveur pose et attelle ; l'attelage part chez tous les joueurs connectés
  (`VehicleManager.attachTowing` → `VehicleTowingAttach`), et **un joueur qui arrive plus tard voit le convoi
  attelé** : à sa connexion, le serveur lui envoie toute sa table des attelages (`ConnectPacket.parse` →
  `GameServer.sendInitialWorldState` → `VehicleTowingState`), et son jeu refait la liaison
  (`BaseVehicle.update` → `tryReconnectToTowedVehicle`). Prouvé dans le jar ; simulé par le banc.
- **Menu de debug** : `[KV debug] > Convoy` pose le convoi attelé, l'avant du tracteur sur la case visée, vers le
  nord, l'est, le sud ou l'ouest ; le serveur vérifie les droits (administrateur sur un serveur, même en `-debug`).
- **Modèles Blender** (`dev/blender/`) : `convoi.py` (la commande), `convoi_tracteur.py`, `convoi_remorque.py`,
  `convoi_commun.py` (géométrie, cuisson, peinture, export), `convoi_mesures.py` (mesures ★, seule source, et contrôle
  de `KV_Convoy.txt`), `calibrage.py`, `rendus.py`, `lecture_modeles.py`, `convoi_tracteur.blend`,
  `convoi_remorque.blend` :
  - un modèle léger (le jeu) et un modèle détaillé (la cuisson) par pièce ; uv dépliés (Smart UV Project) ;
  - cuisson Cycles du détaillé vers le léger : couleur (camouflage trois tons en bruit 3D), occlusion ambiante, usure
    des arêtes (nœud Bevel), hauteur, bruits, masque ; peinture « esprit du jeu » (lumière peinte, rouille, boue,
    poussière, éclats, grain) ;
  - `media/models_X/vehicles/KV_Army*.fbx` (6 modèles, noms de `KV_Convoy.txt`) ; **les 6 anciens `.x` sont supprimés**
    (le jeu cherche un modèle par son nom, sans l'extension) ;
  - `media/textures/Vehicles/KV_Army*.png` : peinture, masque (phares, feux arrière, feux stop, et pour le tracteur
    portes, vitres, pare-brise, capot, couleurs exactes) et feux ;
  - le prototype Python (`dev/convoi/`) reste pour l'histoire et n'écrit plus jamais dans le mod.
- **Calibrage de l'export** : `ModernCarWithDoors_Martin.fbx`, `Vehicles_PickUpVan.fbx`, `vehicle_livestocktrailer.fbx`,
  `vehicle_utilitytrailer.fbx`, `SportsCarWithDoors.fbx` et `ModernCarWithDoors.blend` étudiés dans Blender (rien
  copié) : dans un FBX de véhicule vanilla, après les transformations des objets, la gauche est à −X, l'avant à −Z, le
  haut à +Y, et la taille = sommets × `scale` du script (facteur d'unité du fichier ignoré). Export réglé pareil
  (`axis_forward='-Z'`, `axis_up='Y'`, `bake_space_transform=True`, `FBX_SCALE_UNITS`) : `KV_Convoy.txt` ne change pas.
- **Docs** : [docs/convoi.md](docs/convoi.md) (fonctionnement, preuves, modèles Blender, calibrage, fiche, limites) ;
  README : section « Le convoi de l'armée », rendus Blender, sources (Blender 5.3.0, mods de KI5 lus seulement, rien
  copié), outils.

### Mesures des modèles Blender

- Triangles : tracteur **1 136** avec ses roues (caisse 624, roue 60, essieu 196 ; pick-up militaire vanilla : 1 102) ;
  remorque **2 452** avec la moitié B (1 730 depuis la soucoupe refaite dans Blender ; 1 039 avant) et ses roues, 722
  sans la moitié B (bétaillère vanilla : 918).
- Style du jeu : `pz_style.py mesure --type=rendu` sur le rendu Blender à la caméra du jeu : convoi **100 / 100**,
  tracteur **100 / 100** ; textures (`--ref=metal`) 100 et 100.
- Textures : tracteur 512 × 512 (52 px par case) ; remorque 1 024 × 512 (68 px par case, et le carré de la moitié B
  de la texture de la soucoupe à droite) ; masque des zones et texture des feux allumés.
- Avant/après : prototype Python (1 170 et 2 168 triangles) et modèles Blender rendus avec la même caméra et la même
  lumière (planche hors du dépôt).

### Bancs d'essai (hors jeu, Lua 5.5)

| Banc | Cas | Mutations |
|---|---|---|
| `lua dev/test_site.lua` (site, cratère, aire, baraque et toit, finition du camp, porte et couloir, guérite et mirador, poste, **convoi** et **convoi dans le camp** avec la guérite et le mirador, soucoupe, K-7, Rayon, infobulles, menu, intégration) | 43 cas (34 de la 0.2.0 + 6 de la 0.1.2 + 1 + 2 de la 0.1.3) | 273 tuées sur 273 (165 + 72 de la 0.1.2 + 9 + 21 de la 0.1.3 + 4 du convoi avec les bâtiments + 2 de la soucoupe refaite) |
| `lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media` (avec le dossier media du jeu en 2e argument) | 2 004 vérifications (2 010 − 6 : le carnet n'a plus d'entrée de butin, 0.1.3) | 11 tuées sur 11 |
| `lua dev/test_effect.lua mod/Contents/mods/KnoxVisitor/42/media/lua/shared/KnoxVisitor` | 9 cas | 9 tuées sur 9 |
| `lua dev/test_blade.lua` | 11 cas | 40 tuées sur 40 |
| `lua dev/test_saucer.lua` | 18 cas | 72 tuées sur 72 |
| `lua dev/test_core.lua` | 16 cas | 68 tuées sur 68 |

Nouveau dans `test_site.lua` : le jeu simulé connaît les véhicules du convoi (boîtes, attaches et roues lues dans
`KV_Convoy.txt`) ; `addVehicleDebug` pose au coin de la case avec un écart de lacet au hasard et refuse une place où
deux boîtes se touchent ; `canAttachTrailer` contrôle attaches, alignement et distance ; l'attelage du serveur part chez
les joueurs, et un joueur qui se connecte plus tard reçoit la table des attelages. Cas nouveaux : convoi posé aux
coins prévus, lacet exact, attelé, dans sa voie, état de départ (sites A en miroir et G) ; attelage refusé ; remorque
impossible à poser ; monde commencé en 0.1.0 ; serveur + 2 joueurs + un joueur en retard ; menu de debug (solo,
administrateur, joueur refusé) ; le convoi dans sa voie et hors de la piste dans les 18 plans L en véhicules (9 endroits,
miroir ou non). 27 mutations nouvelles (setAngles
oublié, pas attelé, attelé à l'envers ou par un joueur, attelé malgré le refus du jeu, 6 cases d'écart, réservoir
plein, batterie, portes, alarme, pièces neuves, rien d'envoyé, camion statique en plus, pas de repli, place non valide
pas vue, monde 0.1.0 passé aux véhicules, mode pas figé, angle faux, avant au-delà du pare-chocs, ModData oublié, voie
décentrée, sens du plan, droits du debug, commande de debug perdue, menu muet…).

**Avec la 0.1.2** (fusion du 02/12/2026) : les deux bancs `test_site` réunis, 34 cas de la 0.2.0 et 36 de la 0.1.2 ;
30 étaient les mêmes (ceux de la 0.1.1), il en reste 40, plus le nouveau. Trois cas communs ont gardé les contrôles
des deux côtés : l'intégration en solo (9 véhicules, convoi compris ; cratère, aire, toit de 25 tuiles) et sur un
serveur (convoi attelé en véhicules, sans camion statique ; et, de la 0.1.2, les bords posés avant les objets, et les
objets avant les panneaux, sur chaque case). Les 165 mutations de la 0.2.0 et les 210 de la 0.1.2 (138 en commun) sont
toutes là. Le cas de la finition de la 0.1.2 essayait déjà le site L en véhicules aux 9 endroits.

Nouveau cas **« convoi et camp »** : 72 plans L en véhicules (9 endroits × 4 rotations, poste en miroir ou non), avec
toute la finition de la 0.1.2 sur chacun (porte, battants, couloir, piste devant l'entrée, C1 à C14) et, pour le
convoi : sa place réservée, nettoyée et libre (ni objet, ni clôture, ni camion, ni soucoupe, ni véhicule, ni zombie) ;
les cases sous les deux boîtes (celles dont l'intérieur touche la boîte, par séparation sur les axes, plus strict que
le milieu de la case) toutes dans sa place, hors de la porte et de ses battants (rangées du cordon à cordon + 2, u de
−7 à 7), hors du couloir et de ses abords, hors de la piste, et vides ; aucun objet ni bord des données du camp ou du
poste sur sa place ; aucun zombie sur une case qui touche sa place ou ses boîtes, sans exception (0 sur 12 960) ;
120 + 60 zombies posés. 9 mutations nouvelles : C10 qui oublie le convoi, place pas réservée en véhicules, pare-chocs
tourné autour du coin de la case, convoi garé vers la porte, un cône, un grillage ou un gabion des données sur sa
place (retirés sans rien dire), zone « LA CHARGE » de la 0.1.2, zombies du poste sur sa place (comptée comme libre).

**Avec la 0.1.3** (fusion du 02/12/2026) : les 2 cas de la 0.1.3 (« bâtiments, le plan » et « bâtiments, le
serveur ») et ses 21 mutations sont ajoutés ; les cas communs (intégration en solo et sur un serveur avec 2 joueurs)
contrôlent ensemble le convoi attelé (9 véhicules) et la guérite et le mirador entiers (150 morceaux, chez le serveur,
les joueurs connectés et un joueur arrivé plus tard). Le cas « convoi et camp » contrôle en plus, sur ses 72 plans,
chacun comparé au même plan sans bâtiments : aucune case de la guérite ou du mirador sur la place du convoi, sous ses
boîtes ou sur une case voisine (3 cases libres au moins), dans le couloir, ni dans la porte et ses battants ; le
mirador entier ; le convoi identique sans eux et sa réserve égale à sa place ; aucun zombie sur leurs cases, et aucun
des zombies qu'ils déplacent (2 400) contre le convoi ; autant de zombies que sans eux. 4 mutations nouvelles : le
mirador contre la place du convoi, la guérite dehors contre le convoi du poste en miroir, la guérite et le mirador
posés après les zombies, la guérite réservée comme le convoi.

Modèles Blender : le banc vérifie que chaque modèle du convoi cité par `KV_Convoy.txt` existe en **un seul** fichier
(`.fbx`, `.x` ou `.glb` : le jeu le cherche par son nom, sans l'extension).

Une mutation de la 0.1.0 (« camion : une case à deux morceaux appelée deux fois ») survivait après le passage du site
L au convoi en véhicules : le contrôle « chaque morceau posé par un seul appel » est revenu dans le cas du camion
statique (scripts du convoi absents).

Autres contrôles : `python3 -I -B dev/blender/convoi_mesures.py` (le script dit la même chose que les mesures ★ des
modèles : roues, essieux, attaches, 5 cases d'écart, `scale = 1.0`, les 6 modèles ; `dev/convoi/faire.py --controle`
lit les mêmes mesures) ; boîtes des modèles Blender = la fiche (tracteur x ±1,08, y jusqu'à 2,55, z −3,19 à +3,33 ;
remorque x ±1,655 avec la moitié B refaite (±1,725 avant), y 0,115 à 2,64, z −6,535 à +3,85) ; `calibrage.py -- --nous` :
nos FBX dans le même espace que les FBX vanilla ; `python3 -I dev/kahlua_limits.py mod` : 30 fichiers (+
`KV_SiteBuildings.lua` de la 0.1.3), 128 locales au plus (`stepEdges`), aucune au-dessus de 200 ; `check_readme.py`
sans ❌.

### ⏳ À essayer en jeu

Lancer avec `-debug` ; garder `~/Zomboid/console.txt` (lignes `[KnoxVisitor] site: convoy:`).

1. **Le tracteur seul** (*[KV debug] > Convoy*, sur un terrain plat, puis dételer) : roues au sol, dans leurs
   passages, ni flottantes ni enfoncées (rendu de la physique en mode debug) ; texture ; un seul essieu dessiné par
   essieu ; aucune erreur de chargement de modèle FBX ou de texture dans `console.txt`.
   - ⏳ **Le sens gauche/droite du modèle FBX** : l'avant (treuil, calandre) devant ; échappement, gyrophare et
     pochoirs « U.S. ARMY », « M-994 » à **gauche** (côté conducteur), texte lisible à l'endroit ; prise d'air et
     coffre à batteries à droite. Si tout est à l'envers : `MIROIR = True` dans `dev/blender/convoi_commun.py`, puis
     relancer `dev/blender/convoi.py`.
   - ⏳ **L'échelle en jeu** : le tracteur fait 6,5 cases de long et 2,2 de haut (toit de cabine), environ 1,6 fois la
     longueur d'un pick-up et 2 fois sa hauteur ; la remorque, avec la moitié B, environ 10,4 cases ; ni géant ni
     miniature à côté d'un personnage et d'un pick-up.
2. **La conduite** : faire les fils (Électricité 1, Mécanique 2), démarrer, vitesse, freins, virages, marche arrière,
   monter et descendre (place du personnage dans la cabine haute), les deux sièges, les coffres, la fenêtre de
   mécanique (liste des pièces).
3. **L'attelage et le dételage** : convoi du menu de debug attelé dès la pose (pas de saut) ; rouler, tourner serré,
   reculer ; dételer (la remorque se pose sur ses béquilles), puis ré-atteler par le menu du véhicule (sellette sous le
   pivot) ; essayer un pick-up sur la remorque.
4. **Le convoi du site** (nouvelle partie, site L) : posé attelé au bord de la piste, l'avant vers la route, sans
   camion statique ni moitié B en double, essence basse, portes ouvrables ; sauvegarder, quitter, recharger : toujours
   attelé, rien de reposé. Une partie commencée en 0.1.0 garde son camion statique, sans erreur.
5. **Les collisions** : la moitié B contre les arbres, les poteaux, les clôtures ; des zombies heurtés ; bosses,
   rouille et sang sur le tracteur et la remorque (calques du jeu sur nos uv), couleur des bosses (olive).
6. **La nuit et les feux** : phares du tracteur, feux arrière, feux stop du tracteur et de la remorque quand on freine.
7. **Le sens gauche/droite du modèle** (voir 1) et des roues (jantes vers l'extérieur) ; les zones du masque : une
   porte, une vitre ou le capot démontés deviennent gris au bon endroit ; les phares et feux s'allument sur les bonnes
   glaces.
8. **Le multijoueur à 2 joueurs** : le second joueur voit le convoi attelé ; un joueur arrive après la pose et le voit
   attelé ; l'un conduit, l'autre regarde ; reconnexion ; redémarrage du serveur (l'attelage revient-il ?).
9. **La lecture des journaux** : `console.txt` du solo et `DebugLog-server` / `console.txt` du serveur après chaque
   essai : lignes `[KnoxVisitor]`, erreurs de chargement de modèle ou de texture, `not hitched`, `not added to the
   world`.
10. **Le convoi dans le camp de la 0.1.2** (nouvelle partie, site L) : le convoi garé dehors, au bord de la piste,
    à côté de la porte grande ouverte, sans rien dessous ni zombie contre lui ; le démarrer, reculer hors de sa place,
    revenir sur la piste, passer la porte de 7 cases et rouler dans le couloir en ornières jusqu'au bord du cratère sans
    rien toucher (la remorque fait 3,3 cases de large avec la moitié B ; le couloir en a au moins 5) ; passer aussi la
    porte du barbelé autour du cratère ; faire demi-tour et ressortir. Et les points ⏳ de la 0.1.2 ci-dessous (cratère,
    aire, baraque et toit, cordon, panneaux, WC, zombies).
11. **Le convoi avec la guérite et le mirador de la 0.1.3** (nouvelle partie, site L) : la guérite grise à côté du
    couloir, dans le camp, le convoi dehors au bord de la piste, rien entre eux qui gêne ; sortir le convoi de sa place
    et passer la porte, puis le couloir, sans frôler la guérite ni sa lampe ; du haut du mirador, voir le convoi garé
    dehors ; à plusieurs, un joueur qui arrive après la construction voit à la fois le convoi attelé, la guérite et le
    mirador entiers. Et les points ⏳ de la 0.1.3 ci-dessous (guérite, mirador, posés une fois, papiers, carnet).
12. ⏳ **La soucoupe refaite dans Blender** (*[KV debug] > Saucer*, puis une nouvelle partie) :
    - *Place crater (half A + debris) here* (rotation 0) puis *Place saucer here, rotation 0 / 90 / 180 / 270* (les
      deux moitiés) : la moitié A se lit sans hésiter comme une moitié cassée ; au site L (endroit I, rotation 180),
      la coupe et la structure regardent la caméra comme en rotation 0 ; la bâche sur un bout seulement, piquets et
      cordes au sol, sacs dessus ; débris vers la glissade ;
    - aucun trou (face manquante) vu de la caméra du jeu, aucun morceau qui clignote ou qui manque (tuile de rocher
      `boulders_0` à la place = modèle non trouvé), pas de raccord visible entre les cases, texture nette (1 024 px) ;
    - la soucoupe entière (sites S et M) : les deux moitiés ; la coque bloque, les débris non ;
    - la moitié B sur la remorque du convoi (*[KV debug] > Convoy*) et sur le camion statique (*Place army truck with
      half B*) : même aspect qu'au cratère, sangles et chaînes par-dessus, rien ne dépasse dans la piste ;
    - au site L de l'endroit I (rotation 180, celui des captures) : la moitié A n'a plus l'air d'une soucoupe entière ;
    - `console.txt` : lignes `[KnoxVisitor] saucer:` et `props:` (70 et 83 morceaux), aucune erreur de modèle ;
    - la nouvelle affiche dans la liste des mods (page du mod) et la nouvelle icône à côté du nom.

## 0.1.3 — 02/12/2026

**La guérite et le mirador**, version **A « Barrage de Louisville »** (choisie par le joueur le 02/12/2026 parmi trois :
A « Barrage de Louisville », B « Monté dans la nuit », C « Shelter et tour de chantier ») : une guérite préfabriquée
grise à toit vert à l'entrée du camp, à côté du couloir du convoi, jamais dedans ; en M et L, le mirador métallique du
barrage de Louisville recopié case par case (deux volées, cabine au 2e étage, toit au 3e), près de l'anneau du cratère.

**La zone « LA CHARGE »** du poste d'écoute ne fait plus naître ses zombies contre le camion (trouvé par la fusion de la
0.1.2 dans la branche du convoi, corrigé de la même façon que dans `v0.2/convoi`).

**Les textes de l'histoire** suivent l'histoire canonique validée par le joueur (relecture L3 du 01/12/2026, décisions
1A 2A 3A 4C 5A) : 5 occupants dans la soucoupe, le Cœur dans les objets saisis, un seul nom pour chaque chose en
français, le vouvoiement, la section « La série Knox Visitor » commune aux cinq mods. Ni l'avion ni le pilote : ils
arrivent avec la V2. Le carnet de bord des visiteurs ne se trouve plus que dans la caisse K-7.

### En jeu

- ⏳ 0.1.3 : **la guérite** : grise à toit vert, à côté du couloir, porte côté couloir ; on entre par l'encadrement, le
  toit se cache quand on est dedans ; la radio sur la table, la chaise, le casier ; la lampe au-dessus de la porte ;
  dans les 4 rotations (entrée au nord, à l'est, au sud, à l'ouest), les meubles restent dedans.
- ⏳ 0.1.3 : **le mirador** (M et L) : monter et descendre les deux volées à pied, et en cliquant pour y aller ; les
  zombies suivent dans l'escalier ; la coursive, la cabine et le toit se cachent quand on passe dessous ou derrière ;
  de la cabine, on voit par-dessus les clôtures, les tentes et les véhicules du camp.
- ⏳ 0.1.3 : posés **une seule fois** : quitter et revenir, quitter brutalement (fermer le jeu) et revenir ;
  `console.txt` : `building tower: 150 tiles, 6 steps` et `roof roofGuard: 6 tiles` une seule fois.
- ⏳ 0.1.3 : **à plusieurs** : un joueur connecté voit la guérite et le mirador se poser ; un joueur qui se connecte
  après la construction les voit en entier (étages, escaliers, toits).
- ⏳ 0.1.3 : le couloir du convoi et la porte de 7 cases restent libres (passer en véhicule) ; en L, le pick-up du parc
  a reculé d'une case.
- ⏳ 0.1.3 : au poste (L), les zombies de « LA CHARGE » ne sont plus collés au camion.
- ⏳ 0.1.3 : **les papiers** en français et en anglais : le rapport de la Zone Juliette (5 occupants, 3 sous garde,
  « une boule qui ronronne ») et la note de l'armée (points 4 et 5) tiennent dans la fenêtre d'imprimé ; le programme
  télé parle de la famille Maplewood ; la caisse s'appelle « Pièces à conviction K-7 », le carnet « Carnet de bord
  miniature » ; le nouveau conseil de l'écran de chargement.
- ⏳ 0.1.3 : le carnet de bord ne sort plus des laboratoires, même avec l'option « Papiers de l'histoire dans le
  butin » à 5 ; toujours un dans la caisse K-7.

À essayer : un **nouveau monde** en taille L (puis M, puis S : guérite seule), les points ⏳ ci-dessus et ceux de la
0.1.2 ; à plusieurs, un deuxième joueur qui se connecte après la construction du mirador.

### Ce qui change

**La guérite et le mirador** (nouveau `shared/KnoxVisitor/KV_SiteBuildings.lua`, étape 5c du plan, `P.stepBuildings`,
appelée avant `stepUnits` ; prototype de l'étude « bâtiments militaires » du 01/12/2026 porté sur le code de `main`) :
- les emplacements sont des données : clé `buildings` de chaque taille dans `KV_SiteLayouts.lua` (S : guérite
  u = 4..6, v = 9..10 ; M : guérite v = 14..15, mirador dans le carré u = 11..16, v = 3..8 ; L : guérite v = 21..22,
  mirador u = 13..18, v = 5..10) ; pour leur faire la place, le nid de sacs est de la porte est retiré (sacs, projecteur,
  caisse, déchet ; M : le carton, L : les pneus), le projecteur va contre le mur est de la guérite, et en L le pick-up du
  parc recule d'une case (v = 16 → 15) ;
- **la guérite** tourne avec le plan : intérieur 3 × 2 réservé, sol de carreaux gris sali ; murs en panneaux de remorque
  gris (`industry_trucks_01_0`-`_3`, fenêtres `_8`/`_9`, encadrement `_10`/`_11`), face intérieure ou extérieure choisie
  après la rotation, coin nord-ouest et pilier sud-est du monde, grilles sur les fenêtres du dehors, crasse sur les murs,
  lampe éteinte au-dessus de la porte ; porte côté couloir, sur la case la plus proche de la porte du camp ; table
  pliante et radio de l'armée, chaise, casier vide ; toit plat `roofs_03_55` sali, unité « roof » sur ses 6 cases ;
- **le mirador** est posé tel quel dans le repère du monde (son escalier monte toujours vers l'ouest, comme tous les
  miradors de la carte) ; seul son carré de 6 × 6 tourne ; au sol, sa dalle de tôle, ses pieds et leur socle (posés avec
  les cases) ; les marches et les niveaux 1 à 3 (150 tuiles, dont 59 sols et 6 marches) sont une unité « building »,
  triée par niveau, sols d'abord ; seules les vitres de Louisville deviennent des cadres sans vitre ;
- rien du plan n'est posé sur leurs cases (réserve `building`) ni sur un mur de la guérite (`B.bldEdges`) ;
- **correction du prototype** : ses meubles sortaient de la guérite quand l'entrée du site regarde l'est ou l'ouest
  (largeur et hauteur tournées lues dans le repère local) ; aux 5 endroits concernés (A, C, D, E, F), la table, la
  radio, la chaise et le casier sont maintenant dedans. Hors de cela, le plan est le même que celui du prototype, case
  par case, aux 9 endroits, dans les 3 tailles et les 4 rotations (contrôlé).

**Le serveur** (`KV_SiteServer.lua`) :
- `S.placeBuilding` pose le mirador une fois toutes les cases de son bloc construites : cases de l'étage créées comme
  pour le toit (`isValidSquare`, `createNewGridSquare(x, y, z, true)`, `EnsureSurroundNotNull`), sols par `addFloor` puis
  `transmitCompleteItemToClients` (sauf sur le plancher d'un joueur), marches et objets comme tout le site, case
  au-dessus de chaque marche créée, `RecalcAllWithNeighbours(true)` ;
- **jamais deux fois** : marque `KV_bld` sur chaque case du mirador (enregistrée avec sa case : le mirador peut
  couvrir deux morceaux de carte) ; après un arrêt brutal, seules les cases sans marque sont posées ; le toit de la
  guérite garde `KV_roof` ;
- **pas sur un monde d'avant la 0.1.3** : `S.processSquare` marque `KV_bsq` les cases construites avec la guérite ou
  le mirador ; leur toit et le mirador ne se posent que si toutes leurs cases l'ont (`S.builtWithBuildings`), jamais
  sur l'ancien nid de sacs ni sans pieds ; une case bloquée par un joueur : pas de mirador (journal) ;
- aucun nouveau paquet : un joueur qui arrive plus tard reçoit le morceau de carte avec tous ses niveaux.

**Un monde déjà commencé** (0.1.0 à 0.1.2) : les cases déjà construites ne sont jamais refaites. Si l'entrée ou la
place du mirador étaient déjà construites, rien n'est posé par-dessus ; sinon, la guérite et le mirador viennent avec
leurs cases.

**La zone « LA CHARGE »** (`KV_SitePost.lua`, règle C10, même valeur que `v0.2/convoi`, commit `d569695`) : u = -7 à 0
au lieu de -6 à -1. Toutes ses cases touchaient la place du convoi : ses 4 zombies naissaient contre le camion et la
moitié B en dernier recours (les 32 « zombies contre un véhicule » des 27 plans de la 0.1.2). Il n'y en a plus aucun.

**Les textes de l'histoire** (FR et EN ; corrections M1, M2, M3, M6, m1 à m5, m7 et G1 de la relecture L3, avec le
butin validé par le joueur) :
- **M1, le rapport de la Zone Juliette** : « Occupants : 5 », « 1 mort, 3 sous garde, 1 introuvable » ; les objets
  saisis : « pistolets, lames qui s'allument, une boule qui ronronne » (le Cœur) ; la ligne de Junior raccourcie :
  « Occupant manquant : « Junior » (badge trouvé dans l'herbe). Ne pas tirer. » (FR 810 octets, EN 688 ; 900 au plus) ;
- **M2, la note de l'armée** : point 4 « Pas assez de cellules en stock » (EN « Not enough cells in stock ») ; point 5
  « suivent le même plan » (EN « follow the same plan ») ; le point 1 ne change pas (FR 858 octets, EN 755) ;
- **M3, le résumé du mod** (`mod/workshop.txt`, `mod.info`, README) : la soucoupe tombe sur un poste de l'armée,
  « quelque part dans le comté de Knox » (3 endroits sur 9 sont des champs) ; « Le soir même, les morts se
  relèvent » ; l'armée « tente d'emporter l'épave. L'épave n'est jamais partie. » Les anciennes entrées du journal
  restent telles quelles. `docs/plan_0.1.md` : note « tombée, jamais abattue » ;
- **M6** : « LA FAMILLE MAPLEWOOD. Les Maplewood… » (EN « THE MAPLEWOODS ») à la place des Hollister, une vraie série de
  livres ;
- **m1** : l'infobulle du rapport parle du croquis « de l'endroit » (EN « the spot »), plus d'une clairière ;
  **m2** : la Lame est « une des lames des visiteurs » (EN « One of the visitors' blades ») ; **m3** : un seul nom en
  français : « Carnet de bord miniature » (objet, option de partie, README) et « Pièces à conviction K-7 » (titre de la
  caisse, infobulle du Rayon, option de partie) ; le reçu dit « rangé au casier à armes » ;
- **m4, le vouvoiement**, comme le jeu : « Posez-le, branchez-le et allumez-le » (infobulle du Cœur), « Prenez la lame en
  main » ;
- **m5** : le conseil de chargement n'est plus en double avec Knox Retro Ray Gun : « « Personne ne fait la guerre aux
  morts. » Rapport d'essai n° 14, 1962. » ;
- **m7** (Knox Visitor) : README, Knox Retro Ray Gun 0.4.0 est sortie ; noms longs « Knox … » ; commentaires de
  `KV_Blade.txt` (« métal patiné ») et de `KV_Lore.txt` (« sa femme ») ;
- **G1, la section « La série Knox Visitor »** du README et de `workshop.txt` : la phrase de la série et le tableau à 5
  lignes, mot pour mot ceux des quatre autres mods (copiés de Knox Parachute) ; Knox Visitor y reste le centre de la
  série (les vrais objets sont ici) ;
- **le multijoueur, dit clairement** (README, `workshop.txt`) : un seul crash pour tout le serveur, partagé par tous
  les joueurs (même endroit, même soucoupe, mêmes zombies, même caisse) ; chaque compte reçoit son Rayon et sa Lame ; un
  seul Cœur par monde.

**Le butin** (validé par le joueur) : le carnet des visiteurs (`KnoxVisitor.VisitorJournal`) ne se trouve plus que dans
la caisse K-7 ; la ligne `{ 0.1, "TestingLab" }` des laboratoires est retirée de `KV_LoreLoot.lua` (10 listes de butin
du jeu au lieu de 11). Les cartes « Où le trouver » du README sont refaites sans les laboratoires.

**Images** : nouvelle `docs/images/zone_batiments.png` (l'entrée avec la guérite et le mirador, puis la guérite, le
mirador et le joueur dans la cabine au zoom 100 %) ; `zone_camp.png`, `zone_entree.png` et les plans S, M et L refaits.
Les outils de `docs/outils/zone/` dessinent maintenant les niveaux 1 à 3, niveau par niveau (`zone_dump.lua` sort les
morceaux du mirador) ; les plans montrent la guérite et le mirador (`docs/outils/readme/`).

### Bancs d'essai (hors jeu, Lua 5.5)

| Banc | Résultat |
|---|---|
| `test_site` | 38 cas ✅ (36 avant), 231 mutations tuées sur 231 ✅ (21 nouvelles : 20 pour la guérite et le mirador, 1 pour « LA CHARGE ») |
| `test_lore` | 1 992 vérifications ✅ (le carnet n'a plus d'entrée de butin), 11 mutations tuées sur 11 ✅ (1 nouvelle : le carnet encore dans les laboratoires) |
| `test_effect` | 9 cas ✅ |
| `test_blade` | 11 cas ✅ |
| `test_saucer` | 18 cas ✅ |
| `test_core` | 16 cas ✅ |
| `kahlua_limits.py mod` | 29 fichiers (+ `KV_SiteBuildings.lua`), 128 locales au plus, aucune au-dessus de 200 ✅ |

Nouveaux contrôles de `test_site` (§ 4.5 et § 5.5 de l'étude) :
- **cas « bâtiments, le plan »**, sur 39 plans (9 endroits × S, M, L, et les 4 rotations de chaque taille), chacun
  comparé au même plan sans bâtiments : aucune case ni objet de la guérite ou du mirador dans le couloir du convoi ;
  aucune case réservée ni objet qui prend la case dans la porte de 7 cases ; tout dans le cordon ; ni sur le sol du
  cratère (terre, argile, brûlé), de l'aire ou de la glissade, ni sur une autre réserve ; aucun objet du plan perdu
  (seul le décor du cratère cède sa place), aucun bord changé, tous les zombies ; guérite : intérieur 3 × 2 à sa place
  du repère local, dix segments fermés en panneaux gris, une porte côté couloir sur la case la plus proche de l'entrée
  et la case devant libre (seulement la lampe au-dessus), trois fenêtres grillagées dehors seulement, crasse, pilier au
  sud-est du monde, table, radio sur la table, chaise et casier dedans ; toit : unité « roof » sur les 6 cases de
  l'intérieur seulement, z = 1, tuile de sol ; mirador (M, L ; pas en S) : bloc de 5 × 6 réservé, morceaux dans le bloc,
  triés par niveau (sols d'abord), deux volées de 3 marches (types `stairsBW`/`MW`/`TW` lus dans les tuiles du jeu),
  chaque marche du haut avec son palier, chaque pied libre (au sol) ou sur un sol (à l'étage), niveaux 0 à 3, toit de
  25 cases sur la cabine seulement, près du cratère ; toutes les tuiles connues du jeu ; plan identique d'une
  construction à l'autre ; aucun bord du plan posé sur un mur de la guérite ni dans la guérite (deux murets ajoutés pour
  l'essai) ;
- **cas « bâtiments, le serveur »** : rien du mirador avant que tout son bloc soit construit ; puis chaque morceau une
  fois sur sa case et à son niveau, sols en premier objet, case au-dessus de chaque marche, marques `KV_bld` et
  `KV_bsq` ; arrêt brutal avec le ModData global perdu : rien en double ; arrêt brutal qui perd la moitié ouest du
  mirador (son morceau de carte revient d'avant la pose) : cette moitié est reposée, l'autre pas en double ; une case
  du bloc bloquée par un joueur : ni marche ni étage ; un monde d'avant la 0.1.3 : ni toit de guérite ni mirador, le
  toit de la baraque posé ;
- **intégration** (site L entier en solo, dans l'ordre inverse des fichiers, et sur un serveur avec 2 joueurs) : la
  guérite, son toit et le mirador entier (150 morceaux sur 4 niveaux) chez le serveur, chez les 2 joueurs connectés et
  chez un joueur arrivé après la construction ; les joueurs ne posent rien eux-mêmes ;
- **C10** : aucun zombie contre un véhicule, le camion ou la soucoupe sur les 27 plans ; zone « LA CHARGE » de u = -7
  à 0 ;
- cas existants adaptés : les meubles et les pieds sont permis sur les cases réservées aux bâtiments ; une grille ou une
  crasse sur un mur de la guérite (`over`) ne compte pas comme un bord en double ; 3 casiers fouillés (2 au poste, 1
  dans la guérite) ; une radio de plus sur sa table (la guérite) ; le carré du mirador ne compte pas dans la forme du
  cratère ; le toit de la baraque est cherché par sa tuile (deux unités « roof » maintenant).

Textes : les papiers FR et EN passés aux règles de `test_lore` et de l'outil `verifie_textes.py` de la relecture (4 à 10
lignes, 900 octets au plus, pas de `< > ^ % {`, phrases protégées, mots interdits, aucun avion, pilote ni « abattu ») :
rapport FR 810 octets, EN 688 ; note FR 858, EN 755 ; programme télé FR 720, EN 605 ; conseils de chargement 73 et 65
octets. JSON lus ; mêmes clés en FR et en EN dans les 7 fichiers.

## 0.1.2 — 01/12/2026

**La zone du crash refaite** : le cratère, l'aire pour hélicoptère et la baraque radio, d'après les captures du site de
la 0.1.1 prises par le joueur le 01/12/2026. Pour chacun, trois versions faites avec les tuiles du jeu ; le joueur a
choisi : cratère **B « Terre retournée »**, aire **C « Plaques d'atterrissage »**, baraque **B « Panneaux militaires
olive »** avec un toit plat.

**La finition du camp** : 14 corrections des défauts vus dans les vidéos du joueur du 01/12/2026, et le cordon et
l'entrée en version **B « Grillage de Louisville »** (choisie par le joueur parmi trois), d'après le camp de l'armée du
barrage de la Dixie Highway, à l'entrée sud de Louisville. Avec **la demande du joueur**, qui passe avant l'étude :
« Attention à bien laisser l'espace dans l'entrée de la zone, pour vraiment faire croire que le camion a pu charger la
moitié de l'OVNI. » L'entrée est une porte de chantier grande ouverte, et un couloir libre en ornières va de la piste
jusqu'au cratère.

### En jeu

- ✅ 0.1.1 : le mod se charge et le site se construit (solo, taille L, endroit I, captures du joueur).
- ❌ 0.1.1 : **l'aire pour hélicoptère** était un carré net de 7 × 7 cases de gravier blanc (`blends_street_01_48`,
  le sol le plus clair du jeu après le sable : 1,66 fois plus clair que l'herbe), sans bord ni usure.
- ❌ 0.1.1 : **le cratère** était une dalle de brûlé uni (chaque case de cendre couverte par les 4 moitiés de brûlé),
  avec des **dents noires** sur l'herbe (morceaux de brûlé tournés vers de la terre orange non brûlée, sur les 29 cases
  du bord), des bords durs en escalier, un disque, un anneau et une bande droite ; la glissade près du poste aussi
  (sol brûlé plein).
- ❌ 0.1.1 : **la baraque radio** était faite de parois blanches de remorque (`industry_trucks_01_4/5/6`), **sans
  toit**.
- ⏳ 0.1.2 : le cratère « terre retournée » (forme irrégulière, mottes d'argile, bourrelet, petit cœur brûlé, plus de
  dents noires) ; la glissade et le dortoir avec les mêmes bords.
- ⏳ 0.1.2 : l'aire « plaques d'atterrissage » : la grille rouillée **accrochée** sur la terre s'affiche-t-elle (en
  solo, puis à plusieurs) ? Si non, l'anneau de terre reste.
- ⏳ 0.1.2 : la baraque en panneaux olive, son pilier au coin sud-est, et son **toit** : visible du dehors, caché quand
  on entre (et aussi quand on passe juste derrière la baraque, au nord-ouest), posé une seule fois (quitter et revenir,
  quitter brutalement et revenir), vu par un joueur qui se connecte après coup.
- ❌ 0.1.1 (vidéos du joueur, 01/12/2026, solo, taille L, endroit I) : **le camp**. Le barbelé du cordon est couché sur
  l'herbe, sans poteau, coupé en tirets (des trous voulus par l'étude), sans coin ni bout ; des projecteurs sont plantés
  dans le fil ; les sacs de sable font des tas en escalier ; des panneaux blancs flottent en l'air ; des blocs de béton
  isolés, un contre le pare-chocs du camion ; des cônes seuls ; trois WC nus dans l'herbe, la radio par terre à côté
  d'une longue table blanche ; un comptoir inox et un évier dehors ; quatre tentes au cordeau ; le barbelé passe sous la
  tente jaune ; **un zombie coincé dans la portière d'un pick-up** ; le camion du poste dans les hautes herbes ;
  l'anneau autour du cratère sans porte ni panneau ; une entrée sans forme.
- ⏳ 0.1.2 : **la porte grande ouverte et le couloir** : entrer avec un véhicule par la piste, passer la porte (7 cases)
  et rouler jusqu'au bord du cratère sans rien toucher ; en L, passer aussi la porte du barbelé autour du cratère ; les
  ornières se voient de la piste au cratère. Avec la 0.2.0 (convoi conduisible), refaire le trajet avec le tracteur et
  sa remorque.
- ⏳ 0.1.2 : **le cordon** : le grillage de chantier ne se traverse pas et ne s'escalade pas (on entre par la porte, les
  zombies aussi) ; on enjambe les murets de sacs ; on contourne les gabions ; le barbelé sur piquets autour du cratère
  s'enjambe ; les poteaux sont aux bouts et aux coins ; les battants rabattus se lisent comme une porte ouverte.
- ⏳ 0.1.2 : les panneaux accrochés au grillage (pas en l'air) et lisibles du dehors ; les cabines de WC (on entre par
  l'encadrement, le WC s'utilise) ; la radio sur sa table (camp et baraque) ; le coin repas en tables et chaises
  pliantes ; le désordre contre les tentes et les véhicules ; aucun zombie dans un véhicule.
- ⏳ 0.1.2 : sur une case, les bords d'abord, puis les objets, puis les panneaux (par exemple un gabion contre le
  grillage) : rien ne s'affiche à travers.

À essayer : un **nouveau monde** (taille L, l'endroit vient de la graine ; le debug peut téléporter), puis les étapes
9, 10 et 13 de « À essayer en jeu » de la 0.1.0 ci-dessous, et les points ⏳ ci-dessus. À plusieurs : les étapes 28 à
33, plus un joueur qui se connecte après la construction du poste.

### Ce qui change

**Le cratère « terre retournée »** (`KV_SitePlan.lua`, étapes `stepCraterField`, `stepCraterFloors`,
`stepCraterDecor` ; en-tête § 3a) :
- les listes de cases `ash`, `scorch`, `fringe` et `berm` du cratère sont retirées de `KV_SiteLayouts.lua` ; chaque
  taille a ses réglages `crater = { core, edge, flen, seed }` (S 4,2 / 6,0 / 15 / 1,3 ; M 5,0 / 7,2 / 21 / 2,1 ;
  L 5,6 / 7,8 / 27 / 3,7) ;
- la forme : un champ de distance (ovale étiré vers l'avant, bord ondulé ; sillon dont l'axe ondule, qui s'amincit,
  au bout arrondi) plus un bruit de valeur **fixe** (grille de `KnoxVisitor.hash` lissée, deux échelles), calculés dans
  le repère du plan : la même forme à chaque chargement, sur le serveur comme chez chaque joueur, tournée avec le site ;
  pas de `math.random` ;
- quatre matières : herbe d'origine (halo), argile (bourrelet projeté surtout devant, plaques), terre retournée, brûlé
  (petit cœur, presque tout sous la soucoupe, et le début du sillon). Une case dont les 4 voisines ont une même autre
  matière la prend (2 passes) : aucune case isolée ;
- les bords suivent la règle des chemins de la carte (demi-case pour deux côtés qui se suivent, bande pour un côté, de
  la bonne matière) ; **jamais un morceau de brûlé tourné vers une case non brûlée** ; mottes d'argile à bord
  irrégulier (`blends_natural_01_120` à `_127`) sur l'herbe au bord du bourrelet et sur un tiers de la terre ; taches
  de suie ; cailloux, branches et herbe sèche (`d_generic_1_*`) seulement sur les cases libres ;
- le portage Lua du prototype de l'étude (`crater_gen.py`) donne exactement le même sol sur les 597 cases du cratère du
  site L à l'endroit I (contrôlé case par case).

**La glissade de la moitié B et le dortoir brûlé** (sorte `skid`, poste du site L) : terre et brûlé plein, comme le
cœur du cratère, et leurs cases voisines reçoivent le brûlé tourné vers eux (en 0.1.1 : sol brûlé plein, sans bord).

**L'aire « plaques d'atterrissage »** (M et L) : terre ; sur les 5 × 5 cases du milieu, la grille d'acier rouillée
`industry_01_38` accrochée sur la terre ; l'anneau du bord en terre, avec les moitiés d'herbe aux coins (coupés en
biais) et des bandes ; taches de boue (`overlay_grime_floor_01_27`, `32`, `33`, `40`-`42`, `44`) et d'huile au milieu.

**La baraque « panneaux militaires olive »** (`P.EDGES.wall_canvas`, `KV_SitePost.lua` : `walls = "canvas"`,
`roof = "industry_trucks_01_38"`) :
- murs `location_military_tent_01_0` (W), `_1` (N), `_2` (coin), fenêtre `_9`/`_8`, porte `_11`/`_10` ;
- le pilier `_3` (`WallSE`) ferme le coin sud-est, calculé dans le repère du monde après rotation (étape `stepHuts`) ;
- **toit plat** : la tuile de sol `industry_trucks_01_38` posée à z = 1 sur les 25 cases intérieures, salie de suie
  (dégradés `overlay_grime_floor_01_0/1/8/9` vers l'extérieur, petites taches). C'est une unité « roof » du plan :
  le serveur la pose une fois toutes les cases de la baraque construites (`S.placeRoof`), comme il pose un étage dans
  le jeu vanilla (`createNewGridSquare`, `EnsureSurroundNotNull`, `addFloor`, `transmitCompleteItemToClients`,
  `RecalcAllWithNeighbours`). Jamais deux fois : marque `KV_roof` sur la case du dessous ; le plancher d'un joueur à
  l'étage reste. Le jeu B42 cache ce toit quand on entre (structure « orpheline » : `FBORenderCutaways`).

**Le serveur** : `setFloor` lit l'herbe en décalages (`f.grass` : +1..+4, +8..+15 dans le bloc d'herbe du sol
d'origine) au lieu de côtés.

**Un monde déjà commencé en 0.1.1** : les cases déjà construites ne sont jamais refaites (marque `KV_sq`). Un site à
moitié construit avec l'ancien plan **mélange les deux styles** (ancien et nouveau sol, parois blanches si la baraque
était déjà construite). Le toit se pose quand même, une fois, au-dessus de la baraque. Rien de spécial n'est fait pour
ces mondes : un nouveau monde a tout en 0.1.2.

**La finition du camp** (`KV_SitePlan.lua` : `P.EDGES`, `P.SIGNS`, `P.HESCO`, `P.DECOR`, `P.CRATES`, `P.BARRELS`,
étapes `stepObjects`, `stepEdges`, zombies ; `KV_SiteLayouts.lua` : `walls`, `signs`, `corridor` ; `KV_SitePost.lua`) :
- **C1 poteaux, coins et bouts** : chaque famille de bord a sa tuile avec poteau, son coin et son poteau seul ; règle
  des points (un bout de ligne ou un coin reçoit un poteau ; le poteau seul va sur la case du point, jamais sur une case
  occupée) ; barbelé sur piquets de la carte : poteau toutes les 3 cases (`fencing_01_16` à `_19`) ; montants du
  grillage du poste (`fencing_01_61`).
- **C2 plus de trous au hasard** : le cordon est complet, sauf la porte.
- **C3 sacs de sable = tuiles de bord** (`carpentry_02_13` N, `_12` W, `_14` coin) : murets et nids ; plus de sacs
  posés comme des objets tournés.
- **C4 panneaux accrochés** à un bord, tuile selon le côté **après rotation** (`Facing S` sur un bord N, `Facing E`
  sur un bord W) ; un panneau sans bord n'est pas posé ; une pancarte de 2 cases se lit toujours dans le bon sens.
- **C5 projecteurs** jamais sur une rangée de clôture (celui du poste descend en (25, 45)).
- **C6 gabions** (`fencing_01_96`, `_97`, `_100`) au lieu des blocs de béton ; le barrage du bout de la piste du poste :
  3 gabions et 2 fûts, rien devant le pare-chocs du camion.
- **C7 petits cônes** seulement le long de la piste, dehors, de part et d'autre ; fûts de balisage ailleurs.
- **C8 deux cabines de WC bleues** (L) ; la **radio sur sa table** (camp et baraque : `onTable`).
- **C9 coin repas** en tables et chaises pliantes, un petit groupe électrogène, un carton, un sac poubelle ; plus de
  comptoir, d'évier ni de tables de pique-nique.
- **C10 pas de zombie contre un véhicule**, le camion ou la soucoupe (8 cases voisines), sauf si toute sa zone y touche :
  32 zombies sur 2 700 aux 27 plans.
- **C11 le camion du poste** : 2 colonnes de plus nettoyées à l'ouest (`clear[2]` : u = -8).
- **C12 une clôture ne passe jamais sous un grand objet** (tente) : le bord est retiré, la tente bouche le trou.
- **C13 usure** : caisses grises usées et vertes (4 tuiles), fûts surtout vert foncé.
- **C14 désordre accroché** : déchets, cartons, sacs, palettes, pneus contre les tentes, les caisses et les véhicules,
  jamais sur une clôture ; les quatre tentes du nord de L en quinconce.

**Le cordon B « Grillage de Louisville »** : grillage de chantier à concertina (`fencing_01_88` à `_92`, `CantClimb`)
tout autour ; sur la face de l'entrée, un muret de sacs une rangée derrière, avec un gabion au bout et toutes les 3
cases ; deux nids de sacs adossés au muret (projecteur, caisse, déchet) ; un gabion à chaque coin ; panneaux
« Restricted Area » sur les quatre faces ; en L, un anneau de barbelé sur piquets autour du cratère, avec ses panneaux.

**La demande du joueur : la porte et le couloir** :
- la porte du cordon fait **7 cases** (u = -3 à 3), **grande ouverte**, dans l'axe de la piste ; ses battants (3
  panneaux de grillage de chaque côté) sont **rabattus le long de la clôture, dehors**, un gabion au bout ; panneaux
  « Warning » et « U.S. Army Property » sur les battants ;
- un **couloir libre de 5 cases** (u = -2 à 2) de la piste au bord du cratère (S : v = 8 à 14 ; M : 10 à 19 ; L : 11 à
  26), sans tente, caisse, projecteur, objet, clôture ni véhicule ; ses abords (2 cases de chaque côté) nettoyés ; en
  S et M, 7 cases sont libres ; en L, 5 (les piquets de la porte de l'anneau sont aux bords de ses 7 cases) ;
- des **ornières** sur le couloir (`layout.corridor`, sorte de sol `ruts`) : la terre de la piste, de la boue une case
  sur cinq, des bords irréguliers (une case sur trois à côté, une sur dix plus loin), la même trace dans les 4 rotations ;
- en L, l'anneau du cratère s'ouvre sur 7 cases, dans l'axe du couloir ;
- pour libérer le couloir et ses abords : S, la camionnette passe de u = -3 à u = 10 (v = 4) et le pick-up de u = 3 à
  5 ; M, la camionnette brûlée de u = 4 à 5 ; L, les fûts du chemin du cratère vont de part et d'autre de la porte de
  l'anneau ;
- le convoi (camion et moitié B) ne change pas : il est garé dehors, au bord de la piste, du côté opposé au poste ; la
  piste arrive au bout du couloir, dans son axe, aux 9 endroits.

**Le serveur** : sur une case, il pose les bords d'abord, puis les objets, puis les panneaux (l'ordre des tuiles de la
carte : grillage puis gabion à Louisville, 12504,4238). Rien d'autre ne change : pas de nouvel appel du jeu.

**Options** : l'infobulle de la taille du site (FR, EN) décrit le nouveau camp (aire pour hélicoptère, barbelé autour du
cratère, coin repas).

**Images** : `docs/images/zone_cratere.png`, `zone_aire.png`, `zone_baraque.png`, tirées du vrai plan du mod
(`docs/outils/zone/zone_apercus.py`) ; nouvelles `zone_entree.png` (la porte et le couloir) et `zone_camp.png` (tout le
camp), avec les véhicules en volumes simples (`docs/outils/zone/zone_camp.py`, repris des outils de l'étude) ; plans S,
M et L refaits (nouvelle légende des sols, grillage, murets, panneaux, ornières).

### Bancs d'essai (hors jeu, Lua 5.5)

| Banc | Résultat |
|---|---|
| `test_site` | 36 cas ✅ (30 avant), 210 mutations tuées sur 210 ✅ (35 nouvelles pour la zone, 37 pour la finition) |
| `test_lore` | 1 998 vérifications ✅ |
| `test_effect` | 9 cas ✅ |
| `test_blade` | 11 cas ✅ |
| `test_saucer` | 18 cas ✅ |
| `test_core` | 16 cas ✅ |
| `kahlua_limits.py mod` | 28 fichiers, 128 locales au plus (`stepEdges` et `stepObjects` grossissent), aucune au-dessus de 180 ✅ |

Nouveaux contrôles de `test_site` : forme du cratère identique aux 9 endroits et dans les 4 rotations (repère du plan),
plus grande de S à L, le même plan refait et sur une autre machine ; aucun morceau de brûlé tourné vers une case non
brûlée (côtés lus dans les propriétés `FloorAttachment` des tuiles du jeu) ; aucune case isolée ; brûlé = terre + brûlé
plein ; objets du cratère jamais sur une case réservée ; glissade et voisines ; aire 7 × 7 avec la grille au milieu et
les coins en biais ; baraque (19 murs, fenêtre, porte, pilier au coin sud-est du monde, 9 endroits, miroir à A) ;
toit : posé à z = 1 sur les 25 cases intérieures, après la baraque et pas avant, une seule fois (rechargement, arrêt
brutal avec le ModData global perdu, tuile démontée qui ne revient pas), plancher d'un joueur gardé, vu par les joueurs
connectés et par un joueur arrivé après la construction. Le jeu simulé sait maintenant créer une case à l'étage
(`createNewGridSquare`, `EnsureSurroundNotNull`, `addFloor`) et envoie les sprites accrochés avec l'objet.

Contrôles de la finition et de la demande du joueur (cas « finition du camp », sur les 27 plans avec le poste en L,
L en miroir et non, camion en accessoire et en véhicules, et les 4 rotations de chaque taille) :
- **le couloir** : aucune case encombrée (objet, bord, poteau, panneau, décor, réserve, véhicule) de la piste au
  cratère sur 5 cases ; aucune clôture en travers, le long ni aux deux bouts ; tout en ornières ; ornières à bord
  irrégulier, la même trace partout ; abords nettoyés ; la piste dégagée devant la porte (pas de chicane) ; la piste du
  monde arrive au bout du couloir, dans son axe ; largeur libre mesurée : 7 cases en S et M, 5 en L ;
- **la porte** : un seul trou dans le cordon, symétrique autour de l'axe de la piste, 7 cases ; les 6 panneaux des
  battants rabattus dehors ; en L, la porte de l'anneau du cratère dans l'axe et aussi large que le couloir ;
- **C1** : chaque bout et chaque coin d'une famille à poteaux a son poteau (806 points ; 17 sur une case occupée par une
  tente, qui bouche la ligne), coin `fencing_01_92` des grillages, barbelé jamais plus de 2 cases sans poteau ;
  propriétés des tuiles du jeu : une tuile de bord N n'a aucune propriété W (`WallW`, `HoppableW`…), un coin a les
  deux, un poteau seul aucune ; **C2** : cordon complet hors de la porte ; **C3** : aucun sac de sable posé en objet ;
  **C4** : chaque panneau sur un bord de son côté, `Facing` et `MoveType = WallObject` lus dans les tuiles du jeu,
  pancartes de 2 cases dans le bon sens, tous les panneaux des données posés, un panneau sans clôture refusé ;
  **C5** : aucun projecteur, fût, cône, tente, table ou chaise sur une case de clôture ; **C6** : aucun bloc de béton ;
  **C7** : petits cônes seulement le long de la piste, dehors ; **C8** : 2 cabines de WC (8 bords), WC tourné vers
  la porte, radios sur leur table ; **C9** : ni comptoir, ni évier, ni pique-nique, ni longue table blanche dans le
  camp ; **C10** : aucun zombie contre un véhicule, le camion ou la soucoupe, sauf si toute sa zone y touche (32 sur
  2 700), et tous les zombies posés : une zone dont toutes les cases touchent un véhicule garde ses zombies ; **C11** : 2 colonnes de plus nettoyées à l'ouest du camion ; **C12** : aucune
  clôture sous une tente ni sur la place d'un véhicule, aucun poteau seul sur une case occupée ; **C13** : caisses
  grises et vertes, fûts surtout vert foncé ; **C14** : chaque objet de désordre à 2 cases au plus d'une structure,
  jamais sur une clôture ; tentes du nord en quinconce ;
- **le serveur** : sur chaque case du site L entier construit (solo, serveur et 2 joueurs), les bords sont posés avant
  les objets, et les objets avant les panneaux.

## 0.1.1 — 01/12/2026

**Correction : le mod ne se chargeait pas en mode debug.** Premier lancement de la 0.1.0 par le joueur, le 01/12/2026
(solo, `-debug`, avec Retro Ray Gun, Ray Saber, Ray Generator, Dragon Bloodline et Knox Parachute) : le jeu signalait
une erreur à chaque chargement des mods.

- ❌ 0.1.0 : `console.txt` : `Error found in LUA file: …/KV_SitePlan.lua`,
  `java.lang.ArrayIndexOutOfBoundsException: Index 200 out of bounds for length 200 at LexState.new_localvar`.
  Le fichier du plan du site n'était pas chargé, donc le site du crash ne pouvait pas se construire.
- **Cause**, lue dans le code du jeu (`projectzomboid.jar`, `org.luaj.kahluafork.compiler`, avec `dev/jdis.py`) : en
  mode debug, Kahlua note la ligne de chaque variable locale dans `FuncState.actvarline`, un tableau de 200 cases
  indexé par le numéro de la locale dans la fonction (`registerlocalvar`). Ce numéro compte **toutes** les locales
  déclarées dans la fonction, boucles comprises (`for i` = 4, `for k, v in` = 3 + 2), et pas seulement celles
  actives en même temps. `P.build` en déclarait 496 d'un seul bloc ; la 201e (`fdx`, ligne 545) faisait planter.
  Le vrai Lua n'a pas ce défaut : les bancs (Lua 5.5) ne pouvaient pas le voir.
- **Correction** : `P.build` est découpée en étapes, une fonction par étape (sols, fondus, soucoupe, convoi,
  véhicules et K-7, objets, bords, zombies, zombies du poste), qui partagent l'état du plan. Le texte de chaque étape
  ne change pas. La plus grosse fonction déclare maintenant 82 locales. Le fichier lit les mêmes variables globales
  qu'avant (contrôlé avec `luac -l`).
- **Nouveau contrôle** `dev/kahlua_limits.py` : il compte les locales de chaque fonction comme Kahlua (avec
  `luac` 5.5) et signale celles qui dépassent 200. Son compte tombe pile sur l'erreur du jeu (la 201e locale est
  bien `fdx`, ligne 545, dans un `if` lui-même dans un `if`, comme la pile d'appels du journal). Tous les mods de la
  série ont été contrôlés : aucun autre fichier ne dépasse (99 au plus, Dragon Bloodline).
- Les autres lignes rouges du même journal viennent du jeu lui-même (polices `mainfont_0.png`, icône
  `Build_AnvilStone`, son `CorpseDrop`, `require` de fichiers vanilla) : elles étaient là avant les mods.

### Bancs d'essai (hors jeu, Lua 5.5)

| Banc | Résultat |
|---|---|
| `test_site` | 30 cas ✅, 138 mutations tuées sur 138 ✅ |
| `test_lore` | 1 998 vérifications ✅ |
| `test_effect` | 9 cas ✅ |
| `test_blade` | 11 cas ✅ |
| `test_saucer` | 18 cas ✅ |
| `test_core` | 16 cas ✅ |
| `kahlua_limits.py mod` | 28 fichiers, 82 locales au plus ✅ |

### En jeu

- ❌ 0.1.0 : chargement en mode debug (erreur ci-dessus).
- ✅ 0.1.1 (01/12/2026) : le mod se charge et le site L se construit à l'endroit I (captures du joueur).
- ❌ 0.1.1 (01/12/2026) : l'aire, le cratère et la baraque radio (voir la 0.1.2, qui les refait).
- ⏳ 0.1.1 : le reste de la liste « À essayer en jeu » de la 0.1.0 ci-dessous.

## 0.1.0 — 30/11/2026 (pas encore essayée en jeu)

Première version de Knox Visitor. Elle réunit le travail de quatre lots, faits en parallèle puis fusionnés dans la
branche `v0.1/integration` : le **port** (site du crash, papiers, Rayon du Visiteur, poste de l'armée), la **lame**
(la Lame du Visiteur), la **soucoupe** (la soucoupe cassée et le camion en 3D) et le **cœur** (le Cœur du Visiteur).

Le mod marche **seul**, en solo comme en multijoueur. Le pistolet rouge reste dans Retro Ray Gun et le sabre copié dans
Ray Saber : ce sont les copies humaines des objets du Visiteur.

### Ce que contient le mod

**L'histoire.** Le 4 juillet 1993 au soir, le jour où l'épidémie commence, une soucoupe tombe sur un poste de l'armée
dans les bois du comté de Knox et se casse en deux. L'armée boucle la « Zone Juliette » et parle d'une pluie de
météores. Elle était en train d'emporter l'épave quand les morts se sont relevés.

**Le site du crash** (un par monde) :
- choisi une fois parmi 9 endroits des bois et des champs du comté de Knox, à partir de la graine du monde : le même
  endroit à chaque chargement de ce monde, même après un arrêt brutal ;
- trois tailles au choix (option de partie) : S « le cordon » (27 × 27 cases), M « le camp de crise » (37 × 37),
  L « le camp de campagne » (51 × 51, par défaut) ;
- un camp de l'armée abandonné : barbelés, tentes, caisses, projecteurs, camions de l'armée **sans clé**, sol brûlé
  (sans damier), une tente médicale avec un peu de matériel de soins, une piste de terre de 3 cases jusqu'à la route
  la plus proche ;
- beaucoup de zombies : S 40, M 80, L 120 par défaut (jusqu'à 300), surtout des soldats en casque et gilet
  pare-balles ;
- construit petit à petit, au fur et à mesure que le jeu charge la carte autour ; **chaque case une seule fois**, même
  après un arrêt brutal.

**La soucoupe cassée en 3D.** Au cratère : la grande moitié au dôme fendu, sous une bâche de l'armée, et les débris.
Chaque morceau est un objet du monde avec son modèle 3D, posé case par case ; on ne passe pas à travers la coque ; la
masse ne la casse pas.

**Tous les visuels dans l'esprit graphique du jeu** (couleurs sourdes, métal usé, rien qui brille sauf une vraie
lumière) : la soucoupe, repeinte en version « Sous la bâche » (choix du joueur parmi plusieurs versions), le camion de
l'armée, le Rayon « la Goutte » et sa charge, la Lame (poignée de métal patiné), le Cœur « l'Orbe » et les six
papiers.

**Le poste d'écoute de l'armée** (site L seulement), à côté du cratère : grillage haut et portail, salle radio en
tôle, paraboles, tentes, dortoir brûlé, parc à véhicules, caisse J-07 avec une note de l'armée, et 60 zombies de plus
(option). Au bord de la piste, devant le poste, **le camion remorque** de l'armée, en 3D, avec **l'autre moitié de la
soucoupe** sanglée sur le plateau. Il est garé sur le bas-côté : la piste reste libre sur 3 cases, une voiture passe.

**La caisse « pièce à conviction K-7 »**, au site. Quand un joueur arrive à 3 cases d'elle, il trouve (en solo, dans la
caisse ; en multijoueur, le Rayon et la Lame vont directement dans son inventaire, avec le message « Vous trouvez … dans
la caisse K-7 », et le Cœur reste dans la caisse) :
- **le Rayon du Visiteur** : un tir qui porte tue le zombie et laisse un squelette (parfois une désintégration) ;
  6 charges qui reviennent seules (une toutes les 20 minutes de jeu, option) ; ni cellule, ni usure ; l'infobulle
  montre les charges et les minutes avant la prochaine ;
- **la Lame du Visiteur** : une poignée de métal patiné qui s'allume en lame, avec lumière et bourdonnement discret ;
  un coup allumé tue un zombie (option) ; la charge baisse quand elle est allumée et revient seule quand elle est
  éteinte, même dans un sac ; ni cellule, ni usure ; l'infobulle montre la charge ; touche réglable dans Options > Mods ;
- **le Cœur du Visiteur** : un orbe d'énergie à poser chez soi et à brancher comme un générateur ; énergie sans fin,
  sans essence, sans fumée, presque silencieux ; il revient après un incendie (après avoir explosé comme un
  générateur plein : voir « Limites connues ») ; la masse ne le casse pas.

Un Rayon et une Lame **par compte** en multijoueur (un de chaque par monde en solo) ; un seul Cœur **par monde** : en
multijoueur, le premier joueur qui le prend dans la caisse le garde (c'est voulu).
Avec Retro Ray Gun, Ray Saber ou Ray Generator actif, la caisse donne aussi quelques cellules pour leur objet.

**Six papiers à lire** racontent l'histoire : un programme télé de 1954, un reçu de prêteur sur gages, une note de
l'armée, le rapport de la Zone Juliette, un carnet minuscule, un badge. Lire le rapport marque le site sur la carte du
monde. Ils se trouvent dans le butin du comté (option) et au site.

**Options de partie** (page « Knox Visitor ») : site oui / non, taille du site, zombies du site, zombies du poste,
recharge du Rayon, chance de désintégration, papiers dans le butin, un coup de Lame tue, durée allumée et recharge de
la Lame, énergie sans fin du Cœur.

**Menu de debug** : un seul menu « [KV debug] » au clic droit sur le sol, en mode `-debug` ou pour un administrateur,
avec les sous-menus « Saucer » (poser la soucoupe, le cratère, une moitié, le camion, tout enlever) et
« Visitor's Core » (un Cœur dans l'inventaire, entretien immédiat). Le serveur vérifie les droits : en multijoueur, il
faut être administrateur, même si le serveur tourne en `-debug` ; en solo, le mode `-debug` suffit.

Textes en français et en anglais.

### Ce qui a été réglé en réunissant les lots

- **Fusion** : les fichiers communs (traductions FR/EN, `sandbox-options.txt`) gardent les blocs de chaque lot, celui
  du port d'abord (il porte le titre de la page d'options), puis la lame, puis le cœur. Mêmes clés en FR et en EN,
  aucune clé ni option en double.
- **Cellules des mods amis** : les vrais noms sont `RetroRayGun.EnergyCell`, `PlasmaSaber.SaberCell` (Ray Saber garde
  son module) et `RayGenerator.RayCell`. Rien n'est donné si l'objet n'existe pas.
- **Le camion du poste** : il est posé par son pare-chocs avant sur la case prévue par le plan du poste, dans le bon
  sens (rotation 0 du camion = avant vers le sud), et **case par case** avec le reste du site.
- **Le cratère** : seulement la moitié A et les débris ; la moitié B est sur le camion.
- **Infobulles** : celle du Rayon et celle de la Lame s'enchaînent ; chaque arme a ses lignes une seule fois, et rien
  n'est enveloppé deux fois quand un fichier est rechargé (debug).
- **Menus de debug** : un seul menu « [KV debug] » au lieu d'un par lot.
- **Ordre de chargement** : aucun fichier n'a besoin d'un autre au chargement (vérifié aussi dans l'ordre inverse).
- La tuile `appliances_misc_01_1` est laissée au générateur de Ray Generator : Knox Visitor ne s'en sert jamais.

### Corrigé après la revue de code (01/12/2026)

Une revue faite avec des yeux neufs a trouvé 3 problèmes importants et 7 mineurs. Les voici, avec ce qui a changé :

- **I-1, un deuxième site après un arrêt brutal.** Le ModData global du jeu n'est enregistré qu'aux sauvegardes
  complètes ; après un plantage, l'endroit pouvait être tiré de nouveau, ailleurs : deux sites et de nouvelles armes.
  Maintenant l'endroit est **calculé** à partir de la graine du monde (`WorldGenParams.INSTANCE:getSeed()`, lue dans la
  sauvegarde avant `OnInitGlobalModData`), ou à défaut du nom de la sauvegarde : toujours le même pour un monde. Les
  marques par case restent.
- **I-2, « un par compte » et « un Cœur par monde » perdus dans un arrêt brutal.** Ces listes sont maintenant écrites
  aussi dans la caisse K-7 elle-même ; la caisse est enregistrée avec son morceau de carte, qui est marqué pour être
  enregistré sans attendre dès que sa liste change. Si l'une des deux listes
  dit « donné », c'est donné, et les deux sont remises d'accord. Les contrôles « il en a déjà un » restent.
- **I-3, multijoueur : un joueur pouvait prendre dans la caisse le Rayon ou la Lame d'un autre.** En multijoueur, le
  Rayon et la Lame vont directement dans l'inventaire de leur propriétaire (envoyés à son jeu), avec un message
  « Vous trouvez … dans la caisse K-7 » (français et anglais). En solo, rien ne change : ils apparaissent dans la caisse.
  Le Cœur reste un seul objet dans la caisse : premier arrivé, premier servi (voulu).
- **M-3, saccades possibles** quand des milliers de cases attendent d'être construites : la file utilise un indice de
  tête au lieu de `table.remove(file, 1)`.
- **M-4, la tente médicale restait vide** : elle contient maintenant 2 bandages, des lingettes alcoolisées, une aiguille
  de suture et des gants chirurgicaux (objets du jeu).
- **M-5, serveur lancé en `-debug`** : n'importe quel joueur pouvait se donner des Cœurs ou poser des soucoupes. Sur un
  serveur, les commandes de debug demandent toujours les droits d'administrateur.
- **M-6, le camion du poste bouchait la piste** (54 cases) : il est garé sur le bas-côté ouest (en miroir à A) ; le
  pick-up camouflé du poste et les deux caisses tombées passent de l'autre côté ; le contrôle de l'entrée (barrières, cône,
  camionnette brûlée) suit le miroir du poste. Une voie de 3 cases reste libre de la route à l'entrée du site, aux
  9 endroits, en miroir ou non (vérifié par le banc, 54 plans L).
- **M-7, la caisse K-7 jamais posée** si toutes ses cases étaient prises par un objet de joueur : nouvel essai toutes
  les 10 minutes de jeu, dès qu'une case est libre.

### Limites connues

- **Le Cœur dans un incendie** (M-1) : le jeu le traite comme un générateur plein. Il **explose** donc comme un
  générateur avec de l'essence (le feu peut s'étendre dans la base), puis il revient tout seul une fois le feu éteint.
  Le mod ne peut pas l'éviter simplement : sans essence, le jeu éteint le générateur.
- **Le retour du Cœur après un incendie** (M-2) : il est noté seulement dans le ModData global. Si le jeu plante entre
  l'incendie et le retour (ou avant la sauvegarde suivante du serveur), le Cœur est perdu, et on n'en reçoit pas
  d'autre (un seul par monde). De plus, si un administrateur supprime le Cœur (outil « Supprimer », debug), il revient
  tout seul comme après un incendie.
- **Plusieurs comptes** : un joueur qui a plusieurs comptes reçoit un Rayon et une Lame par compte.
- ⏳ **Multijoueur : crépitement en double** (trouvé en écrivant le README, à confirmer en jeu). Quand un zombie tué par
  le Rayon devient squelette, chaque joueur proche joue le crépitement avec `getEmitter():playSound`
  (`KV_ClientFX.lua:59`), que le jeu relaie aux autres joueurs proches (`FMODSoundEmitter.playSound` →
  `PlaySoundPacket.processServer`) : on l'entend sans doute une fois par joueur proche. Correction prévue dans une
  prochaine version : jouer le son seulement chez soi (`playSoundImpl`). Code inchangé en 0.1.0.
- ⏳ **Lame sans l'option « un coup tue »** : en multijoueur, juste après l'allumage, la copie de la lame sur le
  serveur peut garder ses dégâts « éteinte » jusqu'à la minute de jeu suivante (quelques secondes réelles), car le
  serveur ne remet l'état de la lame qu'à son passage de chaque minute (`KV_BladeServer.lua:76`). Avec l'option (par
  défaut), le coup tue quand même.

### Textes corrigés en écrivant le README (01/12/2026)

- Infobulle de l'option « Recharge du Rayon du Visiteur (minutes) » (FR et EN) : elle disait qu'une journée de jeu
  dure une heure réelle ; les préréglages du jeu font 1 h 30 (`Sandbox/Apocalypse.lua`, `DayLength = 4`). Elle donne
  maintenant les minutes de jeu et « environ 1 à 2 minutes réelles avec la durée de journée habituelle ». Même
  correction dans le commentaire de `KV_RayTooltip.lua`.
- Commentaire de l'endroit I (`KV_Site.lua`) : « au bout d'un chemin de terre sans nom » au lieu de Pigeon Road,
  comme sa description en jeu.

### Bancs d'essai (hors jeu, Lua 5.5)

Chaque banc remplace le jeu par un jeu simulé strict : un appel que le jeu n'a pas fait échouer le banc. Les
« mutations » sont des versions cassées exprès du mod : chacune doit faire échouer le banc.

| Banc | Cas | Mutations |
|---|---|---|
| `lua dev/test_site.lua` (site, poste, soucoupe, camion, K-7, Rayon, infobulles, menu, intégration) | 30 cas | 138 tuées sur 138 |
| `lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media` (papiers, histoire) | 1 998 vérifications | 10 tuées sur 10 |
| `lua dev/test_effect.lua` (effet du rayon) | 9 cas | 9 tuées sur 9 |
| `lua dev/test_blade.lua` (Lame du Visiteur) | 11 cas | 40 tuées sur 40 |
| `lua dev/test_saucer.lua` (soucoupe et camion) | 18 cas | 69 tuées sur 69 |
| `lua dev/test_core.lua` (Cœur du Visiteur) | 16 cas | 68 tuées sur 68 |

Mutations : ajouter `--mutations` à la commande (pour `test_effect.lua`, donner d'abord le dossier :
`lua dev/test_effect.lua mod/Contents/mods/KnoxVisitor/42/media/lua/shared/KnoxVisitor --mutations`).

Le banc du site charge maintenant les **vrais fichiers des quatre lots** (plus de faux lots). Il contient deux cas
d'intégration :
- un site L entier en solo, puis sur un serveur avec 2 joueurs : cratère A + D, camion avec la moitié B, poste,
  caisse K-7 avec le Rayon, la Lame et le Cœur ; chaque case construite une fois, chaque morceau posé une fois, les
  joueurs reçoivent les morceaux avec leur modèle 3D ; même résultat avec les fichiers chargés dans l'ordre inverse ;
- les infobulles du Rayon et de la Lame ensemble, le rechargement des fichiers, le menu « [KV debug] ».

Après la revue de code, chaque correction a son cas et ses mutations (24 de plus dans `test_site.lua`, une de plus
dans `test_core.lua` et `test_saucer.lua`) :
- arrêt brutal sans ModData global, 4 fois avec un autre hasard : même endroit, rien de reconstruit, une seule caisse ;
  la graine (puis le nom de la sauvegarde) fait varier l'endroit d'un monde à l'autre (I-1) ;
- « déjà donné » retrouvé dans la caisse, en solo (Cœur posé, armes rangées ailleurs) et sur un serveur qui plante (I-2) ;
- multijoueur : Rayon et Lame dans l'inventaire de leur propriétaire et chez son jeu, message chez lui seul, Cœur
  dans la caisse (I-3) ;
- file des cases vidée sans `table.remove(file, 1)` (M-3) ; matériel de la tente médicale (M-4) ;
- serveur en `-debug` : un joueur sans droit est refusé pour le Cœur et la soucoupe, l'administrateur passe (M-5) ;
- piste libre sur 3 cases, de la route à l'entrée, dans 54 plans L (9 endroits, miroir ou non, camion en accessoire,
  en véhicules ou moitié B au sol), avec grillage, portail et objets au complet (M-6) ;
- caisse K-7 sans case libre : nouvel essai toutes les 10 minutes, posée dès qu'une case se libère (M-7).

Autres contrôles : `luac -p` sur tout le Lua ; JSON valides, sans doublon, mêmes clés en FR et en EN ; aucun caractère
non ASCII dans les chaînes Lua ; chaque objet, modèle, modèle de sprite, son, texture et clé de traduction cité
existe ; `python3 -I -B dev/soucoupe/refaire.py` redonne les mêmes fichiers, 0 pixel de différence.

### ⏳ À essayer en jeu

Rien de cette version n'a encore été essayé en jeu, sauf la première soucoupe, d'avant la bâche (62 morceaux, posée
par le menu de debug le 30/11 : elle s'affichait bien, la coque bloquait, les 4 rotations marchaient). La soucoupe
actuelle « Sous la bâche » (108 morceaux) n'a pas encore été vue en jeu (étape 5). Lancer le jeu avec `-debug` pour
avoir le menu « [KV debug] ». À chaque essai, garder `~/Zomboid/console.txt` (lignes `[KnoxVisitor]`).

**Démarrage**
1. Nouvelle partie solo avec le mod seul : pas d'erreur au chargement ; la page d'options « Knox Visitor » montre ses
   11 options en français et en anglais.
2. Dans `console.txt` : `[KnoxVisitor] core: tile knoxvisitor_core_01_0 id 2076704256` et
   `[KnoxVisitor] site: chosen spot … (from seed)` (l'endroit vient de la graine du monde).

**Menu de debug**
3. Clic droit au sol : un seul menu « [KV debug] », avec « Saucer » et « Visitor's Core ». Sans `-debug` (et pas
   administrateur) : pas de menu.

**Soucoupe et camion (menu de debug, sur un terrain plat et dégagé d'au moins 20 × 8 cases)**
4. *Place army truck with half B here, rotation 0* : le camion vert olive et sa remorque, l'avant vers le bas à
   gauche de l'écran (le sud), la moitié B sanglée sur le plateau ; le personnage dit « … (85 pieces) » ; on ne passe
   pas à travers le camion. Puis les rotations 90, 180 et 270 (le camion tourne dans le sens des aiguilles).
5. *Place saucer here, rotation 0* (puis 90, 180 et 270) : la soucoupe « Sous la bâche » entière ; le personnage dit
   « … (108 pieces) » ; on ne passe pas à travers la coque. *Place crater (half A + debris) here* : la moitié au dôme
   fendu sous la bâche et les débris, sans l'autre moitié.
6. *Remove saucer pieces near here* enlève tout (soucoupe et camion) dans un rayon de 16 cases.
7. À signaler : rochers (`boulders_0`) ou panneaux à la place d'un morceau (modèle non trouvé), raccords visibles,
   sangles jaunes qui clignotent sur la coque, haut du camion coupé, lignes `[KnoxVisitor] saucer:` et `props:`.

**Le site du crash (solo)**
8. Lire le rapport de la Zone Juliette (debug : le faire apparaître) : la marque « Zone Juliette » au centre du site
   sur la carte du monde ; sans carte du monde (option du serveur), le personnage décrit l'endroit.
9. Aller au site : il se construit en arrivant, sans saccade forte ; plus d'arbres dans le cordon ; sol brûlé sans
   damier ; piste de terre de 3 cases jusqu'à la route ; barbelés, tentes, caisses, projecteurs à leur place. La tente
   médicale (près des brancards) contient des bandages, des lingettes, une aiguille de suture et des gants. Arriver
   aussi au site par téléportation (debug) dans une partie déjà commencée : pas de longue saccade.
10. Taille L : le cratère avec la moitié A et les débris ; le poste à côté (grillage, salle radio, paraboles, tentes,
    dortoir brûlé, parc) ; au bord de la piste, sur le bas-côté opposé au poste, le camion avec la moitié B, **l'avant
    tourné vers la route** ; il ne touche ni le grillage ni le portail. **Une voiture passe sur la piste** à côté du
    camion, de la route jusqu'à l'entrée du site, et un camion du site peut ressortir par la piste.
11. Les camions de l'armée du site et du poste n'ont pas de clé : « Faire les fils » est proposé avec Électricité 1 et
    Mécanique 2 (ou le trait Cambrioleur), puis le camion démarre.
12. Les zombies : 120 au site et 60 au poste par défaut, surtout des soldats en casque et gilet ; ils viennent avec
    les cases chargées.
13. Quitter et revenir, puis quitter brutalement et revenir : rien n'est reconstruit ni posé deux fois (ni morceau de
    soucoupe, ni camion, ni caisse). Ajouter le mod à une partie déjà commencée, aller voir le site, s'éloigner, puis
    quitter brutalement (sans dormir ni sauvegarder) : au retour, le site est **au même endroit**, et il n'y a pas de
    second site ailleurs (la marque de la carte mène au même endroit).
14. Essayer les tailles S et M (option, nouvelle partie) : soucoupe entière (A + B + débris) au cratère, pas de poste.

**La caisse K-7**
15. Arriver à 3 cases de la caisse : elle reçoit le Rayon, la Lame et le Cœur, avec les papiers. Revenir plus tard :
    pas de second Rayon, ni de seconde Lame, ni de second Cœur. Puis : ranger le Rayon et la Lame dans un coffre, poser
    le Cœur chez soi, quitter brutalement avant toute sauvegarde, revenir à la caisse : toujours rien de nouveau.
16. Avec Retro Ray Gun, Ray Saber et Ray Generator actifs (nouvelle partie) : leurs cellules sont dans la caisse
    (`RetroRayGun.EnergyCell`, `PlasmaSaber.SaberCell`, `RayGenerator.RayCell`).

**Le Rayon du Visiteur**
17. Un tir qui porte tue (squelette, parfois une désintégration) ; 6 charges ; une charge revient toutes les 20 minutes
    de jeu, même dans un sac ; il ne s'use pas ; pas de cellule à mettre.
18. Infobulle : « Charges : 4 / 6 » et « Prochaine charge dans … min de jeu », ou « Charges au maximum ».

**La Lame du Visiteur**
19. En main : l'allumer par le menu « Allumer » (clic droit) puis par la touche (Options > Mods > Lame du Visiteur) :
    modèle allumé, lumière, bourdonnement très discret (volume réglable) ; un coup allumé tue un zombie ; éteinte, elle
    frappe faiblement.
20. Allumée, la charge baisse (60 minutes de jeu par défaut) ; vide, elle s'éteint avec un message ; éteinte, elle se
    recharge (120 minutes), même dans un sac ; elle ne s'use pas.
21. Infobulle : la charge en % et le temps avant d'être pleine (ou le temps qui reste, allumée).
22. **Les deux infobulles ensemble** : tenir le Rayon et la Lame, survoler l'un puis l'autre : chacun montre ses
    lignes une seule fois ; une autre arme n'a pas de ligne en plus.

**Le Cœur du Visiteur**
23. Le poser dans une maison : on voit l'Orbe en 3D (taille d'un objet de 90 cm) ; une image plate veut dire que le
    modèle n'est pas relié ; rien ou un carré rose veut dire que la tuile n'a pas d'image.
24. Le brancher (Électricité 3 ou revue) et l'allumer : bourdonnement doux entendu de près seulement ; lumière et
    frigo alimentés ; fenêtre d'infos « Énergie : sans fin / Aucune fumée » ; pas d'option « Ajouter du carburant » ;
    pas de fatigue due aux fumées.
25. Attendre quelques heures (ou *Service loaded cores now*) : toujours plein, état 100.
26. Éteindre, débrancher, ramasser : on récupère un **Cœur du Visiteur**, pas un générateur rouge.
27. Feu (debug) sur sa case : le Cœur disparaît, puis revient une fois le feu éteint (dans les 10 minutes de jeu).

**Multijoueur** (serveur avec `-debug`, ou administrateur ; deux joueurs)
28. Le serveur construit le site ; les deux joueurs voient la même chose : soucoupe, camion avec la moitié B, poste,
    camions, zombies (pas de zombie fantôme), sol brûlé.
29. Chaque joueur qui arrive près de la caisse reçoit son Rayon et sa Lame **directement dans son inventaire**, avec le
    message « Vous trouvez le Rayon du Visiteur dans la caisse K-7 » (puis la Lame) au-dessus de lui ; l'autre joueur ne
    voit rien de nouveau dans la caisse. Un seul Cœur pour tout le serveur, dans la caisse : le premier qui le prend.
30. Les charges du Rayon et de la Lame sont tenues par le serveur : l'infobulle de chaque joueur est juste ; un joueur
    voit la lame allumée ou éteinte d'un autre.
31. Le Cœur : un second joueur voit l'Orbe et entend son bourdonnement.
32. Menu « [KV debug] » d'un administrateur : poser le cratère et le camion, faire apparaître un Cœur ; un joueur
    ordinaire n'a pas le menu, et le serveur refuse sa demande, **même si le serveur tourne en `-debug`** (ligne
    `debug command refused for …` dans le journal du serveur).
33. Les deux joueurs côte à côte, l'un tue un zombie avec le Rayon : compter les crépitements entendus par chacun
    (un seul attendu ; deux = la limite connue « crépitement en double »).

**À signaler** : texte des fenêtres et des infobulles, volumes des sons, un Orbe ou un morceau tourné ou en miroir,
toute ligne d'erreur `[KnoxVisitor]` dans `console.txt`.
