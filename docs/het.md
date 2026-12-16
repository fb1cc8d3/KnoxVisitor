# Refonte du convoi : M1070 HET + M1000 (fiche de mesures, 13/12/2026)

> **État au 14/12/2026 : ce plan a été mené** dans la 0.6.0 (publiée sur GitHub le 16/12/2026). Le convoi
> d'aujourd'hui, ses essais en jeu et ce qui a changé par rapport à ce plan :
> [convoi.md, La refonte de la 0.6.0](convoi.md#la-refonte-de-la-060). Changé depuis : la moitié B est posée **en long**
> (choix du joueur du 14/12/2026, version B), pas en travers ; la cage et les chapeaux sont retirés ; le tracteur fait
> 9,185 m (cotes du M1070A0). La colonne « Aujourd'hui (M-994) » du tableau ci-dessous est l'ancien convoi (0.5.11).

Le joueur a demandé un rework complet du camion et de la remorque d'après deux maquettes Takom au 1/72 (M1070 &
M1000, 70 t tank transporter). Ce fichier est l'**étape 1** : les mesures et le plan. Aucune ligne de code n'est encore
changée ; tout ce qui suit est à faire.

Sources des formes : photos de boîtes Takom 5021 et 5002 (M1070 seul, et M1070 + M1000 portant un bulldozer D9R),
regardées le 13/12/2026. Rien n'est copié : ce sont des cotes publiques et une silhouette, comme le veut la règle du
dépôt (« formes inventées, rien n'est repris d'un véhicule réel, d'un jeu ou d'un mod ») — ici la silhouette est celle
d'un véhicule réel de 1992, ce que le joueur a explicitement demandé.

## Pourquoi 1993 tient

Le M1070 HET est entré en service en **1992**. Le site du crash est daté du 4 juillet 1993 : le véhicule est
d'époque, il n'y a pas d'anachronisme à corriger.

## Cotes réelles et cotes du jeu

Une case de Project Zomboid vaut 1 m ; les cotes se lisent donc directement en cases.

| | Réel | En cases | Aujourd'hui (M-994) |
|---|---|---|---|
| Tracteur, longueur | 9,10 m (avec treuil) | **9,10** | 6,52 |
| Tracteur, largeur hors tout | 2,59 m | **2,59** | 2,16 |
| Tracteur, hauteur de cabine | 3,00 m | **3,00** | 2,55 |
| Remorque M1000, longueur | 14,63 m | **14,63** | 10,55 |
| Remorque, largeur du tablier | 3,05 m | **3,05** | 2,00 |
| Ensemble attelé | ~23,7 m | **~23,7** | ~17 |

### Essieux

- **M1070** : 4 essieux. Deux à l'avant (directeurs, très rapprochés : 1,42 m entre eux), deux à l'arrière (1,42 m).
  Pneus 16.00 R20 (49 pouces) : rayon **0,62 m** contre 0,46 aujourd'hui — les roues grossissent de 35 %, c'est le
  changement le plus visible.
- **M1000** : 5 essieux, en deux groupes à l'arrière (2 + 3), roues plus petites que celles du tracteur (rayon ~0,50 m).
- Positions proposées en z (repère du script, +z vers l'avant, origine au milieu du tracteur) :
  - tracteur : essieu 1 à +3,60, essieu 2 à +2,18, essieu 3 à −0,95, essieu 4 à −2,37 ;
  - sellette (cinquième roue) : z −2,80, dessus à y 1,55 (contre 1,02 aujourd'hui) — la M1000 est haute.
  - remorque : col de cygne de z +1,60 à +4,20, tablier de +1,60 à −10,43, essieux à **−5,60 / −6,80 / −8,00 / −9,20 / −10,40** (1,20 m d'écart ; 14,63 m au total). Le prototype a montré que les positions d'abord écrites ici (−8,2 à −13,8) sortaient de 4 m derrière la remorque.

### Ce que la silhouette impose

- **cabine avancée** : la face avant est le pare-brise, presque vertical, avec deux vitres côte à côte et un toit plat
  qui porte une galerie ; plus de capot ;
- **face avant** : calandre large sous le pare-brise, phare rond de chaque côté dans le pare-chocs, marchepieds hauts ;
- **arrière de cabine** : deux cheminées verticales, un coffre latéral, le treuil et sa bobine sur le plateau ;
- **remorque** : col de cygne hydraulique qui descend vers le tablier, rampes à l'arrière, 5 essieux groupés.

## Ce que la refonte casse, et dans quel ordre le réparer

1. `dev/blender/convoi_mesures.py` (cotes ★, `PHYS`, `FIFTH_Z`, `PIVOT_Y`) : tout part de là. À réécrire en premier.
   Le contrôle `KV_Convoy.txt` contre les mesures ★ passera au rouge tant que le script du véhicule n'est pas refait.
2. `dev/blender/convoi_tracteur.py` (`build_body`, `tire`, `build_axle` ×2) et `convoi_remorque.py` (col, tablier,
   essieux, moitié B) : constructeurs à refaire. `tire()` doit accepter deux rayons (0,62 et 0,50).
3. `convoi_tracteur_variantes.py` (`body_fini`, `body_silhouette`, `door`, `glass_quad`) : la cabine avancée remplace
   les deux silhouettes actuelles ; les livrées (olive, OTAN, sable) restent valables telles quelles.
4. `dev/check_vehicles.py` et `dev/blender/infos.json` : règles à vérifier sur les nouveaux FBX (deux couches d'uv des
   roues, taille des textures).
5. `KV_Convoy.txt` : `extents`, `wheel`/`axle` (4 + 5), `trailer` (attache), places, capacité.
6. Plan du site : la place du convoi (`KV_SitePlan`, `KV_Convoy`) et le contrôle du **col de cygne** (`convoi.py`,
   `neck_check`) — avec 23,7 m attelés, le col balaie beaucoup plus large. La case réservée du convoi est à revoir.
7. La **moitié B** de la soucoupe : elle fait 3,3 m et le tablier 3,05 m. **Décidé par le joueur le 13/12/2026 :
   elle est sanglée en travers** (chargement hors gabarit, avec ses cales et ses chaînes adaptées).
8. Docs : `convoi.md` (mesures, modèles), `technique.md` (le convoi), et la note de version.

## Le risque à trancher au moment de conduire

23,7 m attelés, c'est **deux fois** la plus longue remorque vanilla (~7 m) et 40 % de plus que le convoi actuel. Le
joueur a accepté la longueur réelle, et **décidé le 13/12/2026 que le convoi est posé sur la route, cap au sud**, et
non dans le camp : demi-tour impossible, aucun besoin de manœuvre. Conséquence pour le plan du site : la case réservée
du convoi (`KV_SitePlan`, `KV_Convoy`) devient une place sur la route, à revoir avec l'étape 4.

## Plan de reprise

| Étape | Contenu | État |
|---|---|---|
| 1 | Cette fiche de mesures | ✅ fait (ce fichier) |
| 2 | `convoi_mesures.py` réécrit + prototype de silhouette du tracteur (géométrie seule, 3 propositions) | ✅ fait (14/12) |
| 3 | Détail et cuisson du tracteur, puis de la M1000 (col hydraulique, 5 essieux) | ✅ fait (14/12) |
| 4 | Intégration : `KV_Convoy.txt`, plan du site, moitié B, livrées, version 0.6.0 | ✅ fait, essayé en jeu (dédié, hébergé, solo) ; version 0.6.0 publiée sur GitHub le 16/12/2026 |

## Reprise : les quatre gestes qui restent (état du 13/12/2026)

Les deux modèles se construisent, se cuisent et se rendent déjà (`convoi.py -- tracteur --style=HET` et
`-- remorque --style=HET`). Ce qui reste, avec l'endroit exact à toucher :

1. **La moitié B en travers sur le tablier.** `convoi.py`, `halfb_object()` : la moitié B est lue dans
   `dev/soucoupe/sources/demi_b_v1.x` et posée dans le repère de la remorque. Il faut lui appliquer une rotation de
   90° autour de y (l'axe du véhicule) et la remonter de 0,28 m : le tablier du HET est à 0,78 m contre 0,50 m avant.
   Prévoir aussi les cales et les chaînes : elles sont lues sur le profil de la moitié, donc à refaire après la
   rotation.
2. **Le cadrage des rendus.** `convoi_mesures.py`, le bloc `BOX` (boîtes ★) : c'est lui qui cadre `rendus.py`,
   `rendus_variantes.py` et `rendus_remorque.py`. À réécrire aux cotes du HET — tracteur 9,10 × 2,59 × 3,00, remorque
   14,63 × 3,05. Tant que ce n'est pas fait, tous les rendus coupent l'avant du tracteur et l'arrière de la remorque.
3. **`KV_Convoy.txt`.** Quatre roues physiques par véhicule (le jeu n'en accepte pas plus) : deux directeurs + un
   bogie arrière pour le tracteur, deux bogies pour la remorque (positions dans `CM.PHYS_HET`) ; `extents` 9,10 × 2,59
   × 3,00 et 14,63 × 3,05 ; l'attache `trailer` à la nouvelle hauteur de sellette (1,55 m). Puis relancer
   `python3 dev/blender/convoi_mesures.py` : le contrôle doit repasser au vert.
4. **La pose sur la route, cap au sud.** `KV_SitePlan.lua` et `KV_Convoy.lua` : la case réservée du convoi quitte le
   camp pour une place sur la route, le convoi aligné cap au sud, sans manœuvre possible.

Ensuite : CHANGELOG, README (le convoi, les livrées), `docs/technique.md`, et la version **0.6.0**.
