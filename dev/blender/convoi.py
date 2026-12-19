"""Les modèles du convoi de Knox Visitor 0.2.0, faits dans Blender (design B « Le lourd », choisi par le joueur).
0.6.0 : par défaut, le convoi refait d'après photos et choisi par le joueur le 13/12/2026 : tracteur M1070A0 version B
(--style=M1070B, m1070.py) et semi-remorque M1000 version B, moitié B en long (--m1000=B, m1000.py). L'ancien convoi
(M-994 + M-377, cage aux trois chapeaux) ne se refait plus d'ici (14/12/2026) : le reprendre au commit 28b8ea7.
14/12/2026, convoi refait d'après photos et mesures (m1070.py, m1000.py, convoi_chargement.py) :
    --chargement=A|B|C|non (défaut A) : ce que porte la semi-remorque (convoi_chargement.ARRANGEMENTS), à la place de
              la cage aux chapeaux et de la roue de secours du col ;
    --livrees=otan,vert,sable : les trois peintures du même véhicule (skins du jeu, index 0, 1, 2 de KV_Convoy.txt).
              Un seul modèle, un seul dépliage, une seule cuisson des passes (occlusion, arêtes, hauteur, bruits,
              masque, creux) ; seule la passe de couleur (albedo) est recuite pour chaque livrée en plus, puis chaque
              livrée est peinte (convoi_livrees.paint). Écrit KV_ArmyTractor.png (la 1re livrée, index 0 : son nom est
              gardé pour les sauvegardes), KV_ArmyTractor_Vert.png, KV_ArmyTractor_Sable.png, de même pour
              KV_ArmyLowboyTrailer ; masque et feux communs. Les modèles de roue et d'essieu lisent toujours la
              texture 0 : leurs îles (élargies de 3 px) sont recopiées de la livrée 0 dans les autres (wheel_islands).
              Avec --cache, les couleurs des autres livrées sont gardées dans passes_<véhicule>.npz (albedo_<livrée>) :
              --repeindre refait les trois peintures sans rien cuire.
    blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --chargement=A \
              --sortie=<dossier> --cache=<dossier>
    Essieux animés (14/12/2026, « La roue du milieu ne fonctionne pas ») : l'essieu du milieu du tracteur et la
              dernière ligne de la remorque sont des pièces du véhicule qui tournent en boucle (ANIMES) :
              KV_ArmyTractorMidAxle.fbx et KV_ArmyLowboyTrailerLastAxle.fbx, contrôlés à l'écriture
              (controle_essieu_anime) ; --essieux-fixes (plan B) : ils reviennent, fixes, dans la caisse.
    --portes=A|B|C|non (14/12/2026, chantier P1 ; C « En mission » choisie le 15/12/2026, c'est la version par
              défaut du M1070) : les portes avant du M1070 s'ouvrent. Chacune sort de
              la caisse après la cuisson (mêmes uv, mêmes zones du masque) en un FBX à squelette, comme les essieux
              animés : KV_ArmyTractorDoorFrontLeft.fbx et ...DoorFrontRight.fbx, un os à la charnière avant (axe
              vertical), une action « fermeture » de la porte ouverte (m1070.OUVERTURE) à fermée (PORTES_ANIM),
              contrôlées à l'écriture et relues (controle_porte). La cabine a un trou de porte, un encadrement et un
              intérieur dans la version A « Sobre », B « Équipé » ou C « En mission » (m1070.py). --portes=non refait
              la cabine fermée d'avant. Images pour le choix : rendus_portes.py.
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --livrees=otan,vert,sable --portes=A \
              --sortie=<dossier>

    blender -b --factory-startup -P dev/blender/convoi.py -- tout          tout refaire (environ 1 min)
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur      le tracteur seul (modèles, textures)
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque      la remorque seule
    blender -b --factory-startup -P dev/blender/convoi.py -- rendus        rendus et planche (modèles déjà faits)
    options : --vite (moins d'échantillons), --apercu (géométrie seule : triangles, boîtes, sans cuisson),
              --cache=<dossier> (garde les passes cuites), --repeindre (repeint depuis ce cache, sans cuire),
              --planche=<fichier.png> --prototype=<dossier> (planche avant/après, hors du dépôt : rendus.py)
    0.5 (branche v0.5/esthetique), variantes d'aspect du tracteur, à faire choisir (convoi_tracteur_variantes.py) :
              --style=actuel|A|B|C (par défaut : B, choisie par le joueur le 03/12/2026 ; actuel = le tracteur de la 0.4.0), --peinture=fini|otan (la peinture
              seule), --sortie=<dossier> (FBX, PNG, .blend et infos.json écrits là, pas dans le mod ni dans le dépôt) ;
              images : rendus_variantes.py. Sans --sortie, une variante remplace les fichiers du mod (intégration).
    0.5 (branche v0.5/remorqueB), peintures de la remorque assorties au tracteur B, à faire choisir
              (convoi_remorque.configure) : -- remorque --peinture=actuel|otan|vert --sortie=<dossier>
              (avec « tout » : --peinture-remorque=...) ; par défaut « otan » (choisie par le joueur le 04/12/2026), « actuel » = la remorque de la 0.4.0 ;
              images : rendus_remorque.py.

Pour chaque véhicule : modèle léger (le jeu) et modèle détaillé (biseaux, calandre, vitres, pochoirs, sculptures),
dépliage des uv (Smart UV Project, îles rangées), cuisson Cycles du détaillé vers le léger (couleur, occlusion
ambiante, arêtes, hauteur et normales, bruits, masque des zones), peinture « esprit du jeu » (convoi_commun.paint),
export FBX (réglages du calibrage : calibrage.py, docs/convoi.md), fichier .blend dans dev/blender/.
Écrit (media = mod/Contents/mods/KnoxVisitor/42/media) :
  media/models_X/vehicles/KV_ArmyTractor.fbx, KV_ArmyTractorWheel.fbx, KV_ArmyTractorAxle.fbx,
                          KV_ArmyTractorMidAxle.fbx et KV_ArmyLowboyTrailerLastAxle.fbx (animés, 14/12/2026),
                          KV_ArmyTractorMuffler.fbx (statique, P3, 16/12/2026), KV_ConvoyGenerator.fbx (statique,
                          0.6.1 : le générateur du plateau de la remorque),
                          KV_ArmyLowboyTrailer.fbx (avec la moitié B et, 14/12/2026, le chargement :
                          convoi_chargement.py), KV_ArmyLowboyTrailerWheel.fbx, ...Axle.fbx
  media/textures/Vehicles/KV_ArmyTractor.png (512 x 512), _mask.png, _lights.png,
                          KV_ArmyLowboyTrailer.png (1 024 x 512 : la remorque à gauche, la moitié B de la soucoupe
                          à droite), _mask, _lights
  dev/blender/convoi_tracteur.blend, convoi_remorque.blend, dev/blender/infos.json ; rendus : rendus.py
  (docs/images/rendu_convoi.png, rendu_tracteur.png, dev/blender/rendus/*_rgba.png et leur note pz_style).
16/12/2026, chantier P2 :
    couche d'uv 1 des caisses (par défaut ; --sans-uv1 : une seule couche, comme avant) : KV_ArmyTractor.fbx et
              KV_ArmyLowboyTrailer.fbx ont deux couches, l'atlas puis « UV_degats », où le shader vehicle_multiuv lit
              la rouille, les bosses et le sang du jeu (Veh_Rust, Veh_Damage1/2, Veh_Blood_*) : chaque panneau vers
              la zone des planches qui lui va (convoi_uv_degats.py, zones mesurées sur des véhicules du jeu) ; faite
              après la cuisson et la séparation des portes (portes et essieux animés : une couche, shader vehicle) ;
              contrôlée dans le FBX écrit (controle_uv1). Sans effet au shader vehicle (il ne lit que la 1re).
    --finition=A|B|C (avec --livrees) : peinture fine, A « Nette », B « En service », C « En campagne »
              (convoi_finitions.py : rivets, joints, pochoirs, saletés ; une passe « pos » de plus à la cuisson).
              Les détails sont cuits : un cache fait avec une finition sert aux trois (--repeindre) ; sans --finition,
              rien ne change.
    blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --finition=A \
              --sortie=<dossier A> --cache=<cache>   puis   ... --finition=B --sortie=<dossier B> --cache=<cache>
              --repeindre   (de même C)
16/12/2026, 0.6.0 « moyeux sombres » et rampes V2 :
    moyeux : à chaque roue physique, la caisse garde ce qui reste quand on démonte le pneu (le jeu cache alors le modèle
              de la roue, la ligne entière pour un modèle d'essieu) : tambours, moyeux, tube et pont, matière
              « tambour » (m1070.moyeux, m1000.moyeux ; rien derrière les essieux animés, toujours dessinés). Contrôlés
              à la construction (controle_moyeux : cachés par la roue montée, roues avant braquées de -0,9 à +0,9 rad,
              roue plus haute ou plus basse de 2 et 5 cm) ; occlusion recuite sans les roues (recuire_tambours),
              peints sombres (assombrir_tambours). Le cache garde une signature de la géométrie et du dépliage : un
              cache d'une autre géométrie ne se repeint plus (--repeindre refusé), il se recuit.
    rampes V2 « plaque ajourée » de la M1000 (m1000.rear) : penchées de 7° vers l'avant, sans fanion, planches rayées
              fixes en bas du tablier ; contrôlées dans m1000.RAMP_BOX, la boîte physique des rampes de
              KV_Convoy.txt (m1000.controle_rampes ; arrêt si elles en sortent).
16/12/2026, 0.6.1, rampes qui s'abaissent (mouvement B choisi par l'utilisateur : une rampe puis l'autre, 1,5 s
              chacune, départ lent, arrivée amortie, pose abaissée à 125,46°) : les faces « kv_rampe » sortent de la
              caisse de la remorque après la cuisson et le masque, avant la couche d'uv 1, comme les portes (mêmes
              sommets, mêmes uv de l'atlas, mêmes zones du masque) : KV_ArmyLowboyTrailerRampLeft.fbx et
              ...RampRight.fbx, un os à la charnière (axe x ; à x 0 : m1000.charniere_rampes), une action
              « fermeture » de 45 images à 30 i/s, de la rampe abaissée à la rampe relevée (RAMPES_ANIM,
              rampes_anim.fermeture), contrôlées à l'écriture et relues (controle_rampe, relire_rampe). La caisse
              garde le tube de charnière, la barre de feux et les planches rayées. --rampes-fixes : les rampes
              restent dans la caisse, comme en 0.6.0 (plan B). m1000.RAMP_X : 1,210 (longeron 5 mm en deçà du flanc).
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --livrees=otan,vert,sable --finition=B \
              --sortie=<dossier> --cache=<dossier>
16/12/2026, chantier P3 (pièces qui se démontent, m1070.P3) : la roue de secours du flanc droit n'est plus dans la
              caisse : c'est le modèle KV_ArmyTractorWheel posé par la pièce KV_SpareTire (offset m1070.SECOURS, rotate
              0) ; la caisse garde le support C du designer (poteau, berceau, joues peints ; plateau de moyeu en acier
              nu et tête rouillée, zone calme de la couche d'uv 1), contrôlé (controle_secours : la roue du jeu à la
              place de l'ancienne, plateau, tête et poteau cachés par la roue montée, rien derrière m1070.Z_BLOC). Le
              haut de l'échappement (écran noir, tuyau jusqu'à Y_EXHAUST : faces « kv_piece ») est cuit avec la caisse
              (écarté pendant l'occlusion : ecarter_portes), puis séparé avant le masque en un modèle statique au shader
              vehiclewheel, KV_ArmyTractorMuffler.fbx (pièce Muffler, offset m1070.CHEMINEE), deux couches d'uv
              identiques, contrôlé à l'écriture (controle_piece_statique : uv, sommets, matières FIXES) ; ses îles
              sont recopiées de la livrée 0 dans les autres (wheel_islands). La caisse garde un tronçon du tuyau.
              Écrit dans le mod (sans --sortie), le contrôle final de KV_Convoy.txt (convoi_mesures.controle) exige
              aussi les blocs P3 : modèle KV_ArmyTractorMuffler, pièces KV_SpareTire et Muffler à ces offsets, rotate 0.
              --pieces-fixes : la caisse d'avant (plan B ; un KV_ArmyTractorMuffler.fbx d'un build précédent est retiré).
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --livrees=otan,vert,sable --finition=B \
              --sortie=<dossier> --cache=<dossier>
16/12/2026, 0.6.1, le générateur rouge du plateau de la M1000 (m1000.generateur, choix du joueur : idée 9 B1 du
              designer) : même recette que la cheminée. Ses faces (« kv_piece » 1 de la remorque) sont cuites avec la
              caisse (îles au poids UV_GEN, écartées dans toutes les passes, PIECES_ECARTEES_PARTOUT : posé sur le
              plateau, il y laissait son empreinte sombre), séparées avant le masque en un modèle
              statique au shader vehiclewheel, KV_ConvoyGenerator.fbx (pièce cachée KV_CargoGenerator, offset
              m1000.GEN, rotate 0), deux couches d'uv identiques, contrôlé à l'écriture (controle_piece_statique) ; ses
              îles sont recopiées de la livrée 0 dans les autres (wheel_islands). Sa place est contrôlée à la
              construction (m1000.controle_generateur : chargement, rampes relevées, baissées et entre les deux,
              arrière). L'atlas de la remorque change : toutes ses planches et tous ses FBX ressortent ensemble.
              Écrit dans le mod (sans --sortie), le contrôle final de KV_Convoy.txt exige aussi le modèle
              KV_ConvoyGenerator et la pièce KV_CargoGenerator à cet offset (convoi_mesures.controle, gen).
              --sans-generateur : la remorque d'avant (un KV_ConvoyGenerator.fbx d'un build précédent est retiré).
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --livrees=otan,vert,sable --finition=B \
              --sortie=<dossier> --cache=<dossier>
17/12/2026, 0.6.1, le capot C « Papillon » du M1070 (choix du joueur ; m1070.CAPOT) : deux volets (demi-dessus,
              chanfrein et flanc jusqu'au dessus des ailes) qui se lèvent de 75° autour de deux charnières le long
              d'une bande fixe de 8 cm au milieu du dessus ; sous eux, doublure, baie et moteur (m1070.capot). Les
              volets (faces « kv_capot » 1 et 2) sont cuits avec la caisse, volets fermés ; les passes ao et cav des
              îles du dessous (doublure, baie, moteur : m1070.CATS_CAPOT_DEDANS) sont recuites volets ouverts
              (recuire_capot). Puis ils sont séparés avant le masque en un modèle animé, KV_ArmyTractorHood.fbx
              (pièce EngineDoor, offset m1070.CAPOT_OFFSET, rotate 0) : un maillage, deux os debout HoodLeft et
              HoodRight (un par volet, à sa charnière), une seule action KV_Hood_closing (image 0 : ouverts ; 48 :
              fermés, pose de repos), contrôlé à l'écriture (controle_capot : os, grappes, courbes, angles et axes
              de chaque image) puis relu (relire_capot : fermé = caisse, course autour des charnières, rien dans la
              cabine, la visière ni la bande). Écrit dans le mod (sans --sortie), le contrôle final de KV_Convoy.txt
              exige aussi le modèle KV_ArmyTractorHood et la pièce EngineDoor (offset, 4 anims : convoi_mesures).
              --capot-fixe : le nez d'un bloc d'avant (plan B ; un KV_ArmyTractorHood.fbx d'un build précédent est
              retiré).
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --livrees=otan,vert,sable --finition=B \
              --sortie=<dossier> --cache=<dossier>
19/12/2026, 0.6.7, le générateur et les caisses de la remorque comme ceux du jeu (choix du joueur : générateur A,
              caisses B) : le générateur rouge du jeu (convoi_generateur.py : capot fermé, deux arceaux en tube cintré,
              ouïes, panneau, bouchon ; 134 triangles), même pièce et même place que celui de la 0.6.1 ; les neuf
              caisses d'après les tuiles location_military_generic_01 (convoi_chargement.caisse_jeu : couvercle
              débordant, coins, socle, nervures, loquets ; vertes et grises en damier ; 448 triangles), à la part de
              texture de la 0.6.6 (UV_CAISSES). --generateur=B|C, --caisses=A|C : les autres versions de la page de
              choix ; --generateur=0.6.1, --caisses=0.6.6 : celles d'avant (plan B). Corrigé en même temps : les faces
              de biseau du modèle détaillé prenaient la matière 0 (convoi_commun.make_object, material=-1) ; tracteur
              et remorque recuits.
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --livrees=otan,vert,sable --finition=B
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --livrees=otan,vert,sable --finition=B
19/12/2026, 0.6.8, les roues plus réalistes (choix du joueur : A « Crantées ») : convoi_roues.py refait le pneu du
              modèle du jeu (bande, épaule arrondie, flanc, jante creuse, moyeu en relief ; au tracteur, deux rangées de
              pavés en relief qui dentellent le contour) et le modèle détaillé de la cuisson ; roues et essieux lissés
              jusqu'à 50°. Les tambours de la caisse s'arrêtent 1 cm derrière le fond de la jante (sinon ils sortaient
              par le cône : anneau vert sombre ; à l'avant, roue braquée, par le moyeu) ; controle_jante_creuse le
              vérifie (points sur les faces, à chaque braquage). --roues=B|C : les autres versions de la page de choix ;
              --roues=0.6.7 : les roues d'avant (plan B). rendus.py pose aussi les pièces du script (portes et capot
              fermés, roue de secours, cheminée, rampes, générateur) ; rendus_roues.py : les rendus de la page de choix.
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --livrees=otan,vert,sable --finition=B
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --livrees=otan,vert,sable --finition=B
19/12/2026, 0.7.0, la moitié B de la soucoupe en pièce à part (l'ovni « Inventoriée », base commune choisie par le
              joueur) : le jeu réduit les textures des véhicules à 512 px ; dans l'atlas de 1 024 de la remorque, la
              moitié B n'en avait plus que 256. Elle quitte la caisse : KV_ConvoySaucer.fbx (statique, shader
              vehiclewheel, deux couches d'uv égales, origine de la caisse) et sa texture KV_ConvoySaucer.png (512 x 512 :
              le carré sali de l'atlas), posés par la pièce cachée KV_CargoSaucer (offset 0 ; export_moitie_b). Le carré
              reste réservé dans l'atlas (rien d'autre ne bouge). Écrit dans le mod (sans --sortie), le contrôle final
              de KV_Convoy.txt exige aussi ce modèle et cette pièce (convoi_mesures.controle, soucoupe).
              --moitie-b-dans-caisse : comme avant (plan B ; un KV_ConvoySaucer.fbx d'un build précédent est retiré).
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --livrees=otan,vert,sable --finition=B
0.4.0 : les FBX des roues et des essieux (shader vehiclewheel) ont deux couches d'uv identiques, sinon le jeu lit les
uv du pneu dans un autre modèle (pneus camouflés en jeu, invisibles dans Blender : convoi_commun.export_fbx ;
contrôle : dev/check_vehicles.py, règle 8). Petites pièces sombres de la caisse : règle en tête de convoi_remorque.py.
"""
import json, math, os, sys, time
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_mesures as CM  # noqa: E402
import convoi_commun as C  # noqa: E402
import convoi_tracteur as TR  # noqa: E402
import convoi_remorque as RE  # noqa: E402
import convoi_moitie_b as MB  # noqa: E402
import convoi_livrees as LV  # noqa: E402
import convoi_uv_degats as UVD  # noqa: E402
import convoi_finitions as FI  # noqa: E402

# 0.5 : matières d'origine (avant tout réglage d'une variante) ; chaque véhicule part de là et règle sa propre peinture
# (avant, le réglage du tracteur B, global, passait aussi à la remorque : son camouflage devenait celui du tracteur B)
CATS0, CAMO_FN0, CAMO_CATS0 = dict(C.CATS), C.CAMO_FN, set(C.CAMO_CATS)
PEINT = {"tracteur": None, "remorque": "actuel"}      # --peinture du tracteur (None : celle du style), de la remorque
CARC = {"tracteur": (), "remorque": ()}               # ids peints en CARC mate (convoi_commun.paint) : remorque

ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
MODELS = os.path.join(MEDIA, "models_X", "vehicles")
TEXTURES = os.path.join(MEDIA, "textures", "Vehicles")
INFOS = os.path.join(HERE, "infos.json")
BLENDS = HERE        # dossier des .blend (--sortie : ailleurs)
TEX = 1024           # texture finale (le tracteur ; la moitié gauche de la remorque) — 12/12/2026 : « HD »,
                     # le jeu accepte 256/512/1024/2048 (option « Maximum Vehicle Texture Size »)
BAKE = 2048          # cuisson à 2x, puis réduction (bords lissés)
OFFSET = Vector((30.0, 0.0, 0.0))    # roues posées loin de la caisse pendant la cuisson
_HET = False             # 13/12/2026 : le tracteur est le M1070 (style HET), cotes de convoi_mesures.HET
# 0.6.0 (13/12/2026, « les textures ne sont pas belles ») : --livree=vert|otan|sable (convoi_livrees.py) : peinture
# refaite pour 512 px, dessous des véhicules moins dense en texels, remorque en atlas carré (CARRE). None : comme avant.
LIVREE = None
DESSOUS = 0.35           # échelle des îles d'uv tournées vers le bas (convoi_commun.unwrap, weights « _dessous »)
CARRE = (0.5, 0.5, 1.0, 1.0)   # remorque 0.6.0 : carré uv de la moitié B (haut à droite, comme dans soucoupe.png)
# 14/12/2026 : --livrees=otan,vert,sable : LIVREE est la première (texture 0), EN_PLUS les autres (textures 1, 2)
EN_PLUS = ()
# 14/12/2026 : îles d'uv du chargement (convoi_chargement.MATIERES) à 0,36 de la densité de la caisse : environ 40 %
# de celle de la moitié B (mesuré à la cuisson, infos.json : moitié B 46 px par case à 1 024 ; chargement 15,4 avec
# 0,30, d'où 0,36 pour environ 18) ; des faces unies, aux couleurs franches, n'ont pas besoin de plus
UV_CHARGEMENT = 0.36
# 16/12/2026, chantier P2 : 2e couche d'uv des caisses (rouille, bosses, sang du jeu : convoi_uv_degats.py) ; False
# (--sans-uv1) : une seule couche, comme avant
UV1 = True


# 14/12/2026, essieux animés (« La roue du milieu ne fonctionne pas ») : le jeu ne prend que 4 roues physiques ;
# l'essieu qui n'en a pas est une pièce du véhicule dont le modèle tourne en boucle (KV_ConvoyAxle.lua joue l'action
# plus ou moins vite selon la vitesse : rate 1 = un tour par seconde). Le modèle : celui de l'essieu (même maillage,
# mêmes uv dans la texture du véhicule : rien de plus dans l'atlas), lié à un seul os au centre de l'essieu, l'action :
# un tour en IMAGES images à IPS images par seconde, de 0 à -360° autour de l'axe x du fichier (la droite du véhicule :
# -X du script), linéaire ; le haut du pneu va vers l'avant. Noms communs avec KV_Convoy.txt et le Lua (chef de
# projet, essieu_milieu.md) : véhicule -> (fichier, os, action).
ANIMES = {"tracteur": ("KV_ArmyTractorMidAxle", "Axle", "KV_MidAxle_Roll"),
          "remorque": ("KV_ArmyLowboyTrailerLastAxle", "Axle", "KV_LastAxle_Roll")}
IMAGES, IPS = 30, 30
FBX_SECONDE = 46186158000          # unités de temps FBX par seconde (KTime)

# 14/12/2026, chantier P1 (--portes=A|B|C, m1070.PORTES) : les deux portes avant du M1070 sont des pièces animées,
# comme les portières des voitures du jeu (vehicle_car_modern_martin.txt : un modèle par porte, static = false,
# shader vehicle ; anims Close, Open (reverse), Closed (reverse, animate = false), Opened (animate = false) qui
# jouent la même action « ..._closing », de la porte ouverte à la porte fermée). Le modèle : les faces « kv_porte »
# de la caisse cuite (mêmes uv, mêmes zones), recentrées sur la charnière (m1070.charniere), liées à un seul os à
# l'origine, debout (axe de rotation : la verticale) ; l'action : IMAGES_PORTE images à IPS i/s, de l'angle
# d'ouverture à 0 (porte fermée = pose de repos = la porte telle qu'elle est dans la caisse), adoucie aux deux bouts.
# kv_porte -> (fichier et modèle, os, action).
PORTES_ANIM = {1: ("KV_ArmyTractorDoorFrontLeft", "DoorFrontLeft", "KV_DoorFrontLeft_closing"),
               2: ("KV_ArmyTractorDoorFrontRight", "DoorFrontRight", "KV_DoorFrontRight_closing")}
IMAGES_PORTE = 15                  # 0,5 s à 30 i/s, comme les portières du jeu
# 0.6.1 (mouvement B, choix du 16/12/2026) : les deux rampes de la M1000 (m1000.RAMPES) sont des pièces animées faites
# comme les portes : les faces « kv_rampe » de la caisse cuite, recentrées sur la charnière (charniere_rampes_blender),
# liées à un seul os à l'origine, debout (axe de rotation : son x, celui de Blender, l'axe de la charnière) ; l'action :
# IMAGES_RAMPE images à IPS i/s, de la rampe abaissée (rampes_anim.ANGLE_JEU) à la rampe relevée (pose de repos =
# la rampe telle qu'elle est dans la caisse), courbe rampes_anim.fermeture. kv_rampe -> (fichier et modèle, os, action).
RAMPES_ANIM = {1: ("KV_ArmyLowboyTrailerRampLeft", "RampLeft", "KV_RampLeft_closing"),
               2: ("KV_ArmyLowboyTrailerRampRight", "RampRight", "KV_RampRight_closing")}
IMAGES_RAMPE = 45                  # 1,5 s à 30 i/s (rampes_anim.IMAGES_JEU)
# 0.6.1 (17/12/2026, capot C « Papillon » choisi par le joueur ; m1070.CAPOT) : le capot du M1070 est la pièce
# EngineDoor du jeu, animée comme les portes, mais en deux volets : les faces « kv_capot » (1 volet gauche, 2 volet
# droit) de la caisse cuite, recentrées sur m1070.CAPOT_OFFSET (l'offset de la pièce), en un seul maillage pondéré sur
# deux os debout (comme celui des portes), un par volet, à sa charnière (m1070.charniere_capot) ; une seule action
# fait tourner chaque os autour de l'axe penché de sa charnière (rotation composée, quaternion de l'os), de l'ouverture
# (image 0) au capot fermé (pose de repos), courbe m1070.fermeture_capot. (fichier et modèle, {volet: os}, action)
CAPOT_ANIM = ("KV_ArmyTractorHood", {1: "HoodLeft", 2: "HoodRight"}, "KV_Hood_closing")
# 16/12/2026, chantier P3 (m1070.P3) : pièces dont le modèle est statique, au shader vehiclewheel (comme les roues ;
# banc du 16/12/2026 : dessiné à l'offset de la pièce, absent sans objet). kv_piece -> (fichier et modèle, pièce du
# jeu). Faces cuites avec la caisse (mêmes uv de l'atlas), séparées avant le masque, recentrées sur m1070.CHEMINEE (l'offset
# de la pièce), deux couches d'uv identiques (vehiclewheel lit la 2e) ; leurs îles recopiées de la livrée 0 dans les
# autres (wheel_islands) : le modèle lit toujours la texture 0. La roue de secours n'a pas de FBX : c'est
# KV_ArmyTractorWheel posé par la pièce KV_SpareTire en m1070.SECOURS.
PIECES_STAT = {1: ("KV_ArmyTractorMuffler", "Muffler")}
# 0.6.1 (16/12/2026) : la même recette pour la remorque : le générateur rouge du plateau (m1000.generateur), modèle
# statique de la pièce cachée KV_CargoGenerator, posé en m1000.GEN, ses îles recopiées de la livrée 0 de même
PIECES_STAT_REMORQUE = {1: ("KV_ConvoyGenerator", "KV_CargoGenerator")}
# 0.7.0 (19/12/2026, l'ovni « Inventoriée », base commune choisie par le joueur) : la moitié B de la soucoupe quitte la
# caisse de la remorque. Le jeu réduit les textures des véhicules à 512 px (option maxVehicleTextureSize, 2 par
# défaut) : dans l'atlas de 1 024 de la remorque, son carré de 512 n'avait plus que 256 px en jeu. Modèle statique
# (modèle, pièce cachée, texture à elle de 512 px : le carré sali de l'atlas), shader vehiclewheel (le seul des
# véhicules qui lit la texture du modèle), deux couches d'uv égales, origine du FBX = celle de la caisse (offset 0).
# --moitie-b-dans-caisse : comme avant (plan B ; un KV_ConvoySaucer.fbx d'un build précédent est retiré).
MOITIE_B_PIECE = ("KV_ConvoySaucer", "KV_CargoSaucer")
MOITIE_B_SEPAREE = True
ECART_PIECES = Vector((-30.0, 0.0, 0.0))  # cheminée écartée pendant la cuisson de l'occlusion (pas d'ombre restée)
# 0.6.1 (17/12/2026) : véhicules dont les pièces statiques sont écartées dans TOUTES les passes (couleur, arêtes,
# position, couleur des livrées…), pas seulement l'occlusion. Le générateur pose ses patins et sa plaque sur le
# plateau, plus près que l'extrusion de la cuisson (3,5 cm) : cuit en place, les rayons du plateau touchaient son pied
# et le plateau gardait son empreinte sombre une fois le générateur pris (vue « plateau2_O » sans lui). Le tracteur
# garde la règle de P3 : sa cheminée ne touche pas la cabine (rendu « sans cheminée » propre), ses sorties ne
# changent pas.
PIECES_ECARTEES_PARTOUT = ("remorque",)
# matières permises dans un modèle au shader vehiclewheel (idée 6 du designer) : celles que convoi_livrees ne repeint
# pas ; une matière peinte y garderait la teinte de la livrée 0 sur un camion vert ou sable. 0.6.1 : plus celles du
# générateur (m1000.MATIERES_GEN), à teintes fixes
FIXES = ("acier", "acier2", "noir", "chaine", "jante", "pneu", "trou",
         "gen_rouge", "gen_cadre", "gen_moteur", "gen_panneau", "gen_pot")
FIXES_EN_PLUS = []      # 19/12/2026 : matières fixes ajoutées par une option (--generateur : gen_sangle)
# 0.6.1 : poids des îles d'uv du générateur (convoi_commun.unwrap, weights) : un peu plus de texels que la caisse (1),
# pour ses petites pièces (panneau, lanceur) ; mesuré à la construction (infos.json, remorque.generateur)
UV_GEN = 1.25


def pieces_stat(key):
    """Pièces statiques d'un véhicule : {k : (fichier et modèle, pièce du jeu)} (P3 : la cheminée du tracteur ; 0.6.1 :
    le générateur de la remorque)."""
    return PIECES_STAT if key == "tracteur" else PIECES_STAT_REMORQUE


def piece_offset(key):
    """Offset (repère du script) des pièces statiques d'un véhicule : celui de leur pièce dans KV_Convoy.txt, où le
    FBX a son origine (m1070.CHEMINEE ; m1000.GEN)."""
    if key == "tracteur":
        import m1070
        return m1070.CHEMINEE
    import m1000
    return m1000.GEN


def essieu_anime(key):
    """(z, rayon) de l'essieu animé du véhicule, ou None (plan B --essieux-fixes, ancien convoi)."""
    if key == "tracteur" and TR.STYLE.startswith("M1070"):
        import m1070
        return (m1070.Z_ANIME, m1070.R) if m1070.ANIME else None
    if key == "remorque" and RE.M1000:
        import m1000
        return (m1000.Z_ANIME, m1000.R) if m1000.ANIME else None
    return None


def portes_actives(key):
    """P1 : le véhicule a-t-il des portes qui s'ouvrent (le M1070 avec --portes) ?"""
    if key != "tracteur" or not TR.STYLE.startswith("M1070"):
        return False
    import m1070
    return bool(m1070.PORTES)


def pieces_actives(key):
    """P3 : le M1070 a-t-il sa roue de secours et sa cheminée en pièces (m1070.P3 ; --pieces-fixes : non) ? 0.6.1 : la
    M1000 a-t-elle le générateur du plateau (m1000.GENERATEUR ; --sans-generateur : non) ?"""
    if key == "remorque":
        if not RE.M1000:
            return False
        import m1000
        return bool(m1000.GENERATEUR)
    if key != "tracteur" or not TR.STYLE.startswith("M1070"):
        return False
    import m1070
    return bool(m1070.P3)


def capot_actif(key):
    """0.6.1 : le M1070 a-t-il son capot en deux volets (m1070.CAPOT ; --capot-fixe : non) ?"""
    if key != "tracteur" or not TR.STYLE.startswith("M1070"):
        return False
    import m1070
    return bool(m1070.CAPOT)


def tourner_capot_blender(co, k, angle):
    """0.6.1 : sommets co (n x 3, repère de Blender) du volet k tournés de angle degrés (sens d'ouverture) autour de sa
    charnière (m1070.charniere_capot, passée dans le repère de Blender : C.to_mesh garde le sens des rotations)."""
    import m1070
    h, a, sg = m1070.charniere_capot(k)
    h, a = np.array(C.to_mesh(h)), np.array(C.to_mesh(a))
    t = math.radians(angle * sg)
    K = np.array([[0.0, -a[2], a[1]], [a[2], 0.0, -a[0]], [-a[1], a[0], 0.0]])
    R = np.eye(3) + math.sin(t) * K + (1.0 - math.cos(t)) * (K @ K)
    return (co - h) @ R.T + h


def rampes_actives(key):
    """0.6.1 : la remorque a-t-elle des rampes qui s'abaissent (la M1000, m1000.RAMPES ; --rampes-fixes : non) ?"""
    if key != "remorque" or not RE.M1000:
        return False
    import m1000
    return bool(m1000.RAMPES)


def charniere_rampes_blender():
    """0.6.1 : point de l'axe des charnières des rampes (m1000.charniere_rampes) à x 0, repère de Blender : l'os des
    deux rampes. L'axe est x : à x 0, l'offset des deux pièces (0,0 1,10 -7,98) ne dépend pas de m1000.RAMP_X."""
    import m1000
    y, z = m1000.charniere_rampes()
    return Vector(C.to_mesh((0.0, y, z)))


def charniere_blender(k):
    """Point de l'axe des charnières de la porte k (1 gauche, 2 droite), repère de Blender."""
    import m1070
    return Vector(C.to_mesh(m1070.charniere(1 if k == 1 else -1)))


def angle_porte(k):
    """Angle d'ouverture (degrés) de la porte k autour de la verticale de Blender (+z) : la porte gauche (x de Blender
    négatif) s'ouvre vers -x, donc dans le sens des aiguilles d'une montre vue de dessus."""
    import m1070
    return -m1070.OUVERTURE if k == 1 else m1070.OUVERTURE


def ecarter_portes(objs, portes=True, capot=False):
    """P1 : ouvre les portes (faces « kv_porte ») des objets autour de leur charnière, à leur angle d'ouverture ; rend
    les sommets d'avant (refermer_portes). Sert à la cuisson de l'occlusion : portes fermées, l'encadrement, à 5 mm
    du caisson, sortait noir. P3 (16/12/2026) : écarte aussi les pièces statiques (faces « kv_piece » : la cheminée)
    de ECART_PIECES : leur ombre ne reste pas peinte sur la caisse quand on les démonte. 0.6.1 : portes=False n'écarte
    que les pièces (passes autres que l'occlusion, PIECES_ECARTEES_PARTOUT : les portes y restent fermées) ; capot=True
    ouvre aussi les volets du capot (faces « kv_capot ») à m1070.OUVERTURE_CAPOT (recuire_capot)."""
    sauve = []
    for ob in objs:
        me = ob.data
        att = me.attributes.get("kv_porte") if portes else None
        attp = me.attributes.get("kv_piece")
        attc = me.attributes.get("kv_capot") if capot else None
        if att is None and attp is None and attc is None:
            continue
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        sauve.append((ob, co.copy()))
        new = co.copy()
        if att is not None:
            vals = np.empty(len(me.polygons), np.int32)
            att.data.foreach_get("value", vals)
            for k in (1, 2):
                idx = sorted({v for p in me.polygons if vals[p.index] == k for v in p.vertices})
                if not idx:
                    continue
                h = np.array(charniere_blender(k))
                a = math.radians(angle_porte(k))
                R = np.array([[math.cos(a), -math.sin(a), 0.0], [math.sin(a), math.cos(a), 0.0], [0.0, 0.0, 1.0]])
                new[idx] = (co[idx] - h) @ R.T + h
        if attp is not None:
            vp = np.empty(len(me.polygons), np.int32)
            attp.data.foreach_get("value", vp)
            idx = sorted({v for p in me.polygons if vp[p.index] != 0 for v in p.vertices})
            if idx:
                new[idx] = co[idx] + np.array(ECART_PIECES)
        if attc is not None:
            import m1070
            vc = np.empty(len(me.polygons), np.int32)
            attc.data.foreach_get("value", vc)
            for k in (1, 2):
                idx = sorted({v for p in me.polygons if vc[p.index] == k for v in p.vertices})
                if idx:
                    new[idx] = tourner_capot_blender(co[idx], k, m1070.OUVERTURE_CAPOT)
        me.vertices.foreach_set("co", new.ravel())
        me.update()
    return sauve


def refermer_portes(sauve):
    for ob, co in sauve:
        ob.data.vertices.foreach_set("co", co.ravel())
        ob.data.update()


def albedo_portes(m):
    """P1 : passe de couleur (convoi_commun.albedo_nodes) ; les matières de l'intérieur (m1070.CATS_INTERIEUR) y sont
    assombries loin des trous de porte (m1070.penombre_nodes) : le shader du jeu éclaire l'intérieur comme le dehors."""
    C.albedo_nodes(m)
    import m1070
    if m.get("cat") not in m1070.CATS_INTERIEUR:
        return
    nt = m.node_tree
    em = next(n for n in nt.nodes if n.type == "EMISSION")
    sc = nt.nodes.new("ShaderNodeVectorMath")
    sc.operation = "SCALE"
    if em.inputs["Color"].links:
        nt.links.new(em.inputs["Color"].links[0].from_socket, sc.inputs[0])
    else:
        sc.inputs[0].default_value = em.inputs["Color"].default_value[:3]
    nt.links.new(m1070.penombre_nodes(nt), sc.inputs["Scale"])
    nt.links.new(sc.outputs[0], em.inputs["Color"])


def nom_texture(base, livree):
    """Nom de la texture d'une livrée : la 1re garde le nom d'avant (texture 0 des skins), les autres prennent un
    suffixe (KV_ArmyTractor_Vert.png, _Sable)."""
    return base if livree == LIVREE else "%s_%s" % (base, livree.capitalize())


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return [x for x in a if not x.startswith("--")], {x for x in a if x.startswith("--")}


def opt(opts, name, default=None):
    return next((o.split("=", 1)[1] for o in opts if o.startswith(name + "=")), default)


def variante(key):
    """Le tracteur dans une variante d'aspect (0.5) ? (la remorque n'a que des peintures : convoi_remorque.configure)"""
    return key == "tracteur" and TR.STYLE != "actuel"


def peinture(key, livree=None):
    """Remet les matières d'origine, puis règle la peinture du véhicule (avant sa construction) ; livree : une autre
    que LIVREE (couleurs des livrées en plus, à la cuisson de leur albedo et à leur peinture)."""
    C.CATS.clear(); C.CATS.update(CATS0)
    C.CAMO_FN, C.CAMO_CATS = CAMO_FN0, set(CAMO_CATS0)
    if key == "tracteur":
        TR.set_style(TR.STYLE, PEINT["tracteur"])
    else:
        CARC["remorque"] = RE.configure(PEINT["remorque"])
    if livree or LIVREE:
        LV.configure(livree or LIVREE, ("camo",) if key == "tracteur" else RE.PEINTES)
        if capot_actif(key):
            # 0.6.1 : doublure, tranches, baie et radiateur du capot suivent la livrée (m1070.TEINTES_CAPOT)
            import m1070
            t = LV.TEINTES[livree or LIVREE]
            for k, (i, f) in m1070.TEINTES_CAPOT.items():
                C.CATS[k] = (C.CATS[k][0], tuple(int(round(c * f)) for c in t[i]), C.CATS[k][2])


def carre(key):
    """0.6.0 : la remorque en atlas carré, la moitié B dans le coin CARRE (avec une livrée et la M1000)."""
    return key == "remorque" and bool(LIVREE) and bool(RE.M1000)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


VEH = {
    "tracteur": dict(mod=TR, name="KV_ArmyTractor", texw=TEX, seed=7),
    "remorque": dict(mod=RE, name="KV_ArmyLowboyTrailer", texw=2 * TEX, seed=11),
}


def build(key, hi, col, hb=None):
    """Objets d'un véhicule : caisse, roue, essieu (+ pochoirs en détaillé)."""
    V = VEH[key]; M = V["mod"]
    out = {}
    for part, fn in (("body", M.build_body), ("wheel", M.build_wheel), ("axle", M.build_axle)):
        g = C.Geo(hi)
        if part == "body" and key == "remorque":
            fn(g, hb)
        else:
            fn(g)
        if part != "body" and variante(key):
            import convoi_tracteur_variantes as VA
            VA.wheel_uvk(g)
        # 19/12/2026 (--roues) : roues et essieux lissés jusqu'à 50° (épaule des pneus en pans de 45°)
        import convoi_roues as CR
        lisse = CR.LISSAGE if CR.ROUES and part != "body" else 35.0
        out[part] = C.make_object(g, "%s_%s_%s" % (key, part, "detail" if hi else "jeu"), col, hi=hi,
                                  smooth_angle=lisse)
        out[part + "_tris"] = g.tris()
    if hi:
        g = C.Geo(True)
        if FI.FINITION:
            # P2 : rivets, joints de tôle et pochoirs de la finition, placés d'après les faces du modèle du jeu
            gl = C.Geo(False)
            M.build_body(gl, hb) if key == "remorque" else M.build_body(gl)
            out["details"] = FI.details(g, key, gl)
        else:
            M.build_decals(g)
        out["decals"] = C.make_object(g, "%s_pochoirs" % key, col, hi=True)
    return out


def halfb_object(hb, col, square=False):
    """La moitié B : un objet à part (uv de la texture de la soucoupe, moitié droite de l'atlas de la remorque).
    square (0.6.0) : atlas carré, la moitié B dans son carré du haut à droite, comme dans soucoupe.png (v vers le haut)."""
    me = bpy.data.meshes.new("moitie_B")
    verts, faces, uvs = [], [], []
    for P3, U3 in hb:
        if C.MIROIR:
            P3, U3 = P3[::-1], U3[::-1]
        b = len(verts)
        verts += [C.to_mesh(p) for p in P3]
        faces.append((b, b + 1, b + 2))
        if square:
            uvs += [(u, 1.0 - v) for u, v in U3]          # le carré de B à sa place de soucoupe.png
        else:
            uvs += [(u, 1.0 - 2.0 * v) for u, v in U3]    # carré de B (haut à droite de soucoupe.png) -> moitié droite
    me.from_pydata(verts, [], faces)
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        uvl.data[i].uv = uvs[i]
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(me); bm.free()
    # P2 : ses faces gardent leur marque une fois jointes à la caisse (couche d'uv 1 : zone calme)
    att = me.attributes.new("kv_moitie_b", "INT", "FACE")
    att.data.foreach_set("value", np.ones(len(me.polygons), np.int32))
    ob = bpy.data.objects.new("moitie_B", me)
    col.objects.link(ob)
    C.set_sharp(ob, 50.0)
    return ob


def wheel_places(key, anime=False):
    """(modèle, position Blender du centre) pour chaque roue physique : le modèle de la pièce, recentré. anime
    (14/12/2026) : plus l'essieu animé (le modèle de l'essieu à sa place), pour l'occlusion et l'aperçu."""
    r = CM.TRACTOR_R if key == "tracteur" else CM.TRAILER_R
    phys = CM.PHYS[key]
    if key == "remorque" and RE.M1000:             # la M1000 d'après les photos (m1000.py)
        import m1000
        r, phys = m1000.R, m1000.PHYS
    elif key == "remorque" and _HET:               # la M1000 sur ses 5 essieux
        r, phys = CM.HET["remorque"]["r"], CM.PHYS_HET["remorque"]
    if key == "tracteur" and _HET:                 # 13/12/2026 : cotes et roues du M1070 (docs/het.md)
        r, phys = CM.HET["tracteur"]["r"], CM.PHYS_HET["tracteur"]
    if key == "tracteur" and TR.STYLE.startswith("M1070"):     # le M1070A0 d'après les photos (m1070.py)
        import m1070
        r, phys = m1070.R, m1070.PHYS
    out = []
    for wname, (x, z, model, mx) in phys.items():
        out.append((model.lower(), Vector(C.to_blender((x + mx, r, z)))))
    ea = essieu_anime(key) if anime else None
    if ea:
        out.append(("axle", Vector(C.to_blender((0.0, ea[1], ea[0])))))
    return out


def bbox_script(objs):
    pts = []
    for ob in objs:
        for v in ob.data.vertices:
            p = ob.matrix_world @ v.co
            pts.append((-p.x, p.z, p.y))           # Blender -> script
    return [(round(min(p[i] for p in pts), 3), round(max(p[i] for p in pts), 3)) for i in range(3)]


def texel_density(objs, size):
    """Densité des texels (px par case) : racine(aire uv x size² / aire 3D), sur toutes les faces."""
    a3 = auv = 0.0
    for ob in objs:
        me = ob.data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            a3 += p.area
            pts = [uv[i].uv for i in p.loop_indices]
            s = 0.0
            for i in range(len(pts)):
                x0, y0 = pts[i]; x1, y1 = pts[(i + 1) % len(pts)]
                s += x0 * y1 - x1 * y0
            auv += abs(s) / 2
    return math.sqrt(auv * size * size / a3)


# 0.4.0 : îles des béquilles de la remorque 1,8 fois plus denses que le reste (3,2 fois plus de texels), écart de
# 5 px (texture finale) entre elles et autour du bloc ; le fond du bloc est peint sombre (C.dark_block). Le bloc est
# épinglé au coin bas gauche du carré de la remorque : la rouille du jeu (Veh_Rust.png, textureRust, mêlée par
# vehicle.frag aux mêmes uv : mix(col, rouille, rouille.a x rouille du véhicule)) y a un alpha nul (u 0 à 0,375 et
# v 0 à 0,375 du carré, mesuré sur le fichier du jeu 42.22.2) ; au hasard du rangement, il tombait sur une tache.
BLOCK = {"scale": 1.8, "pad": 5.0 / TEX, "at": (0.005, 0.005)}


def support_uv(ob, value=1):
    """Triangles uv des faces dont « kv_appui » vaut value (1 : béquilles ; 0 : le reste) d'un objet."""
    me = ob.data
    att = me.attributes.get("kv_appui")
    uv = me.uv_layers.active.data
    tris = []
    for p in me.polygons:
        if (att.data[p.index].value if att else 0) != value:
            continue
        L = [tuple(uv[i].uv) for i in p.loop_indices]
        tris += [(L[0], L[k], L[k + 1]) for k in range(1, len(L) - 1)]
    return tris


def texel_density_faces(ob, size, value=1):
    """Densité des texels (px par case) des seules faces « kv_appui » = value."""
    me = ob.data
    att = me.attributes.get("kv_appui")
    uv = me.uv_layers.active.data
    a3 = auv = 0.0
    for p in me.polygons:
        if att.data[p.index].value != value:
            continue
        a3 += p.area
        pts = [uv[i].uv for i in p.loop_indices]
        auv += abs(sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                       for i in range(len(pts)))) / 2
    return math.sqrt(auv * size * size / a3)


def texel_density_mats(objs, size, cats=None, exclure=False):
    """14/12/2026 : densité des texels (px par case) des faces de certaines matières (défaut : le chargement) ;
    exclure : de toutes les autres faces."""
    if cats is None:
        import convoi_chargement as CH
        cats = CH.MATIERES
    a3 = auv = 0.0
    for ob in (objs if isinstance(objs, (list, tuple)) else [objs]):
        me = ob.data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            m = me.materials[p.material_index] if p.material_index < len(me.materials) else None
            if ((m.get("cat") if m else None) in cats) == exclure:
                continue
            a3 += p.area
            pts = [uv[i].uv for i in p.loop_indices]
            auv += abs(sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                           for i in range(len(pts)))) / 2
    return math.sqrt(auv * size * size / a3) if a3 else 0.0


def _enveloppe_2d(pts):
    """Enveloppe convexe (chaîne monotone) de points 2D, dans le sens direct."""
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts
    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for q in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], q) <= 0:
            lo.pop()
        lo.append(q)
    for q in reversed(pts):
        while len(hi) >= 2 and cr(hi[-2], hi[-1], q) <= 0:
            hi.pop()
        hi.append(q)
    return lo[:-1] + hi[:-1]


def _morceaux(ob):
    """Morceaux d'un modèle de roue ou d'essieu (léger), dans le repère du script, centrés sur la roue : pour chacun,
    (x min, x max, enveloppe convexe de sa coupe (y, z)). Les pneus, tubes et ponts sont des prismes le long de x :
    leur volume est dans ce cylindre-là (tout entier s'ils sont convexes)."""
    me = ob.data
    par = list(range(len(me.vertices)))
    def f(i):
        while par[i] != i:
            par[i] = par[par[i]]; i = par[i]
        return i
    for e in me.edges:
        a, b = f(e.vertices[0]), f(e.vertices[1])
        if a != b:
            par[a] = b
    groupes = {}
    for v in me.vertices:
        groupes.setdefault(f(v.index), []).append((-v.co.x, v.co.z, v.co.y))      # Blender -> script
    out = []
    for pts in groupes.values():
        xs = [p[0] for p in pts]
        out.append((min(xs), max(xs), _enveloppe_2d([(round(p[1], 5), round(p[2], 5)) for p in pts])))
    return out


def _profondeur(p, morceau):
    """Profondeur (m) du point p (script, centré sur la roue) dans un morceau : > 0 dedans, < 0 dehors."""
    x0, x1, H = morceau
    d = min(p[0] - x0, x1 - p[0])
    for i in range(len(H)):
        a, b = H[i], H[(i + 1) % len(H)]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L > 1e-9:
            d = min(d, ((b[0] - a[0]) * (p[2] - a[1]) - (b[1] - a[1]) * (p[1] - a[0])) / L)
    return d


def controle_moyeux(key, low):
    """0.6.0 (16/12/2026) : les tambours, tubes et ponts sombres de la caisse (m1070.moyeux, m1000.moyeux) doivent
    être cachés par la roue montée : chaque sommet d'une pièce « moyeu » = <roue> doit être dans un morceau du modèle
    léger de cette roue (pneu, tube, pont : prisme le long de x, enveloppe convexe de sa coupe), le modèle posé à sa
    place (x + mx, R, z). Roues avant du tracteur : à tous les braquages, de -0,9 à +0,9 rad (steeringClampMax de
    KV_Convoy.txt ; la roue tourne autour de l'axe vertical par son centre). Roue montée plus haut ou plus bas que
    prévu (compression de la suspension mal estimée) : profondeur aussi donnée à ±2 et ±5 cm. Rend les profondeurs
    minimales (m) ; sort en erreur si un sommet dépasse à la hauteur prévue."""
    if key == "tracteur":
        import m1070 as MOD
        braq = [k * 0.15 for k in range(-6, 7)]
    else:
        import m1000 as MOD
        braq = [0.0]
    pieces = MOD.MOYEUX.get("pieces", [])
    if not pieces:
        return None
    modeles = {"wheel": _morceaux(low["wheel"]), "axle": _morceaux(low["axle"])}
    res = {}
    for dy in (0.0, -0.02, 0.02, -0.05, 0.05):
        pire = (9.0, None)
        for roue, pts in pieces:
            if roue == "visible":
                continue
            x, z, model, mx = MOD.PHYS[roue]
            cx = x + mx
            morc = modeles[model.lower()]
            avant = roue.startswith("Front")
            for a in (braq if avant else [0.0]):
                ca, sa = math.cos(a), math.sin(a)
                for v in pts:
                    # repère de la roue (braquée de a autour de la verticale passant par son centre)
                    px, py, pz = v[0] - x, v[1] - (MOD.R + dy), v[2] - z
                    q = (px * ca - pz * sa, py, px * sa + pz * ca)
                    q = (q[0] + x - cx, q[1], q[2])       # modèle d'essieu : centré sur l'essieu (mx)
                    d = max(_profondeur(q, m) for m in morc)
                    if d < pire[0]:
                        pire = (d, (roue, round(a, 2), tuple(round(c, 3) for c in v)))
        res["%+d_cm" % round(dy * 100)] = {"profondeur_min": round(pire[0], 4), "ou": pire[1]}
    res["braquages_rad"] = [round(braq[0], 2), round(braq[-1], 2)] if key == "tracteur" else None
    if res["+0_cm"]["profondeur_min"] < 0:
        sys.exit("convoi.py : %s : un moyeu sort de sa roue montée (%s)" % (key, res["+0_cm"]))
    res["jante_creuse"] = controle_jante_creuse(key, MOD, braq)
    return res


def controle_jante_creuse(key, MOD, braq):
    """19/12/2026 (roues A et B de convoi_roues : jante et moyeu en retrait du flanc) : l'enveloppe convexe de
    controle_moyeux comble le creux de la jante ; elle ne voit pas un tambour qui sort par le cône ou par le moyeu.
    Ici, des points pris sur les faces des tambours (grille de 6 x 6 par triangle, pas seulement les sommets : le
    milieu du couvercle d'un tambour n'en a pas), dans le repère de la roue (braquée pour l'avant), du côté extérieur de
    chaque pneu, comparés au profil du modèle du jeu (convoi_roues.profil). Rend la marge minimale (m) ; sort en erreur
    si un point dépasse."""
    import convoi_roues as CR
    if not CR.creuses():
        return None
    sorte = "tracteur" if key == "tracteur" else "remorque"
    w = MOD.TW
    centres = {"Wheel": 0.0, "Axle": MOD.TRACK if key == "tracteur" else MOD.X_OUT + (MOD.TW + MOD.GAP) / 2}
    pire = (9.0, None)
    for roue, faces in MOD.MOYEUX.get("faces", []):
        if roue == "visible":
            continue
        x, z, model, mx = MOD.PHYS[roue]
        tc = centres[model]
        for a in (braq if roue.startswith("Front") else [0.0]):
            ca, sa = math.cos(a), math.sin(a)
            for f in faces:
                for k in range(1, len(f) - 1):
                    A, B, Cc = (np.array(f[0]), np.array(f[k]), np.array(f[k + 1]))
                    for i in range(7):
                        for j in range(7 - i):
                            v = A + (B - A) * i / 6 + (Cc - A) * j / 6
                            px, py, pz = v[0] - x, v[1] - MOD.R, v[2] - z
                            qx = px * ca - pz * sa + x - (x + mx)
                            qz = px * sa + pz * ca
                            xo = abs(qx) - tc                       # depuis le milieu du pneu, vers l'extérieur
                            if xo <= 0:
                                continue
                            d = CR.profil(sorte, w, MOD.R, math.hypot(py, qz)) - xo
                            if d < pire[0]:
                                pire = (d, (roue, round(a, 2), tuple(round(float(c), 3) for c in v)))
    if pire[0] < 0:
        sys.exit("convoi.py : %s : un tambour sort par la jante creuse (%.4f, %s)" % (key, pire[0], pire[1]))
    return {"marge_min": round(pire[0], 4), "ou": pire[1]}


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ------------------------------------------------------------------ cuisson et peinture
def bake_vehicle(key, low, high, extra_occluders, opts, livrees=(), ztamb=None, zcap=None):
    """Cuisson de toutes les passes vers un objet de cuisson (caisse + roue + essieu joints, roues au loin).
    livrees (14/12/2026) : livrées en plus ; pour chacune, la seule passe de couleur, recuite avec ses teintes
    (passes « albedo_<livrée> »). ztamb (0.6.0) : îles des moyeux sombres (zone_tambours), leur occlusion recuite
    sans les roues (recuire_tambours). zcap (0.6.1) : îles du dessous du capot (zone_capot), leur occlusion recuite
    volets ouverts (recuire_capot)."""
    C.setup_cycles()
    # objet de cuisson : copies des légers, roues décalées
    tmp = []
    for part, shift in (("body", Vector()), ("wheel", OFFSET), ("axle", OFFSET + Vector((0, 4.0, 0)))):
        ob = low[part].copy(); ob.data = low[part].data.copy(); ob.location = shift
        bpy.context.scene.collection.objects.link(ob); tmp.append(ob)
    C.select_only(tmp)
    bpy.ops.object.join()
    target = bpy.context.view_layer.objects.active
    target.name = "cible_cuisson"
    # la cible (modèle léger) ne doit cacher ni éclairer rien : sinon elle couvre le détaillé (occlusion nulle)
    for attr in ("visible_camera", "visible_diffuse", "visible_glossy", "visible_transmission",
                 "visible_volume_scatter", "visible_shadow"):
        setattr(target, attr, False)
    # détaillés des roues décalés de même ; occluders (roues à leur place) pour l'occlusion de la caisse
    high["wheel"].location = OFFSET
    high["axle"].location = OFFSET + Vector((0, 4.0, 0))
    occ = []
    for model, pos in wheel_places(key, anime=True):
        src = high[model]
        o = src.copy(); o.location = pos
        bpy.context.scene.collection.objects.link(o); occ.append(o)
    # les modèles légers d'origine sont à la même place que les détaillés : hors des rayons pendant la cuisson
    hidden = [low[p] for p in ("body", "wheel", "axle")]
    for o in hidden:
        o.hide_render = True
    for o in extra_occluders:
        o.hide_render = False
    for ob in (high["wheel"], high["axle"]):
        ob["kv_plat"] = 1.0; ob["kv_h"] = 0.55
    srcs = [high["body"], high["wheel"], high["axle"]]
    S = 4 if "--vite" in opts else 16
    passes = {}
    t0 = time.time()
    todo = [("albedo", "EMIT", 8, True), ("ao", "AO", 32 if "--vite" in opts else 160, False),
            ("edge", "EMIT", S, False), ("geo", "EMIT", 1, False), ("noise", "EMIT", 1, False), ("mask", "EMIT", 1, False)]
    if variante(key) or LIVREE:
        # 0.5 : creux fins (occlusion à 6 cm : joints, fentes, pieds des pièces), pour la peinture des variantes
        todo.append(("cav", "AO", 24 if "--vite" in opts else 96, False))
    if FI.FINITION:
        todo.append(("pos", "EMIT", 1, False))      # P2 : position (boue autour des roues, coulures)
    world = bpy.context.scene.world.light_settings
    for pname, ptype, samples, use_decals in todo:
        if ptype == "EMIT":
            C.set_pass(srcs + [high["decals"]], pname)
        world.distance = 0.06 if pname == "cav" else 0.6
        img = C.new_float_image("passe_" + pname, BAKE, BAKE)
        sel = srcs + ([high["decals"]] if use_decals else [])
        # P1 : l'occlusion avec les portes ouvertes (le reste, couleur comprise, porte fermée : le camouflage continue
        # de la porte à la cabine)
        # P3 : la cheminée écartée de même (ecarter_portes) ; 0.6.1 : le générateur de la remorque dans toutes les
        # passes (PIECES_ECARTEES_PARTOUT : il touche le plateau)
        if ptype == "AO" and (portes_actives(key) or pieces_actives(key)):
            ouvertes = ecarter_portes([target, high["body"]])
        elif key in PIECES_ECARTEES_PARTOUT and pieces_actives(key):
            ouvertes = ecarter_portes([target, high["body"]], portes=False)
        else:
            ouvertes = None
        passes[pname] = C.bake(target, sel, ptype, img, samples)
        if ouvertes:
            refermer_portes(ouvertes)
        print("  %s : passe %-6s cuite (%.0f s)" % (key, pname, time.time() - t0))
    if ztamb is not None:
        recuire_tambours(key, target, srcs, occ, todo, passes, ztamb)
    if zcap is not None:
        recuire_capot(key, target, high, srcs, todo, passes, zcap)
    for lv in livrees:
        peinture(key, lv)                      # teintes de la livrée : les matières relisent C.CATS
        C.set_pass(srcs + [high["decals"]], "albedo")
        img = C.new_float_image("passe_albedo_" + lv, BAKE, BAKE)
        ecart = ecarter_portes([target, high["body"]], portes=False) if (
            key in PIECES_ECARTEES_PARTOUT and pieces_actives(key)) else None      # 0.6.1 : le générateur
        passes["albedo_" + lv] = C.bake(target, srcs + [high["decals"]], "EMIT", img, 8)
        if ecart:
            refermer_portes(ecart)
        print("  %s : couleur de la livrée %s cuite (%.0f s)" % (key, lv, time.time() - t0))
    if livrees:
        peinture(key)
    world.distance = 0.6
    for o in occ:
        bpy.data.objects.remove(o)
    for o in hidden:
        o.hide_render = False
    high["wheel"].location = Vector(); high["axle"].location = Vector()
    bpy.data.objects.remove(target)
    return passes


TAMBOUR_SOMBRE = 0.55        # 0.6.0 : lumière des tambours, occlusion nulle (assombrir_tambours)


def tris_cat(ob, cats, exclure=False):
    """Triangles uv (couche active) des faces dont la matière est d'une des catégories cats (exclure : des autres)."""
    me = ob.data
    uv = me.uv_layers.active.data
    tris = []
    for p in me.polygons:
        m = me.materials[p.material_index] if p.material_index < len(me.materials) else None
        if ((m.get("cat") if m else None) in cats) == exclure:
            continue
        L = [tuple(uv[i].uv) for i in p.loop_indices]
        tris += [(L[0], L[k], L[k + 1]) for k in range(1, len(L) - 1)]
    return tris


def zone_tambours(low):
    """0.6.0 (16/12/2026) : masque (BAKE x BAKE, ligne 0 = bas) des îles d'uv des tambours, moyeux et essieux sombres
    (catégorie « tambour » : m1070.moyeux, m1000.moyeux), élargies de 3 px sans empiéter sur les autres îles ; None
    sans tambours. À prendre après le dépliage, avant la cuisson (les matières portent encore leur catégorie)."""
    tamb = tris_cat(low["body"], ("tambour",))
    if not tamb:
        return None
    autres = tris_cat(low["body"], ("tambour",), exclure=True)
    for part in ("wheel", "axle"):
        autres += tris_cat(low[part], (), exclure=True)
    return C.dilate(C.raster_uv(tamb, BAKE, BAKE), 3) & ~C.raster_uv(autres, BAKE, BAKE)


def recuire_tambours(key, target, srcs, occ, todo, passes, zone):
    """0.6.0 (16/12/2026) : les tambours sont dans les roues montées, et on ne les voit que roue ôtée. Cuite avec les
    roues à leur place (occ), leur occlusion serait presque nulle (noir) : les passes d'occlusion (ao, cav) sont
    recuites sans les roues, et seules leurs îles (zone : zone_tambours) prennent ces valeurs."""
    world = bpy.context.scene.world.light_settings
    for o in occ:
        o.hide_render = True
    t0 = time.time()
    for pname, ptype, samples, _ in todo:
        if ptype != "AO" or pname not in passes:
            continue
        world.distance = 0.06 if pname == "cav" else 0.6
        img = C.new_float_image("passe_%s_tambours" % pname, BAKE, BAKE)
        p2 = C.bake(target, srcs, "AO", img, samples)
        passes[pname][zone] = p2[zone]
        print("  %s : passe %-6s recuite sans les roues pour les tambours (%d px, %.0f s)"
              % (key, pname, int(zone.sum()), time.time() - t0))
    world.distance = 0.6
    for o in occ:
        o.hide_render = False


def zone_capot(low):
    """0.6.1 (17/12/2026) : masque (BAKE x BAKE, ligne 0 = bas) des îles d'uv des matières vues seulement capot ouvert
    (m1070.CATS_CAPOT_DEDANS : doublure et tranches des volets, baie, moteur), élargies de 3 px sans empiéter sur les
    autres îles ; None sans capot. À prendre après le dépliage, avant la cuisson."""
    import m1070
    dedans = tris_cat(low["body"], m1070.CATS_CAPOT_DEDANS)
    if not dedans:
        return None
    autres = tris_cat(low["body"], m1070.CATS_CAPOT_DEDANS, exclure=True)
    for part in ("wheel", "axle"):
        autres += tris_cat(low[part], (), exclure=True)
    return C.dilate(C.raster_uv(dedans, BAKE, BAKE), 3) & ~C.raster_uv(autres, BAKE, BAKE)


def recuire_capot(key, target, high, srcs, todo, passes, zone):
    """0.6.1 (17/12/2026) : la baie, le moteur et le dessous des volets ne se voient que capot ouvert ; cuite capot
    fermé, leur occlusion serait presque noire (tout est enfermé). Les passes d'occlusion (ao, cav) sont recuites volets
    ouverts (ecarter_portes, capot=True ; portes ouvertes et cheminée écartée, comme la cuisson d'avant), et seules
    leurs îles (zone : zone_capot) prennent ces valeurs : la peau du capot garde l'occlusion du capot fermé."""
    world = bpy.context.scene.world.light_settings
    t0 = time.time()
    for pname, ptype, samples, _ in todo:
        if ptype != "AO" or pname not in passes:
            continue
        world.distance = 0.06 if pname == "cav" else 0.6
        ouverts = ecarter_portes([target, high["body"]], capot=True)
        img = C.new_float_image("passe_%s_capot" % pname, BAKE, BAKE)
        p2 = C.bake(target, srcs, "AO", img, samples)
        refermer_portes(ouverts)
        passes[pname][zone] = p2[zone]
        print("  %s : passe %-6s recuite volets ouverts pour le dessous du capot (%d px, %.0f s)"
              % (key, pname, int(zone.sum()), time.time() - t0))
    world.distance = 0.6


def finish_textures(key, passes, info=None, livree=None):
    """Peinture, masque, feux : tableaux finaux (ligne 0 = bas de l'image, comme Blender). livree : une livrée en plus
    (sa passe de couleur « albedo_<livrée> »), sinon LIVREE.
    0.4.0 : sur la remorque, la tôle larmée est un peu assombrie (convoi_moitie_b.assombrir_tole) : une fois la moitié B
    moins blanche, c'était la partie la plus claire du convoi."""
    V = VEH[key]
    if livree:
        peinture(key, livree)
        c = peindre(key, dict(passes, albedo=passes["albedo_" + livree]), livree)
        peinture(key)
    elif LIVREE:
        c = peindre(key, passes, LIVREE)
        if info is not None:
            info["livree"] = {"livree": LIVREE, "nom": LV.LIVREES[LIVREE]}
            if LIVREE == "otan":
                info["livree"]["couverture"] = LV.couverture(passes)
    elif variante(key):
        import convoi_tracteur_variantes as VA
        c = VA.paint_fini(passes, seed=V["seed"], peinture=VA.PEINT)
    else:
        c = C.paint(passes, seed=V["seed"], carc_ids=CARC[key])
    if key == "remorque" and not LIVREE:
        tole = np.round(passes["edge"][..., 1] * 32).astype(int) == C.CATS["tole"][0]
        sel = C.down2(tole[..., None].astype(np.float32))[..., 0] > 0.5
        before = MB.stats(C.down2(c), sel)
        c = MB.assombrir_tole(c, tole)
        if info is not None:
            info["tole_luminance"] = {"avant": before, "apres": MB.stats(C.down2(c), sel)}
    c = C.down2(c)
    c = C.grain(c, seed=V["seed"] * 101, amp=1.5 if LIVREE else 5.0)
    m = C.snap_mask(passes["mask"][::2, ::2])          # le masque : sans mélange (valeurs exactes)
    lights = C.lights_from_mask(m)
    return c, m, lights


def peindre(key, P, livree):
    """Peinture d'une livrée : celle des livrées (convoi_livrees.paint), ou, avec --finition (P2), celle de la
    finition (convoi_finitions.paint : roues et rayon pour la boue des passages de roues)."""
    if not FI.FINITION:
        return assombrir_tambours(LV.paint(P, livree), P)
    if key == "tracteur":
        import m1070
        r = m1070.R
    else:
        import m1000
        r = m1000.R
    roues = [(p.y, p.z) for _, p in wheel_places(key, anime=True)]
    return assombrir_tambours(FI.paint(P, livree, FI.FINITION, roues, r, remorque=(key == "remorque")), P)


def assombrir_tambours(c, P):
    """0.6.0 (16/12/2026) : tambours, moyeux et essieux sombres (îles P["tambour"] : zone_tambours) : l'olive sombre
    du châssis (couleur cuite : od2 à la teinte de la livrée), à l'ombre comme le dessous du tablier, sans la poussière
    ni la boue que la peinture met en bas des faces verticales : tout en bas, les tambours sortaient beige clair, comme
    des pièces posées (la version C refusée par le designer). Occlusion et creux (recuits sans les roues) gardés : le
    moyeu en saillie se lit. c : peinture (h x w x 3, 0-255) ; rend c."""
    t = P.get("tambour")
    if t is None:
        return c
    sm = C.smooth
    ao = np.clip(P["ao"][..., 0], 0, 1)
    cav = np.clip(P["cav"][..., 0], 0, 1) if "cav" in P else np.ones_like(ao)
    base = P["albedo"][..., :3] * 255.0 * (TAMBOUR_SOMBRE + 0.25 * ao ** 1.1)[..., None]
    base = base * (1.0 - 0.40 * (1.0 - sm(0.40, 0.72, cav)))[..., None]
    arete = sm(0.25, 0.55, P["edge"][..., 0] * sm(0.55, 0.9, ao)) * 0.25
    base = C.mixc(base, np.clip(base * 1.3 + 6.0, 0, 255), arete)
    return np.where(t[..., None], base, c)


def wheel_islands(low, T, pad=3):
    """14/12/2026 : masque (T x T, ligne 0 = bas) des îles d'uv de la roue et de l'essieu, élargies de pad px (la marge
    cuite autour) : les modèles de roue lisent toujours la texture 0 (le jeu ne change de skin que la caisse) ; ces
    pixels sont recopiés de la livrée 0 dans les autres. P3 (16/12/2026) : plus les îles des pièces statiques de la
    caisse (faces « kv_piece » : la cheminée, modèle au shader vehiclewheel, texture 0 de même)."""
    tris = []
    for part in ("wheel", "axle"):
        me = low[part].data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            L = [tuple(uv[i].uv) for i in p.loop_indices]
            tris += [(L[0], L[k], L[k + 1]) for k in range(1, len(L) - 1)]
    tris += tris_piece(low["body"])
    return C.dilate(C.raster_uv(tris, T, T), pad)


def tris_piece(ob, k=None):
    """P3 : triangles uv (couche active) des faces « kv_piece » d'un objet (k : celles de la pièce k ; sinon toutes)."""
    me = ob.data
    att = me.attributes.get("kv_piece")
    if att is None:
        return []
    vals = np.empty(len(me.polygons), np.int32)
    att.data.foreach_get("value", vals)
    uv = me.uv_layers.active.data
    tris = []
    for p in me.polygons:
        if vals[p.index] == 0 or (k is not None and vals[p.index] != k):
            continue
        L = [tuple(uv[i].uv) for i in p.loop_indices]
        tris += [(L[0], L[j], L[j + 1]) for j in range(1, len(L) - 1)]
    return tris


def export_essieu_anime(key, src, path):
    """14/12/2026 : FBX de l'essieu animé (ANIMES) : une copie du maillage de l'essieu src (déjà triangulé et exporté,
    mêmes uv), toute pondérée sur un os au centre (0, 0, 0), une action d'un tour ; puis contrôle du fichier écrit
    (controle_essieu_anime : arrête la cuisson s'il manque quelque chose).
    L'os est debout (vers +Z Blender, roulis 0). Dans le fichier, le nœud racine du squelette porte le changement
    d'axes (-90° autour de x) et l'os sa pose de repos (+90° autour de x) : au repos, l'os est dans le repère du
    fichier, sans rotation ; l'action n'a qu'une courbe qui bouge, la rotation autour de x (de 90 à -270°, un tour
    vers l'avant). Tout tourne autour de x : même un lecteur qui oublierait le nœud racine verrait l'essieu tourner
    sur son axe (au pire décalé d'un quart de tour, sans effet visible). La pile d'animation du FBX prend le
    nom de la scène (exportateur de Blender : une seule pile, globale, sans NLA) : la scène est renommée comme
    l'action le temps de l'export, sans « Armature| » devant (les FBX animés du jeu qui marchent ont des piles au
    nom nu : DoorFrontLeft_closing)."""
    name, bone, act = ANIMES[key]
    sc = bpy.context.scene
    me = src.data.copy(); me.name = name
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    ad = bpy.data.armatures.new("VehicleSkeleton")
    arm = bpy.data.objects.new("VehicleSkeleton", ad)
    sc.collection.objects.link(arm)
    C.select_only([arm])
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ad.edit_bones.new(bone)
    eb.head, eb.tail, eb.roll = (0.0, 0.0, 0.0), (0.0, 0.0, 0.25), 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    pref = bpy.context.preferences.edit
    interp = pref.keyframe_new_interpolation_type
    pref.keyframe_new_interpolation_type = "LINEAR"
    arm.animation_data_create()
    arm.animation_data.action = bpy.data.actions.new(act)
    pb = arm.pose.bones[bone]
    pb.rotation_mode = "XYZ"
    for f in range(IMAGES + 1):
        pb.rotation_euler = (-2.0 * math.pi * f / IMAGES, 0.0, 0.0)
        pb.keyframe_insert("rotation_euler", frame=f)
    pref.keyframe_new_interpolation_type = interp
    keep = (sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base)
    sc.name, sc.frame_start, sc.frame_end = act, 0, IMAGES
    sc.render.fps, sc.render.fps_base = IPS, 1.0
    sc.frame_set(0)
    C.select_only([ob, arm], active=ob)
    bpy.ops.export_scene.fbx(filepath=path, **C.EXPORT_ANIM)
    sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base = keep
    sc.frame_set(1)
    for o in (ob, arm):
        bpy.data.objects.remove(o)
    out = controle_essieu_anime(path, os.path.join(os.path.dirname(path), VEH[key]["name"] + "Axle.fbx"), bone, act)
    print("  %s : %s.fbx : os %s, action %s, %d images, %d triangles"
          % (key, name, out["os"], out["piles"], out["images"], out["triangles"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def _fbx_lire(path):
    """Éléments utiles d'un FBX binaire (lecteur de Blender) : réglages globaux, objets par type, géométries."""
    from io_scene_fbx import parse_fbx
    root, version = parse_fbx.parse(path)
    out = {"version": version, "glob": {}, "objets": {}, "geo": [], "courbes": [], "modeles": {}, "piles": {}}
    for e in root.elems:
        if e.id == b"GlobalSettings":
            for p in e.elems:
                if p.id == b"Properties70":
                    for q in p.elems:
                        out["glob"][q.props[0].decode()] = q.props[4:]
        if e.id != b"Objects":
            continue
        for o in e.elems:
            nom = o.props[1].decode("utf-8", "replace").split("\x00")[0]
            sub = o.props[2].decode() if isinstance(o.props[2], bytes) else ""
            out["objets"].setdefault((o.id.decode(), sub), []).append(nom)
            sous = {x.id: x for x in o.elems}
            if o.id == b"Geometry":
                uvs = sum(1 for x in o.elems if x.id == b"LayerElementUV")
                out["geo"].append((np.array(sous[b"Vertices"].props[0]).reshape(-1, 3),
                                   len(sous[b"PolygonVertexIndex"].props[0]) // 3, uvs))
            elif o.id == b"AnimationCurve":
                out["courbes"].append((np.array(sous[b"KeyTime"].props[0], np.int64),
                                       np.array(sous[b"KeyValueFloat"].props[0], np.float64)))
            elif o.id in (b"Model", b"AnimationStack"):
                props = {}
                for x in o.elems:
                    if x.id == b"Properties70":
                        for q in x.elems:
                            props[q.props[0].decode()] = q.props[4:]
                out["modeles" if o.id == b"Model" else "piles"][nom] = props
    return out


def controle_uv1(path):
    """P2 : relit la caisse écrite (FBX) : deux couches d'uv, la 1re l'atlas, la 2e dans [0, 1] et dans les zones des
    planches (convoi_uv_degats.controle_fbx) ; rend {couches, triangles, ecarts}."""
    from io_scene_fbx import parse_fbx
    root, _ = parse_fbx.parse(path)
    ecarts, couches, tris = [], [], 0
    for e in root.elems:
        if e.id != b"Objects":
            continue
        for o in e.elems:
            if o.id != b"Geometry":
                continue
            sous = {x.id: x for x in o.elems}
            tris += len(sous[b"PolygonVertexIndex"].props[0]) // 3
            for x in o.elems:
                if x.id != b"LayerElementUV":
                    continue
                f = {y.id: y.props[0] for y in x.elems if y.props}
                uv, idx = f.get(b"UV", ()), f.get(b"UVIndex")
                ids = idx if idx is not None else range(len(uv) // 2)
                couches.append([(uv[2 * i], uv[2 * i + 1]) for i in ids])
    if len(couches) != 2:
        ecarts.append("%d couches d'uv (attendu 2)" % len(couches))
    else:
        ecarts += UVD.controle_fbx(couches[1])
    return {"couches_uv": len(couches), "triangles": tris, "ecarts": ecarts}


def controle_essieu_anime(path, path_essieu, bone, act):
    """Contrôle du FBX animé, relu tel qu'écrit : une pile nommée act, un os bone (et rien d'autre comme os), une peau
    et une pose de liaison, IMAGES images à IPS i/s ; une seule courbe qui bouge, linéaire (pas constant), -360° en
    tout (l'angle baisse : autour de +x du fichier, le haut du pneu part vers -z du fichier, l'avant du véhicule),
    partant de la pose de repos de l'os ; racine et os sans translation et ne tournant qu'autour de x, la racine et
    l'os se compensant au repos ; le maillage aux mêmes coordonnées que celui de l'essieu statique (mêmes sommets,
    mêmes triangles, deux couches d'uv). Rend {ecarts: [...], ...}."""
    F, E = _fbx_lire(path), _fbx_lire(path_essieu)
    ob = F["objets"]
    ecarts = []
    piles = [n.split("\x00")[0] for n in ob.get(("AnimationStack", ""), [])]
    os_ = ob.get(("Model", "LimbNode"), [])
    if piles != [act]:
        ecarts.append("piles d'animation %s (attendu [%s])" % (piles, act))
    if os_ != [bone]:
        ecarts.append("os %s (attendu [%s])" % (os_, bone))
    if len(ob.get(("Deformer", "Skin"), [])) != 1 or len(ob.get(("Deformer", "Cluster"), [])) != 1:
        ecarts.append("peau : %s" % {k: v for k, v in ob.items() if k[0] == "Deformer"})
    if not ob.get(("Pose", "BindPose")):
        ecarts.append("pas de pose de liaison")
    # la durée : celle de la pile (LocalStop) et la dernière clé des courbes, comme pour les portes ; TimeSpanStop des
    # réglages globaux vaut toujours 1 s chez l'exporteur de Blender (juste pour l'essieu par hasard : 30 images à 30 i/s)
    fin = F["piles"].get(act, {}).get("LocalStop", [0])[0]
    cles = max((int(t[-1]) for t, _ in F["courbes"] if len(t)), default=0)
    images = round(fin / FBX_SECONDE * IPS)
    if images != IMAGES or abs(fin - IMAGES * FBX_SECONDE / IPS) > FBX_SECONDE / IPS / 100 or \
            abs(cles - fin) > FBX_SECONDE / IPS / 100:
        ecarts.append("durée : pile %s, dernière clé %s (attendu %d images)" % (fin, cles, IMAGES))
    lcl = F["modeles"].get(bone, {})
    rac = F["modeles"].get(next(iter(ob.get(("Model", "Null"), [""]))), {})
    rx = 0.0
    for nom, m in (("os", lcl), ("racine", rac)):
        t_, r_ = m.get("Lcl Translation", [0, 0, 0]), m.get("Lcl Rotation", [0, 0, 0])
        if max(abs(x) for x in t_) > 1e-4 or max(abs(x) for x in r_[1:]) > 1e-4 or "PreRotation" in m:
            ecarts.append("%s au repos : translation %s, rotation %s" % (nom, t_, r_))
        rx += r_[0]
    if abs((rx + 180.0) % 360.0 - 180.0) > 1e-3:
        ecarts.append("racine et os au repos : %.3f° autour de x au lieu de 0" % rx)
    bouge = [(t, v) for t, v in F["courbes"] if np.ptp(v) > 1e-3]
    if len(bouge) != 1:
        ecarts.append("%d courbes qui bougent (attendu 1 : rotation x)" % len(bouge))
    else:
        t, v = bouge[0]
        pas = np.diff(v)
        r0 = lcl.get("Lcl Rotation", [0.0])[0]
        if len(v) != IMAGES + 1 or abs(v[0] - r0) > 1e-3 or abs(v[-1] - v[0] + 360.0) > 1e-3 or np.ptp(pas) > 1e-3:
            ecarts.append("courbe de rotation : %d clés, de %.3f à %.3f (repos %.3f)" % (len(v), v[0], v[-1], r0))
    (va, ta, ua), (vb, tb, ub) = F["geo"][0], E["geo"][0]
    if ta != tb or len(va) != len(vb) or ua != 2:
        ecarts.append("maillage : %d triangles, %d couches d'uv (essieu : %d)" % (ta, ua, tb))
    else:
        d = np.abs(np.sort(va, axis=0) - np.sort(vb, axis=0)).max()
        if d > 1e-4:
            ecarts.append("sommets décalés de %.4f par rapport à l'essieu statique" % d)
    return {"fichier": os.path.basename(path), "os": bone, "piles": piles, "images": images, "ips": IPS,
            "courbes_qui_bougent": len(bouge), "rotation": [round(float(bouge[0][1][0]), 3),
                                                            round(float(bouge[0][1][-1]), 3)] if bouge else None,
            "cles": len(bouge[0][1]) if bouge else 0, "triangles": ta, "couches_uv": ua,
            "version_fbx": F["version"], "ecarts": ecarts}


# ------------------------------------------------------------------ P1 : portes qui s'ouvrent
def separer_faces(body, col, attr, anim):
    """Sépare de la caisse cuite les faces dont l'attribut attr vaut 1 ou 2 (P1 : « kv_porte » ; 0.6.1 :
    « kv_rampe ») ; rend {k: objet} (objets nommés d'après anim[k][0]), leurs faces retirées de la caisse. Mêmes
    sommets, mêmes uv, mêmes matières (donc mêmes zones du masque)."""
    import bmesh
    out = {}
    for k in sorted(anim):                    # 1 et 2 (portes, rampes) ; 1 (P3 : la cheminée)
        me = body.data.copy()
        bm = bmesh.new(); bm.from_mesh(me)
        lay = bm.faces.layers.int.get(attr)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != k], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(anim[k][0], me)
        col.objects.link(ob)
        out[k] = ob
    bm = bmesh.new(); bm.from_mesh(body.data)
    lay = bm.faces.layers.int.get(attr)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != 0], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(body.data); bm.free()
    return out


def separer_portes(body, col):
    """P1 : sépare les portes de la caisse cuite (faces « kv_porte » : 1 gauche, 2 droite) ; rend {k: objet}."""
    return separer_faces(body, col, "kv_porte", PORTES_ANIM)


def separer_rampes(body, col):
    """0.6.1 : sépare les rampes de la caisse cuite (faces « kv_rampe » : 1 gauche, 2 droite) ; rend {k: objet}. Le
    tube de charnière, la barre de feux et les planches rayées ne portent pas « rampe » : ils restent dans la caisse."""
    return separer_faces(body, col, "kv_rampe", RAMPES_ANIM)


def separer_pieces(body, col, key="tracteur"):
    """P3 : sépare de la caisse cuite les pièces statiques (faces « kv_piece » : 1 la cheminée ; 0.6.1, remorque : 1 le
    générateur) ; rend {k: objet}. Le tronçon de l'échappement ne porte pas « piece » : il reste dans la caisse."""
    return separer_faces(body, col, "kv_piece", pieces_stat(key))


def _fbx_couches_uv(path):
    """Couches d'uv de chaque géométrie d'un FBX binaire (lecteur de Blender) : [[[(u, v) par coin], ...], ...]."""
    from io_scene_fbx import parse_fbx
    root, _ = parse_fbx.parse(path)
    out = []
    for e in root.elems:
        if e.id != b"Objects":
            continue
        for o in e.elems:
            if o.id != b"Geometry":
                continue
            couches = []
            for x in o.elems:
                if x.id != b"LayerElementUV":
                    continue
                f = {y.id: y.props[0] for y in x.elems if y.props}
                uv, idx = f.get(b"UV", ()), f.get(b"UVIndex")
                ids = idx if idx is not None else range(len(uv) // 2)
                couches.append([(uv[2 * i], uv[2 * i + 1]) for i in ids])
            out.append(couches)
    return out


def export_piece_statique(k, ob, path, base, key="tracteur"):
    """P3 : FBX statique de la pièce k (PIECES_STAT : la cheminée ; 0.6.1, remorque : PIECES_STAT_REMORQUE, le
    générateur) : son maillage (cuit, séparé de la caisse), recentré sur l'offset de la pièce (piece_offset :
    m1070.CHEMINEE, m1000.GEN ; repère du script), une matière, deux couches d'uv identiques (convoi_commun.export_fbx,
    uv_sets=2 : shader vehiclewheel, comme les roues). Contrôlé (controle_piece_statique) ; arrête la cuisson s'il
    manque quelque chose. Après l'export, l'objet reste dans le .blend, posé à sa place."""
    name, part = pieces_stat(key)[k]
    off = piece_offset(key)
    me = ob.data
    cats = sorted({str(me.materials[p.material_index].get("cat")) for p in me.polygons
                   if p.material_index < len(me.materials)})
    h = np.array(C.to_mesh(off))
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) - h
    me.vertices.foreach_set("co", co.ravel())
    me.update()
    ob.name = me.name = name
    ob.location = (0.0, 0.0, 0.0)
    C.export_fbx(ob, path, base, uv_sets=2)
    ob.location = Vector(h)
    out = controle_piece_statique(path, cats, co)
    out.update(piece=part, offset_script=list(off), rotate=[0.0, 0.0, 0.0])
    print("  %s : %s.fbx (pièce %s) : %d triangles, %d couches d'uv (la 2e = la 1re : %s), matières %s ; "
          "boîte du fichier %s" % (key, name, part, out["triangles"], out["couches_uv"], out["uv_identiques"],
                                   ", ".join(cats), out["boite_fichier"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def export_moitie_b(hbo, c):
    """0.7.0 : la moitié B de la soucoupe en modèle à part (MOITIE_B_PIECE, pièce cachée KV_CargoSaucer, offset 0) :
    sa texture = le carré CARRE de l'atlas fini de la remorque (le carré de soucoupe.png, sali par
    convoi_moitie_b.salir_moitie_b ; le même dans les trois livrées), ses uv ramenées du carré à [0, 1], deux couches
    d'uv égales (shader vehiclewheel). Contrôlé comme le générateur (controle_piece_statique) ; arrête la cuisson s'il
    manque quelque chose. L'objet reste dans le .blend, avec sa texture."""
    name, part = MOITIE_B_PIECE
    T = c.shape[0]
    x0, y0, x1, y1 = CARRE
    q = c[int(round(y0 * T)):int(round(y1 * T)), int(round(x0 * T)):int(round(x1 * T))]   # ligne 0 = bas (v = 0)
    png = os.path.join(TEXTURES, name + ".png")
    C.save_png(q, png)
    me = hbo.data
    uvl = me.uv_layers[0].data
    uv = np.empty(len(uvl) * 2, np.float32)
    uvl.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    uv = (uv - np.array([x0, y0], np.float32)) / np.array([x1 - x0, y1 - y0], np.float32)
    eps = 1e-4
    if uv.min() < -eps or uv.max() > 1 + eps:
        sys.exit("convoi.py : uv de la moitié B hors de son carré (%.4f à %.4f)" % (uv.min(), uv.max()))
    uvl.foreach_set("uv", np.clip(uv, 0.0, 1.0).ravel())
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    ob_name = hbo.name
    hbo.name = me.name = name
    path = os.path.join(MODELS, name + ".fbx")
    C.export_fbx(hbo, path, name, uv_sets=2)
    hbo.name = ob_name
    out = controle_piece_statique(path, [], co)
    out.update(piece=part, offset_script=[0.0, 0.0, 0.0], rotate=[0.0, 0.0, 0.0], texture=name + ".png",
               taille_texture=list(q.shape[:2]))
    me.materials.clear(); me.materials.append(viewer_material(name, png))
    print("  remorque : %s.fbx (pièce %s) : %d triangles, %d couches d'uv (la 2e = la 1re : %s) ; texture %s %d x %d ; "
          "boîte du fichier %s" % (name, part, out["triangles"], out["couches_uv"], out["uv_identiques"],
                                   name + ".png", q.shape[1], q.shape[0], out["boite_fichier"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def controle_piece_statique(path, cats, attendu):
    """P3 : relit le FBX statique d'une pièce : une géométrie, des triangles, deux couches d'uv égales et dans [0, 1]
    (vehiclewheel lit la 2e), les sommets attendus (repère de Blender, recentrés) dans le repère du fichier
    (x, z, -y de Blender : export axis_forward -Z, axis_up Y), aucun os ni animation ; les matières dans FIXES."""
    F = _fbx_lire(path)
    ecarts = []
    if len(F["geo"]) != 1:
        ecarts.append("%d géométries (attendu 1)" % len(F["geo"]))
    v, ntri, nuv = F["geo"][0]
    if F["objets"].get(("Model", "LimbNode")) or F["courbes"]:
        ecarts.append("os ou animation dans un modèle statique")
    couches = _fbx_couches_uv(path)[0]
    egales = len(couches) == 2 and all(abs(a[0] - b[0]) < 1e-7 and abs(a[1] - b[1]) < 1e-7
                                       for a, b in zip(couches[0], couches[1]))
    if len(couches) != 2 or not egales:
        ecarts.append("%d couches d'uv, la 2e égale à la 1re : %s (vehiclewheel lit la 2e)" % (len(couches), egales))
    hors = sum(1 for c in couches for u, w in c if not (0.0 <= u <= 1.0 and 0.0 <= w <= 1.0))
    if hors:
        ecarts.append("%d coins d'uv hors de [0, 1]" % hors)
    att = np.stack([attendu[:, 0], attendu[:, 2], -attendu[:, 1]], axis=1)
    if len(v) != len(att):
        ecarts.append("%d sommets dans le fichier, %d attendus" % (len(v), len(att)))
    else:
        d = np.abs(np.sort(v, axis=0) - np.sort(att, axis=0)).max()
        if d > 1e-4:
            ecarts.append("sommets décalés de %.4f (repère du fichier)" % d)
    mauvaises = [c for c in cats if c not in FIXES and c not in FIXES_EN_PLUS]
    if mauvaises:
        ecarts.append("matières repeintes par la livrée dans un modèle vehiclewheel : %s" % mauvaises)
    return {"fichier": os.path.basename(path), "triangles": int(ntri), "couches_uv": len(couches),
            "uv_identiques": bool(egales), "matieres": cats,
            "boite_fichier": [[round(float(x), 3) for x in v.min(0)], [round(float(x), 3) for x in v.max(0)]],
            "version_fbx": F["version"], "ecarts": ecarts}


def controle_secours():
    """P3 : la roue de secours du jeu (KV_ArmyTractorWheel, m1070.roue_secours : posée en m1070.SECOURS, rotate 0)
    contre celle de la caisse d'avant (m1070.tanks sans P3), et le support C : plateau, tête et poteau cachés par la
    roue montée (dans le 22-gone de la roue, rayon inscrit, ou dans le berceau) ; berceau et joues en partie dessous
    (visibles, ils la portent). Pièces P3 (roue, support, cheminée, tronçon) devant m1070.Z_BLOC. Repère du script ;
    points pris sur les faces (grille de 7 x 7), pas seulement aux sommets. Rend {..., ecarts}."""
    import m1070
    x0, y0, z0 = m1070.SECOURS
    ecarts = []

    def faces(g, pred=lambda P: True):
        return [f[0] for P in g.parts if pred(P) for f in P["faces"]]

    def boite(fs):
        p = np.array([q for f in fs for q in f])
        return p.min(0), p.max(0)
    garde = m1070.P3
    try:
        m1070.P3 = False
        g_old = C.Geo(False)
        m1070.tanks(g_old)
    finally:
        m1070.P3 = garde
    old = faces(g_old, lambda P: any(f[1] == "pneu" for f in P["faces"]))
    g_new = C.Geo(False)
    m1070.roue_secours(g_new)
    new = faces(g_new)
    (a0, a1), (b0, b1) = boite(old), boite(new)

    def rayon(fs):
        p = np.array([q for f in fs for q in f])
        return float(np.hypot(p[:, 1] - y0, p[:, 2] - z0).max())
    roue = {"centre_avant": [round(float(v), 4) for v in (a0 + a1) / 2],
            "centre_jeu": [round(float(v), 4) for v in (b0 + b1) / 2],
            "rayon_avant": round(rayon(old), 4), "rayon_jeu": round(rayon(new), 4),
            "largeur_avant": round(float(a1[0] - a0[0]), 4), "largeur_jeu": round(float(b1[0] - b0[0]), 4),
            "x_avant": [round(float(a0[0]), 4), round(float(a1[0]), 4)],
            "x_jeu": [round(float(b0[0]), 4), round(float(b1[0]), 4)],
            "faces_avant": len(old), "faces_jeu": len(new)}
    d = np.abs((a0 + a1) / 2 - (b0 + b1) / 2).max()
    if d > 1e-3 or abs(roue["rayon_avant"] - roue["rayon_jeu"]) > 1e-3:
        ecarts.append("la roue du jeu n'est pas à la place de l'ancienne (%.4f)" % d)
    # support : chaque pièce, points pris sur ses faces
    g_s = C.Geo(False)
    m1070.support_secours(g_s)
    noms = ("plateau", "tete", "poteau", "berceau", "joue_avant", "joue_arriere")
    w = m1070.TW / 2
    r_in = m1070.R * math.cos(math.pi / 22)
    br = g_s.parts[3]
    bmin, bmax = boite(faces(g_s, lambda P: P is br))

    def points(fs, n=7):
        out = []
        for f in fs:
            f = np.array(f)
            for i in range(n):
                for j in range(n):
                    s, t = i / (n - 1), j / (n - 1)
                    if len(f) == 4:
                        out.append((1 - s) * (1 - t) * f[0] + s * (1 - t) * f[1] + s * t * f[2] + (1 - s) * t * f[3])
                    else:
                        c = f.mean(0)
                        out.append(c + (f[int(s * (len(f) - 1))] - c) * t)
        return np.array(out)
    sup = {}
    for nom, P in zip(noms, g_s.parts):
        p = points([f[0] for f in P["faces"]])
        dans_roue = (np.abs(p[:, 0] - x0) <= w + 1e-6) & (np.hypot(p[:, 1] - y0, p[:, 2] - z0) <= r_in + 1e-6)
        dans_berceau = np.all((p >= bmin - 1e-6) & (p <= bmax + 1e-6), axis=1) if nom != "berceau" else \
            np.zeros(len(p), bool)
        cache = dans_roue | dans_berceau
        sup[nom] = {"points": int(len(p)), "caches_roue_montee": round(float(cache.mean()), 3)}
        if nom in ("plateau", "tete", "poteau") and not cache.all():
            ecarts.append("%s : %d points visibles roue montée" % (nom, int((~cache).sum())))
    # rien derrière Z_BLOC (le col de la M1000 en virage), rien qui dépasse le flanc de la caisse (HALF)
    g_c = C.Geo(False)
    m1070.cheminee(g_c)
    tout = faces(g_s) + new + faces(g_c)
    zmin = min(q[2] for f in tout for q in f)
    xmin = min(q[0] for f in tout for q in f)
    if zmin <= m1070.Z_BLOC:
        ecarts.append("pièce P3 derrière Z_BLOC (z %.3f)" % zmin)
    if xmin < -m1070.HALF:
        ecarts.append("pièce P3 hors du flanc (x %.3f < -%.3f)" % (xmin, m1070.HALF))
    return {"roue": roue, "support": sup, "z_min_pieces": round(zmin, 3), "z_bloc": m1070.Z_BLOC,
            "x_min_pieces": round(xmin, 3), "demi_largeur": m1070.HALF, "ecarts": ecarts}


def export_porte(k, ob, path, base):
    """P1 : FBX de la porte k (PORTES_ANIM) : son maillage (déjà cuit, séparé de la caisse), recentré sur la
    charnière, sur un os debout (export_piece_os) ; l'action fait tourner l'os autour de son axe y (la verticale), de
    l'angle d'ouverture à 0, adoucie aux deux bouts (cosinus). Puis contrôlé (controle_porte) et relu par le lecteur
    FBX de Blender (relire_porte) : arrête la cuisson s'il manque quelque chose."""
    name, bone, act = PORTES_ANIM[k]
    h = np.array(charniere_blender(k))
    a0 = math.radians(angle_porte(k))
    ferme = export_piece_os(ob, path, base, PORTES_ANIM[k], IMAGES_PORTE, h,
                            lambda f: (0.0, a0 * 0.5 * (1.0 + math.cos(math.pi * f / IMAGES_PORTE)), 0.0))
    out = controle_porte(path, k, ferme - h)
    relu = relire_porte(path, k, ferme)
    out["ecarts"] += relu.pop("ecarts")
    out.update(relu)
    print("  tracteur : %s.fbx : os %s, action %s, %d images, %d triangles ; relu : fermée à %.4f près, ouverte à "
          "%.1f°, %d sommets dans la cabine en s'ouvrant"
          % (name, bone, out["piles"], out["images"], out["triangles"], out["ecart_ferme"], out["angle_ouvert"],
             out["sommets_dans_la_cabine"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def export_rampe(k, ob, path, base):
    """0.6.1 : FBX de la rampe k (RAMPES_ANIM), fait comme les portes : son maillage (cuit, séparé de la caisse),
    recentré sur la charnière à x 0 (charniere_rampes_blender), sur un os debout (export_piece_os : son axe x est
    celui de Blender, l'axe de la charnière) ; l'action fait tourner l'os autour de son x, de rampes_anim.ANGLE_JEU
    (rampe abaissée, image 0 ; positif autour de +X de Blender : le haut part vers l'arrière) à 0 (relevée, pose de
    repos, image IMAGES_RAMPE), courbe du mouvement B (rampes_anim.fermeture). Puis contrôlé (controle_rampe) et relu
    (relire_rampe) : arrête la cuisson s'il manque quelque chose."""
    import rampes_anim as RA
    name, bone, act = RAMPES_ANIM[k]
    h = np.array(charniere_rampes_blender())
    relevee = export_piece_os(ob, path, base, RAMPES_ANIM[k], IMAGES_RAMPE, h,
                              lambda f: (math.radians(RA.fermeture(f, IMAGES_RAMPE)), 0.0, 0.0))
    out = controle_rampe(path, k, relevee - h)
    relu = relire_rampe(path, k, relevee)
    out["ecarts"] += relu.pop("ecarts")
    out.update(relu)
    print("  remorque : %s.fbx : os %s, action %s, %d images, %d triangles ; relu : relevée à %.5f près, abaissée "
          "à %.2f° (point le plus bas y %.3f), au plus bas y %.3f sur toute la course"
          % (name, bone, out["piles"], out["images"], out["triangles"], out["ecart_relevee"], out["angle_abaissee"],
             out["y_min_abaissee"], out["y_min_course"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def export_piece_os(ob, path, base, noms, images, h, pose):
    """Pièce à un os (P1 : portes ; 0.6.1 : rampes) : le maillage de ob (déjà cuit, séparé de la caisse), triangulé,
    une matière, une couche d'uv (shader vehicle, comme la caisse), recentré sur h (repère de Blender) ; tout pondéré
    sur un os à l'origine, debout (vers +z de Blender, roulis 0 : ses axes x, y sont le x et le z de Blender) ;
    l'action noms[2] : pose(f) (angles d'Euler XYZ de l'os, radians) aux images 0 à images, à IPS i/s. Exporté comme
    les essieux animés (EXPORT_ANIM, pile au nom de l'action), la scène à la dernière image (pose de repos : le
    maillage s'écrit sans déformation). Après l'export, l'objet reste dans le .blend, posé en h. Rend les sommets
    d'avant (repère de Blender, à leur place dans la caisse)."""
    import bmesh
    name, bone, act = noms
    sc = bpy.context.scene
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    m = bpy.data.materials.get(base) or bpy.data.materials.new(base)
    me.materials.clear(); me.materials.append(m)
    for p in me.polygons:
        p.material_index = 0
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    me.uv_layers.active_index = 0
    ferme = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", ferme)
    ferme = ferme.reshape(-1, 3)
    me.vertices.foreach_set("co", (ferme - h).ravel())
    me.update()
    ob.name = me.name = name
    ob.location = (0.0, 0.0, 0.0)
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    ad = bpy.data.armatures.new("VehicleSkeleton")
    arm = bpy.data.objects.new("VehicleSkeleton", ad)
    sc.collection.objects.link(arm)
    C.select_only([arm])
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ad.edit_bones.new(bone)
    eb.head, eb.tail, eb.roll = (0.0, 0.0, 0.0), (0.0, 0.0, 0.25), 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    pref = bpy.context.preferences.edit
    interp = pref.keyframe_new_interpolation_type
    pref.keyframe_new_interpolation_type = "LINEAR"
    arm.animation_data_create()
    arm.animation_data.action = bpy.data.actions.new(act)
    pb = arm.pose.bones[bone]
    pb.rotation_mode = "XYZ"
    for f in range(images + 1):
        pb.rotation_euler = pose(f)
        pb.keyframe_insert("rotation_euler", frame=f)
    pref.keyframe_new_interpolation_type = interp
    keep = (sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base)
    sc.name, sc.frame_start, sc.frame_end = act, 0, images
    sc.render.fps, sc.render.fps_base = IPS, 1.0
    sc.frame_set(images)
    C.select_only([ob, arm], active=ob)
    bpy.ops.export_scene.fbx(filepath=path, **C.EXPORT_ANIM)
    sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base = keep
    sc.frame_set(1)
    ob.modifiers.remove(mod)
    ob.parent = None
    ob.vertex_groups.clear()
    acts = arm.animation_data.action
    bpy.data.objects.remove(arm)
    bpy.data.armatures.remove(ad)
    bpy.data.actions.remove(acts)
    ob.location = Vector(h)                 # dans le .blend : l'objet à sa charnière, la pièce à sa place
    return ferme


def _fbx_courbes(path):
    """Courbes d'un FBX relié à leur cible : [(propriété du nœud, nom du nœud, axe, valeurs)] (AnimationCurve ->
    AnimationCurveNode -> Model, par les liens « OP » de la section Connections)."""
    from io_scene_fbx import parse_fbx
    root, _ = parse_fbx.parse(path)
    objs, liens = {}, []
    for e in root.elems:
        if e.id == b"Objects":
            for o in e.elems:
                objs[o.props[0]] = o
        elif e.id == b"Connections":
            liens = [c.props for c in e.elems]
    nom = lambda o: o.props[1].decode("utf-8", "replace").split("\x00")[0]  # noqa: E731
    out = []
    for c in liens:
        if c[0] != b"OP" or len(c) < 4:
            continue
        cur, cn = objs.get(c[1]), objs.get(c[2])
        if cur is None or cur.id != b"AnimationCurve" or cn is None or cn.id != b"AnimationCurveNode":
            continue
        vals = np.array(next(x for x in cur.elems if x.id == b"KeyValueFloat").props[0], np.float64)
        for d in liens:
            if d[0] == b"OP" and len(d) > 3 and d[1] == c[2] and objs.get(d[2]) is not None and \
                    objs[d[2]].id == b"Model":
                out.append((d[3].decode(), nom(objs[d[2]]), c[3].decode(), vals))
    return out


def controle_porte(path, k, attendu):
    """P1 : contrôle du FBX d'une porte (controle_piece_os) : IMAGES_PORTE images, de l'angle d'ouverture
    (± m1070.OUVERTURE) à la porte fermée."""
    import m1070
    return controle_piece_os(path, PORTES_ANIM[k], IMAGES_PORTE, m1070.OUVERTURE, attendu, "la porte")


def controle_rampe(path, k, attendu):
    """0.6.1 : contrôle du FBX d'une rampe (controle_piece_os) : IMAGES_RAMPE images, de la rampe abaissée
    (rampes_anim.ANGLE_JEU) à la rampe relevée, autour de l'axe x du fichier, image par image sur la courbe du
    mouvement B (rampes_anim.fermeture)."""
    import rampes_anim as RA
    return controle_piece_os(path, RAMPES_ANIM[k], IMAGES_RAMPE, RA.ANGLE_JEU, attendu, "la rampe", axe_attendu="d|X",
                             courbe=lambda f: RA.fermeture(f, IMAGES_RAMPE))


def controle_piece_os(path, noms, n_images, amplitude, attendu, quoi, axe_attendu=None, courbe=None):
    """P1 (portes), 0.6.1 (rampes) : contrôle du FBX d'une pièce à un os, relu tel qu'écrit : une pile nommée comme
    l'action, un os (et rien d'autre comme os), une peau, une pose de liaison, n_images images à IPS i/s ; racine et
    os sans translation ; une seule courbe qui bouge, la rotation de l'os (axe_attendu : sur cet axe du fichier), de
    ± amplitude degrés à sa valeur de repos, sans revenir en arrière (courbe : écart à la valeur de repos image par
    image, en degrés, au signe près) ; le maillage : les sommets attendus (attendu, repère de Blender, recentrés sur
    la charnière, passés dans le repère du fichier), une couche d'uv. Rend {ecarts: [...], ...}."""
    name, bone, act = noms
    F = _fbx_lire(path)
    ob = F["objets"]
    ecarts = []
    piles = [n.split("\x00")[0] for n in ob.get(("AnimationStack", ""), [])]
    os_ = ob.get(("Model", "LimbNode"), [])
    if piles != [act]:
        ecarts.append("piles d'animation %s (attendu [%s])" % (piles, act))
    if os_ != [bone]:
        ecarts.append("os %s (attendu [%s])" % (os_, bone))
    if len(ob.get(("Deformer", "Skin"), [])) != 1 or len(ob.get(("Deformer", "Cluster"), [])) != 1:
        ecarts.append("peau : %s" % {kk: v for kk, v in ob.items() if kk[0] == "Deformer"})
    if not ob.get(("Pose", "BindPose")):
        ecarts.append("pas de pose de liaison")
    # la durée : celle de la pile (LocalStop) et la dernière clé des courbes ; pas TimeSpanStop des réglages globaux,
    # que l'exporteur de Blender écrit toujours à 1 s (30 images, ce qui tombe juste pour l'essieu, pas ici)
    pile = F["piles"].get(act, {})
    fin = pile.get("LocalStop", [0])[0]
    cles = max((int(t[-1]) for t, _ in F["courbes"] if len(t)), default=0)
    images = round(fin / FBX_SECONDE * IPS)
    if images != n_images or abs(fin - n_images * FBX_SECONDE / IPS) > FBX_SECONDE / IPS / 100 or \
            abs(cles - fin) > FBX_SECONDE / IPS / 100:
        ecarts.append("durée : pile %s, dernière clé %s (attendu %d images)" % (fin, cles, n_images))
    lcl = F["modeles"].get(bone, {})
    rac = F["modeles"].get(next(iter(ob.get(("Model", "Null"), [""]))), {})
    for nom, mm in (("os", lcl), ("racine", rac)):
        t_ = mm.get("Lcl Translation", [0, 0, 0])
        if max(abs(x) for x in t_) > 1e-4 or "PreRotation" in mm:
            ecarts.append("%s au repos : translation %s" % (nom, t_))
    courbes = _fbx_courbes(path)
    bouge = [c for c in courbes if np.ptp(c[3]) > 1e-3]
    axe, ecart_courbe = None, None
    if len(bouge) != 1 or bouge[0][0] != "Lcl Rotation" or bouge[0][1] != bone:
        ecarts.append("courbes qui bougent : %s (attendu 1 : rotation de l'os)" % [c[:3] for c in bouge])
    else:
        prop, _, axe, v = bouge[0]
        i = {"d|X": 0, "d|Y": 1, "d|Z": 2}.get(axe, 0)
        repos = lcl.get("Lcl Rotation", [0.0, 0.0, 0.0])[i]
        pas = np.diff(v)
        if len(v) != n_images + 1 or abs(v[-1] - repos) > 1e-3 or \
                abs(abs(v[0] - v[-1]) - amplitude) > 1e-2 or (np.any(pas > 1e-6) and np.any(pas < -1e-6)):
            ecarts.append("courbe %s : %d clés, de %.3f à %.3f (repos %.3f)" % (axe, len(v), v[0], v[-1], repos))
        if axe_attendu and axe != axe_attendu:
            ecarts.append("rotation sur %s (attendu %s)" % (axe, axe_attendu))
        if courbe is not None and len(v) == n_images + 1:
            sg = 1.0 if v[0] >= v[-1] else -1.0
            ecart_courbe = float(max(abs(sg * (v[f] - v[-1]) - courbe(f)) for f in range(n_images + 1)))
            if ecart_courbe > 1e-3:
                ecarts.append("courbe %s : écart de %.4f° à la courbe voulue" % (axe, ecart_courbe))
    va, ta, ua = F["geo"][0]
    att = np.stack([attendu[:, 0], attendu[:, 2], -attendu[:, 1]], axis=1)     # Blender -> fichier (-Z avant, Y haut)
    if ua != 1 or len(va) != len(att):
        ecarts.append("maillage : %d sommets (attendu %d), %d couches d'uv" % (len(va), len(att), ua))
    else:
        d = np.abs(np.sort(va, axis=0) - np.sort(att, axis=0)).max()
        if d > 1e-4:
            ecarts.append("sommets décalés de %.4f par rapport à %s dans la caisse" % (d, quoi))
    out = {"fichier": os.path.basename(path), "os": bone, "piles": piles, "images": images, "ips": IPS,
           "courbe": axe, "rotation": [round(float(bouge[0][3][0]), 3), round(float(bouge[0][3][-1]), 3)]
           if len(bouge) == 1 else None, "triangles": ta, "couches_uv": ua, "version_fbx": F["version"],
           "ecarts": ecarts}
    if courbe is not None:
        out["ecart_courbe_degres"] = round(ecart_courbe, 6) if ecart_courbe is not None else None
    return out


def relire_porte(path, k, ferme):
    """P1 : relit le FBX de la porte avec le lecteur FBX de Blender (un autre code que l'écriture) et rejoue l'action :
    à la dernière image, la porte retombe à sa place dans la caisse (ferme : ses sommets, repère de Blender) ; à la
    première, elle est ouverte de l'angle voulu ; à aucune image un sommet n'entre dans la cabine hors du trou de
    porte (ni dans les montants, ni dans l'intérieur). Les objets lus sont ensuite enlevés. Rend {ecarts: [...], ...}."""
    import m1070
    sc = bpy.context.scene
    avant = {c: set(getattr(bpy.data, c)) for c in ("objects", "meshes", "armatures", "actions", "materials")}
    bpy.ops.import_scene.fbx(filepath=path)
    neufs = [o for o in bpy.data.objects if o not in avant["objects"]]
    mo = next(o for o in neufs if o.type == "MESH")
    arm = next(o for o in neufs if o.type == "ARMATURE")
    act = arm.animation_data.action if arm.animation_data else None
    ecarts = []
    h = np.array(charniere_blender(k))
    poses = []
    f0, f1 = (int(round(v)) for v in act.frame_range) if act else (0, 0)
    for f in range(f0, f1 + 1):
        sc.frame_set(f)
        ev = mo.evaluated_get(bpy.context.evaluated_depsgraph_get())
        m = ev.to_mesh()
        poses.append(np.array([tuple(ev.matrix_world @ v.co) for v in m.vertices]) + h)
        ev.to_mesh_clear()
    sc.frame_set(1)
    for c in ("objects", "meshes", "armatures", "actions", "materials"):
        coll = getattr(bpy.data, c)
        for x in [x for x in coll if x not in avant[c]]:
            coll.remove(x)
    if act is None or len(poses) != IMAGES_PORTE + 1:
        ecarts.append("relu : %s images d'animation (attendu %d)" % (len(poses), IMAGES_PORTE + 1))
        return {"ecarts": ecarts, "ecart_ferme": -1.0, "angle_ouvert": 0.0, "sommets_dans_la_cabine": -1}
    fer, ouv = poses[-1], poses[0]
    if len(fer) == len(ferme):
        e = np.abs(fer - ferme).max()
        if e > 1e-3:
            e = np.abs(np.sort(fer, axis=0) - np.sort(ferme, axis=0)).max()
    else:
        e = 9.0
    if e > 1e-3:
        ecarts.append("relu, porte fermée à %.4f de sa place dans la caisse" % e)
    i = int(np.argmax(np.hypot(*(ferme[:, :2] - h[:2]).T)))           # le sommet le plus loin de l'axe
    a = math.degrees(math.atan2(*(ouv[i, 1::-1] - h[1::-1])) - math.atan2(*(ferme[i, 1::-1] - h[1::-1])))
    a = (a + 180.0) % 360.0 - 180.0
    if abs(a - angle_porte(k)) > 0.5:
        ecarts.append("relu, porte ouverte de %.2f° (attendu %.1f°)" % (a, angle_porte(k)))
    # dans la cabine : en x, plus près du milieu que la peau (CAB_X) ; dans la boîte de la cabine ; hors du trou
    t0, t1, u0, u1 = m1070.TROU
    dedans = 0
    for P in poses:
        x, z, y = np.abs(P[:, 0]), P[:, 1], P[:, 2]          # Blender : x = -X, y = Z (avant), z = Y (haut)
        boite = (x < m1070.CAB_X - 1e-3) & (z > m1070.Z_CAB0) & (z < m1070.Z_COWL + 0.02) & \
                (y > m1070.Y_CAB0) & (y < m1070.Y_ROOF)
        trou = (z > t0 + 1e-3) & (z < t1 - 1e-3) & (y > u0 + 1e-3) & (y < u1 - 1e-3) & (x > m1070.CAB_X - 0.2)
        dedans = max(dedans, int((boite & ~trou).sum()))
    if dedans:
        ecarts.append("relu : %d sommets de la porte entrent dans la cabine en s'ouvrant" % dedans)
    ouverte_dans = int((np.abs(ouv[:, 0]) < m1070.CAB_X - 1e-3).sum())
    return {"ecarts": ecarts, "ecart_ferme": round(float(e), 5), "angle_ouvert": round(a, 2),
            "sommets_dans_la_cabine": dedans, "ouverte_sommets_en_dedans_de_la_peau": ouverte_dans,
            "images_relues": len(poses)}


def _poses_relues(path, h, groupes=False):
    """Relit un FBX à squelette avec le lecteur FBX de Blender et rejoue son action : les sommets à chaque image
    (repère de Blender, plus h : la pièce à sa place), puis enlève les objets lus. Rend une liste (vide sans action) ;
    groupes (0.6.1, capot) : rend aussi {groupe de sommets lu : indices des sommets qui y ont un poids}."""
    sc = bpy.context.scene
    avant = {c: set(getattr(bpy.data, c)) for c in ("objects", "meshes", "armatures", "actions", "materials")}
    bpy.ops.import_scene.fbx(filepath=path)
    neufs = [o for o in bpy.data.objects if o not in avant["objects"]]
    mo = next(o for o in neufs if o.type == "MESH")
    arm = next(o for o in neufs if o.type == "ARMATURE")
    act = arm.animation_data.action if arm.animation_data else None
    grp = {}
    for v in mo.data.vertices:
        for ge in v.groups:
            if ge.weight > 1e-6:
                grp.setdefault(mo.vertex_groups[ge.group].name, []).append(v.index)
    grp = {k: np.array(v, np.int64) for k, v in grp.items()}
    poses = []
    f0, f1 = (int(round(v)) for v in act.frame_range) if act else (0, -1)
    for f in range(f0, f1 + 1):
        sc.frame_set(f)
        ev = mo.evaluated_get(bpy.context.evaluated_depsgraph_get())
        m = ev.to_mesh()
        poses.append(np.array([tuple(ev.matrix_world @ v.co) for v in m.vertices]) + h)
        ev.to_mesh_clear()
    sc.frame_set(1)
    for c in ("objects", "meshes", "armatures", "actions", "materials"):
        coll = getattr(bpy.data, c)
        for x in [x for x in coll if x not in avant[c]]:
            coll.remove(x)
    return (poses, grp) if groupes else poses


def relire_rampe(path, k, relevee):
    """0.6.1 : relit le FBX de la rampe avec le lecteur FBX de Blender (un autre code que l'écriture), rejoue l'action
    image par image et contrôle, dans le repère du script :
      - dernière image : la rampe retombe à sa place dans la caisse (relevee : ses sommets, repère de Blender), à
        0,0001 près ;
      - image 0 : la rampe relevée tournée de rampes_anim.ANGLE_JEU autour de la charnière (rampes_anim.tourner), à
        0,001 près, et son point le plus bas à -rampes_anim.ENFONCEMENT (4 cm sous le sol), à 3 mm près ;
      - à aucune image : un sommet sous y -0,05, sous le dessous du tablier devant sa face arrière (y < DECK_B,
        z > Z_REAR : barre de feux, dessous), ou à moins de 4 mm des flancs du tablier (m1000.RAMP_X : 5 mm) ;
      - relevée : sous le dessus du tablier, devant sa face arrière, rien d'autre que les coins avant du pied des
        longerons, à moins de 1,5 cm (penchés de 7° autour de la charnière, comme dans la caisse de la 0.6.0 :
        cachés par le tablier). Toute la course : la profondeur la plus grande sous le dessus du tablier (pour le
        rapport : abaissée, le bout du ressort entre dans la face arrière, caché).
    Rend {ecarts: [...], ...}."""
    import m1000
    import rampes_anim as RA
    ecarts = []
    h = np.array(charniere_rampes_blender())
    poses = _poses_relues(path, h)
    if len(poses) != IMAGES_RAMPE + 1:
        ecarts.append("relu : %s images d'animation (attendu %d)" % (len(poses), IMAGES_RAMPE + 1))
        return {"ecarts": ecarts, "ecart_relevee": -1.0, "angle_abaissee": 0.0, "y_min_abaissee": 0.0,
                "y_min_course": 0.0}

    def script(P):                       # Blender -> script (x : signe sans effet, la rotation est autour de x)
        return np.stack([-P[:, 0], P[:, 2], P[:, 1]], axis=1)
    yh, zh = m1000.charniere_rampes()
    haut, bas = poses[-1], poses[0]
    e = float(np.abs(haut - relevee).max()) if len(haut) == len(relevee) else 9.0
    if e > 1e-4:
        ecarts.append("relu, rampe relevée à %.5f de sa place dans la caisse" % e)
    R = script(relevee)
    attendu = np.array([RA.tourner(p, RA.ANGLE_JEU, (yh, zh)) for p in R])
    S = [script(P) for P in poses]
    e_bas = float(np.abs(S[0] - attendu).max()) if len(S[0]) == len(attendu) else 9.0
    if e_bas > 1e-3:
        ecarts.append("relu, rampe abaissée à %.4f de la pose voulue (%.2f°)" % (e_bas, RA.ANGLE_JEU))
    i = int(np.argmax(np.hypot(R[:, 1] - yh, R[:, 2] - zh)))         # le sommet le plus loin de l'axe
    phi = lambda p: math.atan2(p[2] - zh, p[1] - yh)                  # noqa: E731
    a = (math.degrees(phi(R[i]) - phi(S[0][i])) + 180.0) % 360.0 - 180.0
    if abs(a - RA.ANGLE_JEU) > 0.02:
        ecarts.append("relu, rampe abaissée de %.3f° (attendu %.2f°)" % (a, RA.ANGLE_JEU))
    y_bas = float(S[0][:, 1].min())
    if abs(y_bas + RA.ENFONCEMENT) > 0.003:
        ecarts.append("relu, abaissée : point le plus bas à y %.4f (attendu %.3f)" % (y_bas, -RA.ENFONCEMENT))
    y_course = float(min(P[:, 1].min() for P in S))
    if y_course < -0.05:
        ecarts.append("relu : un sommet descend à y %.4f (au plus bas : -0,05)" % y_course)
    marge = float(m1000.HALF - np.abs(R[:, 0]).max())
    if marge < 0.004:
        ecarts.append("relu : la rampe est à %.4f du flanc du tablier (au moins 0,004)" % marge)
    sous = max(int(((np.abs(P[:, 0]) < m1000.HALF) & (P[:, 1] < m1000.DECK_B) & (P[:, 2] > m1000.Z_REAR)).sum())
               for P in S)
    if sous:
        ecarts.append("relu : %d sommets sous le dessous du tablier, devant sa face arrière" % sous)

    def dans(P):                         # sous le dessus du tablier, devant sa face arrière, entre ses flancs
        return (np.abs(P[:, 0]) < m1000.HALF) & (P[:, 1] < m1000.DECK_Y - 1e-4) & (P[:, 2] > m1000.Z_REAR) & \
            (P[:, 2] < m1000.Z_DECK0)
    dh = dans(S[-1])
    prof_haut = float((m1000.DECK_Y - S[-1][dh, 1]).max()) if dh.any() else 0.0
    if prof_haut > 0.015:
        ecarts.append("relu, relevée : %d sommets dans le tablier, jusqu'à %.3f sous son dessus" % (dh.sum(), prof_haut))
    prof = [float((m1000.DECK_Y - P[dans(P), 1]).max()) if dans(P).any() else 0.0 for P in S]
    j = int(np.argmax(prof))
    return {"ecarts": ecarts, "ecart_relevee": round(e, 6), "ecart_abaissee": round(e_bas, 6), "angle_abaissee":
            round(a, 3), "y_min_abaissee": round(y_bas, 4), "bout_z_abaissee": round(float(S[0][:, 2].min()), 3),
            "y_min_course": round(y_course, 4), "marge_flanc": round(marge, 4),
            "sous_le_tablier": sous, "relevee_dans_le_tablier": {"sommets": int(dh.sum()),
                                                                 "profondeur_max": round(prof_haut, 4)},
            "course_dans_le_tablier": {"profondeur_max": round(prof[j], 4), "image": j},
            "images_relues": len(poses)}


def separer_capot(body, col):
    """0.6.1 : sépare de la caisse cuite les deux volets du capot (faces « kv_capot » 1 et 2) en un seul objet (mêmes
    sommets, mêmes uv, mêmes matières, l'attribut gardé : export_capot en tire le volet de chaque sommet) ; rend
    l'objet. La bande, la calandre, les flancs bas, la baie et le moteur restent dans la caisse."""
    import bmesh
    me = body.data.copy()
    bm = bmesh.new(); bm.from_mesh(me)
    lay = bm.faces.layers.int.get("kv_capot")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] == 0], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(CAPOT_ANIM[0], me)
    col.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(body.data)
    lay = bm.faces.layers.int.get("kv_capot")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != 0], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(body.data); bm.free()
    return ob


def export_capot(ob, path, base):
    """0.6.1 : FBX du capot (CAPOT_ANIM) : les deux volets (déjà cuits, séparés de la caisse : separer_capot),
    triangulés, une matière, une couche d'uv (shader vehicle, comme les portes), recentrés sur m1070.CAPOT_OFFSET ;
    chaque sommet pondéré sur l'os de son volet. Deux os debout (comme celui des portes : vers +z de Blender, roulis 0),
    chacun à la charnière de son volet (m1070.charniere_capot) ; l'action fait tourner chaque os autour de l'axe penché
    de sa charnière (quaternion de l'os : l'axe passé dans son repère), de signe x m1070.fermeture_capot(image) aux
    images 0 à m1070.IMAGES_CAPOT, à IPS i/s. Exporté comme les portes (EXPORT_ANIM, pile au nom de l'action), la scène
    à la dernière image (pose de repos : le maillage s'écrit sans déformation). Puis contrôlé (controle_capot) et relu
    par le lecteur FBX de Blender (relire_capot) : arrête la cuisson s'il manque quelque chose. Après l'export, l'objet
    reste dans le .blend, posé à sa place."""
    import bmesh
    import m1070
    from mathutils import Quaternion
    name, os_, act = CAPOT_ANIM
    sc = bpy.context.scene
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    vals = np.empty(len(me.polygons), np.int32)
    me.attributes["kv_capot"].data.foreach_get("value", vals)
    volet = np.zeros(len(me.vertices), np.int32)
    for p in me.polygons:
        for v in p.vertices:
            if volet[v] not in (0, vals[p.index]):
                sys.exit("convoi.py : capot : un sommet est sur les deux volets")
            volet[v] = vals[p.index]
    if (volet == 0).any() or set(np.unique(volet)) != {1, 2}:
        sys.exit("convoi.py : capot : volets %s" % sorted(set(np.unique(volet))))
    m = bpy.data.materials.get(base) or bpy.data.materials.new(base)
    me.materials.clear(); me.materials.append(m)
    for p in me.polygons:
        p.material_index = 0
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    me.uv_layers.active_index = 0
    h = np.array(C.to_mesh(m1070.CAPOT_OFFSET))
    ferme = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", ferme)
    ferme = ferme.reshape(-1, 3)
    me.vertices.foreach_set("co", (ferme - h).ravel())
    me.update()
    ob.name = me.name = name
    ob.location = (0.0, 0.0, 0.0)
    for k, bone in os_.items():
        vg = ob.vertex_groups.new(name=bone)
        vg.add([int(i) for i in np.nonzero(volet == k)[0]], 1.0, "REPLACE")
    ad = bpy.data.armatures.new("VehicleSkeleton")
    arm = bpy.data.objects.new("VehicleSkeleton", ad)
    sc.collection.objects.link(arm)
    C.select_only([arm])
    bpy.ops.object.mode_set(mode="EDIT")
    for k, bone in os_.items():
        tete = np.array(C.to_mesh(m1070.charniere_capot(k)[0])) - h
        eb = ad.edit_bones.new(bone)
        eb.head, eb.tail, eb.roll = tuple(tete), tuple(tete + np.array((0.0, 0.0, 0.25))), 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    pref = bpy.context.preferences.edit
    interp = pref.keyframe_new_interpolation_type
    pref.keyframe_new_interpolation_type = "LINEAR"
    arm.animation_data_create()
    arm.animation_data.action = bpy.data.actions.new(act)
    axes = {}
    for k, bone in os_.items():
        _, a, sg = m1070.charniere_capot(k)
        axes[k] = (ad.bones[bone].matrix_local.to_3x3().transposed() @ Vector(C.to_mesh(a)), sg)
        arm.pose.bones[bone].rotation_mode = "QUATERNION"
    for f in range(m1070.IMAGES_CAPOT + 1):
        for k, bone in os_.items():
            ax, sg = axes[k]
            pb = arm.pose.bones[bone]
            pb.rotation_quaternion = Quaternion(ax, math.radians(sg * m1070.fermeture_capot(f)))
            pb.keyframe_insert("rotation_quaternion", frame=f)
    pref.keyframe_new_interpolation_type = interp
    keep = (sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base)
    sc.name, sc.frame_start, sc.frame_end = act, 0, m1070.IMAGES_CAPOT
    sc.render.fps, sc.render.fps_base = IPS, 1.0
    sc.frame_set(m1070.IMAGES_CAPOT)
    C.select_only([ob, arm], active=ob)
    bpy.ops.export_scene.fbx(filepath=path, **C.EXPORT_ANIM)
    sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base = keep
    sc.frame_set(1)
    ob.modifiers.remove(mod)
    ob.parent = None
    ob.vertex_groups.clear()
    acts = arm.animation_data.action
    bpy.data.objects.remove(arm)
    bpy.data.armatures.remove(ad)
    bpy.data.actions.remove(acts)
    ob.location = Vector(h)                 # dans le .blend : le capot à sa place
    out = controle_capot(path, ferme - h, volet)
    relu = relire_capot(path, ferme, volet)
    out["ecarts"] += relu.pop("ecarts")
    out.update(relu)
    out.update(offset_script=list(m1070.CAPOT_OFFSET), ouverture_degres=m1070.OUVERTURE_CAPOT)
    print("  tracteur : %s.fbx : os %s, action %s, %d images, %d triangles (sommets par os %s) ; relu : fermé à %.5f près, "
          "ouvert à %s°, course à %.5f près ; ouvert, bas des volets à y %.3f, x jusqu'à %.3f"
          % (name, "+".join(os_.values()), out["piles"], out["images"], out["triangles"], out["sommets_par_os"],
             out["ecart_ferme"], out["angle_ouvert"], out["ecart_course"], out["ouvert_y_min"], out["ouvert_x_max"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def _fbx_grappes(path):
    """0.6.1 : grappes de peau (Deformer Cluster) d'un FBX : {nom : (nombre d'indices, poids min, poids max)}."""
    from io_scene_fbx import parse_fbx
    root, _ = parse_fbx.parse(path)
    out = {}
    for e in root.elems:
        if e.id != b"Objects":
            continue
        for o in e.elems:
            if o.id != b"Deformer" or o.props[2] != b"Cluster":
                continue
            sous = {x.id: x for x in o.elems}
            idx = sous[b"Indexes"].props[0] if b"Indexes" in sous else []
            w = sous[b"Weights"].props[0] if b"Weights" in sous else []
            nom = o.props[1].decode("utf-8", "replace").split("\x00")[0]
            out[nom] = (len(idx), float(min(w)) if len(w) else 0.0, float(max(w)) if len(w) else 0.0)
    return out


def _euler_fbx(rx, ry, rz):
    """Matrice d'une rotation « Lcl Rotation » d'un FBX (degrés, ordre eEulerXYZ : x d'abord, puis y, puis z)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return Z @ Y @ X


def controle_capot(path, attendu, volet):
    """0.6.1 : contrôle du FBX du capot, relu tel qu'écrit : une pile nommée comme l'action ; deux os, HoodLeft et
    HoodRight (et rien d'autre comme os), une peau, deux grappes (une par os, poids 1, autant d'indices que de sommets
    du volet), une pose de liaison ; m1070.IMAGES_CAPOT images à IPS i/s ; racine sans translation, chaque os à la
    charnière de son volet ; seules les rotations des deux os bougent. La rotation de chaque os, refaite des courbes
    (degrés, ordre XYZ), rapportée à la pose de repos : à chaque image, l'angle de m1070.fermeture_capot, autour de
    l'axe de la charnière (repère du squelette, celui de Blender), dans le sens d'ouverture du volet. Le maillage : les
    sommets attendus (attendu, repère de Blender, recentrés sur m1070.CAPOT_OFFSET, passés dans le repère du fichier),
    une couche d'uv. Rend {ecarts: [...], ...}."""
    import m1070
    name, os_, act = CAPOT_ANIM
    F = _fbx_lire(path)
    ob = F["objets"]
    ecarts = []
    piles = [n.split("\x00")[0] for n in ob.get(("AnimationStack", ""), [])]
    noms = sorted(os_.values())
    if piles != [act]:
        ecarts.append("piles d'animation %s (attendu [%s])" % (piles, act))
    if sorted(ob.get(("Model", "LimbNode"), [])) != noms:
        ecarts.append("os %s (attendu %s)" % (ob.get(("Model", "LimbNode"), []), noms))
    gr = _fbx_grappes(path)
    if len(ob.get(("Deformer", "Skin"), [])) != 1 or sorted(gr) != noms:
        ecarts.append("peau : %s, grappes %s" % (ob.get(("Deformer", "Skin"), []), sorted(gr)))
    for k, bone in os_.items():
        n, w0, w1 = gr.get(bone, (0, 0.0, 0.0))
        if n != int((volet == k).sum()) or abs(w0 - 1.0) > 1e-6 or abs(w1 - 1.0) > 1e-6:
            ecarts.append("grappe %s : %d indices, poids %.3f à %.3f (attendu %d, 1)" % (bone, n, w0, w1,
                                                                                         int((volet == k).sum())))
    if not ob.get(("Pose", "BindPose")):
        ecarts.append("pas de pose de liaison")
    n_images = m1070.IMAGES_CAPOT
    pile = F["piles"].get(act, {})
    fin = pile.get("LocalStop", [0])[0]
    cles = max((int(t[-1]) for t, _ in F["courbes"] if len(t)), default=0)
    images = round(fin / FBX_SECONDE * IPS)
    if images != n_images or abs(fin - n_images * FBX_SECONDE / IPS) > FBX_SECONDE / IPS / 100 or \
            abs(cles - fin) > FBX_SECONDE / IPS / 100:
        ecarts.append("durée : pile %s, dernière clé %s (attendu %d images)" % (fin, cles, n_images))
    rac = F["modeles"].get(next(iter(ob.get(("Model", "Null"), [""]))), {})
    t_ = rac.get("Lcl Translation", [0, 0, 0])
    if max(abs(x) for x in t_) > 1e-4 or "PreRotation" in rac:
        ecarts.append("racine au repos : translation %s" % t_)
    for k, bone in os_.items():
        mm = F["modeles"].get(bone, {})
        t_ = np.array(mm.get("Lcl Translation", [0, 0, 0]), np.float64)
        voulu = np.array(C.to_mesh(m1070.charniere_capot(k)[0])) - np.array(C.to_mesh(m1070.CAPOT_OFFSET))
        if np.abs(t_ - voulu).max() > 1e-4 or "PreRotation" in mm:
            ecarts.append("os %s au repos en %s (attendu %s, sa charnière)" % (bone, list(t_), list(voulu)))
    courbes = _fbx_courbes(path)
    bouge = [c for c in courbes if np.ptp(c[3]) > 1e-3]
    autres = [c[:3] for c in bouge if c[0] != "Lcl Rotation" or c[1] not in noms]
    if autres:
        ecarts.append("courbes qui bougent hors des rotations des deux os : %s" % autres)
    angles, axes_ok = {}, {}
    for k, bone in os_.items():
        rot = {c[2]: c[3] for c in courbes if c[0] == "Lcl Rotation" and c[1] == bone}
        if sorted(rot) != ["d|X", "d|Y", "d|Z"] or any(len(v) != n_images + 1 for v in rot.values()):
            ecarts.append("os %s : courbes de rotation %s" % (bone, {a: len(v) for a, v in rot.items()}))
            continue
        _, a, sg = m1070.charniere_capot(k)
        a = np.array(C.to_mesh(a))
        R = [_euler_fbx(rot["d|X"][f], rot["d|Y"][f], rot["d|Z"][f]) for f in range(n_images + 1)]
        e_angle, e_axe = 0.0, 0.0
        for f in range(n_images + 1):
            Q = R[f] @ R[-1].T                                   # rotation depuis le repos, repère du squelette
            ang = math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(Q) - 1.0) / 2.0))))
            e_angle = max(e_angle, abs(ang - m1070.fermeture_capot(f)))
            if ang > 1.0:
                w = np.array([Q[2, 1] - Q[1, 2], Q[0, 2] - Q[2, 0], Q[1, 0] - Q[0, 1]])
                e_axe = max(e_axe, float(np.abs(w / np.linalg.norm(w) - sg * a).max()))
        angles[bone], axes_ok[bone] = round(e_angle, 6), round(e_axe, 6)
        if e_angle > 1e-2 or e_axe > 1e-3:
            ecarts.append("os %s : angle à %.4f° de la courbe voulue, axe à %.5f de la charnière" % (bone, e_angle,
                                                                                                   e_axe))
    va, ta, ua = F["geo"][0]
    att = np.stack([attendu[:, 0], attendu[:, 2], -attendu[:, 1]], axis=1)     # Blender -> fichier (-Z avant, Y haut)
    if ua != 1 or len(va) != len(att):
        ecarts.append("maillage : %d sommets (attendu %d), %d couches d'uv" % (len(va), len(att), ua))
    else:
        d = np.abs(np.sort(va, axis=0) - np.sort(att, axis=0)).max()
        if d > 1e-4:
            ecarts.append("sommets décalés de %.4f par rapport au capot dans la caisse" % d)
    return {"fichier": os.path.basename(path), "os": noms, "piles": piles, "images": images, "ips": IPS,
            "triangles": ta, "couches_uv": ua, "version_fbx": F["version"],
            "sommets_par_os": {b: gr.get(b, (0,))[0] for b in noms},
            "ecart_angle_courbes_degres": angles, "ecart_axe_courbes": axes_ok, "ecarts": ecarts}


def relire_capot(path, ferme, volet):
    """0.6.1 : relit le FBX du capot avec le lecteur FBX de Blender (un autre code que l'écriture), rejoue l'action image
    par image et contrôle, pour chaque volet (les sommets de son groupe, HoodLeft ou HoodRight) :
      - dernière image : le volet retombe à sa place dans la caisse (ferme : ses sommets, repère de Blender), à 0,0001
        près ;
      - à chaque image : chaque sommet est sa place de repos tournée de m1070.fermeture_capot(image) autour de la
        charnière du volet (m1070.tourner_capot), à 0,001 près : le volet tourne autour de sa charnière, rien d'autre ;
        ouvert (image 0) de m1070.OUVERTURE_CAPOT, mesuré sur le sommet le plus loin de l'axe ;
      - à aucune image : un sommet derrière Z_VOLET (la cabine), passé la bande du milieu (l'autre volet), hors de la
        largeur du camion (HALF), plus bas qu'au repos (les ailes, les phares), dans la visière.
    Rend {ecarts: [...], ...}."""
    import m1070 as T
    name, os_, act = CAPOT_ANIM
    ecarts = []
    h = np.array(C.to_mesh(T.CAPOT_OFFSET))
    poses, grp = _poses_relues(path, h, groupes=True)
    vide = {"ecarts": ecarts, "ecart_ferme": -1.0, "angle_ouvert": {}, "ecart_course": -1.0, "ouvert_y_min": 0.0,
            "ouvert_x_max": 0.0}
    if len(poses) != T.IMAGES_CAPOT + 1:
        ecarts.append("relu : %s images d'animation (attendu %d)" % (len(poses), T.IMAGES_CAPOT + 1))
        return vide
    if sorted(grp) != sorted(os_.values()) or sum(len(v) for v in grp.values()) != len(poses[0]) or \
            len(set(np.concatenate(list(grp.values())).tolist())) != len(poses[0]):
        ecarts.append("relu : groupes de sommets %s" % {k: len(v) for k, v in grp.items()})
        return vide

    def script(P):                        # Blender -> script
        return np.stack([-P[:, 0], P[:, 2], P[:, 1]], axis=1)
    e_ferme, e_course, angles = 0.0, 0.0, {}
    S = [script(P) for P in poses]
    ymin, xmax, derriere, croise, large, descend, visiere = 9.0, 0.0, 9.0, 0, 0.0, 0.0, 0
    vz0, vz1 = T.Z_CAB1 - 0.35, T.Z_CAB1 + T.VISOR * T.E(0.5)
    for k, bone in os_.items():
        ix = grp[bone]
        if len(ix) != int((volet == k).sum()):
            ecarts.append("relu : %s a %d sommets (attendu %d)" % (bone, len(ix), int((volet == k).sum())))
            continue
        repos = poses[-1][ix]
        e = float(np.abs(np.sort(repos, axis=0) - np.sort(ferme[volet == k], axis=0)).max())
        e_ferme = max(e_ferme, e)
        for f, P in enumerate(poses):
            voulu = tourner_capot_blender(repos, k, T.fermeture_capot(f))
            e_course = max(e_course, float(np.abs(P[ix] - voulu).max()))
        # angle d'ouverture : le sommet le plus loin de l'axe, autour de l'axe
        hc, a, sg = T.charniere_capot(k)
        hb, ab = np.array(C.to_mesh(hc)), np.array(C.to_mesh(a))
        r0 = repos - hb
        r0 = r0 - np.outer(r0 @ ab, ab)
        i = int(np.argmax(np.linalg.norm(r0, axis=1)))
        r1 = poses[0][ix][i] - hb
        r1 = r1 - (r1 @ ab) * ab
        ang = math.degrees(math.atan2(float(np.cross(r0[i], r1) @ ab), float(r0[i] @ r1)))
        angles[bone] = round(sg * ang, 3)
        if abs(sg * ang - T.OUVERTURE_CAPOT) > 0.05:
            ecarts.append("relu, %s ouvert de %.3f° (attendu %.1f°)" % (bone, sg * ang, T.OUVERTURE_CAPOT))
        R0 = script(repos)
        for f, P in enumerate(S):
            Q = P[ix]
            derriere = min(derriere, float(Q[:, 2].min()))
            croise += int(((Q[:, 0] * (1.0 if k == 1 else -1.0)) < T.BANDE - 1e-4).sum())
            large = max(large, float(np.abs(Q[:, 0]).max()))
            descend = max(descend, float((R0[:, 1] - Q[:, 1]).max()))
            visiere += int(((Q[:, 2] > vz0) & (Q[:, 2] < vz1) & (Q[:, 1] > T.Y_ROOF - 0.06) &
                            (np.abs(Q[:, 0]) < T.CAB_X + 0.03)).sum())
        ymin = min(ymin, float(S[0][ix][:, 1].min()))
        xmax = max(xmax, float(np.abs(S[0][ix][:, 0]).max()))
    if e_ferme > 1e-4:
        ecarts.append("relu, capot fermé à %.5f de sa place dans la caisse" % e_ferme)
    if e_course > 1e-3:
        ecarts.append("relu : un volet s'écarte de %.4f de sa rotation autour de la charnière" % e_course)
    if derriere < T.Z_VOLET - 1e-4:
        ecarts.append("relu : un sommet passe derrière l'arrière des volets (z %.4f, la cabine)" % derriere)
    if croise:
        ecarts.append("relu : %d sommets passent la bande du milieu" % croise)
    if large > T.HALF:
        ecarts.append("relu : un volet sort de la largeur du camion (x %.3f)" % large)
    if descend > 1e-4:
        ecarts.append("relu : un sommet descend de %.4f sous sa place de repos (ailes, phares)" % descend)
    if visiere:
        ecarts.append("relu : %d sommets dans la visière" % visiere)
    return {"ecarts": ecarts, "ecart_ferme": round(e_ferme, 6), "angle_ouvert": angles,
            "ecart_course": round(e_course, 6), "ouvert_y_min": round(ymin, 3), "ouvert_x_max": round(xmax, 3),
            "z_min_course": round(derriere, 4), "x_max_course": round(large, 3), "images_relues": len(poses)}


def assemble_square(c, m, lights, hbp=None, info=None):
    """Remorque 0.6.0 : atlas carré (TEX x TEX), la caisse rangée autour du coin CARRE ; dans ce coin, le carré de la
    moitié B de soucoupe.png à sa taille (512 px pour une soucoupe de 1 024 : ni agrandi ni réduit), sali comme en
    0.4.0 (convoi_moitie_b.salir_moitie_b). Avant (atlas 2 048 x 1 024 de la 0.6 en cours, TEX = 1 024), la soucoupe
    entière était collée à droite au lieu de son carré B : la moitié B prenait des morceaux de toute la soucoupe."""
    sauc = bpy.data.images.load(RE.SAUCER_PNG)
    sa = C.img_to_np(sauc)[..., :3] * 255.0
    bpy.data.images.remove(sauc)
    h, w = sa.shape[:2]
    T = c.shape[0]
    q = sa[h // 2:, w // 2:]                           # ligne 0 = bas : le carré du haut à droite
    if q.shape[:2] != (T // 2, T // 2):
        raise SystemExit("soucoupe.png %s : son carré B ne fait pas %d px" % ((h, w), T // 2))
    if hbp is not None:
        P = {k: v[T // 2:, T // 2:] for k, v in hbp.items()}
        sel = P["cov"] > 0.5
        before = MB.stats(q, sel)
        q = MB.salir_moitie_b(q, P)
        if info is not None:
            info["moitie_B_luminance"] = {"avant": before, "apres": MB.stats(q, sel)}
    full, fm, fl = c.copy(), m.copy(), lights.copy()
    full[T // 2:, T // 2:] = q
    fm[T // 2:, T // 2:] = np.asarray(C.MASK_BG, np.float32)
    fl[T // 2:, T // 2:] = 0.0
    return full, fm, fl


def assemble_trailer(c, m, lights, hbp=None, info=None):
    """Remorque : 1 024 x 512, la remorque à gauche ; à droite, le carré de la moitié B de la texture de la soucoupe
    (0.2.0 : soucoupe.png fait 1 024 x 1 024 et la moitié B y occupe le carré du haut à droite).
    0.4.0 : ce carré est sali sur la remorque seulement (convoi_moitie_b.salir_moitie_b, version A choisie par le joueur
    le 03/12/2026) à partir des passes cuites sur la moitié B (hbp) : sinon il paraissait blanc en jeu. soucoupe.png et
    Saucer.png (cratère, camion statique) ne changent pas. Masque et feux : inchangés (mêmes uv)."""
    sauc = bpy.data.images.load(RE.SAUCER_PNG)
    sa = C.img_to_np(sauc)[..., :3] * 255.0
    bpy.data.images.remove(sauc)
    h, w = sa.shape[:2]
    if (h, w) != c.shape[:2]:
        sa = sa[h // 2:, w // 2:]                      # ligne 0 = bas : le carré du haut à droite
    if hbp is not None:
        P = {k: v[:, v.shape[1] // 2:] for k, v in hbp.items()}      # moitié droite de l'atlas = le carré de B
        sel = P["cov"] > 0.5
        before = MB.stats(sa, sel)
        sa = MB.salir_moitie_b(sa, P)
        if info is not None:
            info["moitie_B_luminance"] = {"avant": before, "apres": MB.stats(sa, sel)}
    full = np.concatenate([c, sa], axis=1)
    fm = np.concatenate([m, np.zeros_like(m)], axis=1)
    fl = np.concatenate([lights, np.zeros_like(lights)], axis=1)
    return full, fm, fl


def viewer_material(name, png):
    """Matière pour voir le modèle dans Blender (et les rendus) : la texture peinte, sans reflet."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(png, check_existing=True)
    tex.image = img; tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


# ------------------------------------------------------------------ un véhicule
def make_vehicle(key, opts, info):
    V = VEH[key]
    reset()
    peinture(key)
    t0 = time.time()
    jeu = coll("jeu"); det = coll("detail")
    hb = RE.half_b() if key == "remorque" else None
    low = build(key, False, jeu, hb)
    high = build(key, True, det, hb)
    hbo = halfb_object(hb, jeu, carre(key)) if hb else None
    lows = [low["body"], low["wheel"], low["axle"]]
    tris = {p: tri_count(low[p]) for p in ("body", "wheel", "axle")}
    if hbo:
        tris["moitie_B"] = tri_count(hbo)
    total_wheels = sum(tris["wheel" if m == "wheel" else "axle"] for m, _ in wheel_places(key, anime=True))
    body_total = tris["body"] + tris.get("moitie_B", 0)
    I = {"triangles": dict(tris, total=body_total + total_wheels),
         "triangles_detail": {p: tri_count(high[p]) for p in ("body", "wheel", "axle")}}
    if key == "remorque" and RE.M1000:         # 14/12/2026 : la part du chargement dans la caisse
        import m1000
        import convoi_chargement as CH
        I["triangles"]["dont_chargement"] = CH.tris(m1000.CHARGEMENT, col=m1000.col_T())
        I["chargement"] = {"chargement": m1000.CHARGEMENT,
                           "nom": CH.ARRANGEMENTS.get(m1000.CHARGEMENT, "rien")}
    # boîte (caisse + moitié B) dans le repère du script, contre la fiche
    I["boite"] = bbox_script([low["body"]] + ([hbo] if hbo else []))
    if hbo and carre(key):
        I["densite_moitie_B_px_par_case"] = round(texel_density([hbo], TEX), 1)
    print("  %s : triangles %s ; boîte %s" % (key, I["triangles"], I["boite"]))
    if key == "tracteur" and TR.STYLE.startswith("M1070"):
        # 0.6.0 : le col de la M1000 en virage ne doit rien traverser du M1070 ; 14/12/2026 : balayage du mécanicien
        # (lacet -80° à +80°, tangage 0 et ±3°, chargement du col compris ; m1000.neck_clearance) : 0 point
        import m1000
        r = m1000.neck_clearance()
        I["col_de_cygne"] = dict(r, lacet_max=80, tangages=[0, 3, -3], chargement=m1000.CHARGEMENT)
        print("  %s : col de la M1000 de -80° à +80° (tangage 0, ±3°) : %d points dedans (enfoncement %.3f) ; "
              "rien sous y 1,42 à moins de %.2f m du pivot" % (key, r["points"], r["enfoncement"],
                                                               r["rayon_min_sous_1_42"]))
    elif key == "tracteur":
        # 0.5 : passage du col de cygne de la remorque en virage (lacet -90° à +90°) : rien au-dessus de y 1,00 dedans
        import convoi_tracteur_variantes as VA
        g = C.Geo(False); TR.build_body(g)
        n_in, n_all, depth, bad = VA.neck_check(g)
        I["col_de_cygne"] = {"points_dans_le_passage": n_in, "points_testes": n_all, "enfoncement_max": depth,
                             "matieres": bad}
        print("  %s : col de cygne en virage : %d points sur %d dans son passage (enfoncement %.3f) %s"
              % (key, n_in, n_all, depth, bad))
    if key == "remorque" and RE.PEINT != "actuel":
        I["peinture"] = {"peinture": RE.PEINT, "nom": RE.PEINTURES[RE.PEINT]}
    if portes_actives(key):
        # P1 : triangles (modèle du jeu) : la caisse d'avant, celle d'aujourd'hui sans ses portes, chaque bloc
        import m1070
        v = m1070.PORTES
        m1070.configure_portes(None)
        g0 = C.Geo(False)
        m1070.build_body(g0)
        m1070.configure_portes(v)
        att = low["body"].data.attributes["kv_porte"]
        vals = np.empty(len(low["body"].data.polygons), np.int32)
        att.data.foreach_get("value", vals)
        sans = sum(len(p.vertices) - 2 for p in low["body"].data.polygons if vals[p.index] == 0)
        I["portes"] = {"interieur": v, "nom": m1070.INTERIEURS[v], "ouverture_degres": m1070.OUVERTURE,
                       "charniere_gauche_script": list(m1070.charniere(1)),
                       "triangles": dict(m1070.BILAN, caisse_d_avant=g0.tris(), caisse_sans_portes=sans,
                                         caisse_ajoutes=sans - g0.tris())}
        print("  %s : portes et intérieur %s (%s) : %s" % (key, v, m1070.INTERIEURS[v], I["portes"]["triangles"]))
    if capot_actif(key):
        # 0.6.1 : triangles (modèle du jeu) : la caisse au nez d'un bloc, celle d'aujourd'hui sans les volets, chaque bloc
        import m1070
        bilan = dict(m1070.BILAN_CAPOT)
        m1070.CAPOT = False
        g0 = C.Geo(False)
        m1070.build_body(g0)
        m1070.CAPOT = True
        att = low["body"].data.attributes["kv_capot"]
        vals = np.empty(len(low["body"].data.polygons), np.int32)
        att.data.foreach_get("value", vals)
        sans = sum(len(p.vertices) - 2 for p in low["body"].data.polygons if vals[p.index] == 0)
        I["capot"] = {"version": "C", "nom": "Papillon", "piece": "EngineDoor", "modele": CAPOT_ANIM[0],
                      "os": CAPOT_ANIM[1], "action": CAPOT_ANIM[2], "ouverture_degres": m1070.OUVERTURE_CAPOT,
                      "images": m1070.IMAGES_CAPOT, "ips": IPS, "offset_script": list(m1070.CAPOT_OFFSET),
                      "charnieres_script": {str(k): {"point": [round(c, 4) for c in m1070.charniere_capot(k)[0]],
                                                     "axe": [round(c, 5) for c in m1070.charniere_capot(k)[1]],
                                                     "signe": m1070.charniere_capot(k)[2]} for k in (1, 2)},
                      "angles_action": [round(m1070.fermeture_capot(f), 3) for f in range(m1070.IMAGES_CAPOT + 1)],
                      "triangles": dict(bilan, caisse_nez_d_un_bloc=g0.tris(), caisse_sans_volets=sans,
                                        caisse_ajoutes=sans - g0.tris())}
        print("  %s : capot en deux volets : %s" % (key, I["capot"]["triangles"]))
    if pieces_actives(key) and key == "remorque":
        # 0.6.1 : le générateur du plateau (pièce KV_CargoGenerator) : triangles, place contre le chargement, les
        # rampes (relevées, baissées et entre les deux) et l'arrière (m1000.controle_generateur)
        import m1000
        place = m1000.controle_generateur()
        I["triangles"]["dont_generateur"] = m1000.BILAN_GEN.get("total")
        I["generateur"] = {"piece": PIECES_STAT_REMORQUE[1][1], "modele": PIECES_STAT_REMORQUE[1][0],
                           "offset_script": list(m1000.GEN), "rotate": [0.0, 0.0, 0.0], "poids_uv": UV_GEN,
                           "triangles": dict(m1000.BILAN_GEN), "place": place}
        print("  %s : générateur %s ; offset %s ; hors tout %s ; chargement %s ; rampes %s ; arrière %s" % (
            key, m1000.BILAN_GEN, list(m1000.GEN), place["dimensions_hors_tout"],
            {k: place["chargement"].get(k) for k in ("ecart_min", "dos_du_chargement_z", "vide_en_z")},
            {k: (v["ecart_min"], v["a_l_angle"], v["vide_en_z_relevees"], v["vide_en_x"])
             for k, v in place["rampes"].items()},
            {k: v["ecart_min"] for k, v in place["arriere_fixe"].items()}))
        if place["ecarts"]:
            sys.exit("convoi.py : générateur du plateau : %s" % "; ".join(place["ecarts"]))
    if pieces_actives(key) and key == "tracteur":
        # P3 : roue de secours (modèle de la pièce KV_SpareTire) et cheminée (pièce Muffler) ; la caisse d'avant pour
        # les triangles, puis les contrôles (roue à la place de l'ancienne, support caché, Z_BLOC)
        import m1070
        bilan = dict(m1070.BILAN_P3)
        m1070.P3 = False
        g0 = C.Geo(False)
        m1070.build_body(g0)
        m1070.P3 = True
        g1 = C.Geo(False)
        m1070.build_body(g1)                   # remplit de nouveau BILAN_P3 (mêmes valeurs)
        pt = sum(len(f[0]) - 2 for P in g1.parts if P.get("piece") for f in P["faces"])
        I["p3"] = {"triangles": dict(bilan, caisse_d_avant=g0.tris(), caisse_avec_cheminee=g1.tris(),
                                     caisse_sans_cheminee=g1.tris() - pt, roue_de_secours_jeu=tris["wheel"]),
                   "secours": dict(controle_secours(), piece="KV_SpareTire", modele="KV_ArmyTractorWheel",
                                   offset_script=list(m1070.SECOURS), rotate=[0.0, 0.0, 0.0]),
                   "cheminee": {"piece": "Muffler", "modele": PIECES_STAT[1][0], "offset_script": list(m1070.CHEMINEE),
                                "rotate": [0.0, 0.0, 0.0]}}
        s = I["p3"]["secours"]
        print("  %s : P3 : triangles %s ; roue du jeu centre %s r %.3f (avant : %s r %.3f) ; support caché roue "
              "montée %s ; z min %.3f (Z_BLOC %.2f)" % (
                  key, I["p3"]["triangles"], s["roue"]["centre_jeu"], s["roue"]["rayon_jeu"],
                  s["roue"]["centre_avant"], s["roue"]["rayon_avant"],
                  {k: v["caches_roue_montee"] for k, v in s["support"].items()}, s["z_min_pieces"], s["z_bloc"]))
        if s["ecarts"]:
            sys.exit("convoi.py : P3, roue de secours : %s" % "; ".join(s["ecarts"]))
    # 0.6.0 (16/12/2026) : moyeux sombres (cachés par les roues montées) et rampes V2 de la M1000
    mod = None
    if key == "tracteur" and TR.STYLE.startswith("M1070"):
        import m1070 as mod
    elif key == "remorque" and RE.M1000:
        import m1000 as mod
    if mod is not None and mod.MOYEUX.get(key):
        I["moyeux"] = {"triangles": mod.MOYEUX[key], "controle": controle_moyeux(key, low)}
        print("  %s : moyeux %d triangles ; profondeur dans les roues montées (roue haute de +/- 2, 5 cm) %s" % (
            key, mod.MOYEUX[key], I["moyeux"]["controle"]))
    if key == "remorque" and RE.M1000:
        import m1000
        r = m1000.controle_rampes()
        I["rampes"] = r
        print("  %s : rampes relevées %s" % (key, r))
        if not r["dans_RAMP_BOX"]:
            sys.exit("convoi.py : les rampes relevées sortent de m1000.RAMP_BOX (%s) : corriger la boîte et la "
                     "physics box des rampes de KV_Convoy.txt" % r)
    info[key] = I
    if "--apercu" in opts:
        return low, high, hbo
    # uv (0.4.0 : sur la remorque, les îles des béquilles sont agrandies et rangées dans un bloc à fond sombre)
    if variante(key):
        import convoi_tracteur_variantes as VA
        blk = C.unwrap(lows, weights=dict(VA.UV_WEIGHTS, _dessous=DESSOUS) if LIVREE else VA.UV_WEIGHTS)
        I["style"] = {"style": TR.STYLE, "peinture": VA.PEINT, "nom": VA.STYLES[TR.STYLE]["nom"]}
    elif carre(key):
        import convoi_chargement as CH
        # 14/12/2026 : pneus et jantes (jumelées : les jantes du dedans ne se voient pas) un peu moins de texels
        w = dict({m: UV_CHARGEMENT for m in CH.MATIERES}, pneu=0.9, jante=0.8, _dessous=DESSOUS)
        if pieces_actives(key):
            import m1000                         # 0.6.1 : les îles du générateur (UV_GEN)
            w.update({m: UV_GEN for m in m1000.MATIERES_GEN})
        blk = C.unwrap(lows, weights=w, reserve=CARRE)
        I["atlas"] = {"taille": [TEX, TEX], "carre_moitie_B": list(CARRE)}
    else:
        blk = C.unwrap(lows, block=BLOCK if key == "remorque" else None)
    I["densite_px_par_case"] = round(texel_density(lows, BAKE // 2), 1)
    ztamb = zone_tambours(low)            # 0.6.0 : îles des moyeux sombres (cuisson, peinture)
    zcap = zone_capot(low) if capot_actif(key) else None    # 0.6.1 : îles du dessous du capot (cuisson)
    if zcap is not None:
        I["capot"]["iles_dessous_px"] = int(zcap.sum())
    # 14/12/2026 : la caisse peinte seule (camouflage et tôle), ce que la caméra du jeu montre le plus
    I["densite_peinte_px_par_case"] = round(texel_density_mats(lows, BAKE // 2, cats=("camo", "tole")), 1)
    if key == "remorque" and RE.M1000:
        # le chargement à part ; « sans chargement » : la remorque elle-même (à comparer à la 0.6 d'avant, 51,3)
        I["densite_chargement_px_par_case"] = round(texel_density_mats(low["body"], BAKE // 2), 1)
        I["densite_sans_chargement_px_par_case"] = round(texel_density_mats(lows, BAKE // 2, exclure=True), 1)
    sup = support_uv(low["body"]) if blk else None
    if blk:
        b = blk[low["body"].name]
        I["bloc_bequilles"] = {"iles": b["iles"], "coins_uv": [[round(v, 4) for v in c] for c in b["coins"]],
                               "ecart_px": round(b["pad_uv"] * TEX, 1),
                               "densite_px_par_case": round(texel_density_faces(low["body"], TEX), 1)}
        # contrôle : aucune autre île dans le bloc
        q = b["coins"]
        region = C.raster_uv([(q[0], q[1], q[2]), (q[0], q[2], q[3])], TEX, TEX)
        others = C.raster_uv([t for ob in lows for t in support_uv(ob, 0)], TEX, TEX)
        I["bloc_bequilles"]["autres_iles_dans_le_bloc_px"] = int((region & others).sum())
    # cuisson (--cache=<dossier> : garde les passes ; --repeindre : les relit au lieu de cuire)
    occ = [hbo] if hbo else []
    cache = next((o.split("=", 1)[1] for o in opts if o.startswith("--cache=")), None)
    cfile = os.path.join(cache, "passes_%s.npz" % key) if cache else None
    hbp, baked = None, False
    # 0.6.0 (16/12/2026) : signature de la géométrie et du dépliage, gardée dans le cache : un cache cuit pour une
    # autre géométrie (les passes suivent les îles d'uv) ne se repeint pas, il se recuit
    uvs = np.empty(len(low["body"].data.loops) * 2, np.float32)
    low["body"].data.uv_layers.active.data.foreach_get("uv", uvs)
    signature = np.array([tri_count(low["body"]), round(float(uvs.astype(np.float64).sum()), 2)])
    if cfile and "--repeindre" in opts and os.path.exists(cfile):
        z = np.load(cfile)
        if "sig_geometrie" not in z.files or not np.allclose(z["sig_geometrie"], signature):
            sys.exit("convoi.py : %s a été cuit pour une autre géométrie (signature %s, attendue %s) : cuire sans "
                     "--repeindre" % (cfile, z["sig_geometrie"] if "sig_geometrie" in z.files else "absente",
                                      signature))
        passes = {k: z[k] for k in z.files if not k.startswith(("hb_", "sig_"))}
        hbp = {k[3:]: z[k] for k in z.files if k.startswith("hb_")} or None
        manque = [lv for lv in EN_PLUS if "albedo_" + lv not in passes]
        if FI.FINITION and "pos" not in passes:
            sys.exit("convoi.py : %s n'a pas la passe « pos » ni les détails de la finition : cuire avec --finition, "
                     "sans --repeindre" % cfile)
        if manque:
            sys.exit("convoi.py : %s n'a pas la couleur des livrées %s : cuire sans --repeindre" % (cfile, manque))
    else:
        passes = bake_vehicle(key, low, high, occ, opts, EN_PLUS, ztamb, zcap)
        baked = True
    if hbo and hbp is None:
        # 0.4.0 : passes de la moitié B (normale, hauteur, position, occlusion avec la caisse), pour la salir
        if carre(key):
            hbp = MB.bake_passes(hbo, [low["body"]], TEX, TEX, 32 if "--vite" in opts else 96)
        else:
            hbp = MB.bake_passes(hbo, [low["body"]], 2 * TEX, TEX, 32 if "--vite" in opts else 96)
        baked = True
    if cfile and baked:
        os.makedirs(cache, exist_ok=True)
        np.savez_compressed(cfile, **passes, **{"hb_" + k: v for k, v in (hbp or {}).items()},
                            sig_geometrie=signature)
    if ztamb is not None:
        passes["tambour"] = ztamb        # pas dans le cache : refait du dépliage à chaque fois
    c, m, lights = finish_textures(key, passes, I)
    # 14/12/2026 : les livrées en plus (skins 1, 2) : peintes des mêmes passes, roues et essieux de la livrée 0
    autres = {}
    if EN_PLUS:
        roues = wheel_islands(low, c.shape[0])
        I["iles_roues_px"] = int(roues.sum())
        for lv in EN_PLUS:
            cl, _, _ = finish_textures(key, passes, None, lv)
            cl[roues] = c[roues]
            autres[lv] = cl
        I["livrees"] = {lv: {"nom": LV.LIVREES[lv], "texture": nom_texture(V["name"], lv) + ".png"}
                        for lv in (LIVREE,) + tuple(EN_PLUS)}
    if pieces_actives(key) and key == "remorque":
        # 0.6.1 : couleurs du générateur mesurées dans la texture finale de chaque livrée (îles recopiées de la
        # livrée 0 : écart nul attendu), densité de ses texels
        import m1000
        T_ = c.shape[0]
        zg = C.raster_uv(tris_piece(low["body"]), T_, T_)
        mesures = {}
        for lv, img in ((LIVREE or "0", c),) + tuple(autres.items()):
            m_ = {"ecart_max_avec_livree_0": int(np.abs(img[zg].astype(int) - c[zg].astype(int)).max())}
            for cat in m1000.MATIERES_GEN:
                z_ = C.raster_uv(tris_cat(low["body"], (cat,)), T_, T_)
                m_[cat] = [round(float(v)) for v in img[z_].mean(0)] if z_.any() else None
            mesures[lv] = m_
        I["generateur"]["couleurs"] = mesures
        I["generateur"]["iles_px"] = int(zg.sum())
        I["generateur"]["densite_px_par_case"] = round(texel_density_mats(low["body"], BAKE // 2,
                                                                          cats=m1000.MATIERES_GEN), 1)
        print("  %s : générateur, %d px, %.1f px par case ; couleurs par livrée : %s" % (
            key, I["generateur"]["iles_px"], I["generateur"]["densite_px_par_case"], mesures))
        if any(v["ecart_max_avec_livree_0"] for v in mesures.values()):
            sys.exit("convoi.py : les îles du générateur diffèrent d'une livrée à l'autre")
    if pieces_actives(key) and key == "tracteur":
        # P3 : couleurs mesurées dans la texture finale de chaque livrée : îles de la cheminée (recopiées de la
        # livrée 0 : écart nul attendu), plateau de moyeu en acier nu et tête rouillée (le point clair), support peint
        T_ = c.shape[0]
        zch = C.raster_uv(tris_piece(low["body"]), T_, T_)
        mesures = {}
        for lv, img in ((LIVREE or "0", c),) + tuple(autres.items()):
            m_ = {"cheminee_ecart_max_avec_livree_0": int(np.abs(img[zch].astype(int) - c[zch].astype(int)).max())}
            for cat in ("acier_nu", "rouille", "jambe"):
                z_ = C.raster_uv(tris_cat(low["body"], (cat,)), T_, T_)
                m_[cat] = [round(float(v)) for v in img[z_].mean(0)] if z_.any() else None
            mesures[lv] = m_
        I["p3"]["couleurs"] = mesures
        print("  %s : P3, couleurs par livrée : %s" % (key, mesures))
        if any(v["cheminee_ecart_max_avec_livree_0"] for v in mesures.values()):
            sys.exit("convoi.py : P3 : les îles de la cheminée diffèrent d'une livrée à l'autre")
    if blk:
        c, nf, nr = C.dark_block(c, blk[low["body"].name]["coins"], sup)
        I["bloc_bequilles"]["fond_sombre_px"] = [nf, nr]
    if carre(key):
        for lv in autres:
            autres[lv] = assemble_square(autres[lv], m, lights, hbp)[0]
        c, m, lights = assemble_square(c, m, lights, hbp, I)
    elif key == "remorque":
        c, m, lights = assemble_trailer(c, m, lights, hbp, I)
        for ob in lows:           # uv de la remorque : moitié gauche
            for d in ob.data.uv_layers.active.data:
                d.uv = (d.uv[0] * 0.5, d.uv[1])
    os.makedirs(TEXTURES, exist_ok=True); os.makedirs(MODELS, exist_ok=True)
    base = V["name"]
    exp = {}
    C.save_png(c, os.path.join(TEXTURES, base + ".png"))
    for lv, cl in autres.items():
        C.save_png(cl, os.path.join(TEXTURES, nom_texture(base, lv) + ".png"))
    C.save_png(m, os.path.join(TEXTURES, base + "_mask.png"))
    C.save_png(lights, os.path.join(TEXTURES, base + "_lights.png"), alpha=True)
    I["feux_px"] = int((lights[..., 3] > 0).sum())
    I["zones_px"] = {k: int(np.all(m == np.array(v, np.float32), axis=-1).sum()) for k, v in C.ZONES.items()}
    # export : la caisse (avec la moitié B pour la remorque, avant la 0.7.0), la roue, l'essieu
    body = low["body"]
    mb_path = os.path.join(MODELS, MOITIE_B_PIECE[0] + ".fbx")
    if hbo and carre(key) and MOITIE_B_SEPAREE:
        # 0.7.0 : la moitié B, modèle et texture à part (export_moitie_b)
        I["moitie_B_piece"] = export_moitie_b(hbo, c)
        exp[MOITIE_B_PIECE[0]] = I["moitie_B_piece"]["triangles"]
    elif hbo:
        if key == "remorque" and os.path.exists(mb_path):
            os.remove(mb_path)        # plan B (--moitie-b-dans-caisse) : la moitié B dans la caisse, pas de pièce
        C.select_only([body, hbo], active=body)
        bpy.ops.object.join()
        body = bpy.context.view_layer.objects.active
    # P3 : la cheminée quitte la caisse cuite avant le masque : ses îles restent au fond du masque, comme celles des
    # roues (vehiclewheel.frag ne lit que la texture) ; exportée à part, plus bas
    pieces = separer_pieces(body, coll("jeu"), key) if pieces_actives(key) else {}     # 0.6.1 : le générateur aussi
    if UV1:
        # P2 (16/12/2026, banc) : zones du masque des panneaux peints (ailes, capot, coffre), sinon le jeu n'y met ni
        # sang ni bosses (noir = « Roof ») ; avant la séparation des portes (le côté gauche se vérifie sur door_L)
        I["masque_panneaux"] = UVD.masque(body, key, m, C.ZONES, C.MASK_BG)
        # 0.6.1 : le gyrophare (zones de la rampe de feux, C.ZONES_EXACTES), puis les feux allumés refaits
        I["masque_exact"] = UVD.peindre_exactes(body, m, C.ZONES, C.ZONES_EXACTES)
        if I["masque_exact"]:
            print("  %s : zones exactes : %s" % (key, I["masque_exact"]))
        # 0.6.9 : les feux allumés refaits, seulement sur les faces de feux (des pixels de bord du masque s'allumaient
        # sur les portes, la nuit : convoi_uv_degats.feux_des_faces)
        lights = C.lights_from_mask(m)
        I["feux_eteints_px"], I["feux_faces"] = UVD.feux_des_faces(body, lights, C.LIT)
        C.save_png(lights, os.path.join(TEXTURES, base + "_lights.png"), alpha=True)
        I["feux_px"] = int((lights[..., 3] > 0).sum())
        print("  %s : feux : %d px allumés sur %d faces, %d px éteints hors des faces de feux" % (
            key, I["feux_px"], I["feux_faces"], I["feux_eteints_px"]))
        C.save_png(m, os.path.join(TEXTURES, base + "_mask.png"))
        I["zones_px"] = {k: int(np.all(m == np.array(v, np.float32), axis=-1).sum()) for k, v in C.ZONES.items()}
        print("  %s : masque des panneaux : %s" % (key, I["masque_panneaux"]))
    # P1 : les portes quittent la caisse cuite (mêmes uv, mêmes zones) ; exportées à part, plus bas
    portes = separer_portes(body, coll("jeu")) if portes_actives(key) else {}
    # 0.6.1 : les deux volets du capot de même (un seul modèle, deux os), avant la couche d'uv 1
    capot = separer_capot(body, coll("jeu")) if capot_actif(key) else None
    # 0.6.1 : les rampes de la M1000 aussi (mouvement B), avant la couche d'uv 1 (pièces à squelette, shader vehicle)
    tri_avant = tri_count(body)
    rampes = separer_rampes(body, coll("jeu")) if rampes_actives(key) else {}
    if UV1:
        # P2 : 2e couche d'uv de la caisse, après la séparation des portes (pièces à squelette, shader vehicle : une
        # seule couche) ; contrôlée dans le FBX écrit (controle_uv1)
        I["uv_degats"] = UVD.construire(body, key)
        print("  %s : couche d'uv 1 : %s" % (key, {k: v["faces"] for k, v in I["uv_degats"]["zones"].items()}))
    for ob, suffix in ((body, ""), (low["wheel"], "Wheel"), (low["axle"], "Axle")):
        path = os.path.join(MODELS, base + suffix + ".fbx")
        # roue et essieu (shader vehiclewheel) : deux couches d'uv identiques (convoi_commun.export_fbx) ; caisse :
        # l'atlas, puis (P2) la couche des dégâts
        exp[base + suffix] = C.export_fbx(ob, path, base, uv_sets=2 if suffix else 1,
                                          uv1=UVD.NOM if (UV1 and not suffix) else None)
    if UV1:
        e = controle_uv1(os.path.join(MODELS, base + ".fbx"))
        I["uv_degats"]["fbx"] = e
        if e["ecarts"]:
            sys.exit("convoi.py : %s.fbx, couche d'uv 1 : %s" % (base, "; ".join(e["ecarts"])))
    if FI.FINITION:
        I["finition"] = {"finition": FI.FINITION, "nom": FI.FINITIONS[FI.FINITION]}
        if "details" in high:
            I["finition"]["rivets"], I["finition"]["joints"] = high["details"]
    name = ANIMES[key][0]
    if essieu_anime(key):
        # 14/12/2026 : l'essieu animé, depuis l'essieu qui vient d'être exporté (triangulé, ses deux couches d'uv)
        I["essieu_anime"] = export_essieu_anime(key, low["axle"], os.path.join(MODELS, name + ".fbx"))
        exp[name] = I["essieu_anime"]["triangles"]
    elif key in ANIMES and os.path.exists(os.path.join(MODELS, name + ".fbx")):
        os.remove(os.path.join(MODELS, name + ".fbx"))      # plan B : l'essieu est dans la caisse, pas de pièce
    if portes:
        # P1 : les deux portes, FBX à squelette contrôlés et relus (export_porte)
        I["portes"]["fbx"] = {}
        for k, ob in portes.items():
            pname = PORTES_ANIM[k][0]
            out = export_porte(k, ob, os.path.join(MODELS, pname + ".fbx"), base)
            exp[pname] = out["triangles"]
            I["portes"]["fbx"][pname] = out
    if capot is not None:
        # 0.6.1 : le capot, FBX à deux os contrôlé et relu (export_capot)
        out = export_capot(capot, os.path.join(MODELS, CAPOT_ANIM[0] + ".fbx"), base)
        exp[CAPOT_ANIM[0]] = out["triangles"]
        I["capot"]["fbx"] = out
    elif key == "tracteur" and os.path.exists(os.path.join(MODELS, CAPOT_ANIM[0] + ".fbx")):
        os.remove(os.path.join(MODELS, CAPOT_ANIM[0] + ".fbx"))     # plan B (--capot-fixe) : le nez d'un bloc
    if rampes:
        # 0.6.1 : les deux rampes, FBX à squelette contrôlés et relus (export_rampe)
        I["rampes"]["fbx"] = {}
        for k, ob in rampes.items():
            pname = RAMPES_ANIM[k][0]
            out = export_rampe(k, ob, os.path.join(MODELS, pname + ".fbx"), base)
            exp[pname] = out["triangles"]
            I["rampes"]["fbx"][pname] = out
        I["rampes"]["triangles_caisse"] = {"avec_rampes": tri_avant, "sans_rampes": exp[base],
                                           "rampes": [exp[RAMPES_ANIM[k][0]] for k in (1, 2)]}
        print("  %s : caisse %d triangles avec les rampes, %d sans" % (key, tri_avant, exp[base]))
    elif key == "remorque":
        for nm, _, _ in RAMPES_ANIM.values():   # plan B (--rampes-fixes) : les rampes sont dans la caisse, pas de pièce
            if os.path.exists(os.path.join(MODELS, nm + ".fbx")):
                os.remove(os.path.join(MODELS, nm + ".fbx"))
    if pieces and key == "remorque":
        # 0.6.1 : le générateur, FBX statique contrôlé (export_piece_statique, comme la cheminée du tracteur)
        I["generateur"]["fbx"] = {}
        for k, ob in pieces.items():
            pname = PIECES_STAT_REMORQUE[k][0]
            out = export_piece_statique(k, ob, os.path.join(MODELS, pname + ".fbx"), base, key)
            exp[pname] = out["triangles"]
            I["generateur"]["fbx"][pname] = out
    elif pieces:
        # P3 : la cheminée, FBX statique contrôlé (export_piece_statique)
        I["p3"]["cheminee"]["fbx"] = {}
        for k, ob in pieces.items():
            pname = PIECES_STAT[k][0]
            out = export_piece_statique(k, ob, os.path.join(MODELS, pname + ".fbx"), base)
            exp[pname] = out["triangles"]
            I["p3"]["cheminee"]["fbx"][pname] = out
        I["p3"]["triangles_exportes"] = {"caisse": exp[base], "cheminee": exp[PIECES_STAT[1][0]],
                                         "roue_de_secours": exp[base + "Wheel"]}
    elif key in ("tracteur", "remorque"):
        # plan B (--pieces-fixes : tout est dans la caisse du tracteur ; --sans-generateur : la remorque sans le
        # générateur) : pas de pièce, un FBX d'un build précédent est retiré
        for nm, _ in pieces_stat(key).values():
            if os.path.exists(os.path.join(MODELS, nm + ".fbx")):
                os.remove(os.path.join(MODELS, nm + ".fbx"))
    I["triangles_exportes"] = exp
    # .blend : modèles du jeu avec leur texture, modèles détaillés
    vm = viewer_material(base, os.path.join(TEXTURES, base + ".png"))
    for ob in (body, low["wheel"], low["axle"]) + tuple(portes.values()) + tuple(rampes.values()) + \
            tuple(pieces.values()) + ((capot,) if capot is not None else ()):
        ob.data.materials.clear(); ob.data.materials.append(vm)
    C.set_pass([high["body"], high["wheel"], high["axle"], high["decals"]], "albedo")
    # aperçu : une copie liée de la roue ou de l'essieu à chaque roue physique (le jeu fait pareil)
    ap = coll("apercu_roues")
    for i, (model, pos) in enumerate(wheel_places(key, anime=True)):
        src = low[model]
        o = bpy.data.objects.new("%s_roue_%d" % (key, i), src.data)
        o.location = pos
        ap.objects.link(o)
    if pieces_actives(key) and key == "tracteur":
        import m1070                           # P3 : la roue de secours, posée par sa pièce (rotate 0)
        o = bpy.data.objects.new("%s_roue_de_secours" % key, low["wheel"].data)
        o.location = Vector(C.to_mesh(m1070.SECOURS))
        ap.objects.link(o)
    bpy.context.scene.render.engine = "CYCLES"
    for img in [i for i in bpy.data.images if i.name.startswith("passe_")]:
        bpy.data.images.remove(img)                   # images de cuisson : pas dans le .blend
    for m in [m for m in bpy.data.materials if m.name == "cuisson"]:
        bpy.data.materials.remove(m)
    # chemins relatifs : le .blend s'ouvre depuis n'importe quelle copie du dépôt ; pas de copie .blend1 ; pas de dossier
    # personnel dans le fichier (convoi_commun.save_blend)
    C.save_blend(os.path.join(BLENDS, "convoi_%s.blend" % key))
    I["duree_s"] = round(time.time() - t0)
    print("  %s : fini en %d s" % (key, I["duree_s"]))
    return low, high, hbo


def main():
    global MODELS, TEXTURES, INFOS, BLENDS
    cmds, opts = args()
    cmds = cmds or ["tout"]
    # 0.6.0 : par défaut le convoi du jeu, M1070 « En mission » et M1000 « En mission » (choix du 13/12/2026) ;
    # --style=actuel|A|B|C (M-994) et --m1000=non (M-377) refont l'ancien convoi, avec ses cotes (CM.use_m994)
    style = opt(opts, "--style", "M1070B")
    global _HET
    _HET = (style == "HET")
    import convoi_remorque as _R
    _R.HET = _HET        # la remorque suit le même style
    m10 = opt(opts, "--m1000", "B")   # 13/12/2026 : --m1000=A|B|C [--travers] : la M1000 refaite d'après photos
    if m10 == "non":
        m10 = None
    if style == "HET":
        pass                            # brouillon du 13/12/2026 (het_*.py), remplacé par m1070.py et m1000.py
    elif not (style.startswith("M1070") and m10):
        # 14/12/2026 : la cage aux chapeaux de la M-377 n'existe plus (leurs matières non plus) : l'ancien convoi
        # (M-994 + M-377) se refait depuis le commit 28b8ea7 de la branche v0.6/m1070
        sys.exit("convoi.py : le convoi est le M1070 avec la M1000 ; l'ancien convoi (M-994 + M-377) se refait "
                 "depuis le commit 28b8ea7")
    if "--essieux-fixes" in opts:
        # 14/12/2026, plan B : si le jeu ne joue pas l'animation, l'essieu du milieu du tracteur et la dernière ligne
        # de la remorque reviennent, fixes, dans la caisse (ni FBX animé ni pièce)
        import m1070
        import m1000
        m1070.ANIME = m1000.ANIME = False
    if "--rampes-fixes" in opts:
        # 0.6.1, plan B : les rampes de la M1000 restent dans la caisse, relevées, comme en 0.6.0 (pas de pièce)
        import m1000
        m1000.RAMPES = False
    if style.startswith("M1070"):
        # 16/12/2026, P3 : matières du support de la roue de secours (acier nu, rouille), arêtes fines ; --pieces-fixes
        # (plan B) : roue de secours et échappement entiers dans la caisse, comme en 0.6.1 (ni cheminée ni support)
        import m1070
        CATS0.update(m1070.CATS_P3)
        C.CATS.update(m1070.CATS_P3)
        C.EDGE_R.update(m1070.EDGE_P3)
        if "--pieces-fixes" in opts:
            m1070.P3 = False
        # 0.6.1 : matières du capot (doublure, baie, moteur, tiges), arêtes fines ; --capot-fixe (plan B) : le nez d'un
        # bloc, comme avant (ni volets, ni baie, ni moteur, ni KV_ArmyTractorHood.fbx)
        CATS0.update(m1070.CATS_CAPOT)
        C.CATS.update(m1070.CATS_CAPOT)
        C.EDGE_R.update(m1070.EDGE_CAPOT)
        if "--capot-fixe" in opts:
            m1070.CAPOT = False
    # 15/12/2026 : le joueur a choisi C « En mission » : c'est la version par défaut du M1070 ; --portes=non refait
    # la cabine fermée d'avant
    portes = opt(opts, "--portes", "C" if style.startswith("M1070") else None)
    if portes == "non":
        portes = None
    if portes:
        # 14/12/2026, P1 : portes qui s'ouvrent et intérieur de la cabine du M1070 (m1070.PORTES) ; les matières de
        # l'intérieur rejoignent celles d'origine (peinture() les remet à chaque véhicule), la passe de couleur les
        # assombrit loin des portes (albedo_portes)
        if not style.startswith("M1070"):
            sys.exit("convoi.py : --portes va avec le M1070 (m1070.py)")
        import m1070
        m1070.configure_portes(portes)
        CATS0.update(m1070.CATS_INTERIEUR)
        C.CATS.update(m1070.CATS_INTERIEUR)
        C.EDGE_R.update(m1070.EDGE_INTERIEUR)
        C.PASSES["albedo"] = albedo_portes
        if not opt(opts, "--sortie") and "--apercu" not in opts:
            print("  portes %s sans --sortie : les fichiers du tracteur du mod sont remplacés" % m1070.PORTES)
    # 19/12/2026, 0.6.8 : les roues refaites (convoi_roues.py) ; le joueur a choisi A « Crantées » (page de choix du
    # 19/12/2026) : version par défaut du M1070 et de la M1000 ; --roues=B|C les deux autres, --roues=0.6.7 celles
    # d'avant (plan B ; l'ancien convoi M-994 les garde)
    roues = opt(opts, "--roues", "A" if style.startswith("M1070") or m10 else "0.6.7")
    if roues != "0.6.7":
        import convoi_roues as CR
        CR.configure(roues)
    # 19/12/2026, 0.6.9 (point 6 : le modèle du convoi amélioré) : l'équipement du M1070 et de la M1000
    # (convoi_equipement.py) ; le joueur a choisi B « Complet » (page de choix du 19/12/2026) : version par défaut du
    # M1070 et de la M1000 ; --equipement=A|C les deux autres, --equipement=0.6.8 le convoi d'avant (plan B ; l'ancien
    # convoi M-994 n'en a pas)
    equip = opt(opts, "--equipement", "B" if style.startswith("M1070") or m10 else "0.6.8")
    if equip != "0.6.8":
        if not (style.startswith("M1070") or m10):
            sys.exit("convoi.py : --equipement va avec le convoi 0.6.0 (M1070 + M1000)")
        import convoi_equipement as EQ
        EQ.configure(equip)
    if m10:
        import m1000
        ch = opt(opts, "--chargement", "A")
        m1000.configure(m10, "--travers" in opts, None if ch == "non" else ch)
        _R.M1000 = m10   # 0.5.0 : version B « Peinture d'époque », choisie par le joueur le 03/12/2026
        # 0.6.1 : matières du générateur du plateau (teintes fixes), arêtes fines ; --sans-generateur : la remorque
        # sans lui (ni pièce ni FBX), comme avant
        # 19/12/2026 : les caisses militaires refaites d'après les tuiles du jeu (convoi_chargement.caisse_jeu) ; le
        # joueur a choisi B « En relief, vertes et grises » (page de choix du 19/12/2026) : version par défaut ;
        # --caisses=A|C les deux autres, --caisses=0.6.6 les caisses lisses d'avant (plan B)
        cai = opt(opts, "--caisses", "B")
        if cai != "0.6.6":
            import convoi_chargement as CH
            if cai not in CH.VERSIONS_CAISSES:
                sys.exit("convoi.py : caisses inconnues %s (%s, 0.6.6)" % (cai, ", ".join(CH.VERSIONS_CAISSES)))
            CH.CAISSES = cai
            global UV_CHARGEMENT
            UV_CHARGEMENT = CH.UV_CAISSES[CH.CAISSES]
        # 19/12/2026 : le générateur refait d'après celui du jeu (convoi_generateur.py) ; le joueur a choisi A « Le
        # rouge du jeu » : version par défaut ; --generateur=B|C les deux autres, --generateur=0.6.1 celui à cadre
        # ouvert d'avant (plan B)
        gen = opt(opts, "--generateur", "A")
        if gen != "0.6.1":
            m1000.configure_generateur(gen)
            FIXES_EN_PLUS.extend(m for m in m1000.CATS_GEN if m not in FIXES)
        CATS0.update(m1000.CATS_GEN)
        C.CATS.update(m1000.CATS_GEN)
        C.EDGE_R.update(m1000.EDGE_GEN)
        if "--sans-generateur" in opts:
            m1000.GENERATEUR = False
    global MOITIE_B_SEPAREE
    MOITIE_B_SEPAREE = "--moitie-b-dans-caisse" not in opts
    seule = cmds == ["remorque"]        # --peinture : celle de la remorque quand on ne fait qu'elle
    PEINT["tracteur"] = None if seule else opt(opts, "--peinture")
    # 0.5.0 : « Tout en OTAN », choisie par le joueur le 04/12/2026 ; « actuel » refait la remorque de la 0.4.0
    PEINT["remorque"] = opt(opts, "--peinture-remorque") or (opt(opts, "--peinture") if seule else None) or "otan"
    TR.set_style(style, PEINT["tracteur"])
    RE.configure(PEINT["remorque"])     # vérifie le nom ; réglée pour de bon dans make_vehicle
    global LIVREE, EN_PLUS
    LIVREE = opt(opts, "--livree")
    if opt(opts, "--livrees"):
        if LIVREE:
            sys.exit("convoi.py : --livree ou --livrees, pas les deux")
        lvs = opt(opts, "--livrees").split(",")
        for lv in lvs:
            if lv not in LV.LIVREES:
                sys.exit("convoi.py : livrée inconnue %s (livrées : %s)" % (lv, ", ".join(LV.LIVREES)))
        if len(set(lvs)) != len(lvs):
            sys.exit("convoi.py : livrée en double dans --livrees")
        LIVREE, EN_PLUS = lvs[0], tuple(lvs[1:])
    if LIVREE and LIVREE not in LV.LIVREES:
        sys.exit("convoi.py : livrée inconnue %s (livrées : %s)" % (LIVREE, ", ".join(LV.LIVREES)))
    if LIVREE and not (style.startswith("M1070") and m10):
        sys.exit("convoi.py : --livree va avec le convoi 0.6.0 (M1070 + M1000)")
    # 16/12/2026, chantier P2 : couche d'uv 1 (par défaut) et peinture fine (--finition=A|B|C)
    global UV1
    UV1 = "--sans-uv1" not in opts
    fin = opt(opts, "--finition")
    if fin:
        if not LIVREE:
            sys.exit("convoi.py : --finition va avec les livrées (--livrees=otan,vert,sable)")
        FI.configure(fin)
        CATS0.update(FI.DECALS)
    sortie = opt(opts, "--sortie")
    if sortie:
        sortie = os.path.abspath(sortie)
        MODELS = TEXTURES = BLENDS = sortie
        INFOS = os.path.join(sortie, "infos.json")
        os.makedirs(sortie, exist_ok=True)
    elif style != "actuel" and "--apercu" not in opts:
        print("  style %s sans --sortie : les fichiers du tracteur du mod sont remplacés" % style)
    if not sortie and PEINT["remorque"] != "actuel" and "--apercu" not in opts:
        print("  peinture %s de la remorque sans --sortie : les fichiers de la remorque du mod sont remplacés"
              % PEINT["remorque"])
    info = json.load(open(INFOS)) if os.path.exists(INFOS) else {}
    todo = ["tracteur", "remorque"] if "tout" in cmds else [c for c in cmds if c in VEH]
    for key in todo:
        make_vehicle(key, opts, info)
    if "--apercu" not in opts:
        json.dump(info, open(INFOS, "w"), indent=1, ensure_ascii=False)
    if sortie:
        return
    if "tout" in cmds or "rendus" in cmds:
        import rendus
        rendus.main(opts)
    # P3 : les blocs des pièces KV_SpareTire et Muffler ; 0.6.1 : ceux du générateur (KV_ConvoyGenerator) ; 0.7.0 :
    # ceux de la moitié B (KV_ConvoySaucer)
    ok = CM.controle(p3=pieces_actives("tracteur"), gen=pieces_actives("remorque"), capot=capot_actif("tracteur"),
                     soucoupe=MOITIE_B_SEPAREE and bool(RE.M1000))
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
