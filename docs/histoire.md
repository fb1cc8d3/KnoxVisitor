# Knox Visitor : l'histoire (spoilers)

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

> ⚠️ **Spoilers.** Cette page dit où tombe le site, ce que racontent les papiers et qui attend près du site. Le mod se
> découvre en lisant le rapport de la Zone Juliette : ne lisez la suite que si vous voulez savoir sans chercher (ou si
> vous administrez un serveur).

Sommaire : [L'histoire en bref](#lhistoire-en-bref) · [La série Knox](#la-série-knox-et-la-promesse-des-années-50) ·
[Les 9 endroits](#les-9-endroits-possibles-du-site) · [Les papiers](#les-papiers) · [Le pilote](#le-pilote) ·
[Au bout de la balise](#au-bout-de-la-balise)

## L'histoire en bref

Ce que les sept papiers racontent, dans l'ordre des dates (le détail est dans leurs textes, plus bas) :

- **1954** : à la télé de Louisville, « Le Club de l'espace de l'Oncle Fusée » apprend aux enfants à construire un
  pistolet à rayons d'après les plans du Docteur Mardi. Il manque toujours deux amplis.
- **1962** : rapport d'essai n° 14 de l'armée sur les projecteurs XM-58, « copies de l'objet 57-E » : sur un vivant,
  une brûlure ; sur la chair morte, il ne reste que l'os. « Personne ne fait la guerre aux morts. »
- **1984** : un pistolet-jouet rouge et chromé « de l'armée », rapporté de Fort Knox en 1963, n'est jamais réclamé
  chez un prêteur sur gages de Louisville.
- **4 juillet 1993, 22 h 52** : pendant les feux d'artifice, un appareil tombe sur le poste Juliette et se casse en
  deux. Le poste était déjà là ; aucun papier ne dit pourquoi. Juste avant, l'avion WHIPPOORWILL 2 suivait « un
  contact bas et lent », puis plus rien : on a vu un seul parachute. Les cinq occupants de l'appareil, de la taille
  d'un enfant de dix ans, habillés comme dans les années 50, apportaient une tarte. Le soir même, les morts se
  relèvent.
- **5 juillet** : l'armée saisit la caisse de « jouets » (pistolets, lames qui s'allument, une boule qui ronronne),
  marquée PIÈCES À CONVICTION K-7 ; un occupant mort, trois sous garde sur le camion, « Junior » introuvable.
  Version publique : une pluie de météores. Sur 243,0 MHz, une balise bipe dans les bois.
- **6 juillet** : Fort Knox fait ressortir les XM-58 ; les « jouets » de la Zone Juliette « suivent le même plan ». Les
  passagers ont disparu, le sergent Dabney n'est pas revenu, et le camp tombe.

Règles de l'histoire, vérifiées dans chaque langue par `dev/test_lore.lua` : les papiers ne disent jamais pourquoi
l'armée était là, et l'avion est « perdu », jamais « abattu ».

## La série Knox et la promesse des années 50

Texte de l'ancienne section « La série Knox Visitor » du README (avant la refonte du 2026-12-04, où la série a pris le
nom « la série Knox » ; le bandeau commun des README vient maintenant de `serie_sync.py`).

Dans les années 50, les revues pulp et la télé pour enfants promettaient des pistolets à rayons, des sabres à rayons et l'énergie sans fin. Des bricoleurs en ont monté des copies qui marchent à moitié. Le 4 juillet 1993 au soir, quelque chose est tombé dans le comté de Knox avec les vrais. La série compte **cinq mods** ; chacun marche seul.

**Knox Visitor est le centre de la série** : les vrais objets, faits par les visiteurs, sont ici, au site du crash : ils
ne s'usent pas et se rechargent seuls. Les copies humaines n'ont pas été faites d'après eux : des bricoleurs les ont
montées d'après les mêmes promesses des années 50, bien avant le 4 juillet 1993. Elles demandent des cellules et
s'usent.

| La promesse des années 50 | Le vrai objet, fait par les visiteurs (Knox Visitor) | La version humaine | Mod (dépôt) | Comment l'obtenir |
|---|---|---|---|---|
| le pistolet à rayons (revue pulp de 1954, télé pour enfants) | **Rayon du Visiteur** | **Pistolet à rayons rétro**, à l'émail rouge passé | **Knox Retro Ray Gun** ([fb1cc8d3/KnoxVisitor-RayGun](https://github.com/fb1cc8d3/KnoxVisitor-RayGun)) | à trouver ou à fabriquer ; marche avec des cellules d'énergie fabriquées avec une pile ou une batterie de voiture |
| le sabre à rayons (couvertures pulp) | **Lame du Visiteur** | **Sabre à rayons**, à lame blanc chaud | **Knox Ray Saber** ([fb1cc8d3/KnoxVisitor-RaySaber](https://github.com/fb1cc8d3/KnoxVisitor-RaySaber)) | à trouver ou à fabriquer ; marche avec une cellule rechargée sur le chargeur de batterie du jeu |
| l'énergie sans fin (revue de bricolage) | **Cœur du Visiteur**, un seul par monde | **Générateur à rayons**, rouge et chrome | **Knox Ray Generator** ([fb1cc8d3/KnoxVisitor-RayGenerator](https://github.com/fb1cc8d3/KnoxVisitor-RayGenerator)) | à fabriquer (recette apprise dans une revue rare, ou d'office à Électricité 8) ; marche avec des cellules à rayons |
| — | — | **Parachute** | **Knox Parachute** ([fb1cc8d3/KnoxParachute](https://github.com/fb1cc8d3/KnoxParachute)) | à coudre, ou à trouver dans les surplus de l'armée |

Dans la liste des mods du jeu, les trois copies s'appellent « Knox Retro Ray Gun », « Knox Ray Saber » et « Knox Ray Generator » (depuis le 2026-12-01, pour coller à la série). Leurs Mod ID ne changent pas.

**Chaque mod marche seul** : aucun n'a besoin d'un autre. En installer plusieurs ajoute des liens :
- **la caisse « pièces à conviction K-7 »** du site du crash donne un Rayon et une Lame du Visiteur **par compte** en
  multijoueur, directement dans l'inventaire (un de chaque par monde en solo), et **un seul Cœur par monde** ; elle
  donne aussi des cellules pour les autres mods de la série installés : 3 à 5 cellules d'énergie de Knox Retro Ray Gun
  (`RetroRayGun.EnergyCell`), 1 à 2 cellules de Knox Ray Saber (`PlasmaSaber.SaberCell` : le mod a changé de nom, pas
  ses objets), 1 à 2 cellules à rayons de Knox Ray Generator (`RayGenerator.RayCell`) ;
- **Knox Ray Generator accepte les cellules d'énergie de Knox Retro Ray Gun**, une cellule chacune (option de Knox Ray
  Generator `RayGunCells`, activée par défaut) ; il **refuse la cellule de Knox Ray Saber**, qui se recharge sur le
  chargeur de batterie du jeu : Knox Ray Generator peut alimenter le chargeur, et l'accepter en ferait un générateur
  sans fin ;
- **les papiers de l'histoire**, dans Knox Visitor, racontent la promesse des années 50 et ses versions humaines : la
  revue de 1954 qui apprend à monter un pistolet à rayons, le jouet rouge « de l'armée » laissé chez un prêteur sur
  gages, les projecteurs XM-58 de l'armée, « copies de l'objet 57-E » ;
- **avec Knox Parachute** (depuis Knox Visitor 0.3.0) : un zombie pilote de l'armée erre près du site du crash, et
  son cadavre a un parachute plié, prêt à servir, dans son inventaire (voir [Le pilote](#le-pilote)).

Retro Ray Gun 0.3.0 contenait lui-même le crash de la soucoupe. Depuis Knox Retro Ray Gun 0.4.0 (sortie le
2026-12-01), le crash est dans Knox Visitor et Knox Retro Ray Gun garde seulement le pistolet rouge (voir
[Compatibilité](../README.fr.md#compatibilité)).

## Les 9 endroits possibles du site

<img src="images/site_endroits.png" width="640" alt="Carte du comté : les 9 endroits possibles du site du crash, A à I">

*Un seul de ces 9 endroits existe dans un monde, calculé à partir de la graine du monde. Si la sauvegarde a déjà le
site de Retro Ray Gun 0.3.0, cet endroit-là est évité, comme un endroit où un mod de carte a mis des bâtiments (0.2.1,
voir [Mods de carte](mods_de_carte.md)).*

| Endroit | Ce que dit le jeu | Centre du site L (x, y) | Piste depuis | Caisse K-7 (L, à une case près) | Carte en ligne |
|---|---|---|---|---|---|
| A | dans les bois, à un peu plus d'un kilomètre au sud-ouest de Muldraugh | 9904, 10672 | Inferno Road, entrée à l'est (24 cases) | 9907, 10658 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=9904:10672:Site%20A&v=9904,10672,1000) |
| B | en pleine forêt, à 1,5 km au sud de West Point | 11440, 8416 | Riverside Road, entrée au nord (59) | 11426, 8413 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=11440:8416:Site%20B&v=11440,8416,1000) |
| C | à la lisière d'un champ, à 1,5 km au sud-est de Fallas Lake | 8656, 8992 | Pony Trot Road, entrée à l'est (70) | 8659, 8978 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=8656:8992:Site%20C&v=8656,8992,1000) |
| D | dans les bois près d'un étang, à un kilomètre au nord-ouest de Fallas Lake | 6821, 7360 (M : 6830, 7358 ; S : 6832, 7360) | KY-163, entrée à l'ouest (55) | 6818, 7374 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=6821:7360:Site%20D&v=6821,7360,1000) |
| E | en pleine forêt, à 2 km à l'ouest de Rosewood | 6400, 11008 | Deer Trail Road, entrée à l'ouest (77) | 6397, 11022 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=6400:11008:Site%20E&v=6400,11008,1000) |
| F | à la lisière d'un grand champ, à 1,5 km à l'ouest de Riverside | 4864, 5920 | KY-163, entrée à l'est (61) | 4867, 5906 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=4864:5920:Site%20F&v=4864,5920,1000) |
| G | dans les bois, à un kilomètre au sud-ouest d'Echo Creek | 2944, 11776 | Echo Creek Road, entrée au sud (63) | 2958, 11779 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=2944:11776:Site%20G&v=2944,11776,1000) |
| H | en pleine forêt, à un peu plus d'un kilomètre au sud de March Ridge | 10192, 14032 | KY-79, entrée au sud (54) | 10206, 14035 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=10192:14032:Site%20H&v=10192,14032,1000) |
| I | au milieu d'un champ, à un kilomètre au nord-ouest de Rosewood | 7648, 10864 | un chemin de terre sans nom, entrée au nord (72, coudée) | 7634, 10861 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=7648:10864:Site%20I&v=7648,10864,1000) |

La longueur de piste est celle du site L ; en S et M, même départ, piste un peu plus longue (sauf I : 54 cases). Le journal du jeu dit
quel endroit a été choisi : ligne `[KnoxVisitor] site: chosen spot X at x,y (from seed)` dans `console.txt`, avec le
centre du site S (pour D : 6832,7360 ; en M et L, le site D est un peu décalé à l'ouest, à cause d'un étang). Un
administrateur peut s'y rendre avec `/teleportto x,y,0`.

<details><summary>Plan de chaque endroit (piste, carrés S, M et L, poste d'écoute)</summary>

<img src="images/site_endroits_A.png" width="360" alt="Plan de l'endroit A, près d'Inferno Road"> <img src="images/site_endroits_B.png" width="360" alt="Plan de l'endroit B, près de Riverside Road">

<img src="images/site_endroits_C.png" width="360" alt="Plan de l'endroit C, près de Pony Trot Road"> <img src="images/site_endroits_D.png" width="360" alt="Plan de l'endroit D, près de la KY-163">

<img src="images/site_endroits_E.png" width="360" alt="Plan de l'endroit E, près de Deer Trail Road"> <img src="images/site_endroits_F.png" width="360" alt="Plan de l'endroit F, près de la KY-163">

<img src="images/site_endroits_G.png" width="360" alt="Plan de l'endroit G, près d'Echo Creek Road"> <img src="images/site_endroits_H.png" width="360" alt="Plan de l'endroit H, près de la KY-79">

<img src="images/site_endroits_I.png" width="360" alt="Plan de l'endroit I, au bout d'un chemin de terre">

*Carré rouge : site L (51 × 51) ; carrés bruns : M et S ; vert : le poste d'écoute (L) ; trait brun : la piste de
terre.*
</details>

Les mods de carte qui recouvrent un de ces endroits : [mods_de_carte.md](mods_de_carte.md) (§ 3, endroit par endroit).

## Les papiers

<img src="images/icones_papiers.png" width="660" alt="Les sept icônes des papiers de l'histoire">

Textes français des sept papiers (`media/lua/shared/Translate/FR/Print_Text.json` de la 0.5.1 ; les tampons et la mise
en page sont dans `Print_Media.json`). Ils sont traduits dans toutes les langues du mod, sauf le chinois, où ils
restent en anglais. Chances dans le butin : [ou-trouver.md](ou-trouver.md#les-papiers-dans-le-butin).

### Programme télé du 14 mars 1954

<img src="images/icone_programme_tele.png" width="64" alt="Programme télé du 14 mars 1954"> Où : comptoirs des cinémas et de leur snack, vitrines et présentoirs des magasins de BD, première vitrine des prêteurs sur gages.

> PROGRAMME TÉLÉ - Dimanche 14 mars 1954 - Chaîne 9, Louisville  
> 9 h 00 : Le bulletin agricole.  
> 9 h 30 : LE CLUB DE L'ESPACE DE L'ONCLE FUSÉE. Cette semaine, l'Oncle Fusée vous montre, page par page, comment construire votre pistolet à rayons d'après les plans du mystérieux Docteur Mardi (Récits palpitants du pistolet à rayons, vol. 1, 25 cents chez votre marchand de journaux).  
> Demandez la permission avant d'emprunter le pistolet de papa ! Et samedi soir, l'Oncle Fusée en personne au ciné-parc Onyx de Rosewood !  
> 10 h 30 : LA FAMILLE MAPLEWOOD. Les Maplewood apportent une tarte aux nouveaux voisins.  
> Dans la marge, au crayon, d'une main d'enfant : « Marche pas. Papa dit qu'il manque deux amplis. »

### Reçu de prêteur sur gages (1984)

<img src="images/icone_recu_preteur.png" width="64" alt="Reçu de prêteur sur gages (1984)"> Où : casiers à armes du bureau du prêteur de Louisville (Scholars Lane) ; étagères des prêteurs.

> PRÊTEUR SUR GAGES - REÇU N° 4471 - 12 mars 1984  
> Objet : pistolet-jouet en métal, rouge et chromé. « De l'armée », selon la cliente.  
> Prêté : 15 dollars. Délai : 90 jours.  
> La cliente dit que son mari, sergent à Fort Knox, l'a rapporté à la maison en 1963, et qu'il ne laissait personne y toucher.  
> Ne marche pas (pas de piles).  
> Non réclamé. Rangé au casier à armes le 11 juin 1984.

### Note de l'armée du 6 juillet 1993

<img src="images/icone_note_armee.png" width="64" alt="Note de l'armée du 6 juillet 1993"> Où : comptoirs des réserves de l'armée et des salles de contrôle, casiers militaires, casiers des tentes ; toujours une dans la caisse J-07 du poste d'écoute.

> DÉPARTEMENT DE L'ARMÉE - FORT KNOX, KENTUCKY  
> NOTE - 6 juillet 1993, 7 h 00 - DIFFUSION RESTREINTE  
> 1. Ressortir des réserves tous les projecteurs XM-58 (copies de l'objet 57-E).  
> 2. Voir le rapport d'essai n° 14 (1962) : sur un vivant, une brûlure, pas mieux qu'un pistolet de service. Sur la chair morte : elle se défait, l'os reste. Conclusion de l'époque : « Personne ne fait la guerre aux morts. »  
> 3. Ils ne servent qu'à une chose. C'est la chose dont on a besoin.  
> 4. Pas assez de cellules en stock. Relancer l'usine de radios de Louisville (commande permanente 58-K, jamais annulée).  
> 5. Les « jouets » saisis le 4 au soir en Zone Juliette suivent le même plan. Personne ne sait pourquoi. Ne posez pas de questions.  
> 6. L'appareil est tombé le 4 au soir. Les premiers morts se sont relevés le même soir. N'en tirez aucune conclusion.

### Rapport de l'armée : Zone Juliette

<img src="images/icone_rapport_juliette.png" width="64" alt="Rapport de l'armée : Zone Juliette"> Où : comptoirs des réserves de l'armée et des salles de contrôle, casiers des tentes de l'armée, bureaux des commissariats ; le lire marque le site sur la carte.

> RAPPORT - 5 juillet 1993, 6 h 10 - POSTE JULIETTE - DIFFUSION RESTREINTE  
> Hier à 22 h 52, pendant les feux d'artifice, un appareil non identifié est tombé sur le poste et s'est cassé en deux. Version publique : « pluie de météores ».  
> Le poste était déjà en place avant la chute. Ce rapport n'a pas à dire pourquoi.  
> Occupants : 5, de la taille d'un enfant de dix ans, en costume et robe à jupons. 1 mort, 3 sous garde, 1 introuvable.  
> Saisi : 1 caisse de « jouets » (pistolets, lames qui s'allument, une boule qui ronronne), marquée PIÈCES À CONVICTION K-7. Et 1 tarte, intacte.  
> Les gars disent que les pistolets marchent. Sur les morts.  
> Occupant manquant : « Junior » (badge trouvé dans l'herbe). Ne pas tirer.  
> Emplacement : voir le croquis joint. Reportez-le sur vos cartes.

### Carnet de bord miniature

<img src="images/icone_journal_bord.png" width="64" alt="Carnet de bord miniature"> Où : seulement dans la caisse K-7 du site (toujours un).

> CARNET DE BORD - POUR LA FAMILLE  
> 22 h 52. Nous sommes arrivés un peu vite, en plein feu d'artifice, au milieu d'un camp de voisins en vert. Le vaisseau s'est cassé en deux. Patron dit que c'était un salut de bienvenue.  
> 23 h 30. Les voisins en vert crient beaucoup. D'autres voisins sortent des bois, lentement. Ils ne répondent pas aux salutations.  
> 0 h 00. Nous avons offert la tarte. Ils ont mangé Cousin à la place.  
> 0 h 10. Le rayon de politesse ne fait pas ce que disait l'Oncle Fusée. Il ne « paralyse » pas. Il ne reste que la charpente. Nous sommes désolés. Nous recommençons.  
> 1 h 40. Junior est parti chercher des voisins polis. Maman a mis la tarte au frais.  
> 2 h 50. Les voisins en vert nous emmènent.

### Badge « Bonjour, je m'appelle »

<img src="images/icone_badge.png" width="64" alt="Badge « Bonjour, je m'appelle »"> Où : seulement dans la caisse K-7 du site.

> BONJOUR, JE M'APPELLE :  
> Junior  
> (écrit à la main, avec beaucoup de soin, en belles lettres de 1955)  
> Au dos, au crayon : « Si je suis perdu, ramenez-moi à la soucoupe, s'il vous plaît. Merci beaucoup ! »

### Cahier de l'opérateur radio

Où : seulement dans la caisse J-07 de la salle radio du poste d'écoute (taille L ; poste construit avec la 0.5.0 ou plus).

> CAHIER DE L'OPÉRATEUR RADIO - POSTE JULIETTE  
> 4 juillet, 19 h 00. Veille. Rien à signaler. Les gars attendent les feux d'artifice.  
> 22 h 40. WHIPPOORWILL 2 : « Contact bas et lent, je le garde. » 22 h 51. Plus rien. Le sergent a vu un parachute. Un seul.  
> 22 h 52. Quelque chose est tombé sur le poste. 23 h 30. Des gens sortent des bois. Ils marchent mal.  
> 5 juillet, 2 h 50. Trois petits passagers sous garde, sur le camion.  
> 14 h 00. Sur 243,0 MHz, une balise bipe, faible, quelque part dans les bois. Pas de voix.  
> 22 h 00. L'hélicoptère ne vient pas. Le sergent Dabney dit qu'il va leur porter de l'eau.  
> 6 juillet, 7 h 00. Message de Fort Knox. Pas recopié ici. 9 h 15. Les passagers ont disparu. Dabney n'est pas revenu.  
> 11 h 40. Le 243,0 bipe toujours. Plus faible.  
> 13 h 05. Ils sont dans le camp. Je ferme le cahier et je prends un fusil.

## Le pilote

Seulement si le mod **Knox Parachute** est actif aussi (depuis Knox Visitor 0.3.0 ; ⏳ pas encore vu en jeu).

- **Qui** : un seul zombie par monde, un aviateur de l'armée : combinaison de vol, casque de vol, plaque d'identité au
  cou, ceinture, chaussures noires (vêtements du jeu, tenue `KV_Pilot`). Le plus souvent un homme (15 % de femmes,
  comme les soldats du site).
- **Où** : pas très loin du site du crash, **derrière le camp, en diagonale**, quand on arrive par la piste (du côté
  opposé à l'entrée et au poste d'écoute), à environ 40 à 60 cases du centre du site (jusqu'à 70 à l'endroit D en taille L). Il naît
  sur la première case libre d'un carré de 13 × 13 cases : de l'herbe ou de la terre en plein air, sans arbre, sans
  rocher, sans eau, hors du site. Ensuite, comme tout zombie, il peut errer.
- **Ce qu'il porte** : à sa mort, son cadavre contient **un parachute plié, prêt à servir**
  (`KnoxParachute.Parachute`), en plus de ses vêtements. Un seul, même s'il meurt en brûlant.
- **Quand** : dès que le site est commencé (sa première case construite) et que sa zone est chargée (un joueur passe
  près). La ligne `[KnoxVisitor] pilot: pilot at x,y` du `console.txt` dit où il est né.
- **Sans Knox Parachute** : pas de pilote (il n'aurait rien à donner). Si Knox Parachute est ajouté plus tard à la
  partie, le pilote vient à son tour. Sans site du crash (option coupée), pas de pilote non plus.
- **Une seule fois par monde** : s'il disparaît (le jeu efface parfois des zombies loin des joueurs), il ne revient pas.

Fonctionnement et preuves : [technique.md](technique.md#le-pilote-030).

## Au bout de la balise

0.5.0 ; vu en jeu en solo le 2026-12-04 (0.5.1) ✅ : voile de Knox Parachute, les 6 objets de la trousse et la balise
posés à l'arrivée du joueur, signal arrêté quand elle est ramassée. Pour la trouver :
[ou-trouver.md](ou-trouver.md#la-balise-du-copilote-2430-mhz).

- **Ce qu'on trouve au point** (une fois par monde) : la voile (le **Parachute à replier**, en vrac, de Knox Parachute si
  le mod est actif, sinon un **drap** du jeu), la trousse en rang du plus grand au plus petit (kit de premiers secours
  militaire, gourde, torche, couteau de chasse, allumettes, sifflet ; objets du jeu) et la **Balise de détresse**
  posée sur la voile. Pas de corps, pas de papier.
- **La Balise de détresse** (0,8 kg) : l'aspect du talkie-walkie de l'Armée américaine. Ce n'est pas une radio : on ne
  peut ni l'allumer ni l'éteindre. Infobulle : « Une balise de détresse de l'armée, réglée sur 243,0 MHz. Peint au
  pochoir sur le boîtier : WHIPPOORWILL 2. »
- **Fin du signal** : dès qu'un joueur a la balise dans son inventaire (ou dans un sac qu'il porte), la chaîne et le
  « chaud et froid » s'arrêtent pour tous, pour de bon (même si on la repose). Ou quand la pile meurt (option).
- **Journal** (`console.txt`) : `beacon: copilot's point for spot X: x,y` (le point, dès la première minute),
  `beacon: copilot's things at x,y` (les objets), `beacon picked up by …`, `battery dead after … days`.
