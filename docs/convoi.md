# Le convoi de l'armée qui roule (Knox Visitor 0.2.0, refait en 0.6.0)

> **0.6.0 (publiée sur GitHub le 16/12/2026, sur le Workshop avec la 0.7.0 le 20/12/2026).** Le convoi est refait : le tracteur est un **M1070** et la remorque une
> semi-remorque porte-char **M1000**. Le convoi d'aujourd'hui : [Le convoi en jeu](#le-convoi-en-jeu) ; la refonte et
> ses essais : [La refonte de la 0.6.0](#la-refonte-de-la-060). Les autres sections décrivent le convoi de la 0.2.0 à la
> 0.5.11 (tracteur « M-994 » et remorque « M-377 », inventés) et sont gardées comme historique : leurs mesures ne
> valent plus pour le convoi d'aujourd'hui.

## Le convoi de la 0.2.0 à la 0.5.11 (historique)


Au poste d'écoute du site L, le camion de l'armée qui emportait la moitié B de la soucoupe est maintenant **un vrai
convoi** : un tracteur et une remorque que l'on peut conduire. Design choisi par le joueur : **B « Le lourd »**.

- **Tracteur M-994** (`Base.KV_ArmyTractor`, « Tracteur de l'armée M-994 ») : 6x6 à nez plat, treuil, pare-buffle,
  roue de secours, coffres, gyrophare éteint, camouflage trois tons terni.
- **Remorque surbaissée M-377** (`Base.KV_ArmyLowboyTrailer`, « Remorque surbaissée M-377 ») : 3 essieux jumelés,
  rampes relevées, chaînes, fanions, plaque « OVERSIZE LOAD » jaune passé, et **la moitié B de la soucoupe** dans son
  maillage ; 0.2.1 : sur le plateau arrière, **la cage aux trois chapeaux** (voir
  [La cage du plateau arrière](#la-cage-du-plateau-arrière-021)).

Les noms M-994 et M-377 sont inventés (recherche du 2026-12-01 : aucun véhicule militaire connu sous ces numéros ;
le plus proche est la famille M996-M998, des Humvee). Rien n'est repris d'un véhicule réel, d'un jeu ou d'un mod.

**Modèles faits dans Blender.** Les modèles 3D et leurs textures sont faits par des scripts Blender 5.3.0
(`dev/blender/`), d'après la [fiche plus bas](#fiche-pour-le-modèle-blender) et le design B du prototype Python
(règle du joueur du 2026-12-01 : les modèles 3D se font dans Blender). Une seule commande refait tout (environ
1 min) :

```sh
blender -b --factory-startup -P dev/blender/convoi.py -- tout
```

Détails : [Les modèles Blender](#les-modèles-blender) ; format et réglages de l'export :
[Calibrage de l'export FBX](#calibrage-de-lexport-fbx).

Fichiers :

| Fichier | Rôle |
|---|---|
| `media/scripts/KnoxVisitor/KV_Convoy.txt` | les deux véhicules et leurs modèles (module `Base`) ; 0.6.0 : 3 peintures, coffre de la remorque, essieux animés `KV_MidAxle` et `KV_LastAxle` |
| `media/models_X/vehicles/KV_ArmyTractor*.fbx`, `KV_ArmyLowboyTrailer*.fbx` | caisses, roues, essieux (faits dans Blender) |
| `media/textures/Vehicles/KV_ArmyTractor*.png`, `KV_ArmyLowboyTrailer*.png` | peinture, masque des zones, feux |
| `media/lua/server/KnoxVisitor/KV_SiteServer.lua` | `S.CONVOY`, `S.placeConvoy`, attelage, état de départ, menu de debug (serveur) ; 0.6.0 : chargement du coffre, `S.refitOldConvoy` (tracteur d'un convoi d'avant la 0.6.0 avancé de 4 cases) |
| `media/lua/shared/KnoxVisitor/KV_ConvoyCargoPart.lua` | `init` du coffre de la remorque : objet de la pièce, puis, un peu après chaque chargement, le convoi d'avant la 0.6.0 (tracteur, coffre rempli une fois) (0.6.0) |
| `media/lua/shared/KnoxVisitor/KV_SitePlan.lua` | l'unité « convoy » du plan (point du pare-chocs, sens de marche) |
| `media/lua/client/KnoxVisitor/KV_ConvoyClient.lua` | le sous-menu `[KV debug] > Convoy` |
| `media/lua/client/KnoxVisitor/KV_ConvoyWarn.lua` | alerte de pliage, freins dans les virages trop serrés (0.5.3, 0.6.0) ; la marche arrière est tenue par le script (`maxSpeedReverse`, `KV_Convoy.txt`) |
| `media/lua/client/KnoxVisitor/KV_ConvoyHitch.lua` | atteler et dételer depuis le tracteur comme depuis la remorque (0.6.0) |
| `media/lua/client/KnoxVisitor/KV_ConvoyAxle.lua`, `media/lua/shared/KnoxVisitor/KV_ConvoyAxlePart.lua` | les essieux animés : le palier d'animation chez chaque joueur, l'objet de la pièce posé par le serveur (0.6.0) |
| `dev/blender/` | les modèles Blender : `convoi.py` (la commande), `convoi_tracteur.py`, `convoi_remorque.py`, `convoi_cage.py` (0.2.1 : la cage du plateau arrière), `convoi_commun.py`, `convoi_mesures.py` (mesures ★ et contrôle du script), `calibrage.py`, `rendus.py`, `lecture_modeles.py`, `convoi_tracteur.blend`, `convoi_remorque.blend`, `infos.json` (mesures) |
| `dev/convoi/` | le prototype Python du design B (histoire, planche avant/après) ; il n'écrit plus dans le mod |
| `dev/test_site.lua` | le banc : convoi posé, tourné, attelé, état de départ, replis, multijoueur, debug, mutations |
| `dev/blender/m1070.py`, `m1000.py`, `convoi_chargement.py`, `convoi_livrees.py` | 0.6.0 : le M1070, la M1000, les caisses du plateau, les trois peintures (même commande `convoi.py`) |
| `dev/blender/convoi_generateur.py`, `rendus_generateurs.py` | 0.6.7 : le générateur du plateau refait d'après celui du jeu, et la maquette des quatre générateurs du jeu |
| `dev/blender/convoi_roues.py`, `rendus_roues.py` | 0.6.8 : les roues du tracteur et de la remorque (versions A, B, C de la page de choix et celles de la 0.6.7), et leurs rendus |
| `dev/blender/convoi_equipement.py`, `rendus_equipement.py` | 0.6.9 : l'équipement du tracteur et de la remorque (versions A, B, C de la page de choix ; `--equipement=0.6.8` : le convoi d'avant), et leurs rendus |
| `dev/test_convoi.lua`, `dev/test_hitch.lua`, `dev/test_axle.lua` | bancs hors jeu de l'alerte et des freins, de l'attelage, des essieux animés |

## Comment le convoi arrive dans le monde

1. **Le plan** (`KV_SitePlan.lua`) réserve la voie du camion au poste (4 × 18 cases, sur le bas-côté, jamais sur la
   piste). En mode « vehicles », il ajoute une unité `convoy` : `fx, fy` = le point du pare-chocs avant (un coin de
   case, au milieu de la voie, sur le bord avant de la case du pare-chocs), `heading` = le sens de marche dans le
   monde (vers la route). Avec le camp de la 0.1.2 (porte de 7 cases grande ouverte, couloir de 5 cases en ornières
   de la piste au cratère) : la voie est dehors, à l'ouest de l'entrée (à l'est quand le poste est en miroir), à 2
   rangées au moins des battants rabattus de la porte ; rien n'y est posé (le plan saute ses cases : ni objet, ni
   clôture, ni zombie), et aucun zombie ne naît sur une case qui la touche (règle C10). Le banc `test_site`
   (cas « convoi et camp ») le vérifie sur 72 plans (9 endroits × 4 rotations, miroir ou non) avec les boîtes des
   deux véhicules. Avec la guérite et le mirador de la 0.1.3 (dans le cordon) : le même cas vérifie qu'aucune de leurs
   cases ne touche la voie ni les boîtes (3 cases libres au moins), ni le couloir, ni la porte, que la voie et le
   pare-chocs sont les mêmes sans eux, et qu'aucun zombie qu'ils déplacent ne naît contre le convoi.
   **Sous les rampes (0.6.5)** : `P.RAMP_LANDING` = 3 rangées derrière la voie, sur ses 4 colonnes, réservées
   « ramps » : ni objet, ni clôture, ni panneau. Les rampes baissées vont de la charnière (z −7,98 dans le repère de la
   remorque) au sol (z −10,03), au-delà du bout de la voie. Banc du 19/12/2026 : à l'endroit H, elles traversaient le
   cordon heras et le vantail plié du portail. Choix A du joueur : retirer ce qui est dessous ; les deux autres
   options (convoi à 5 cases vers l'est, l'arrière dans l'entrée, ou reculé de 3 cases) ne changeaient que les sites
   neufs. Le cas « piste libre » de `test_site` compare chacun des 54 plans L avec et sans la réserve : seuls des
   morceaux du cordon (heras, sacs de sable, gabions, panneaux) disparaissent, et seulement sur la réserve, soit 204
   morceaux sur les 18 plans en véhicules (les 9 endroits, en miroir ou non).
2. **Quand toutes les cases de la voie sont chargées et construites**, le serveur appelle
   `S.placeConvoy(fx, fy, z, heading)` (`KV_SiteServer.lua`).
3. **Les places** (`S.convoyLayout`) : l'origine du tracteur à `ceil(3,34) = 4` cases derrière le point du
   pare-chocs, celle de la remorque **5 cases** plus loin. `addVehicleDebug` pose un véhicule **au coin nord-ouest**
   de la case (`setX(case.x)`, `setY(case.y)`, `LuaManager$GlobalObject.addVehicleDebug @130-159`) : les deux
   origines doivent être des coins de case. Avec la sellette à z −1,70 du tracteur et le pivot à z +3,30 de la
   remorque, l'écart est de 5 cases tout rond, et les deux attaches tombent au même point.
4. **La remorque d'abord**, puis le tracteur : `addVehicleDebug(script, IsoDirections.X, nil, case)`.
   - Le script est vérifié avant (`getScriptManager():getVehicle`) : un nom inconnu donnerait un véhicule au hasard
     (`BaseVehicle.setScript` → `chooseRandomScript`).
   - Un véhicule que le jeu n'a pas mis dans le monde (place non valide, `IsoChunk.doSpawnedVehiclesInInvalidPosition`)
     n'a pas de numéro : `v:getId() == -1` (le numéro est donné par `addToWorld` → `createPhysics`, @0-51 ;
     `BaseVehicle.<init>` le met à -1). `v:getSquare()` ne suffit pas : il rend la case sous le véhicule, même hors du
     monde (`BaseVehicle.getSquare` = `getCell():getGridSquare(x, y, z)`).
   - **`v:setAngles(0, angle, 0)`** efface l'écart au hasard : `addVehicleDebug` tourne le véhicule de
     `IsoDirections.toAngle() + π`, plus `Rand.Next(-0.2, 0.2)` radian (±11,5°, @60-127). `toAngle` = rang × 2π / 8
     (`IsoDirections.<init>`), donc l'angle de lacet exact vaut S 0°, E 90°, N 180°, W 270°. `setAngles` passe par
     `setWorldTransform` (`jniTransform`) ; c'est ce transform que `BaseVehicle.save` écrit, donc l'angle exact part
     dans la sauvegarde et dans le paquet complet envoyé aux joueurs.
   - `v:getModData().KV_site = true`, dans le même tick.
5. **L'état de départ** (`S.prepareConvoyVehicle`), comme un véhicule abandonné par l'armée :

   | | Tracteur | Remorque |
   |---|---|---|
   | État des pièces | 55 à 80 % (chaque pièce qui a un objet) | 55 à 80 % |
   | Essence | **10 à 25 %** du réservoir | — |
   | Batterie | 55 à 80 % : elle marche | — |
   | Portes | fermées, **pas verrouillées**, serrure intacte | — |
   | Alarme | coupée | — |
   | Rouille | 20 à 40 % | 20 à 40 % |
   | Clé | **aucune** (`neverSpawnKey = true` dans le script) : on démarre **aux fils** | — |

   Choix des portes : l'équipage a fui en hâte quand les morts se sont relevés ; il n'y a de clé nulle part, et le
   convoi est la récompense du site. Il reste à faire les fils (Électricité 1 et Mécanique 2, ou le trait
   Cambrioleur) et à trouver de l'essence.
   Appels (vanilla, `server/Vehicles/VehicleCommands.lua`) : `part:setCondition` + `vehicle:transmitPartCondition`,
   `part:setContainerContentAmount` + `transmitPartModData`, `battery:getInventoryItem():setUsedDelta` +
   `transmitPartUsedDelta` (`Vehicles.Create.Battery`), `door:setLocked/setOpen/setLockBroken` +
   `transmitPartDoor` (`Vehicles.Create.Door`), `setAlarmed(false)`, `setRust` + `transmitRust`.
6. **L'attelage par le serveur** (`S.hitchConvoy`) :
   - d'abord `tractor:canAttachTrailer(trailer, "trailer", "trailer")` : le jeu lui-même dit si c'est possible
     (`BaseVehicle.canAttachTrailer @0-446` : aucun des deux déjà attelé, attaches présentes, `canAttach` des deux
     côtés, alignés à 53° près, à plat, **attaches à moins d'1 case** quand un des noms contient « Trailer ») ;
   - puis `tractor:addPointConstraint(nil, trailer, "trailer", "trailer")` : sans joueur, le contrôle de distance au
     joueur est sauté (`BaseVehicle.addPointConstraint @9-77`) ; le jeu ne revérifie pas `canAttachTrailer`, d'où le
     contrôle d'avant ;
   - enfin `tractor:getVehicleTowing() == trailer`.
   - **Si l'attelage échoue**, les deux véhicules restent **dételés, alignés, attaches l'une sur l'autre** : le menu
     du véhicule du jeu les attelle en un clic. Le journal le dit (`[KnoxVisitor] site: convoy: not hitched …`).
7. **Replis** :
   - scripts du convoi absents → le mode « props » : l'accessoire statique `truckV1` de la 0.1.0, case par case ;
   - monde sans véhicules (options du jeu *Véhicules* et *Taux d'apparition des véhicules*, 0.7.3, `S.newConvoyMode`) → le mode « props » aussi, pour un site qui
     commence ; les autres véhicules du site ne sont pas posés ;
   - la remorque ne peut pas être posée → l'accessoire statique à la place (`Props.placeFront`, la moitié B comprise) ;
   - le tracteur ne peut pas être posé → la remorque reste seule, avec la moitié B (journal).
   La moitié B n'apparaît jamais deux fois : en mode « vehicles », le plan ne met ni `truckV1` ni moitié B au sol, et
   le cratère n'a que A et D.
8. **Un monde commencé en 0.1.0** garde son camion statique. Le mode du convoi est figé au début du site
   (`d.convoy`, `S.markStarted`) ; un site commencé sans `d.convoy` (0.1.0) reste en « props »
   (`S.siteConvoyMode`). Sinon, des véhicules pourraient arriver sur un camion statique déjà posé, ou un camion
   statique à moitié construit resterait coupé. Rien ne plante : le plan, la voie et les marques des cases sont les
   mêmes. Pour voir le convoi qui roule : une nouvelle partie, ou le menu de debug.
9. **Après un arrêt brutal** qui perd les données du site (ModData global) alors que la carte est enregistrée,
   l'unité n'est pas reposée. Sur place, des véhicules sur la voie (`IsoGridSquare.getVehicleContainer`) ou des
   morceaux marqués `KV_site` disent « déjà là ». Depuis la 0.7.2, chaque case du convoi, des autres véhicules et de la
   caisse K-7 garde aussi une marque dans ses propres données (`KV_unit_<unité>`), enregistrée avec son morceau de
   carte : un convoi **déjà emmené** ne revient plus (avant : un deuxième convoi, avec son chargement). Une seule case
   marquée suffit. Un site d'une version d'avant reçoit ses marques dès que ses cases sont chargées.
   **Serveur dédié tué avant que la carte soit écrite** : le site se reconstruit, alors que ses véhicules, eux, sont déjà
   dans `vehicles.db` (écrit à leur création). Ceux d'avant le plantage n'ont pas la marque `KV_site` : posés sous leur
   double, ils sont retirés dans la minute (`S.dropOrphans`) ; un véhicule occupé ou déplacé reste.
   **Place prise par un véhicule** qui n'est pas du convoi (mod ajouté à une partie en cours, voiture garée là) :
   jusqu'à la 0.7.1, le convoi était noté « fait » et n'arrivait jamais. Depuis la 0.7.2, nouvel essai toutes les
   10 minutes de jeu (`S.RETRY_MINUTES`), et pose seulement sans joueur à moins de 25 cases (`S.CONVOY_CLEAR`). Les autres
   véhicules du site attendent seulement que personne ne soit debout sur leur place.
   **Place bâtie** : murs, meubles ou barricades d'un joueur, ou un joueur debout dessus, font attendre de même, dès le
   premier essai. Un objet au sol, des traces d'animaux ou du verre cassé ne comptent pas (`LOOSE`). Après une attente,
   une épave remorquée par un joueur au pied des rampes reste où elle est. Une épave du jeu part au premier essai, même
   avec un joueur debout sur la place.
   **Limite** : un mur de joueur **et** une épave du jeu sur la place au premier essai : l'épave reste, pour ne pas toucher à
   une base. Le mur enlevé, il faut aussi remorquer l'épave.
   **Limite** : un convoi déjà noté « fait » sans avoir été posé (0.7.1 ou avant) ne revient pas avec la 0.7.2 : rien
   dans les données ne le distingue d'un convoi emmené. Un administrateur peut le poser par le menu de debug.
10. **Un site construit avant la 0.6.5** garde son cordon sous les rampes jusqu'au premier chargement de sa remorque :
    `P.fillOnce` (`KV_ConvoyCargoPart.lua`, une centaine de ticks après l'init de la pièce du coffre, sur le serveur
    ou en solo) appelle alors `S.clearRampLanding` (`KV_SiteServer.lua`). Les cases sont la réserve « ramps » du plan,
    les mêmes que pour un site neuf, si la remorque est encore à sa place (le pied de ses rampes, `R.FOOT`, à une
    case près de la réserve). Retirés (`transmitRemoveItemFromSquare`) : les objets `KV_site` de ces sortes, grillage
    heras, murets de sacs de sable, gabions et panneaux ; jamais un objet d'un joueur (sans `KV_site`). Puis la
    remorque est marquée (`KV_rampLanding`, `transmitModData`) : une seule fois. Remorque déplacée ou case pas encore
    chargée : rien de retiré ni de marqué, nouvel essai au chargement suivant. Journal :
    `[KnoxVisitor] site: convoy: N fence piece(s) removed under the ramps of trailer ID`. Le cas « rampes et cordon
    (0.6.5) » de `test_site` construit l'endroit H sans la réserve, puis recharge ce monde avec la 0.6.5 : 13 morceaux
    retirés, la marque, le journal, l'objet d'un joueur gardé, la remorque déplacée laissée.

## Multijoueur

- **Le serveur pose et attelle** ; les joueurs n'envoient que la commande de debug, vérifiée par le serveur.
- **Les véhicules** partent chez les joueurs proches dans un paquet complet (`VehicleManager.sendVehicles` →
  `VehicleFullUpdate`, qui contient `BaseVehicle.save` : position, angle, pièces, ModData, attelage).
- **L'attelage** : sur le serveur, `addPointConstraint` appelle `VehicleManager.attachTowing`, qui note la paire dans
  sa table `towedVehicleMap` et envoie `VehicleTowingAttach` à **tous** les joueurs connectés
  (`INetworkPacket.sendToAll`) ; chacun refait la liaison chez lui (`VehicleTowingAttachPacket.processClient @0-67`).
  Sur un serveur, la liaison physique n'est créée que chez les joueurs : c'est le jeu de celui qui conduit qui simule.
- **Un joueur qui arrive plus tard voit le convoi attelé** (prouvé dans le jar 42.22.2) :
  1. à sa connexion, `ConnectPacket.parse` appelle `GameServer.sendInitialWorldState`, qui lui envoie
     `VehicleTowingState` avec **toute** la table `towedVehicleMap` du serveur ;
  2. `VehicleTowingStatePacket.processClient` la copie dans la table de son jeu ;
  3. le paquet complet du tracteur porte `vehicleTowingId` (`BaseVehicle.save @756-814`, relu par `load`) ;
  4. `BaseVehicle.update` appelle `tryReconnectToTowedVehicle` tant que l'attelage n'est pas refait
     (`physics != null`, `vehicleTowingId != -1`, `vehicleTowing == null`) ; chez un joueur, cette fonction prend la
     remorque dans `VehicleManager.getTowedVehicleID`, vérifie `canAttachTrailer(…, true)` et refait
     `addPointConstraint`.
- ✅ **Après un redémarrage du serveur**, le jeu rattelle le convoi tout seul (vu en jeu) : le serveur crée aussi le contrôleur physique des véhicules
  (`BaseVehicle.createPhysics @232-241`, sans condition), donc sa propre branche de `tryReconnectToTowedVehicle`
  (recherche par `getSqlId`) refait l'attelage et remplit sa table.
- Le banc (`dev/test_site.lua`) simule ces paquets : serveur + 2 joueurs, puis un 3e joueur qui se connecte après
  l'attelage.
- **Le décrochage de la remorque** se décide chez le conducteur, pas sur le serveur (règle du jeu, voir
  [La remorque qui se décroche toute seule](#la-remorque-qui-se-décroche-toute-seule-053)) ; son jeu envoie la
  commande `vehicle` / `detachTrailerSpontaneous`, et le serveur dételle chez tout le monde. Depuis la 0.5.3, le
  message d'avertissement ne s'affiche que chez le conducteur (aucun message réseau) et le serveur note chaque
  décrochage du convoi dans son journal (`convoy: the game unhitched the trailer by itself`).

## Preuves : le véhicule dans le jeu (42.22.2)

| Fait | Preuve |
|---|---|
| Une remorque doit avoir « Trailer » dans son nom de script, sinon elle est tirée à la corde et freinée | `BaseVehicle.addPointConstraint @180-337`, `CarController.updateTrailer @155-287` (étude `R_vehicule.md`) |
| Module `Base` : les noms sans point des `template` et des modèles s'y cherchent | `ScriptBucketCollection.getScript @45-63` |
| 4 roues physiques au plus | `BaseVehicle.<init>` : tableau de 4 `WheelInfo` |
| La roue dessinée est à `offset.y + (repos − longueur de suspension)` (+ le décalage du modèle du véhicule) ; le modèle de la pièce est ensuite décalé de son propre `offset` (x retourné) | `BaseVehicle.updateTransform @926-1037` et `@1083-1171` |
| Le décalage du `model` du véhicule s'ajoute aussi aux attaches et aux passagers | `BaseVehicle.getAttachmentLocalPos @25-55`, `getPassengerLocalPos @12-33` |
| `scale` du `model` du véhicule multiplie toutes les valeurs du script (dont `suspensionRestLength`, `maxSuspensionTravelCm`) | `VehicleScript.Loaded @1-430` |
| La boîte `extents` est centrée sur `centerOfMassOffset` ; deux véhicules dont les boîtes se touchent ne sont pas posés tous les deux | `BaseVehicle.testCollisionWithVehicle @108-600`, `IsoChunk.doSpawnedVehiclesInInvalidPosition @103-148` |
| Un modèle = un seul maillage : le premier de la scène, ou celui nommé (`fichier\|nom`) ; un second matériau serait perdu | `ProcessedAiScene.processAiScene @16-48`, `findMesh @0-73` |
| Le jeu dessine un véhicule dans un repère où x est retourné (`-offset.x` partout) ; dans un FBX de véhicule vanilla, le côté gauche est à −X, l'avant à −Z, le haut à +Y (après les transformations des objets) | `BaseVehicle.updateTransform @137-386` ; [Calibrage de l'export FBX](#calibrage-de-lexport-fbx) (6 fichiers vanilla) ; ⏳ à voir en jeu |
| Couleurs du masque et pièces qui les allument | `media/shaders/vehicle.frag` (colZone1 à 27) ; `BaseVehicle.updateLights @447-733` (`textureLightsEnables2`) |
| Les feux stop d'une remorque s'allument quand son tracteur freine | `BaseVehicle.updateLights @651-694` |
| `forcedColor = H S V` (la couleur des bosses `Veh_Damage1/2`) | `VehicleScript.Load @1333-1384` ; `vehicle.frag` |
| Le nom affiché vient de `IGUI_VehicleName` + nom du script | `client/Vehicles/ISUI/ISVehicleMenu.lua:866-868`, `ISVehicleMechanics.lua:1155` |

**Repère et hauteur** (`KV_Convoy.txt`, `scale = 1.0` partout, `model offset = 0`) : 1 unité = 1 case ; +Z avant,
+Y haut, +X gauche ; le sol est à y = 0 quand le véhicule est au repos. Dans Blender, le même véhicule a l'avant vers
+Y, le haut vers +Z et la gauche vers −X (Blender = (−X, Z, Y) du script, une rotation sans miroir). La roue est dessinée à `offset.y` plus le
tassement de la suspension ; on a pris `offset.y = rayon − 0,10` (tassement attendu ≈ 0,10 case avec la raideur
choisie, ordre de grandeur relevé sur le pick-up vanilla : roue du maillage dans son passage de roue). Au repos, la
roue touche le sol du modèle. ⏳ Si la caisse flotte ou s'enfonce, régler `offset.y` des roues (ou
`suspensionRestLength`) au premier essai.

**Le menu d'attelage** du jeu cherche les véhicules dont la case est à ±6 cases de celle du véhicule
(`ISVehicleTrailerUtils.getTowableVehicleNear`) : les deux origines sont à 5 cases quand le convoi est attelé.

## Le menu de debug « Convoy »

Clic droit au sol > `[KV debug]` > **Convoy** > *Place army convoy (hitched) here, heading north / east / south /
west* : le serveur pose le convoi attelé, l'avant du tracteur au coin nord-ouest de la case visée ; le convoi
s'étend sur environ 15 cases derrière (viser un terrain plat et dégagé). Mêmes droits que les autres menus de debug :
`-debug` en solo ; sur un serveur, administrateur (droit de poser des tuiles), même si le serveur tourne en `-debug`.

## Les modèles Blender

```sh
blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --finition=B   # le convoi du mod (0.6.0)
blender -b --factory-startup -P dev/blender/convoi.py -- tout          # tout : modèles, textures, .blend, rendus (~1 min)
blender -b --factory-startup -P dev/blender/convoi.py -- tracteur      # un véhicule seul (ou : remorque, rendus)
python3 -I -B dev/blender/convoi_mesures.py                            # contrôle : KV_Convoy.txt contre les mesures ★
blender -b --factory-startup -P dev/blender/calibrage.py -- --nous     # calibrage sur les FBX vanilla, et relit les nôtres
```

Toujours `--factory-startup` (ni réglages ni extensions de l'utilisateur), jamais `-y`. Ce que fait `convoi.py`, pour
chaque véhicule :

1. **Deux modèles** dans le repère du script (`convoi_tracteur.py`, `convoi_remorque.py`, mesures ★ de
   `convoi_mesures.py`) :
   - le **modèle léger** (le jeu) : boîtes, prismes, cylindres, sans faces cachées (dessous) ;
   - 0.2.1 : la remorque appelle aussi `convoi_cage.build_cage()` (la cage et les trois chapeaux, dans les deux
     modèles) ;
   - le **modèle détaillé** (seulement pour la cuisson) : chaque pièce biseautée, plus la calandre, les ouïes du capot,
     les phares et leurs cerclages, les portes en relief, les vitres et leurs joints, les poignées, les charnières, les
     feux de toit, les colliers, les sangles des réservoirs, les sculptures des pneus, les jantes creuses avec moyeu et
     écrous, les poches de ridelles, les nervures des rampes ; à part, les pochoirs en police 5 × 7 du dépôt
     (« U.S. ARMY », « M-994 », « J-07 », « HQ-3 », « M-377 », « OVERSIZE LOAD ») et les joints peints.
2. **Dépliage des uv** du modèle léger (Smart UV Project, même densité partout, îles rangées dans un seul atlas pour la
   caisse, la roue et l'essieu). 0.2.1 : les pièces fines marquées `strip=True` (barreaux, montants, traverses et
   patins de la cage) ont une couture sur une arête longue et sont dépliées en une seule bande (`_strip_seams`), au lieu
   d'une île par face : sinon les marges entre les îles mangeaient la texture (densité de la remorque 58 au lieu de 62
   px par case). Le tracteur n'a aucune pièce marquée : son dépliage ne change pas.
3. **Cuisson Cycles** (carte graphique Metal) du détaillé vers le léger, à 1 024 × 1 024, puis réduite à 512 :
   couleur (camouflage trois tons en bruit 3D, planches, tôle larmée, sculptures, bandes, verre), **occlusion
   ambiante** (les roues à leur place et la moitié B cachent la caisse), **arêtes** (nœud Bevel contre la vraie
   normale), hauteur et normale, bruits (taches, rouille, boue, éclats), **masque des zones**. Le modèle léger est
   caché des rayons pendant la cuisson (sinon il couvre le détaillé).
4. **Peinture « esprit du jeu »** sur les passes cuites (`convoi_commun.paint`, `style-pz.md` § 5) : lumière peinte
   (dessus +12 %, dessous −20 %), occlusion −25 à −36 %, taches, arêtes usées claires, éclats d'apprêt, rouille en bas et
   sur l'acier nu, boue sur le tiers bas, poussière dessus, grain ±5. 0.2.1 : le feutre et le tissu des chapeaux
   (catégories d'id 24 et 25) n'ont ni rouille, ni éclats, ni boue ; taches plus douces, arêtes un peu râpées, moins de
   poussière ; les trous d'écoulement (id 26) restent sombres.
   0.4.0 : sur la remorque, la tôle larmée (id 13) est assombrie de 16 % et la copie de la moitié B est salie
   (`convoi_moitie_b.py`, version A choisie par le joueur le 03/12/2026 : passes cuites sur la moitié B, clairs
   comprimés, gris réchauffé, occlusion de la remorque, coulures, crasse, poussière). Raison : le shader des véhicules
   borne la lumière à 1 (`vehicle.frag`), un véhicule n'est jamais plus clair que sa texture ; le gris neutre clair de
   la soucoupe paraissait blanc en jeu. `soucoupe.png` et `Saucer.png` ne changent pas. 0.7.0 : ce carré sali
   devient la texture de la pièce `KV_CargoSaucer` (voir plus bas) ; `Saucer.png` n'existe plus (une texture par
   morceau, `docs/soucoupe.md`).
5. **Masque et feux** : chaque pixel du masque est ramené à la couleur de zone exacte la plus proche ; la texture des
   feux en est tirée (phares blanc chaud, feux arrière et stop rouges, transparent ailleurs).
6. **Export FBX** (un fichier par modèle, triangulé, une matière, une couche d'uv ; deux couches identiques pour
   les roues et les essieux, voir [Les pneus et le shader `vehiclewheel`](#les-pneus-et-le-shader-vehiclewheel))
   avec les réglages du calibrage ;
   **fichier `.blend`** (`dev/blender/convoi_tracteur.blend`, `convoi_remorque.blend`) : le modèle du jeu avec sa
   texture, une copie liée de la roue ou de l'essieu à chaque roue physique, le modèle détaillé et ses matières.
7. **Rendus** à la caméra du jeu (`rendus.py`, orthographique, 30° vers le bas, lumière douce, fond transparent avec
   l'ombre au sol) : `docs/images/rendu_convoi.png` (même cadrage et même échelle que l'ancien rendu, avec le pick-up
   vanilla, rendu seulement), `docs/images/rendu_tracteur.png` (gros plan, 128 px par case), et les rendus sans sol
   mesurés par `pz_style.py` (`dev/blender/rendus/`).

| Modèle | Triangles (jeu) | Triangles (détaillé, cuisson) |
|---|---|---|
| Tracteur : caisse 624 + 2 roues avant (60) + 2 essieux arrière (196) | **1 136** | 21 722 + 6 136 + 17 244 |
| Remorque (0.2.1) : caisse 330 + cage 302 + chapeaux 128 + moitié B 1 730 + 2 paires jumelées (68) + 2 essieux (128) | **2 882** (2 452 en 0.2.0, sans la cage ; 1 763 avec l'ancienne moitié B de 1 039) | 17 790 (caisse et cage) + 9 544 + 16 392 |
| Pour comparer : pick-up militaire vanilla avec ses roues | 1 102 | |
| Bétaillère vanilla avec ses roues | 918 | |

- La moitié B est **la même** que celle du cratère (`dev/soucoupe/sources/demi_b_v1.x`, lue par
  `lecture_modeles.read_x`), même échelle, pas simplifiée. 0.2.0 : elle vient de la soucoupe refaite dans Blender
  (`dev/blender/soucoupe.py`, voir [docs/soucoupe.md](soucoupe.md#020--la-soucoupe-refaite-dans-blender)) : 1 730
  triangles (dessous jamais vu enlevé) ; sa texture est le carré du haut à droite de `soucoupe.png` (1 024 × 1 024),
  repris tel quel comme moitié droite de la texture de la remorque (`convoi.assemble_trailer`, uv
  `(u, 1 − 2v)` dans `halfb_object`).
- Textures : tracteur 512 × 512 (52 px par case) ; remorque 1 024 × 512 (à gauche la remorque et sa cage, 61,7 px par
  case depuis la 0.2.1, 68 avant ; à droite la moitié B) ; masque et feux de même taille.
- Zones du masque (pixels) : tracteur phares, feux arrière, feux stop, portes, vitres, pare-brise, capot ; remorque feux
  stop. Couleurs exactes contrôlées (`dev/blender/infos.json`, `zones_px`).
- Style du jeu : `pz_style.py mesure --type=rendu` sur le rendu Blender sans sol, à la caméra du jeu : convoi
  **100 / 100**, gros plan du tracteur **100 / 100** ; textures `--type=texture --ref=metal` : 100 et 100 (0.2.1, avec
  la cage : convoi 100, texture de la remorque 100).
- Le côté gauche se reconnaît : échappement, gyrophare et pochoirs « U.S. ARMY » et « M-994 » à gauche ; prise d'air
  et coffre à batteries à droite.

### Variantes d'aspect du tracteur (0.5, à faire choisir au joueur)

Sur la branche `v0.5/esthetique`, `convoi.py` sait faire trois autres aspects du tracteur
(`dev/blender/convoi_tracteur_variantes.py`) ; sans option, il fait toujours le tracteur de la 0.4.0 :

```sh
blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --style=A --sortie=/tmp/kv_A     # ou B, C
blender -b --factory-startup -P dev/blender/rendus_variantes.py -- --modeles=/tmp/kv_A --sortie=/tmp/kv_A/images
```

- **A « Finition »** : même silhouette, mieux faite (calandre en creux, pare-chocs à chanfrein, crochets, rétroviseurs
  sur bras, marchepieds à deux marches, échappement à pare-chaleur, joints, charnières, pochoirs des deux côtés, plaque
  jaune de classe de pont), cuisson avec une passe de creux fins (`cav`) et peinture `paint_fini` ; même camouflage.
- **B « Peinture d'époque »** : le modèle de A en camouflage OTAN trois tons (CARC, 1985-1995) : vert, brun, noir
  (environ 46 / 40 / 14 % mesurés sur la cuisson), mat et poussiéreux, pochoirs noirs.
- **C « Silhouette »** : long capot effilé, cabine plus haute à pare-brise incliné, ailes plates à phares dans la face
  avant, deux cheminées, filtre à air rond, trompes sur le toit ; mêmes roues, sellette, boîtes physiques.
- **Col de cygne en virage** (étude de la branche `v0.5/virages`) : le plateau haut du col (x ±1,00, y 1,02 à 1,26,
  de 1,55 derrière le pivot à 0,55 devant) balaie l'arrière du tracteur quand la remorque tourne. `convoi.py` compte
  les points du tracteur dans ce passage (lacet −90° à +90°, `infos.json` : `col_de_cygne`) : 0 pour A, B et C (coffre
  et bidons contre la cabine, plus de roue de secours debout, ailes arrière au ras du plancher) ; le tracteur 0.4.0 en
  a (coffres, roue de secours, ailes arrière). Image : `virage60.png` de `rendus_variantes.py`.
- `--sortie` écrit FBX, PNG, `.blend` et `infos.json` hors du mod ; sans `--sortie`, une variante remplace les fichiers
  du tracteur du mod (à faire seulement après le choix du joueur).

## Calibrage de l'export FBX

Blender 5.3.0 n'exporte plus le `.x` (seulement FBX et glTF). Le jeu lit les véhicules vanilla en **FBX** : 146 fichiers
dans `media/models_X/vehicles/`, aucun `.x`. On garde donc ce format, réglé pour que nos fichiers soient lus comme les
leurs. Étude dans Blender (`dev/blender/calibrage.py`, lecture seule, rien n'est copié) de véhicules vanilla et de leurs
scripts (`media/scripts/generated/vehicles/`) :

| Fichier vanilla | Ce qu'on y lit | Conclusion |
|---|---|---|
| `ModernCarWithDoors_Martin.fbx` (FBX SDK) + `vehicle_car_modern_martin*.txt` | sommets bruts en z haut (y avant), `PreRotation` −90° en x sur chaque objet ; après cette rotation : `DoorFrontLeft_mesh` à x −69, `DoorFrontRight_mesh` à x +69, `Hood_mesh` à z −87, `Trunk_mesh` à z +68 ; zones du masque `vehicle_carmodern_mask.png` : phare gauche (192, 0, 0) à x −34,5, porte avant gauche à x −59 ; caisse × 0,01 (`scale` du modèle) = 0,915 × 0,629 × 2,324 contre `extents` 0,93 × 0,64 × 2,31 | dans l'espace des objets : **gauche −X, avant −Z, haut +Y** ; taille = sommets × `scale` ; le facteur d'unité du fichier (2,54) n'est **pas** appliqué |
| `Vehicles_PickUpVan.fbx` (FBX texte, pick-up qui apparaît en jeu) + `vehicle_pickupvan_*.txt` | même `PreRotation` ; zones `vehicle_pickuptruck_mask.png` : phare droit x +39, porte avant gauche x −49, porte avant droite x +49, capot z −100 ; attache `trailer` du script (z −1,1813) = z +148 du fichier, l'arrière ; caisse × 0,008 = 0,977 × 0,708 × 2,26 contre 0,868 × 0,626 × 2,231 | idem |
| `vehicle_livestocktrailer.fbx` (remorque qui apparaît en jeu) | `Lcl Scaling` 0,0254 sur l'objet ; avec lui, × 0,4 = 1,22 × 0,99 × 2,71 (timon compris) contre `extents` 1,12 × 0,88 × 2,18 ; sans lui, 39 × 48 × 107 ; le timon (bout étroit) est à −Z | les **transformations des objets sont appliquées** (échelle comprise) ; avant −Z |
| `vehicle_utilitytrailer.fbx` (`Base.Trailer`) | timon à −Z | avant −Z |
| `SportsCarWithDoors.fbx` (exporté par Blender 2.79) | sommets déjà dans l'espace du jeu, sans rotation d'objet ; réglages globaux différents (Front −Z, Coord −X) ; porte gauche x −2,1, capot z −1,4 | même espace que les autres : les réglages globaux d'axes ne comptent pas, l'espace des objets oui |
| `ModernCarWithDoors.blend` (fichier Blender des développeurs, ouvert sans ses scripts) | `Hood_obj` à y +1,7, `DoorFrontLeft_obj` à x −1,6, haut +Z | **dans Blender, un véhicule a l'avant vers +Y, la gauche vers −X, le haut vers +Z** |

Réglages de l'export (`convoi_commun.EXPORT`) : `axis_forward='-Z'`, `axis_up='Y'`, `bake_space_transform=True`,
`apply_scale_options='FBX_SCALE_UNITS'`, `apply_unit_scale=True`, `global_scale=1.0`, `mesh_smooth_type='OFF'`
(normales des arêtes vives exportées), `use_triangles=True`, une matière, une couche d'uv, `path_mode='STRIP'`.
Preuve (`calibrage.py -- --nous`, qui relit nos fichiers comme les vanilla) : aucune transformation d'objet, réglages
globaux comme les véhicules vanilla qui apparaissent en jeu (Up Y+, Front Z+, Coord X+ ; unité 100, ignorée), sommets
en cases ; avant du tracteur (treuil) à z −3,33, arrière à +3,19 ; échappement (gauche) à x −0,82, prise d'air (droite) à
x +0,88 ; remorque de z −3,85 (col) à +6,54 (plaque). Les mêmes rapports que les FBX vanilla, avec `scale = 1.0` :
`KV_Convoy.txt` ne change pas (ses mesures sont en cases, dans le repère du script).

Les anciens `.x` du prototype sont supprimés : le jeu cherche un modèle par son nom, sans l'extension, et il ne doit
jamais y avoir deux fichiers du même nom.

⏳ À voir en jeu : le côté gauche (échappement, pochoirs lisibles) et l'échelle (à côté d'un pick-up). Si le modèle
était retourné, `MIROIR = True` dans `dev/blender/convoi_commun.py` le retourne (le calibrage dit que c'est inutile).

## Le prototype Python (histoire)

`python3 -I -B dev/convoi/faire.py` refait le prototype B (design choisi par le joueur) dans
`dev/convoi/sortie_prototype/` (hors du dépôt), **jamais dans le mod**. Il a servi au choix du design et sert à la
planche avant/après (`rendus.py --planche=… --prototype=…`). Prototype : tracteur 1 170 triangles, remorque 2 168 ;
textures peintes en Python ; style 100 / 100.

## Fiche pour le modèle Blender

*Fiche du M-994 et de la M-377 (0.2.0 à 0.5.11). Les cotes du M1070 et de la M1000 sont dans [het.md](het.md) et en
tête de `dev/blender/m1070.py` et `m1000.py`.*

Respectée par les modèles Blender, pour que les scripts (`KV_Convoy.txt`), le placement (`S.CONVOY`) et le banc
restent justes (boîtes et triangles mesurés : `dev/blender/infos.json`). Unités : **cases** (1 unité Blender = 1 case ; le pick-up vanilla fait 1,58 × 1,20 × 3,98 cases).
Repère du jeu : **+Z avant, +Y haut, +X gauche** (côté conducteur) ; sol à y = 0. Si on change une mesure marquée ★,
changer aussi `KV_Convoy.txt` et `dev/blender/convoi_mesures.py` (seule source, lue par Blender et par le prototype ;
`python3 -I -B dev/blender/convoi_mesures.py` les compare).

### Tracteur M-994

| Mesure | Valeur |
|---|---|
| Origine | au sol (y = 0), au milieu de la largeur ; z = 0 au milieu de la longueur |
| Boîte | x −1,08 à +1,08 (rétroviseurs) ; y 0 à 2,55 (haut de l'échappement ; toit de cabine 2,24) ; z −3,19 (feux arrière) à +3,34 (treuil) ★ |
| Roues avant (directrices) | ★ centre x ±0,80, z +2,15, rayon 0,46, largeur 0,36 ; roue simple, même modèle à gauche et à droite (jante des deux côtés) |
| Essieux arrière | ★ z −1,35 et −2,42 ; roues jumelées à x ±0,80 (2 pneus de 0,26 de large, 0,025 d'écart), rayon 0,46 ; **un modèle d'essieu entier** (les deux côtés, tube d'essieu, nez de pont en cylindres d'axe X), centré en x = 0 |
| Roues physiques | ★ FrontLeft (+0,80 ; +2,15), FrontRight (−0,80 ; +2,15), RearLeft (+0,70 ; −1,35), RearRight (−0,70 ; −2,42) ; les essieux sont recentrés par le décalage du modèle de la pièce (−0,70 et +0,70) |
| Attache `trailer` (sellette) | ★ le dessus de la sellette est à (0 ; 1,02 ; −1,70) ; depuis la 0.5.0, l'attache du script (point d'attelage du moteur) est à (0 ; 0,40 ; −1,70), 0,62 plus bas, comme celle de la remorque (`convoi_mesures.py`, `PIVOT_Y` ; CHANGELOG 0.5.0, « Les virages du convoi ») |
| Attache `trailerfront` (crochets avant) | (0 ; 0,62 ; +3,30) |
| Hauteur de caisse | longerons y 0,56 à 0,76 ; pare-chocs 0,52 à 0,84 ; plancher de cabine 1,00 ; derrière la cabine, rien au-dessus de y 0,98 sauf la sellette (le col de cygne de la remorque passe au-dessus) |
| Côté gauche (+X) | échappement, pochoirs « U.S. ARMY » et « M-994 », gyrophare ; à droite : prise d'air (pour reconnaître le sens en jeu) |
| Triangles | caisse ≤ 800 ; avec ses 4 modèles de roues ≈ 1 100 à 1 200 (comme le pick-up vanilla) |

### Remorque surbaissée M-377

| Mesure | Valeur |
|---|---|
| Origine | au sol, au milieu de la largeur, **3,30 cases derrière le pivot** ★ |
| Boîte | plateau x ±1,00 ; moitié B x ±1,655 (±1,725 en 0.1.x) ; y −0,03 (roues des béquilles, 0.4.0) à 2,64 (haut de la moitié B) ; z −6,535 (rampes) à +3,85 (avant du col) |
| Pivot (attache `trailer`) | ★ (0 ; 1,02 ; +3,30), sous le col de cygne, à la hauteur de la sellette ; depuis la 0.5.0, l'attache du script est à (0 ; 0,40 ; +3,30), 0,62 plus bas, comme celle du tracteur |
| Col de cygne | dessus y 1,26, dessous 1,02, z +1,75 à +3,85 ; col incliné de z +1,05 à +1,80 ; **la remorque, sa boîte `extents` et ses boîtes physiques commencent derrière z +1,40**, sauf le col de cygne (au-dessus de y 1,04) |
| Plateau | puits y 0,36 à 0,64 (z −4,50 à +1,05) ; plateau arrière y 0,71 à 0,97 au-dessus des essieux |
| Essieux | ★ z −5,10, −5,68, −6,26 ; roues jumelées à x ±0,72 (2 pneus de 0,22, 0,025 d'écart), rayon 0,27 |
| Roues physiques | ★ FrontLeft (+0,72 ; −5,10) et FrontRight (−0,72 ; −5,10) : **une paire jumelée** chacune ; RearLeft (+0,72 ; −5,68) et RearRight (−0,72 ; −6,26) : **un essieu entier** chacune, recentré (−0,72 et +0,72) |
| Béquilles | 0.4.0, version A : deux béquilles télescopiques aux coins avant du plateau bas, tube extérieur x ±1,00 à ±1,10 (z +0,94 à +1,04, y 0,29 à 0,63), tube intérieur, traverse sous le plateau, boîte de manivelle et manivelle repliée à droite (−X) ; au pied, deux roues pleines jumelées (rayon 0,14, axe y 0,11 : bas à y −0,03, de x ±0,925 à ±1,175) ; boîte physique « appui avant » au même niveau : dételée, la remorque s'y pose ; 156 triangles ; îles d'uv dans un bloc à fond sombre au coin sans rouille de l'atlas (`convoi.py`, `BLOCK`) |
| Moitié B | la moitié B du cratère, **même échelle** (`dev/soucoupe/sources/demi_b_v1.x`), centrée en x = 0 et z −1,725, sur 3 cales (dessus y 0,76) ; boîte x ±1,655, y 0,76 à 2,637, z −4,769 à +1,319 ; la coupe (les bobines) regarde la gauche (+X) ; 4 chaînes de travers |
| Arrière | rampes relevées, 2 fanions rouges ternis, plaque « OVERSIZE LOAD » jaune passé, 2 feux stop |
| Cage (0.2.1) | `convoi_cage.py` : sur le plateau arrière (dessus y 0,97), x −0,85 à +0,15, z −5,75 à −5,01, haut y 1,75 ; porte rabattue vers +X jusqu'à x +0,79, bout posé sur la tôle ; les 3 chapeaux en rang sur la porte (x ≈ +0,51 ; z −5,17, −5,39, −5,59) ; dans la boîte actuelle (aucun changement de `KV_Convoy.txt`) ; à 0,2 case au moins de la queue de la moitié B (z −4,80), 1,2 case de la chaîne la plus proche (z −3,725), 0,4 case des rampes relevées |
| Triangles | caisse ≤ 800 (330 + cage et chapeaux 430, 0.2.1) ; moitié B ≈ 1 750 (0.2.0, modèle Blender de la soucoupe) ; avec les roues ≤ 3 000 (le style du jeu : décor ≤ 3 000 ; 2 500 en 0.2.0) |

### Les pneus et le shader `vehiclewheel`

Essai du 03/12/2026 (photos du joueur) : les pneus arrière du tracteur étaient **rayés de camouflage** (vert, beige, bleu
des vitres), alors que les rendus Blender les montraient noirs. La cause, lue dans le jeu 42.22.2 (`dev/jdis.py`) :
- un modèle de script est **statique** par défaut (`ModelScript.<init>` @7-9) ; son shader est alors la variante
  `_static` (`Model.CreateShader`, `ShaderProgram.getRootVertFileName` @0-43). Les attributs des sommets sont liés par
  le texte `layout (location = N)` des shaders (`ShaderUnit.attach` @57-100) ;
- un **FBX statique** est chargé avec les attributs 0 position, 1 normale, 2 + k couche d'uv k, **sans tangente**
  (`ImportedStaticMesh.processAiScene` @35-95 et @276-339) ; `vehicle_static.vert` lit ses uv en 2 : la caisse est juste ;
- `vehiclewheel_static.vert` lit ses uv en **3** (« location = 2 is tangent ») : il est fait pour les roues vanilla, des
  `.txt` (`media/models/Vehicles_Wheel.txt`) chargés avec position, normale, tangente, uv
  (`VertexBufferObject.<init>(VertexPositionNormalTangentTexture[], int[])` @42-87) ;
- avec une seule couche d'uv, l'attribut 3 n'est pas dans notre tampon : `VertexBufferObject.BeginDraw` n'active que
  les attributs du modèle (@39-298) et `FinishDraw` ne coupe que ceux des os (@0-44) ; l'attribut 3 lit donc le tampon
  du dernier modèle dessiné qui l'avait (os d'un personnage, 2e couche d'uv d'une voiture vanilla…) : le pneu prend des
  bandes de tout l'atlas, différentes d'une image à l'autre.

Ce n'était **pas** les mipmaps : les textures de véhicule (peau et `texture =` des modèles au shader `vehicle…`) sont
chargées avec les drapeaux 256 (+ 4 si compression), sans le drapeau 64 des mipmaps (`BaseVehicle.LoadVehicleTexture`
@0-24, `ModelManager.loadModelInternal` @54-97) : filtre bilinéaire sans mipmaps (`TextureID.generateHwId` @66-264) ;
et au zoom 1 à 1,5 la texture est agrandie (tracteur 0,57 à 0,85 texel par pixel), pas réduite.

**Correction (0.4.0)** : les FBX des roues et des essieux ont **deux couches d'uv identiques**
(`convoi_commun.export_fbx(..., uv_sets=2)`), la 2e tombe à l'attribut 3. 121 des 146 FBX de véhicules vanilla ont aussi
deux couches. `dev/check_vehicles.py` (règle 8) refuse un modèle `vehiclewheel` en FBX à une seule couche. Les rendus
Blender ne pouvaient pas le voir (ils lisent la 1re couche) ; un rendu « comme le jeu » lit la 2e.

**Taille réelle des textures en jeu** : l'option `maxVehicleTextureSize` (512 par défaut, `Core.<init>` @1245-1256,
`getMaxTextureSizeFromOption`) limite les textures de véhicule ; plus grande, le jeu prend la moyenne 2 × 2 suivante
(`TextureID.limitMaxSize` @31-105, `ImageData.generateMipMaps`). Le tracteur (512 × 512) reste entier ; **la remorque
(1 024 × 512) est vue en 512 × 256**, environ 30 texels par case. Règle des petites pièces sombres de la caisse (la petite
roue de support paraissait beige : boue de la peinture, rouille `Veh_Rust` du shader, texture réduite) : en tête de
`dev/blender/convoi_remorque.py`.

### Textures attendues par le shader `vehicle` (une seule couche d'uv)

| Texture | Contenu |
|---|---|
| Peinture (`skin`) | RVB opaque (alpha 255 : pas de couleur au hasard ; alpha < 255 = zone repeinte de la couleur du véhicule). Tracteur 512 × 512 ; remorque 1 024 × 512 avec la moitié B (ou une seule texture si Blender cuit la moitié B dans l'atlas). Style du jeu : `references/style-pz.md` du skill. |
| `textureMask` | mêmes uv ; noir partout, sauf les zones : phare gauche (192, 0, 0), phare droit (64, 0, 0), feu arrière gauche (0, 64, 0), feu arrière droit (0, 192, 0), feu stop gauche (127, 192, 0), feu stop droit (127, 64, 0) ; tracteur aussi : porte avant gauche (255, 0, 255), porte avant droite (0, 255, 255), vitre gauche (127, 0, 127), vitre droite (0, 127, 127), pare-brise (0, 127, 0), capot (255, 0, 127) : la pièce démontée devient grise, les vitres ont un reflet. Couleurs exactes à 0,01 près (`vehicle.frag`), faites. |
| `textureLights` | RVBA, transparent sauf les feux, avec leur couleur allumée (phares blanc chaud, feux rouges) |
| Rouille, dégâts, sang | aujourd'hui ceux du jeu (`Veh_Rust`, `Veh_Damage1/2`, `Veh_Blood_Mask/Hvy`), posés au hasard sur nos uv ⏳ ; mieux : une rouille à nous (RVBA, alpha = où la rouille va : bas de caisse, arêtes, boulons) |
| Ombre | celle du jeu (`vehicleShadow.png`, étirée par `shadowExtents`) ; une `textureShadow` à nous est possible |

### Export

- FBX, un fichier par modèle : `KV_ArmyTractor`, `KV_ArmyTractorWheel`, `KV_ArmyTractorAxle`, `KV_ArmyLowboyTrailer`,
  `KV_ArmyLowboyTrailerWheel`, `KV_ArmyLowboyTrailerAxle` (noms de `KV_Convoy.txt`) ; réglages et preuves :
  [Calibrage de l'export FBX](#calibrage-de-lexport-fbx).
- ⏳ Sens gauche/droite et échelle : à voir en jeu, avec les détails d'un seul côté (échappement, pochoirs).

## La cage du plateau arrière (0.2.1)

*Retirée en 0.6.0, avec les chapeaux, à la demande du joueur (« elle ne sert à rien ») : 9 caisses de l'armée
prennent sa place sur le plateau. `dev/blender/convoi_cage.py` reste pour l'historique.*

Feuille de route V2 de l'histoire, étape 2 : sur le plateau arrière de la remorque, une petite cage de transport, porte
ouverte, et trois petits chapeaux. **Aucun texte, aucun pochoir.** Design choisi par le joueur le 02/12/2026 parmi
trois maquettes Blender (chenil de l'armée, caisse à claire-voie, cage à barreaux) : **la cage à barreaux, peinte en
vert olive de l'armée**, la porte rabattue vers le bas comme une rampe, les trois chapeaux **rangés en rang sur la
porte, du plus grand au plus petit**.

- **Modèle** (`dev/blender/convoi_cage.py`, appelé par `convoi_remorque.build_body()`, modèles léger et détaillé) :
  bac à rebord sur deux patins, quatre montants carrés, traverses du haut, 24 barreaux (prismes à 3 faces de 0,021 case)
  sur les côtés, le fond et le dessus ; porte à barreaux rabattue (charnière au bord du bac, côté gauche +X, le même que
  les bobines de la moitié B) ; détaillé seulement : trous d'écoulement, soudures, axe de charnière, loquet tiré.
- **Pourquoi des barreaux en vraie géométrie** : le shader des véhicules n'a pas de transparence (`vehicle.frag` l. 167 :
  l'alpha de la texture marque la zone repeinte à la couleur du véhicule ; l. 203 : l'alpha du fragment vient de
  `TexturePainColor`). Le piège-cage vanilla (`WorldItems/TrapCage.fbx`, 224 triangles, texture 64 × 128 sans alpha)
  fait de même.
- **Les chapeaux** (toujours dans `convoi_cage.py`) : un feutre brun foncé (bord 0,23 × 0,20 case, couronne pincée, pli
  dessus, ruban et nœud), un chapeau mou beige (0,19 × 0,17, dessus arrondi, bord tombant), un petit chapeau de dame
  brique (0,16 × 0,15, bord relevé, fleur de tissu ; plume dans la cuisson). Pour comparer : le feutre vanilla d'adulte
  (`Static/Clothes/M_Fedora.x`, étude seulement) fait 0,40 × 0,31 × 0,19 à l'échelle d'un personnage de 1,78. Formes
  ordinaires des années 50 : pas de cône, pas de casque à bulle, pas de chapeau de clown, de melon ni de haut-de-forme.
- **Coût** : 430 triangles (cage 302, chapeaux 40 + 40 + 48) ; la remorque passe de 2 452 à **2 882** triangles avec
  ses roues ; même texture 1 024 × 512, densité 61,7 px par case (68 avant).
- **Couleurs** (`convoi_commun.CATS`) : `od_peint` vert olive passé (90, 95, 68), peinte (usure des arêtes, éclats,
  rouille en bas) ; feutres (74, 62, 50), (140, 124, 100), (132, 102, 88) ; rubans, fleur, plume, doublure ; trous
  sombres. Saturation de base ≤ 33 %.
- **Multijoueur** : rien de nouveau. La cage est dans le modèle du véhicule, chargé par chaque joueur depuis les
  fichiers du mod ; pas de paquet, pas de ModData, rien à synchroniser. Les chapeaux sont du décor (on ne peut pas les
  prendre).
- **Ce qu'on voit** : la caméra du jeu ne tourne pas, et le convoi peut être posé dans les 4 sens. Vue de
  l'arrière-gauche (convoi vers l'ouest), la cage et les chapeaux sont devant ; vue de l'avant-gauche (convoi vers le
  sud, comme `docs/images/rendu_convoi.png`), la moitié B en cache le bas ; vue de l'avant-droite, presque tout est
  caché. Les barreaux laissent voir les chapeaux à travers la cage. Le mode « props » (mondes de la 0.1.0, camion
  statique) n'a pas de cage.

## Limites et essais en jeu (⏳)

*Liste de la 0.2.0 à la 0.5.11. Les essais de la 0.6.0 : [La refonte de la 0.6.0](#la-refonte-de-la-060).*

- (Écrit pour la 0.2.0 ; le convoi roule en jeu depuis la 0.4.0.) Les valeurs de conduite (masse 1 800 + 1 400, force du moteur 9 000,
  freins 160, suspensions) sont des premières valeurs.
- ✅ 0.5.3 : dans les virages serrés, le tracteur reste à plat (8 et 45-50 km/h) ; la remorque se décroche vers 85-90°
  d'angle, ou en marche arrière rapide : règle du jeu, un message prévient avant
  ([détail](#la-remorque-qui-se-décroche-toute-seule-053)).
- ⏳ Sens gauche/droite du modèle FBX (échappement et pochoirs à gauche) et échelle (à côté d'un pick-up) ; hauteur des roues ; collisions entre le col de cygne et le tracteur dans les
  virages serrés (le lacet de l'attelage est limité à ±90°) ; la moitié B, large de 3,3 cases, contre les arbres et
  les poteaux.
- ⏳ L'attelage automatique juste après la pose (saut si les deux points ne sont pas exactement l'un sur l'autre) ;
  repli prévu : dételés, alignés.
- ✅ 0.6.0 : les calques de rouille, de bosses et de sang du jeu sur une 2e couche d'uv, et les zones du masque
  (voir [Rouille, bosses et sang](#rouille-bosses-et-sang-chantier-p2-16122026)) ; bosses à la teinte de la peinture.
- Un pick-up pourrait atteler la remorque par son attache arrière (les deux s'appellent `trailer`) si on aligne les
  deux attaches à moins d'1 case (depuis la 0.5.0, l'attache de la remorque est à 0,40 au-dessus de son origine, à
  peu près la hauteur de l'attache d'un pick-up) : sans gravité.
- Un monde commencé en 0.1.0 garde le camion statique (voulu).
- ⏳ 0.2.1, la cage : posée sur le plateau arrière sans clignotement contre la tôle ; porte et chapeaux du même côté
  que les bobines de la moitié B (cela vérifie aussi le sens gauche/droite du FBX) ; chapeaux visibles aux zooms 1 et
  2 ; barreaux qui ne scintillent pas trop ; vue dans les 4 sens du convoi ; elle suit la remorque en conduite ; une
  tache des calques de sang ou de rouille du jeu sur un chapeau ; deux joueurs voient la même chose.

## La refonte de la 0.6.0

*Publiée sur GitHub le 16/12/2026 (commencée le 14/12/2026).* Demande du joueur : un camion et une remorque qui
ressemblent au vrai porte-char de l'armée américaine. Le travail a été fait par une équipe (designer, mécanicien,
modélisateur 3D, routier), d'après des photos et les cotes publiques des deux véhicules ; aucun modèle d'un jeu ou d'un
mod n'est repris. Mesures et plan de départ : [het.md](het.md).

**Ce qui a été choisi par le joueur** : le M1070 version B (« En mission ») ; la M1000 version B ; la moitié B posée
**en long** ; le chargement A (9 caisses de l'armée en gradins, et un vrai coffre) ; les **trois peintures** gardées
(camouflage OTAN, vert armée, sable) ; la cage, les chapeaux et la roue de secours du col de cygne retirés.

**Les modèles.** `dev/blender/m1070.py` (tracteur, 9,185 m, essieux à z 3,11 / −0,83 / −2,355 / −3,88, voie 2,08) et
`m1000.py` (col de 1,22 m de large, plateau sur 5 lignes de roues). Sellette et pivot gardent 9 cases entre les deux
origines (`S.CONVOY.gap`). `convoi_chargement.py` pose les caisses ; `convoi_livrees.py` cuit les passes une fois puis
peint trois fois. Atlas carrés de 1024 pour le tracteur et pour la remorque, la moitié B dans un coin de celui de la
remorque.

**Les essieux qui tournent.** Le jeu ne fait tourner que 4 roues physiques par véhicule. Le troisième essieu du
tracteur (`KV_MidAxle`) et la cinquième ligne de la remorque (`KV_LastAxle`) sont des **pièces animées**, comme les
portières des voitures du jeu : un modèle à squelette et des animations `Roll1` à `Roll14` (marche avant) et `Back1` à
`Back8` (marche arrière). `KV_ConvoyAxle.lua` choisit le palier d'après la vitesse, dans chaque jeu (le jeu ne
transmet pas les animations des pièces). Trois conditions, toutes trouvées au banc le 14/12/2026, sans lesquelles
l'essieu reste invisible ou fait planter la pose :
- un objet installé sur la pièce (`KnoxVisitor.ConvoyAxle`, posé par le serveur : `KV_ConvoyAxlePart.lua`) ;
- le modèle au shader `vehicle` (au shader `vehiclewheel`, un modèle à squelette n'est pas dessiné) ;
- `specificItem = false` sur la pièce (sinon le jeu cherche « KnoxVisitor.ConvoyAxle2 », d'après le `mechanicType`).

Règle 11 de `dev/check_vehicles.py`, banc `dev/test_axle.lua`.

**La cabine qui s'ouvre** (chantier P1, version C « En mission » choisie par le joueur le 15/12/2026, parmi A
« Sobre », B « Équipé » et C, montrées côte à côte). Les deux portes avant sont des pièces animées, comme les
portières des voitures du jeu (`vehicle_car_modern_martin.txt` : un modèle par porte, `static = false`, shader
`vehicle`, sans ligne de texture : la porte prend la peinture du véhicule ; animations `Close`, `Open` à l'envers,
`Closed` et `Opened` figées). `convoi.py` sort les portes de la caisse après la cuisson (mêmes uv, mêmes zones du
masque : une vitre démontée se voit sur la porte) et écrit deux FBX à squelette, un os à la charnière avant, une
action de fermeture de 15 images. L'objet des pièces (`Base.FrontCarDoor2`) vient du gabarit `Door` du jeu, comme
pour ses voitures. `m1070.py` creuse le trou de porte, son encadrement (la porte fermée le recouvre de 2 cm : ni trou
ni jour) et l'intérieur. Coût : 643 triangles de plus (3 363 en tout), peinture de 55,3 à 46,8 pixels par case.

**Atteler et dételer.** Le menu du jeu ne marchait pas avec un véhicule si long : « Impossible de se frayer un chemin
vers la remorque ». `KV_ConvoyHitch.lua` envoie le personnage à pied à côté de la sellette, sur une case libre, depuis
le tracteur comme depuis la remorque. Le jeu refuse de dételer si le personnage est à plus de 4 de l'attache, mais il
mesure à sa façon : `DistTo(x, y)` appelé depuis Lua compte les écarts en x et en y aux cases entières, additionnés.
Une place à 2,34 cases en vrai valait 4,30 pour le jeu : le dételage échouait sans un mot (vu en partie hébergée).
Les places sont maintenant choisies avec la mesure du jeu, à 3,7 au plus.

**Les virages et la marche arrière** (`KV_ConvoyWarn.lua`) : message dès 50° d'angle entre le tracteur et la remorque ;
au-delà de 75° en avançant (60° en reculant), si l'angle grandit encore, les freins se serrent. La marche arrière est
tenue à 10 km/h par le script du tracteur : `maxSpeedReverse = 15`, une clé que le jeu lit (`VehicleScript`,
`CarController`) et qu'aucun véhicule du jeu n'emploie, dans une autre unité que `maxSpeed` (au volant : 7,5 donne
5,0 km/h, 15 donne 10,0 km/h, sans écart). Un premier limiteur en Lua serrait les freins (`setForceBrake`) au-delà de
10 km/h : il marchait avec la sonde du banc, qui poussait le convoi, mais pas au volant. Touche de recul tenue, le
convoi est monté à 26,8 km/h (essai du joueur, 15/12/2026) : retiré.

**La sortie du site** (`KV_SitePlan.lua`, étape « sortie du convoi ») : à la construction, le serveur dégage un couloir
de 5 cases et le coin intérieur du virage (arbres et végétation), et enlève les épaves du jeu (véhicules brûlés ou
écrasés) qui s'y trouvent. Un véhicule intact, peut-être celui d'un joueur, est laissé ; une ligne dans le journal du
serveur le signale. Le barrage est posé du côté extérieur du virage (`KV_SiteRoadblock.lua`). Places du convoi
décalées à A (2 cases au nord : la queue balayait la voiture de police) et à C (5 cases à l'ouest : un poteau de la
carte).

**Le coffre de la remorque.** Le serveur le remplit à la pose : un générateur (0 à 3 d'essence sur 10), deux boîtes de
munitions .308 (une boîte de cartouches dans chacune) et une mallette militaire (clé à molette et tournevis). Le coffre
part avec le paquet complet de la remorque neuve : l'envoyer objet par objet, dans la même image que la création de la
remorque, arrivait chez les joueurs avant la remorque (« sendItemsToContainer: invalid vehicle id », une fois par
objet).

**Bancs hors jeu** (après toutes les corrections du 14/12/2026) : `test_axle` 13 cas (39 mutations sur 39 tuées),
`test_convoi` 13 (21 mutations sur 21, 15/12/2026), `test_hitch` 10 (19 sur 19), `test_site` 55 (avec le convoi d'avant la 0.6.0 : coffre et tracteur,
43 mutations sur 43 tuées), `check_vehicles.py` sans erreur, lint de pz-modkit sans erreur ni avertissement, limites
de Kahlua : pire fichier à 128 locales.

**Essais en jeu du 14/12/2026** (banc multijoueur local de pz-modkit, sans zombies). La conduite passe par une sonde
(régulateur de vitesse ; poussée pour la marche arrière). La conduite au volant par le joueur est plus bas.

- ✅ **Serveur dédié** (deux joueurs, monde gardé) :
  - un convoi posé avant le redémarrage reçoit les objets de ses essieux, sur le serveur et dans les deux jeux ;
  - à 10 km/h, les deux essieux animés tournent dans le jeu qui conduit et dans celui qui regarde ; en marche arrière, ils
    tournent à l'envers et le limiteur (retiré depuis) se déclenche à −10,1 km/h ;
  - coffre identique sur le serveur et dans les deux jeux (4 objets, mêmes numéros) ; même peinture partout ;
  - dételée, la remorque reste presque à plat (1,7° d'écart) ; réattelée ;
  - sortie du site I : 1 489 cases construites, 0 arbre, 0 objet qui arrête ; 861 cases balayées par le convoi,
    0 obstacle, 0 véhicule ;
  - site déplacé à A avec deux épaves et une voiture intacte posées sur le passage : les deux épaves enlevées (une
    ligne de journal chacune), la voiture laissée ; nouveau convoi posé (peinture sable), attelé, coffre plein ; 568
    cases de sortie et 519 balayées, 0 obstacle ;
  - aucune erreur.
- ✅ **Partie hébergée** (site G) : peinture, objets des essieux et coffre identiques dans le jeu de l'hôte et dans le jeu
  invité, aucun « invalid vehicle id » ; les quatre essieux visibles en roulant ; limiteur (retiré depuis) à −10,3 km/h ; le dételage échouait
  (4,30 pour le jeu) puis a marché après la correction (3,65) ; réattelée ; sortie : 729 cases construites, 588
  balayées, 0 obstacle ; aucune erreur.
- ✅ **Solo** (site G) : coffre de 4 objets, quatre essieux visibles en roulant, limiteur (retiré depuis) à −10,6 km/h, dételage (3,37)
  et réattelage ; aucune erreur.

**Au volant, par le joueur (15/12/2026)**, en solo sur le banc : Dixie Highway (31W), longue ligne droite au sud de
Muldraugh, trois convois posés cap au sud (un par peinture), sans zombies, personnage en Électricité 1 et
Mécanique 2. Une sonde lit la vitesse au volant et affiche les temps au-dessus du personnage.

- ✅ démarrage aux fils ; accélération attelée : environ 10 s de 0 à 50 km/h (prévu 10 à 13 ; pick-up du jeu 9,4),
  5,0 à 5,5 s de 0 à 30 ; pointe de 67 à 69 km/h, au régime maximum (4 500 tr/min) : le `maxSpeed = 50` du script
  n'est pas des km/h ;
- ❌ puis ✅ marche arrière attelée : 26,8 km/h avec le limiteur en Lua ; −5,0 km/h avec `maxSpeedReverse = 7.5` ;
  −10,0 à −10,2 km/h pendant 20 s avec 15 ;
- ✅ virage serré : message à 50°, freins serrés de 65 à 81°, jamais dételée ; dételage et rattelage par le menu ;
- ✅ aucune erreur du mod ;
- ✅ le tracteur seul en marche arrière : −10,0 à −10,25 km/h pendant 15 s (même limite) ;
- trop vite pour un convoi annoncé à 50 km/h : `maxSpeed` bridé ensuite à 32 (choix du joueur).

**Vitesse bridée, au régulateur (15/12/2026 au soir)**, mesurée seul sur le banc à la demande du joueur, dans les
trois modes : une sonde met le régulateur du jeu à 100 km/h (la commande `setRegulatorSpeed` du jeu), une autre relève
vitesse et position deux fois par seconde ; la vitesse vraie est la distance parcourue sur le temps.

| `maxSpeed` 32 | Solo | Serveur dédié | Partie hébergée |
|---|---|---|---|
| Convoi attelé, pointe | 52,0 km/h | 41,5 km/h | 41,4 km/h |
| Convoi attelé, 0 à 30 / 0 à 50 km/h | 4,9 s / 16,4 s | 5,1 s / jamais | — |
| Tracteur seul, pointe | 52,0 km/h | 41,5 km/h | — |
| Tracteur seul, 0 à 30 / 0 à 50 km/h | 3,4 s / 11,1 s | 3,5 s / jamais | — |

- la pointe vaut `maxSpeed` + 20 km/h en solo (32 → 52,0 ; 36 → 56,0 ; 50 → 69 à 70) ; le jeu borne aussi le
  régulateur à `maxSpeed` + 20 (`ISVehicleRegulator.lua`) ;
- sur un serveur, l'option `SpeedLimit` (70 par défaut) ralentit tous les véhicules : témoin du jeu, la fourgonnette
  `Base.PickUpVan` (`maxSpeed` 60) fait 79,9 km/h en solo et 55,3 sur le serveur dédié ; avec `SpeedLimit` à 120, le
  convoi fait 52,0 km/h sur le serveur dédié, comme en solo. Ce n'est pas le mod ;
- la marche arrière ne se commande pas depuis le Lua (le régulateur ignore une vitesse négative) : pas remesurée
  avec 32 ; `maxSpeedReverse` n'en dépend pas (−10 km/h au volant avec 36 comme avec 50) ;
- ✅ aucune erreur du mod, dans les trois modes.

### Rouille, bosses et sang (chantier P2, 16/12/2026)

Choix du joueur (16/12/2026) : finition B « En service », bosses à la teinte de la peinture, rouille de pose gardée à
5–15 %. Les deux caisses passent au shader `vehicle_norandom_multiuv` ; portes et essieux animés (modèles à squelette)
restent au shader `vehicle`, faute de vertex shader multiuv à squelette dans le jeu.

- **2e couche d'uv** (`dev/blender/convoi_uv_degats.py`, appelée par `convoi.py`) : le shader lit peinture, masque et
  feux sur la couche 0 (l'atlas) et `Veh_Rust`, `Veh_Damage1/2`, `Veh_Blood_Mask/Hvy` sur la couche 1. Ces planches du
  jeu ne sont pas du bruit : chaque zone sert à une partie des voitures (flancs, capot, toit, calandre, coffre,
  pare-chocs, pare-brise, vitres ; une zone vide). Zones mesurées sur la couche 1 de quatre véhicules du jeu. Chaque
  panneau du convoi va dans sa zone ; la moitié B de la soucoupe, le chargement, le dessous, les pneus et l'intérieur
  vont dans la zone vide. Densité 0,17 uv par case (voitures du jeu : 0,18 à 0,20) : à 0,08, le sang paraissait en
  grands aplats rouge vif au banc (le shader assombrit les bords des taches : plus elles sont grandes, plus on voit
  leur cœur). Les longues faces d'une pièce (longerons, tablier) sont écrasées dans leur longueur.
- **Zones du masque** (`convoi_uv_degats.masque`) : le jeu ne met le sang et les bosses que sur les zones colorées du
  masque ; le noir (« Roof ») n'en reçoit jamais. Au premier essai, seul le capot avait du sang et des bosses. Mesuré
  sur deux pick-ups du jeu (sang d'un seul côté, une seule pièce abîmée, banc dédié 42.23.0) :

  | Ce qui arrive | Zones touchées |
  |---|---|
  | sang « Left » / « Right » | portes et ailes (Guard) de ce côté |
  | sang « Front » | capot, calandre, pare-chocs avant, pare-brise |
  | sang « Rear » | arrière, pare-chocs arrière, lunette |
  | capot (`EngineDoor`) abîmé | bosses sur le capot et les ailes avant (Guard ?H) |
  | une porte abîmée | bosses sur cette porte seule |
  | pièce démontée | toute sa zone en gris foncé (capot : la calandre du pick-up aussi) |

  Règles du convoi : flancs devant le bas du pare-brise (tracteur) ou la charnière du col (remorque) → ailes avant
  (Guard LH / RH), derrière → ailes arrière (Guard LT / RT) ; dessus du capot et calandre du nez → capot (sur le vrai
  M1070, nez et ailes basculent ensemble) ; faces avant derrière le nez → aile arrière de leur côté ; pare-chocs avant
  → « Head » (1, 0, 0), comme le pick-up ; arrière → coffre (« Boot » : sans pièce `TrunkDoor`, jamais gris) ; dessus,
  dessous, vitres, zone vide : noir. Côté gauche contrôlé sur `door_L`.
- **Finitions** (`dev/blender/convoi_finitions.py`, `convoi.py --finition=A|B|C`) : rivets, joints de tôle, pochoirs
  inventés (« 07 », « USA », « U.S. ARMY », « X-9 », « HQ 7 », « NO STEP ») au lieu du « 3-69 » d'avant, qui reprenait
  une vraie désignation de bataillon ; B ajoute poussière, crasse dans les creux, arêtes usées, éclats d'apprêt.
  `dev/blender/rendus_p2.py` imite le shader dans Blender (toutes les zones allumées : plus de sang qu'en jeu).
- **Contrôle** : règle 12 de `dev/check_vehicles.py` (un modèle `*multiuv*` sans 2e couche d'uv = erreur).

Essai au banc (16/12/2026, deux convois OTAN et sable, pick-ups et taxi du jeu en témoins) :

- ✅ dédié (bob, alice), hébergé (hôte, alice), solo : peinture B lisible à 512 px (« 07 », « U.S. ARMY »,
  « OVERSIZE LOAD », rivets) ; rouille à 60 % sur les bas de caisse, le réservoir et les pare-chocs, rien sur la
  moitié B ni le chargement ; pièces à 10 % : bosses sur le capot, les ailes avant, la calandre, le pare-chocs et les
  portes, pare-brise fissuré ; sang d'un côté sur ce côté, à l'avant sur le capot, la calandre et le pare-chocs ;
  à 60 % d'état, pas de bosses ; deux joueurs voient le même sang aux mêmes places ;
- ✅ capot démonté : seul le nez devient gris ; phares démontés : le pare-chocs reste peint ; la remorque, sans
  capot ni coffre à démonter, ne grise jamais ;
- ✅ aucune erreur du mod (deux `Player.isConsistent` du banc en dédié).

### Moyeux sombres et rampes V2 (16/12/2026)

Choix du joueur dans le brainstorm du convoi (16/12/2026) : pour la 0.6.0, « moyeux nus + forme des rampes corrigée +
README », roue démontée « moyeux sombres », rampes « V2, plaque ajourée ». Les rampes animées, la roue de secours, la
cheminée et le coffre de 200 viennent après (0.6.1).

- **Pourquoi des moyeux** : un véhicule du jeu a 4 roues physiques au plus. Sauf à l'avant du tracteur, où chaque roue
  est dessinée seule (elle braque), une roue physique dessine toute une ligne de roues (la méthode des quatre roues en
  alternance, et un essieu animé pour la ligne qui reste). Un pneu ôté fait disparaître sa ligne entière : il restait
  un vide sous la caisse. `m1070.moyeux` et `m1000.moyeux` ajoutent à la caisse des tambours, tubes et ponts, cachés
  dans les pneus tant qu'ils sont là. Rien aux essieux animés : leur objet est posé par le serveur, ils sont toujours
  dessinés.
- **Toujours dans la roue** : `convoi.controle_moyeux` pose le modèle léger de chaque roue à sa place et vérifie que
  chaque sommet d'un moyeu est dans un morceau de sa roue (pneu, tube ou pont), roues avant braquées de −0,9 à
  +0,9 rad (`steeringClampMax`), toutes les roues aussi 2 et 5 cm plus haut ou plus bas. Marge mesurée : 3,5 cm au
  tracteur et 3,0 cm à la remorque, à la hauteur prévue ; 0,5 cm au pont de l'essieu 2 décalé de 5 cm.
- **Sombres et propres** : catégorie `tambour`, rangée dans la zone calme de la 2e couche d'uv et en noir dans le
  masque : le jeu n'y met ni sang, ni bosses, ni rouille. À la première construction, la poussière de la finition B les
  rendait beige clair (92, 90, 71), comme des pièces posées : `assombrir_tambours` garde la teinte cuite à l'ombre, avec
  l'occlusion et un liseré d'arête, sans poussière ni boue : (48, 53, 40), contre (66, 64, 50) pour la caisse.
- **Rampes V2** (`m1000._rampe`) : plaque de 0,46 × 2,30 × 0,07 entre deux longerons effilés, 7 fentes cuites dans la
  texture, ressort d'assistance derrière le longeron extérieur ; penchées de 7° vers l'avant (`RAMP_TILT = -7`).
  `ramp_M` n'était pas une vraie rotation (signe du terme en z de y) : les anciennes rampes étaient un peu cisaillées.
  Plus de fanion ni de planche sur la rampe : les planches rayées sont fixes aux coins du tablier. Les faces des
  rampes portent l'attribut `kv_rampe` (1 à gauche, 2 à droite), et `charniere_rampes()` donne leur axe (y 1,10,
  z −7,98) : elles sont prêtes à devenir des pièces animées.
- **Boîte physique** (`KV_Convoy.txt`) : mesurée par `controle_rampes` sur le modèle du jeu, rampes relevées : y 1,08 à
  3,40, z −8,21 à −7,64 (`offset = 0.0 2.24 -7.925`, `extents = 3.05 2.32 0.57`). L'arrière de la remorque est
  maintenant à z −8,20 : la boîte du châssis (jusqu'à −8,62) laisse 41 cm de vide derrière les rampes ; la raccourcir
  déplacerait `centerOfMassOffset`, donc la tenue de route : laissé tel quel.
- **Construction** : le cache des passes porte une signature (nombre de triangles, somme des uv de la caisse) ; un cache
  cuit pour une autre géométrie est refusé. `rendus_p2.py` : les rendus « comme le jeu » n'avaient pas de roues (la
  copie gardait `hide_render`) ; options `--sans=véhicule:Roue` et `--braquage`.
- **Chiffres** : tracteur 3 583 triangles (+220 pour les moyeux), remorque 3 642 (+224 pour les moyeux, −88 à
  l'arrière) ; peinture du tracteur à 45,3 pixels par case (46,8 avant).

Essai au banc (16/12/2026, deux convois OTAN et sable) :

- ✅ dédié (bob, alice), hébergé (hôte, alice), solo : trois pneus ôtés comme le fait le jeu (`setInventoryItem(nil)`,
  `uninstall.complete`, `transmitPartItem`) : même état partout ; moyeux sombres vus par chaque joueur, rien ne flotte
  ni ne dépasse, propres sur un convoi couvert de sang (hébergé) ;
- ✅ affaissement : un véhicule garé a sa physique endormie (`getUpVector` reste (0, 1, 0), pneus ôtés ou non ; une
  poussée moteur coupé ne le bouge pas). Moteur démarré et régulateur : le tracteur penche de 3,8° et la remorque de
  1,4° ; le tracteur repose sur le moyeu avant, qui n'entre pas dans la route ;
- ✅ rampes : aucun scintillement entre la plaque et la charnière ni sur les planches rayées (deux captures à quelques
  secondes d'écart, de face et de dos) ;
- ✅ aucune erreur du mod.

### Ce que la 0.6.1 ajoute au convoi (rampes, coffre, générateur, équipement du tracteur, treuil, capot)

Version 0.6.1 (GitHub, 17/12/2026 ; sur le Workshop avec la 0.7.0 le 20/12/2026).

Choix du joueur (16/12/2026) : mouvement **B** (gauche puis droite, 1,5 s chacune ; relevées dans l'ordre inverse),
menu « Abaisser les rampes » / « Relever les rampes », icône de porte du jeu (`media/ui/vehicles/vehicle_exit.png`),
sons **C**, coffre au pied des rampes, capacité 200 (sur le flanc gauche de la 0.6.1 à la 0.6.3, puis au pied des
rampes depuis la 0.6.4 : voir « Le coffre » plus bas). Un convoi neuf arrive rampe gauche baissée ; un convoi déjà posé
garde ses deux rampes relevées.

**Les pièces.** `KV_RampLeft` et `KV_RampRight` (`KV_Convoy.txt`) sont des pièces de carrosserie sans objet à
démonter ; chacune a son modèle (`KV_ArmyLowboyTrailerRampLeft.fbx`, `…RampRight.fbx`, fabriqués par
`dev/blender/rampes_anim.py`) et une animation de 45 images à 30 i/s (`rate = 1.0`) : 1,5 s. Charnières
(`R.HINGE`) en x ±1,21, y 1,10, z −7,98 ; bout de la rampe baissée au sol en z −10,03. Les rampes ne font plus partie
du modèle de la remorque.

**Qui décide.** L'état est dans le ModData de la remorque (`KV_rampL`, `KV_rampR` : vrai = baissée), écrit par le
serveur seul (`server/KnoxVisitor/KV_ConvoyRampsServer.lua`). Une demande d'un joueur (`convoyRamps`, `{ vehicle,
lower }`) est refusée, dans cet ordre, si le convoi roule (« Arrêtez d'abord le convoi. »), si le joueur est à plus de
2 cases du pied des rampes (« Approchez-vous de l'arrière de la remorque. ») ou si une rampe bouge encore (« Les
rampes bougent encore. »). Le serveur estime lui-même la vitesse du convoi à partir de ses positions : dans le jeu
d'un autre joueur, `getCurrentSpeedKmHour()` d'un véhicule conduit par quelqu'un d'autre lit 0. Au banc, il lit 3,2 à
4,4 km/h pour 4 réels et 9,5 à 10,9 pour 10. Un convoi reste « en marche » environ 1,3 s après l'arrêt.

**Ce que fait chaque jeu** (`client/KnoxVisitor/KV_ConvoyRampsClient.lua`) :

- menu radial à 5 cases au plus du pied des rampes (`R.near`), jamais depuis un siège ; une demande faite convoi en
  marche est refusée tout de suite, avec son texte ;
- touche V au pied des rampes baissées (0.6.4) : le jeu n'y trouve aucun véhicule (`getUseableVehicle` et
  `getNearVehicle` rendent nil, banc du 18/12/2026 : le menu restait vide, les rampes baissées dépassent la forme de
  la remorque). `RC.installPick` enveloppe `ISVehicleMenu.getVehicleToInteractWith` : le véhicule du jeu d'abord ;
  s'il n'y en a aucun, la remorque dont le joueur, à pied, est dans la zone du coffre ou à 2,5 cases au plus du pied
  des rampes (`RC.trailerBehind`) ;
- marche jusqu'à la zone `KV_RampFoot` (le pied des rampes), puis l'action (1,5 s par rampe qui bouge) ; chemin
  impossible : le texte du jeu (« Impossible de se frayer un chemin vers la remorque. ») ; action arrêtée en route
  (convoi qui démarre pendant que le personnage se tourne, joueur trop loin) : sa raison, une fois ;
- à la fin d'un abaissement, la fenêtre du butin s'ouvre sur le coffre (`RC.showTrunk`, comme
  `ISOpenVehicleDoor:selectContainerInLootWindow` pour le coffre d'une voiture), sans texte ; dans la zone du
  coffre, rampes relevées : « Le chargement est fermé : abaissez une rampe, à l'arrière. », une fois par entrée dans
  la zone (`RC.cargoCheck`), sauf pour le joueur qui vient manœuvrer les rampes (action des rampes en cours ou en
  file, `RC.handlingRamps`) ;
- animation et sons à partir de l'état reçu : chaque jeu joue le mouvement une fois, un jeu qui arrive ensuite
  voit la pose finale, sans son. Sons joués par `playSoundImpl(nom, false, nil)` depuis la 0.7.4 : `playSound` les envoyait en
  plus aux autres joueurs, qui les entendaient en double ;
- sons : `TableLegChainDetach` et `MetalGateOpen` à la charnière, puis `MetalBarDrop` au bout de la rampe ; pour
  relever, `MetalGateClose` puis `TableLegChainAttach` ;
- le serveur fait un bruit de 8 cases à chaque rampe posée au sol ;
- conducteur : « Rampes baissées : relevez-les avant de rouler. » à partir de 1 km/h, puis « Les rampes raclent la
  route ! » à partir de 3 km/h, au moins 2 s plus tard ;
- raclement : `GarageDoorOpen` toutes les 2,5 s dans chaque jeu proche ; le serveur fait un bruit de 10 cases chaque
  seconde.

**Le coffre.** Depuis la 0.6.4 (choix du joueur du 18/12/2026 : « le coffre devrait être au niveau des rampes »), la
zone `TruckBed` (le coffre `TrailerTrunk`) est à l'arrière : x −1,80 à 1,80, z −10,70 à −7,90, soit le pied des
rampes (zone `KV_RampFoot`) et le bout du plateau, les deux rampes dedans, aucune roue. Des 0.6.1 à 0.6.3 elle était
sur le flanc gauche, à hauteur de la soucoupe (x 1,60 à 2,30, z −2,10 à 0,50) : au banc du 18/12/2026, le joueur ne
l'y trouvait pas. On n'y a accès que si une rampe est baissée (`canAccessContainer`). Quatre règles du jeu ont
demandé du code :

- **Portée d'un transfert en multijoueur** : le jeu refuse tout transfert d'objet d'un conteneur de véhicule quand
  le joueur est à plus de 5 cases du centre du véhicule (sa position, l'origine du modèle, z 0 ici). Mesuré au banc
  le 17/12/2026 sur la remorque : 4,55 et 4,87 cases acceptés, 5,21, 5,57 et 6,3 refusés, chez le joueur
  (`isItemTransactionConsistent`, appelé par `ISInventoryTransferAction:isValid`) comme sur le serveur. La classe
  `zombie.core.TransactionManager` (méthode `isConsistent`) lit la position du véhicule parent du conteneur et
  contient la constante 5.0. Le refus est muet : l'action ne démarre pas, ou démarre sans que rien ne bouge. Le
  solo ne passe pas par là. Le pied des rampes est à 10 cases : le coffre qu'on y fouillait d'abord (choix du
  16/12) ne rendait rien en multijoueur. Les 0.6.1 à 0.6.3 l'ont donc mis sur le flanc (coin le plus loin à 3,11
  cases) ; la 0.6.4 le remet à l'arrière et fait faire le transfert par le serveur (point suivant).
- **Transfert par le serveur** (0.6.4, multijoueur seulement) : `client/KnoxVisitor/KV_ConvoyCargoClient.lua`
  enveloppe `ISInventoryTransferAction.new`. Glisser-déposer, menus de l'objet, « Tout prendre » et « Tout
  transférer » passent par là (`ISInventoryTransferUtil.newInventoryTransferAction`), sauf « Prendre » sur un objet
  lourd (générateur), qui est une action du jeu (`ISEquipHeavyItem`) : elle marche aussi (dédié, 26/12/2026). Un transfert dont un des
  deux conteneurs est le coffre d'une de nos remorques devient l'action `KV_ConvoyCargoTransfer`, dérivée de celle du
  jeu. Elle fait le geste du jeu (animation, bruit de fouille, 0,8 s par kilo, entre 0,24 et 2,4 s), sans
  transaction du jeu, puis envoie `convoyCargo` { remorque, id de l'objet, prendre ou ranger, id du sac porté ou
  rien }. `server/KnoxVisitor/KV_ConvoyCargoServer.lua` vérifie : convoi arrêté, rampe baissée, joueur à pied à 3
  cases au plus du centre de la zone, remorque pas dans l'abri d'autrui quand *SafehouseAllowLoot* est décoché
  (`R.forbidden`, 0.7.2), objet encore là, ni porté sur le corps ni favori pour ranger, place. Depuis la 0.7.2, un objet **tenu en main** se
  range : il quitte les mains d'abord (`removeFromHands`, `sendEquip`), comme dans le jeu ; avant, un générateur
  ramassé au sol, qui ne tient que dans les mains, était refusé sans un mot. Un vêtement ou un sac porté est refusé
  avec « Retirez-le d'abord. ». Une bougie ou une lanterne **allumée** entre éteinte (`CS.UNLIT`, 0.7.2), comme dans
  tout coffre du jeu. Il déplace ensuite
  l'objet lui-même (`DoRemoveItem`, `sendRemoveItemFromContainer`, `AddItem`, `sendAddItemToContainer`, comme
  `ISTransferAction:transferItem`) et répond `convoyCargoDone` { objet, accord, texte }. L'action finit à la
  réponse, ou s'arrête avec son texte ; sans réponse en 5 s, elle s'arrête sans rien déplacer. Le jeu du joueur ne
  déplace rien lui-même : pas d'objet en double si le serveur refuse ou si deux joueurs prennent le même objet (le
  second reçoit un refus muet). Le coffre ne s'échange qu'avec l'inventaire du joueur et les sacs qu'il porte, sinon
  « Le chargement s'échange seulement avec votre inventaire. ». Le solo garde le transfert du jeu.
- **Refus avant le début d'une action** : le jeu retire de la file une action que son `isValid` refuse avant son
  début, **sans appeler `stop()`**. Mesuré au banc le 18/12/2026 (sonde sur l'action, transfert vers le sol) :
  `isValid` appelé deux fois, puis plus rien. Le texte du refus, dit dans `stop()`, ne s'affichait jamais. L'action
  du coffre et celle des rampes le disent donc dans `isValid` quand elles n'ont pas commencé (`self.started`, posé
  par `start`), et dans `stop()` après. Vu ensuite en jeu, en hébergé puis en dédié : « Le chargement s'échange
  seulement avec votre inventaire. » au-dessus du joueur.

- **Capacité** : le jeu recalcule la capacité d'une pièce nommée `TrailerTrunk` à chaque changement d'état ou
  d'objet. Il lui donne l'état de la pièce, borné entre 80 et 100, quelle que soit la capacité du script, l'objet
  ou `conditionAffectsCapacity`. Mesuré au banc le 16/12/2026 : notre remorque et la remorque du jeu
  (`Base.Trailer`) donnent 100 → 100, 99 → 99, 80 → 80, 70…0 → 80, alors que le `TruckBed` d'un StepVan garde 160.
  `R.keepCapacity` remet `2 ×` cette valeur, soit 200, ou 160 pour une pièce très abîmée. Il tourne sur le serveur
  (contrôle de chaque seconde) et dans chaque jeu (boucle des essieux, `RC.tick`, environ 6 fois par seconde), et rien ne passe par le
  réseau.
- **Fenêtre du butin** : `ISInventoryPage:refreshBackpacks` ne cherche les véhicules que sur les 3 × 3 cases autour
  du joueur (`getVehicleContainer()`). Au pied des rampes, à environ 2 cases de la carrosserie, la remorque n'y
  apparaissait donc jamais. Le mod ajoute le bouton du coffre à l'étape `beforeFloor` de
  `OnRefreshInventoryWindowContainers` (avec les sacs qu'il contient) si le jeu ne l'a pas mis, et il redessine les
  fenêtres (`ISInventoryPage.dirtyUI()`) à chaque mouvement de rampe. Au bout du plateau, le jeu peut le trouver
  lui-même : pas de doublon (`RC.listed`).

**Le générateur visible.** Choix du joueur (idée 9, B1) : tant qu'un générateur (`Base.Generator*`) est dans le
coffre, son modèle se voit sur le plateau, entre les caisses et les rampes. La pièce cachée `KV_CargoGenerator`
porte l'objet `KnoxVisitor.ConvoyCargoView` (posé par init, comme les essieux) et le modèle ;
`client/KnoxVisitor/KV_ConvoyCargoView.lua` lit le coffre dans chaque jeu, depuis la boucle des essieux, et appelle
`part:setModelVisible("Default", …)` seulement quand l'état change. Rien n'est envoyé ni sauvegardé : le serveur
envoie déjà le contenu du coffre. Un générateur posé au sol depuis le coffre devient un générateur du monde
(`IsoGenerator`), comme dans le jeu. Le modèle `KV_ConvoyGenerator` de la 0.6.1 (216 triangles, `m1000.generateur`) :
réservoir rouge, cadre tubulaire noir, moteur gris, alternateur rouge, panneau de prises tourné vers les rampes ; en
0.6.7, celui du jeu refait (134 triangles, voir [plus bas](#ce-que-la-067-change-le-générateur-et-les-caisses-comme-ceux-du-jeu)) ; shader
`vehiclewheel` et mêmes couleurs dans les trois planches, comme les roues. Origine au milieu de son pied ;
`offset = 0.0 1.10 -6.90` (dessus du plateau, à mi-chemin entre le dos des caisses, z −6,15, et l'avant des rampes
relevées, z −7,65) ; `m1000.controle_generateur` vérifie qu'aucune position des rampes ne le touche (0,88 au plus
près). Les pièces de la remorque sont écartées pendant toutes les passes de cuisson (`PIECES_ECARTEES_PARTOUT` dans
`convoi.py`) : sinon les patins du générateur, à moins de 3,5 cm du plateau, y laissaient une tache sombre visible
une fois le générateur pris.

**La roue de secours et la cheminée (P3).** Choix du joueur : roue de secours démontable et cheminée, version C
pour la roue absente (support peint, plateau d'acier clair, tête rouillée). La roue est la pièce `KV_SpareTire`
(zone sur le flanc droit, centre x −1,65, z 0,55), avec le modèle statique `KV_ArmyTractorWheel` à
`offset = -1.02 0.92 0.55`, `rotate = 0.0 0.0 0.0` : notre roue est symétrique, et le jeu ne tourne pas l'offset
des pièces de droite (sinon les essieux de droite seraient décalés de 2,08). La cheminée est le modèle statique
`KV_ArmyTractorMuffler` (44 triangles, shader `vehiclewheel`, mêmes couleurs dans les trois livrées) de la pièce
`Muffler` du gabarit, à `offset = -1.06 2.30 0.40` ; la caisse garde un tronçon de 16 triangles. Ces deux modèles
sont cachés par le jeu quand leur pièce n'a plus d'objet.

**La radio amateur.** Choix du joueur (Q12 = B) : la radio amateur civile du jeu, `HamRadio1` (10 à 500 MHz, portée
7 500 cases, deux sens), à la place du poste FM. Le tracteur prend le gabarit `Radio_HAM` du jeu, comme les voitures
de police et de pompiers ; sa pièce `Radio` est reprise dans `KV_Convoy.txt` avec `create = Vehicles.Create.Radio_HAM`
(le jeu pose une `HamRadio1` ; la `HamRadio2` seulement pour un véhicule dont le script contient « Police »),
`init = KnoxVisitor.ConvoyHam.init` et `update = Vehicles.Update.Radio` (batterie moteur arrêté, réglages de l'appareil
repris de l'objet). Un tracteur de la 0.6.0 garde son poste FM installé (l'objet d'une pièce est sauvegardé) :
`shared/KnoxVisitor/KV_ConvoyHam.lua` le remplace au chargement, sur le serveur ou en solo, comme le jeu pose une radio
(`ISInstallVehiclePart:complete` : `setInventoryItem`, puis `Vehicles.InstallComplete.Radio`, qui règle l'appareil
d'après l'objet et appelle `transmitPartItem`). Seul un objet que la pièce refuse est remplacé ; un joueur ne peut y
poser qu'une radio amateur : le remplacement n'a lieu qu'une fois, sans marque, et une pièce vide reste vide. Le
remplacement d'un tracteur d'avant la 0.6.0 (`giveState`) ne recopie plus son poste FM. Côté balise,
`KV_BeaconClient.lua` (`C.listening`) compte la radio de bord du véhicule où le joueur est assis, au volant ou non :
pièce `Radio`, objet posé, appareil allumé sur 243,0 MHz. Le réglage fait par l'un passe chez tous : le jeu l'envoie
(`DeviceData.transmitDeviceDataState`), vu au banc (alice règle 98,0 depuis la place du passager, le serveur et bob le
lisent). Banc : `dev/test_radio.lua`, et la section 5 de `dev/test_balise.lua`.

**La banquette de l'équipage.** Choix du joueur (Q13 = C) : 4 places au lieu de 2, le groupe voyage ensemble. Le
tracteur prend le gabarit `PassengerSeat4` du jeu (`seats = 4`) et deux places sur la banquette que la cabine dessine
déjà contre sa paroi arrière (`m1070.banquette` : assise de z 0,65 à 1,11, dessus à y 2,08 du modèle). La cabine n'a
que deux portes : chaque place de la banquette se prend par la porte avant de son côté (`door`, zone et position dehors
de la place avant) ; le jeu ouvre la porte, la déverrouille s'il le faut, comme pour une place avant, et l'on sort de
même. On passe aussi d'une place à l'autre (`switchSeat` du gabarit). Les positions gardent l'écart des places avant à
l'assise et au dossier (y 1,66, z 1,00) ; la place gauche est vers le milieu (x 0,08), à côté du casque posé sur la
banquette à x 0,55, la droite à x −0,52.

Une première version suivait la petite voiture à deux portes du jeu (`vehicle_car_small.txt`) : places arrière sans
position dehors, prises en passant par une place avant. Au banc du 17/12 (serveur dédié), un joueur qui quittait la
partie assis à l'arrière revenait assis dans son jeu, mais dehors pour le serveur et pour l'autre joueur ; le témoin,
assis à l'avant, revenait assis partout. Avec la porte avant, la reconnexion à l'arrière est la même partout.

Chaque place a son siège, pièce du jeu `SeatRearLeft` / `SeatRearRight` (un `NormalCarSeat`, un petit conteneur) : le
jeu lit le conteneur du siège quand on dort dans un véhicule (`ISWorldObjectContextMenu.getBedQuality`), et une place
sans pièce lèverait une erreur. Un tracteur posé avant la 0.6.1 : au banc, le jeu a ajouté les deux pièces aux 4
tracteurs de la 0.6.0 au chargement et y a posé lui-même un siège (`NormalCarSeat2`, par le `create` de la pièce).
`shared/KnoxVisitor/KV_ConvoySeats.lua` reste le filet : une pièce venue sans objet reçoit son siège au chargement, une
fois (marque `KV_seat_<pièce>` dans le ModData du tracteur, comme la roue de secours).

**Monter quand la porte est bloquée** : le jeu fait monter par une autre place, puis met en file le changement de place
(`ISVehicleMenu.processEnter`). Mais `ISSwitchVehicleSeat:new` note la place de départ à sa création, quand le joueur
est encore dehors : il n'en a pas, `isValid` refuse l'action, et le jeu la retire de la file sans un mot. Vu au banc
avec la première version : alice demande la place 3 du dehors, monte à la place 1 et y reste. Tout véhicule du jeu
dont une place passe par une autre a ce défaut. `client/KnoxVisitor/KV_ConvoySeatsClient.lua` enveloppe
`ISSwitchVehicleSeat.isValid` : pour le tracteur du convoi seulement, une action sans place de départ la lit une fois le
joueur assis. Avec elle, alice arrivait à la place 3. Banc : `dev/test_banquette.lua`.
0.7.2 : les pièces SeatRearLeft et SeatRearRight ont la zone de la porte avant de leur côté (`area`), sinon on ne pouvait
ni les démonter ni les poser. Dans la fenêtre des sièges, les flèches de sortie d'un même côté sont l'une sur l'autre :
`C.exitSeat` fait descendre de sa propre place ; de l'autre côté, par la place avant, sauf prise ou démontée. Les cases des deux places arrière s'y recouvrent encore en partie.

**Le tracteur dans la fenêtre de mécanique.** Choix du joueur (Q14 = C) : le schéma du M1070 vu de dessus, à gauche
de la fenêtre, comme les véhicules du jeu. Le jeu le dessine lui-même (`ISVehicleMechanics.renderCarOverlay`) d'après
les tables de `client/Vehicles/ISUI/ISCarMechanicsOverlay.lua` : `CarList[script] = { imgPrefix, x, y }` donne le
schéma (`<préfixe>base.png`, 263 × 600) ; chaque pièce du véhicule dont l'id est dans `PartList` est dessinée avec
`<préfixe><img>.png`, blanc sur transparent, teinté selon son état ; le survol lit `PartList[id].vehicles[<préfixe>]`
en coordonnées de la fenêtre. `client/KnoxVisitor/KV_ConvoyMechanics.lua` inscrit le préfixe `kvm1070_`, ajoute les
entrées de `KV_SpareTire` et `KV_MidAxle` (absentes du jeu) et un rectangle de notre préfixe à chaque entrée : rien ne
change pour les autres véhicules. Les 28 images viennent du modèle vu de dessus, 50 px par case ; les pneus arrière
dessinent chacun une ligne de roues (`TireRearLeft` la 2e, `TireRearRight` la 4e), l'essieu animé la 3e. Au banc
(dédié, 17/12), les 27 pièces du tracteur que le jeu dessine avaient leur rectangle. Banc : `dev/test_meca.lua`.
Le jeu ferme cette fenêtre quand le joueur est à plus de 6 cases du **centre** du véhicule, en additionnant les écarts en x
et en y : à côté du capot d'un tracteur garé de biais, elle se fermait aussitôt. `M.installWindow` (0.7.2) la garde ouverte à
moins de 3 cases du bord du tracteur (`M.REACH`).

**Le gyrophare.** Le cylindre orange du toit (gauche de la cabine, `m1070.py`) devient la rampe de feux du jeu :
`template = lightbar` (la pièce `lightbar` du gabarit `template_lightbar.txt`) et un bloc `lightbar` à l'orange des
véhicules de rangers du jeu, avec la sirène du jeu. Le jeu fait le reste : menu radial « Gyrophares », fenêtre « Contrôle des
gyrophares » (molette à 3 rythmes, boutons de sirène), envoi de l'état à tous les joueurs par le serveur
(`VehicleCommands.setLightbarLightsMode`), lumière orange autour du véhicule, batterie qui baisse moteur arrêté
(`Vehicles.Update.Lightbar`). Sur le modèle, le shader `vehicle_norandom_multiuv` allume les pixels du masque aux gris
« LightBar R » (0,75) et « LightBar L » (0,25) (`vehicle_common.frag.h`, `colZone24`, `colZone25`) avec la couleur de la
texture des feux. La lentille prend la zone `bar_L`. Ces gris ne passent pas par `snap_mask` (la zone la plus proche
de chaque pixel cuit) : un gris est le plus proche de pixels de bord mélangés entre deux autres zones, et des pixels
semés sur la caisse auraient clignoté. La cuisson les laisse au fond, puis `convoi_uv_degats.peindre_exactes` les pose
face par face, sans élargir les triangles. Seuls `KV_ArmyTractor_mask.png` et `_lights.png` ont été repris d'une
reconstruction : les FBX et les couleurs ne sortent pas identiques d'une cuisson à l'autre, le masque et les feux si.

**La sirène.** Celle du jeu : `soundSiren = VehicleSiren`, le son des 23 rampes de feux du jeu ; les 4 boutons de la
fenêtre (veille, yelp, wail, alarme) marchent comme dans une voiture de police, et la sirène attire les zombies de
loin, ce qui peut servir de leurre. Un bloc `lightbar` sans `soundSiren` serait un piège : la sirène ne ferait aucun
bruit, mais un mode autre que 0 attirerait quand même les zombies (banc du 17/12/2026, partie hébergée : 12 zombies
posés à 28 cases du tracteur restés vers 29,6 cases pendant une minute sirène coupée, à 4,5 cases en 90 s en mode 1).
pz-modkit le signale depuis la 0.5.97 (`vehicle-lightbar-siren`). Banc : `dev/test_convoi.lua` (gabarit, orange,
`VehicleSiren`, rien sur la remorque).

**Le treuil.** Les deux tambours derrière la cabine du tracteur tirent un véhicule hors de la route : une épave du
jeu (brûlée, écrasée) comme un véhicule normal. Le geste du joueur :

0. le tracteur est seul : sa remorque M1000 détachée (« Détacher » au menu radial du tracteur). Choix du joueur du
   17/12/2026 : attelé, le câble passerait par la remorque. Avec un tracteur attelé, « Accrocher » et « Tirer » restent
   au menu, pour que le joueur sache quoi faire, mais sont refusés : « Détachez d'abord la remorque du tracteur. ». Le
   serveur refuse de même une demande qui ne passe pas par le menu, et une traction s'arrête si le tracteur est attelé
   en route ;
1. menu radial d'un véhicule, dehors, à 6 cases au plus, quand le treuil d'un tracteur l'atteint (20 cases du treuil
   au point d'attache le plus proche) : « Accrocher le câble du treuil ». Le personnage va au bout du véhicule (point
   `trailerfront` ou `trailer` du jeu, celui qui est le plus près du treuil) et accroche en 2 s ;
2. moteur du tracteur en marche, rien qui roule : menu radial du tracteur (ou de sa remorque) près des commandes
   (flanc gauche, derrière la cabine) : « Treuil : tirer le véhicule ». Un câble accroché se tire aussi depuis la
   remorque, si elle a été rattelée entre-temps : la demande est alors refusée (étape 0). Le véhicule glisse vers le treuil à 0,8 case
   par seconde, sur 5 cases au plus ; il s'arrête à 6 cases du treuil (« Le véhicule est tout près : le treuil
   s'arrête. ») ou contre un obstacle devant son bord qui avance : mur, objet plein, arbre, autre véhicule, personne
   (« Le véhicule bute : il ne passe pas. ») ; on recommence pour tirer plus loin ;
3. « Décrocher le câble du treuil » aux commandes ou au bout du véhicule. Il se décroche seul si le tracteur s'éloigne
   au-delà du câble, si le véhicule disparaît, ou si tout le monde s'éloigne assez pour que la zone se décharge.

Le câble est dessiné pour chaque joueur à 60 cases au plus (traits sur l'écran, `renderlinef`, comme le fil de
campagne d'un mod d'essai de pz-modkit). Version C, choisie par le joueur le 17/12/2026 entre trois versions filmées
au banc (A acier tendu, B qui pend, C tressé avec crochet), après sa remarque : le premier dessin, un trait droit du
treuil au crochet, traversait le plateau et « ne ressemblait pas à un câble ». Le câble va du treuil au rouleau du bout
du châssis (`W.ROLLER`, 1,25 m de haut), puis descend au crochet en parabole : flèche de 2 % de la longueur tendu
(traction), 12 % lâche, 1,4 m au plus, et jamais plus bas que 3 cm (il repose sur la route). L'acier est sombre
(`WC.STEEL`), les torons sont de fins traits clairs en biais tous les 3,5 pixels au zoom 1, qui défilent vers le treuil
pendant la traction ; l'épaisseur suit le zoom. Son ombre est au sol sous le brin qui descend, et un crochet est dessiné
au bout. Pas d'opérateur `%` dans ce code : dans Kahlua, `a % b` est faux dès que `a / b` dépasse 2^31 (mesuré en
jeu le 17/12/2026 : `2.5e9 % 3.5` donne 1), et le reste de l'horloge du jeu en millisecondes faisait partir la boucle
des torons pour des milliards de tours, jeu figé dès le début d'une traction. `WC.rest` calcule le reste avec
`math.floor`, sur une minute d'horloge, et la boucle est bornée. Sons du jeu : `VehicleTowAttach`,
`VehicleTowDetach`, et `GarageDoorOpen` pour le moteur du treuil (le jeu n'a pas de son de treuil), chacun dans son jeu
(`playSoundImpl`, 0.7.4). Treuil en marche :
un bruit pour les zombies (20 cases) toutes les 2 s. Refus écrits au-dessus du personnage : câble trop court, treuil
qui tient déjà un autre véhicule ou qui tourne, tracteur attelé à sa remorque, quelqu'un dans le véhicule, véhicule
attelé, véhicules qui roulent, moteur arrêté, trop loin des commandes ou du bout, véhicule que le serveur interdit de
remorquer, chemin impossible jusqu'au bout du véhicule ou jusqu'aux commandes. Le tracteur et la remorque ne se tirent
pas. Le même texte n'est pas redit au même joueur dans la seconde et demie : l'arrêt vu par son jeu et la clôture du
serveur arrivent souvent ensemble.

**Une traction protégée** (corrections F1 à F4 d'avant l'essai du joueur, choix du 17/12/2026). La traction s'arrête,
avec sa raison, si quelqu'un monte dans le véhicule tiré, si le tracteur roule, si le joueur s'éloigne de plus de
6 cases des commandes, si le tracteur est attelé, ou si le véhicule n'avance plus (0,2 case en 3 s : coincé, la
physique le remet en place). Le jeu du joueur le voit à chaque image (`W.whyStopPull`, lu par `isValid`) ; le serveur
le voit aussi (`WS.check`, toutes les 0,5 s) et ne compte pas sur ce jeu : au banc, une joueuse invisible (un joueur
invisible n'est pas envoyé aux autres jeux, sa place paraît vide) s'est assise dans la voiture tirée, et le jeu de bob
l'a tirée de 5 cases avec elle dedans. Le serveur arrête donc le treuil (`WS.stopEarly`), envoie `winchNo` et la
raison au joueur qui tire (son jeu s'arrête même s'il ne voit rien), et laisse le véhicule à ce jeu 1 s, comme après
`winchDone`, le temps que sa dernière position arrive (repris tout de suite, il restait 0,1 case plus loin chez bob).
Pendant cette seconde, le même joueur peut retirer : `WS.pull` clôt l'ancienne traction sans rendre le véhicule, que
son jeu tient encore. Avant (essai filmé du 17/12/2026), il lisait « Le treuil tourne déjà. », treuil arrêté. Une
traction « n'avance plus » et celle d'un autre joueur gardent le refus.

**Pourquoi 6 cases** (`W.CLOSE`, essai filmé du 17/12/2026). Le treuil est à 0,18 case derrière le centre du
tracteur ; l'arrière du tracteur (8,91 cases de long dans le script) est à 4,28 cases du treuil. Le jeu
(`getVehicleContainer`) compte une case comme celle du tracteur dès que son centre est à moins de la demi-longueur
plus 0,35 case environ, et `WC.blocked` regarde 0,25 case devant le bord qui avance : une épave tirée par l'arrière
touchait le tracteur vers 5,4 cases. Avec un arrêt à 4 cases, chaque traction menée au bout finissait sur « Le
véhicule bute », contre le tracteur. À 6 cases, le bord du véhicule tiré s'arrête un peu plus d'une case derrière le
tracteur. Les faux véhicules de `dev/test_treuil.lua` ont maintenant les dimensions des scripts (2,60 × 8,91) : avec
les anciennes (2,9 × 10,4), le banc hors jeu ne pouvait pas voir le défaut.
Un joueur déconnecté : la traction est close tout de suite (`WS.online`) ; au banc, le serveur a vu bob parti environ
10 s après la fermeture de son jeu. `WS.close` arrête le treuil avant de rendre le véhicule, ne le rend pas s'il a un
conducteur (le jeu le donne à celui qui conduit), et protège l'appel (`pcall`) : un joueur parti ne bloque plus le
treuil jusqu'au redémarrage.

**Le jeu tient-il le véhicule ?** Mesuré au banc le 17/12/2026 : dans le jeu d'un joueur, `setWorldTransform` déplace
la copie locale du véhicule même quand ce jeu ne le tient pas (ou plus) ; le serveur et les autres ne voient rien, et
un véhicule garé n'est jamais renvoyé par le serveur. Quand le serveur a repris le véhicule en pleine traction, la
copie de bob a avancé seule de 4 cases, pour de bon. L'énumération d'autorité n'est pas lisible en Lua ;
`BaseVehicle:getAuthorizationDescription()` rend un texte, par exemple « vid:Base.CarNormal(233) pid:(0) auth=Local
static=false active=true » dans le jeu à qui le serveur l'a confié, « pid:(-1) auth=Server static=true … » sinon.
`WC.holds` y cherche « auth=Local » : la traction ne bouge le véhicule que tenu, attend au plus 1 s
(`W.HOLD_WAIT_MS`) qu'il le soit, et finit en « n'avance plus » (« stalled ») quand il ne l'est plus. Le serveur
envoie alors `winchAt` (sa position du véhicule) et la copie du jeu y revient (`WC.onAt`). Au banc, après la
correction : « Le véhicule n'avance plus : le treuil s'arrête. », tous à 7683,30.

**Un câble d'une autre session** vise l'ancien id d'un véhicule, qui peut être maintenant un autre véhicule, ailleurs.
Le serveur le décroche, mais avant cela chaque jeu le dessinait à travers la carte. `W.cableOk` : le crochet doit être
à la longueur du câble (plus 1 case) du treuil au plus, sinon le câble n'est ni dessiné ni entendu (au banc, un câble
de 25,7 cases pas dessiné, le vrai l'est). Le son « accroché » n'est joué que pour un tracteur déjà vu au tour d'avant
(`WC.known`) : un tracteur qui arrive avec son câble (zone chargée, joueur qui se connecte) n'en fait pas.

**Les options de remorquage du serveur.** Le treuil les suit, comme le menu du jeu (`ISVehicleMenu.lua`,
`TowMenu.isBurnt` et `isTrailer`) : `DisableBurntTowing` pour un script dont le nom contient « Burnt »,
`DisableTrailerTowing` pour « Trailer », `DisableVehicleTowing` sinon (`W.towingOption`, `W.forbidden`, multijoueur
seulement, sur le serveur et dans le jeu du joueur) ; refus « Ce serveur interdit de remorquer ce véhicule. ». Une
option changée par `changeoption` (RCON ou `/changeoption`) ne vaut d'abord que sur le serveur : les jeux gardent
l'ancienne valeur jusqu'à `reloadoptions` ou une reconnexion. Le refus du serveur couvre cet écart (vu au banc : épave
brûlée refusée par le serveur quand le jeu ne savait pas encore, puis par le jeu). Valeurs par défaut d'un
`servertest.ini` neuf : les trois à `false`.

Choix du joueur du 17/12/2026 (Q4) : **la paire du convoi se rattelle toujours**. Le menu du jeu n'offre d'atteler un
véhicule et une remorque que si `DisableVehicleTowing` et `DisableTrailerTowing` sont fausses (le tracteur est un
« véhicule », la M1000 une « remorque ») : une M1000 dételée sur un tel serveur serait perdue. `KV_ConvoyHitch.lua`
enveloppe une fois `ISVehicleMenu.doTowingMenu` et, quand l'une des deux est vraie, ajoute pour notre paire seulement
la tranche du jeu (même texte `ContextMenu_Vehicle_AttachTrailer`, même action `ISVehicleMenu.onAttachTrailer`). Le
serveur du jeu ne lit aucune option à l'attelage (`server/Vehicles/VehicleCommands.lua`). Au banc : la tranche depuis
le tracteur comme depuis la remorque, l'attelage accepté par le serveur ; témoin sans notre tranche : menu vide.

Comment le véhicule bouge, mesuré au banc le 17/12/2026 (dédié, jeu 42.23) :

- un véhicule garé est tenu par le serveur (`auth=Server static=true`) ; `setPhysicsActive` puis `addImpulse` ne le
  font pas bouger, ni sur le serveur ni dans un jeu ; `authorizationServerCollide(short, bool)` ne s'appelle pas depuis
  Kahlua (« expected argument of type short, got Double ») ;
- `authorizationServerOnSeat(joueur, true)`, sur le serveur, le confie au jeu de ce joueur (`Local` chez lui, `Remote`
  chez les autres). Dans ce jeu, `getWorldTransform`, origine déplacée (repère physique : x = case x + 64 000,
  y = hauteur, z = case y + 64 000), `setWorldTransform` : le véhicule bouge, et le serveur suit (position et case).
  `updatePhysicsNetwork` à chaque pas : les autres le voient glisser avec environ 0,3 s de retard ; sans lui, il saute
  plusieurs secondes après. Dans un jeu qui ne tient pas le véhicule, `setWorldTransform` ne déplace que la copie de
  ce jeu : ni le serveur ni les autres ne le voient (mesuré plus tard le même jour, voir « Le jeu tient-il le
  véhicule ? ») ; `setAngles` ne fait pas tourner le véhicule : il glisse sans tourner ;
- `authorizationServerOnSeat(joueur, false)` le rend au serveur, à sa nouvelle place. Rendu tout de suite à la fin de
  la traction, le jeu qui tirait gardait 0,09 case d'avance sur le serveur et sur l'autre joueur, pour de bon (un
  véhicule garé n'est jamais renvoyé par le serveur) : les derniers pas n'étaient pas partis. Le serveur attend donc
  1 s avant de le reprendre, et le jeu du joueur renvoie sa position pendant 0,8 s : au banc, la même position partout
  (7649,60 ; 10821,99) ;
- de petits pas à chaque image vont plus loin que leur somme : 5,77 cases pour 5 demandées à 0,8 case par seconde
  en dédié, 1,2 case par seconde au lieu de 0,8 en partie hébergée, alors qu'un seul pas d'une case tombe à 1,000
  (mesuré l'après-midi du 17/12/2026, position suivie à chaque image dans le jeu qui tire). Le jeu qui tire compte
  donc le chemin sur la position du crochet depuis son départ, et règle le pas de chaque image sur le temps écoulé
  moins ce chemin (0,1 s au plus, sans rattraper d'un coup un retard). La cause, trouvée le 28/12/2026 : ce repère est en « float », et à
  64 000 cases de zéro ces nombres avancent par pas de 0,0078 case. Un pas de 0,013 devenait 0,0156, et sa petite part de travers, zéro : avec un
  câble à 12 ou 15° d'un axe de la carte, l'épave finissait à 0,98 et 1,24 case du câble. `WC.moveBy` rend ce que l'arrondi a mangé, et
  le pas suivant le reprend (0.7.5). Mesuré le 17/12 : 4,99 cases à 0,80 case par seconde en dédié,
  en partie hébergée et en solo ;
- en solo, `setWorldTransform` suffit.

Le serveur décide de tout ce qui se partage (`server/KnoxVisitor/KV_ConvoyWinchServer.lua`) : le câble est dans le
ModData du tracteur (`KV_winchTarget`, `KV_winchEnd`, `KV_winchPull`), recopié chez chaque joueur ; une traction sans
fin au bout de 20 s (joueur parti) est close et le véhicule rendu. Un câble d'avant un démarrage du serveur ou un
rechargement est décroché : les ids des véhicules ne sont pas sûrs d'une partie à l'autre. Les règles et réglages sont
dans `shared/KnoxVisitor/KV_ConvoyWinch.lua`, le menu, l'action et le dessin dans
`client/KnoxVisitor/KV_ConvoyWinchClient.lua`. `IsoCell.getVehicles` rend un ensemble Java, sans `get` : il se
parcourt avec un itérateur (le lint de pz-modkit l'a relevé avant le premier essai).

Banc hors jeu : `dev/test_treuil.lua` fait jouer un serveur et deux joueurs (ou un solo) avec le réseau du jeu
(60 ms, positions envoyées au plus toutes les 100 ms, un véhicule garé jamais renvoyé, autorité du véhicule : copie
locale déplacée même sans elle, `getAuthorizationDescription`) : 33 cas, 40 mutations attrapées sur 40, dont les
fautes vues au banc (raison de l'arrêt perdue, véhicule repris trop tôt, position finale pas renvoyée, conductrice
invisible, copie déplacée sans autorité) et un serveur en retard. `dev/test_hitch.lua` : 11 cas, 25 mutations sur 25,
dont la tranche « Atteler » de la paire.

**Le capot.** Choix du joueur du 17/12/2026 (version C « Papillon », parmi trois) : le capot est la pièce
`EngineDoor` du gabarit du jeu, dessinée par un modèle animé comme les portes. Deux volets (le demi-dessus, son
chanfrein et son flanc jusqu'au dessus des ailes) se lèvent de 75° autour de deux charnières, le long d'une bande
fixe de 8 cm au milieu du dessus ; les axes sont penchés comme le dessus (10,7°), si bien que tout point d'un volet
monte et avance : rien ne passe dans la cabine ni la visière. Restent sur la caisse la bande et ses deux tiges, une
bande de 3 cm derrière la calandre, la calandre, les flancs bas (cachés par les ailes), la baie et le moteur. Le FBX
`KV_ArmyTractorHood` (56 triangles) a un maillage, deux os debout (`HoodLeft`, `HoodRight`, chacun à sa charnière) et
une seule action, `KV_Hood_closing` : 48 images à 30 i/s, ouvert à l'image 0, fermé à la dernière (pose de repos).
Le jeu la joue en 0,8 s à l'ouverture (rate 2,0, à l'envers) et en 0,64 s à la fermeture (rate 2,5), comme le capot
de la voiture moderne du jeu. Aucune pièce du jeu ne fait bouger deux os dans la même action, mais rien ne l'interdit :
les véhicules passent par la même chaîne d'animation que les personnages (une piste par os). Cuisson : la caisse est
cuite volets fermés ; l'occlusion du dessous des volets, de la baie et du moteur est recuite volets ouverts
(`convoi.recuire_capot`). Le dedans a des poids d'uv réduits (doublure 45 %, baie 30 %, moteur 35 %) : la caisse
peinte passe de 45,1 à 42,9 px par case. Masque : le dessus des volets est dans la zone `hood` ; la bande du milieu et
la calandre aussi, et grisent capot démonté, comme sur le pick-up du jeu. Le numéro « 07 » des flancs du capot, que
les volets emportaient en s'ouvrant, passe sur le pare-chocs avant, à droite de la plaque OVERSIZE LOAD (planche de
trois places du 17/12/2026, `convoi_finitions.NUMERO_07`). Contrôles : `convoi.controle_capot` à l'écriture (os,
grappes, angle et axe de chaque image), `relire_capot` (fermé = caisse, course autour des charnières, butées),
`dev/test_convoi.lua` (script et FBX lu hors jeu), `dev/check_vehicles.py` (règle 11), `convoi_mesures.controle`.
`--capot-fixe` refait le nez d'un bloc (plan B).

**Le capot et les portières vus par les autres joueurs.** Mesuré au banc le 17/12/2026 (dédié, jeu 42.23) : les
actions du jeu qui ouvrent et ferment une porte ou un capot (`ISOpenVehicleDoor`, `ISCloseVehicleDoor`) appellent
`playPartAnim` (« Open » ou « Close ») dans leur `start`, dans le seul jeu de celui qui agit ; le jeu l'écrit lui-même
dans `ISOpenVehicleDoor.lua` (« TODO: sync part animation + sound »). Les autres joueurs reçoivent l'état de la porte
(`isOpen`), pas le mouvement : alice ne voyait pas bouger le capot que bob ouvrait. Le jeu ne remet la pose qu'en
refaisant le modèle : alice partie loin puis revenue voyait le capot ouvert. Les voitures du jeu font pareil.
`client/KnoxVisitor/KV_ConvoyDoorsClient.lua` : à chaque tour de la boucle des essieux (`KV_ConvoyAxle.lua`), chaque
jeu lit l'état de `EngineDoor`, `DoorFrontLeft` et `DoorFrontRight` des tracteurs que suit cette boucle, et joue
« Open » ou « Close » quand il change. Le geste fait dans ce jeu-ci n'est pas rejoué : le `start` des deux actions est
enveloppé une fois (l'appel du jeu passe d'abord) pour noter la pièce et le sens ; une note sert une fois, pendant 15 s
au plus (`MINE_MS` : la marche, l'action, la réponse du serveur), et dans le même sens seulement. La première vue
d'une porte ne joue rien (le jeu a déjà posé le modèle) ; une pièce démontée oublie son état ; un `playPartAnim` refusé
arrête le guetteur pour ce tracteur, avec une ligne `[KnoxVisitor] doors:` au journal. Au banc : en dédié, alice voit
le capot s'ouvrir et se fermer, bob ne rejoue rien ; alice ferme puis rouvre la portière gauche, bob joue Close puis
Open ; en partie hébergée, l'hôte ouvre, le jeu d'alice joue Open, celui de l'hôte rien ; en solo, rien n'est rejoué.
Banc hors jeu : `dev/test_portes.lua` (deux jeux qui regardent le même tracteur, ou un solo, avec les actions du jeu
imitées), 13 cas, 8 mutations attrapées sur 8.

Pièges vus au banc le 17/12/2026, qui ne sont pas des défauts du mod :

- fermer la fenêtre de mécanique referme le capot qu'elle a ouvert : `ISVehicleMechanics` note `usedHood` quand le
  joueur ouvre par la fenêtre (`ISOpenMechanicsUIAction`), puis met en file `ISCloseVehicleDoor` quand la fenêtre se
  cache, si le joueur est encore dans la zone du moteur. Le premier essai a cru le capot cassé pour cette raison : la
  sonde fermait la fenêtre avant chaque capture. Pour une capture capot ouvert : `ui.usedHood = nil` avant
  `ui:close()` ;
- `ModernCarWithDoors_Martin.fbx` (voiture du jeu, 42.23) écrit 56 fois « Could not find bone index for node name:
  "Vehicles_ModernCar_mesh" » (`ImportedSkeleton.collectBoneFrames`) : ses courbes visent le maillage au lieu d'un os,
  et ces voitures restent dans leur pose de repos (portes et capot ouverts), sans animation. Les FBX du mod n'ont pas
  ce défaut ;
- `getEmitter():isPlaying("VehicleSiren")` rend faux même pour la voiture du shérif du jeu, sirène en marche : lire
  `isSirenSounding()`, `isSirening()` et `getLightbarSirenMode()`. Au banc, sirène sur 1, ces lectures donnent la même
  chose pour le tracteur et pour la voiture du shérif ; pour le tracteur, sur le serveur et dans chaque jeu.

**Pose d'un convoi** : `S.clearRampFoot` enlève les épaves du jeu sur les 5 × 5 cases du pied des rampes, à 10 cases
derrière l'origine de la remorque. Au banc, une épave brûlée posée par le jeu bloquait le pied.

Bancs hors jeu : `dev/test_rampes.lua`, 18 cas, 116 mutations attrapées sur 116 en 0.6.4 (capacité, butin, refus,
ordre des contrôles, zone du coffre à l'arrière, touche V au pied des rampes…). `dev/test_coffre.lua` (0.6.4),
18 cas, 79 mutations sur 79 (0.7.2) : un serveur et deux joueurs (ou un solo), chacun avec ses objets ; prendre, ranger,
sacs portés, deux joueurs sur le même objet, refus du joueur et du serveur, réponse perdue, équiper après avoir
pris, et à chaque fois le même objet au même endroit dans tous les jeux, jamais en double. Comme le jeu, les deux
bancs retirent une action refusée avant son début sans appeler `stop()`. `dev/test_secours.lua`, 13 cas. `dev/test_radio.lua`, 12 cas, 15 mutations sur 15.
`dev/test_site.lua`, 80 cas (0.7.2), y compris une épave au pied des rampes et les jerrycans. `dev/test_banquette.lua`,
21 cas, 36 mutations sur 36. `dev/test_meca.lua`, 12 cas, 32 mutations sur 32.

Essai au banc pz-modkit du coffre à l'arrière (0.6.4, 18/12/2026), filmé dans les trois modes :

- ✅ **dédié** (bob, alice) et **hébergé** (admin, alice) : V au pied des rampes (Abaisser, puis Relever au bout du
  plateau, où le jeu ne trouve aucun véhicule) ; fenêtre du butin ouverte sur le coffre à la fin de l'abaissement ;
  prendre et ranger une boîte de .308 (geste de 0,8 s, puis le serveur) ; équiper un marteau du coffre ; vers le sol :
  refusé avec son texte ; la même pomme prise par les deux joueurs (en hébergé, à 2 ms d'écart) : un seul l'a. Le
  serveur et les jeux voient les mêmes objets ; 0 erreur Lua.
- ✅ **solo** : les mêmes gestes avec le transfert du jeu (1 s) ; vers le sol, le jeu le permet (pas de limite de
  portée en solo).
- Convoi du site du crash (hébergé) : l'arrière de la remorque touche le cordon de grillage (heras) du site, sur la
  case du pied des rampes. Venu du côté du convoi, le joueur atteint le pied, les rampes s'abaissent et le coffre
  s'ouvre ; venu de l'autre côté du grillage, la marche échoue (« Impossible de se frayer un chemin… »). Les rampes
  baissées traversent le grillage : c'est ainsi depuis la 0.6.1 (pas changé en 0.6.4). Corrigé en 0.6.5 (essai
  ci-dessous).

Essai au banc pz-modkit de la 0.6.5 (19/12/2026), filmé dans les trois modes :

- ✅ **hébergé** (admin, alice) : le monde de l'essai d'avant, construit en 0.6.4. Au chargement de la remorque,
  13 morceaux du cordon retirés (journal), remorque marquée ; plus aucun morceau sur les 12 cases de la réserve, ni au
  serveur ni dans les deux jeux ; rampes relevées puis baissées sur un sol libre.
- ✅ **dédié** (bob, alice), monde neuf, endroit H : le site de la 0.6.5 ne pose rien sur la réserve ; remorque marquée
  sans rien retirer.
- ✅ **solo**, partie neuve, endroit D (convoi tourné vers l'ouest, réserve à l'est de la remorque) : réserve vide,
  remorque reconnue à sa place.
- 0 erreur Lua du mod dans les trois modes.

Essai au banc pz-modkit (16/12/2026) :

- ✅ **dédié** (bob, alice) : 1,5 s par rampe, une animation et une suite de sons par jeu ; coffre dans le butin puis
  retiré ; capacité 200 (160 à 70 %) ; refus ; messages au conducteur seul ; raclement dans les deux jeux et bruit à
  partir de 3 km/h. Un zombie à 8,4 cases vient au pied des rampes ; le témoin, sans bruit, ne bouge pas. État gardé
  après un redémarrage du serveur.
- ✅ **hébergé** (hôte, alice) : vieux convois relevés, 160 à 10 % ; les mouvements de l'un se voient dans le butin
  de l'autre ; refus « Les rampes bougent encore. ».
- ✅ **solo** : 4 épaves enlevées à la pose ; abaisser et relever ; coffre ; messages et raclement en roulant.
- Le 17/12/2026, après le passage du coffre sur le flanc, dans les trois modes : transferts sortis du coffre (refusés
  avant, depuis le pied des rampes), générateur caché puis revenu chez chaque joueur, menu des rampes depuis leur
  pied seulement ; roue de secours démontée par alice en hébergé (support vu chez l'hôte) puis remontée ; cheminée
  cachée sans pot d'échappement (dédié) ; aucune erreur du mod.
- Le 17/12/2026, le vrai générateur (rouge sur les livrées OTAN et sable, rampes relevées ou baissées) : vu sur le
  plateau, caché chez chaque joueur une fois pris, plateau propre, revenu ; dans les trois modes.
- Le 17/12/2026, la radio amateur : poste FM des tracteurs de la 0.6.0 remplacé au chargement (dédié : 4, hébergé :
  2), tracteur neuf né avec elle (solo) ; réglée sur 243,0 par le conducteur ou le passager, les deux écoutent la
  balise et l'émission s'affiche ; sur 98,0 ou éteinte, plus personne ; aucune erreur du mod.
- Le 17/12/2026, la banquette, dans les trois modes : sièges ajoutés par le jeu aux tracteurs de la 0.6.0 (dédié),
  tracteur neuf né avec ses 4 sièges (solo) ; montée du dehors aux places 2 et 3 par la porte avant de chaque côté,
  passages de place, sortie directe ; reconnexion à la place 3 vue à la même place par le serveur et l'autre joueur
  (dédié, et hébergé pour l'invitée) ; qualité du lit lue sur chaque siège. La fenêtre de mécanique : schéma dessiné,
  27 pièces sur 27 avec leur rectangle (dédié, invitée en hébergé, solo). Le jerrycan : posé avec le site, lu au sol
  par tous, ramassé avec son essence (dédié, hébergé, solo).
- ⏳ sons écoutés par le joueur, survol de la fenêtre de mécanique à la souris, images par seconde, générateur vu de
  près, passagers de la banquette vus du dehors.
- Une demande d'alice pendant un roulage est restée sans réponse ni texte, une fois (16/12). Probable : l'action
  arrêtée par `isValid` pendant que le personnage se tournait, sans texte. Corrigé le 17/12 (aucun refus muet) : la
  raison est gardée et dite à l'arrêt, et la demande faite convoi en marche est refusée tout de suite.

### Ce que la 0.6.7 change (le générateur et les caisses comme ceux du jeu)

Demande du joueur du 19/12/2026 : le générateur du plateau et les caisses de la remorque doivent ressembler à ceux du
jeu. Trois versions de chacun ont été montrées sur une page de choix ; le joueur a choisi le générateur A et les
caisses B. Seuls les modèles et les planches changent : ni `KV_Convoy.txt` ni le Lua.

**Ce que le jeu a.** Posés, les générateurs (`Base.Generator`, `_Yellow`, `_Blue`, `_Old`) sont des tuiles
(`appliances_misc_01_0`, `_8`, `_12`, `_4`), et les caisses militaires aussi (`location_military_generic_01_0`/`_1`
vertes, `_8`/`_9` gris-olive). Les fichiers du jeu contiennent un générateur 3D, `media/models_X/WorldItems/Generator.fbx`
(386 triangles, une seule couche d'uv, texture `WorldItems/Generator.png` de 128 px), cité par aucun script. Essai en
jeu (solo) : un modèle de pièce de véhicule qui pointe vers ce maillage, avec `shader = vehicle`, prend sa forme mais
est peint avec la texture de la remorque (le jeu donne la texture du véhicule à tous ses modèles à ce shader) ; avec
`vehiclewheel`, il lirait ses uv à l'attribut 3 alors que ce FBX n'a qu'une couche (`dev/check_vehicles.py`, règle 8).
Il aurait fallu le copier dans le mod : rien n'est copié, tout est refait.

**Le générateur** (`dev/blender/convoi_generateur.py`, version A « Le rouge du jeu ») : capot rouge fermé aux arêtes
du dessus arrondies, posé sur un moteur gris ; deux arceaux noirs en tube cintré, un à chaque bout, reliés en bas par
deux longerons ; ouïes à lamelles ; panneau de commande vers les rampes (deux prises, un cadran, un interrupteur) ;
étiquette claire de l'autre côté ; bouchon noir sur le dessus. 134 triangles dans le modèle du jeu, hors tout
0,744 × 0,64 × 0,488. Même pièce `KV_CargoGenerator`, même modèle `KV_ConvoyGenerator`, même offset
`0.0 1.10 -6.90` ; `m1000.controle_generateur` le trouve à 0,506 du dos des caisses et à 0,869 des rampes au plus près.
Ses îles fines (tubes, détails) ont plus de place dans l'atlas (drapeau `uvk` des parties). Les tubes du modèle
détaillé ont 16 côtés et pas de biseau : un biseau de 0,00425 sur un tube de 12 côtés de rayon 0,017 repliait ses faces.

**Les caisses** (`convoi_chargement.caisse_jeu`, version B « En relief, vertes et grises ») : corps, socle débordant,
couvercle débordant avec son panneau, quatre poteaux de coin (faces extérieures seules), nervures (3 horizontales sur
les grands côtés, 2 verticales sur les petits), deux loquets noirs par face et attaches de coin dans le modèle
détaillé. Vertes et gris-olive en damier, comme en 0.6.6 ; 448 triangles pour les neuf (142 avant). Le poids d'uv du
chargement reste celui de la 0.6.6 (`UV_CAISSES`, 0,36) : à 0,6, le reste de la remorque passait de 48,5 à 41 px par
case. Le relief est dans la forme ; de près, loquets et nervures peints sont flous.

**Le biseau qui donnait du camouflage.** `bmesh.ops.bevel`, appelé depuis Python, prend `material = 0` par défaut :
chaque face de biseau du modèle détaillé recevait la matière 0, le camouflage, et la cuisson recopiait ce vert sur les
arêtes des caisses, du générateur et des petites pièces (feux, catadioptres, plaques) dans toutes les versions depuis
la 0.6.0. `convoi_commun.make_object` passe `material=-1` (la face de biseau prend la matière de ses voisines). Une
sonde compte les matières des faces du modèle détaillé, zone par zone : avant, 2 732 faces camouflage dans la zone du
générateur et 3 228 dans celle des caisses ; après, aucune. Tracteur et remorque sont recuits dans
leurs trois peintures.

**Les autres versions** restent dans les scripts : `convoi.py --generateur=B` (sanglé, deux sangles orange à cliquet),
`--generateur=C` (le générateur visible suivrait celui du coffre ; seule la maquette des quatre existe,
`rendus_generateurs.py`), `--caisses=A` (toutes vertes), `--caisses=C` (cubes simples, détail peint, poids d'uv 1,0) ;
et celles d'avant : `--generateur=0.6.1`, `--caisses=0.6.6`.

### Ce que la 0.6.8 change (des roues plus réalistes)

Demande du joueur du 19/12/2026 : les roues du convoi doivent paraître plus réalistes. Avant, une roue était un
cylindre de 12 côtés ; ses sculptures, sa jante et son moyeu n'étaient que peints. Trois versions ont été faites par
`dev/blender/convoi_roues.py`, posées sur le convoi dans le jeu (solo, zoom 1 et 0,5) et montrées dans une page à côté
des roues d'avant. Choix du joueur : A « Crantées ». Seuls les modèles et les planches changent : ni `KV_Convoy.txt`
ni le Lua.

**La forme** (`convoi_roues.tire`, cotes dans `COTES`). Le pneu est un profil de révolution : bande de roulement,
épaule arrondie (deux pans au tracteur, un à la remorque), flanc, puis la jante, un cône qui descend dans le pneu
jusqu'au moyeu, et le moyeu, dont la face remonte de 55 % de la profondeur du creux. Le creux de la jante fait 7,5 cm au tracteur et 4 cm à la
remorque. Au tracteur, deux rangées de douze crampons de 3,2 cm de haut, décalées d'un demi-pas, sont posées sur la
bande. La remorque n'a pas de crampons (A et B y sont pareilles) ; ses quatre sillons sont peints. Le flanc caché
(côté châssis) va jusqu'au rayon de la jante : la boîte de la roue de secours reste celle de l'ancienne roue (contrôle
`controle_secours`). Les modèles de roue et d'essieu sont lissés à 50° (35° pour la caisse).

**Les autres versions** restent dans le script. B « Creuses » : la même forme, crampons peints (340 triangles par
roue de tracteur). C « Peintes » : l'ancien cylindre, seule la texture est refaite. `convoi.py --roues=B|C` les
construit, `--roues=0.6.7` reconstruit les roues d'avant.

**Les tambours dans la jante creuse.** Les tambours de frein sont dans la caisse, au bout des essieux. Avec une jante
creusée, ils perçaient la roue : on voyait un anneau vert sombre dans chaque jante, et le tambour avant, braqué à
0,9 rad, sortait du moyeu d'environ 1 cm. `controle_moyeux` ne le voyait pas, car il compare à l'enveloppe convexe
de la roue, qui bouche le creux. Corrections dans `m1070.moyeux()` et `m1000.moyeux()` :
- les tambours arrière s'arrêtent 1 cm avant le fond de la jante : `TRACK + fond - 0,01` = 1,175 m de l'axe au
  tracteur, `X_OUT + (TW + GAP) / 2 + fond - 0,01` = 1,55 m à la remorque ;
- le tambour avant est plus petit, `MOYEU_AV_CREUX = (0,13 ; 0,05)` au lieu de (0,20 ; 0,065).

Le nouveau contrôle `convoi.controle_jante_creuse` prend chaque face des tambours sur une grille de 6 × 6 points.
Il fait braquer la roue comme `controle_moyeux`, puis compare chaque point au profil de la jante (`convoi_roues.profil`).
Marge la plus faible : 1,06 cm (tracteur, arrière gauche) et 1,28 cm (remorque). Avec les anciens tambours, il refuse
le modèle (−3,44 cm et −0,72 cm). Un pneu avant démonté en jeu laisse voir ce petit tambour et le bout de la poutre
d'essieu.

**Le coût.** Triangles dessinés en jeu :

| Modèle | 0.6.7 | 0.6.8 |
|---|---|---|
| Roue du tracteur | 84 | 580 |
| Essieu du tracteur | 168 | 968 |
| Essieu de la remorque | 158 | 542 |
| Toutes les roues du convoi | 1 546 | 7 354 |
| Tout le convoi, roue de secours comprise | 8 057 | 13 865 |

Pour comparer, le pick-up du jeu en a 1 102. Le jeu réduit les textures de véhicule à 512 px : le relief des
crampons se voit, leurs arêtes peintes non.

**Les rendus.** `rendus.py` pose maintenant les pièces du script, lues dans `KV_Convoy.txt` (`script_pieces`) :
- portes et capot fermés (dernière image de leur action `*_closing`), roue de secours, cheminée, rampes levées,
  générateur ;
- les pièces `Tire*` ne sont pas reprises : avec leur offset relatif, elles posaient une demi-roue de trop.

Les images du README (`rendu_convoi.png`, `rendu_tracteur.png`) sont refaites ; elles dataient de la 0.6.0.
`rendus_roues.py` fait les rendus de la page de choix (texture réduite à 512 px).

**Essais en jeu** (19/12/2026, filmés). Ils sont faits en solo, en dédié et en
partie hébergée, sur un convoi neuf. Chaque essai change les trois peintures, fait rouler le convoi à 6 km/h, puis
démonte et remonte un pneu avant. Tout est ✅ et aucune erreur Lua (détail dans le CHANGELOG). Dans le monde neuf du
dédié, le site du crash est tiré au point H (10192,14032), sur le champ du solo. L'essai multijoueur se fait donc sur
la route à l'est du site (10282,14116, cap à l'est).

### Ce que la 0.6.9 change (un convoi plus détaillé)

Demande du joueur du 19/12/2026 : améliorer le modèle 3D du convoi avec Blender. Le modèle, comparé aux photos du
vrai M1070 (Wikimedia Commons, photos de l'U.S. Army), avait les bonnes cotes, mais vu par la caméra du jeu il restait
lisse : la calandre du modèle du jeu était une face plate dont les lames n'étaient que peintes, le toit de la cabine
(la plus grande surface que voit la caméra) était vide, et le plateau et le col de la remorque étaient nus. Trois
versions de l'équipement ont été faites par `dev/blender/convoi_equipement.py`, rendues à la caméra du jeu
(`rendus_equipement.py`, texture réduite à 512 px) et montrées dans une page à côté du convoi d'avant. Choix du
joueur : B « Complet ». Seuls les modèles et les planches changent : ni `KV_Convoy.txt` ni le Lua.

**Ce que B ajoute** (dans le modèle du jeu et dans le détaillé ; `tracteur(g)` et `remorque(g)`, appelés à la fin
de `m1070.build_body` et de `m1000.build_body`) :
- tracteur : calandre en creux de 3 cm (`PROF_CALANDRE`), 14 lames et 6 montants en relief (`calandre_jeu`, appelée
  par `m1070.nose` pour le modèle du jeu) ; trappe d'observation sur le toit, côté droit ; deux phares de travail aux
  coins arrière du toit ; petits rétroviseurs bombés sous les grands ; poignées de montée verticales devant les
  portes ; chapes du pare-chocs ; coffre à outils à gauche, derrière le réservoir ; grilles d'aération devant les
  portes ; sangles du réservoir ; deux antennes fouet à l'arrière du toit ; flexibles d'air spiralés (rouge et noir)
  pendus au dos de la cabine, entre elle et le bloc des treuils ;
- remorque : poches de ridelles le long du plateau, bavettes derrière la dernière ligne, coffre à chaînes sur le col
  (repère `m1000.col_T`), prises d'air et d'éclairage au nez du col, anneaux d'arrimage sur le bord du plateau,
  flexibles le long du flanc gauche du col, en bas (le pochoir U.S. ARMY est en haut).

**La calandre.** Un premier creux avec les seuls montants sortait tout noir à la cuisson : les lames du modèle
détaillé n'étaient pas peintes sur le fond du creux du modèle du jeu. Les lames sont donc en relief dans les deux
modèles, aux mêmes places : la cuisson les peint. Parois et fond du creux ont peu de texels (`uvk` 40), lames et
montants la moitié (`uvk` 50).

**Les règles tenues.** Rien ne gêne la porte (70° autour de sa charnière, contrôle relu : 0 sommet dans la cabine)
ni les volets du capot ; rien du bloc des treuils derrière `m1070.Z_BLOC` ; rien de la remorque sous y 1,42 à moins
de 3,15 m du pivot ; les rampes tiennent dans leur boîte. Le col de la remorque en virage (lacet jusqu'à 80°, tangage
±3°) : 0 point du tracteur dedans.

**Les autres versions** restent dans le script : A « L'essentiel » (sans les grilles d'aération, les sangles, les
antennes, les flexibles ni les anneaux), C « En campagne » (B, plus un filet de camouflage roulé sur le toit, des
bidons, une pelle et une hache au dos de la cabine, une bâche roulée et des bidons sur le col). `convoi.py
--equipement=A|C` les construit, `--equipement=0.6.8` reconstruit le convoi d'avant.

**Le coût.** Triangles dessinés en jeu :

| Modèle | 0.6.8 | 0.6.9 |
|---|---|---|
| Caisse du tracteur | 3 219 | 3 931 |
| Caisse de la remorque | 1 562 | 2 152 |
| Tout le convoi, roues et moitié de la soucoupe comprises | 13 865 | 15 167 |

La peinture perd un peu de finesse : 32,7 → 30,1 pixels par case au tracteur, 38,0 → 35,5 à la remorque (mesure de
`infos.json`). Baisser le poids des îles des petites pièces n'en regagne presque rien : la perte vient du nombre
d'îles (chacune garde sa marge dans la texture), pas de leur taille.

**Les feux, la nuit.** Pendant les essais, des faces des portières tombaient sur des pixels de feu. La texture des
feux (`_lights.png`) venait du seul masque de zones cuit (`convoi_commun.lights_from_mask`). Au bord d'une île, ce
masque mêle la zone et le fond noir, et `snap_mask` range le mélange dans la zone la plus proche, parfois une zone de
feu : le pare-chocs (255, 0, 0) au quart donne exactement le phare droit (64, 0, 0), le pare-brise (0, 127, 0) à
moitié exactement le feu arrière gauche (0, 64, 0). Le défaut était là depuis la 0.6.1 (4 faces de chaque portière en
0.6.8). `convoi_uv_degats.feux_des_faces` n'allume plus, dans le masque final, que :
- les faces dont la matière porte une zone de feu (`head`, `tail`, `stop`, `bar`) ;
- les faces sans zone allumées à moitié au moins (les lentilles des phares du modèle du jeu reçoivent leur zone par
  la cuisson) ;

jamais une face d'une autre zone ni d'une pièce séparée (`kv_porte`, `kv_capot`, `kv_rampe`, `kv_piece`).

La mesure se fait sur les FBX exportés, en lisant la texture des feux par leurs uv. Après : 0 face allumée hors des
feux (avant : 9 sur la portière droite, 12 sur la gauche, 3 sur le capot, 6 sur la cabine). Les faces pleines des
phares, des feux arrière et du gyrophare sont toutes gardées (142 et 4 au tracteur, 4 à la remorque).

**Les rendus du README.** `rendu_convoi.png` gardait l'échelle de l'ancien convoi (1,6 × 64 px par case) : le
M1070 et la M1000 n'y tenaient pas, et l'avant du tracteur, avec sa calandre, était coupé. `rendus.py` cadre
maintenant l'image (toujours 900 × 560) sur le convoi entier et le pick-up (48 px par mètre, noté dans `infos.json`).

**Les essais** (19/12/2026, banc multijoueur de pz-modkit, six mods de la série et Deadhide, convoi neuf posé par
le serveur). Chaque mode est filmé : les trois peintures, le tour de l'équipement de près, les portières et le capot
ouverts puis refermés, les rampes baissées puis relevées, le convoi qui roule à 6 km/h.

| Mode | Ce qui est vu | Erreurs Lua |
|---|---|---|
| Solo, partie neuve | Tout le tour ; au crépuscule, phares allumés, plus rien ne s'allume sur les portières. | 0 |
| Serveur dédié (bob, alice), monde neuf | Le serveur peint et ouvre les portes, bob manœuvre les rampes (« lower by bob », « raise by bob » au serveur) et conduit ; alice voit les mêmes états. | 0 |
| Partie hébergée (admin, alice) | La même scène : l'hôte peint, manœuvre les rampes et conduit, alice filme. | 0 |

Deux pièges du banc, qui ne sont pas des défauts du modèle :
- Les marques rouges sur le capot d'un convoi neuf sont l'usure que le jeu peint sur un capot abîmé (55 %) ; elles
  disparaissent à 100 %.
- En multijoueur, le conducteur part du tracteur. La marche jusqu'au pied des rampes, à 10 m derrière le centre de
  la remorque (`R.FOOT`), dépassait l'attente du script d'essai, qui ne demandait donc rien au serveur. Le script
  pose maintenant le joueur au pied des rampes avant la demande.

<!-- ajout refonte README 2026-12-04 -->
### Ce que la 0.7.0 change (la moitié B en pièce à part)

Demande du joueur du 19/12/2026 : améliorer l'ovni avec Blender (version C « Inventoriée » et base commune choisies
sur la page de choix ; la soucoupe elle-même : `docs/soucoupe.md`, 0.7.0). Avec les réglages par défaut, le jeu
réduit les textures des véhicules à 512 px (`maxVehicleTextureSize=2`) : l'atlas de 1 024 px de la remorque s'affiche
à 512 et le carré de la moitié B (512 px dans l'atlas) n'en garde que 256.

La moitié B quitte donc la caisse (`convoi.py`, `export_moitie_b`) :
- **modèle** `KV_ConvoySaucer.fbx` : la moitié B telle qu'elle était dans la caisse (1 730 triangles), ses uv ramenées
  du carré `CARRE` à [0, 1], deux couches d'uv égales (shader `vehiclewheel`, règle 8 de `dev/check_vehicles.py`),
  origine du fichier = celle de la caisse ; contrôlé comme le générateur (`controle_piece_statique`) ;
- **texture** `KV_ConvoySaucer.png`, 512 × 512 : le carré de `soucoupe.png` sali comme avant
  (`convoi_moitie_b.salir_moitie_b`), le même dans les trois peintures ;
- **script** : modèle `KV_ConvoySaucer` (shader `vehiclewheel`, le seul des véhicules qui lit la texture du modèle) et
  pièce cachée `KV_CargoSaucer` de la remorque (`category = nodisplay`, objet `KnoxVisitor.ConvoySaucerView`,
  `create = Vehicles.Create.Default`, `init = KnoxVisitor.ConvoyAxlePart.init`, modèle à l'offset 0 0 0). Le jeu ne
  dessine le modèle d'une pièce que si un objet y est installé. Au chargement d'un convoi d'une partie en cours, c'est
  le jeu lui-même qui pose l'objet de cette pièce nouvelle du script (vu en jeu le 19/12/2026, au dédié et en partie
  hébergée : les remorques de la 0.6.x l'avaient, sans aucune ligne de `init` au journal) ; `init` reste en secours,
  comme pour les essieux et le générateur. `convoi_mesures.controle` (paramètre `soucoupe`) exige ces blocs.

Le carré reste réservé dans l'atlas de la remorque (et garde la moitié B salie) : rien d'autre ne bouge dans la
caisse, ses îles ni ses masques. Le rendre à la caisse lui donnerait un tiers de texels en plus, mais demande un autre
rangement de l'atlas. `--moitie-b-dans-caisse` refait la remorque de la 0.6.9 (la moitié B dans la caisse, un
`KV_ConvoySaucer.fbx` d'un build précédent retiré). `rendus.py` pose la pièce avec sa texture (`model_texture`).

## Le convoi en jeu

Texte joueur de l'ancienne section « Le convoi de l'armée » du README (0.5.1), avec l'historique des essais ; la
version courte est dans le README, le fonctionnement dans [technique.md](technique.md#le-convoi-de-larmée).

**Depuis la 0.6.0** (GitHub, 16/12/2026 ; sur le Workshop avec la 0.7.0 le 20/12/2026). Au poste d'écoute (site L), à sa place près de la route,
l'avant tourné vers elle, attelés :

- **le tracteur M1070** (« Tracteur de l'armée M1070 ») : le tracteur porte-char de l'armée américaine, en service
  depuis 1992. 8x8 (4 essieux), nez étroit et calandre haute, ailes en tablette, visière avec feux orange, gyrophare,
  deux treuils derrière la cabine, plaque « OVERSIZE LOAD », gros pneus ; un coffre contre la cabine (40 de capacité) ;
  deux portes avant qui s'ouvrent sur une cabine aménagée ;
- **la semi-remorque porte-char M1000** (« Remorque surbaissée M1000 ») : col de cygne étroit avec marches et
  rambarde, plateau sur 5 lignes de roues, rampes en plaque ajourée (relevées en 0.6.0, mobiles en 0.6.1), planches
  rayées aux coins de l'arrière. Elle
  porte **la moitié B de la soucoupe, en long**, et **9 caisses de l'armée** en gradins : les deux font partie de la
  remorque, on ne peut pas les décharger. Son coffre (« Remorque », 100 de capacité ; 200 en 0.6.1, ouvert seulement
  rampe baissée) contient **un générateur**
  presque sans essence, **deux boîtes de munitions .308** et **une mallette militaire** (clé à molette et tournevis) ;
- **une peinture** tirée au hasard pour le convoi, la même sur les deux : camouflage OTAN, vert armée ou sable.

<img src="images/rendu_tracteur.png" width="575" alt="Le tracteur M1070 vu de près : nez étroit, calandre haute, camouflage OTAN, feux orange au-dessus du pare-brise, plaque OVERSIZE LOAD sur le pare-chocs, quatre essieux">

*Le tracteur M1070 en camouflage OTAN : calandre haute, feux orange au-dessus du pare-brise, gyrophare, sellette et
plateau derrière la cabine, quatre essieux (rendu Blender, pas une capture).*

**Depuis la 0.6.1** (GitHub, 17/12/2026 ; le détail et les preuves :
[ce que la 0.6.1 ajoute au convoi](#ce-que-la-061-ajoute-au-convoi-rampes-coffre-générateur-équipement-du-tracteur-treuil-capot)) :

- **les rampes** s'abaissent et se relèvent au menu radial de la remorque (« Abaisser les rampes », « Relever les
  rampes »), l'une après l'autre, vues de tous ; le **coffre** (200) ne s'ouvre que rampe baissée et se fouille au pied
  des rampes depuis la 0.6.4 (sur le flanc gauche avant) ; le **générateur** se voit sur le plateau tant qu'il est dans le coffre ;
- **le tracteur** reçoit une roue de secours démontable, la cheminée (pièce du pot d'échappement), une radio amateur
  (10 à 500 MHz : la balise de 243,0 MHz s'y entend), 4 places sur la banquette de l'équipage, son schéma dans la
  fenêtre de mécanique, le gyrophare orange et la sirène du jeu (menu radial « Gyrophares »), et un capot qui s'ouvre
  en deux volets ;
- **le treuil**, tracteur dételé : « Accrocher le câble du treuil » au menu radial d'un véhicule à 20 cases au plus,
  puis « Treuil : tirer le véhicule » aux commandes, moteur en marche ; 5 cases par traction à 0,8 case/s, jusqu'à
  6 cases du treuil ; câble tressé avec crochet, vu de tous ;
- **un jerrycan** (0 à 5 L) au pied des fûts de carburant d'un site neuf.

Ce qu'on trouve en arrivant :

| | Tracteur | Remorque |
|---|---|---|
| Attelage | **attelé** à la remorque par le serveur | attelée au tracteur |
| Clé | **aucune** : il faut **faire les fils** (Électricité 1 et Mécanique 2, ou le trait Cambrioleur) | |
| Portes | fermées, pas verrouillées ; pas d'alarme | |
| Essence | **10 à 25 %** du réservoir : prévoir un bidon | |
| Batterie | 55 à 80 % : elle marche | |
| Pièces | usées : 55 à 80 % (pièces « robustes » de l'armée) | 55 à 80 % |
| Rouille | 5 à 15 % | 5 à 15 % |

**Conduire** : un convoi lourd, environ 20 cases de long et 3,3 de large (la moitié B dépasse du plateau) ; pointe vers
52 km/h (environ 41 sur un serveur réglé comme par défaut, qui ralentit tous les véhicules) ; il accélère et freine
moins bien qu'un pick-up (environ 16 s de 0 à 50 km/h attelé). Attention aux arbres, aux poteaux et aux rues étroites.
Tous les essieux tournent, ceux du tracteur comme les 5 lignes de la remorque.

**Virages serrés et marche arrière** : un message prévient dès 50° d'angle entre le tracteur et la remorque ; au-delà
de 75° en avançant (60° en reculant), les freins se serrent tant que l'angle grandit : le demi-tour ne décroche plus la
remorque. La marche arrière est tenue à 10 km/h.

**Atteler et dételer** : par le menu radial du véhicule, depuis le tracteur comme depuis la remorque ; le personnage
va à pied à côté de la sellette. Dételée, la remorque reste à plat sur ses roues.

**La cabine** : les deux portes avant s'ouvrent vers l'extérieur, comme les portières des voitures du jeu. Derrière :
deux sièges, planche de bord et volant, console, deux postes radio, levier de vitesses, banquette de l'équipage, tapis
de sol, carte pliée, deux casques, gourde et sac. En 0.6.0, une porte fermée par un joueur reste dessinée ouverte
chez les autres joueurs, comme pour les voitures du jeu (42.23) ; en 0.6.1, les autres joueurs voient les portières
et le capot s'ouvrir et se fermer.

**La sortie** : le passage du convoi vers la route est dégagé à la construction du site (arbres, végétation, épaves
brûlées) ; une voiture intacte qui s'y trouverait reste là. Le barrage est du côté extérieur du virage.

Un monde commencé avant la 0.6.0 : un convoi déjà posé prend les nouveaux modèles et la peinture OTAN (sa peinture
d'avant porte le même numéro). Au premier chargement, sa remorque reçoit son coffre et le même chargement qu'un convoi
neuf, une seule fois, une dizaine de secondes après (`shared/KnoxVisitor/KV_ConvoyCargoPart.lua`, marque `KV_cargo` ;
choix du joueur du 15/12/2026). Un coffre qui contient déjà quelque chose n'est pas touché.
Ses essieux animés reçoivent leur objet au chargement.

**Le tracteur d'un convoi d'avant la 0.6.0 avance de 4 cases.** Jusqu'à la 0.5, la remorque était à 5 cases du
tracteur (origines) ; la 0.6.0 les veut à 9 (`S.CONVOY.gap` : sellette z −2,05, pivot z +6,95). Rechargés avec les
scripts de la 0.6.0, les deux véhicules restent où ils étaient : le pivot de la M1000 tombe 4 cases devant la sellette,
dans la cabine, et le jeu ne les rattelle pas (banc du 15/12/2026 : monde de la 0.5.11 rechargé en 0.6.0, dételés chez
le serveur et chez le joueur, boîtes l'une dans l'autre). La remorque ne peut pas reculer : au site L, la clôture n'est
qu'à 2 rangées derrière elle. La place de la 0.6.0 est celle de la 0.5 allongée de 5 rangées vers l'avant
(`KV_SitePost.lua` : `truck.front` v 45 → 50, `length` 18 → 23), et la remorque y est déjà à sa place : c'est le
tracteur qui avance.

Aucun code du jeu ne déplace un véhicule. `S.refitOldConvoy` (`KV_SiteServer.lua`), appelé une centaine de ticks après
le chargement de chaque remorque (`KV_ConvoyCargoPart.lua`, avant le coffre), sur le serveur ou en solo :

1. cherche le tracteur sur les cases devant le pivot de la remorque (`getAttachmentWorldPos("trailer")`,
   `getVehicleContainer`) ; garde le cas seulement si le pivot est de 2,5 à 9 cases devant la sellette (`refitMin`,
   0.7.5 ; 1 case avant : un convoi neuf dételé, tracteur reculé à fond, y passait), à moins d'une case de l'axe, les deux véhicules alignés à 10° près (`getForwardVector` : x et z du vecteur = x et y du monde,
   mesuré au banc ; `getAngleY` donne 0 pour un cap nord, inutilisable), aucun des deux attelé ;
2. attend un autre chargement si quelqu'un est dans la cabine, si le moteur tourne, si une clé est sur le contact, ou
   si la place devant n'est pas libre (case pas chargée, autre véhicule, objet plein : `isFree(false)`) ;
3. lit l'état du tracteur, l'enlève (`permanentlyRemove`, comme `VehicleCommands.lua`), en pose un neuf, la sellette
   sous le pivot (`S.spawnConvoyVehicle`, cap exact ; 0.7.5 : `refitPlaces`, les quatre coins de case autour de la place
   exacte, trois fois chacun, puis 2 à 6 cases plus loin devant, dételé), et lui rend dans le même tick : les objets des pièces (une pièce
   enlevée par un joueur le reste), leur état (0.6.2 : aussi celui des pièces qui ne portent jamais d'objet, moteur,
   chauffage, habitacle, gyrophare ; en 0.6.0 et 0.6.1 elles repartaient à 100 %), l'essence et l'air des pneus, le contenu des conteneurs (le butin tiré à
   la création est retiré), la peinture, la rouille, le moteur (`setEngineFeature`), le numéro de clé, les fils, le
   ModData ; portes déverrouillées, pas d'alarme ;
4. l'attelle (`S.hitchConvoy`) et l'écrit au journal (`convoy from before 0.6.0 … moved 4.0 squares ahead … hitched`).

Essayé le 15/12/2026 (banc multijoueur local de pz-modkit) : un monde commencé en 0.5.11 à l'endroit I (convoi posé
attelé, tracteur en 7652,10824, remorque en 7652,10829, cap N), rechargé en 0.6.0, en **serveur dédié** et en **partie
hébergée** ✅ : tracteur remplacé en 7652,10820 et attelé, coffre rempli une fois ensuite, le même convoi et le même
coffre chez le joueur, aucune erreur. Redémarré encore : le jeu rattelle seul, rien n'est refait. Le solo ne se
recharge pas sur le banc (partie neuve à chaque fois) : `test_site` le couvre.

Refait le 17/12/2026 avec un monde de la **0.5.12** (tous les mods de la série et Deadhide) : objets de la benne et de
la boîte à gants, essence (37,5) et coffre rempli une fois ✅, mais l'état du moteur (63) repartait à 100 : `giveState`
ne recopiait l'état que des pièces qui portaient un objet. Corrigé en 0.6.2 (une pièce dont la liste `itemType` est
vide, comme le teste `media/lua/server/Vehicles/Vehicles.lua`, reprend aussi son état) ; rechargé en 0.6.2, moteur 63
et chauffage 40 sur le serveur dédié et chez bob, puis chez l'hôte et chez alice en partie hébergée ✅ (cas ajouté à
`dev/test_radio.lua`, avec deux mutations). La contenance de la benne change (dédié : 40 avant, 27 après, pièce à
60 %) : c'est le jeu, qui la recalcule d'après l'état de la pièce quand on la repose (`setInventoryItem`) ; tous les
objets sont recopiés, rien n'est perdu.

### Avant la 0.6.0 : le M-994 et la M-377 (historique)

Au poste d'écoute (site L), sur le bas-côté de la piste, l'avant tourné vers la route, juste à côté de la porte grande
ouverte du camp (0.1.2) : il est censé être venu par le couloir en ornières, avoir chargé la moitié B au bord du
cratère, puis être ressorti se garer dehors. Rien n'est posé sur sa place ni sous lui, et il ne touche ni la porte, ni
le couloir, ni la piste :

- **le tracteur M-994** (« Tracteur de l'armée M-994 ») : un gros 6x6 à nez plat, treuil, pare-buffle, calandre en
  creux, rétroviseurs sur bras, marchepieds, échappement avec pare-chaleur, jerricans, un coffre contre la cabine (40 de
  capacité), gyrophare éteint ; peint en camouflage trois tons de l'armée américaine de 1993 (vert, brun, noir, mat et
  poussiéreux ; 0.5.0, version B « Peinture d'époque », choisie par le joueur) ;
- **la remorque surbaissée M-377** (« Remorque surbaissée M-377 ») : 3 essieux jumelés, rampes relevées, chaînes,
  fanions, plaque « OVERSIZE LOAD » et deux béquilles à roues jumelées à l'avant (0.4.0), peinte comme le tracteur
  (camouflage trois tons, 0.5.0) ; elle porte **la moitié B de la soucoupe** (elle fait partie de la remorque :
  on ne peut pas la décharger). Sur son plateau arrière, il y a aussi une petite cage, porte ouverte (0.2.1).

Ce qu'on trouve en arrivant :

| | Tracteur | Remorque |
|---|---|---|
| Attelage | **attelé** à la remorque par le serveur | attelée au tracteur |
| Clé | **aucune** : il faut **faire les fils** (Électricité 1 et Mécanique 2, ou le trait Cambrioleur) ⏳ | |
| Portes | fermées, pas verrouillées ; pas d'alarme | |
| Essence | **10 à 25 %** du réservoir : prévoir un bidon | |
| Batterie | 55 à 80 % : elle marche | |
| Pièces | usées : 55 à 80 % (pièces « robustes » de l'armée, comme le pick-up camouflé) | 55 à 80 % |

**Conduire** : le tracteur se conduit comme un camion lourd (premières valeurs, à régler en jeu ⏳) : il démarre et
freine lentement avec la remorque, plus lent qu'un pick-up (vitesse maximale du script : 55 ; pick-up : 70), braquage
large. Le convoi fait environ 15 cases de long et 3,5 de large avec la moitié B, qui dépasse des deux côtés : attention
aux arbres, aux poteaux et aux rues étroites.
La remorque n'a ni moteur ni frein : c'est le tracteur qui freine pour les deux. Ses feux stop s'allument quand le
tracteur freine.

**État en jeu (0.4.0)** : le tracteur **seul** roule bien (essai du 2026-12-02 : 48 km/h, marche arrière, virages) ✅.
**Attelé**, il ne bougeait pas (0.2.0 à 0.3.0), puis on ne pouvait plus y monter : le convoi était **trop lourd**
pour le moteur physique du jeu (chaque roue porte au plus environ 612 kg) et l'origine du tracteur était au ras du
sol. Corrigé en 0.4.0 : tracteur et remorque allégés (1 200 et 400 ; remorque 200 depuis la 0.5.0), origine du tracteur remontée — voir
[Comment ça marche](technique.md#le-convoi-de-larmée) (« Le convoi de l'armée »). **Vu en jeu le 2026-12-03** ✅ : on monte dans le
tracteur attelé, le convoi roule (marche avant, arrière, virages), on le dételle et on le réattelle. Dételée, la
remorque se posait sur deux petites roues de support (idée du joueur), presque à plat ✅, mais elles étaient mal
faites (pneu beige, l'air d'un jouet) ❌. Refait le soir même : **deux béquilles à roues jumelées** aux coins avant
du plateau bas (version A, choisie par le joueur parmi trois), vues en jeu avec les pneus noirs ✅ (« C'est bon, cela fonctionne bien » (essai du 2026-12-03, 19 h)).

**Dételer et atteler** : par le menu radial du véhicule (debout à côté du véhicule), comme une remorque vanilla :
dételer, puis, pour atteler, reculer le tracteur devant la remorque, la sellette sous le col de cygne (à moins d'1
case), les deux à peu près dans le même axe. Dételée, la remorque se pose sur ses deux béquilles à roues jumelées
(0.4.0) ✅.
Un autre véhicule du jeu peut, en principe, s'atteler à la remorque par son attache arrière (le jeu n'a que deux noms
d'attache).

**Si le serveur n'a pas pu les atteler** (le jeu a refusé, voir le journal), les deux véhicules sont posés dételés,
alignés, la sellette sous le pivot : un clic dans le menu du véhicule suffit.

### La remorque qui se décroche toute seule (0.5.3)

*0.6.0 : le message vient dès 50° (65° avant), et au-delà de 75° en avançant (60° en reculant) les freins se serrent ;
la marche arrière est tenue à 10 km/h par le script du tracteur. Le reste de cette section décrit la M-377 de la 0.5.3.*

**Pour le joueur** : comme toute remorque du jeu, la M-377 se décroche après un choc dans l'attelage. Le convoi y
arrive vite : sa remorque est très longue (8,8 cases du pivot à ses roues), et en plein braquage à petite vitesse
l'angle entre le tracteur et la remorque monte sans se stabiliser jusqu'à la butée du lien (90°). En marche arrière
rapide, la remorque se met en travers de plus en plus vite. Depuis la 0.5.3, un message s'affiche au-dessus du
tracteur, chez le seul conducteur :

| Quand | Message |
|---|---|
| en avançant, l'angle passe 65° (à 8 km/h, plein braquage : environ 1,5 s avant la butée) | « La remorque va se décrocher : redressez ! » |
| en marche arrière au-dessus de 10 km/h, dès 15° d'angle | « Reculez doucement : la remorque se met en travers ! » |

Une fois par manœuvre (de nouveau sous 50°, ou en marche arrière sous 8° ou presque arrêté), au plus toutes les 4 s.
Décrochée, la remorque s'attelle de nouveau par le menu radial. **Garez le convoi sur un sol plat et dégagé** : en
partie hébergée, une remorque posée de travers sur un sol encombré (penchée de 3 à 4°) s'est décrochée à l'arrêt, 2 s
après le démarrage du conducteur ; au même endroit, une fois dégagé, elle est restée attelée (0,2°).

**La règle du jeu** (jar 42.22.2, désassembleur) :
- `Bullet.onVehicleConstraintImpulse` ne fait rien sur un serveur (@0-6) : c'est le jeu du joueur qui simule les deux
  véhicules (le conducteur) qui décide ;
- seuil d'impulsion 1 500, ou 500 si un des deux véhicules penche de plus de 36,87° (`getUpVectorDot` ≤ 0,8) ;
- 2 000 ms de grâce après `BaseVehicle.constraintChanged` (l'attelage) ;
- puis `BaseVehicle.breakConstraintOnServer` → commande `vehicle` / `detachTrailerSpontaneous` → `VehicleCommands.lua`
  du jeu (lignes 353-360) : `breakConstraint` chez tout le monde, son `BreakMetalItem` ;
- aussi `BaseVehicle.checkTrailerVerticalAlignment` : remorque penchée de plus de 36,87° ;
- le lien (`add6DofConstraint`) limite le lacet à ±90°, le roulis relatif à ±3° et le tangage à ±45° : en butée, le
  choc casse l'attelage.

**Mesures du 05/12/2026** (banc multijoueur local, serveur dédié) : à 8 km/h, plein braquage à gauche, 60° à 4,3 s,
87° à 6,1 s, remorque décrochée à 6,3-6,4 s (penchée de 23° au choc) ; en marche arrière en braquant, décrochée à
2,4 s. Avec le message : 65° atteint 1,7 s avant le décrochage en avançant ; en marche arrière, message à 15° et
−11 km/h, 1,2 s avant.

**Écarté** : garder l'attelage en relançant sans cesse la grâce du jeu (`constraintChanged` chez le conducteur, toutes
les 30 images). Plus de décrochage, mais en butée vers 85° la remorque claquait d'un coup (retour à 10° en 0,6 s,
pointe à 16 km/h, caisses penchées de 11°). Pas de réattelage automatique non plus : le jeu refuse d'atteler deux
véhicules qui ne sont pas alignés, et une remorque qui se remet en place toute seule surprendrait.

**Le code** : `lua/client/KnoxVisitor/KV_ConvoyWarn.lua` (l'angle vu de dessus, avec les vecteurs avant comme
`BaseVehicle.canAttachTrailer` ; un contrôle toutes les 6 mises à jour du joueur ; `HaloTextHelper.addBadText` ; une
ligne `[KnoxVisitor] convoy: warning …` dans `console.txt`) ; `S.onVehicleCommand` dans `KV_SiteServer.lua` (journal
du serveur) ; banc hors jeu `dev/test_convoi.lua` (8 cas, 10 mutations).

Essai du 2026-12-04 (0.5.1, solo) : tracteur démarré aux fils, conduit jusqu'à 14 km/h environ, en avant et en
arrière, remorque dételée puis réattelée, jamais basculé ; ce que le joueur a vu dans les virages n'est pas noté
([CHANGELOG](../CHANGELOG.md)).
