# Knox Visitor : essais en jeu et bancs d'essai

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

L'historique des essais, version par version et avec les journaux, est dans le [CHANGELOG](../CHANGELOG.md). Cette
page reprend la liste « Essais en jeu » de l'ancien README et le tableau des bancs d'essai hors jeu, mis à jour pour la
0.5.6. Le README n'en garde qu'une ligne (section « Multijoueur »).

## Essais de la 0.7.5 (2026-12-28 et 29)

Banc multijoueur local de pz-modkit, jeu 42.23.0, avec les six mods de la série et Deadhide, en solo, sur serveur dédié à deux et en
partie hébergée ; filmés. Aucune erreur Lua du mod.

- ✅ **Coffre de la M1000**, dédié et hébergé : 2,4 s pour une bouteille de gaz, 1,2 s avec *Adroit*, 4,8 s avec *Maladroit* ; le
  personnage se tourne vers la remorque. En solo, c'est le transfert du jeu : l'objet arrive.
- ✅ **Treuil**, trois modes : traction jusqu'à « tout près » ; arrêté 0,06 s après le départ, il ne tourne plus et repart ; moteur
  coupé en pleine traction, il s'arrête et le dit.
- ✅ **Treuil de biais**, épave tournée de 42° : arrêt à 0,8 case d'un joueur (dédié, hébergé) et à 0,55 case d'un arbre (trois modes),
  puis reprise une fois la place libre. En 0.7.4, l'épave avançait de 3,2 cases et traversait le joueur.
- ✅ **Tracteur dételé reculé trop loin** : il reste où il est ; un convoi d'avant la 0.6.0 est toujours avancé de 4 cases, attelé, ses
  objets gardés (trois modes).
- ✅ **Véhicule du site dont la place est prise** : il attend tant que la voiture est là et arrive une fois la voiture enlevée, vu par les
  deux joueurs (trois modes).
- ✅ **Balise créée par un administrateur** : celle du copilote bipe toujours (trois modes).
- ✅ **Rayon et hache sur le même zombie** : vrai tir, puis le coup de hache de l'autre joueur rejoué ; squelette partout (dédié,
  hébergé).
- ✅ **Câble du treuil de travers** : l'épave suit son câble et finit à sa place (trois modes).
- ✅ **Lame juste allumée**, sur un serveur : le serveur frappe fort après 0,1 s, dédié et hébergé (0,8 à 3,2 s sans la correction). Un coup sur l'autre
  joueur, dédié : 17 de dégâts, au lieu de 0,2 à 0,3.
- ✅ **Lame à une main**, « un coup tue » décochée : 6,1 à 6,6 par coup sur un serveur (dédié, hébergé) ; quatre coups pour un zombie à 10 de
  santé, hébergé et solo. Option cochée : un coup tue toujours.
- ✅ **Zombie en gilet pare-balles, armure à 100** : le Rayon et la Lame le tuent, et il reste mort sur le serveur et dans les deux jeux (trois modes).
  Avant la correction, il revivait en 0,1 s.
- ⏳ La fenêtre du butin à la manette n'a pas été vue en jeu : le banc n'a pas de manette.

## Essais de la 0.7.4 (2026-12-28)

Banc multijoueur local de pz-modkit, jeu 42.23.0, avec les six mods de la série et Deadhide, en solo, sur serveur dédié à deux et en
partie hébergée. Le son de chaque jeu a été enregistré à part, puis mesuré. Aucune erreur Lua du mod.

- ✅ **Lame** : un bruit à l'allumage, un à l'extinction, un quand on la range allumée, chez le porteur et chez l'autre joueur ; en
  0.7.3, rien.
- ✅ **Rampes et treuil** : chez l'autre joueur, dont le jeu ne joue plus rien pour l'essai, silence complet ; en 0.7.3, il
  entendait encore ceux du premier.
- ✅ **Portée** : un son prévu à 8 cases baisse dès la 2e case et ne s'entend plus à 8 ; en 0.7.3, il était aussi fort à 30 cases.
- ✅ **Volume** : le réglage du jeu à 0, 2 et 8 sur 10 donne silence, un quart de la force, puis la force entière ; le revolver du
  jeu n'a pas changé. Une Lame allumée à 0 s'entend dès qu'on remonte le volume.
- ✅ **Bruit d'un moteur recopié** (tracteur des parties d'avant la 0.6.0), mesuré sur trois voitures du jeu : 40 devenait 14 ; il reste
  à 40.
- ⏳ Le remplacement de l'ancien convoi lui-même n'a pas été rejoué en jeu, seulement hors jeu (`dev/test_site.lua`, 82 cas).

## Essais de la 0.7.3 (2026-12-28)

- ✅ **Solo**, banc de pz-modkit, filmé : partie sans le mod, un générateur du jeu allumé, retour au menu, même partie avec le
  mod sans quitter le jeu. Le jeu prend le Cœur posé pour `Base.Generator`. En 0.7.2, ramassé, il devient un générateur rouge ;
  en 0.7.3, il reste un Cœur, deux fois de suite, reposé puis repris.
- ✅ **Journée en temps réel** (une minute de jeu = 60 s), filmée dans les trois modes : la caisse K-7 est posée 1 à 6 s après
  l'arrivée du joueur, les 6 premiers véhicules en 5 à 10 s, sans attendre la minute de jeu suivante ; sur serveur dédié et en
  partie hébergée, le Rayon et la Lame arrivent 2 à 4 s après s'être placé devant la caisse.
- ✅ **Monde sans véhicules** (option *Véhicules* coupée, ou *Taux d'apparition des véhicules* sur *Aucun*), filmé dans les trois modes :
  site neuf, aucun véhicule, le camion fixe.
- ✅ **Nettoyage des objets au sol**, filmé dans les trois modes : zone quittée puis relue 3 heures de jeu plus tard, le témoin a
  disparu, la balise et les affaires du copilote sont là.

## Essais de la 0.7.2 (2026-12-26 au 28)

Banc multijoueur local de pz-modkit, jeu 42.23.0, avec les six mods de la série et Deadhide, dans les trois modes ; filmés.
La liste est dans le [CHANGELOG](../CHANGELOG.md) (0.7.2, « Tests en jeu ») : convoi, remorque, treuil, sièges, Lame, Cœur,
arrêts brutaux, partie commencée en 0.7.1, et les bibliothèques Starlit et tsarslib. Aucune erreur Lua du mod.

## Essai des tas de caisses de la 0.6.6 (2026-12-19)

Banc multijoueur local de pz-modkit, avec les six mods de la série et Deadhide ; les trois essais sont filmés.
- ✅ **Partie hébergée**, monde construit avant la 0.6.6 (endroit H, taille L) : les 12 caisses des tas sont ajoutées au
  chargement, une ligne de journal chacune ; le serveur et les deux jeux les voient avec leur lot.
- ✅ **Serveur dédié**, monde neuf : le site pose ses 12 caisses en tas avec ses cases (31 caisses en tout : 11, 10,
  10 par lot) ; `LoadGridsquare` relancé sur les 12 cases ne repose rien.
- ✅ **Solo**, partie neuve (site tourné autrement) : 12 caisses ; zone déchargée puis relue depuis la sauvegarde sans
  rien reposer.
- Aucune erreur Lua du mod. Détail : [CHANGELOG](../CHANGELOG.md) (0.6.6).

## Essai de la Lame de la 0.6.3 (2026-12-18, publiée sur GitHub le 18/12/2026)

Banc multijoueur local de pz-modkit, temps du jeu à ×40 pendant environ 25 minutes de jeu, lame neuve allumée en
main ; les trois essais sont filmés.
- ✅ **Serveur dédié** : 26 minutes de charge perdues en 25,4 minutes de jeu, pour 92,5 % des appels de la minute ;
  une lame vidée s'éteint puis se recharge ; la charge arrive chez bob.
- ✅ **Partie hébergée** : 24 minutes en 24,4 minutes de jeu, pour 92,3 % des appels ; charge reçue par l'hôte.
- ✅ **Solo** : 24 minutes en 24,3 minutes de jeu, pour 97,0 % des appels.
- Aucune erreur Lua du mod. Détail : [CHANGELOG](../CHANGELOG.md) (0.6.3).

## Essai du convoi de la 0.6.0 (2026-12-14 au 16, publiée sur GitHub le 16/12/2026)

Banc multijoueur local de pz-modkit, sans zombies : serveur dédié à deux joueurs, partie hébergée, solo ; aucune
erreur dans les journaux à la fin. La conduite passe par une sonde (régulateur de vitesse, poussée pour la marche
arrière).
- ✅ **Serveur dédié** : les essieux animés tournent dans le jeu qui conduit et dans celui qui regarde, en avant et en
  arrière ; ligne du limiteur de marche arrière à −10,1 km/h (limiteur retiré le 15/12) ; coffre identique partout ; dételage et réattelage ; sorties
  des sites I et A dégagées (0 obstacle), épaves enlevées, voiture intacte laissée.
- ✅ **Partie hébergée** : même convoi chez l'hôte et l'invité ; dételage réparé (distance mesurée comme le jeu).
- ✅ **Solo** : conduite, essieux, dételage et réattelage.
- **Au volant, par le joueur** (2026-12-15, solo, longue ligne droite) : ✅ environ 10 s de 0 à 50 km/h attelé ;
  pointe 67 à 69 km/h ; ❌ marche arrière jusqu'à 26,8 km/h malgré le limiteur en Lua, corrigé par le script du
  tracteur (`maxSpeedReverse = 15`) : ✅ −10,0 à −10,2 km/h ; ✅ virage serré (message à 50°, freins de 65 à 81°,
  jamais dételée) ; ✅ aucune erreur ; ✅ tracteur seul en marche arrière (−10,0 à −10,25 km/h).
- **Vitesse bridée** (2026-12-15 au soir, au régulateur, `maxSpeed` 32) : ✅ solo 52,0 km/h au plus (16,4 s de 0 à
  50 km/h attelé, 11,1 s seul) ; ✅ serveur dédié et partie hébergée 41,5 km/h au plus, à cause de l'option
  `SpeedLimit` du serveur (70 par défaut), qui ralentit aussi les véhicules du jeu (témoin : fourgonnette 79,9 en
  solo, 55,3 sur le serveur) ; 52,0 sur le serveur avec `SpeedLimit` à 120 ; ✅ aucune erreur du mod.
Détail : [convoi.md, La refonte de la 0.6.0](convoi.md#la-refonte-de-la-060).

## Dernier essai publié (0.5.6, 2026-12-07, multijoueur local et solo)

Banc de pz-modkit 0.4.2 (serveur dédié + 1 joueur, puis une partie solo) ; aucune erreur Lua du mod dans les journaux.
- ✅ **Numéros des tenues** donnés par le jeu, les mêmes au serveur et en solo (pilote : 90) ; le calcul n'ajoute aucun
  zombie au monde.
- ✅ **Serveur dédié** : pilote tué, le parachute est sur son cadavre, au serveur et chez le joueur ; zombie ordinaire
  tué à côté : pas de parachute.
- ✅ **Solo** : pilote femme (numéro négatif) tué avec son parachute ; zombie ordinaire sans.
- ✅ Partie hébergée : vue depuis, avec les campagnes des versions suivantes (plus haut).
Détail : [CHANGELOG](../CHANGELOG.md) (0.5.6) et [technique.md](technique.md#le-pilote-030).

## Essai de la 0.5.4 (2026-12-06, multijoueur local et solo)

Même banc ; aucune erreur Lua du mod dans les journaux.
- ✅ **Serveur dédié en français** (`-Duser.language=fr -Duser.country=FR`) : chaîne « Balise de détresse » au serveur
  et chez le joueur (nom reçu du serveur) ; émission posée pour l'essai (la balise de cette partie était ramassée) :
  6 lignes « bip... ... bip... ... bip... » reçues par le talkie-walkie du joueur.
- ✅ **Serveur dédié en espagnol** : « Baliza de socorro » ; **en allemand** (langue que le mod n'a pas) : « Distress
  beacon » et « beep... ... beep... ... beep... ».
- ✅ **Partie hébergée** (hôte en français) : l'hôte et l'invité voient « Balise de détresse » ; l'invité reçoit la vraie
  émission de la balise en français (11 lignes).
- ✅ **Solo** : traduction du jeu (`getTextOrNull`), aucun fichier relu ; la balise émet.
- ✅ Plus aucune ligne « Missing translation "IGUI_KV_Beacon…" » au démarrage d'un serveur (2 avant).
Détail : [CHANGELOG](../CHANGELOG.md) (0.5.4) et [technique.md](technique.md#la-balise-de-détresse-050).

## Essai de la 0.5.3 (2026-12-05 au soir, multijoueur local)

Même banc (serveur dédié, puis partie hébergée par le jeu 1, deux jeux sur le Mac) ; aucune erreur Lua du mod dans les
journaux.
- ✅ **Le message du convoi (0.5.3)** : serveur dédié, message à 65° en avançant (1,7 s avant le décrochage) et à 15°
  à −11 km/h en marche arrière (1,2 s avant), texte vu au-dessus du tracteur, ligne du journal du serveur au
  décrochage, rien chez J2 ; partie hébergée, message à 65° (7,8 km/h) chez l'hôte qui conduit, rien chez l'invité.
- ✅ **Les virages du convoi** : le tracteur reste à plat (8 et 45-50 km/h) ; la remorque se décroche vers 85-90°
  d'angle, règle du jeu ([convoi.md](convoi.md#la-remorque-qui-se-décroche-toute-seule-053)).
- ✅ **Coup de crosse** : le jeu passe toujours les mains nues (`Base.BareHands`), jamais le Rayon, sur serveur dédié
  et en partie hébergée.
- ✅ **Partie hébergée** : mod chargé, site et balise ; le Rayon de l'hôte tue côté serveur (2 zombies, squelette,
  tirages 20 et 71) et l'invité voit le squelette.
Détail : [CHANGELOG](../CHANGELOG.md) (0.5.3).

## Essai de la 0.5.2 (2026-12-05 après-midi, multijoueur local)

Les corrections de la 0.5.2, sur le même banc que le matin (serveur dédié et deux jeux sur le Mac), de 15 h 34 à
16 h 30 environ ; aucune erreur Lua des mods dans les journaux des deux jeux ni du serveur. ✅ Squelette chez celui qui
regarde (3 zombies), ✅ même tirage de désintégration des deux côtés (53, 2 et 4), ✅ éclair du tir chez celui qui
regarde, ✅ nom « Distress beacon » de la chaîne sur le serveur dédié, ✅ plus aucune erreur `SyncItemModDataPacket`.
⏳ Restent : le texte de l'émission de la balise (déjà ramassée dans cette partie) et la charge de la Lame reçue par
son porteur (restée pleine). Les 3 zombies ont été tués par de vrais tirs : avec la visée tenue par le script
d'essai, le jeu tire tout seul, et la partie d'essai recharge vite (on avait d'abord cru à des coups de crosse). 2e
essai vers 17 h, avec la sécurité « un coup de crosse n'est jamais un tir » (`isDoShove`) : ✅ 3 tirs sur 3 tuent avec
squelette, les charges baissent (6, 5, 4, 3). Détail : [CHANGELOG](../CHANGELOG.md) (0.5.2).

## Essai multijoueur local (0.5.1, 2026-12-05 au matin)

Premier essai multijoueur réel : un serveur dédié et deux jeux lancés sur le même Mac, sans Steam, pilotés par un mod
d'essai ([plan](multijoueur/test_multijoueur.md)). Vus ✅ chez les deux joueurs : la connexion, le même site, la caisse
K-7 (un Rayon et une Lame par compte, un seul Cœur), la Lame allumée de l'autre, le convoi conduit par le joueur 2, le
Cœur et le générateur à rayons dans la même maison, le retour d'un joueur déconnecté. Cinq défauts trouvés, corrigés en
0.5.2 (revus l'après-midi, ci-dessus) : squelette et éclair du tir absents chez l'autre joueur, tirage de la désintégration différent entre
le tireur et le serveur, clé `IGUI_KV_BeaconChannel` affichée sur un serveur dédié, charge de la Lame envoyée à tous
les joueurs proches. Détail : [multijoueur.md](multijoueur.md#état-des-tests) et [CHANGELOG](../CHANGELOG.md) (0.5.2).

## Essai en solo (0.5.1, 2026-12-04)

Solo, `-debug`, endroit G, taille L, avec les cinq mods de la série : le site construit (180 zombies habillés), le
Rayon, la Lame et le Cœur trouvés ; après rechargement, les zombies rhabillés dans leur tenue ; le convoi démarré aux
fils, conduit en avant et en arrière, dételé et réattelé, jamais basculé ; la balise bipe sur 243,0 MHz, les affaires
du copilote sont au point (voile de Knox Parachute, trousse, balise), la ramasser arrête le signal pour tout le monde.
Aucune erreur du mod dans le journal. Pas encore vus : la balise glissée dans un coffre, le cahier de la caisse J-07,
l'option du Rayon coupée, les langues. Détail : [CHANGELOG](../CHANGELOG.md) (0.5.1).

## Liste des essais (ancien README, état de la 0.5.0)

- ✅ **La balise du copilote (0.5.0)** : vue en jeu en solo le 2026-12-04 avec la 0.5.1 (elle bipe, les affaires du
  copilote sont au point, la ramasser arrête le signal) ; restent la balise glissée dans un coffre et le multijoueur
  (étapes 1 à 8 dans le [CHANGELOG](../CHANGELOG.md), « La balise (243,0 MHz) »).
- ⏳ **Le cahier de l'opérateur radio (0.5.0)** : dans la caisse J-07 du poste (taille L), sa lecture et son icône.
- ✅ **Les virages du convoi (0.5.0)** : attelage abaissé, remorque à 200 : le tracteur reste à plat en virage serré
  (essai multijoueur local du 2026-12-05 au soir, 8 et 45-50 km/h). La remorque se décroche vers 85-90° d'angle : règle
  du jeu, message en 0.5.3.
- ⏳ **Le tracteur refait (0.5.0, version B)** : couleurs sous la lumière du jeu, pochoirs, et le col de cygne qui ne
  traverse plus l'arrière de la cabine.
- ⏳ **Une seule clôture entre le camp et le poste (0.5.0)** : sur un site neuf, taille L.
- ⏳ **Le barrage de police (0.4.0)** : pas encore vu en jeu (étapes dans le [CHANGELOG](../CHANGELOG.md), « Le barrage de
  police »).
- ✅ **La 0.2.0** (2026-12-02, solo, `-debug`, nouvelle partie, endroit I, taille L, avec Knox Parachute et Knox Ray
  Saber) : le site s'est construit en entier (120 + 60 zombies, toits, mirador), le convoi est posé attelé au bord de
  la piste, la caisse K-7 donne le Rayon, la Lame et le Cœur, qui tuent comme prévu ; aucune erreur du mod dans
  `console.txt`. La soucoupe refaite dans Blender et le convoi : « nettement mieux », d'après le joueur, avec des
  retouches à venir. Pas encore vus : la conduite à la main, la nuit, le rechargement, le multijoueur.
- ✅ **La première soucoupe, d'avant la bâche** (2026-11-30, solo, `-debug`, menu de debug, 62 morceaux) : elle
  s'affichait comme le rendu, sans raccord, la coque bloquait, les 4 rotations marchaient (`console.txt` : « saucer
  placed … (62 pieces) »).
- ❌ **Chargement de la 0.1.0 en mode debug** (2026-12-01, solo, `-debug`) : `KV_SitePlan.lua` refusé au chargement
  (`ArrayIndexOutOfBoundsException: Index 200 out of bounds for length 200` dans `LexState.new_localvar`) : la
  fonction du plan du site déclarait 496 variables locales. Corrigé en 0.1.1 (le plan est construit en étapes, 82 au
  plus par fonction). ✅ la 0.1.1 s'est chargée : son site s'est construit (ligne suivante).
- ✅ **Le site de la 0.1.1 s'est construit** (2026-12-01, solo, taille L, endroit I) : vu sur les captures du joueur.
- ❌ **La zone du crash de la 0.1.1** (mêmes captures) : l'aire pour hélicoptère sortait en carré de gravier blanc ; le
  cratère était une dalle de brûlé uni, avec des dents noires sur l'herbe et des bords en escalier ; la baraque radio
  était faite de parois blanches de remorque, sans toit. Refait en 0.1.2 (cratère « terre retournée », aire
  « plaques d'atterrissage », baraque « panneaux militaires olive » avec un toit plat) : ⏳.
- ❌ **Le camp de la 0.1.1** (vidéos du joueur du 2026-12-01, solo, taille L, endroit I) : barbelé couché sans poteau
  et en tirets, sacs de sable en tas, panneaux qui flottent, blocs de béton isolés, WC nus dans l'herbe, radio par
  terre, comptoir et évier dehors, un zombie coincé dans un pick-up, une entrée sans forme. Refait en 0.1.2 (version B
  « Grillage de Louisville », porte grande ouverte, couloir libre jusqu'au cratère) : ⏳.
- ⏳ **La guérite et le mirador** (0.1.3) : monter et descendre les deux volées, les zombies qui suivent, le toit et les
  étages cachés quand on passe dessous ou derrière, posés une seule fois, vus par un joueur qui se connecte après coup.
- ❌ **La soucoupe « Sous la bâche » de la 0.1.x** (captures du joueur du 2026-12-01, site L, endroit I) : au
  cratère, la moitié A ressemblait à une soucoupe entière sous un drap froissé percé d'un trou noir (la bâche couvrait
  aussi la place vide de la moitié B). Refaite dans Blender en 0.2.0 (70 morceaux) : ⏳.
- ✅ **Le tracteur seul roule** (essai du 2026-12-02, menu de debug : 48 km/h, marche arrière, virages). ❌ **Attelé**
  (0.2.0 à 0.3.0) : le moteur tournait mais rien n'avançait, puis on ne pouvait plus monter dans le tracteur ;
  corrigé en 0.4.0 (masses, origine du tracteur) : ✅ (essai du 2026-12-03, soir : on y monte, il roule, dételer et
  réatteler marchent).
- ⏳ **Le convoi qui roule (0.2.0)** : conduite attelée ✅, attelage et dételage ✅ (2026-12-03) ; restent le convoi du
  site après une sauvegarde, trajet par la porte et le couloir jusqu'au cratère (à côté de la guérite), collisions de la moitié B,
  nuit et feux, sens gauche/droite et échelle des modèles Blender, multijoueur à 2, journaux. Liste dans la 0.2.0 du
  [CHANGELOG](../CHANGELOG.md).
- ⏳ **La petite cage de la remorque (0.2.1)** (retirée en 0.6.0) : posée sur le plateau arrière, vue dans les 4 sens du convoi, aux zooms
  1 et 2, en conduite et à 2 joueurs. Liste dans la 0.2.1 du [CHANGELOG](../CHANGELOG.md).
- ✅ **Le pilote (0.3.0)** : sa place, sa tenue et le parachute sur son cadavre, vus depuis en solo, sur serveur dédié et en partie
  hébergée ; tué par le feu, un seul parachute sur son corps, vu par le serveur et l'autre joueur (dédié, 2026-12-29). Liste dans la 0.3.0 du
  [CHANGELOG](../CHANGELOG.md).
- ⏳ **Les soldats en tenue de base (0.4.1)** : plus aucun zombie en culotte au site ni au poste, des vêtements qui ne
  changent plus ; le pilote en combinaison de vol. **Les combinaisons (0.4.0)** : kaki et jaunes (les
  jaunes au cratère), la combinaison kaki bien texturée (homme, femme, au sol, son icône) et sur les cadavres, au
  poste et en multijoueur. Liste dans la 0.4.0 du [CHANGELOG](../CHANGELOG.md).
- ✅ **Le reste** : site, zombies, reliques, caisse K-7, Rayon, Lame, Cœur, papiers et convoi ont été revus depuis sur serveur
  dédié, en partie hébergée et en solo (sections du haut). La liste d'origine des essais (étapes 1 à 33) est dans « À essayer en jeu » de la 0.1.0 du [CHANGELOG](../CHANGELOG.md).

## Bancs d'essai hors jeu

Bancs d'essai hors jeu (Lua 5.5, jeu simulé strict ; les « mutations » sont des versions cassées exprès du mod, que
chaque banc doit attraper) :

| Banc | Cas | Mutations |
|---|---|---|
| `lua dev/test_site.lua` (site, cratère, aire, baraque et toit, finition du camp, porte et couloir, guérite et mirador, poste, **convoi** et sa place dans le camp avec la guérite et le mirador, soucoupe, camion, K-7, Rayon, infobulles, menu, intégration ; 0.4.0 : tenues des deux sexes, habillage de nos zombies, zone `KV_Site`, tous les types de militaires, fichiers de la combinaison NBC de l'armée ; les mutations cassent aussi les fichiers de données ; 0.6.6 : tas de caisses du cratère ; 0.7.2 : arrêt brutal après un départ du convoi, d'un véhicule ou de la caisse, véhicules revenus d'avant un plantage, convoi bloqué par une voiture, véhicules droits et centrés, butin et dessin mécanique, site d'avant la 0.6.0 mis à jour, taille changée après un plantage, place bâtie pendant l'attente, bibliothèque d'infobulles ; 0.7.3 : journée en temps réel, monde sans véhicules, nettoyage des objets au sol) | 82 cas (0.7.3) | 380 tuées sur 380 (passe complète, 0.5.1) ; les 11 de la 0.6.6, les 26 de la 0.7.2 et les 8 de la 0.7.3 tuées une à une |
| `lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media` (papiers, histoire ; langues : les 9 dossiers, mêmes clés, `Mod.json`, copies `ES_MX` / `ES_CL` / `AR`, phrases protégées et mots interdits de chaque langue, hauteur des papiers à l'écran calculée avec les polices du jeu, caractères et tampons, largeur des conseils de chargement, pas de papiers en chinois, affichage dans chaque langue) | 14 102 vérifications | 23 tuées sur 23 |
| `lua dev/test_effect.lua` (effet du rayon ; 0.5.1 : option « un tir tue » coupée ; 0.5.2 : squelette chez un autre joueur, même tirage chez le tireur et au serveur, coup de crosse jamais compté comme un tir ; 0.7.2 : deux tireurs, santé descendue par une autre arme) | 14 cas | 24 tuées sur 24 |
| `lua dev/test_blade.lua mod/Contents/mods/KnoxVisitor/42/media --mutations` (Lame du Visiteur ; 0.5.2 : la charge au seul porteur ; 0.6.3 : minutes sautées par un serveur rapide ; 0.7.2 : revenue d'une zone déchargée, prise en main, lâchée, rallumée presque vide, changée de prise, bibliothèque d'infobulles) | 16 cas | 76 tuées sur 76 |
| `lua dev/test_convoi.lua mod/Contents/mods/KnoxVisitor/42/media --mutations` (0.5.3 : message du convoi ; angle, seuils sur la courbe mesurée en jeu, une fois par manœuvre, 4 s, marche arrière, conducteur et convoi seulement, un seul accrochage) | 8 cas | 10 tuées sur 10 |
| `lua dev/test_vue.lua --mutations` (0.7.2 : le générateur vu sur le plateau de la remorque) | 9 contrôles | 7 tuées sur 7 |
| `lua dev/test_saucer.lua` (soucoupe et camion) | 18 cas | 73 tuées sur 73 |
| `lua dev/test_core.lua` (Cœur du Visiteur ; 0.7.3 : ramassé après une partie sans le mod) | 22 cas | 101 tuées sur 101 |
| `lua dev/test_reglages.lua` (0.7.3 : touche et volume retrouvés dans un `ModOptions.ini` collé par le jeu) | 1 cas | 7 tuées sur 7 |
| `lua dev/test_volume.lua` (0.7.4 : les 22 sons du mod suivent le réglage du volume du jeu) | 1 cas | 5 tuées sur 5 |
| `lua dev/test_pilote.lua` (le pilote, 0.3.0 : sa place aux 9 endroits contre 45 vrais plans, choix de la case et refus, Knox Parachute absent puis ajouté, une seule fois, mort et feu, multijoueur, tenue ; 0.4.0 : par `KV_Dress.lua`, né nu puis rhabillé, retour par sa fiche) | 440 contrôles | 45 tuées sur 45 |
| `lua dev/test_balise.lua` (la balise, 0.5.0 : les 69 points contre les centres et 45 vrais plans, la chaîne, le point du monde, les objets une fois, l'émission, les 6 niveaux et la cadence, radios posées et télés, trouvée, la pile, multijoueur à 2 et joueur en retard, messages dans le désordre, sans site, radios du jeu ; 0.5.2 : texte anglais quand le serveur n'a pas les traductions ; 0.5.4 : serveur qui lit nos fichiers Translate dans sa langue, une seule lecture, langue inconnue ou fichier absent ou illisible → anglais, `S.LANGS` = nos dossiers, les 8 fichiers lus par `S.parseJson`) | 1 429 contrôles | 92 tuées sur 92 |
| `python3 -I dev/kahlua_limits.py mod` (limite de 200 variables locales par fonction de Kahlua) | 40 fichiers, 128 locales au plus | — |
| `python3 -I dev/check_vehicles.py` (scripts des véhicules ; 0.5.0 : centre de masse à l'origine, seuils de roulis du tracteur attelé, hauteur de l'attelage, boîtes attelées de −90° à +90° de lacet) | 6 véhicules, 0 erreur, 0 attention | — |

Cas et contrôles revérifiés le 2026-12-07 sur la 0.5.6 (bancs lancés sans `--mutations`) : `test_site` 51 cas,
`test_lore` 14 102 vérifications, `test_effect` 13 cas, `test_blade` 11 cas, `test_saucer` 18 cas, `test_core`
16 cas, `test_pilote` 440 contrôles, `test_convoi` 8 cas, `test_balise` 1 429 contrôles (92 mutations tuées sur 92),
tous sans échec ; `kahlua_limits.py` : 40 fichiers, 128 locales au plus ; `check_vehicles.py` : 0 erreur. Les mutations de `test_effect` et
`test_blade` sont celles de la 0.5.2, celles de `test_convoi` de la 0.5.3 ; les autres, celles notées au CHANGELOG de
la 0.5.1, plus celles de la 0.5.6 sur `KV_Dress.lua` (23 tuées sur 23 dans `test_site`) et `test_pilote` (45 sur 45).
Commandes : [developper.md](developper.md).
