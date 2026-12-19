# La soucoupe V2 « La Brisée » et le camion remorque en modèles de sprite (lot « soucoupe », 0.1.0 ; refaite dans Blender en 0.2.0)

La soucoupe et le camion remorque du poste V1 sont des objets du monde, un par case : chaque objet porte une tuile
vanilla (pour la collision) et un modèle 3D donné par `IsoObject:setSpriteModelName("KnoxVisitor.<morceau>_r<rotation>")`.
Essai en jeu du 30/11 (commit d649371, solo, -debug) : la soucoupe s'affiche comme `rendu_v2.png`, sans raccord
visible ; la coque bloque le passage ; les rotations 90, 180 et 270 marchent. Le camion n'est pas encore essayé (⏳).

## 0.7.0 : l'ovni « Inventoriée » et une texture par morceau

**Pourquoi.** Demande du joueur du 19/12/2026 : améliorer l'ovni avec Blender, la moitié A du cratère et la moitié B
de la remorque. Un essai en jeu avec les réglages par défaut a montré d'abord une soucoupe floue : le jeu réduit les
textures des objets du monde à 256 px (option `maxTextureSize=1` ; 2 = 512, 3 = 1 024, 4 = 2 048) et celles des
véhicules à 512 px (`maxVehicleTextureSize=2`). La grande texture de 1 024 px de la soucoupe tombait à 256 : la moitié
A n'avait plus qu'environ 17 pixels par mètre, la moitié B 12 ; sur la remorque, le carré de 512 px de la moitié B
tombait à 256 avec l'atlas. Une page de choix montrait trois versions à côté de la 0.6.9, chacune avec cette « base
commune » : A « Nette » (peinture seule), B « Lisible » (A + anneaux de tôle, bord gris acier, hublots cerclés, cordons
de soudure, rivets, spires des bobines, cuits du modèle détaillé), C « Inventoriée » (B + ce que l'armée a fait de
l'épave). Choix du joueur : **C**, avec la base commune.

**Ce qui change.**
- `soucoupe_formes.py` (`OVNI = "C"`, `detaillee()`, `inventoriee()`) : en C, la moitié A a un panneau découpé pour
  analyse dans le dessus (`sample_cutter`, prisme ôté de la peau du haut) ; le modèle détaillé a les cadres des
  hublots, les cordons de soudure, les rivets et les spires (`details`), et les pochoirs (`markings` : « J 07 » et
  « 07 » sur A, « J 08 » et « 08 » sur B, police `font5x7`, lettres tournées vers le centre, posés seulement sur la
  peau qui reste ; deux étiquettes jaunes sur les bobines) : tout est cuit dans la texture.
- `soucoupe.py` : `--ovni=0|A|B|C` (défaut C ; 0 = la soucoupe de la 0.6.9) choisit les formes et les couleurs
  (`VERSIONS`) ; en C, `army_survey` pose autour de A huit piquets à ruban et le cordon qui les relie (3,55 m de
  l'axe de A, jamais devant la bâche ni sur la place de B) et un panneau découpé posé au sol. La peinture à 2 048 px
  (avant sa réduction à 1 024) est gardée dans `sources/soucoupe_2048.png`.
- **Une texture par morceau** (`dev/blender/soucoupe_textures.py`, lancé par `refaire.py` après la découpe) : chaque
  morceau du cratère et de la moitié B du camion statique a sa texture, `textures/KnoxVisitor/Saucer/<morceau>.png`, de
  64, 128 ou 256 px selon sa surface : jamais réduite par le jeu. Les îles d'uv du morceau sont rangées en rangées
  (3 px de marge) et leurs pixels repris de la peinture à 2 048 px ; ses uv dans le .x sont récrites. Mesures par
  morceau dans `dev/soucoupe/textures_morceaux.json`. `Saucer.png` n'est plus dans le mod.
- **La remorque** : la moitié B n'est plus dans la caisse : elle est le modèle `KV_ConvoySaucer` de la pièce cachée
  `KV_CargoSaucer`, avec sa texture de 512 px (voir `docs/convoi.md`, 0.7.0).

## 0.2.0 : la soucoupe refaite dans Blender

**Pourquoi.** Sur les captures du joueur (01/12/2026, site L, endroit I, rotation 180), la moitié A du cratère
ressemblait à **une soucoupe entière** sous un drap froissé percé d'un trou noir : la bâche (dans le groupe D) couvrait
aussi la place vide de la moitié B, partie sur la remorque, et la cassure regardait de l'autre côté. Le joueur : « il y
a une moitié de soucoupe sur le camion, il ne peut rester que l'autre moitié sur le sol ». Règle du joueur : les
modèles 3D se font dans Blender (fiche `blender.md` du skill de documentation de l'auteur).

**Ce qui est gardé** : le design choisi (V2 « La Brisée », version « Sous la bâche »), les mesures de la coque (6,1 m,
profils `PROF_*` de `make_saucer.py`), les poses des deux moitiés dans la scène (A tournée de 195°, B relevée sur sa
tranche ; A un peu plus penchée, 12° au lieu de 9° ; B relevée de 20° au lieu de 24°, sinon trop haute pour le tampon
des blocs), la palette « Sous la bâche », la chaîne de découpe (`refaire.py`), les noms des morceaux, le code Lua.

**Ce qui change** (`dev/blender/soucoupe_formes.py`) :
- **la cassure se lit de partout** : la peau du dessus est arrachée sur une bande de 0,3 à 1 m le long de la cassure ;
  de haut, on voit la structure (10 membrures percées, pont des machines en caillebotis, anneau de cuivre dont les bouts
  dépassent, bobines, câbles qui pendent), même quand la cassure tourne le dos à la caméra ; dents de tôle arrachée,
  plaques retroussées et bouts de membrures tordus font une couronne dentelée ; le dôme de A est brisé (verre en dents
  de scie plus haut du côté du corps, armature tordue, cabine ouverte avec le socle vide du cristal) ; B garde un
  chicot ; chaque bord déchiré montre l'épaisseur de la tôle ;
- **deux déchirures** dans la peau de A (une dans B), du côté du corps : on voit l'intérieur par le trou depuis les
  rotations où la cassure est de dos ;
- **la bâche ne couvre plus qu'un bout de A** (simulation de tissu de Blender sur un volume plein de la moitié,
  retenue du côté du dôme, le reste glisse par-dessus le bord jusqu'au sol), tenue par des piquets, des cordes et deux
  sacs de sable ; elle appartient au groupe A : plus rien ne flotte à la place de B ;
- **les débris** (groupe D) traînent de la cassure vers la glissade (nord-ouest du monde en rotation 0) : halo de
  cuivre et cristal mort, plaques de coque tordues, éclats du dôme, une bobine ; des éclats et un faisceau de câbles
  tombés devant la cassure sont dans le groupe A ;
- **la coque est usée et sale** : panneaux et joints, hublots, teinte par panneau, crasse en plaques, terre en bas,
  suie et tôle brûlée près de la cassure et des déchirures, usure des arêtes, occlusion cuite ;
- **la moitié B est la même partout** : au cratère des sites S et M, sur le plateau du camion statique (`demi_b.py` relit
  `sources/moitie_b.x`) et sur la remorque du convoi (`convoi_remorque.half_b()` lit `demi_b_v1.x`) ; même maillage,
  même carré de texture.

**Une commande par étape** :

```
blender -b --factory-startup -P dev/blender/soucoupe.py -- tout          # modèles, cuisson, sources, .blend, rendus (~3 min)
python3 -I -B dev/soucoupe/refaire.py --camion [--mutations]            # camion et sa moitié B, découpe, banc, contrôles (~2 min)
blender -b --factory-startup -P dev/blender/convoi.py -- remorque        # la remorque du convoi avec la nouvelle moitié B (~20 s)
blender -b --factory-startup -P dev/blender/soucoupe.py -- affiche       # fonds de l'affiche et de l'icône du mod (~10 s)
python3 -I -B docs/outils/readme/images_readme.py . docs/images affiche  # titre, poster.png, preview.png, icon.png
```

`soucoupe.py -- modeles` sans les rendus ; `-- rendus --avant=<dossier>` refait aussi les images avant/après (hors du
dépôt, à partir des anciennes sources copiées dans `<dossier>/avant/`).

**Le modèle Blender** (`dev/blender/soucoupe.py`, `soucoupe_formes.py`, `soucoupe_rendus.py`, `soucoupe.blend`) :

| Étape | Comment |
|---|---|
| Coque | profils de la V2 tournés autour de l'axe (`revolve`), épaisseur de 3 cm (modificateur Solidify), coupés par des solides booléens exacts (cassure en S avec des dents de 4 à 35 cm, la même ligne pour A et B : leurs bords se répondent ; bande arrachée ; déchirures) |
| Deux niveaux | modèle du jeu (28 à 32 segments) et modèle détaillé (144 segments, biseaux de 8 mm, bosses de ±7 mm) bâtis par les mêmes fonctions et les mêmes lignes de cassure : la cuisson tombe juste |
| Bâche | `Cloth` (28 x 24 mailles, 110 images) sur un volume plein de A et le sol ; jeu = maillage simulé allégé (Decimate), détaillé = simulé lissé |
| Faces cachées | la caméra du jeu regarde d'en haut à 30° : une face dont la normale descend à plus de 60° sous l'horizontale n'est jamais vue, quelle que soit la rotation ; enlevées (dessous des peaux, ventre ; pour B, dans ses deux poses : cratère et plateau) ; les faces fines (bâche, lèvres) restent en double face |
| Sol | A est enfoncée de 12 cm et coupée au sol ; la copie de B du cratère aussi (`moitie_b.x` garde le ventre entier) |
| Uv | Smart UV Project, densité égale, îles de l'intérieur réduites (vues seulement par les trous) ; texture 1 024 x 1 024 : coque de A à gauche (512 x 1 024), bâche, piquets, éclats et débris D en bas à droite, **moitié B en haut à droite (512 x 512)** : la remorque du convoi reprend ce carré tel quel |
| Cuisson | Cycles, du détaillé vers le léger, à 2 048 px : couleur (nœuds : panneaux, joints, hublots, isolant, caillebotis, trous d'allègement, spires, toile), occlusion ambiante (avec le sol pour A et D), arêtes, normales et hauteur, distance à la cassure (attribut `kv_cut`), bruits ; puis peinture « esprit du jeu » (`paint`, `style-pz.md` § 5) et réduction à 1 024 px |
| Normales des sommets | faces lisses, arêtes vives au-delà de 40° (le jeu éclaire par les normales des sommets) |
| Export | petit exporteur `.x` dans `soucoupe.py` (`write_x`), au format des sources : repère des sources (x est, y haut, z sud ; Blender x, y, z = x, -z, y), faces vers l'extérieur, faces doubles retournées, uv avec v = 0 en haut |

Mesures (`dev/blender/soucoupe_infos.json`) :

| | 0.1.x (Python) | 0.2.0 (Blender) |
|---|---|---|
| Triangles des sources A / B / D | 1 446 / 1 122 / 1 459 (4 027) | 2 710 / 1 746 / 250 (4 706) |
| Morceaux A / B / D, triangles après découpe | 26 / 26 / 56 = 108 ; 8 385 | 33 / 25 / 12 = 70 ; 8 938 |
| Camion statique et sa moitié B | 85 morceaux (58 + 27) sur 62 cases | 83 morceaux (60 + 23) sur 61 cases |
| Remorque du convoi (avec la moitié B et ses roues) | 1 763 (moitié B 1 039) ; boîte x ±1,725, haut 2,66 | 2 452 (moitié B 1 730) ; boîte x ±1,655, haut 2,64 |
| Texture | 512 x 512 | 1 024 x 1 024 (A 69 px/m, B 46, débris 132 ; la remorque garde 1 024 x 512) |
| `pz_style.py mesure --type=rendu` (cratère, soucoupe entière, remorque) | 100, 100, 100 | 100, 100, 100 |

**Les cases** (`sources.json`, rubrique « calage ») : la découpe garde le calage de la grille de la 0.1.x (soucoupe :
est +0,2, sud +0,1, centre de la scène en 0, 0 ; camion : est -0,1, sud -0,4) : les places des groupes (A -2, +2 ;
B +1, -3) et le pare-chocs du camion (case 0, +9) ne bougent pas. Les emprises, elles, suivent les nouvelles formes :
A + B + D = 61 cases comme avant (10 nouvelles, 10 libérées) ; A 33 cases (la bâche et ses piquets à l'ouest, les
éclats devant la cassure), B 25, D 12 au lieu de 56 (sans la bâche, de la cassure vers la glissade) ; 34 cases
bloquantes au lieu de 33. Le plan du site les lit dans les données (`KV_SaucerData.lua`) : `test_saucer` (18 cas, 69 mutations) et
`test_site` (41 cas, 246 mutations) passent sans changement.

**La rotation 180 (et 270).** Le site tourne avec l'endroit (S : 0 ; W : 90 ; N : 180, endroits B et I ; E : 270,
endroits A, C et F). Si la moitié A tournait avec lui, on verrait en 180 et 270 le dos de la moitié : la cassure se
lirait par le dôme ouvert, les déchirures, la couronne dentelée et la bande arrachée vue de haut, mais pas la coupe
elle-même. Depuis la 0.2.0, en taille L (cratère sans B), la moitié A garde toujours la rotation 0 (sa coupe regarde le
sud-est, la caméra) et sa place reste tournée avec le site ; les débris D sont hors du disque de A (3,25 m autour de son
axe), donc rien ne se croise dans aucune rotation. Code : `KV_Saucer.lua` (`Saucer.groupRot`, utilisé par `placePair`
et `footprintPair`), `KV_SitePlan.lua` (`stepReserved` : rotation propre au groupe), `test_saucer` et `test_site`
(pièces attendues de A en rotation 0, 5 mutations).

## Refaire tous les modèles découpés : une commande

```
python3 -I -B dev/soucoupe/refaire.py [--camion] [--seuil=0.40] [--mutations] [--sans-controle]
```

Elle découpe la soucoupe et les props depuis `dev/soucoupe/sources/`, écrit tout ce qui va dans le mod (morceaux .x,
textures, scripts, données Lua), fait la texture de chaque morceau de la soucoupe (0.7.0 : Blender, sans fenêtre,
`dev/blender/soucoupe_textures.py` ; Blender pris dans `$BLENDER`, le `PATH` ou `/Applications/Blender.app`), lance le banc (`lua dev/test_saucer.lua`, et ses mutations avec `--mutations`) et
refait les deux images de contrôle (`docs/images/soucoupe_controle.png`, `docs/images/props_controle.png`) ; elle
s'arrête si plus de 0,05 % des pixels diffèrent entre les sources et les morceaux recollés (0.7.0 ; avant : un seul
pixel. Les textures par morceau sont rééchantillonnées : un pixel de bord d'île peut passer le seuil). Environ une minute ; deux passages donnent
les mêmes octets.

**Sources** (`dev/soucoupe/sources/`, liste dans `sources.json`) :

| Fichier | Contenu |
|---|---|
| `soucoupe_A.x`, `soucoupe_B.x`, `soucoupe_D.x` | la soucoupe, un fichier par groupe (A grande moitié au dôme fendu avec sa bâche, B moitié relevée, D débris au sol), tous dans le repère de la scène entière (A + B + D = la scène du rendu) ; 0.2.0 : écrits par `dev/blender/soucoupe.py` |
| `moitie_b.x` | la moitié B seule, dans son repère (équateur à y = 0, cassure le long de x tournée vers +z, corps vers -z) : lue par `demi_b.py` |
| `soucoupe.png` | la texture de la soucoupe, 1 024 x 1 024 (son carré du haut à droite est repris par la remorque du convoi) ; jusqu'à la 0.6.9, copiée dans le mod (`textures/KnoxVisitor/Saucer.png`) |
| `soucoupe_2048.png` | 0.7.0 : la même peinture à 2 048 x 2 048, d'où `soucoupe_textures.py` tire la texture de chaque morceau (cratère et moitié B du camion) |
| `camion_v1.x`, `camion_v1.png` | le camion du poste V1 → `textures/KnoxVisitor/TruckV1.png` |
| `demi_b_v1.x` | la moitié B sanglée sur le plateau, dans le repère du camion |
| `sources.json` | groupes de la soucoupe et calage de sa grille ; pour chaque prop : ses parties (`.x`, texture source, nom de texture dans le mod), `avant` = X, Z du milieu du pare-chocs avant, et calage de sa grille |

**Règles pour une nouvelle version** (style refait, etc.) :
- repère des sources = celui des constructeurs et des rendus choisis : mètres, +X est, +Y haut, +Z sud, vu du
  sud-ouest ; origine au sol ; rien sous y = 0 ; un seul maillage et une seule matière par fichier ;
- faces vers l'extérieur (normale du fichier = sens des sommets, volume signé positif, comme les .x vanilla) ;
  les surfaces fines (sangles, fanions, éclats, bâche) en double face ; uv dans 0..1, v = 0 en haut de la texture ;
- **la soucoupe** (0.2.0) : changer `dev/blender/soucoupe.py` ou `soucoupe_formes.py`, relancer le script Blender, puis
  `refaire.py --camion` (le camion refait ses sangles par-dessus la nouvelle moitié B) et `convoi.py -- remorque` ;
  `make_saucer.py` ne sert plus que d'outils (rotations, écriture des .x, police) au camion et à la découpe ;
- **texture du camion** : elle est peinte par `make_camion.py` (style « esprit du jeu » du 2026-12-01 : olive mat
  passé, délavé, éclats d'apprêt, rouille aux arêtes et en bas, boue, AO peinte, grain ; pochoirs ternis, feux
  éteints, fanions rouge sombre) ; `python3 -I -B dev/soucoupe/make_camion.py 1 dev/soucoupe/sources --texture`
  réécrit `camion_v1.png` seule (le `.x` ne bouge pas), puis `refaire.py` ;
- **le camion a changé** (`make_camion.py`) : `refaire.py --camion` (ancien nom : `--depuis-constructeurs`) réécrit
  `camion_v1.x`, `camion_v1.png`, `demi_b_v1.x` et `sources.json` ;
- **nouveau prop** : l'ajouter dans `sources.json` (rubrique `props`), il est découpé et décrit dans
  `KV_PropsData.lua` ; le banc et l'image de contrôle sont à étendre pour lui.
Le quart de tour (caméra du jeu au sud-est) et le miroir vers le repère du jeu sont faits par la découpe : les
sources restent dans le repère des rendus.

## Fichiers

| Fichier | Rôle |
|---|---|
| `mod/.../42/media/lua/server/KnoxVisitor/KV_Props.lua` | moteur commun (`KnoxVisitor.PropEngine` : tuiles, marques, envoi aux joueurs, nettoyage) et `KnoxVisitor.Props` |
| `mod/.../42/media/lua/server/KnoxVisitor/KV_Saucer.lua` | `KnoxVisitor.Saucer`, commande de debug, protection contre la masse (serveur) |
| `mod/.../42/media/lua/server/KnoxVisitor/KV_SaucerData.lua`, `KV_PropsData.lua` | générés : cases, collision, place des groupes, pare-chocs et sens de marche |
| `mod/.../42/media/lua/client/KnoxVisitor/KV_SaucerClient.lua` | sous-menu « Saucer » du menu commun [KV debug] (`KV_DebugMenu.lua`), curseur de la masse, réponse du serveur |
| `mod/.../42/media/scripts/KnoxVisitor/KV_Saucer{A,B,D}.txt`, `KV_PropTruckV1.txt` | générés : un `model` et quatre `spriteModel` (0, 90, 180, 270) par morceau |
| `mod/.../42/media/models_X/KnoxVisitor/Saucer/*.x` | générés : 79 morceaux en 0.7.0 (A 42 avec les piquets et le cordon, B 25, débris D 12) ; 70 de la 0.2.0 à la 0.6.9 ; 108 en 0.1.x |
| `mod/.../42/media/models_X/KnoxVisitor/Props/TruckV1/*.x` | générés : 83 morceaux (camion 60, moitié B 23) sur 61 cases ; 85 sur 62 en 0.1.x |
| `mod/.../42/media/textures/KnoxVisitor/Saucer/*.png` | 0.7.0, générées : une texture par morceau de la soucoupe et de la moitié B du camion (64 à 256 px) ; avant, une seule `Saucer.png` |
| `mod/.../42/media/textures/KnoxVisitor/TruckV1.png` | copiée des sources |
| `dev/blender/soucoupe_textures.py`, `dev/soucoupe/textures_morceaux.json` | 0.7.0 : les textures par morceau et leurs mesures |
| `dev/blender/soucoupe.py`, `soucoupe_formes.py`, `soucoupe_rendus.py` | 0.2.0 : la soucoupe dans Blender (formes, cuisson, peinture, export des sources, rendus) ; `soucoupe.blend` (modèles du jeu texturés et détaillés), `soucoupe_infos.json` (mesures) |
| `dev/soucoupe/refaire.py` | **la commande** de la découpe |
| `dev/soucoupe/decoupe_soucoupe.py`, `decoupe_props.py` | découpe (bibliothèque et commandes seules) |
| `dev/soucoupe/sources_depuis_constructeurs.py` | camion et sa moitié B (`make_camion.py`, `demi_b.py`), `sources.json` |
| `dev/soucoupe/controle_soucoupe.py`, `controle_props.py` | images de contrôle |
| `dev/test_saucer.lua` | banc hors jeu (19 cas, 73 mutations ; 0.7.0 : texture de chaque morceau carrée, au plus 256 px, et les noms des morceaux posés par les versions d'avant gardés), `--placements` pour les images |
| `dev/soucoupe/make_saucer.py`, `make_camion.py`, `demi_b.py`, `rendu3d.py`, `scene.py`, `mannequin.py`, `toile.py`, `font5x7.py` | constructeur du camion, moitié B posée sur son plateau (relue dans `moitie_b.x`), moteur de rendu maison des images de contrôle ; `make_saucer.py` : l'ancienne soucoupe en Python (0.1.x), gardée pour ses outils |

## Interface pour le lot « port »

- `KnoxVisitor.Saucer.place(half, x, y, z, rot)`, `footprint(half, rot)`, `placeOne(half, x, y, z, rot, sx, sy)` :
  groupes `"A"`, `"B"`, `"D"`.
- **Le cratère du site L = moitié A + débris, sans B** : `KnoxVisitor.Saucer.placeCrater(x, y, z, rot)` (centre de la
  scène en x, y ; mêmes places que dans le rendu, l'endroit de B reste vide) ; ou
  `placePair(x, y, z, rot, { "A", "D" })` ; cases : `footprintPair(rot, { "A", "D" })`.
  `placePair(x, y, z, rot)` sans liste pose toujours A + B + D.
- **Le camion remorque avec la moitié B** : `KnoxVisitor.Props.place("truckV1", x, y, z, rot)` (case centre),
  `footprint`, `placeOne` (0, 1 ou 2 objets par case), `heading(name, rot)`, `rotFor(name, heading)`,
  `frontOffset(name, rot)` et `placeFront("truckV1", fx, fy, z, heading)` : pare-chocs avant sur la case (fx, fy),
  sens de marche `"N"`, `"E"`, `"S"` ou `"W"` (comme `front` et `heading` de `bases.lua`). Rotation 0 : l'avant
  regarde le sud, côté conducteur à l'est ; 90 : l'ouest ; 180 : le nord ; 270 : l'est.
- Marques : `KV_site = true` partout ; `KV_saucer = "A" | "B" | "D"` ou `KV_prop = "truckV1"`. Reposer au même
  endroit ne double rien ; la soucoupe et le camion ne s'effacent pas l'un l'autre ; `Saucer.clear` et `Props.clear`
  n'enlèvent que les leurs.

## Ce que fait le jeu (42.22.2, classes du jar lues avec `jdis.py`)

- **Bloc `spriteModel`** (`SpriteModel.Load`) : `modelScript`, `translate`, `rotate`, `scale` sont lus sans test
  (obligatoires) ; `translate` et `rotate` sont coupés par `split(" ")` : trois nombres séparés par **un** espace.
  `SpriteModels.fromScriptManager` relie un bloc nommé `<jeu>_<entier>` à la tuile de ce nom : nos noms finissent
  par `_r0`, `_r90`… (pas un entier).
- **Nom du modèle sur l'objet** : `IsoObject.getSpriteModel` lit `spriteModelName` d'abord, seulement si l'objet a une
  tuile (sinon il n'est jamais résolu) ; le nom est sauvé avec l'objet et envoyé par `transmitCompleteItemToClients`.
- **Où il est dessiné** : `IsoObject.render` appelle `renderModel(x + 0,5, y + 0,5, z)` (centre de la case) et ne
  dessine pas la tuile si le modèle est prêt ; s'il manque, la tuile 2D s'affiche. Décalage vertical : seulement si
  la tuile a `IsSurfaceOffset` (pas `boulders_0`).
- **Chaîne de transformation** (`IsoObjectModelDrawer.renderMain` @676-807, `FBORenderChunkCamera.pushModelViewMatrix`,
  `FBORenderItems$ChunkCamera.Begin`) : `translate(-tx/1,5, ty/1,5, tz/1,5)`, `rotateXYZ(rx, -ry, rz)`,
  `scale(ModelScript.scale)` (`undoCoreScale = true` : x 2/3, `ModelScript.Load` @460-476), `scale(spriteModel.scale)` ;
  caméra : `scale(-1,5, 1,5, 1,5)` et rotations Y qui s'annulent sauf une demi-tour, soit `diag(1,5 ; 1,5 ; -1,5)`.
  Résultat : `translate` x = est, z = sud, en cases ; maillage chargé : **+X = ouest, +Y = haut, +Z = sud**,
  1 unité = 1 case (1 étage = 2,449).
- **Preuves de ce repère** dans les données vanilla (`media/spriteModels.txt`) :
  - rampe `ramps_01` (`ramp20.glb`, segment *k* à z = -(k-1) dans le fichier) : le `translate` annule exactement la
    place du segment dans les quatre orientations, avec le z du .glb retourné au chargement et `rotateY` de JOML ;
  - radios `appliances_radio_01_0..3` (`Facing` S, E, N, W) : poussées de 0,14 à 0,25 case vers le mur de dos
    (translate z négatif = nord pour Facing S, x négatif = ouest pour Facing E) et tournées de 180, -90, 0, 90 :
    seul « +X = ouest » met la face avant du bon côté pour E et W.
- **Fichiers .x** : `FileTask_LoadMesh.loadX` passe par assimp avec `MAKE_LEFT_HANDED` (comme .glb et .fbx) ;
  l'importeur .x d'assimp passe le fichier en repère direct, le jeu le remet en repère indirect : les coordonnées du
  .x sont celles du jeu. Sens des faces : normale géométrique (produit vectoriel direct) = normale du fichier, comme
  **tous** les .x vanilla contrôlés (24 fichiers d'armes et d'objets, 92 à 100 %) et nos 62 morceaux.
  `mesh = fichier|nom` existe aussi pour les .x (`ProcessedAiScene.findMesh`), mais un fichier par morceau est
  plus sûr.
- **Caméra du jeu** : au **sud-est**, elle regarde le nord-ouest (`IsoUtils` : écran x = (x - y) * 32, écran
  y = (x + y) * 16 ; capture du site 0.3.0 : le sillon tracé vers le nord-ouest (-k, -k) monte tout droit à l'écran).
  Les rendus choisis (`rendu_v2.png`) sont vus du sud-ouest : la découpe tourne la scène d'un quart de tour pour que
  le jeu la montre comme le rendu (et que le reflet peint du dôme regarde la caméra).
- **Taille** : un morceau ne sort jamais de sa case, donc jamais du tampon de son bloc de 8 x 8 cases ; hauteur
  maximale 2,5 étages, soit environ **6,12 unités du jeu** (le tampon d'un bloc d'un étage laisse 2,5 étages
  au-dessus du sol, `extraHeightForJumboTrees` ; un étage = 2,449 unités, la valeur par laquelle le jeu divise une
  hauteur pour trouver l'étage : `BaseVehicle.getDebugZ`, `PathFindBehavior2.pathToVehicleSeat`). Au-delà, le jeu
  coupe le dessin. (Jusqu'à la 0.4.0, cette ligne donnait par erreur 2,46 m.)

## Tuiles et collision

- Case bloquante (`solid` dans les données, coque sur au moins 40 % de la case) : **`boulders_0`** — `solidtrans`,
  `BlocksPlacement`, `IsLow`, `Surface = 12` sans `IsSurfaceOffset`, pas de `CustomName` (ni minerai
  `IsoObject.isOre`, ni « ramasser » `ISPickUpGroundCoverItem`), pas `IsMoveAble`, pas de conteneur, ininflammable.
- Case libre (bords fins, débris) : **`street_decoration_01_48`** — seulement `MaterialType`.
- Écartées : `camping_04_*` (invisibles mais `IsMoveAble` + `CustomItem` : on ramasserait une tente),
  `floors_burnt_01_1/2` (cendres : `ISClearAshes` les balaie), `boulders_8..15` (`CustomName` : ramassables),
  `vegetation_farming_*`, `d_generic_*` (`canBeRemoved`), `boulders_36..39` (pas d'image dans les .pack).
- La masse ne casse pas un morceau : `ISDestroyCursor.canDestroy` (joueur) et `ISDestroyStuffAction.isValid`
  (serveur) refusent les objets marqués `KV_saucer` ou `KV_prop`.
- Camion : une case peut porter deux morceaux (camion + moitié B) ; une seule de leurs deux tuiles bloque.

## Multijoueur

| Quoi | Qui |
|---|---|
| Poser, enlever les morceaux | serveur (`server/` s'arrête chez les joueurs) ; `transmitCompleteItemToClients`, `transmitRemoveItemFromSquare` |
| Voir la soucoupe | chaque joueur (objet reçu avec son nom de modèle et sa ModData) |
| Commande de debug | le joueur demande (`sendClientCommand`, aussi en solo : `SinglePlayerClient` -> `SinglePlayerServer` -> `OnClientCommand`) ; le serveur accepte si `getDebug()` ou `Capability.UseBrushToolManager`, case à 40 cases au plus du joueur, rotation 0/90/180/270 ; actions : scène, cratère (A + D), une moitié, camion `truckV1`, nettoyage |

## Essai en jeu

Fait le 30/11 pour la première soucoupe (rotation 0, puis 90, 180, 270 ; la coque bloque). 0.2.0, soucoupe refaite
dans Blender (⏳) : au site L de chaque rotation (endroits G ou H : 0 ; D ou E : 90 ; B ou I : 180 ; A, C ou F : 270),
la moitié A se lit-elle comme une moitié cassée ? la bâche reste-t-elle sur son bout ? pas de trou (face
manquante) vu de la caméra du jeu, pas de morceau qui clignote, débris vers la glissade ; aux sites S et M, les deux
moitiés ; la moitié B sur la remorque du convoi et sur le camion statique ; `console.txt` sans erreur de modèle.
À faire aussi (⏳) :
1. Lancer avec `-debug`, partie solo, sur un terrain plat et dégagé d'au moins 20 x 8 cases (parking, champ).
2. Clic droit au sol, à 6 ou 7 cases du personnage : **[KV debug] > Saucer** > *Place army truck with half B here,
   rotation 0*. Attendu : le camion vert olive et sa remorque comme `rendu_camion_v1.png`, l'avant vers le bas à
   gauche de l'écran (le sud), la moitié B sanglée sur le plateau ; le personnage dit « … (85 pieces) ». On ne
   passe pas à travers le camion.
3. Essayer les rotations 90, 180 et 270 (le camion tourne dans le sens des aiguilles).
4. *Place crater (half A + debris) here* : la moitié au dôme fendu et les débris, sans l'autre moitié.
5. *Remove saucer pieces near here* enlève tout (soucoupe et camion) dans un rayon de 16 cases.
6. À signaler : rochers (`boulders_0`) ou panneaux tombés à la place d'un morceau (modèle non trouvé), raccords
   visibles, sangles jaunes qui clignotent sur la coque (elles la touchent presque), haut du camion coupé,
   `console.txt` (lignes `[KnoxVisitor] saucer:` et `[KnoxVisitor] props:`).
