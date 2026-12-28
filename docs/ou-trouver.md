# Knox Visitor : où trouver le site, les papiers et la balise

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

Le détail de l'ancienne section « Comment l'obtenir » du README : le chemin du joueur, le site du crash (tailles,
camp, zombies, véhicules), les caisses, les papiers dans le butin (chance par meuble, villes, adresses) et la balise
du copilote. **Pas de spoiler sur l'endroit du site ici** : les 9 endroits possibles sont dans
[histoire.md](histoire.md#les-9-endroits-possibles-du-site).

Sommaire : [Le chemin du joueur](#le-chemin-du-joueur) · [Le site du crash](#le-site-du-crash) ·
[La caisse K-7](#la-caisse-k-7-et-les-autres-caisses) · [Les papiers dans le butin](#les-papiers-dans-le-butin) ·
[La balise du copilote](#la-balise-du-copilote-2430-mhz)

## Le chemin du joueur

Il n'y a **ni recette ni butin au hasard** pour le Rayon, la Lame et le Cœur : ils sont **au site du crash**, dans la
caisse « pièces à conviction K-7 ». Le chemin du joueur :

1. trouver le papier **« Rapport de l'armée : Zone Juliette »** dans le butin de l'armée ou de la police (voir
   [Les papiers dans le butin](#les-papiers-dans-le-butin)) ;
2. clic droit dessus > **Inspecter** : à la fin de la lecture, un « ! » rouge et la note « Zone Juliette » se posent
   sur la carte du monde (touche M), dans un cercle rouge de 40 cases autour du camp, avec le message « Zone Juliette
   marquée sur la carte ». Le « ! », la note et le cercle gardent une taille lisible à tous les zooms, jusqu'à la carte
   du comté entier ;
3. aller au site (en voiture jusqu'à la route la plus proche, puis par une piste de terre) et passer les zombies ;
4. arriver à 3 cases de la caisse K-7.

Si le serveur interdit la carte du monde, le personnage dit à voix haute où est le site : « Le rapport place la Zone
Juliette … », suivi d'une description (bois ou champ, distance et direction depuis une ville, route proche). Si
l'option « Site du crash » est coupée, il dit « Les coordonnées de ce rapport ne mènent nulle part. »

## Le site du crash

- **Un seul site par monde**, choisi au début du monde parmi **9 endroits possibles** du comté de Knox, toujours
  dans les bois ou dans les champs, loin des villes, à moins de 110 cases d'une route. Le même monde garde
  toujours le même endroit, même après un arrêt brutal. Les 9 endroits sont dans le [spoiler plus bas](histoire.md#les-9-endroits-possibles-du-site).
- **Il se construit quand on s'en approche**, au fur et à mesure que le jeu charge la carte autour, et chaque case
  une seule fois. Il ne casse jamais une base : une case où un joueur a construit quelque chose reste telle quelle.
- **Une piste de terre de 3 cases** relie la route la plus proche à l'entrée du site : une voiture y passe, et un
  couloir libre la prolonge jusqu'au cratère. Ses bords sont ceux des chemins de terre de la carte (0.4.0) ⏳ : là où
  elle coupe l'herbe en diagonale, des lignes droites, plus de dents en escalier.
- **Un barrage de police à l'entrée de la piste** (0.4.0, version C « Contrôle mixte police-armée », choisie par le
  joueur) ⏳ : là où la piste quitte la route, pour empêcher les curieux de venir voir. Sur la bouche de la piste, une
  ligne de **cônes** (petits cônes sur la piste, cônes hauts sur les bas-côtés) ; sur les bas-côtés seulement, des
  **murets de sacs de sable** et des **barrières de chantier** tournées vers la route ; garés le long de la piste,
  l'avant vers la route, **la voiture de la police d'État du Kentucky** (« Chevalier Nyala de patrouilleurs », celle du
  jeu) et un **pick-up camouflé de l'armée**, tous deux **sans clé** ; **2 policiers** (tenue de la police d'État du jeu)
  et **2 soldats** zombies. **Rien sur la route elle-même**, et les 5 cases de la piste restent ouvertes (des cônes
  seulement, qu'un véhicule renverse) : **le convoi de l'armée peut sortir**. Le barrage tourne avec la piste, aux
  9 endroits et dans les 3 tailles ; là où le raccord est à l'étroit, ce qui ne tient pas est laissé de côté (à A en L,
  le poste d'écoute et son convoi vont jusqu'au bord de la route : pas de véhicules ni de 4e zombie au barrage ; à I en
  S, la piste tourne tout de suite : pas de pick-up). Avec l'option « Zombies du site » à 0, pas de zombie au barrage.
  Depuis la 0.7.2, la voiture de police, le pick-up, le van et l'ambulance ont le **butin** du même véhicule du jeu
  (boîte à gants, sièges, coffre) ; avant, ils étaient toujours vides.
  **Un monde dont le site a commencé avant la 0.4.0 n'a pas de barrage** (voir [Limites connues](technique.md#limites-connues)).
- **Trois tailles** (option de partie, **L par défaut**) :

| Taille | Cases | Zombies (défaut) | Ce qu'on y trouve |
|---|---|---|---|
| **S** « le cordon » | 27 × 27 | 40 | la soucoupe entière (les deux moitiés) et les débris, 3 tentes, grillage de chantier, nids de sacs de sable, une guérite à l'entrée, caisses (dont deux tas au bord du cratère, 0.6.6), projecteurs éteints, 2 véhicules de l'armée |
| **M** « le camp de crise » | 37 × 37 | 80 | en plus : un mirador métallique près du cratère, l'ambulance du jeu (0.4.0, sans clé), une tente de décontamination, une aire pour hélicoptère |
| **L** « le camp de campagne » | 51 × 51 | 120 + 60 au poste | en plus : un barbelé sur piquets autour du cratère, coin repas, deux cabines de WC, point de carburant ; au cratère, la grande moitié et les débris ; à côté, **le poste d'écoute de l'armée** |

- **Le poste d'écoute** (taille L seulement) : grillage haut et portail, salle radio en panneaux militaires olive avec
  un toit plat, paraboles, tentes, parc à véhicules, et la caisse **J-07** de la salle radio. Au bord de
  la piste, sur le bas-côté, hors du couloir et de la porte du camp, **le convoi de l'armée** emporte **l'autre moitié**
  de la soucoupe : un tracteur et une remorque surbaissée, attelés, que l'on peut conduire (voir
  [Le convoi de l'armée](convoi.md#le-convoi-en-jeu)). Dans un monde commencé en 0.1.0, c'est le camion statique de la 0.1.0.
- **Les zombies** : une zone militaire très gardée, donc **pas de civils**, et **tous les types de militaires** (0.4.0,
  demandes du joueur) : 63 % d'armée, 37 % de combinaisons de protection, soit

  | Tenue | Part | Où |
  |---|---|---|
  | soldats dans la **tenue militaire de base du jeu** (casque ou chapeau de brousse 6 fois sur 10) ; en M et L, quelques officiers | 63 % | partout |
  | **combinaison NBC de l'armée**, kaki-olive | 22 % | autour du cratère, là où travaillaient les scientifiques et les médecins |
  | combinaison jaune du jeu | 15 % | au plus près de la soucoupe |

  0.4.1 : les soldats en casque et gilet toujours, et ceux en masque à gaz, de la 0.4.0 laissaient des zombies en
  sous-vêtements ; à la demande du joueur, les soldats portent maintenant la tenue de base du jeu.
  Au poste : presque tous des soldats, des opérateurs radio, des officiers, 2 tireurs en tenue de camouflage ghillie, et
  3 combinaisons (2 kaki, 1 jaune) près de la moitié B. Sur les cadavres : le casque, ou la
  **« Combinaison NBC de l'armée »**, un vêtement du mod, copie de la combinaison du jeu (mêmes protections, bouteille
  d'oxygène comprise) ⏳. **Les zombies de la région** qui naissent ou passent sur le site (et 8 cases
  autour) sont habillés par le jeu, eux aussi, avec les mêmes trois tenues aux mêmes parts : une zone militaire à nous,
  « KV_Site », posée sur le site (0.4.0) ⏳. Seuls ceux qui ont déjà été vus ailleurs gardent leur tenue (un civil qui
  vous suit depuis Rosewood reste un civil). **Plus de zombies nus** (0.4.0) ⏳ : nos zombies sont habillés avant que le
  jeu les note dans sa réserve, et ceux qui naissent sans vêtements sont rhabillés quelques instants plus tard.
- **Les véhicules de l'armée** du site (pick-up et camionnette camouflés, « Chevalier D6 » et « Dash Bulldriver »)
  n'ont **pas de clé** : il faut **faire les fils** (Électricité 1 et Mécanique 2, ou le trait Cambrioleur) ⏳. Depuis
  la 0.4.0, plus d'épave brûlée ni de dortoir brûlé : le site est une zone militaire en ordre.
- **La soucoupe** (et le camion statique des mondes de la 0.1.0) bloque le passage comme un mur ; la masse ne la casse
  pas. Le convoi, lui, est un vrai véhicule.

### Plans du camp

<img src="images/plan_site_l.png" width="760" alt="Plan vu de dessus du site L et du poste d'écoute">

*Plan L « le camp de campagne » (51 × 51 cases), avec la guérite et le mirador, et le poste d'écoute avec la place
du convoi : 120 + 60 zombies (soldats en tenue de l'armée, officiers, combinaisons kaki et jaunes, pas de civils).
Vu de dessus, entrée au sud ; en jeu, le plan tourne avec la piste. Places calculées par le code du mod de la 0.5.0
(`KV_SitePlan.lua`, `docs/outils/readme/plan_site_dump.lua`), zombies compris.*

<details><summary>Plans S et M</summary>

<img src="images/plan_site_s.png" width="640" alt="Plan vu de dessus du site S">

*Plan S « le cordon » (27 × 27 cases), 40 zombies (code de la 0.5.0).*

<img src="images/plan_site_m.png" width="700" alt="Plan vu de dessus du site M">

*Plan M « le camp de crise » (37 × 37 cases), 80 zombies (code de la 0.5.0).*
</details>

### Le camp, la guérite, le mirador, le cratère

Les aperçus `zone_*.png` ci-dessous ont été dessinés avec le code de la 0.1.3 (le numéro est écrit dans l'image) : le
camp est posé par le vrai code du mod avec les tuiles du jeu, mais les véhicules, le camion du poste (avant le convoi
de la 0.2.0) et la soucoupe sont des volumes simples. Ils ne montrent pas le barrage de police (0.4.0) ni les
changements de la 0.5.0 (une seule clôture entre le camp et le poste).

**Le camp, version B « Grillage de Louisville »** (0.1.2, choisie par le joueur le 2026-12-01 après les vidéos du
premier essai en jeu ; modèle : le camp de l'armée du barrage de la Dixie Highway, à l'entrée sud de Louisville, sur la
carte du jeu) :

- **Le cordon** est un grillage de chantier gris à concertina, sans trou ; on ne l'escalade pas. Sur la face de
  l'entrée, un muret de sacs de sable court une rangée derrière, avec un gabion toutes les 3 cases, comme à Louisville ;
  un gabion à chaque coin.
- **L'entrée est une porte de chantier grande ouverte** : 7 cases de large, dans l'axe de la piste, les battants
  rabattus le long du grillage, dehors. Un tracteur avec sa remorque surbaissée et la moitié de la soucoupe (environ
  3,5 cases de large) y passe. Les nids de sacs, les gabions, les cônes et les panneaux restent **de part et d'autre**,
  jamais dans le passage ; il n'y a pas de chicane.
- **Un couloir libre** d'au moins 5 cases va de la piste jusqu'au cratère, à travers la porte : rien dedans (ni tente,
  ni caisse, ni projecteur, ni clôture, ni véhicule). Des **ornières de terre** aux bords irréguliers, avec de la
  boue, montrent que de gros véhicules sont venus jusqu'au cratère. En L, le barbelé autour du cratère s'ouvre aussi
  sur 7 cases, dans l'axe. Le convoi du poste (le tracteur et sa remorque, 0.2.0) est garé dehors, au bord de la
  piste, sans toucher ni la porte ni le couloir : il peut refaire le trajet jusqu'au cratère.
- **Un jerrycan** (0.6.1) attend au pied des fûts du point de carburant (site L) et de ceux du poste d'écoute : 0 à 5 L
  d'essence, tirés quand le site est posé, de quoi faire repartir le convoi (10 à 25 % d'essence à l'arrivée). Il
  n'est posé qu'une fois, sur une case libre, jamais sous un fût.
- **Ce qui faisait faux** dans la 0.1.1 est corrigé : chaque clôture a ses poteaux, ses coins et ses bouts ; les sacs
  de sable font des murets et des nids, plus des tas ; les panneaux sont accrochés au grillage, du bon côté ; plus de
  blocs de béton ni de cônes seuls ; les WC sont dans des cabines bleues ; tables et chaises pliantes au coin repas ;
  la radio est **sur** sa table ; un peu de désordre (déchets, cartons, palettes, pneus) contre les tentes, les caisses
  et les véhicules ; caisses grises usées et fûts vert foncé ; plus de zombie coincé dans un véhicule.

<img src="images/zone_entree.png" width="760" alt="La porte du camp grande ouverte et le couloir en ornières jusqu'au cratère">

*La porte grande ouverte du site L à l'endroit I (entrée au nord, en haut à droite) et le couloir en ornières jusqu'au
cratère, posés par le code du mod avec les tuiles du jeu. Les véhicules, le camion du poste (à la place du convoi de la
0.2.0) et la soucoupe (des modèles 3D) sont dessinés en volumes simples ; sans la lumière du jeu.*

<details><summary>Tout le camp</summary>

<img src="images/zone_camp.png" width="760" alt="Tout le camp du crash et le poste d'écoute, vus de loin">

*Le camp entier, avec la guérite et le mirador, et le poste d'écoute (site L, endroit I), réduit 4 fois.*
</details>

**La guérite et le mirador, version A « Barrage de Louisville »** (0.1.3, choisie par le joueur le 2026-12-02 parmi
trois ; modèle : la guérite et le mirador du même barrage de Louisville, sur la carte du jeu) :

- **La guérite** (S, M et L) : un préfabriqué gris à toit plat de tôle verte, à l'entrée du camp, **à côté du couloir du
  convoi, jamais dedans**. Sa porte (un encadrement sans porte) donne sur le couloir, du côté de la porte du camp ;
  trois fenêtres grillagées, une lampe éteinte au-dessus de la porte. Dedans : une table pliante avec la radio de
  l'armée, une chaise, un casier vide. Elle prend la place d'un des deux nids de sacs de l'entrée ; son projecteur est
  contre la guérite. Quand on entre, le jeu cache le toit.
- **Le mirador** (M et L) : le mirador métallique du barrage de Louisville, recopié case par case, près de l'anneau du
  cratère : des pieds en cadre métallique, **deux volées d'escalier**, une coursive en caillebotis, la **cabine** au
  2e étage (écrans, comptoirs, radio, casier) et un toit plat au 3e. On y monte par l'escalier ⏳ ; de là-haut, on voit
  par-dessus les clôtures, les tentes et les véhicules du camp (la vue ne porte pas plus loin : elle ne dépend pas de
  l'étage dans le jeu). S n'a pas de mirador : son camp n'a pas la place.
- Le couloir du convoi (5 cases) et la porte de 7 cases restent libres ; en L, le pick-up du parc a reculé d'une case.
  **Avec le convoi qui roule** (0.2.0), la guérite et le mirador sont dans le camp et le convoi est garé dehors : au
  moins 3 cases libres entre eux et sa place, quelle que soit la rotation du site, poste en miroir ou non ; leurs
  zombies ne naissent pas contre lui.

<img src="images/zone_batiments.png" width="760" alt="L'entrée du camp avec la guérite grise et le mirador métallique, puis la guérite, le mirador et sa cabine de près">

*L'entrée du site L à l'endroit I avec la guérite et le mirador (réduit 2 fois), puis, au zoom 100 % : la guérite, le
mirador, et le joueur dans la cabine (le jeu cache le toit). Posés par le code du mod avec les tuiles du jeu ; véhicules,
camion et soucoupe en volumes simples ; sans la lumière du jeu.*

**Le cratère, l'aire et la baraque radio** (0.1.2, choisis par le joueur le 2026-12-01 après le premier essai en jeu) :

- **Le cratère « terre retournée »** : la soucoupe a labouré le sol. Une forme irrégulière (ni disque ni losange), de
  la terre retournée avec des mottes d'argile, un bourrelet d'argile projetée surtout devant, un petit cœur brûlé
  presque caché sous la soucoupe, un sillon qui ondule et s'amincit, des cailloux et des branches. Les bords se fondent
  dans l'herbe ; plus de dalle noire ni de dents noires. La forme est la même à chaque chargement et chez chaque joueur.
- **L'aire « plaques d'atterrissage »** (M et L) : une grille d'acier rouillée posée sur de la terre, un anneau de terre
  éclaboussée autour, les coins coupés en biais dans l'herbe, des taches de boue et d'huile. Plus de carré de gravier
  blanc.
- **La baraque radio « panneaux militaires olive »** (L) : les murs de la grande tente militaire du jeu, et un **toit
  plat** sali de suie. Quand on entre, le jeu cache le toit tout seul, comme pour une maison construite par un joueur.

<img src="images/zone_cratere.png" width="640" alt="Le cratère en terre retournée, vu comme dans le jeu">

*Le cratère du site L à l'endroit I, posé par le code du mod avec les tuiles du jeu, vu à la caméra du jeu. Sans la
lumière du jeu et sans la soucoupe 3D (elle couvre le cœur brûlé).*

<details><summary>L'aire et la baraque radio</summary>

<img src="images/zone_aire.png" width="560" alt="L'aire pour hélicoptère : grille rouillée sur de la terre">

*L'aire pour hélicoptère : la grille rouillée du jeu (`industry_01_38`) accrochée sur la terre.*

<img src="images/zone_baraque.png" width="700" alt="La baraque radio en panneaux olive, avec son toit, puis vue de l'intérieur">

*La baraque radio vue du dehors, avec son toit plat ; à droite, le joueur est dedans et le jeu cache le toit.*
</details>

## La caisse K-7 et les autres caisses

Quand un joueur arrive **à 3 cases de la caisse** (au même étage), le serveur lui donne les objets du Visiteur :

| Objet | Combien | Où il arrive |
|---|---|---|
| **Rayon du Visiteur** | un **par compte** en multijoueur ; un par monde en solo | multijoueur : **directement dans l'inventaire**, avec le message « Vous trouvez le Rayon du Visiteur dans la caisse K-7 » ; solo : dans la caisse |
| **Lame du Visiteur** | un par compte en multijoueur ; un par monde en solo | pareil (« Vous trouvez la Lame du Visiteur dans la caisse K-7 ») |
| **Cœur du Visiteur** | **un seul par monde**, même sur un serveur | dans la caisse : le premier qui le prend le garde (voulu) |
| **Carnet de bord miniature**, **Badge « Bonjour, je m'appelle »** | un de chaque | dans la caisse, dès sa pose |
| Cellules des autres mods de la série | 3 à 5, 1 à 2, 1 à 2 | dans la caisse, seulement si le mod est installé (voir [La série](histoire.md#la-série-knox-et-la-promesse-des-années-50)) |

On ne reçoit pas un deuxième Rayon ou une deuxième Lame, même après un arrêt brutal : ce qui est donné est noté dans
les données du site, dans la caisse elle-même et, depuis la 0.7.2, sur sa case : enlever la caisse n'efface plus la liste.

**Les autres caisses du site** (0.5.10, munitions corrigées en 0.5.11) : trois lots de l'armée, posés tour à tour.

| Lot | Contenu |
|---|---|
| **Caisse 1** | fusil d'assaut, un chargeur M16 (vide), une boîte de cartouches 5,56, masque à gaz et 2 filtres, 3 pansements |
| **Caisse 2** | pistolet et son chargeur (vide), une boîte de cartouches 9 mm, gilet pare-balles de l'armée, sac ALICE, corde, 2 barbelés, ruban adhésif, 2 piles |
| **Caisse 3** | casque de l'armée, veste et pantalon de camouflage verts, rangers, 2 bouteilles d'eau, 2 conserves de maïs, lampe torche |
| **Casiers du poste** (L) | 2 pansements, une bouteille d'eau, casque de l'armée, gilet pare-balles |

Sur un site L, cela fait 7 caisses 1, 6 caisses 2 et 6 caisses 3 (essai au banc du 13/12/2026), avant les tas.

**Les tas de caisses au bord du cratère** (0.6.6, choix du joueur : « le cas B avec un butin élevé ») : des tas de
2 × 2 caisses de l'armée (S : 2 caisses par tas), avec le même lot complet, à tour de rôle. Les directions sont
celles des plans, entrée au sud ; en jeu, le plan tourne avec la piste.

| Taille | Tas | Caisses en plus | Caisses du site (lots 1, 2, 3) |
|---|---|---|---|
| **S** | nord-ouest, nord-est | 4 | 8 (3, 3, 2) |
| **M** | nord-ouest, sud-est | 8 | 17 (6, 6, 5) |
| **L** | nord-ouest, nord-est, sud-ouest | 12 | 31 avec le poste (11, 10, 10) |

Un site construit avant la 0.6.6 reçoit ses tas une fois, au premier chargement de la zone, sur les cases restées
vides (pas sur un meuble ou une construction d'un joueur). Une caisse prise ne revient pas.

**Tente médicale** :
2 pansements, des lingettes alcoolisées, une aiguille de suture, des gants chirurgicaux ; **caisse J-07** du poste
(L) : la **Note de l'armée du 6 juillet 1993**, le **Cahier de l'opérateur radio** (0.5.0), 2 piles et une lampe
torche.

## Les papiers dans le butin

<img src="images/ou_trouver.png" width="640" alt="Carte du comté : où trouver les papiers de l'histoire, par type de lieu">

| Papier | Où chercher (meuble) | Villes et lieux | Chance |
|---|---|---|---|
| **Rapport de l'armée : Zone Juliette** (`KnoxVisitor.JulietReport`) : **il mène au site** | comptoirs des réserves de l'armée et des salles de contrôle ; casiers des tentes de l'armée ; bureaux des commissariats | surtout le camp de Knox (Knox Boundary Camp, au nord-est de Valley Station) ; réserves près de Brandenburg et d'Echo Creek ; salles de contrôle sur Station Road, au sud-ouest de Riverside et au sud-ouest de Rosewood ; commissariats de Louisville, Riverside, Rosewood, Brandenburg, Fallas Lake, Irvington, Muldraugh, West Point, et le poste de police de l'aéroport de Louisville | ≈ 3,6 % par comptoir ; ≈ 1,2 % par casier de tente ; ≈ 0,6 % par bureau |
| **Note de l'armée du 6 juillet 1993** (`KnoxVisitor.ArmyMemo`) | comptoirs des réserves de l'armée et des salles de contrôle ; casiers militaires des réserves ; casiers des tentes | mêmes lieux de l'armée ; **toujours une** dans la caisse J-07 du poste d'écoute (site L) | ≈ 2,4 % par comptoir ; ≈ 1,2 % par casier militaire ; ≈ 0,7 % par casier de tente |
| **Programme télé du 14 mars 1954** (`KnoxVisitor.TVListing1954`) | comptoirs des cinémas et de leur snack ; vitrines, présentoirs et réserve des magasins de BD ; 1re vitrine des prêteurs sur gages | cinémas : Louisville, March Ridge, Riverside, Crossroads Mall (sud de Valley Station), snack du ciné-parc de Rosewood ; magasins de BD : Louisville (7e étage), Muldraugh (Perrine St), West Point (6th St), au sud-ouest d'Irvington | ≈ 2,4 % par comptoir de snack et pour le 1er comptoir d'un cinéma (puis ≈ 0,4 %) ; ≈ 1,2 % par vitrine de BD ; ≈ 0,5 à 1 % par présentoir ; ≈ 0,6 % pour la 1re vitrine d'un prêteur |
| **Reçu de prêteur sur gages (1984)** (`KnoxVisitor.PawnTicket`) | casiers à armes du bureau du prêteur de Louisville ; étagères des prêteurs | le bureau : Louisville, Scholars Lane (le seul de la carte) ; prêteurs de Louisville, Rosewood, Brandenburg, Muldraugh | **≈ 4,7 % par casier à armes du bureau** ; ≈ 0,2 % par étagère |
| **Carnet de bord miniature** (`KnoxVisitor.VisitorJournal`) | seulement dans la caisse K-7 (**toujours un**) ; plus dans les laboratoires depuis la 0.1.3 | — | — |
| **Badge « Bonjour, je m'appelle »** (`KnoxVisitor.NameBadge`) | seulement dans la caisse K-7 | — | — |
| **Cahier de l'opérateur radio** (`KnoxVisitor.RadioLog`, 0.5.0) | seulement dans la caisse J-07 de la salle radio du poste d'écoute (**toujours un**, taille L ; seulement sur un poste construit avec la 0.5.0 ou plus : la caisse J-07 d'un poste déjà construit ne change pas) | — | — |

La chance est celle qu'**un** meuble de ce type contienne le papier quand on le fouille, avec le préréglage
*Apocalypse* (rareté « Littérature » 0,6) et l'option du mod à 1 ; chaque meuble fait plusieurs tirages. L'option
« Papiers de l'histoire dans le butin » (0 à 5) multiplie à peu près ces chances ; 0 = jamais. Elle ne change que les
meubles pas encore fouillés, et jamais les caisses du site. Le reste (étagères simples des magasins de BD, greniers,
placards, salons) : ≤ 0,05 % par meuble, ou jamais.

<details><summary>Adresses (plans, rues, coordonnées)</summary>

<img src="images/ou_trouver_camp_knox.png" width="480" alt="Plan : camp de Knox et salle de contrôle de Station Road">

<img src="images/ou_trouver_louisville.png" width="720" alt="Plan : centre de Louisville, prêteurs, magasin de BD, cinéma, commissariat">

<img src="images/ou_trouver_muldraugh.png" width="480" alt="Plan : Muldraugh, commissariat, prêteur et magasin de BD">

<img src="images/ou_trouver_west_point.png" width="480" alt="Plan : West Point, commissariat et magasin de BD">

<img src="images/ou_trouver_rosewood.png" width="720" alt="Plan : Rosewood, commissariats, prêteurs et snack du ciné-parc">

| Lieu | Ville, rue | x, y, étage | Carte en ligne |
|---|---|---|---|
| Réserve de l'armée (camp de Knox) | Dixie Highway, côté Valley Station | 12536, 4240, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=12536:4240:Armee&v=12536,4240,1000) |
| Salle de contrôle | Station Road, côté Valley Station | 12705, 4392, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=12705:4392:Armee&v=12705,4392,1000) |
| Salle de contrôle | sud-ouest de Riverside | 4835, 6279, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=4835:6279:Armee&v=4835,6279,1000) |
| Commissariat | Muldraugh, Wilson St | 10639, 10410, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=10639:10410:Police&v=10639,10410,1000) |
| Poste de police de l'aéroport | est de Louisville | 15546, 2468, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=15546:2468:Police&v=15546,2468,1000) |
| Bureau du prêteur (casiers à armes) | Louisville, Scholars Lane | 12482, 1384, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=12482:1384:Preteur&v=12482,1384,1000) |
| Magasin de BD | Muldraugh, Perrine St | 10757, 10358, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=10757:10358:BD&v=10757,10358,1000) |
| Magasin de BD | West Point, 6th St | 11786, 6879, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=11786:6879:BD&v=11786,6879,1000) |
| Snack du ciné-parc | Rosewood | 8440, 12182, 0 | [ZAP](https://zap-hosting.com/en/tools/project-zomboid/map?m=8440:12182:Cinema&v=8440,12182,1000) |

Sur la carte du jeu (touche M), activez « Noms de rues » et cherchez la rue indiquée. Les coordonnées servent en
mode debug (Téléporter) ou à un admin (`/teleportto x,y,z`).
</details>

Les chances ont été recalculées le 2026-12-04 avec `loot_chance.py` (skill pz-mod-docs) sur `KV_LoreLoot.lua` de la
0.5.1 : rapport ≈ 3,55 % par comptoir, 1,19 % par casier de tente, 0,60 % par bureau ; reçu ≈ 4,71 % par casier à armes
du bureau du prêteur, 0,16 à 0,25 % par étagère. Textes des papiers (spoilers) : [histoire.md](histoire.md#les-papiers).

## La balise du copilote (243,0 MHz)

Vue en jeu en solo le 2026-12-04 (0.5.1) : la balise bipe sur un talkie-walkie réglé sur 243,0 MHz, les affaires du
copilote sont posées au point, et la ramasser arrête le signal ✅ ; pas encore essayée à plusieurs ni rangée dans un
coffre (voir le [CHANGELOG](../CHANGELOG.md)). Quelque part dans les bois (ou, à défaut, dans l'herbe), à **250 à 500 cases du site du crash**, la **balise de
détresse** du copilote de WHIPPOORWILL 2 bipe sur **243,0 MHz**. Le cahier de l'opérateur radio l'entend déjà le
5 juillet. Pour la trouver :

1. **Une radio qui va jusqu'à 243,0 MHz**, allumée (avec une pile) :

   | Radio du jeu | Plage | 243,0 MHz |
   |---|---|---|
   | Talkie-Walkie Premium Technologies (`WalkieTalkie3`) | 25 à 300 MHz | oui |
   | Talkie-Walkie tactique (`WalkieTalkie4`) | 10 à 500 MHz | oui |
   | Talkie-Walkie de l'Armée américaine (`WalkieTalkie5`) | 0,2 à 1 000 MHz | oui |
   | Poste radio nomade de l'Armée américaine (`ManPackRadio`) | 0,2 à 1 000 MHz | oui |
   | Radioamateur Premium Technologies, de l'Armée américaine, artisanale (`HamRadio1`, `HamRadio2`, `HamRadioMakeShift`), posée | 10 à 500, 0,2 à 1 000, 10 à 500 MHz | oui |
   | Radio de bord d'un véhicule à radioamateur : le tracteur du convoi (0.6.1, `HamRadio1`), voitures de police, pompiers, garde forestier | 10 à 500 ou 0,2 à 1 000 MHz | oui, assis dans le véhicule |
   | Radio de bord ordinaire (poste FM d'une voiture) | 88 à 108 MHz | non |
   | Talkie-walkies Toys-R-Mine, ValuTech, artisanal ; radios FM (ValuTech, Premium Technologies, artisanale) | 50 à 200 MHz au plus | non |
   | Télés | 0,2 à 1 000 MHz | non : une chaîne de radio ne va pas aux télés |

2. **Se régler sur 243,0 MHz** : clic droit sur la radio > ouvrir sa fenêtre > « Ajouter un préréglage » à 243,0
   (le curseur avance de 0,2 MHz), puis s'y régler. La chaîne s'appelle « Balise de détresse » ; elle affiche
   « bip... ... bip... ... bip... ».
3. **Chaud et froid** : tant que la radio est allumée sur 243,0 dans votre inventaire (ou en main), posée à 3 cases
   au plus, ou que c'est la radio de bord du véhicule où vous êtes assis (conducteur ou passager), un bip s'affiche au-dessus de votre personnage toutes les 3,5 à 6 secondes, avec un petit bip sonore que
   vous seul entendez. Plus vous approchez, plus il est clair, fort et serré :

   | Distance de la balise | Bip |
   |---|---|
   | plus de 1 500 cases | « ...bip... », gris, très faible |
   | 800 à 1 500 | « ..bip.. ..bip.. » |
   | 300 à 800 | « bip... bip... » |
   | 100 à 300 | « bip. bip. bip. » |
   | 10 à 100 | « BIP BIP BIP » |
   | moins de 10 | « BIP-BIP-BIP » : vous y êtes |

   Il n'y a **pas de direction** : seulement la force. Marchez, et voyez si le bip monte ou descend.
4. **Au bout** : la voile du copilote (pliée en carré, ou en vrac avec Knox Parachute), sa trousse de survie rangée en rang, et la **Balise de détresse**
   (`KnoxVisitor.DistressBeacon`) posée sur la voile. Ramasser la balise, ou l'emporter (même glissée du sol dans un coffre), arrête le signal **pour tout le monde**.

La balise se tait aussi quand **sa pile meurt** : 30 jours de jeu après sa mise en route par défaut, c'est-à-dire le
début de la partie, ou le premier chargement avec la balise pour une sauvegarde plus ancienne (option « Pile de la
balise », 0.5.1). Sans site du crash (option coupée avant la construction), il n'y a pas de balise.

Les 69 points possibles du copilote (`server/KnoxVisitor/KV_BeaconSpots.lua`, faits par `dev/cartes/balise.py`) sont
entre 270 et 480 cases du centre de leur endroit. Ce qu'on trouve au bout : [histoire.md](histoire.md#au-bout-de-la-balise).
