# Knox Visitor : multijoueur

[← Index de docs](README.md) · [README du mod](../README.fr.md) · [English README](../README.md)

L'ancienne section « Multijoueur » du README en entier : qui exécute quoi, ce que règle l'administrateur, comment
tester à plusieurs, l'état des tests. Le README garde la version courte. Le dossier [multijoueur/](multijoueur/)
contient les documents de l'essai à deux :

| Fichier | Contenu |
|---|---|
| [multijoueur/test_multijoueur.md](multijoueur/test_multijoueur.md) | le plan pas à pas de l'essai à deux joueurs des 5 mods de la série, seul (deux jeux sur ce Mac) ou avec un ami : mise en place, réglages, étapes, journaux |
| [multijoueur/deux_jeux.sh](multijoueur/deux_jeux.sh) | le script de l'essai seul : prépare `~/ZomboidA` et `~/ZomboidB`, lance les deux jeux sans Steam, copie les journaux |
| [multijoueur/hebergement.md](multijoueur/hebergement.md) | héberger, rejoindre, serveur dédié, deux instances sur un Mac (jeu 42.22.2) |
| [multijoueur/audit_04-12-2026.md](multijoueur/audit_04-12-2026.md) | l'audit du code multijoueur des 5 mods (2026-12-04) ; ses points M-1 et M-3 sont corrigés en 0.5.1 ; le point S-4 (éclair chez l'autre), vu à l'essai local du 2026-12-05, en 0.5.2 |

## Ce qui est partagé

**Un seul crash pour tout le serveur**, partagé par tous les joueurs : même endroit, même soucoupe, mêmes zombies,
même caisse K-7. Chaque compte reçoit quand même **son** Rayon et **sa** Lame (directement dans son inventaire, en
arrivant à la caisse), et il n'y a qu'**un Cœur par monde**, dans la caisse. Chaque lecteur du rapport a la marque sur
sa propre carte. La guérite et le mirador, étages, escaliers et toits compris, sont posés par le
serveur : un joueur qui arrive plus tard les voit en entier.

**Essayer à deux** : le plan pas à pas des 5 mods de la série (mise en place, réglages, étapes, journaux) est dans
[docs/multijoueur/test_multijoueur.md](multijoueur/test_multijoueur.md) ; l'audit du code du 2026-12-04 dans
[docs/multijoueur/audit_04-12-2026.md](multijoueur/audit_04-12-2026.md). Fait une première fois le 2026-12-05, seul :
un serveur dédié et deux jeux sur le même Mac (voir [État des tests](#état-des-tests)).

## Qui exécute quoi

| Quoi | Qui l'exécute |
|---|---|
| Endroit, construction du site, sols, clôtures et panneaux, toits de la baraque et de la guérite, mirador (étages et escaliers), zombies, soucoupe, camion, véhicules, barrage de police (0.4.0) | le **serveur**, qui envoie tout aux joueurs |
| Convoi : pose, état de départ, **attelage** | le **serveur** ; l'attelage part chez tous les joueurs connectés, et un joueur qui arrive plus tard le reçoit à sa connexion (`VehicleTowingState`, prouvé dans le jar : [docs/convoi.md](convoi.md#multijoueur)) |
| Conduite du convoi | le jeu de celui qui conduit (comme tout véhicule du jeu) ; le décrochage de la remorque aussi (règle du jeu), puis le serveur dételle chez tout le monde ; le message de la 0.5.3 ne s'affiche que chez le conducteur, et le serveur note chaque décrochage dans son journal ✅ |
| Dons de la caisse K-7 | le **serveur** (message chez ce joueur seul) |
| Mort d'un zombie (Rayon, Lame), squelette (Rayon) | le **serveur** décide de la mort ; le serveur et le tireur posent le squelette d'après leur coup ; les autres joueurs, d'après le tueur du paquet de mort, s'il tient le Rayon (0.5.2 ; avant, cadavre normal chez eux) ✅ |
| Désintégration (tirage sur 100) | chaque côté, même résultat : calculé sur l'identifiant réseau du zombie seul (0.5.2 ; avant, les dégâts du coup, différents chez le tireur et au serveur) ✅ |
| Charges du Rayon, charge de la Lame | le **serveur** (envoyées au joueur, même arme dans un sac) ; la charge de la Lame part à son seul porteur, commande `bladeCharge` (0.5.2 ; avant, `syncItemModData` à tous les joueurs proches) : ✅ plus d'erreur Java, ✅ charge reçue par le porteur (18/12/2026, dédié et hébergé) |
| Allumer / éteindre la Lame | le joueur, relayé par le serveur aux voisins ; prise dans une caisse où elle était restée allumée, elle s'éteint des deux côtés (0.7.2 : le serveur à la prise en main, le joueur en regardant son inventaire) |
| Bourdonnement de la lame | le jeu du porteur seul (`emitter:playSound`), que le jeu relaie aux joueurs proches, extinction comprise ✅ (0.7.4) ; volume réglé par le porteur, 0 = personne ne l'entend |
| Bruits d'allumage et d'extinction de la Lame (0.7.4) | le jeu du porteur (`character:playSound`), relayé aux joueurs proches ✅ |
| Sons des rampes et du treuil (0.7.4) | chaque jeu proche joue les siens, d'après l'état reçu ; rien ne part sur le réseau ✅ |
| Éclairs, lumière de la lame | chaque joueur ; l'éclair du tir d'un autre joueur à `OnWeaponSwing` (0.5.2 ; avant, seul le tireur le voyait) ✅, sauf s'il pousse en visant (0.7.2) ⏳ |
| Cœur : plein, fumées, rallumage, retour après un incendie | le **serveur** |
| Fenêtre d'infos du Cœur, infobulles, curseur de la masse | chaque joueur, affichage seulement ; la masse est aussi refusée par le serveur |
| Marque sur la carte | le joueur demande, le serveur répond seulement s'il a le rapport |
| Butin des papiers | le **serveur** |
| Pilote (0.3.0) : choix de la case, création, parachute à sa mort | le **serveur** ; les joueurs reçoivent le zombie (avec sa tenue) et son cadavre (avec son inventaire) par le jeu ; le fichier `server/` s'arrête chez eux |
| Balise (0.5.0) : chaîne 243,0 MHz, point du copilote, objets, balise trouvée, pile | le **serveur** ; chaque ligne de l'émission part à tous les joueurs (paquet `WaveSignal` du jeu), l'état de la balise à chaque changement et à un joueur qui arrive ; nom de la chaîne et texte dans la langue du serveur, en anglais s'il n'a pas les textes du mod (serveur dédié, 0.5.2) : ✅ nom, ⏳ texte |
| « Chaud et froid » : bip au-dessus du joueur, petit bip sonore | chaque joueur, pour lui seul |
| Menu de debug | le joueur demande ; le serveur vérifie les droits d'administrateur |

Options « Un tir tue » (Rayon) ou « Un coup tue » (Lame) désactivées : un zombie contrôlé par le jeu d'un autre joueur et tué
par les dégâts ordinaires peut manquer dans les « Zombies tués » de qui l'a tué, jusqu'à la prochaine connexion. C'est le
jeu, avec toutes ses armes ; le serveur compte juste.

Crépitement d'un zombie tué au Rayon : chaque joueur, pour lui seul, depuis la 0.5.1 (`getFreeEmitter` +
`playSoundImpl` ; avant, le jeu le relayait et on l'entendait deux fois à deux).

## Pour l'administrateur

- `Mods=KnoxVisitor` dans `Zomboid/Server/<nom du serveur>.ini` et `WorkshopItems=3851398407` ;
  options de partie dans les SandboxVars du serveur, page « Knox Visitor ».
- Anti-triche : rien à régler (le mod ne déplace ni ne téléporte personne).
- **Conseillé : `SaveWorldEveryMinutes` au-dessus de 0** (0 par défaut, vérifié : `ServerOptions`, 42.22.2). Sinon,
  après un plantage du serveur, le retour du Cœur après un incendie peut être perdu (voir [Limites connues](technique.md#limites-connues)).
- Le menu « [KV debug] » demande les droits d'administrateur, même sur un serveur lancé en `-debug`.
- Options de remorquage du serveur (`DisableVehicleTowing`, `DisableTrailerTowing`, `DisableBurntTowing`, toutes à
  `false` par défaut) : le treuil du convoi les suit, comme le menu du jeu ; le tracteur et la remorque du convoi se
  rattellent toujours (0.6.1). Une option changée en cours de partie (`changeoption`) ne vaut que sur le serveur
  jusqu'à `reloadoptions` (ou une reconnexion des joueurs) : le serveur refuse quand même ce qu'elle interdit.

## Tester à plusieurs

**Tester à plusieurs** : « Héberger » depuis le menu (vrai serveur ; l'hôte est administrateur et l'anti-triche est
coupé), puis un **deuxième ordinateur** qui rejoint la partie (copier `mod/Contents/mods/KnoxVisitor` dans son
`Zomboid/mods/`). Seul : deux jeux sur ce Mac, sans Steam, avec
[multijoueur/deux_jeux.sh](multijoueur/deux_jeux.sh) (plan, § 1.2). Suivre les
étapes 28 à 33 de « À essayer en jeu » dans le [CHANGELOG](../CHANGELOG.md) et lire le `console.txt` de chaque
ordinateur.

Le plan complet : [multijoueur/test_multijoueur.md](multijoueur/test_multijoueur.md).

## État des tests

**État** (0.5.2) : **un premier essai multijoueur réel a eu lieu le 2026-12-05**, avec la 0.5.1 : un serveur dédié et
deux jeux lancés sur le même Mac, sans Steam, pilotés par un mod d'essai (plan :
[multijoueur/test_multijoueur.md](multijoueur/test_multijoueur.md)). Vus ✅ chez les deux joueurs : la connexion, le
même site, la caisse K-7 (un Rayon et une Lame par compte, un seul Cœur), la Lame allumée de l'autre, le convoi conduit
par le joueur 2, le Cœur et le générateur à rayons dans la même maison, le retour d'un joueur déconnecté. Cinq défauts
trouvés, **corrigés en 0.5.2** et revus en jeu l'après-midi même, sur le même banc (aucune erreur Lua des mods dans
les trois journaux) :

1. ✅ le zombie tué au Rayon restait un cadavre normal chez les autres joueurs (squelette chez le seul tireur) ;
   l'après-midi, 3 zombies tués par J1 sont en squelette chez J2, chez J1 et au serveur ;
2. ✅ le tirage de la désintégration différait entre le tireur et le serveur (les dégâts entraient dans le calcul) ;
   l'après-midi, 53, 2 et 4 des deux côtés, et le même résultat chez J2 ;
3. ✅ l'éclair vert du tir n'était vu que du tireur ; l'après-midi, J1 voit l'éclair à chaque tir de J2 ;
4. sur le serveur dédié, la balise affichait la clé `IGUI_KV_BeaconChannel` au lieu du nom de la chaîne ; ✅ le nom
   est « Distress beacon » ; ⏳ le texte de l'émission (balise déjà ramassée dans cette partie) ;
5. la charge de la Lame partait à tous les joueurs proches (fausse chez eux, et une erreur Java
   `SyncItemModDataPacket` chez le joueur 2, une fois, dans la première partie) ; ✅ plus aucune erreur en 30 minutes
   de jeu environ ; ⏳ la charge reçue par le porteur (restée pleine).

Les 3 zombies du point 1 ont été tués par de vrais tirs (on avait d'abord cru à des coups de crosse) : avec la visée
tenue par le script d'essai, le jeu tire tout seul, et la partie d'essai recharge vite. Par prudence, la 0.5.2 ne compte
jamais un coup de crosse donné le Rayon en main comme un tir (`isDoShove`, le même test que le jeu) ; 2e essai vers
17 h : ✅ 3 tirs sur 3 tuent avec squelette, les charges baissent (6, 5, 4, 3).

Le soir du 2026-12-05 (0.5.3), sur le même banc : ✅ partie hébergée (le Rayon de l'hôte tue côté serveur, l'invité
voit le squelette), ✅ coup de crosse toujours donné à mains nues (`Base.BareHands`), ✅ message du convoi chez le seul
conducteur, sur serveur dédié et en partie hébergée ([CHANGELOG](../CHANGELOG.md), 0.5.3).

Le 2026-12-06 (0.5.4) : ✅ la balise parle la langue du serveur, chez tous les joueurs : serveur dédié en français,
en espagnol, en allemand (anglais : le mod n'a pas l'allemand), partie hébergée en français. Un serveur ne charge pas
les traductions des mods ; il lit nos fichiers `Translate` lui-même. La langue d'un serveur dédié est celle de Java :
ajoutez `-Duser.language=fr -Duser.country=FR` (ou `es`/`ES`…) à sa ligne de lancement (`options.ini` n'y fait rien).

Détail : [CHANGELOG](../CHANGELOG.md) (0.5.2) et [technique.md](technique.md#le-rayon-du-visiteur). Restent ⏳ aussi :
les sons (crépitement entendu une seule fois, bourdonnement de la Lame), pas vérifiés à l'essai.

En solo, la 0.5.1 a été essayée le 2026-12-04 (site, convoi, caisse K-7, balise : voir le
[CHANGELOG](../CHANGELOG.md)). Hors jeu, `dev/test_effect.lua`, `dev/test_blade.lua` et `dev/test_balise.lua` rejouent
quatre des cinq défauts de l'essai local (tous sauf l'éclair, 0.5.2), et le banc `dev/test_site.lua` simule un serveur et 2 joueurs (site L entier, convoi attelé vu par les deux joueurs et par un 3e qui se connecte après, caisse K-7,
objets dans l'inventaire de leur propriétaire, toit de la baraque, guérite et mirador vus par les joueurs connectés et
par un joueur arrivé après la construction ; 0.4.0 : le barrage de police, ses véhicules et ses zombies, vus par un
joueur connecté et par un joueur arrivé plus tard). ⏳ Après un redémarrage du serveur, l'attelage devrait revenir tout seul
(`tryReconnectToTowedVehicle`) : à confirmer.

Corrigé en 0.5.1 après l'audit (voir le [CHANGELOG](../CHANGELOG.md)) : le crépitement en double ; le menu [KV debug]
caché à un joueur `-debug` qui n'est pas administrateur ; les refus (décharger le Rayon, la masse sur le Cœur ou la
soucoupe) refaits par le serveur dans `serverStart`, `animEvent` et `complete`.
