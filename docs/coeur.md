# Le Cœur du Visiteur (lot « cœur », 0.1.0)

Le Cœur du Visiteur (EN « Visitor's Core », `KnoxVisitor.VisitorCore`) est une source d'énergie extraterrestre sans
fin : le joueur le pose dans sa maison, le branche et l'allume comme un générateur. Modèle choisi : **V1 « L'Orbe »**.

Recherche de départ : `crash_v2/energie/E_energie.md`, dans un dossier de travail temporaire de l'auteur (fonctionnement
des générateurs, preuves).
Les offsets `@N` renvoient au bytecode du jeu 42.22.2 lu avec `KnoxVisitor-RayGun/dev/jdis.py`.

## La décision : (a) notre propre tuile, créée en Lua

Deux voies étaient possibles pour avoir un vrai `IsoGenerator` avec le modèle de l'Orbe :

- **(a)** une tuile à nous ;
- **(b)** une tuile vanilla de générateur, le modèle donné par objet (`setSpriteModelName`), et des crochets pour que
  le ramassage rende notre objet.

**Choix : (a), sans TileZed, sans `.pack` ni `.tiles`.** La tuile `knoxvisitor_core_01_0` est créée en Lua quand le
jeu charge les tuiles.

### Pourquoi pas (b)

Avec une tuile vanilla de générateur, le jeu prend un cœur pour un générateur ordinaire partout où il lit la tuile :

- **Le type de l'objet vient du nom de la tuile.** `IsoGenerator.getGeneratorItemType` (@0-42) cherche ce nom dans une
  table faite une fois, à partir des objets tagués `base:generator` qui ont un `WorldObjectSprite`
  (`getGeneratorSpriteToType` @0-80) ; sinon `"Base.Generator"`. « Une fois » veut dire une fois **par lancement du jeu** :
  le retour au menu recharge les mods sans la refaire. Après une partie sans le mod, notre tuile y manque (voir
  « Le jeu pas relancé », plus bas). Conséquences d'une tuile inconnue :
  - le ramassage (`ISTakeGenerator.complete`) rendrait un générateur rouge ;
  - le bruit pour les zombies serait de 20 cases (`update` @59-149 lit `SoundRadius` de cet objet) ;
  - l'usure serait d'une chance sur 30 par heure.

  Mettre la tuile vanilla dans notre objet serait pire : la table changerait, et les générateurs vanilla posés par
  la carte (`MOGenerator.lua`) deviendraient des cœurs une fois ramassés.
- **Le son vient de la tuile** : propriété `GeneratorSound` (`getSoundPrefix` @0-40). Avec une tuile vanilla, on
  entendrait le moteur à essence du jeu.
- **Le modèle par objet** (`setSpriteModelName`) n'est utilisé par aucun fichier du jeu, et il faudrait un crochet
  après chaque pose. Or le jeu pose le générateur lui-même, en Java, sans événement Lua :
  `IsoGridSquare.AddSpecialObject` n'en lance pas, et `OnObjectAdded` n'est lancé que par certains paquets du
  multijoueur.

### Pourquoi (a) est simple et sûr

Le jeu sait déjà tout faire si la tuile est à nous. Il suffit de créer la tuile au bon moment.

| Étape du jeu (`IsoWorld.init`) | Ce que fait le mod (`lua/shared/KnoxVisitor/KV_VisitorCore.lua`) |
|---|---|
| @2130 `OnInitWorld` | ajoute `KV_Core` aux valeurs connues de `GeneratorSound` (`IsoWorld.PropertyValueMap`) |
| @2443-2550 valeurs des tuiles, puis `GenerateTilePropertyLookupTables` | — (notre valeur est donc dans la table) |
| @2557-2663 tuiles du jeu et des mods | — |
| @2704 `OnLoadedTileDefinitions(IsoSpriteManager.instance)` (@2707 `aload_3` = `IsoSpriteManager.instance`, @2414) | crée la tuile (`AddSprite(nom, numéro)`), lui donne son nom, son image 2D et ses propriétés `GeneratorSound = KV_Core`, `BlocksPlacement` |
| @2712 `loadedTileDefinitions` → `SpriteModelManager.initSprites` | — : le jeu relie la tuile au modèle 3D **par son nom** (`SpriteModelsFile$Tileset.initSprites` : `namedMap.get("%s_%d")`), d'après `common/media/spriteModels.txt` |

Preuves de chaque appel :

- **`IsoSpriteManager.AddSprite(String, int)`** (exposé à Lua, Umbrella) :
  - crée la tuile, la met dans `namedMap` et dans `intMap` sous ce numéro ;
  - si une tuile du même nom existe déjà, il reprend son numéro. Le mod remet alors le sien avec
    `IsoSprite.setSpriteID`, qui marche dans ce cas parce que l'ancien numéro est enregistré.
- **`IsoSprite.setName`** : `AddSprite` ne donne pas de nom, et `getGeneratorItemType` lit `getName()`.
- **`LoadSingleTexture("media/textures/KnoxVisitor/KV_CoreTile.png")`** → `Texture.getSharedTexture`. Un chemin avec
  extension est cherché dans les fichiers des mods (`getSharedTextureInternal` @414-506), comme les icônes. Sur un
  serveur sans écran, cela donne `null`, ce qui ne pose pas de problème.
- **`PropertyContainer.set(nom, valeur, false)`**, avec `has` et `get` :
  - le nom et la valeur passent par `TilePropertyAliasMap`. Un nom inconnu ne fait rien. Une valeur inconnue devient
    la première valeur connue (`getIDFromPropertyValue` : `getOrDefault(…, 0)`) ;
  - d'où l'ajout de `KV_Core` à `OnInitWorld`. L'ordre est prouvé : `OnInitWorld` vient avant
    `LoadTileDefinitionsPropertyStrings`, qui fait « get-or-create » et garde nos valeurs (@518-582) ;
  - c'est la même méthode que le mod Workshop FunctionalAppliances2 pour 42.20 (`FATiles.lua` : `PropertyValueMap`
    dans `OnInitWorld`, `set(…, false)` + `CreateKeySet()` dans `OnLoadedTileDefinitions`).
- **Le numéro de la tuile** :
  - un objet est sauvé par le numéro de sa tuile (`IsoObject.save` ; `load` @0-26 : `IsoSprite.getSprite(manager, id)`) ;
  - ce numéro doit donc être fixe et unique. Il vaut `IsoWorld.getSpriteID(7919, 512, 0)` =
    1048576 + 7917 × 262144 + 511 × 512 = **2076704256** (calcul de `getSpriteID` @15-36 pour un fichier de mod) ;
  - le jeu de tuiles 512 est le dernier permis (`LoadTileDefinitions` : 512 jeux au plus par fichier de mod). Pour
    tomber sur notre numéro, un autre mod devrait avoir le fichier 7919 et 512 jeux de tuiles ;
  - **ne jamais changer ce numéro** ;
  - `IsoChunk.Fix2x` ne touche que d'anciens numéros vanilla.
- **Les serveurs et les joueurs créent la même tuile.** Le fichier est dans `shared/` et `IsoWorld.init` tourne
  partout. Un générateur envoyé par le serveur (`transmitCompleteItemToClients` → `IsoObject.load`) est retrouvé par
  son numéro.

Ce que le jeu fait ensuite tout seul, une fois la tuile prête :

- **Poser** : `IsoGridSquare.AddWorldInventoryItem` transforme l'objet tagué `base:generator` qui a un
  `WorldObjectSprite` en `IsoGenerator` (@23-80). Le constructeur prend la tuile par son nom, recopie l'état et
  `modData.fuel`, et prévient les joueurs. Tous les chemins y passent : lâcher, glisser au sol, chute forcée d'un
  objet lourd.
- **Ramasser** : `ISTakeGenerator` rend `instanceItem(getGeneratorItemType())`, donc un Cœur (sauf jeu pas relancé, plus bas).
- **Brancher, allumer, éteindre, zone alimentée, sauvegarde, réseau** : rien à ajouter.
- **Sons** : `KV_CoreLoop`, `KV_CoreStarting`, `KV_CoreStopping`, `KV_CoreFailedToStart`, `KV_CoreBackfire`
  (préfixe de la tuile + suffixe, `update` / `setActivated` / `failToStart`).
- **Bruit pour les zombies** : `SoundRadius = 1` du Cœur, donc 0 dans une pièce. Une valeur de 0 voudrait dire 20.
- **Modèle 3D** :
  - `common/media/spriteModels.txt` est lu pour chaque mod (`SpriteModelManager.init`, `mediaFile.common`).
    Exemple réel : CommunityTilePack ;
  - le dessin est celui des radios et des rampes du jeu ;
  - si le modèle manque, ou si le rendu FBO est coupé (`renderModel` @0-7), l'image 2D de la tuile s'affiche.

Le nom de l'objet ne contient pas `.Generator` : sinon il deviendrait un générateur même sans tag.

### Le jeu pas relancé (0.7.3)

La table « tuile → objet » du jeu est faite au premier générateur allumé ou ramassé, puis gardée jusqu'à la fermeture du
programme. Une partie sans le mod, puis une partie avec, sans quitter le jeu : la table ignore le Cœur, et
`getGeneratorItemType` répond `Base.Generator`. Vu en jeu le 28/12/2026 (solo, banc de pz-modkit).

- **Ramasser** : `takeAsCore` (`KV_VisitorCoreServer.lua`) remplace `instanceItem` le temps de `ISTakeGenerator.complete`, puis
  le remet, même si le jeu lève une erreur. Le mod, lui, reconnaît toujours le Cœur à sa tuile (`Core.isCore`).
- **Pas corrigeable en Lua** : le bruit (`IsoGenerator.update`, en Java), 20 cases au lieu d'une. L'usure est sans effet :
  l'état est remis à 100. D'où la ligne du README : quitter le jeu et le relancer après avoir ajouté le mod.
- En multijoueur, rien de tout cela : le serveur est un programme à part, démarré avec le mod.

## Fichiers

| Fichier | Rôle |
|---|---|
| `media/scripts/KnoxVisitor/KV_VisitorCore.txt` | objet `VisitorCore` (15 kg, deux mains, tag générateur, tuile du Cœur, `SoundRadius 1`, sans usure) et modèle `KV_Core` (`static`, `undoCoreScale`) |
| `media/scripts/KnoxVisitor/KV_VisitorCoreSounds.txt` | les 5 sons `KV_Core*` (module Base) : boucle à 0,12 sur 8 cases (`distanceMin = 1` depuis la 0.7.4 ; avant, entendus partout à la même force) |
| `common/media/spriteModels.txt` | tuile `knoxvisitor_core_01` case 0 → `KnoxVisitor.KV_Core` |
| `media/models_X/KnoxVisitor/KV_Core.x`, `media/textures/KnoxVisitor/KV_Core.png` | l'Orbe (1 404 triangles, 0,48 × 0,48 × 0,90 m) |
| `media/textures/KnoxVisitor/KV_CoreTile.png` | image 2D de secours (128 × 256, cadre d'une tuile 2x) |
| `media/textures/Item_KV_VisitorCore.png` | icône 32 × 32 |
| `media/sound/KV_Core*.wav` | bourdonnement doux (synthèse) |
| `lua/shared/KnoxVisitor/KV_VisitorCore.lua` | tuile, `KnoxVisitor.Core.prepareNew(item)`, `isCore`, option, fumées : cœurs connus et garde du personnage (0.5.12) |
| `lua/server/KnoxVisitor/KV_VisitorCoreServer.lua` | garde-plein, chien de garde, fumées, feu, masse, ramassage, debug |
| `lua/client/KnoxVisitor/KV_VisitorCoreClient.lua` | fenêtre d'infos, pas d'option de carburant, curseur de la masse, sous-menu « Visitor's Core » du menu commun [KV debug] (`KV_DebugMenu.lua`) |
| `dev/coeur/fabrique_coeur.py` | refait le modèle, la texture, l'icône, l'image 2D et les sons (avec ses copies : `make_energie.py`, `rendus_energie.py`, `rendu3d.py`, `scene.py`, `toile.py`, `mannequin.py`, `font5x7.py`) |
| `dev/test_core.lua` | banc hors jeu (22 cas, 101 mutations) |

Refaire : `python3 -I -B dev/coeur/fabrique_coeur.py`, puis `lua dev/test_core.lua` et
`lua dev/test_core.lua --mutations`.

Avec `--verifier=<dossier>`, l'outil contrôle que l'Orbe est identique, octet pour octet, à `coeur_v1.x` et
`tex_coeur_v1.png` de la page de choix. C'est fait : identiques.

Couleurs (style du jeu, 01/12/2026) : la texture, l'icône et l'image 2D du mod ne sont plus celles de la page de
choix mais l'Orbe repeinte dans l'esprit graphique de Project Zomboid, comme la soucoupe (style C) : métal gris
terne et poussiéreux à la place de la nacre, cuivre oxydé (vert-de-gris), verre fumé où la bobine se devine à peine,
une faible lueur vert pâle au cœur seulement (aucun pixel vif : le Cœur n'a pas de vraie lumière), cristal éteint,
grain et crasse ; icône sans halo, contour brun foncé de 1 px. Même dépliage : `KV_Core.x` ne change pas. Peintures :
`mats_coeur_style` et `texture_style` dans `make_energie.py`. Notes `pz_style.py` : rendu 100, texture 100,
image 2D 100, icône 100 (avant : 73, 92, 82, 94).

Repère du `.x` : le même que la soucoupe (`docs/soucoupe.md` sur `v0.1/soucoupe`).

- +X ouest, +Y haut, +Z sud, 1 unité = 1 case = 1 m, origine au sol au centre de la case.
- Comme les rendus choisis sont vus du sud-ouest, l'objet est tourné d'un quart de tour, puis passé en miroir
  (ordre des sommets inversé) : fichier (x, y, z) → jeu (−z, y, −x).

## Ce que fait le serveur (serveur et solo ; rien chez les joueurs)

**Toutes les 10 minutes de jeu**, pour chaque Cœur chargé (`getCell():getProcessIsoObjects()`, où
`IsoGenerator.addToWorld` l'inscrit) :

1. **Chien de garde.**
   - Le Cœur est noté `KV_on` quand il est allumé.
   - Si le jeu l'a éteint vide ou cassé (rattrapage d'une longue absence, `update` @331-358) et qu'il est
     branché, il est rallumé.
   - S'il est éteint avec de l'énergie, c'est le joueur qui l'a éteint : `KV_on` est effacé.
2. **Charge à 0** : `setTotalPowerUsing(0)`. C'est un simple champ (@1758), sans paquet. Le calcul par heure ne
   brûle donc plus rien, et la charge sauvée (`modData.totalPowerDraw`) vaut 0, ce qui évite aussi le rattrapage.
3. **Plein (10 L) et état 100**, seulement si la valeur a changé : `setFuel` et `setCondition` envoient chacun un
   paquet (@0-35).

**Fumées** : si un bâtiment est toxique et qu'un Cœur y est allumé, `setToxic(false)`, sauf si un vrai générateur à
essence tourne aussi dans ce bâtiment (ses fumées restent, même sur la case du Cœur depuis la 0.7.2).

- Le jeu pose le drapeau à l'allumage et à chaque heure pleine (`setActivated` @9-43, `update` @164-201).
  `IsoBuilding.setToxic` l'envoie aux joueurs (`GameServer.sendToxicBuilding`), qui le posent chez eux
  (`GameClient`).
- Tant qu'il est posé, chaque mise à jour du personnage lui ôte de la santé **à la tête et au haut du torse**
  (`IsoGameCharacter` : `isToxic`, `isProtectedFromToxic`, `ReduceHealth`, `Head`, `Torso_Upper`), sauf masque.
  Mesuré en solo (42.23.0, 15/12/2026) : **0,024 point par image** à vitesse 1 ; 400 images toxiques ôtent 9,6 points.
- **Jusqu'à la 0.5.11**, le drapeau n'était effacé que chaque minute de jeu, et l'heure pleine tombe juste après
  le passage de la minute : il restait posé **une minute de jeu par heure** (de HH:00 à HH:01, mesuré : 11 mises à
  jour du personnage par heure à vitesse 40, 435 à vitesse 1, soit une dizaine de points par heure en solo), et
  l'icône de mauvaise odeur clignotait à chaque heure. Rapport d'un joueur sur le Workshop, 14/12/2026 : en dormant
  à côté, « il y a une chance infime qu'on meure ».
- **Ordre mesuré dans une image** : le générateur pose le drapeau, puis la mise à jour du personnage lance
  `OnPlayerUpdate` **puis** le blesse, puis vient `OnTick`. Effacé dans `OnPlayerUpdate`, le drapeau ne blesse
  plus jamais (400 images : 0 point perdu ; témoin sans effacement : 9,6 et 9,8 points).
- **Sur un serveur, cela ne suffit pas.** Le serveur ne lance pas `OnPlayerUpdate` (0 appel en 300 ticks) et tient
  sa propre copie de chaque joueur, qu'il blesse lui-même et qui décide de sa mort. Essai du 15/12/2026 (serveur
  dédié, vitesse 40, effacement à chaque tick seulement) : la copie de bob, debout à côté du Cœur, perdait
  **11,9 points au haut du torse à chaque heure pleine**, dans le tick où le jeu pose le drapeau (le serveur
  n'efface qu'à la fin du tick), soit 3,4 points nets par heure avec la guérison ; le jeu de bob, lui, le voyait
  intact. Le torse est passé de 100 à 60,8 en une douzaine d'heures ; puis une perte continue partout (tête et
  torse, sans doute la soif ou la faim : rien bu ni mangé pendant l'essai) s'y est ajoutée, le torse est tombé à 0 à
  18 h 02 et bob est **mort**.
- **Sommeil en solo** (15/12/2026, le personnage couché par terre à côté du Cœur) : avec la correction, 7,7 h de
  sommeil, réveil à l'heure prévue, aucune image toxique ; témoin (comportement de la 0.5.11 remis à chaud) : le
  drapeau revient à chaque heure pleine, 28 images toxiques en 7 h de sommeil, ni réveil ni perte de santé mesurable
  (la guérison du sommeil couvre ces quelques images en solo).
- **Le masque horaire (0.5.12)** empêche le jeu de poser le drapeau. Le générateur ne rend son bâtiment toxique que
  si **sa case** n'est pas « extérieur » (`IsoGenerator.update` lit `IsoGridSquare.getProperties` puis
  `PropertyContainer.has(IsoFlagType.exterior)`). Et l'ordre est mesuré : `EveryHours` tourne dans l'image N, le
  générateur passe l'heure dans l'image N+1 (solo : relevé horaire image 13365, drapeau 13366 ; serveur : 2662 puis
  2663). À `EveryHours`, la case de chaque Cœur allumé d'un bâtiment est donc marquée « extérieur »
  (`getProperties():set(IsoFlagType.exterior)`), puis rendue deux ticks plus tard (`unset`). Une case déjà
  « extérieur » n'est pas touchée ; la case d'un vrai générateur non plus. Essai avec une sonde : 13 effacements en
  13 heures avant, **aucun** ensuite (le drapeau n'est plus posé du tout : ni paquet, ni icône, ni blessure sur le
  serveur).
- **Depuis la 0.5.12**, en plus du masque, le drapeau qui viendrait quand même (allumage, rallumage, rattrapage au
  chargement) est effacé :
  - dès qu'un joueur allume un Cœur (`ISActivateGenerator.complete`, enveloppée sur le serveur) et au rallumage du
    chien de garde, dans la foulée ;
  - dans `OnPlayerUpdate`, pour le bâtiment du personnage (fichier `shared/` : solo, et chaque joueur pour son
    personnage ; chez un joueur, sans paquet) ;
  - à chaque tick sur le serveur et en solo (`OnTick`), pour les Cœurs connus ;
  - chaque minute, en relisant les Cœurs chargés (`Core.known`).
- Un bâtiment toxique sans Cœur connu fait relire les objets au plus une fois par seconde (Cœur posé ou chargé
  depuis la dernière minute). Un « oui, un vrai générateur tourne ici » est gardé une seconde : on ne relit pas les
  objets à chaque image près d'un vrai générateur.
- `setToxic` envoie un paquet à chaque appel sur le serveur. Il n'est donc appelé que si le bâtiment est toxique.

**Option de carburant** : le jeu appelle `ISWorldObjectContextMenu.onAddFuelGenerator`, qui crée elle-même l'option
(`ISWorldObjectContextMenu.lua:565-646`). Pour un Cœur, elle ne fait rien.

**Fenêtre d'infos** : `ISGeneratorInfoWindow.getRichText` et `:setObject` sont enveloppées.

- Elles affichent le titre « Cœur du Visiteur », « Énergie : sans fin », « Aucune fumée » et les appareils alimentés.
- Il n'y a ni essence ni avertissement de fumées.
- Le titre de l'infobulle du menu (`IGUI_Generator_TypeGas`) reste commun à tous les générateurs, car c'est du Java.

## Feu et explosion : le Cœur ne se perd pas

- **Explosion du Cœur lui-même : impossible.** Le jeu ne fait prendre feu ou exploser un générateur qu'à un état
  ≤ 20 (`update` @548-616). Le Cœur reste à 100 : l'usure est d'une chance sur un million par heure, et le serveur
  remet 100.
- **Un feu, ou une explosion qui met le feu, enlève le générateur de la carte** (`IsoGridSquare.BurnWalls` @751-845).
  - Le jeu lance alors `OnObjectAboutToBeRemoved` : en solo par `RemoveTileObject` @191-195, sur un serveur par
    `RemoveItemFromSquarePacket.removeItemFromMap` @344-349.
  - Le serveur note la case dans le ModData global `KnoxVisitor_Core`.
  - Il **repose le Cœur sur sa case** quand elle est chargée et sans `IsoFire` : neuf, éteint et débranché (les
    câbles ont brûlé).
- **Raison** : il n'y a qu'un Cœur par monde, et c'est la récompense du crash. Le perdre dans un feu de cuisine
  serait trop dur. « Il survit au feu » va bien avec un objet extraterrestre.
  - Le reposer tout de suite serait dangereux : la case brûle encore, et la liste des objets est en cours de
    parcours.
  - On ne pose pas d'objet au sol : avec son tag, il redeviendrait tout de suite un générateur.
- Le **ramassage** n'est pas une destruction : `ISTakeGenerator.complete`, exécuté par le serveur, est enveloppé et
  marque le Cœur `KV_taking` avant l'appel.
- **La masse ne casse pas le Cœur** : `ISDestroyStuffAction.isValid` côté serveur, `ISDestroyCursor.canDestroy` côté
  joueur, comme la soucoupe. Toute autre disparition est aussi réparée par le retour.

## Rareté

`KnoxVisitor.Core.prepareNew(item)` prépare un Cœur neuf : état au maximum, et `modData.fuel = 10`, que
`setInfoFromItem` lit une fois le Cœur posé. Il retourne `false` pour tout autre objet.

Le lot « port » (`KV_SiteServer.lua`, `S.RELICS`) met **un seul Cœur par monde**, même sur un serveur, dans la caisse
K-7 la première fois qu'un joueur l'atteint. Il n'y a ni recette ni butin au hasard.

## Multijoueur

| Quoi | Qui |
|---|---|
| Tuile (numéro, nom, son, modèle) | chaque processus, à `IsoWorld.init` (fichier `shared/`) |
| Poser, ramasser, brancher, allumer | actions vanilla : `complete()` tourne sur le serveur (`LuaTimedActionNew.complete` @31-61) |
| Plein, état, rallumage, fumées, retour après le feu | serveur seulement (`server/` s'arrête chez les joueurs). Paquets du jeu (`sync`, `sendToxicBuilding`), seulement si une valeur change |
| Fumées : masque horaire (0.5.12) | serveur et solo : la case du Cœur est « extérieur » de `EveryHours` à deux ticks plus tard ; le jeu ne pose plus le drapeau, et ne blesse donc plus la copie du joueur que tient le serveur |
| Fumées, garde du personnage (0.5.12) | chaque joueur pour son personnage, juste avant sa blessure (`OnPlayerUpdate`) : un drapeau reçu du serveur est effacé chez lui, sans paquet ; le serveur l'efface aussi à chaque tick et le renvoie |
| Fenêtre d'infos, option de carburant, curseur de la masse | chaque joueur, affichage seulement |
| Commande de debug | le joueur demande (`sendClientCommand`, aussi en solo). Le serveur accepte si `getDebug()` ou `Capability.AddItem` (droit vanilla d'ajouter des objets, `ClientCommands.lua:354`) et répond à ce joueur seul |

## Option de partie et traductions (blocs à la fin des fichiers communs)

**Option `KnoxVisitor.CoreEnabled`** (booléen, vrai par défaut) :

- vrai : énergie sans fin ;
- faux : le Cœur est un générateur discret, sans usure, qui brûle de l'essence et fume comme les autres ; le
  carburant et la fenêtre vanilla reviennent.

**Clés de traduction** :

- `ItemName` : `KnoxVisitor.VisitorCore` ;
- `Tooltip` : `Tooltip_KV_VisitorCore` (« Endless power… » / « Énergie sans fin… ») ;
- `IG_UI` : `IGUI_KV_CoreName`, `IGUI_KV_CoreEndless`, `IGUI_KV_CoreNoFumes` ;
- `Sandbox` : `Sandbox_KnoxVisitor_CoreEnabled` et `_tooltip`.

## Plan B (non codé)

Si la tuile créée en Lua ne marchait pas en jeu (journal `[KnoxVisitor] core: tile …`) :

- prendre une tuile vanilla qui n'est **pas** une tuile de générateur, ni ramassable, ni conteneur, comme
  `WorldObjectSprite` du Cœur. La table tuile → objet resterait unique ;
- donner le modèle par objet (`setSpriteModelName`, le chemin de la soucoupe), posé par un passage du serveur.

## Essai en jeu (⏳)

1. Lancer avec `-debug`, partie solo. Dans `console.txt`, chercher `[KnoxVisitor] core: tile knoxvisitor_core_01_0 id
   2076704256`.
2. Clic droit sur le sol : **[KV debug] > Visitor's Core** > *Spawn a Visitor's Core in my inventory*. Le personnage dit
   « KV debug: Visitor's Core added… ». Vérifier l'icône, le poids de 15 et l'infobulle « Endless power ».
3. Le poser dans une maison :
   - on doit voir l'Orbe en 3D, à la taille d'un objet de 90 cm ;
   - si c'est une image 2D (Orbe plate), le modèle n'est pas relié ;
   - s'il n'y a rien, ou un carré rose, la tuile n'a pas d'image.
4. Brancher (Électricité 3 ou revue), puis allumer. Attendu :
   - bourdonnement doux, entendu de près seulement ;
   - lumière et frigo alimentés ;
   - fenêtre d'infos « Énergie : sans fin / Aucune fumée » ;
   - pas d'option « Ajouter du carburant » ;
   - aucune heure pleine ne blesse le personnage, même endormi à côté (0.5.12 : icône de mauvaise odeur jamais vue).
5. Attendre quelques heures (ou *Service loaded cores now*) : toujours plein, état 100.
6. Éteindre, débrancher, ramasser : on doit récupérer un **Cœur du Visiteur**, pas un générateur rouge.
7. Feu (debug) sur sa case : le Cœur disparaît, puis revient une fois le feu éteint (dans les 10 minutes de jeu).
8. Multijoueur (serveur `-debug`, ou administrateur) : refaire les étapes 2 à 6 ; un second joueur voit l'Orbe et
   entend le son.
9. À signaler : le texte de la fenêtre, le volume du son, un Orbe tourné ou en miroir (relancer l'outil avec un autre
   repère), les lignes `[KnoxVisitor] core:` de `console.txt`.
