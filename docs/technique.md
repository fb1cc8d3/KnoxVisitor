# Knox Visitor : comment ça marche (détail technique)

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

Version du mod : 0.7.5 ; code du jeu vérifié : 42.22.2. Ce fichier reprend en entier la section « Comment ça marche »
de l'ancien README (avant la refonte publique du 2026-12-04), avec chaque preuve : `Classe.méthode`, lignes `@n` du
bytecode lu avec `dev/jdis.py`, fichiers Lua du jeu. S'y ajoutent les parties techniques des anciennes sections
« Compatibilité », « Limites connues », « Langues » et « Menu de debug ». Le README garde la version courte pour les
joueurs. ⏳ = pas encore vu en jeu ; l'état de chaque essai est dans le [CHANGELOG](../CHANGELOG.md) et dans
[essais.md](essais.md).

Sommaire : [Le site](#le-site) · [La soucoupe et le camion](#la-soucoupe-et-le-camion-en-3d) ·
[La caisse K-7](#la-caisse-k-7) · [Le Rayon](#le-rayon-du-visiteur) · [La Lame](#la-lame-du-visiteur) ·
[Le Cœur](#le-cœur-du-visiteur) · [Les papiers](#les-papiers-et-la-carte) · [Le convoi](#le-convoi-de-larmée) ·
[Le pilote](#le-pilote-030) · [La balise](#la-balise-de-détresse-050) · [Contrôles du code](#contrôles-du-code) ·
[En jeu](#en-jeu--le-texte-joueur-complet) · [Menu de debug](#le-menu-de-debug-administrateur) · [Ce que le mod change dans le jeu](#ce-que-le-mod-change-dans-le-jeu-de-base) ·
[Limites connues](#limites-connues) · [Langues](#langues)

## En une phrase

En une phrase : le serveur choisit l'endroit à partir de la graine du monde, construit le site case par case quand la
carte se charge, et donne les objets du Visiteur à la caisse K-7 ; les objets eux-mêmes sont des objets du jeu
(arme à feu, arme de mêlée allumable, générateur) que le mod garde chargés et neufs.

Les points ci-dessous disent où ils ont été vérifiés (code du jeu 42.22.2, lu dans les fichiers Lua du jeu et dans
le jar avec `dev/jdis.py`, ou en jeu). ⏳ = pas encore vu en jeu.

## Le site

- **L'endroit est calculé, pas tiré au hasard** : un nombre tiré de la graine du monde, haché parmi les 9 endroits
  (`KV_SiteServer.lua`, `S.choose`) ; sans graine, le nom de la sauvegarde ; en dernier recours seulement, `ZombRand`.
  Pourquoi : le ModData global n'est enregistré qu'aux sauvegardes complètes ; après un plantage, un endroit tiré au
  hasard pouvait changer et faire un second site (revue I-1). (vérifié : `GlobalModData.save` appelé par
  `GameWindow.save` @417 et `ServerMap.QueuedSaveAll` @146 ; graine lue avant `OnInitGlobalModData` :
  `IsoWorld.init` @1949 et @2863 ; `WorldGenParams:getSeed` dans Umbrella)
- **Les endroits pris par un mod de carte sont écartés** (0.2.1) : avant de hacher, le serveur retire de la liste
  chaque endroit qui a une pièce de bâtiment à moins de 60 cases de son centre (`Site.spotProblem`,
  `IsoMetaGrid:countRoomsIntersecting`, qui lit les pièces de toutes les cellules chargées, mods de carte compris).
  Le choix se fait donc à `OnLoadedMapZones`, quand la carte est lue, et plus à `OnInitGlobalModData`, quand les fils
  qui lisent les `.lotheader` tournent encore (vérifié : `IsoWorld.init` lance la lecture @2076 `CreateStep1`,
  `GlobalModData.init` @2863, attend les fils @3089 `CreateStep2`, puis `OnLoadedMapZones` @3251 ;
  `IsoMetaGrid.countRoomsIntersecting` et `IsoMetaCell.getRoomsIntersecting`, pièces « emptyoutside » non comptées).
  Sur la carte vanilla, aucun endroit n'est écarté (la pièce la plus proche est à 103 cases : `dev/cartes/verif_endroits.py`),
  donc l'endroit d'un monde ne change pas. Rattrapé à la première minute de jeu si l'événement ne vient pas.
- **« Chaque minute de jeu »** (site, balise, pilote, tenues) veut dire aussi : au moins toutes les 4 secondes réelles depuis la
  0.7.3 (`KV.everyMinute`, `KV_Core.lua`). Une minute de jeu dure 60 s avec une journée en temps réel.
- **Construction case par case** : l'événement `LoadGridsquare` met chaque case chargée en file ; au plus 64 cases
  par tick ; un balayage à la première minute puis toutes les 10 minutes rattrape les cases déjà chargées. Chaque case
  construite porte une marque enregistrée avec la carte : jamais construite deux fois. (vérifié :
  `IsoChunk.doLoadGridsquare`, `IsoGridSquare.save` @577-608 et `load` @1083-1105)
- **Nettoyage** : arbres, buissons, herbes hautes et rochers sont enlevés ; tout autre objet (construit par un joueur,
  culture) bloque la case. **Sol** : seul le sol naturel change, avec la recette du jeu pour creuser
  (`Commands.object.shovelGround`, `ClientCommands.lua:183-216`) puis `transmitUpdatedSpriteToClients`. L'érosion est
  coupée sur les cases du site (`Commands.erosion.disableForSquare`, `ServerCommands.lua:62-67`) : l'herbe ne
  repousse pas.
- **Objets du site** : `IsoObject.new` + `AddTileObject` + `transmitCompleteItemToClients` (comme `MOCampfire.lua`) ;
  les caisses sont remplies avant l'envoi et marquées « fouillées » : pas de butin au hasard en plus.
- **La finition du camp** (0.1.2, `KV_SitePlan.lua`, en-tête § 4 et étape 7 `stepEdges`) : les clôtures, murets de
  sacs, cabines de WC et murs sont des **tuiles de bord** posées sur le bord nord ou ouest d'une case (le bord tourne
  avec le plan) ; deux bords d'une même famille sur une case prennent la tuile de coin. **Règle des points** : à chaque
  coin de case, on compte les bords d'une famille qui y arrivent ; un bout de ligne ou un coin reçoit un poteau (la
  tuile « avec poteau » si le point est le coin nord-ouest de sa case, sinon le poteau seul, jamais sur une case
  occupée), et le barbelé a un poteau toutes les 3 cases, comme sur la carte. Les panneaux sont des objets muraux
  (`MoveType = WallObject`) : posés seulement sur un bord, `Facing S` sur un bord nord, `Facing E` sur un bord ouest.
  Sur une case, le serveur pose les bords, puis les objets, puis les panneaux : l'ordre des tuiles de la carte du jeu.
  Tout se calcule avec `KnoxVisitor.hash` : le même camp à chaque chargement et chez chacun. (vérifié : propriétés des
  tuiles dans `media/tile_definitions` avec `dev/pz_tiles.py` ; carte du jeu lue dans les `.lotheader`/`.lotpack`)
  ⏳ en jeu (collision du grillage, sacs enjambés, cabines).
- **La porte et le couloir** (demande du joueur) : `KV_SiteLayouts.lua` donne à chaque taille un couloir
  `corridor = { u0, v0, u1, v1 }` de 5 cases, dans l'axe de la piste, de la piste au bord du cratère ; ses cases
  deviennent des ornières (sol de terre, sorte `ruts`, boue une case sur cinq, bords irréguliers tirés dans le repère du
  plan) et ses abords sont nettoyés. Le banc `dev/test_site.lua` contrôle, sur les 27 plans (9 endroits × S, M, L), en
  L avec et sans miroir du poste, avec le camion en accessoire ou en véhicules, et dans les 4 rotations de chaque
  taille : aucun objet, aucune clôture et aucun véhicule dans le couloir ni en travers de la piste devant la porte,
  porte de 7 cases dans l'axe, battants rabattus, cordon complet ailleurs, piste du monde alignée sur le couloir. Avec
  le convoi qui roule (0.2.0), le cas « convoi et camp » refait tout cela sur 72 plans L (9 endroits × 4 rotations,
  poste en miroir ou non) et contrôle en plus les boîtes du tracteur et de la remorque : dans leur place, hors de la
  porte, de ses battants, du couloir et de la piste, rien dessous. Avec la guérite et le mirador (0.1.3), il contrôle
  aussi qu'ils ne touchent ni la place du convoi, ni ses boîtes, ni le couloir, ni la porte, que le convoi est le même
  sans eux, et qu'aucun zombie ne naît sur leurs cases ni, déplacé par eux, contre le convoi.
- **Zombies** : `addZombiesInOutfit` côté serveur, toujours par `KnoxVisitor.Dress.spawn`
  (`server/KnoxVisitor/KV_Dress.lua`, 0.4.0) ; les soldats portent la tenue du jeu `ArmyCamoGreen` (0.4.1 ; de la
  0.1.0 à la 0.4.0, `KV_ArmyCombat`, une copie avec casque et gilet toujours présents : voir plus bas).
  Aucun ne naît sur une case qui touche un
  véhicule, le convoi (toute sa place), le camion ou la soucoupe (8 voisines : le modèle 3D déborde de ses cases), sauf
  si toute sa zone y touche. La zone « LA CHARGE » du poste prend une colonne de plus de chaque côté (u = -7 à 0 ;
  0.2.0, et 0.1.3 pour le camion) : ses 4 zombies ne naissent plus contre la remorque, le camion ou la moitié B ;
  aucun zombie ne touche un véhicule aux 27 plans avec les nombres par défaut (2 700), ni le convoi aux 72 plans du cas
  « convoi et camp » (12 960) (en 0.1.2, 32 sur 2 700, tous ceux de cette zone ; en 0.1.1, 11 % des zombies naissaient
  contre un véhicule).
- **Habiller pour de bon** (0.4.0, essai du 2026-12-02 : beaucoup de zombies du poste nus). `addZombiesInOutfit` crée
  le zombie, lance `OnZombieCreate`, le note dans la réserve de la population avec sa tenue **de ce moment** (0 en solo,
  celle de la zone sur un serveur), tire son sexe, puis l'habille (`LuaManager$GlobalObject.addZombiesInOutfit`
  @129-320, `VirtualZombieManager.createRealZombieAlways` @39-44 puis `ZombiePopulationManager.registerZombie`
  @184-193) ; la ligne « Spawning new … Zed, Dressed in … » de la console donne le nom demandé, avant l'habillage. Le
  zombie reste **nu** si un vêtement de sa tenue n'est pas encore chargé (`IsoZombie.dressInNamedOutfit` @51-67 ; seul
  un zombie déjà affiché est rhabillé quand le vêtement arrive : `IsoZombie.clothingItemChanged` @5-71,
  `ModelManager.Add` @246), ou si la tenue n'existe pas pour son sexe (`PersistentOutfits.pickOutfitFemale` @12-17 :
  le Ghillie, homme seulement, avait 10 % de femmes ; maintenant 0). `KV_Dress.lua` habille donc le zombie **dans
  `OnZombieCreate`**, avant sa fiche ; passe son sexe à `addZombiesInOutfit` (100 ou 0 %) ; lui remet ensuite le même
  numéro de tenue que la fiche (`dressInPersistentOutfitID`) ; et rhabille quelques instants plus tard, avec le même
  numéro et `resetModelNextFrame`, ceux qui sont nés nus (le numéro est comparé : le jeu réutilise les objets
  zombie). Une ligne « dress: » par minute de jeu dans la console dit combien sont nés habillés, nés nus, rhabillés.
  En multijoueur, tout se passe sur le serveur ; les joueurs reçoivent le numéro de tenue avec le zombie
  (`ZombiePacket.set` @15-18) et habillent par lui. Le pilote passe par le même chemin.
  0.4.1 (journal, vidéos et capture du joueur du 2026-12-03 : des soldats en culotte au site, des vêtements qui
  changeaient sans cesse) : **un vêtement du jeu utilisé par une tenue de mod doit être déclaré dans le
  `fileGuidTable.xml` du mod**. La version 42 préfixe chaque GUID par le mod qui le déclare (« game-… »,
  « KnoxVisitor-… » : `ZomboidFileSystem.loadFileGuidTable` @54-61 et @174-219, `FileGuidTable.setModID` @27-38) et
  une tenue de mod cherche ses vêtements avec le préfixe du mod (`OutfitManager.parse` @87-110,
  `ClothingItemReference.setModID` @0-46) ; un vêtement non déclaré est sauté sans message
  (`OutfitManager.getClothingItem`, `HumanVisual.dressInOutfit` @236-248) et il ne reste que la culotte au hasard
  (`IsoZombie.dressInNamedOutfit` @68, `UnderwearDefinition.addRandomUnderwear` @14-25 : rien dans 29 % des cas). Les
  34 vêtements du jeu de nos tenues sont maintenant déclarés (le banc le contrôle) ; les soldats portent la tenue de
  base du jeu (demande du joueur) ; un zombie en sous-vêtements seulement compte comme nu, et le balayage du site ne
  rhabille jamais un zombie habillé. ⏳ en jeu.
- **Tous les types de militaires** (0.4.0, choix du joueur ; 0.4.1 : les soldats en masque à gaz retirés, voir plus
  haut) : deux tenues de plus dans `clothing.xml`, homme et femme
  chacune, GUID neufs. `KV_ArmyNBC` est `KV_ArmyCombat` avec le masque NBC du jeu (`Hat_NBCmask`) au lieu du casque,
  et sans les lunettes : le masque (`FULL_HAT`) exclut le chapeau, les masques et les lunettes
  (`BodyLocations.lua:129-135`). `KV_HazmatArmy` est la tenue `HazardSuit` du jeu (la combinaison seule) avec notre
  combinaison : vêtement `clothing/clothingItems/KV_HazmatSuitArmy.xml` (copie de `HazmatSuit.xml` : mêmes maillages
  `Bob_Hazmat`/`Kate_Hazmat`, mêmes masques du corps), GUID neuf dans le `media/fileGuidTable.xml` du mod (le jeu y
  relie un GUID de tenue à un vêtement), texture `textures/Clothes/Hazmat/KV_HazmatSuitArmy.png`. Le jeu lit la texture
  à `media/textures/` + `textureChoices` + `.png` (`ModelInstanceTextureCreator.addClothingItem`), sans tenir compte des
  majuscules (`ZomboidFileSystem.getString`). L'objet `KnoxVisitor.HazmatSuitArmy` (`KV_Clothing.txt`) est une copie
  exacte de `Base.HazmatSuit` avec son vêtement et son icône : le jeu en a besoin pour mettre la combinaison sur le
  cadavre, et ne relie un vêtement qu'à un seul objet (d'où un vêtement à nous plutôt que `HazmatSuit`) ; la bouteille
  d'oxygène vient de l'étiquette `scba` (`ItemCodeOnCreate.onCreateGasMask`), son modèle au sol `Hazmat_Ground` est
  cherché dans le module Base (`ScriptBucketCollection.getScript` @45-63). Le mélange (`P.MIX` de `KV_SitePlan.lua`) se
  fait après le placement, zones inchangées : dans chaque catégorie, round(n × part ÷ part de la catégorie) zombies
  changent de tenue ; les combinaisons les plus loin du centre du cratère deviennent kaki (les jaunes restent au plus
  près) ; jusqu'à la 0.4.0, des soldats en casque passaient aussi en masque à gaz (retirés en 0.4.1) ; le poste suit la
  même règle avec ses propres nombres. Le serveur écrit le compte par tenue
  (`zombie outfits: site … ; post …`).
- **Les zombies de la région** (0.4.0) : le jeu habille un zombie ordinaire selon la zone de sa case — en solo à son
  premier affichage, sur un serveur dès sa création (`ZombiesZoneDefinition.dressInRandomOutfit` @8-106,
  `pickPersistentOutfit` @0-35). Le mod ajoute sa définition `ZombiesZoneDefinition.KV_Site`
  (`shared/KnoxVisitor/KV_SiteZone.lua` : `ArmyCamoGreen` 126 (0.4.1), `KV_HazmatArmy` 44, `HazardSuit` 30, total
  200, les parts du site ; `maleChance = 70`) et le serveur pose à
  `OnLoadedMapZones` une zone `ZombiesType` nommée `KV_Site` sur le rectangle du plan plus 8 cases
  (`getWorld():registerZone`). La zone « Army » du jeu ne suffirait pas : ses chances font 15 sur 100, le reste est
  habillé en civil (`getRandomOutfitInSetList` @36-61) ; ici le total dépasse 100, toujours une de nos tenues. Les
  zones sont enregistrées avec la carte (`map_zone.bin`) et reviennent avant `OnLoadedMapZones` : le serveur cherche la
  sienne (nom et type) avant d'en poser une, retire les doublons et l'ancienne taille, et n'en pose pas si le site est
  coupé avant d'avoir commencé. Les joueurs n'en ont pas besoin (ils habillent par le numéro reçu). Limite : un zombie
  déjà vu ailleurs garde sa tenue. Le jeu ne permet pas de baisser le nombre de zombies de la région depuis Lua (la
  densité est lue une fois, en natif : `MapCollisionData.init` @317-336).
- **Véhicules** : `addVehicleDebug` côté serveur ; `Base.KV_PickUpTruckCamo` et `Base.KV_PickUpVanCamo` sont des
  copies des pick-up camouflés du jeu avec `neverSpawnKey = true`, donc sans clé (vérifié :
  `BaseVehicle.trySpawnKey` @15-18). Sans clé, le jeu propose « Faire les fils » à Électricité 1 et Mécanique 2, ou
  avec le trait Cambrioleur (`ISVehicleMenu.lua:94-118`). ⏳ en jeu. 0.4.0 : `Base.KV_VanAmbulance` (l'ambulance du
  camp) et `Base.KV_CarLightsKST` (la voiture du barrage) sont des copies **exactes** de `VanAmbulance` et
  `CarLightsKST` du jeu, avec la même ligne en plus. `CarLightsKST` n'a pas de `template!` (qui rechargerait tout le
  véhicule d'un modèle : `VehicleScript.Load` @1742-1795) ; ses `template =` ne copient que zones, pièces, places,
  sons, roues et physique (`VehicleScript.LoadTemplate` @89-537) : `neverSpawnKey` reste vrai (banc : copie exacte
  contrôlée sur le script du jeu installé). 0.7.2 : le jeu range deux choses **par nom de script**, qu'une copie n'a
  donc pas. Le butin : `VehicleDistributions[1]`, où `KV_VehicleLoot.lua` donne à chaque copie la table de son modèle
  (avant : boîte à gants, sièges et coffre toujours vides), et au
  tracteur du convoi celle d'un camion lourd de l'armée (`VehicleDistributions.ArmyHeavy`). Le dessin de la fenêtre Mécanique :
  `ISCarMechanicsOverlay.CarList`, atteint par `carMechanicsOverlay = Base.<modèle>` dans le script. La place :
  `addVehicleDebug` met le centre du véhicule au **coin nord-ouest** de la case et le tourne de ± 0,2 rad au hasard ;
  le plan donne la case du milieu de la bande (`stepUnits`), puis le serveur remet l'angle (`setAngles`).
- **Le barrage de police** (0.4.0, `shared/KnoxVisitor/KV_SiteRoadblock.lua`, étape 9c du plan, après tous les
  zombies) : au premier point de la piste (`Site.ROUTES[endroit][taille].road[1]`, la case de la route la plus proche
  de la piste aux 9 endroits : bord de la route goudronnée, ou du chemin de terre à I). Ses morceaux sont décrits dans
  un repère « route au sud, piste vers le nord » (u = côté, a = distance à la route, a = 1 = première case hors de la
  route), tourné selon le premier segment de la piste (toujours droit) par les rotations du plan (`P.rot`,
  `P.rotEdge` pour les murets de sacs, posés sur le bord côté site de la rangée a = 1, `P.rotDir` pour les barrières
  et les véhicules, `P.rotPoint` pour le point de pose d'un véhicule). La police et l'armée sont toujours du même côté
  vu de la route. Cônes : 5 cases en travers de la bouche (u = -2 à 2) ; ce sont des « Road Cone » du jeu (`HitByCar`,
  sans `solid`, `solidtrans` ni `StopCar`) : rien qui bloque un véhicule sur la voie. Murets (u = ±3, ±4), barrières
  `solidtrans` (u = ±3, a = 2), véhicules sur une place de 2 × 6 cases (u = 3-4, a = 3-8), posés au coin de case qui
  met leur axe à 3,5 cases de celui de la piste (`addVehicleDebug` pose au coin nord-ouest de la case donnée et tourne
  de ±0,2 radian au hasard : `LuaManager$GlobalObject.addVehicleDebug` @60-159) ; leur boîte (extents × échelle du
  modèle, `VehicleScript.Loaded` @0-43) reste à plus de 2,2 cases de l'axe : le convoi (3,45 cases de large) passe à
  ±0,4 case près (banc). Un morceau sauté quand sa case est déjà prise par le camp, quand ce qui bloque tomberait sur la
  bande de la piste (5 cases de large, 5 × 5 autour d'une diagonale), quand un zombie toucherait un véhicule ; une ligne
  `roadblock at …` par plan dans le journal, avec ce qui est sauté. Au moment de construire, un morceau n'est posé que
  sur un sol naturel de la carte (`blends_natural_01_*`) : jamais sur la chaussée d'une route élargie par un mod de
  carte, un trottoir, un plancher ou l'eau (une seule ligne `roadblock: … not placed` par session). Une seule fois :
  tuiles et zombies avec leur case (marque `KV_sq`), véhicules en unités « vehicle » du plan. Le barrage est figé au
  début du site (`d.roadblock`) ; chaque case construite avec lui reçoit la marque `KV_rb`, qui le retrouve après un
  arrêt brutal (ModData global perdu) ; au début, le serveur cherche aussi une case déjà construite parmi les cases
  chargées avant de croire à un nouveau site.
- **Ce qui prend plusieurs cases** (caisse K-7, véhicules, camion, toits de la baraque et de la guérite, mirador) est
  posé quand toutes ses cases sont construites, et noté « fait » avant la pose. Une caisse K-7 sans case libre est
  réessayée toutes les 10 minutes de jeu.
- **La guérite et le mirador** (0.1.3, `KV_SiteBuildings.lua`, étape 5c du plan ; emplacements : clé `buildings` de
  `KV_SiteLayouts.lua`) : le plan dit tout, le serveur pose tout. La guérite tourne avec le plan (porte toujours côté
  couloir) ; ses murs sont des tuiles de bord, comme la baraque, avec la face intérieure ou extérieure choisie après la
  rotation, et son toit plat est une unité « toit » sur ses 6 cases seulement. Le mirador est posé tel quel dans le
  repère du monde (son escalier monte toujours vers l'ouest, comme tous les miradors de la carte : le jeu n'a pas
  d'escalier métallique dans l'autre sens) ; seul son emplacement tourne. Ses marches et ses étages (z = 1 à 3) sont
  une unité « bâtiment » posée par le serveur (`S.placeBuilding`), niveau par niveau, les sols d'abord : les cases qui
  manquent sont créées comme pour le toit, les sols par `addFloor` puis `transmitCompleteItemToClients`, les marches et
  les objets comme tout le site. **Une marche posée ainsi est le même objet que les marches de la carte** : le jeu ne
  fait une classe à part que pour les portes, fenêtres, lampes, radios… (`CellLoader.DoTileObjectCreation`), l'escalier
  passe par `IsoObject.getNew` ; son type `stairsBW`/`MW`/`TW` vient de la tuile (`IsoWorld.LoadTileDefinitions`,
  `IsoSprite.setTileType`) et `AddTileObject` → `RecalcAllWithNeighbours` → `RecalcProperties` le note dans la case
  (`HasStairs`, `getStairs`) ; comme l'escalier construit par un joueur (`buildRecipeCode.lua:270-306`), le palier a son
  sol et la case au-dessus de chaque marche est créée. **Jamais deux fois** : marque `KV_bld` sur chaque case du
  mirador, enregistrée avec sa case (le mirador peut couvrir deux morceaux de carte), et `KV_roof` sous le toit de la
  guérite ; après un arrêt brutal, seules les cases sans marque sont posées. **Pas sur un monde d'avant la 0.1.3** :
  le toit et le mirador ne se posent que si toutes leurs cases ont été construites avec eux (marque `KV_bsq`), jamais
  au-dessus de l'ancien nid de sacs. Un joueur qui arrive plus tard reçoit le morceau de carte avec tous ses niveaux
  (`IsoChunk.Save` @277-402). Les étages et les toits sont des « structures orphelines » : le jeu les cache quand ils
  passeraient devant le joueur, comme le toit de la baraque. La vue du haut ne porte pas plus loin
  (`IsoGameCharacter.calculateVisibilityData` ne lit pas l'étage), mais passe par-dessus ce qui est au sol
  (`LosUtil.lineClear` avance en 3D). Le banc contrôle 39 plans (9 endroits × S, M, L, plus les 4 rotations de chaque
  taille) : rien dans le couloir ni dans la porte, rien du plan perdu, escaliers complets, toits seulement sur
  l'intérieur, et sur un serveur simulé : posé une seule fois (aussi après un arrêt brutal qui perd la moitié du
  mirador), vu par les joueurs connectés et par un joueur arrivé plus tard. ⏳ en jeu.
- **Le sol du cratère** (`KV_SitePlan.lua`, en-tête § 3) : une matière par case (herbe, argile, terre, brûlé), tirée
  d'un champ de distance (ovale étiré vers l'avant, sillon qui ondule) et d'un bruit fixe calculé avec
  `KnoxVisitor.hash` dans le repère du plan : pas de hasard, la même forme à chaque chargement et chez chacun, tournée
  avec le site. Une case dont les 4 voisines ont une même autre matière la prend : aucune case isolée. Les bords
  suivent la règle des chemins de la carte : demi-case pour deux côtés qui se suivent, bande pour un côté, de la bonne
  matière (propriétés `FloorAttachmentN/W/E/S` des tuiles), et **jamais un morceau de brûlé tourné vers une case non
  brûlée** (la cause des dents noires de la 0.1.1). Un fondu accroché ne peut être ni décalé ni teinté case par case
  (`IsoObject.AttachExistingAnim` écrit décalage et teinte dans le sprite partagé, lu avec `dev/jdis.py`) : les
  limites suivent donc la grille des cases, comme les chemins de terre de la carte. La glissade de la moitié B suit la
  même règle. ⏳ en jeu.
- **Les bords de la piste** (0.4.0, version A « demi-cases vanilla », choisie par le joueur ; `KV_SitePlan.lua`,
  `grassEdges`, en-tête § 3 d) : la piste, le parc et les ornières suivent la règle des chemins de terre de la carte,
  comme l'aire : deux côtés d'herbe qui se suivent → la **demi-case d'herbe** (+1 N+W, +2 E+S, +3 S+W, +4 E+N), un côté
  seul → la bande (+8 à +11), dans le bloc d'herbe du sol d'origine. Preuve, lue dans les 4 065 `.lotpack` de la
  carte : 343 151 cases de terre portent une demi-case d'herbe, 6 479 cases une demi-case de terre. En 0.3.x, des bandes
  seulement : sur une diagonale (endroit I), chaque case du bord gardait sa pointe, d'où des dents en escalier vues en
  jeu. Une diagonale de la piste a maintenant **4 rangées** (`stepClasses`, une de plus du côté `(sy, -sx)`) : les
  demi-cases mangent une demi-rangée de chaque bord et la terre visible reste large d'environ 2,1 cases. Rien de nouveau
  sur le réseau (un sol et ses fondus par case, comme avant). Une case déjà construite n'est jamais refaite : un site
  déjà posé garde ses anciens bords. Le banc contrôle chaque case de terre de la piste sur les 27 plans et les 4
  rotations de I. ⏳ en jeu.
- **L'aire** : la grille `industry_01_38` est **accrochée** sur la terre (posée en sol, ses trous laisseraient voir du
  noir) ; `IsoObject.renderAttachedSprites` dessine tous les sprites accrochés, et le paquet `UpdateItemSprite` les
  envoie aux joueurs. ⏳ en jeu (si la grille ne s'affichait pas, il reste l'anneau de terre).
- **Le toit de la baraque** : une tuile de **sol** (`industry_trucks_01_38`, `solidfloor`) posée par le serveur à
  z = 1 au-dessus de chaque case intérieure, une fois la baraque construite (sinon, sous le toit, les cases ne seraient
  plus « dehors » et resteraient vides), comme le serveur vanilla pose un étage : `isValidSquare`,
  `createNewGridSquare(x, y, z, true)`, `EnsureSurroundNotNull` (`ISBuildIsoEntity.lua:528-537`), `addFloor` puis
  `transmitCompleteItemToClients` (`ISWoodenFloor.lua:6-8`), `RecalcAllWithNeighbours(true)`
  (`buildRecipeCode.lua:282-299`). Jamais deux fois : marque `KV_roof` sur la case du dessous, enregistrée avec la
  carte, et rien sur une case de l'étage qui a déjà un sol (celui d'un joueur reste). Le jeu B42 cache un tel toit
  quand il passerait devant le joueur : une case sans bâtiment de la carte qui a un sol à l'étage est une « structure
  orpheline » (`FBORenderCutaways$OrphanStructures.calculateOrphanStructureSquare`,
  `IsoGridSquare.getPlayerBuiltFloor`, `IsoCell.GetBuildingsInFrontOfCharacter`, `FBORenderCutaways.shouldRenderBuildingSquare`).
  Un toit en pente (tuiles `roofs_*` ou de tente, sans `solidfloor`) ne serait pas caché. Chez le joueur,
  `IsoObject.loadFromRemoteBuffer` crée les cases de l'étage qui manquent et `AddItemToMapPacket.processClient`
  recalcule ce qui cache ; un joueur qui arrive plus tard reçoit le morceau de carte avec son étage. ⏳ en jeu.

## La soucoupe et le camion en 3D

- Un objet du monde par morceau : une tuile du jeu pour la collision (`boulders_0` qui bloque, ou
  `street_decoration_01_48` qui laisse passer) et un modèle 3D donné par
  `setSpriteModelName("KnoxVisitor.<morceau>_r<rotation>")`. Soucoupe : 70 morceaux (moitié A 33, avec sa bâche ;
  moitié B 25 ; débris 12). Camion : 83 morceaux (camion 60, moitié B 23) sur 61 cases, 1 ou 2 morceaux par case. Au
  cratère : moitié A + débris avec le poste (L), A + B + débris sans. (vérifié : `IsoObject.getSpriteModel`,
  `IsoObject.render`, `SpriteModel.Load` ; repère et preuves dans [docs/soucoupe.md](soucoupe.md)) ✅ en jeu le
  30/11 pour la première soucoupe, d'avant la bâche (62 morceaux : affichage, blocage, 4 rotations) ; soucoupe
  refaite dans Blender (0.2.0) et camion ⏳.
- 0.2.0 : la soucoupe est **refaite dans Blender** (`dev/blender/soucoupe.py`), même design « Sous la bâche » mais
  la cassure se lit : peau arrachée le long de la cassure et structure à nu vue de haut, dôme brisé, déchirures, bâche
  sur un bout de la moitié A seulement, débris vers la glissade ; la moitié B est le même modèle au cratère, sur le
  camion statique et sur la remorque du convoi. En rotation 180 et 270 du site (endroits A, B, C, F, I), on voit le dos
  de la moitié A : la cassure se lit par le dôme ouvert, les déchirures et la couronne dentelée, pas par la coupe
  ([docs/soucoupe.md](soucoupe.md#020--la-soucoupe-refaite-dans-blender)).
- La masse ne les casse pas : `ISDestroyCursor.canDestroy` (joueur) et `ISDestroyStuffAction.isValid` (serveur)
  refusent les objets marqués.

Repère, découpe en morceaux et preuves : [soucoupe.md](soucoupe.md). Le camion statique de la 0.1.0 (avec la
moitié B sanglée sur le plateau) reste dans les mondes commencés en 0.1.0 et sert de repli si le convoi ne peut pas
être posé : son rendu est dans [developper.md](developper.md#les-images-du-dépôt).

## La caisse K-7

- Chaque minute, le serveur regarde les joueurs à 3 cases ou moins de la caisse, au même étage
  (`KV_SiteServer.lua`, `S.checkK7`). Clé : `user:<nom du compte>` sur un serveur, `world` en solo ; le Cœur a
  toujours la clé `world`.
- Multijoueur : le Rayon et la Lame vont dans l'inventaire du joueur (`AddItem` puis `sendAddItemToContainer`, comme
  `ClientCommands.lua:229-230`), sinon un autre joueur pourrait prendre le sien dans la caisse commune (revue I-3).
- « Déjà donné » est noté dans le ModData global **et** dans celui de la caisse, enregistré avec son morceau de carte
  au plus tôt (`IsoObject.transmitModData` → `flagForHotSave`, revue I-2 ; en solo tout de suite, sur un serveur dédié
  quand le morceau se décharge : mesuré le 27/12/2026 sur un serveur tué après 5 minutes sur place). Filet en plus : rien de nouveau si le
  joueur porte déjà un objet à son nom.

## Le Rayon du Visiteur

<img src="images/icone_charge.png" width="64" alt="Icône de la Charge du Rayon du Visiteur">

- Un zombie a jusqu'à 3,8 de santé, et le jeu multiplie les dégâts d'une arme à feu par 0,05 dans un bras ou une
  jambe (`IsoZombie.resetForReuse`, `CombatManager.applyRangeHitLocationDamage`) : augmenter les dégâts ne suffirait
  pas. Le mod descend la santé du zombie à 0,0001 dans `OnWeaponHitCharacter`, **avant** que le jeu applique les
  dégâts ; le jeu tue ensuite le zombie par son chemin normal (tué compté, mort décidée par le serveur). Le mod
  n'appelle jamais `Kill`. Si le jeu ignore le coup, la santé est rendue au tick suivant. (vérifié :
  `IsoGameCharacter.Hit` lance l'événement @115-125, avant `processHitDamage` @261 et `hitConsequences` @275)
- **Le compte du tueur en multijoueur (0.5.7)** : quand le jeu du joueur n'applique pas lui-même le coup, c'est le
  serveur qui tue et compte le zombie (`getZombieKills()`) ; le jeu du joueur ne reçoit ce compte qu'à la connexion
  (`ConnectedPacket`) : l'écran du personnage (« Zombies tués ») oubliait ces zombies jusqu'à la reconnexion (banc
  pz-modkit du 09/12/2026, au milieu de 45 zombies : 3 sur le serveur, 1 chez le joueur). À l'image suivante, si le zombie est mort, le serveur envoie au tueur son
  compte (`KV.sendKills`, commande `kills`) et son jeu le pose avec `setZombieKills` s'il est plus grand
  (`KV_KillsClient.lua`). Même chose pour la Lame (`KV_Blade.lua`). En solo, le jeu compte lui-même.
- À la mort : `setSkeleton(true)` dans `OnZombieDead`, avant que le jeu crée le cadavre, qui reste squelette. En
  multijoueur, le serveur et le tireur le posent d'après la marque de leur coup (`KV_rayHit`).
- **Chez les autres joueurs (0.5.2)** : la mort envoyée par le serveur (`DeadZombiePacket`, priorité « immédiate »)
  arrive avant le coup relayé, qui sort alors sur `isDead()` : la marque n'est jamais posée. Le mod lit le tueur du
  paquet de mort (`IsoGameCharacter.Kill` appelle `setAttackedBy` avant `OnZombieDead`) : s'il s'agit d'un autre
  joueur qui tient le Rayon (`getAttackedBy`, `getPrimaryHandItem`), le zombie devient squelette chez eux aussi
  (`KV_Effect.lua`, `killedByRemoteRay`). Jusqu'à la 0.5.1, ils voyaient un cadavre normal (essai local du
  2026-12-05). ✅ en jeu (2026-12-05 après-midi : 3 zombies tués par J1, en squelette chez J2, chez J1 et au
  serveur). Le cadavre ne peut pas changer après coup : `IsoDeadBody` n'a pas de `setSkeleton`, et le
  `BECOME_SKELETON` du jeu viderait son inventaire chez les joueurs seulement (`IsoDeadBody.loadChange`). Cas rare
  laissé : un zombie achevé d'un coup de pied par un joueur qui a le Rayon en main sera squelette chez les autres,
  normal chez lui et au serveur.
- **Seulement un tir (0.5.2, par prudence)** : un coup de crosse donné le Rayon en main arrive aussi dans
  `OnWeaponHitCharacter`, avec le Rayon comme arme. Le mod ne le compte jamais comme un tir quand l'attaquant
  `isDoShove()`, le test que fait le jeu juste avant l'événement (`IsoGameCharacter.Hit` : `ignoreDamage`, pas de
  dégâts sur une poussée) : pas de santé descendue, pas de marque, et la marque d'un tir précédent est effacée. Sur le
  serveur, l'état vient du paquet de coup (`fields.hit.Player`, bit 2 de `playerFlags`, remis par `Player.process`
  avant les coups). `isAiming()` ne convenait pas : on pousse aussi en visant, quand le zombie est trop près. ✅ en
  jeu : les tirs tuent toujours avec squelette (3 sur 3, charges 6, 5, 4, 3) ; ⏳ un coup de crosse qui touche avec le
  Rayon comme arme n'a pas pu être provoqué (la poussée simple passe les mains nues, `BareHands`). Revu le 05/12/2026
  au soir, sur serveur dédié et en partie hébergée : ✅ le jeu passe toujours les mains nues (`Base.BareHands`) pour un
  coup de crosse, jamais le Rayon ; la sécurité n'est qu'une prudence.
- **Le tirage de la désintégration** (sur 100) : au hasard en solo (`ZombRand`). En multijoueur, chaque côté le
  calcule à partir du seul identifiant réseau du zombie (`getOnlineID`), le même partout (`rollPercent`, 0.5.2).
  Jusqu'à la 0.5.1, les dégâts du coup entraient dans le calcul ; ils diffèrent entre le tireur et le serveur (1,29
  contre 3,47 pour un même tir, essai local du 2026-12-05). Un même zombie retire le même résultat à chaque tir : sans
  conséquence, la désintégration n'est qu'un effet visuel. ✅ en jeu (tirages 53, 2 et 4, les mêmes chez le tireur,
  au serveur et chez celui qui regarde).
- **L'éclair vert du tir** (`KV_ClientFX.lua`) : chez le tireur, à `OnWeaponSwingHitPoint`. Chez les autres joueurs, le
  jeu ne déclenche que `OnWeaponSwing` (essai local du 2026-12-05) : depuis la 0.5.2, l'éclair part à `OnWeaponSwing`
  d'un autre joueur (`isLocalPlayer` faux) qui vise (`isAiming`) avec le Rayon. Un joueur qui ne vise pas pousse : pas
  d'éclair. Jusqu'à la 0.5.1, seul le tireur le voyait. ✅ en jeu (une lumière verte à la place du tireur, à chaque
  tir ; sur 9 vrais tirs, `OnWeaponSwing` arrive chez celui qui regarde avec la visée et le Rayon).
- Les charges sont une munition interne, `KnoxVisitor.VisitorRayCharge` (« Charge du Rayon du Visiteur »), qui
  n'existe jamais comme objet en jeu normal. Le serveur les rend chaque minute, et à chaque tir (0.7.2), à partir de
  l'heure notée sur l'arme,
  et les envoie au joueur avec `syncHandWeaponFields` (vérifié : `SyncHandWeaponFieldsPacket` retrouve l'arme aussi
  dans un sac). Pas d'usure : `ConditionLowerChanceOneIn = 1000000` et réparation par le serveur.

## La Lame du Visiteur

- La charge est dans le ModData de la lame, écrite par le serveur seul (`KV_BladeServer.lua`) et envoyée à son seul
  porteur (0.5.2) : `sendServerCommand(joueur, "KnoxVisitor", "bladeCharge", { id, c, t })`, reçue par
  `KV_BladeClient.lua` (`OnServerCommand`), qui l'écrit dans la lame, cherchée aussi dans les sacs
  (`ItemContainer.getItemById`). Jusqu'à la 0.5.1, `syncItemModData`, que le jeu envoie à tous les joueurs proches
  (`sendToRelative`) : la charge était fausse chez eux, et un joueur qui ne connaissait pas le porteur (administrateur
  invisible) pouvait faire une erreur Java (`SyncItemModDataPacket.parse`, `NullPointerException` : une fois chez le
  joueur 2, dans la première partie de l'essai local du 2026-12-05). ✅ en jeu : plus aucune erreur en 30 minutes de
  jeu environ ; ✅ l'arrivée de la charge chez le porteur (18/12/2026 : 0,500 chez bob une minute après 0,517 au
  serveur ; même chose chez l'hôte d'une partie hébergée).
- Débit (0.6.3) : `BS.everyMinute` note l'heure de chaque lame vue allumée en main (`litAt`) ; au passage suivant, la
  lame perd le temps écoulé depuis, au millième de minute, de 0 à 10 minutes. Un serveur dont le temps va vite saute
  des appels d'`EveryOneMinute` (93,9 % des minutes sur un dédié à ×40 ; 97 % en solo à ×40) : jusqu'à la 0.6.2, une
  minute sautée ne comptait pas, et l'écart de deux minutes passait pour un allumage (recharge créditée par
  `creditBeforeIgnition`). Une lame qu'on vient d'allumer garde ce calcul-là (`drainMinute` sans `minutes`).
- Allumer ou éteindre passe par le menu du jeu (`ISInventoryPaneContextMenu.lua:866-872`) et
  `SyncItemActivatedPacket`, qui relaie l'état aux voisins. L'état change le modèle, les dégâts et les sons
  (`KV_Blade.lua`, `applyState`). Le coup tue comme le Rayon, si la lame est allumée **et** chargée ; jusqu'à 3
  zombies par coup (`MaxHitcount = 3`) si l'option du jeu *Armes multi-coups* est cochée, sinon un seul. Touche et volume : `PZAPI.ModOptions`.

## Le Cœur du Visiteur

- C'est un vrai `IsoGenerator` sur une tuile créée en Lua au chargement des tuiles, `knoxvisitor_core_01_0`, numéro
  fixe 2076704256 ; son son vient de la propriété `GeneratorSound = KV_Core`. Le jeu fait tout le reste : pose
  (`IsoGridSquare.AddWorldInventoryItem` @23-80), ramassage (`ISTakeGenerator`, qui rend un Cœur), courant,
  sauvegarde, réseau. (vérifié : `IsoWorld.init` @2130 `OnInitWorld`, @2704 `OnLoadedTileDefinitions` ; détails et
  preuves dans [docs/coeur.md](coeur.md))
- Toutes les 10 minutes de jeu, le serveur le garde plein (10 L), à l'état 100, sans consommation, et le rallume s'il
  était allumé ; chaque minute, il efface les fumées du bâtiment si aucun vrai générateur n'y tourne.
- Feu : quand le jeu retire le Cœur (`IsoGridSquare.BurnWalls` @751-845), l'événement `OnObjectAboutToBeRemoved` note
  sa case ; le serveur le repose quand la case est chargée et sans feu. Un ramassage n'est pas une destruction (drapeau
  posé avant `ISTakeGenerator.complete`).

## Les papiers et la carte

- Chaque papier porte un texte de journal (`printMedia`, posé par `OnCreate`) et s'ouvre dans la fenêtre d'imprimé du
  jeu (`ISReadABook`, `displayPrintMedia`). Le butin est ajouté aux listes du jeu à `OnPreDistributionMerge`, puis
  refait avec l'option de la sauvegarde avant `ItemPickerJava.Parse` (`KV_LoreLoot.lua`), et relu toutes les 10 minutes de jeu depuis la 0.7.2 ; listes et chances
  vérifiées avec `pz_where.py` et `loot_chance.py`. Dans un bureau ordinaire (pièce `office`), la liste des bureaux
  de police n'est tirée que si le bâtiment a aussi une pièce `policestorage` (`Distributions.lua:12140`,
  `forceForRooms`) : en pratique, seulement au poste de police de l'aéroport.
- La marque de la carte passe par l'API des symboles de la carte du monde (`getSymbolsAPIv2`, symbole `Exclamation`).
  En multijoueur, le serveur ne donne l'endroit qu'à un joueur qui a le rapport dans son inventaire.
- Marque de la 0.6.1 (version C, choisie le 17/12/2026 après la remarque d'un joueur : la marque verte disparaissait
  dès qu'on dézoomait) : symbole et note rouges (0,72 ; 0,10 ; 0,10), à taille fixe à l'écran (`setApplyZoom(false)`),
  au même point (symbole ancré en bas, note ancrée en haut). Le cercle est un marqueur de la carte du jeu
  (`getMarkersAPI():addGridSquareMarker(x, y, 40, …)`, `setMinScreenRadius(36)`, `setBlink(false)`) : le jeu ne le
  sauvegarde pas, le mod le repose à chaque ouverture de la carte (`ISWorldMap.ShowWorldMap` enveloppée, par où
  passent la lecture de la carte et la touche M) autour de chaque note « Zone Juliette », et retire les siens avant.
  Les marques vertes d'avant (note 14 cases sous le symbole, tailles qui suivent le zoom) sont refaites au premier
  instant de la partie et à chaque ouverture de la carte ; une marque recolorée par le joueur, ou partagée par un
  autre joueur qu'on ne peut pas modifier, est laissée ; une marque partagée refaite est envoyée au serveur
  (`sendModifySymbol`, comme l'outil d'édition du jeu).

## Le convoi de l'armée

Détails et preuves dans [convoi.md](convoi.md) (et, pour le joueur, [le convoi en jeu](convoi.md#le-convoi-en-jeu)).

**0.6.0 (16/12/2026) : le convoi est refait** en M1070 + M1000, avec les mêmes noms de script
(un monde déjà commencé prend les nouveaux modèles). Ce qui change ici, détaillé dans
[La refonte de la 0.6.0](convoi.md#la-refonte-de-la-060) :
- trois peintures (`skin` 0 à 2 : camouflage OTAN, vert armée, sable), tirées par le serveur pour tout le convoi
  (`S.pickLivery`, `S.applyLivery` : `setSkinIndex` puis `transmitSkinIndex`) ;
- 9 caisses de l'armée dans le maillage de la remorque, à la place de la cage ; un coffre `TrailerTrunk` rempli à la
  pose (`S.fillConvoyCargo`), envoyé avec la remorque neuve ;
- deux pièces animées pour les essieux en plus des 4 roues physiques (`KV_MidAxle`, `KV_LastAxle`) : modèle à
  squelette au shader `vehicle`, objet `KnoxVisitor.ConvoyAxle` sur la pièce, `specificItem = false` ; le palier
  d'animation est choisi dans chaque jeu (`KV_ConvoyAxle.lua`) ;
- atteler et dételer depuis les deux véhicules (`KV_ConvoyHitch.lua`), avec la distance telle que le jeu la mesure
  (`DistTo` en cases entières, écarts en x et en y additionnés) ;
- freins serrés au-delà de 75° (60° en reculant) (`KV_ConvoyWarn.lua`) ; marche arrière tenue à 10 km/h par le script
  du tracteur (`maxSpeedReverse = 15`, `KV_Convoy.txt`) ;
- sortie du site dégagée à la construction (arbres, épaves brûlées ou écrasées ; un véhicule intact reste), barrage du
  côté extérieur du virage ;
- rouille de départ 5 à 15 %, `maxSpeed` 32 (pointe de 52 km/h en solo : la pointe vaut `maxSpeed` + 20 ; 41,5 sur
  un serveur réglé comme par défaut, `SpeedLimit` 70), moteur 3 600, masse 1 200, remorque 500.

Les points qui suivent décrivent le convoi de la 0.2.0 à la 0.5.11 ; leurs mesures (masses, cotes, triangles, cage)
sont celles du M-994 et de la M-377.

- Deux véhicules à nous, dans `media/scripts/KnoxVisitor/KV_Convoy.txt` : `Base.KV_ArmyTractor` et
  `Base.KV_ArmyLowboyTrailer`. « Trailer » doit être dans le nom de la remorque, sinon le jeu la tire à la corde,
  freinée (`BaseVehicle.addPointConstraint`, `CarController.updateTrailer`). Pièces : les briques vanilla (pneus,
  freins, suspensions, moteur, batterie, réservoir, portes, vitres, sièges, phares, radio…), objets « robustes »
  (`mechanicType = 2`) ; `neverSpawnKey = true`.
- Un véhicule a 4 roues physiques au plus : à l'arrière, une roue physique par essieu, qui dessine **l'essieu entier**
  (les roues jumelées des deux côtés) ; la remorque a une paire jumelée de chaque côté au premier essieu.
- La moitié B est **dans le maillage de la remorque** : toujours visible, rien à synchroniser. Un modèle n'a qu'un
  maillage et une texture (`ProcessedAiScene.findMesh`) : sa peinture est dans la moitié droite de la texture de la
  remorque (1 024 × 512). 0.2.1 : la petite cage du plateau arrière est aussi dans ce maillage et cette texture
  (`dev/blender/convoi_cage.py`) : 2 882 triangles pour la remorque et ses roues ; les barreaux sont de la vraie
  géométrie, car le shader des véhicules n'a pas de transparence (`media/shaders/vehicle.frag`). 0.4.0 : deux béquilles
  télescopiques aux coins avant du plateau bas (tube carré, traverse, boîte de manivelle), chacune sur deux roues pleines
  noires (rayon 0,14), et la boîte invisible « appui avant » à leur niveau (`KV_Convoy.txt` : bas à y -0,03, attelée 3 cm
  au-dessus de la route) : 2 994 triangles. Caoutchouc et acier dans un bloc sombre de l'atlas, sans boue, là où le
  calque de rouille du jeu est vide (règle en tête de `dev/blender/convoi_remorque.py`).
- 0.4.0 : **la moitié B moins blanche**. Sur la remorque, sa peinture était la copie exacte de celle du cratère, un gris
  neutre clair (luminance 145 à 155 sur le dessus). Le shader des véhicules borne la lumière à 1 puis multiplie la
  couleur par elle : un véhicule n'est jamais plus clair que sa texture et, de jour, il est éclairé presque à plat. Ce
  gris paraissait donc blanc à côté de l'herbe jaune (luminance 98) et du tracteur olive. La copie de la remorque est
  maintenant salie à la construction (`dev/blender/convoi_moitie_b.py`, version A choisie par le joueur : métal terni,
  occlusion de la remorque, coulures, crasse et poussière de route ; médiane 88 → 71, clairs p95 147 → 99) ; la tôle
  larmée de la remorque est un peu assombrie (médiane 109 → 92). La soucoupe du cratère et le camion statique
  (`Saucer.png`) ne changent pas ; le maillage, le masque et les feux non plus.
- Les modèles sont faits dans **Blender 5.3** (`dev/blender/convoi.py`) et exportés en **FBX**, comme les 146 véhicules
  du jeu : dans un FBX de véhicule vanilla, après les transformations des objets, la gauche est à −X, l'avant à −Z, le
  haut à +Y, et la taille est celle des sommets fois le `scale` du script. Nos fichiers sont écrits pareil (en cases,
  `scale = 1.0`), sans transformation d'objet ([calibrage](convoi.md#calibrage-de-lexport-fbx)).
- Le serveur pose la remorque puis le tracteur au coin d'une case (`addVehicleDebug`), à **5 cases** l'un de l'autre :
  la sellette (z −1,70) et le pivot (z +3,30) tombent au même point ; `setAngles` efface l'écart de ±11° que
  `addVehicleDebug` ajoute au hasard. Puis il règle l'état de départ et les **attelle sans joueur**, si le jeu dit
  que c'est possible (`canAttachTrailer`, puis `addPointConstraint(nil, …)`).
- **Le moteur physique du jeu (0.4.0)**, trois règles trouvées pendant les essais du 2026-12-02 et vérifiées dans le
  jeu (contrôlées par `dev/check_vehicles.py` et le banc) :
  1. un `template = X` entier (sans `/part/`) **efface les boîtes de collision** écrites avant lui : nos boîtes et
     `useChassisPhysicsCollision = false` viennent après tous les templates (avant, le jeu prenait la grande boîte
     du châssis, qui frottait le sol une fois attelé : le moteur tournait, rien n'avançait) ;
  2. chaque roue porte **au plus environ 612 kg** (force maximale de suspension par défaut du moteur physique, aucune
     clé de script ne la change) ; la masse en jeu = masse du script + pièces. Le tracteur faisait 1 800 (environ
     2,1 t en jeu) : attelé, la charge du pivot faisait passer ses roues arrière au-dessus de la limite, l'arrière
     s'affaissait sur sa boîte (penché de 5,2°). En 0.4.0 tracteur 1 200, remorque 400 ; en 0.5.0 remorque 200
     (règle 4) : roue la plus chargée environ 475 kg attelé ;
  3. la marche jusqu'à un siège vise l'étage `plancher(hauteur de l'origine / 2,449)`, **sans marge** : l'origine du
     tracteur était à 0,06 du sol ; penché, elle passait dessous, le jeu visait l'étage -1 et annulait « ouvrir la
     porte, monter » sans message. Elle est remontée de 0,40 sans que rien ne bouge dans le monde (décalage du modèle
     -0,40, que le jeu ajoute aux roues, aux attaches et aux places ; boîtes abaissées d'autant) ;
  4. (0.5.0, virages serrés) **le centre de masse du moteur physique est l'origine du véhicule** : `centerOfMassOffset`
     ne lui est jamais envoyé (seulement comme centre de la boîte du châssis), il ne sert qu'au jeu (boîte `extents`).
     Les pentes relevées dans les journaux (tracteur seul 0,08°, attelé 0,29°, remorque attelée 0,25°) collent à ce
     calcul à 0,01° près. La remorque, dont l'origine est 3,30 cases derrière le pivot, posait donc **63 %** de son
     poids sur la sellette (et non un tiers) : les roues arrière du tracteur étaient à 725 N de leur plafond. Et
     l'**attelage** est le point de l'attache du script : il était à 1,06 du sol, 0,61 au-dessus du centre de masse
     du tracteur (véhicules du jeu : −0,61 à +0,20). Une poussée de côté de la remorque y faisait rouler le tracteur :
     au pire (ses pneus tiennent au moins 6 850 N de côté), 5 400 N·m ou plus ; or au-delà de 5 300 N·m, le
     tracteur attelé n'a plus d'équilibre. Maintenant les deux attaches sont à y 0,40 (0,62 plus bas des deux côtés :
     attelés, les deux véhicules restent à la même place, le col posé sur la sellette) et la remorque pèse 200 : au
     pire 690 à 1 040 N·m, 11 à 17 % du seuil (6 200 N·m). L'attache bloque un point et limite les angles à ±45°
     (tangage, autour de l'axe latéral de la remorque), ±90° (lacet) et **±3° de roulis autour de l'axe avant du
     tracteur** : en virage serré, le roulis de la remorque compte divisé par cos(lacet), la pente du tracteur
     multipliée par tan(lacet) ; les boîtes des deux véhicules restent séparées d'au moins 0,23 case jusqu'à ±90° de
     lacet ; depuis le tracteur B (0.5.0), les dessins ne se croisent plus non plus. Calculs : `dev/check_vehicles.py` (règles 5, 9, 10)
     et `dev/convoi/virages.py` ; détails dans le [CHANGELOG](../CHANGELOG.md) (0.5.0).
- **La remorque qui se décroche (0.5.3)** : règle de toutes les remorques du jeu (`Bullet.onVehicleConstraintImpulse`,
  décidée chez le conducteur), que le convoi atteint vers 85-90° d'angle ou en marche arrière rapide.
  `KV_ConvoyWarn.lua` prévient le conducteur à 50° (en marche arrière : 15° au-dessus de 10 km/h) ;
  `S.onVehicleCommand` (`KV_SiteServer.lua`) note chaque décrochage dans le journal du serveur
  ([détail et mesures](convoi.md#la-remorque-qui-se-décroche-toute-seule-053)).
- **Les pneus (0.4.0)** : en jeu, les pneus arrière du tracteur étaient rayés de camouflage (essai du 2026-12-03),
  noirs dans Blender. Un FBX statique est chargé sans tangente (uv à l'attribut 2), mais le shader des roues
  `vehiclewheel` lit ses uv à l'attribut 3, comme pour les roues vanilla en `.txt` : avec une seule couche d'uv, il
  lisait les données d'un autre modèle. Les FBX des roues et des essieux ont maintenant **deux couches d'uv
  identiques** (comme 121 des 146 FBX de véhicules du jeu) ; `dev/check_vehicles.py` le contrôle. La remorque
  (1 024 × 512) est vue en 512 × 256 en jeu (option `maxVehicleTextureSize`) : règle des petites pièces sombres en
  tête de `dev/blender/convoi_remorque.py` ([détails](convoi.md#les-pneus-et-le-shader-vehiclewheel)).
- **Monde commencé en 0.1.0** : le mode du convoi est figé au début du site ; un site déjà commencé garde le camion
  statique (rien n'est posé par-dessus, rien ne plante).
- **Avec le camp de la 0.1.2** : la voie du convoi (4 cases de large sur 18, au bord de la piste, du côté opposé au
  poste) est réservée dans le plan ; rien d'autre n'y est posé (ni clôture, ni gabion, ni cône, ni nid, ni panneau, ni
  décor, ni zombie). Les deux boîtes du script (`extents`), au lacet exact, restent dans cette voie, hors de la piste,
  de la porte de 7 cases, de ses battants et du couloir de 5 cases qui va de la piste au cratère, aux 9 endroits, dans
  les 4 rotations, en miroir ou non (banc `test_site`). Aucun zombie ne naît sur une case qui touche la voie (règle C10
  de la 0.1.2) : la zone « LA CHARGE » du poste, qui n'avait que de telles cases (ses 4 zombies naissaient contre la
  remorque, en dernier recours), prend une colonne de plus de chaque côté (`KV_SitePost.lua`).
- **Avec la guérite et le mirador de la 0.1.3** : ils sont dans le cordon, le convoi est dehors ; aux 72 plans L en
  véhicules (9 endroits × 4 rotations, poste en miroir ou non), aucune de leurs cases (murs, lampe, pilier, meubles,
  pieds, marches, étages, toits) ne touche la voie du convoi ni ses boîtes (3 cases libres au moins entre eux), ni le
  couloir, ni la porte et ses battants ; la voie, le pare-chocs et le sens du convoi sont les mêmes avec ou sans eux ; les
  zombies qu'ils déplacent ne naissent pas contre le convoi (banc `test_site`, cas « convoi et camp »).

## Le pilote (0.3.0)

`server/KnoxVisitor/KV_PilotServer.lua`, tenue `KV_Pilot` dans `clothing.xml`. Ce que voit le joueur (spoiler) :
[histoire.md](histoire.md#le-pilote).

- **Knox Parachute est-il là ?** `getScriptManager():FindItem("KnoxParachute.Parachute")` : rien sans le mod. Aucune
  dépendance : Knox Visitor marche seul. Sans lui, le serveur refait ce seul contrôle chaque minute, sans regarder la
  carte.
- **La place** : un carré de 13 × 13 cases centré sur le point (−36, −36) du repère du plan du site (entrée au sud),
  tourné comme le site (`KV_SitePlan.lua`, `P.rot`, côté de l'entrée de la taille L) à partir du centre de base de
  l'endroit : il ne dépend pas de la taille. Le banc contrôle les 9 endroits contre 45 vrais plans (S, M, et L avec le
  convoi en véhicules, en accessoire ou sans) : jamais sur le plan ni sur l'emprise L, même avec 3 cases de marge,
  toujours du côté opposé à l'entrée, chaque case à 30-53 cases du centre en cases de déplacement.
- **La case** : la première qui convient dans un ordre fixe, en spirale depuis le centre (distance, puis y, puis x) :
  le même choix partout. Elle doit être chargée, avoir un sol naturel (`blends_natural_*`), être en plein air, hors
  d'une pièce, sans eau, sans véhicule, hors du site (marque `KV_sq`, cases du plan), sans arbre ni rien d'autre que
  de la végétation basse (herbe, buissons, plantes, feuilles, branches ; pas de rocher). Tant que tout le carré n'est
  pas chargé, on attend la minute suivante ; si aucune case ne convient, une ligne dans le journal et pas de pilote.
- **Une seule fois** : `pilot` est noté dans le ModData global du site **avant** `addZombiesInOutfit` (forme à 6
  arguments, comme les soldats, par `KnoxVisitor.Dress.spawn` depuis la 0.4.0 : habillé avant sa fiche de réserve, et
  rhabillé s'il naît nu), et la case reçoit la marque `KV_pilot`, enregistrée avec la carte : si le ModData
  global est perdu dans un plantage, la marque suffit. Un pilote disparu n'est jamais recréé.
- **Sa mort** : sur le serveur (et en solo), le jeu remplit d'abord l'inventaire du zombie avec ses vêtements, puis
  lance `OnZombieDead`, puis fait le cadavre, qui reprend cet inventaire et l'envoie aux joueurs : le parachute ajouté
  dans `OnZombieDead` est sur le cadavre, chez tous. Un zombie qui brûle lance l'événement une fois de plus : le
  parachute n'est ajouté que s'il n'y est pas déjà. (vérifié avec `dev/jdis.py` : voir [Sources](sources.md#code-du-jeu-42222))
- **On le reconnaît au numéro de sa tenue** (`KV.Dress.isIn(zombie, "KV_Pilot")`, 0.5.6), pas à sa ModData : quand sa
  case se décharge, le zombie part dans la réserve de la population avec son numéro de tenue, sans sa ModData, et
  revient habillé pareil. Pas au nom de la tenue non plus (`getOutfitName()`, jusqu'à la 0.5.5) : un objet zombie
  réutilisé par le jeu garde le nom de l'ancien zombie, et un habillage qui attend ses vêtements le laisse vide. Le
  numéro (`getPersistentOutfitID()`) : bits 16 à 30 = place de la tenue dans la liste du monde, la même pour les deux
  sexes ; bit 31 = femme (numéro négatif en Lua) ; bits bas = graine. Le numéro de nos tenues est donné par le jeu
  lui-même, une fois par partie : un objet zombie jamais posé dans le monde (`IsoZombie.new(nil)`) habillé dans chaque
  tenue (`D.outfitNumbers`). Le balayage du site lit aussi le numéro (`D.outfitOf`).
- **Rien de neuf à part la tenue** : ni objet, ni vêtement à nous, ni texte, ni image ; la tenue reprend `AirCrew` du jeu
  (casque de vol et plaque toujours, sans montre ni lunettes).

## La balise de détresse (0.5.0)

`shared/KnoxVisitor/KV_Beacon.lua`, `server/KnoxVisitor/KV_BeaconServer.lua`, `server/KnoxVisitor/KV_BeaconSpots.lua`,
`client/KnoxVisitor/KV_BeaconClient.lua` ; détails dans le [CHANGELOG](../CHANGELOG.md) (0.5.0, « La balise » ;
0.5.1 : pile comptée depuis la mise en route, balise glissée dans un coffre). Comment la trouver :
[ou-trouver.md](ou-trouver.md#la-balise-du-copilote-2430-mhz).

- **La chaîne** : comme la chaîne d'urgence du jeu (`media/lua/server/radio/ISDynamicRadio.lua`), une
  `DynamicRadioChannel` (« Balise de détresse », 243000 kHz, `ChannelCategory.Military`, identifiant `KV-BCN-243`)
  ajoutée par `RadioScriptManager.AddChannel(chaîne, false)` à l'événement `OnLoadRadioScripts`. Les fréquences du jeu
  sont en kHz (FM : 88000 à 108000). L'événement part à chaque chargement d'un monde, sur le serveur et en solo
  (`ZomboidRadio.Init` @327-347) ; rien n'est dans la sauvegarde (`DynamicRadioChannel.LoadAiringBroadcast` ne fait
  rien) : une partie existante a la chaîne dès son prochain chargement. Si un autre mod occupe déjà 243,0, `AddChannel`
  ne le remplace pas (@4-24) : pas de chaîne, une ligne au journal, et le « chaud et froid » marche quand même.
- **La langue de la chaîne** (`S.text`) : le nom et le texte de l'émission sont faits sur le serveur, dans **sa**
  langue, et partent de là chez tous les joueurs (un joueur demande les noms des chaînes au serveur :
  `ZomboidRadio.Init` @57-93). Or un serveur, dédié ou hébergé, ne charge pas les traductions des mods : `getText` y
  rend la clé (« Missing translation "IGUI_KV_BeaconChannel" » au journal, essai du 2026-12-05) et `getTextOrNull`
  rend nil (essai du 2026-12-06). Ordre suivi depuis la 0.5.4, comme Dragon Bloodline 0.10.0 (`DBL_Radio.lua`) :
  1. `getTextOrNull(clé)` : la traduction chargée par le jeu (solo), sans ligne d'erreur au journal ;
  2. sinon nos fichiers, lus par le serveur : `getModFileReader("KnoxVisitor", "media/lua/shared/Translate/<langue>/IG_UI.json", false)`
     (chemin depuis le dossier `42` du mod), lus une seule fois par langue et analysés par `S.parseJson` ; la langue
     est `Translator.getLanguage():name()`, et seulement l'une de nos 9 (`S.LANGS`, `AR` depuis la 0.5.5) ;
  3. sinon l'anglais (0.5.2 : « Distress beacon », « beep... ... beep... ... beep... »).

  La langue d'un serveur dédié est celle de **Java** (`-Duser.language=es -Duser.country=ES` : « translator: language
  is ES » au journal), pas `language=` d'`options.ini` ; en partie hébergée, celle du jeu de l'hôte. Un fichier absent
  ou illisible donne l'anglais, sans erreur. ✅ en jeu le 2026-12-06 : serveur dédié en français (le joueur voit
  « Balise de détresse » dans `getZomboidRadio():getChannelName(243000)` et reçoit 6 lignes « bip... ... bip... ...
  bip... »), en espagnol (« Baliza de socorro »), en allemand (anglais) ; partie hébergée en français (l'invité reçoit
  la vraie émission en français) ; solo (traduction du jeu, aucun fichier relu). Plus aucune ligne « Missing
  translation » de la balise au démarrage d'un serveur.
- **L'émission** : un `RadioBroadCast` de 6 `RadioLine` ; `RadioChannel.update` (@0-293) en lit une ligne à la fois
  (1,5 à 5 secondes chacune) et l'envoie par `ZomboidRadio.SendTransmission` ; après la dernière, la chaîne n'a plus
  d'émission (@42-67) : le serveur en pose une nouvelle à la minute de jeu suivante, et plus aucune quand la balise se
  tait. Sur un serveur, chaque ligne part à tous les joueurs (`GameServer.sendIsoWaveSignal` @39-111, paquet
  `WaveSignal`), qui la donnent à leurs appareils allumés sur 243000 (`DistributeTransmission`, radios seulement :
  @199-211).
- **Le « chaud et froid »** (chez chaque joueur, `OnTick`, au plus un contrôle par seconde réelle avec
  `getTimestampMs`) : une radio (`instanceof(objet, "Radio")`, `getDeviceData`) de l'inventaire, ou un appareil posé
  (`IsoWaveSignal`) à 3 cases au plus, allumé (`getIsTurnedOn`), sur 243000 (`getChannel`), pas une télé
  (`getIsTelevision`) ; la distance à la balise donne le niveau (`KnoxVisitor.Beacon.LEVELS`) : texte au-dessus du
  joueur par `IsoGameCharacter.addLineChatElement(texte, r, v, b)` (→ `ChatElement.addChatLine`, affichage local) et
  son `KV_BeaconBeep` sur un émetteur libre du monde, `playSoundImpl(nom, false, nil)` puis `setVolume` (local : la
  méthode du bourdonnement de la Lame quand le joueur est invisible, vérifiée en jeu avec le Plasma Saber 0.1.7).
- **Le point** : `dev/cartes/balise.py` lit la carte vanilla et garde jusqu'à 8 points par endroit, chacun le centre
  d'un carré de 13 × 13 cases (ni route, ni chemin, ni eau, ni sol non naturel ; au moins 60 % de sol libre ; aucun
  objet qui bloque à moins de 9 cases ; aucune pièce à moins de 60 cases ; forêt de préférence, sinon herbe ; aucune
  zone de ville, route, ferme, camping, parking, eau ou histoire du jeu à moins de 20 cases ; aucune cellule d'un mod de
  carte B42 connu, sauf ceux qui recouvrent l'endroit lui-même). Le serveur en prend un avec le nombre du monde
  (`KnoxVisitor.hash(nombre, endroit, 243)`, le nombre venant de la graine comme pour l'endroit du site) : le même à
  chaque chargement et après un plantage. Un point avec des pièces de bâtiment à 30 cases autour
  (`IsoMetaGrid:countRoomsIntersecting`, mod de carte) est sauté.
- **Les objets** : quand tout le carré est chargé, la première case en spirale (distance, puis y, puis x) : sol naturel
  en plein air, hors d'une pièce, sans eau, sans véhicule, hors du site, rien que de la végétation basse ; à défaut,
  une case avec un arbre. `instanceItem` puis `IsoGridSquare.AddWorldInventoryItem(objet, x, y, h)`, qui envoie l'objet
  aux joueurs (@0-10 puis @533-546 `transmitCompleteItemToClients`). Le drapeau du ModData du site (`beacon.placed`) et
  la marque `KV_beacon` de la case (enregistrée avec la carte) sont posés **avant** : jamais deux fois.
- **La fin** : chaque minute de jeu, le serveur regarde l'inventaire des joueurs (`containsTypeRecurse`, sacs portés
  compris), et la case de la balise quand elle est chargée : plus d'objet `KnoxVisitor.DistressBeacon` au sol = emportée
  (`getWorldObjects`, 0.5.1) ; la pile : `getWorldAgeHours` − `beacon.since` (heure de mise en route) ≥ jours × 24 (0.5.1 ;
  avant, depuis le début de la partie). Les deux sont notés dans
  le ModData du site (`beacon.found`, `beacon.dead`) et la case reçoit `KV_beacon = 2` quand la balise est trouvée.
- **Le réseau** : l'état `{ on, x, y, seq }` part à tous les joueurs à chaque changement (`sendServerCommand`), et à un
  joueur qui arrive et le demande (`beaconHello`) ; le numéro `seq` écarte un état plus ancien arrivé en retard (les
  messages ne sont pas ordonnés). En solo, le joueur lit l'état directement.

## Contrôles du code

**Contrôles du code** : seulement les fonctions Lua que Kahlua possède (ni `next`, ni `math.random`, ni `goto` ;
`math.atan2` oui, le Lua vanilla s'en sert) ; environ 70 méthodes (dont celles du toit, 0.1.2) et les 20 événements
utilisés contrôlés dans Umbrella ; aucune clé de script obsolète. Chaque fonction déclare moins de 200 variables
locales en tout, boucles comprises (`dev/kahlua_limits.py`) : au-delà, Kahlua refuse le fichier en mode debug. La
0.1.0 dépassait (le plan du site), la 0.1.1 corrige.

## En jeu : le texte joueur complet

L'ancienne section « Dans le jeu » du README pour les trois objets, les papiers, les touches et les options, en
entier (infobulles, messages, plages des options) ; le README en garde une version courte. Le convoi :
[convoi.md](convoi.md#le-convoi-en-jeu) ; le pilote : [histoire.md](histoire.md#le-pilote) ; la balise :
[ou-trouver.md](ou-trouver.md#la-balise-du-copilote-2430-mhz) et [histoire.md](histoire.md#au-bout-de-la-balise).

### Le Rayon du Visiteur

- Arme à feu à une main (1,2 kg, portée 16 cases) : viser et tirer comme un pistolet. Chaque tir fait un bref éclair
  vert autour du tireur.
- **Un tir qui porte tue le zombie**, où qu'il touche (option, activée par défaut), et son cadavre devient un
  **squelette**, avec un crépitement et un éclair vert. Parfois (10 % par défaut), une **désintégration** : même
  crépitement, éclair plus long (simple effet : il serait mort de toute façon). Option coupée : le Rayon fait les
  dégâts normaux d'un pistolet, et un zombie qu'il tue devient quand même un squelette.
- **6 charges qui reviennent seules** : une toutes les 20 minutes de jeu par défaut (environ 1 min 15 s réelle avec
  la journée de 1 h 30 des préréglages), même dans un sac. Rien à recharger : les options du jeu pour décharger
  l'arme ne font rien. **Il ne s'use pas.**
- **Infobulle** (survoler l'arme dans l'inventaire) : « Charges : 4 / 6 » et « Prochaine charge dans 12 min de jeu »,
  ou « Charges au maximum ».

### La Lame du Visiteur

- Arme de mêlée **à deux mains** (1 kg). Éteinte, ce n'est qu'une poignée qui frappe faiblement.
- **L'allumer** : la tenir en main, puis clic droit dessus > **Allumer** (ou **Éteindre**), ou la touche (voir
  « Touches » plus bas). Elle prend son modèle allumé, éclaire autour du joueur et bourdonne doucement.
- **Allumée et chargée, un coup tue le zombie touché**, un seul par coup, ou jusqu'à 3 avec l'option du jeu *Armes multi-coups* (option du mod,
  activée par défaut).
- **La charge** : allumée, elle se vide en 60 minutes de jeu (≈ 3 min 45 s réelles) ; vide, elle s'éteint seule avec
  le message « Lame épuisée » (« Lame faible » prévient avant). Éteinte, elle se recharge en 120 minutes de jeu (≈ 7 min 30 s réelles), même dans un
  sac. Sans charge, elle grésille et dit « Lame vide, pleine dans … ». Allumée hors des mains, elle s'éteint.
  **Elle ne s'use pas.**
- **Infobulle** : « Charge : » en %, « Pleine dans : … » ou, allumée, « Allumée, encore : … ».

### Le Cœur du Visiteur

- Objet lourd (15 kg, à deux mains). **Le poser au sol** (dans la maison, par exemple) : il devient un vrai
  générateur, en forme d'Orbe.
- Clic droit dessus : les options du jeu pour les générateurs : **Brancher le groupe électrogène** (il faut
  Électricité 3 ou la revue, comme pour un générateur du jeu), **Allumer**, **Info du groupe électrogène**,
  **Débrancher le groupe électrogène**, **Ramasser le groupe électrogène** (on récupère bien un Cœur du Visiteur).
- **Énergie sans fin** (option, activée par défaut) : il reste plein et neuf, se rallume après une longue absence,
  **ne dégage aucune fumée** (on peut le faire tourner dans la maison) et ronronne à peine : les zombies ne
  l'entendent pas de loin. Pas d'option « Ajouter du carburant ». La fenêtre d'infos dit « Cœur du Visiteur /
  Énergie : sans fin / Aucune fumée ».
- **Il survit au feu** : dans un incendie, il disparaît (après avoir explosé comme un générateur plein : voir
  [Limites connues](#limites-connues)), puis **revient sur sa case**, éteint et débranché, une fois le feu éteint
  (dans les 10 minutes de jeu, quand la case est chargée).
- La masse ne le casse pas.

### Les papiers

<img src="images/icones_papiers.png" width="660" alt="Les sept icônes des papiers de l'histoire">

*Les sept papiers, dans l'ordre : programme télé de 1954, reçu du prêteur, note de l'armée, rapport de la Zone
Juliette, carnet de bord miniature, badge, cahier de l'opérateur radio (0.5.0).*

Clic droit sur un papier > **Inspecter** : il s'ouvre comme un journal du jeu. Sept papiers racontent l'histoire, du
« Club de l'espace de l'Oncle Fusée » de 1954 à la nuit du 4 juillet 1993 :
**Programme télé du 14 mars 1954**, **Reçu de prêteur sur gages (1984)**, **Note de l'armée du 6 juillet 1993**,
**Rapport de l'armée : Zone Juliette** (il marque le site sur la carte), **Carnet de bord miniature**,
**Badge « Bonjour, je m'appelle »**, et depuis la 0.5.0 le **Cahier de l'opérateur radio** du poste, du 4 au
6 juillet 1993 (taille L : caisse J-07 de la salle radio). Il entend une balise sur 243,0 MHz. Les papiers sont
traduits dans toutes les langues du mod sauf le chinois, où ils restent en anglais (voir [Langues](#langues)).

### Touches (Options > Mods > « Lame du Visiteur »)

| Action | Touche par défaut |
|---|---|
| Allumer / éteindre la lame | `'` (apostrophe) sur un clavier QWERTY, `ù` sur un clavier AZERTY |

Aucune autre touche.

### Options de partie (page « Knox Visitor »)

| Option | Défaut | Plage | Effet |
|---|---|---|---|
| Site du crash (Zone Juliette) | oui | oui / non | non : pas de site (ni Rayon, ni Lame, ni Cœur) ; un site déjà commencé reste en place, avec sa caisse et sa marque |
| Taille du site du crash | L : le camp de campagne | S / M / L | figée dès que la première case du site est construite ; poste d'écoute en L seulement |
| Zombies du site du crash | -1 (selon la taille : S 40, M 80, L 120) | -1 à 300 | figée dès la première case construite |
| Zombies du poste d'écoute | 60 | 0 à 100 | taille L seulement ; figée dès la première case construite |
| Recharge du Rayon du Visiteur (minutes) | 20 | 5 à 240 | minutes de jeu pour qu'une charge revienne, même dans un sac |
| Chance de désintégration du rayon (%) | 10 | 0 à 100 | éclair plus long, même crépitement ; effet visuel seulement : le tir tue de toute façon |
| Rayon du Visiteur : un tir tue un zombie (0.5.1) | oui | oui / non | non : le Rayon fait les dégâts normaux d'un pistolet ; un zombie qu'il tue devient quand même un squelette |
| Papiers de l'histoire dans le butin | 1 | 0 à 5 | multiplie la fréquence des papiers dans le butin ; meubles pas encore fouillés seulement ; ne change pas les caisses du site |
| Lame du Visiteur : un coup de lame allumée tue un zombie | oui | oui / non | non : la lame allumée fait ses dégâts normaux |
| Lame du Visiteur : durée allumée (minutes de jeu) | 60 | 5 à 1440 | de pleine à vide |
| Lame du Visiteur : recharge (minutes de jeu) | 120 | 10 à 2880 | de vide à pleine, lame éteinte |
| Cœur du Visiteur : énergie sans fin | oui | oui / non | non : un générateur discret qui ne s'use pas, mais brûle de l'essence et fume comme les autres ; il revient quand même après un incendie |
| Pile de la balise (jours) (0.5.0) | 30 | 0 à 365 | jours de jeu après la mise en route de la balise (le début de la partie ; pour une sauvegarde plus ancienne que la balise, son premier chargement avec elle) avant qu'elle se taise ; 0 = jamais ; une pile morte ne revient pas |

Une partie créée avant une option prend sa valeur par défaut.

### Options du joueur (Options > Mods > « Lame du Visiteur »)

| Option | Défaut | Effet |
|---|---|---|
| Allumer / éteindre la lame | `'` / `ù` | la touche ci-dessus |
| Volume du bourdonnement de la lame | 100 (0 à 300) | ne change que le bourdonnement de votre propre lame ; à 0, personne ne l'entend (en multijoueur, seul votre jeu le joue et le jeu le relaie aux joueurs proches ⏳) |

## Le menu de debug (administrateur)

Lancé avec `-debug` en solo, ou pour un administrateur sur un serveur : clic droit au sol > **[KV debug]** (textes en
anglais).
- **Saucer** : poser la soucoupe entière, le cratère (moitié A + débris), une moitié, le camion statique avec la
  moitié B (4 rotations), ou tout enlever dans un rayon de 16 cases.
- **Convoy** : poser le convoi attelé (tracteur + remorque avec la moitié B), l'avant du tracteur sur la case visée,
  vers le nord, l'est, le sud ou l'ouest ; il s'étend sur environ 20 cases derrière (15 jusqu'à la 0.5.11). Aussi (0.4.0) : le tracteur seul
  ou la remorque seule (tracteur démarré aux fils), et « s'asseoir au volant du tracteur proche » sans passer par la
  porte. En `-debug`, chaque étape pour monter dans un véhicule du convoi écrit une ligne `convoy enter:` dans
  `console.txt`.
- **Visitor's Core** : un Cœur dans l'inventaire ; entretien immédiat des Cœurs chargés.

Sur un serveur, il faut toujours être administrateur, même si le serveur tourne en `-debug`.

0.5.1 : sur un serveur, seuls les administrateurs voient le menu, hôte compris ; un joueur lancé avec `-debug` sans
être administrateur ne le voit plus (voir le [CHANGELOG](../CHANGELOG.md)).

## Ce que le mod change dans le jeu de base

Reprise de l'ancienne section « Compatibilité » (la version courte est dans le README).

- **Multijoueur** : écrit pour (le serveur décide de tout) ; essayé en jeu le 2026-12-05 (essai local : un serveur
  dédié et deux jeux sur une même machine), ses défauts sont corrigés en 0.5.2 et revus en jeu le même jour : voir
  [Multijoueur](multijoueur.md).
  Serveur : `Mods=KnoxVisitor` et `WorkshopItems=3851398407` dans le .ini.
- **Partie existante** : le mod peut être ajouté en cours de partie. L'endroit vient de la graine, le site se
  construit quand on s'en approche, les options absentes prennent leur valeur par défaut, et les papiers n'arrivent
  que dans les meubles pas encore fouillés.
- **Passer à la 0.3.0 dans une partie en cours** (avec ou sans Knox Parachute) : la nouvelle tenue `KV_Pilot` décale
  une fois les numéros des tenues du jeu (le jeu les numérote dans l'ordre alphabétique à chaque chargement et ne garde
  que leurs graines : `PersistentOutfits.init` @82-101, `initOutfitList` @9-62, `load` @47-85). Des zombies déjà en
  mémoire dans la partie peuvent donc **changer de vêtements une fois** (seulement l'aspect ; certains peut-être sans
  vêtements). `KV_ArmyCombat` a fait pareil en 0.1.0, `KV_ArmyNBC` et `KV_HazmatArmy` aussi en 0.4.0. Un nouveau
  monde n'a rien de tout cela.
- **Retirer le mod** (faire d'abord une copie de la sauvegarde) : les objets `KnoxVisitor.*` disparaissent ⏳ ; les
  morceaux de soucoupe et de camion restent en tuiles plates (des rochers qui bloquent, des débris) ; un Cœur posé
  perd sa tuile ⏳ ; tentes, clôtures, caisses et sols restent (tuiles du jeu) ; les véhicules `Base.KV_*` n'ont plus
  de script ⏳ ; la note de la carte risque d'afficher sa clé brute ⏳.
- **Ce que le mod change dans le jeu de base** : aucun fichier du jeu remplacé. Fonctions du jeu enveloppées (pour tout
  objet qui n'est pas à nous, la fonction d'origine est appelée ; pour nos objets, elle est remplacée : refus ou
  notre texte ; le ramassage du Cœur appelle quand même celle du jeu) : `ISUnloadBulletsFromFirearm.isValid`,
  `ISRackFirearm.isValid`, `ISToolTipInv.render`, `ISInventoryPaneContextMenu.onActivateItem`,
  `ISTakeGenerator.complete`, `ISActivateGenerator.complete`, `ISDestroyStuffAction.isValid` et `complete`,
  `ISTransferAction.transferItem`, `ISEquipWeaponAction.complete`, `ISEquipWeaponAction.perform` et `ISUnequipAction.complete` (la Lame allumée),
  `ISDestroyCursor.canDestroy`, `ISWorldMap.ShowWorldMap`, `ISInventoryTransferAction.new` (coffre de la remorque en
  multijoueur), et pour les véhicules du convoi `ISVehicleMenu.doTowingMenu` et `getVehicleToInteractWith`,
  `ISVehicleTrailerUtils.getTowableVehicleNear` et `walkToTrailer`, `ISVehicleMechanics.doPartContextMenu` et `update`,
  `ISVehicleSeatUI.update` et `exitSeat`, `ISSwitchVehicleSeat.isValid`, `ISOpenVehicleDoor.start` et `ISCloseVehicleDoor.start`,
  `ISGeneratorInfoWindow.getRichText` et `setObject`, `ISWorldObjectContextMenu.onAddFuelGenerator`,
  `ISReadABook.start` et `displayPrintMedia` (le temps d'afficher un de nos papiers, `getText` est remplacé). Ajouts :
  des lignes dans 10 listes de butin du jeu, une icône de conteneur (`KV_K7`), une valeur `KV_Core` pour `GeneratorSound`, la
  tuile du Cœur, des scripts de véhicules dans le module Base (`KV_PickUpTruckCamo`, `KV_PickUpVanCamo`,
  `KV_VanAmbulance`, `KV_CarLightsKST`, le tracteur et la remorque du convoi : `KV_Vehicles.txt`, `KV_Convoy.txt`), les tenues
  `KV_ArmyCombat`, `KV_Pilot` (0.3.0), `KV_ArmyNBC` et `KV_HazmatArmy` (0.4.0) (`clothing.xml`), un vêtement
  `KV_HazmatSuitArmy` (0.4.0, GUID neuf dans le `fileGuidTable.xml` du mod), les 34 vêtements du jeu de ces tenues
  redéclarés dans ce `fileGuidTable.xml` (0.4.1, chemin et GUID du jeu), une zone de zombies `KV_Site` et sa
  définition `ZombiesZoneDefinition.KV_Site` (0.4.0, `KV_SiteZone.lua`), une chaîne de radio sur 243,0 MHz
  (`KV-BCN-243`, 0.5.0, `KV_BeaconServer.lua`) et un type de munition
  (`AmmoType.register`, `registries.lua:7`).
- **Mods en conflit connus** :
  - **Retro Ray Gun 0.3.0** construit son propre site du crash : avec Knox Visitor, prendre Retro Ray Gun **0.4.0 ou
    plus**. Si une sauvegarde a déjà le site de la 0.3.0, Knox Visitor choisit un autre endroit.
- **Pas de conflit** :
  - **Ray Saber** a la même touche par défaut que la Lame (apostrophe), exprès : chaque mod n'allume que l'arme tenue
    en main (la touche de la Lame ne fait rien sans Lame du Visiteur en main) ;
  - Ray Generator : Knox Visitor n'utilise jamais sa tuile `appliances_misc_01_1` ;
  - **Knox Parachute** (depuis Knox Visitor 0.3.0) : Knox Visitor lui prend seulement le nom de son objet (`KnoxParachute.Parachute`) pour le
    pilote, sans le demander ; rien ne change dans Knox Parachute.

0.5.1 : le serveur n'appelle jamais `isValid` d'une action (seulement `serverStart`, `animEvent` et `complete`) ; le
refus de décharger le Rayon et celui de la masse sur le Cœur ou la soucoupe y sont aussi (contre un jeu modifié).

Mods de carte : [mods_de_carte.md](mods_de_carte.md).

## Limites connues

Liste complète de l'ancien README (la version courte est dans le README).

- **Cœur du Visiteur et générateur à rayons de Knox Ray Generator dans le même bâtiment : corrigé dans Knox Ray
  Generator 0.2.2** (bug entre les deux mods, trouvé à la relecture de Knox Ray Generator le 2026-12-04, pas vu en
  jeu). Le jeu marque un bâtiment toxique quand un générateur y tourne ; chaque mod efface ensuite ce drapeau pour sa
  machine, mais seulement si aucun *autre* générateur qui fume ne se trouve dans le bâtiment. Jusqu'à la 0.7.1, `Core.otherFumes`
  comptait tout `IsoGenerator` allumé qui n'est pas un Cœur, donc aussi le générateur à rayons, et rien n'était effacé ;
  depuis la 0.7.2 (`lua/shared/KnoxVisitor/KV_VisitorCore.lua`, `Core.isRayGenerator` ; depuis la 0.7.3, il demande à Ray
  Generator, qui reconnaît le sien à sa tuile), il ne le compte plus tant que
  l'option « sans fumées » de ce mod est active. Jusqu'à sa 0.2.1, Knox Ray Generator faisait la même chose dans l'autre sens (`S.otherGeneratorRunning`, `RGEN_Server.lua`) :
  le bâtiment restait toxique. Depuis sa 0.2.2, il ne compte plus le Cœur tant que l'option « Cœur du Visiteur :
  énergie sans fin » est active (`RG.isFumelessCore`, par la tuile du Cœur depuis sa 0.2.8) : c'est lui qui efface
  le drapeau. Option coupée, le Cœur fume comme un générateur à essence, et les
  fumées restent, comme il se doit.

- **Un site commencé avec la 0.1.1** garde les cases déjà construites (elles ne sont jamais refaites) : le cratère, l'aire
  ou le poste peuvent mélanger l'ancien et le nouveau sol, une baraque construite en 0.1.1 garde ses parois blanches, et
  le camp peut mélanger l'ancien barbelé et le nouveau grillage. Le toit, lui, se pose quand même au-dessus de la
  baraque. Un nouveau monde a tout en 0.1.2.
- ⏳ **Le grillage du cordon ferme le camp** : on ne l'escalade pas (`CantClimb`, comme le grillage de Louisville). On
  entre et on sort par la porte, les zombies du site aussi ; les murets de sacs s'enjambent. On peut démonter le
  grillage (`CanScrap`).
- **Une seule ligne entre le camp et le poste** (0.5.0, version B « le cordon seul », choisie par le joueur) : jusqu'à la 0.4.0,
  le grillage du poste et le cordon couraient côte à côte, à 2 cases l'un de l'autre, sur 18 cases. Le grillage du
  poste y est retiré ; deux raccords referment le poste contre le cordon (`KV_SitePost.lua`, banc `test_site`). Un site
  déjà construit garde ses deux lignes (le jeu ne refait jamais une case déjà posée) ⏳ à voir en jeu sur un site neuf.
- ⏳ **Le toit de la baraque** disparaît aussi quand le joueur passe juste derrière elle (au nord-ouest), car il serait
  devant lui : c'est le comportement du jeu pour un étage construit par un joueur. Pareil pour le toit de la guérite et
  pour les étages du mirador.
- **Un site commencé avant la 0.1.3** : la guérite et le mirador ne viennent que sur des cases pas encore construites.
  Si l'entrée ou la place du mirador étaient déjà construites, rien n'est posé par-dessus (ni toit sur l'ancien nid de
  sacs, ni mirador sans pieds), et le journal le dit. Un nouveau monde a tout.
- **Un site commencé avant la 0.4.0 n'a pas de barrage de police**, même sur les cases du raccord encore jamais
  construites (choix sûr : un barrage à moitié posé, ou une voiture et des zombies qui apparaissent sous les yeux du
  joueur là où il a peut-être garé sa voiture ou construit, seraient pires que rien). Un nouveau monde l'a.
- **Le barrage à l'étroit** : à A en taille L, le poste d'écoute et son convoi vont jusqu'à 3 cases de la route : le
  barrage n'y a que ses cônes, murets, barrières et 3 zombies (pas de véhicules) ; à I en taille S, la piste tourne en
  diagonale à 7 cases de la route : pas de pick-up de l'armée.
- **Le mirador est une copie de celui de Louisville** : l'encadrement de la cabine n'a pas de porte, ses fenêtres sont
  des cadres sans vitre (de vraies vitres seraient des fenêtres du jeu, à casser), ses lampes sont éteintes, ses
  comptoirs et son casier sont vides. Ses garde-corps s'enjambent : on peut sauter du 2e étage (la chute fait mal).

- **Chinois** : les sept papiers restent en anglais (les polices des papiers du jeu n'ont aucun caractère chinois),
  et la police chinoise du jeu n'a pas tous les caractères simplifiés : voir [Langues](#langues).
- **Le pilote (0.3.0)** : il n'existe qu'avec Knox Parachute ; s'il disparaît (le jeu efface parfois des zombies loin
  des joueurs), il ne revient jamais. Si aucune case de son carré ne convient (eau, route, bâtiment d'un mod de carte),
  il n'y a pas de pilote (une ligne dans le journal). Un zombie en tenue `KV_Pilot` posé par un administrateur (menu de
  debug des hordes du jeu) a lui aussi un parachute à sa mort.
- **La balise (0.5.0)** : pas de direction, seulement la force (voulu). Une radio dans un **sac** ne compte pas (dans
  l'inventaire, en main ou posée à 3 cases seulement) ; celle d'un véhicule compte pour ses occupants si elle capte
  243,0 MHz (la radio amateur du tracteur, 0.6.1). Une partie commencée bien
  après le début de l'épidémie (option du jeu « Temps depuis l'apocalypse ») a quand même une balise qui bipe : la pile
  compte depuis la mise en route de la balise. Le nom de la chaîne est dans la langue du serveur en multijoueur (en
  anglais si le serveur n'a pas les textes du mod, comme le serveur dédié de l'essai du 2026-12-05). Si la balise
  est ramassée puis que le serveur plante avant la sauvegarde suivante, elle peut biper de nouveau jusqu'à ce que celui
  qui l'a soit connecté, ou qu'un joueur repasse au point (la case marquée la remet « trouvée »). ⏳ Une radio haut de gamme née après le chargement
  (talkie-walkie et radio à dos de l'armée, radioamateur de l'armée) a 1 chance sur 100 d'avoir déjà la chaîne en
  présélection (`DeviceData.generatePresets` @582-712 ; quand le jeu l'appelle pour un objet : pas vérifié).
- **Le Cœur dans un incendie** : le jeu le traite comme un générateur plein. Il **explose** donc comme un générateur
  avec de l'essence (le feu peut s'étendre dans la base), puis il revient tout seul une fois le feu éteint. Le mod ne
  peut pas l'éviter simplement : sans essence, le jeu éteint le générateur.
- **Le retour du Cœur après un incendie** est noté seulement dans le ModData global : si le jeu plante entre
  l'incendie et la sauvegarde suivante, le Cœur est perdu, et il n'y en a pas d'autre (un seul par monde). Si un
  administrateur supprime le Cœur (outil « Supprimer » du debug), il revient aussi tout seul.
- **Plusieurs comptes** : un joueur qui a plusieurs comptes reçoit un Rayon et une Lame par compte.
- **Convoi dans un monde commencé en 0.1.0** : le camion statique reste (voulu). Pour voir le convoi qui roule : une
  nouvelle partie, ou le menu de debug.
- **La moitié B ne se décharge pas** : elle fait partie de la remorque.
- **La remorque se décroche dans un virage trop serré ou en marche arrière rapide** (0.5.3 : un message prévient
  avant), comme toute remorque du jeu ; garée de travers sur un sol encombré, elle peut aussi se décrocher quand le
  conducteur démarre. Réatteler : menu radial ([détail](convoi.md#la-remorque-qui-se-décroche-toute-seule-053)).
- ✅ **Convoi attelé conduit en jeu** (essai du 2026-12-03, soir) : on y monte, il roule (marche avant, arrière,
  virages), on le dételle et on le réattelle. ❌ puis ⏳ Dans un virage serré, le tracteur penchait d'environ 10° sur
  le côté puis se redressait (vidéo du joueur du 2026-12-03). Cause trouvée (attelage 0,61 au-dessus du centre de
  masse physique du tracteur, roues arrière presque au plafond) et corrigée en 0.5.0 : attelage abaissé de 0,62 des
  deux côtés, remorque allégée ([Comment ça marche](#le-convoi-de-larmée), règle 4 du moteur physique) ; pas encore
  revu en jeu. Le col de cygne passait aussi à travers les coffres et la roue de secours derrière la cabine (dessins
  seulement) : réglé par le tracteur refait (version B, 0.5.0 : plus de roue de secours debout, coffre contre la
  cabine) ; pas encore revu en jeu ⏳.
  Les béquilles à roues
  jumelées et les pneus noirs (corrigés le 2026-12-03 au soir) sont vus en jeu ✅. Restent à voir :
  la conduite longue (freins, pente), collisions de la moitié B, rouille et bosses (calques du jeu posés sur nos uv). Défauts vus en jeu, corrigés en 0.4.0 (⏳ à voir en jeu) : la
  moitié B trop claire sur la remorque (assombrie, version A) ; les bords en escalier de la piste (demi-cases
  vanilla, version A, sur un nouveau site seulement) ; le bord du cratère, déjà cassé par son bruit et ses mottes
  d'argile, n'a pas changé.
- ✅ **Multijoueur : crépitement en double, corrigé en 0.5.1.** Jusqu'à la 0.5.0, chaque joueur proche jouait le
  crépitement d'un zombie tué au Rayon par `getEmitter():playSound`, que le jeu relaie aux autres joueurs proches : à
  deux, on l'entendait deux fois. Depuis la 0.5.1, un émetteur libre et `playSoundImpl`, qui ne passe pas par le
  réseau, comme le bip de la balise (`KV_ClientFX.lua:59-63`). ⏳ à confirmer à deux en jeu.
- ✅ **Multijoueur : défauts de l'essai local du 2026-12-05, corrigés en 0.5.2** (squelette et éclair chez les autres
  joueurs, même tirage de désintégration partout, textes de la balise sur un serveur dédié, charge de la Lame envoyée
  au seul porteur), revus en jeu le même jour ; restent ⏳ le texte de l'émission de la balise et la charge reçue par
  le porteur de la Lame. Voir [Le Rayon du Visiteur](#le-rayon-du-visiteur), [La Lame du Visiteur](#la-lame-du-visiteur)
  et [La balise](#la-balise-de-détresse-050). Cas rare laissé : un zombie achevé d'un coup de pied par un joueur qui a
  le Rayon en main devient squelette chez les autres joueurs, et reste un cadavre normal chez lui et au serveur.
- ✅ **Lame qu'on vient d'allumer, corrigé en 0.7.5** : en multijoueur, la copie de la lame sur le serveur, celle qui compte, gardait
  ses dégâts « éteinte » jusqu'à la minute de jeu suivante (0,8 à 3,2 s mesurées). Un coup porté à un joueur juste après l'allumage
  comptait 0,16 de dégâts ; il en compte 17 (`BS.settleHands`). Avec l'option « un coup tue », les zombies mouraient quand même.
- ✅ **Lame tenue à une main, corrigé en 0.7.5** : minimum et maximum égaux (8,5), comme le katana. Avec 7 et 10, le jeu tirait bien
  plus bas une arme à deux mains tenue à une main : 0,4 à 6 par coup, au hasard ; environ 6,5 maintenant.
- ✅ **Zombie en gilet, armure à 100, corrigé en 0.7.5** : tué par le serveur, il revivait en un dixième de seconde, car le jeu du joueur
  qui le faisait bouger renvoyait son ancien état (`KV.killArmored`).

## Langues

| Langue | Code | Fichiers |
|---|---|---|
| Anglais | EN | `media/lua/shared/Translate/EN/` : `IG_UI.json`, `ItemName.json`, `Print_Media.json`, `Print_Text.json`, `Sandbox.json`, `Tooltip.json`, `UI.json` |
| Français | FR | `media/lua/shared/Translate/FR/` : mêmes fichiers, mêmes clés ; plus `Mod.json` |
| Espagnol | ES, ES_MX, ES_CL, AR | `media/lua/shared/Translate/ES/`, copié tel quel dans `ES_MX/`, `ES_CL/` et `AR/` ; plus `Mod.json` |
| Portugais du Brésil | PTBR | `media/lua/shared/Translate/PTBR/` ; plus `Mod.json` |
| Russe | RU | `media/lua/shared/Translate/RU/` ; plus `Mod.json` |
| Chinois simplifié | CN | `media/lua/shared/Translate/CN/` : tout **sauf les papiers** (`Print_Media.json`, `Print_Text.json`) ; plus `Mod.json` |

Les traductions espagnole, portugaise, russe et chinoise sont **faites par IA, corrections bienvenues** (en
commentaire sur la page Workshop). Le jeu affiche le mod dans sa langue ; une phrase qui manque reste en anglais.
Les noms de lieux sont ceux de la traduction du jeu (« Малдро », « 马尔德劳 »…) ; les noms de rues restent en anglais,
comme sur la carte du jeu ; WHIPPOORWILL 2, K-7, J-07, 58-K, 243.0 MHz, les dates et les heures du cahier ne changent
pas. Les papiers suivent les règles de l'histoire dans chaque langue : ils n'expliquent jamais pourquoi l'armée était
là, et l'avion est « perdu », jamais « abattu » (le banc `dev/test_lore.lua` vérifie les phrases et les mots).

**En chinois, les sept papiers restent en anglais** (le reste est traduit : noms, infobulles, options, conseils de
chargement, balise). Vérifié dans le code du jeu 42.22.2 : la fenêtre d'un papier (`ISReadABook.displayPrintMedia` →
`PZAPI.UI.PrintMedia`) n'écrit qu'avec les polices SDF du jeu, sur la feuille (`SdfOldRegular`, `SdfCaveat`, tampons en
`SdfOldBold`) comme dans la vue « texte » et le titre de la fenêtre (`SdfRegular`). Ces 10 polices n'ont aucun caractère
chinois, et aucune langue ne les remplace (`media/fonts/CN/fonts.txt` n'en parle pas). Un caractère absent n'est pas
dessiné sur la feuille, ou devient « ? » dans la vue texte (`AtomUIText.updateInternalValues`). Les papiers chinois du
jeu ont le même défaut. Le joueur chinois lit donc les papiers en anglais, en entier.

Vérifié aussi dans le code du jeu 42.22.2 (détails dans « Sources et outils ») :
- l'espagnol du Mexique, du Chili et d'Argentine (`ES_MX`, `ES_CL`, `AR`) ne reprend pas `ES` tout seul : sans la copie, ces joueurs
  verraient l'anglais ;
- `Mod.json` traduit la description dans la liste des mods (aussi en français) ; le nom reste « Knox Visitor » ;
- le jeu prend lui-même ses polices russe et chinoise. Sa police chinoise n'a pas tous les caractères simplifiés :
  certains ne s'affichent pas, dans le mod comme dans les textes du jeu (⏳ à voir en jeu) ;
- la taille d'un papier : le jeu ne coupe une ligne qu'à une espace, dès qu'elle atteint la largeur de la feuille. Le
  banc refait ce calcul avec les polices du jeu, pour chaque langue : le texte doit s'arrêter avant le tampon ou le
  dessin placé dessous. Le papier le plus rempli est le badge russe (88 % de la place). Un tampon trop long est déplacé
  pour rester sur la feuille ; en russe, « ДЛЯ СЛУЖЕБНОГО ПОЛЬЗОВАНИЯ » tient sur deux lignes ;
- un conseil de chargement s'écrit sur une seule ligne, sans retour à la ligne : 1 280 pixels de large au plus (le plus
  large, en russe, en fait 1 008) ;
- le nom de la chaîne de la balise est dans la langue du serveur en multijoueur (en solo, la vôtre) ; en anglais si le
  serveur n'a pas les textes du mod (vu sur un serveur dédié, 0.5.2) ;
- contrôle : `check_translations.py . --game "<dossier Java du jeu>"` (outil du skill pz-mod-docs de l'auteur,
  hors dépôt).

Les sous-menus du menu de debug sont en anglais seulement.
