# Knox Visitor : pour développer

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

L'ancienne section « Pour développer » du README : organisation du dépôt, installation pour tester, bancs d'essai,
commandes qui régénèrent les modèles, les sons et les images.

## Le dépôt

| Dossier / fichier | Rôle |
|---|---|
| `mod/` | le mod tel que le jeu le lit (`Contents/mods/KnoxVisitor/42/…`, `workshop.txt`, `preview.png`) |
| `mod/Contents/mods/KnoxVisitor/42/media/lua/{shared,server,client}/KnoxVisitor/` | le code (`KV_*.lua`) ; `server/` agit seulement sur le serveur et en solo |
| `dev/test_*.lua` | bancs d'essai hors jeu (Lua 5.5), chacun avec `--mutations` |
| `dev/soucoupe/` | soucoupe et camion : sources, découpe en morceaux, contrôles (`refaire.py`) |
| `dev/blender/` | le convoi dans Blender : modèles, textures, `.blend`, rendus (`convoi.py`), mesures ★ et contrôle du script (`convoi_mesures.py`), calibrage de l'export FBX (`calibrage.py`) ; la soucoupe dans Blender : modèles, cuisson, sources, `.blend`, rendus (`soucoupe.py`) |
| `dev/convoi/` | le prototype Python du convoi (histoire, planche avant/après ; n'écrit pas dans le mod) |
| `dev/coeur/` | le Cœur : modèle, texture, icône, image 2D, sons (`fabrique_coeur.py`) |
| `docs/outils/visuels/` | Rayon, charge, papiers (mode d'emploi dans son [README](outils/visuels/README.md)) |
| `docs/outils/lame/` | la Lame : modèles, texture, icône, sons (`assets_lame.py`) |
| `docs/outils/readme/` | images du README, affiche et icône du mod, carte des 9 endroits |
| `docs/outils/zone/` | aperçus de la zone du crash vue comme dans le jeu (cratère, aire, baraque, porte et couloir, camp entier, guérite et mirador), tirés du vrai plan du mod |
| `dev/pz_tiles.py` | lecture des tuiles du jeu |
| `dev/kahlua_limits.py` | compte les variables locales de chaque fonction comme Kahlua (plus de 200 : fichier refusé en mode debug) |
| `dev/cartes/mods_de_carte.py`, `docs/mods_de_carte.md` | mods de carte connus et les endroits du site qu'ils recouvrent (recherche du 2026-12-01) |
| `docs/soucoupe.md`, `docs/coeur.md`, `docs/convoi.md` | fonctionnement et preuves de la soucoupe, du Cœur et du convoi (avec la fiche du modèle Blender) |
| `docs/plan_0.1.md` | cahier des charges de la 0.1.0 (historique : les nombres de zombies ont changé depuis) |

`dev/jdis.py`, un lecteur du bytecode des méthodes du jeu, a été retiré le 17/12/2026 (0.6.1). Les notes, commentaires
et entrées du CHANGELOG plus anciens qui disent « lu avec `dev/jdis.py` » renvoient à cet outil ; le code du jeu se
vérifie maintenant par ses fichiers Lua et scripts, les signatures des classes et les essais en jeu.

Installer pour tester : lien symbolique `~/Zomboid/Workshop/KnoxVisitor` → `mod/`.

Tests : `lua dev/test_site.lua`, `lua dev/test_lore.lua mod/Contents/mods/KnoxVisitor/42/media`,
`lua dev/test_blade.lua`, `lua dev/test_saucer.lua`, `lua dev/test_core.lua`, `lua dev/test_pilote.lua`,
`lua dev/test_balise.lua`,
`lua dev/test_effect.lua mod/Contents/mods/KnoxVisitor/42/media/lua/shared/KnoxVisitor` ; ajouter `--mutations`.
Avant chaque version : `python3 -I dev/kahlua_limits.py mod` (doit finir sans ❌).

## Régénérer les ressources

```sh
blender -b --factory-startup -P dev/blender/soucoupe.py -- tout   # soucoupe : sources, texture, .blend, rendu_cratere/soucoupe.png, ~3 min
python3 -I -B dev/soucoupe/refaire.py --camion      # découpe soucoupe + camion (+ docs/images/*_controle.png), ~1 min
blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --finition=B   # convoi du mod (0.6.0) : FBX, textures, .blend, ~2 min
python3 -I -B dev/blender/convoi_mesures.py         # convoi : KV_Convoy.txt contre les mesures des modèles
python3 -I -B dev/coeur/fabrique_coeur.py           # le Cœur
python3 -I -B dev/cartes/balise.py                  # les points du copilote (KV_BeaconSpots.lua), ~10 s ; --verifier
python3 -I -B dev/son_balise.py                     # le bip de la balise (KV_BeaconBeep.wav)
python3 -I -B docs/outils/lame/assets_lame.py --visuels   # la Lame
# Rayon, charge, papiers : commandes dans docs/outils/visuels/README.md
```

## Régénérer les images du README

`K` = dossier `scripts` du skill pz-mod-docs de l'auteur (outils hors dépôt), `M` = dossier `media` du mod. Les cartes
et les plans ont leurs libellés en français (`x.png`, pour README.fr.md et docs/) et en anglais (`x.en.png`, pour
README.md) :

```sh
K="<dossier scripts du skill pz-mod-docs>"; M=mod/Contents/mods/KnoxVisitor/42/media
X=$M/models_X/KnoxVisitor; T=$M/textures/KnoxVisitor
# camion, Cœur, plans S/M/L, affiche + icône du mod (~2 min) ; cratère et soucoupe : soucoupe.py (Blender)
# fonds Blender de l'affiche et de l'icône (dev/blender/rendus/affiche_fond.png, icone_fond.png, ~10 s) :
blender -b --factory-startup -P dev/blender/soucoupe.py -- affiche
python3 -I -B docs/outils/readme/images_readme.py . docs/images camion coeur plans affiche
python3 -I -B docs/outils/readme/images_readme.py . docs/images plans --lang=en   # plan_site_s/m/l.en.png (README.md)
python3 -I -B $K/render_x.py $X/VisitorRay.x $T/VisitorRay.png docs/images/rendu_rayon.png --views trois --size 640x420 --ss 3 --crop
python3 -I -B $K/render_x.py $X/VisitorRay.x $T/VisitorRay.png docs/images/tourne_rayon.png --turntable 36 --size 320 --ss 2 --ms 70 --colors 256
python3 -I -B $K/render_x.py $X/KV_Blade.x $T/KV_Blade.png docs/images/rendu_lame.png --views trois --size 640x420 --ss 3 --crop
python3 -I -B $K/render_x.py $X/KV_BladeLit.x $T/KV_Blade.png docs/images/rendu_lame_allumee.png --views trois --size 640x420 --ss 3 --crop --glow 0.9
python3 -I -B $K/png_tools.py upscale $M/textures/Item_KV_VisitorRay.png docs/images/icone_rayon.png 4   # idem pour les autres icônes
python3 -I -B $K/png_tools.py sheet docs/images/icones.png $M/textures/Item_KV_{VisitorRay,VisitorRayCharge,VisitorBlade,VisitorCore}.png --cols 4
python3 -I -B $K/png_tools.py sheet docs/images/icones_papiers.png $M/textures/Item_KV_{TVListing1954,PawnTicket,ArmyMemo,JulietReport,VisitorJournal,NameBadge,RadioLog}.png --cols 7
# zone du crash vue comme dans le jeu (zone_cratere.png, zone_aire.png, zone_baraque.png ; sprites des .pack du jeu)
python3 -I -B docs/outils/zone/zone_apercus.py $M docs/images
# la porte grande ouverte et le couloir (zone_entree.png), le camp entier (zone_camp.png), la guérite et le mirador
# (zone_batiments.png) ; véhicules en volumes
python3 -I -B docs/outils/zone/zone_camp.py $M docs/images
# carte des 9 endroits (site_endroits.png) et plan de chaque endroit (site_endroits_A.png … _I.png)
python3 -I -B docs/outils/readme/site_map.py $M $K docs/images/site_endroits
python3 -I -B docs/outils/readme/site_map.py $M $K docs/images/site_endroits --lang=en --sans-plans   # site_endroits.en.png
# carte et plans du butin (ou_trouver*.png) : sous ce bloc
```

Carte des papiers dans le butin, avec `pz_where.py` et `pz_map.py` du même skill :
`pz_where.py --loot $M/lua/server/KnoxVisitor/KV_LoreLoot.lua --json --examples 60 > where.json`, puis un point par
exemple de pièce, par type de lieu et dans cet ordre (les couleurs suivent l'ordre) : pièces `armystorage` et
`controlroom`, « Armée (rapport,note) » ; `policeoffice` et `detectiveoffice`, « Police (rapport) » ; `pawnshop` et
`pawnshopoffice`, « Prêteur sur gages (reçu) » ; `comicstore` et `comicstorage`, « Magasin de BD (programme télé) » ;
`theatre` et `theatrekitchen`, « Cinéma (programme télé) ». En anglais : « Army (report,memo) », « Police (report) »,
« Pawnshop (pawn ticket) », « Comic book store (TV listings) », « Movie theater (TV listings) ». Un point est gardé
s'il est à plus de 20 cases de ceux de son type déjà gardés. Chaque point devient un `--point "x,y,z,<type>"` :

```sh
python3 -I -B $K/pz_map.py --overview --by-label --width 1000 --lang fr --point … --out docs/images/ou_trouver.png
python3 -I -B $K/pz_map.py --overview --by-label --width 1000 --lang en --point … --out docs/images/ou_trouver.en.png
```

La carte du dépôt a 53 points, dont 10 cinémas : aujourd'hui, `pz_where.py` donne en plus le cinéma 12469,1261 (à
25 cases de 12464,1286) ; sans ce point, la commande française refait `ou_trouver.png` à l'octet près. Plans des
adresses (`ou_trouver_<lieu>.png`, docs/ seulement, en français) : `pz_map.py --by-label` sans `--overview`, mêmes
types.

Bandeau de la série Knox des README et vignettes `docs/images/serie/` : `serie_sync.py KnoxVisitor` (même skill) ;
contrôle des README : `check_readme.py . --budget 3500`.

## Les images du dépôt

Rendus et planches de l'ancien README, avec leurs légendes complètes (l'historique des versions qu'elles racontent est
aussi au [CHANGELOG](../CHANGELOG.md)). Ce sont des rendus Blender des modèles du mod à la caméra du jeu, pas des
captures du jeu.

<img src="images/rendu_convoi.png" width="640" alt="Le convoi de l'armée : tracteur 8x8 M1070 et remorque surbaissée M1000 avec la moitié B de la soucoupe et des caisses de l'armée, à côté du pick-up camouflé du jeu">

*0.6.0 : le convoi refait, le tracteur M1070 et la semi-remorque M1000, en camouflage OTAN, avec la
moitié B en long et 9 caisses de l'armée, à côté du pick-up camouflé du jeu pour l'échelle. Avant (0.2.0 à 0.5.11) : le convoi du poste d'écoute, le tracteur M-994 et la remorque surbaissée M-377 avec la moitié B, à côté du
pick-up camouflé du jeu pour l'échelle. 0.4.0 : la moitié B de la remorque en métal terni et sali par la route, et la
tôle larmée un peu assombrie (elle paraissait blanche en jeu). 0.5.0 : le tracteur refait (version B « Peinture
d'époque », camouflage trois tons de l'armée de 1993) et la remorque repeinte comme lui. Rendu Blender des modèles du mod à la caméra du jeu, pas
une capture du jeu. Voir [le convoi en jeu](convoi.md#le-convoi-en-jeu).*

<img src="images/rendu_cratere.png" width="640" alt="La moitié A de la soucoupe cassée, sa structure à nu, une bâche sur un bout, dans un cratère">

*Le cratère du site L : la grande moitié de la soucoupe, cassée net, la structure à nu (membrures, bobines, câbles),
le dôme brisé, une bâche de l'armée tenue par des piquets sur un bout seulement, et les débris vers la glissade ; la
moitié B est sur la remorque du convoi (personnage du jeu de 1,78 m pour l'échelle). 0.2.0 : rendu Blender des modèles
du mod à la caméra du jeu, pas une capture du jeu.*

<img src="images/rendu_soucoupe.png" width="480" alt="Les deux moitiés de la soucoupe cassée, dans le cratère">

*Sites S et M : les deux moitiés et les débris restent au cratère (rendu Blender).*

<img src="images/rendu_camion.png" width="480" alt="Camion militaire et remorque portant la moitié B de la soucoupe">

*Le camion statique de la 0.1.0, avec l'autre moitié sanglée sur le plateau : il reste dans les mondes commencés en
0.1.0, et il sert de repli si le convoi ne peut pas être posé.*

<img src="images/rendu_rayon.png" width="320" alt="Rayon du Visiteur en 3D"> <img src="images/tourne_rayon.png" width="240" alt="Rayon du Visiteur qui tourne">

*Le Rayon du Visiteur, « la Goutte » : alliage gris terne, fenêtre de verre fumé sur une bobine verte, bagues de
cuivre oxydé.*

<img src="images/rendu_lame.png" width="420" alt="Lame du Visiteur éteinte (poignée)">

<img src="images/rendu_lame_allumee.png" width="420" alt="Lame du Visiteur allumée, lame vert pâle">

*La Lame du Visiteur, éteinte (une poignée de métal terne cerclée de cuivre) puis allumée (lame vert pâle).*

<img src="images/rendu_coeur.png" width="160" alt="Cœur du Visiteur en 3D">

*Le Cœur du Visiteur, « l'Orbe » : un globe de verre fumé vert-gris dans une cage de cuivre, sur un socle de métal
(90 cm de haut). La lueur verte au centre est peinte : il n'éclaire pas.*

<img src="images/icones.png" width="444" alt="Les quatre icônes des objets du Visiteur">

*Icônes d'inventaire : Rayon, charge du Rayon (interne, voir [technique.md](technique.md#le-rayon-du-visiteur)), Lame, Cœur.*

Tous les visuels suivent l'esprit graphique du jeu : couleurs sourdes, métal usé, rien qui brille sauf une vraie
lumière.

## Image Workshop (`mod/preview.png`)

Carré 512 × 512 au style de la série Knox (gabarit B, réclame pulp de 1954), comme les bannières des README. Il est
fait par `make_bannieres.swift`, l'outil de bannières du skill `pz-mod-docs` de l'auteur (hors dépôt), à partir de
l'image du mod : `CARRES=1 <binaire> <sortie>`, lancé depuis le dossier du script (il charge ses polices), puis
`B/<clé>_512.png` copié en `mod/preview.png`. Les scripts d'images du dépôt ne l'écrivent pas.
