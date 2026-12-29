# Essai multijoueur des 5 mods Knox (plan pas à pas)

Pour : Knox Visitor 0.5.2, Knox Retro Ray Gun 0.5.2, Knox Ray Saber 0.2.6, Knox Ray Generator 0.2.2,
Knox Parachute 0.1.10, jeu 42.22.2. Écrit le 04/12/2026, revu le 05/12/2026 : essai seul avec deux jeux sur le même
Mac (script `deux_jeux.sh`), libellés des écrans vérifiés, contrôles de Ray Generator 0.2.2 et de Parachute 0.1.9.
Revu encore après l'essai local du 05/12/2026 (serveur dédié et deux jeux sur ce Mac) : les défauts constatés sont
notés à leur étape, avec la version qui les corrige ; ✅ : correction revue en jeu l'après-midi même, ⏳ : pas encore.

Durée : 15 minutes de préparation, puis environ 55 minutes de jeu. Les étapes vont de la plus importante à la moins
importante : si le temps manque, garde la fin pour une autre fois.

Légende : ✅ vérifié dans le code ou les textes du jeu · 🌐 lu sur le web · ⏳ pas vérifié, à voir pendant l'essai.
Les preuves sont dans `hebergement.md` (connexion, serveur) et `audit_04-12-2026.md` (les mods, avant les corrections
du 04/12/2026), même dossier. Les libellés des boutons viennent de `media/lua/shared/Translate/FR/UI.json`.

---

## 1. La mise en place

### 1.1 Ce qu'il faut savoir avant

- **Les mods ne sont pas sur le Workshop : le jeu ne les envoie jamais à l'autre joueur.** Chaque jeu doit avoir
  les 5 mods, avec **exactement les mêmes fichiers**. À la connexion, le serveur compare les fichiers Lua et les
  scripts ; s'ils sont différents, le joueur est expulsé avec « Vous avez été expulsé car vos fichiers du jeu ne
  correspondent pas à ceux du serveur ». S'il manque un mod : « Le Mod "…" n'est pas installé ». ✅
- **Même version du jeu** des deux côtés (42.22.2), sinon la connexion est refusée. ✅
- Le joueur qui rejoint n'a pas besoin d'activer les mods dans son menu : son jeu charge la liste du serveur. ✅
- **« HÉBERGER » lance un 2e programme, le serveur**, sur l'ordinateur de l'hôte. Le jeu de l'hôte n'est qu'un
  joueur comme l'autre. Les lignes du site, du pilote, de la balise et des objets donnés sont donc écrites dans le
  journal **du serveur**, `coop-console.txt`, pas dans `console.txt`. ✅
- **Aucun lien symbolique vers un mod sur l'ordinateur qui héberge.** Le serveur (dédié ou « HÉBERGER ») compare le
  chemin réel du dossier d'un mod et le chemin par lequel il le parcourt ; avec un lien, ils diffèrent, il ne retrouve
  plus les animations du mod (« couldn't find … kp_canopyfall.xml ») et s'arrête au démarrage. Knox Parachute et
  d'autres mods ont des animations. Or tes dossiers `~/Zomboid/Workshop/<Mod>` sont des liens vers les dépôts :
  l'hôte doit jouer sur des **copies** (`deux_jeux.sh preparer`, façons A et B). Le jeu solo ne fait pas ce calcul,
  d'où l'absence de problème jusqu'ici. ✅ (`AdvancedAnimator.loadModMedia` prend `getCanonicalFile`,
  `AdvancedAnimator$1.visitFile` le chemin parcouru, `buildChecksum` lève l'erreur ; vu le 05/12/2026 sur un serveur
  local : arrêté avec des liens, démarré avec des copies.)
- **Si l'hôte quitte, la partie s'arrête pour tout le monde.** Le joueur qui quitte et revient (étape 10), c'est
  donc toujours J2. ✅
- Un jeu lancé avec Steam et un jeu lancé avec `-nosteam` ne peuvent pas jouer ensemble, dans aucun sens. ✅
- Deux jeux Steam du **même compte Steam** ne peuvent pas être sur le même serveur (« already connected »). ✅

Trois façons de jouer à deux. **Seul, prends la A** ; la B si un ami a le jeu.

| Façon | Il faut | État |
|---|---|---|
| **A. Seul : deux jeux sur ce Mac, sans Steam** | ce Mac (16 Go de mémoire, c'est juste), le script `deux_jeux.sh` | ✅ dans le code (`-nosteam`, `-cachedir`, le serveur hébergé garde le dossier du jeu A) ; ⏳ jamais lancé ici |
| **B. « HÉBERGER » sur ce Mac + un ami chez lui** | un ami avec Project Zomboid 42.22.2 sur Steam, ami Steam avec toi | ✅ dans le code ; ⏳ jamais essayé ici (connexion Steam entre deux box) |
| C. Serveur dédié sur ce Mac | plus de réglages à la main | ✅ dans le code ; ⏳ jamais démarré ici. À garder si A et B ne marchent pas : voir `hebergement.md` § 3 et (b) |

### 1.2 Façon A : seul, deux jeux sur ce Mac

Les deux jeux tournent sans Steam, chacun avec son dossier (`~/ZomboidA` pour J1, l'hôte ; `~/ZomboidB` pour J2).
Ton `~/Zomboid` habituel n'est pas touché. Le script `deux_jeux.sh` (même dossier que ce plan) fait le travail ;
les commandes se lancent depuis la racine du dépôt Knox Visitor.

1. **Préparer les deux dossiers** (une fois ; à refaire seulement pour ajouter un mod) :

   ```sh
   sh docs/multijoueur/deux_jeux.sh preparer
   ```

   Il copie les 5 mods de `~/Zomboid/Workshop` dans chaque dossier : les deux jeux ont les mêmes fichiers, le
   contrôle à la connexion passe. **À refaire après chaque changement d'un mod.** Des copies et pas des liens : voir
   § 1.1. Sans Steam, le jeu
   ne lit pas le dossier `Workshop`, seulement `mods` ✅ (`ZomboidFileSystem.getAllModFolders`). Il recopie aussi ta
   langue, tes touches et les options des mods (`options.ini`, `Lua/keysB42.ini`, `Lua/ModOptions.ini`), avec une
   fenêtre de 1280 × 800 au lieu du plein écran.
   Pour tester un autre mod dans la même partie, nomme-les tous :
   `sh docs/multijoueur/deux_jeux.sh preparer KnoxVisitor RetroRayGun PlasmaSaber RayGenerator KnoxParachute <AutreMod>`.
2. **Lancer les deux jeux** (ferme les autres programmes : deux jeux de 3 Go chacun plus le serveur) :

   ```sh
   sh docs/multijoueur/deux_jeux.sh lancer
   ```

   Le jeu A s'ouvre en `-debug`, le jeu B 30 secondes après. Place les deux fenêtres côte à côte. Si elles ne
   tiennent pas : Options > AFFICHAGE ET PERFORMANCES > « Résolution d'écran » plus petite.
   ⏳ Si un jeu montre ton profil habituel (les options ne sont pas passées), lance-le à la main :
   `"$HOME/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/MacOS/JavaAppLauncher" -nosteam -cachedir="$HOME/ZomboidA" -debug &`
   (pareil pour B, avec `ZomboidB` et sans `-debug`).
3. **Jeu A (J1, l'hôte)** : menu principal > **HÉBERGER**. « Nom du compte : » `hote`.
   **Avant de cliquer sur DÉMARRER**, clique sur **« Modifier les réglages ... »**, choisis `servertest` puis
   **« Modifier les réglages sélectionnés »** (ou **« Créer de nouveaux réglages »** avec ce nom). Dans **« Mods
   utilisés par ce serveur : »**, ajoute les 5 mods avec **« Ajouter à la liste un mod installé : »** : `KnoxVisitor`,
   `RetroRayGun`, `PlasmaSaber`, `RayGenerator`, `KnoxParachute`. Laisse vide la liste des objets du Workshop. Le jeu
   se recharge, puis montre les options : règle-les comme au § 2.1, puis enregistre. ✅
   Piège : si tu cliques DÉMARRER avant, le jeu crée un réglage avec **aucun mod**, et le serveur tourne sans eux. ✅
4. « Mémoire du serveur : » **2048** Mo. DÉMARRER. Crée ton personnage. Sans Steam, le compte de l'hôte est déjà
   admin : le jeu passe `-adminusername` au serveur ✅ (`CoopMaster.launchServer`). Vérifie qu'une icône **Admin** est
   dans la barre de gauche ; sinon, `/setaccesslevel "hote" admin` dans le chat.
5. **Tout de suite après**, garde une copie du journal du serveur et lis l'endroit du site (§ 2.3) :

   ```sh
   sh docs/multijoueur/deux_jeux.sh debut
   ```

6. **Jeu B (J2)** : menu principal > **MULTIJOUEUR** > **FAVORIS** > **« Ajouter un serveur »** : « Nom du
   serveur : » `essai`, « IP/Domaine : » `127.0.0.1`, « Port : » `16261`, **ENREGISTRER**. Choisis ce serveur, puis
   **« Ajouter un nouveau compte »** : « Nom d'utilisateur : » `invite` et un mot de passe au choix, puis
   **SE CONNECTER**. Le compte est créé à la première connexion ✅. Libellés ✅ ; ordre exact des écrans ⏳. Accepte la
   fenêtre du pare-feu de macOS si elle s'ouvre ⏳.
7. (Facultatif) Pour avoir aussi les lignes de test de J2 : dans le jeu A, `/setaccesslevel "invite" admin` ; quitte
   le jeu B, puis `sh docs/multijoueur/deux_jeux.sh lancer-b-debug` et reconnecte-toi. Un joueur qui rejoint en
   `-debug` sans être admin est refusé ✅. Devenu admin, J2 est aussitôt invisible : dans le jeu B, `/invisible -false`
   ✅. Un personnage qui existe déjà s'arrête sur « Cliquez pour commencer », même en `-debug` : clique une fois dans la
   fenêtre du jeu B ✅.

Pendant l'essai : la fenêtre sur laquelle tu cliques reçoit le clavier, l'autre continue de tourner. « Mettre en
pause hors de l'écran actif » ne joue pas en multijoueur ✅ (`IngameState`). Le personnage que tu ne diriges pas reste
planté là : l'invincibilité (§ 2.2) le protège. Quand une étape dit « J2 regarde », regarde la fenêtre du jeu B.

### 1.3 Façon B : tu héberges, un ami rejoint de chez lui

**Sur ce Mac (toi = J1)**

1. Prépare des copies des mods pour toi (`sh docs/multijoueur/deux_jeux.sh preparer`, § 1.2) et pour ton ami, dans
   le Terminal (**à refaire après chaque changement d'un mod**) :

   ```sh
   mkdir -p ~/Desktop/mods_knox
   cd ~/Zomboid/Workshop
   for m in KnoxVisitor RetroRayGun PlasmaSaber RayGenerator KnoxParachute; do
     cp -RL "$m/Contents/mods/$m" ~/Desktop/mods_knox/
   done
   cd ~/Desktop && zip -r -X mods_knox.zip mods_knox -x '*.DS_Store'
   ```

   Un autre mod testé dans la même partie s'ajoute à la liste. Envoie `mods_knox.zip` à ton ami (il est privé : ne le
   mets pas en ligne).
2. Dans Steam : Bibliothèque > clic droit sur Project Zomboid > Propriétés > Options de lancement : écris
   `-debug -cachedir=/Users/<ton nom>/ZomboidA` (chemin complet : Steam ne remplace pas `~` ni `$HOME`). Le jeu
   prend alors les copies de `~/ZomboidA/mods`, pas les liens de `~/Zomboid/Workshop` (§ 1.1) ⏳ (Steam avec
   `-cachedir` pas encore essayé).
   Le serveur lancé par « HÉBERGER » passe alors aussi en mode debug, et les mods écrivent leurs lignes de test. ✅
   (Enlève ces options après l'essai.)
3. Lance le jeu **avec Steam** (pas de `-nosteam`). Menu principal > **HÉBERGER**, puis les étapes 3 et 4 de la
   façon A, avec **3072** Mo de mémoire du serveur.
4. En jeu, tape dans le chat (touche T) : `/players` pour voir ton nom exact, puis `/setaccesslevel "TonNom" admin`.
   Vérifie qu'une icône **Admin** est apparue dans la barre de gauche. Pourquoi : en mode Steam, tu te connectes sous
   ton nom Steam, et le serveur ne te donne peut-être pas le rôle admin tout seul ; sans ce rôle, le menu **[KV
   debug]** ne s'affiche pas (Knox Visitor 0.5.1), et le serveur refuserait ses commandes. ✅ (code) / ⏳ (ce que
   montre le jeu).
5. Copie le journal du serveur (§ 2.3) : `cp ~/Zomboid/coop-console.txt ~/Desktop/coop-console_debut.txt`.
6. Échap > **INVITER DES AMIS** > choisis ton ami > **INVITER**. ✅

**Chez ton ami (J2)**

1. Même version du jeu, 42.22.2.
2. Il dézippe `mods_knox.zip` et met les **5 dossiers** dans son dossier `Zomboid/mods/` :
   - sur Mac : `~/Zomboid/mods/KnoxVisitor/42/mod.info` doit exister (pareil pour les 4 autres) ✅ ;
   - sur Windows : `C:\Users\<son nom>\Zomboid\mods\KnoxVisitor\42\mod.info` ⏳ (pas essayé).
   Il ne doit pas avoir une autre copie de ces mods ailleurs.
3. Il lance le jeu **avec Steam, sans `-debug`** (un joueur qui rejoint en `-debug` est refusé s'il n'est pas
   admin ✅), et accepte ton invitation Steam.

### 1.4 Ce qui est vérifié, ce qui ne l'est pas

| Point | État | Source |
|---|---|---|
| Les deux jeux doivent avoir les mêmes mods en local ; aucun envoi de mod hors Workshop | ✅ | `ConnectToServerState.CheckMods`, `ConnectionDetails.writeMods` |
| Contrôle des fichiers à la connexion (somme de contrôle, activé par défaut) | ✅ | `ServerOptions` (`DoLuaChecksum`), `LoginPacket.processServer` |
| Dossiers lus : `<dossier du jeu>/mods/<id>/` toujours ; `Workshop/…` seulement avec Steam | ✅ | `ZomboidFileSystem.getAllModFolders` |
| « HÉBERGER » : mods pris dans `Server/servertest.ini` (`Mods=`), options dans `servertest_SandboxVars.lua` | ✅ | `ServerOptions.init`, `GameServer.main`, `CoopOptionsScreen.lua` |
| Format `Mods=KnoxVisitor;RetroRayGun;PlasmaSaber;RayGenerator;KnoxParachute` (le `\` devant n'est plus utile) | ✅ 🌐 | `GameServer.main` ; [Pine Hosting, B42](https://pinehosting.com/blog/modded-project-zomboid-server-hosting-build-42-install-steam-workshop-mods-fixes) (lu par l'agent de recherche) |
| `-nosteam` coupe Steam même si l'application le demande (`-Dzomboid.steam=1` dans `Info.plist`) | ✅ | `MainScreenState.main` (`zomboid.steam` = 0), `SteamUtils.init` |
| `-cachedir=` change le dossier du jeu ; le serveur hébergé reçoit le même dossier et le même mode Steam | ✅ | `MainScreenState.main`, `ZomboidFileSystem.setCacheDir`, `CoopMaster.launchServer` |
| Journal du serveur hébergé : `<dossier du jeu>/coop-console.txt` ; serveur dédié : `server-console.txt` | ✅ | `CoopSlave.initStreams`, `GameServer.main` |
| Sans Steam, le compte de l'hôte est admin du serveur hébergé | ✅ | `CoopMaster.launchServer` (`-adminusername`, `-adminpassword`) |
| La pause quand la fenêtre perd la main ne joue pas en multijoueur | ✅ | `IngameState` (`getOptionPauseOnFocusloss`, sauté si client ou serveur) |
| Libellés : HÉBERGER, « Modifier les réglages ... », « Modifier les réglages sélectionnés », « Ajouter à la liste un mod installé : », MULTIJOUEUR, FAVORIS, « Ajouter un serveur », SE CONNECTER | ✅ | `Translate/FR/UI.json` (`UI_coopscreen_*`, `UI_ServerSettings_*`, `UI_servers_*`) |
| Un mod atteint par un lien symbolique arrête le serveur au démarrage s'il a des animations (Knox Parachute, par exemple) | ✅ | `AdvancedAnimator.loadModMedia`, `AdvancedAnimator$1.visitFile`, `buildChecksum` ; serveur local du 05/12/2026 |
| Partie hébergée avec Steam : seuls l'hôte et les amis invités entrent | ✅ | `SteamUtils.clientInitiateConnectionCallback` |
| Jeu 42.22 : `/godmod` ne prend plus de nom (`/godmod -true` pour soi) ; pour un autre, `/godmodplayer "nom" -true` | ✅ | serveur local du 05/12/2026 |
| Devenir admin rend aussitôt invisible et fantôme ; l'admin le redevient parfois tout seul ; `/invisible -false` | ✅ | `GameServer.changeRole` ; serveur local du 05/12/2026 |
| Un personnage qui existe déjà s'arrête sur « Cliquez pour commencer », même en `-debug` (un clic) | ✅ | `GameLoadingState.update` ; serveur local du 05/12/2026 |
| Deux jeux sur un Mac : aucun verrou du jeu | ✅ | `MainScreenState.main` |
| Lancer 2 jeux avec `open -n … --args` | ⏳ | — |
| Assez de mémoire (16 Go) pour 2 jeux (3 Go chacun, `-Xmx3072m` dans `Info.plist`) + 1 serveur (2 Go) | ⏳ | — |
| Connexion Steam entre deux box, chemin Windows de l'ami | ⏳ | — |
| Serveur dédié sur Mac (`StartServer.command`, Java du jeu) | ✅ code, ⏳ démarrage | `hebergement.md` § 3 ; [Pindrop](https://pindrop.gg/project-zomboid/dedicated-server) (lu par l'agent) |
| PZwiki (serveur dédié, mods en multijoueur) | ⏳ | page refusée aux robots (403) : non lue |

---

## 2. Les réglages pour un essai rapide

### 2.1 Les options à changer (écran « Modifier les réglages ... »)

| Où | Option | Valeur pour l'essai | Pourquoi |
|---|---|---|---|
| Options du serveur | **PVP** | non | par défaut oui ✅ : un tir de rayon raté sur l'autre joueur le blesserait |
| Options de partie > Zombies | Nombre de zombie | **Faible** | moins de bazar ; les zombies du site suffisent |
| Options de partie > Véhicules | **Utilisation simplifiée** | oui | « Démarrer le moteur » sans clé ni fils ✅ (`ISVehicleMenu.lua:93-94`) : le tracteur n'a pas de clé |
| Knox Visitor | Site du crash (Zone Juliette) | oui | |
| Knox Visitor | Taille du site du crash | **L : le camp de campagne** | le convoi et le poste d'écoute n'existent qu'en L |
| Knox Visitor | Zombies du site du crash | **10** | au lieu de 120 |
| Knox Visitor | Zombies du poste d'écoute | **5** | au lieu de 60 |
| Knox Visitor | Recharge du Rayon du Visiteur (minutes) | **5** | une charge revient vite (le minimum) |
| Knox Visitor | Cœur du Visiteur : énergie sans fin | oui (par défaut) | c'est ce réglage que vérifie l'étape 8 |
| Knox Parachute | Ouverture automatique | oui (par défaut) | |
| Le reste | — | par défaut | |

Si la page « Knox Visitor » n'apparaît pas dans l'écran, ferme le jeu et ajoute ceci dans
`Server/servertest_SandboxVars.lua` (façon A : `~/ZomboidA/Server/` ; façon B : `~/Zomboid/Server/`), à l'intérieur
de `SandboxVars = { … }` ⏳ :

```lua
    VehicleEasyUse = true,
    Zombies = 5,
    KnoxVisitor = {
        SiteEnabled = true,
        SiteSize = 3,
        SiteZombies = 10,
        PostZombies = 5,
        VisitorRayRechargeMinutes = 5,
    },
```

et dans `Server/servertest.ini` : `PVP=false` et `Mods=KnoxVisitor;RetroRayGun;PlasmaSaber;RayGenerator;KnoxParachute`.

### 2.2 Devenir admin, le menu [KV debug]

- Hôte : façon A, admin d'office (§ 1.2, étape 4) ; façon B, `/setaccesslevel "TonNom" admin` (§ 1.3, étape 4).
  Dans les deux cas, le jeu de l'hôte est lancé en `-debug`.
- Le menu : clic droit sur le sol > **[KV debug]** > Saucer, Convoy, Visitor's Core. En solo, il n'apparaît qu'en
  `-debug` ; sur un serveur (« HÉBERGER » compris), seulement pour un admin (Knox Visitor 0.5.1), et le serveur
  revérifie le rôle à chaque commande ✅.
- Si une commande ne fait rien : cherche `debug command refused for` dans `coop-console.txt` (rôle manquant : refais
  `/setaccesslevel`).
- Commandes utiles dans le chat (admin) ✅ :
  - `/teleportto x,y,z` : aller à des coordonnées (exemple : `/teleportto 11426,8413,0`) ;
  - `/teleport "NomJ2" "NomJ1"` : amener J2 près de J1 ;
  - `/godmod -true` (ou `-false`) : **toi** invincible pendant l'essai ; pour J2, `/godmodplayer "NomJ2" -true`. Le
    jeu 42.22 refuse un nom après `/godmod` (il affiche l'aide) ✅ (essai du 05/12/2026) ;
  - `/invisible -false` : **à taper au début, puis à revérifier pendant l'essai**. Un admin est invisible et fantôme
    dès qu'il le devient (`/setaccesslevel` rend aussitôt invisible, `GameServer.changeRole`), et l'admin de l'essai
    l'est redevenu tout seul au bout de quelques minutes ✅ (cause non trouvée). Invisible, il n'est plus dans la liste
    des joueurs des autres : J2 ne le voit pas, ni sa lame ou son sabre allumés, et le jeu coupe ses sons ;
  - `/additem "Nom" Module.Objet nombre` : donner un objet ;
  - `/save` : enregistrer le monde avant de quitter.

### 2.3 Trouver le site

Le serveur choisit l'endroit une seule fois, au premier lancement du monde. Juste après ce premier lancement :

- façon A : `sh docs/multijoueur/deux_jeux.sh debut` (copie dans `~/Desktop/journaux_essai/coop-console_debut.txt`
  et affiche la ligne) ;
- façon B : `grep "chosen spot" ~/Zomboid/coop-console.txt`, après la copie du § 1.3, étape 5.

Tu lis par exemple `[KnoxVisitor] site: chosen spot B at 11440,8416 (from seed)`. **La copie compte** : cette ligne
n'est plus jamais réécrite. Plus tard, `grep "site: plan" coop-console.txt` donne au moins la lettre
(`plan B size L: …`).

| Lettre | Centre du site L | Caisse K-7 (à une case près) |
|---|---|---|
| A | 9904, 10672 | 9907, 10658 |
| B | 11440, 8416 | 11426, 8413 |
| C | 8656, 8992 | 8659, 8978 |
| D | 6821, 7360 | 6818, 7374 |
| E | 6400, 11008 | 6397, 11022 |
| F | 4864, 5920 | 4867, 5906 |
| G | 2944, 11776 | 2958, 11779 |
| H | 10192, 14032 | 10206, 14035 |
| I | 7648, 10864 | 7634, 10861 |

(table du README de Knox Visitor). Le site se construit quand un joueur arrive : attendre quelques secondes.

Les autres lignes qui donnent un endroit (après le passage d'un joueur ; façon A : `~/ZomboidA/coop-console.txt`) :

```sh
grep -E "convoy: tractor|pilot at|copilot's point|copilot's things" ~/ZomboidA/coop-console.txt
```

### 2.4 Les objets à se donner (J1, admin, dans le chat)

Façon A : J1 = `hote`, J2 = `invite`. Façon B : vos vrais noms (`/players`).

```
/additem "J1" Base.WalkieTalkie5 1
/additem "J2" Base.WalkieTalkie5 1
/additem "J1" Base.Battery 2
/additem "J2" Base.Battery 2
/additem "J2" RetroRayGun.RayGun 1
/additem "J2" RetroRayGun.EnergyCell 16
/additem "J2" PlasmaSaber.PlasmaSaber 1
/additem "J2" PlasmaSaber.SaberCell 2
/additem "J2" RayGenerator.RayGenerator 1
/additem "J2" RayGenerator.RayCell 20
/additem "J2" KnoxVisitor.JulietReport 1
/additem "J1" KnoxParachute.Parachute 1
/additem "J1" Base.ElectronicsMag4 1
/additem "J2" Base.ElectronicsMag4 1
```

Le talkie-walkie militaire va de 0,2 à 1000 MHz : il capte 243,0 ✅. Il marche avec une pile.
`Base.ElectronicsMag4` est le « Magazine : Tout savoir sur les groupes électrogènes » : le lire permet de brancher un
générateur (sinon il faut Électricité 3), pour le générateur à rayons comme pour le Cœur.

---

## 3. Les étapes

Pour chaque étape : ce que fait J1 (l'hôte, admin), ce que fait J2, et ce qu'on doit voir. Note ✅ ou ❌ et ce que
tu as vu ; une capture d'écran aide beaucoup (Fn + F10, rangée dans `Screenshots/` du dossier du jeu).
Avant de commencer (J1 tape les trois) : `/godmod -true`, `/godmodplayer "J2" -true` et `/invisible -false`.
Si J2 ne voit plus J1 pendant l'essai, J1 retape `/invisible -false` (§ 2.2).

### Étape 0 — La connexion (5 min)

- **J2** se connecte.
- **On doit voir** : aucun message « Le Mod … n'est pas installé » ni « fichiers ne correspondent pas ». J2 apparaît
  dans le monde.
- **J2** fait un clic droit sur le sol : **pas** de menu [KV debug] (il n'est pas admin). **J1**, lui, l'a.
- Dans le Terminal (façon A ; façon B : `~/Zomboid/coop-console.txt`) :
  `grep "\[KnoxVisitor\]" ~/ZomboidA/coop-console.txt | head -20` montre des lignes
  `core: tile knoxvisitor_core_01_0 …`, `beacon: channel 243.0 MHz registered …`, `site: chosen spot …`.
- [ ] ✅ / ❌ : ……

### Étape 1 — Un seul site pour les deux (5 min)

- **J1** : `/teleportto <centre du site>,0` (§ 2.3), puis `/teleport "J2" "J1"`.
- **Les deux** marchent dans le camp : la soucoupe (moitié A dans le cratère), les tentes, le mirador, le poste
  d'écoute et le convoi un peu plus loin. Choisis un objet précis (une caisse, une tente) et compare les deux vues.
- **On doit voir** : le **même** site, au même endroit, avec les mêmes objets, chez les deux.
- **À noter (point S-1 de l'audit)** : si l'un voit un trou (une tente, une clôture qui manque) et pas l'autre, J2 se
  déconnecte et revient. Le trou reste-t-il ?
- **J2** : clic droit sur le « Rapport de l'armée : Zone Juliette » > Lire. **On doit voir** chez J2 : « Zone Juliette
  marquée sur la carte » et la marque sur sa carte (touche M). J1 n'a rien de nouveau sur sa carte.
- [ ] ✅ / ❌ : ……

### Étape 2 — La caisse K-7 : un Rayon et une Lame pour chacun, un seul Cœur (5 min)

- **J1** va à 3 cases de la caisse « pièces à conviction K-7 » (coordonnées § 2.3). **J2** reste à 15 cases.
- **On doit voir** chez J1 : « Vous trouvez le Rayon du Visiteur dans la caisse K-7 » puis « … la Lame du Visiteur … »
  (au plus quelques secondes) ; le Rayon et la Lame sont **dans son inventaire**. Dans la caisse : **un** Cœur du
  Visiteur, des papiers, des cellules pour les autres mods.
- **J2** s'approche à son tour : il reçoit **son** Rayon et **sa** Lame, avec les mêmes messages.
- **J1** prend le Cœur. **J2** regarde la caisse : **plus de Cœur**, et il n'en revient pas.
- **J1** s'éloigne et revient à la caisse : **aucun** 2e Rayon.
- Dans `coop-console.txt` : `visitor ray for user:J1`, `visitor blade for user:J1`, la même chose pour J2, et une seule
  fois `visitor core for world`.
- [ ] ✅ / ❌ : ……

### Étape 3 — Le tir du rayon vu par l'autre (4 min)

- **J1** tire avec le **Rayon du Visiteur** sur un zombie du site ; **J2** regarde, à moins de 10 cases.
- Puis **J2** tire avec le **pistolet à rayons rétro** (charger : touche « Recharger », avec les cellules d'énergie
  dans l'inventaire) ; **J1** regarde.
- **On doit voir, chez les deux** : le zombie tombe d'un coup et devient un **squelette** ; le cadavre reste squelette.
- **Constaté à l'essai local du 05/12/2026** : chez celui qui regarde, un cadavre normal au lieu du squelette (Rayon
  du Visiteur et pistolet à rayons rétro) ; corrigé en Knox Visitor 0.5.2 ✅ (3 zombies en squelette chez celui qui
  regarde) et Knox Retro Ray Gun 0.5.2 ⏳. Journal de celui qui regarde, en `-debug` :
  `killed by … holding the ray (another player): skeleton here too`.
- Pour compter les tirs, regarder les charges juste après ; avec la visée tenue par un script, le jeu tire tout
  seul.
- **À noter** : l'éclair vert du tir, l'autre le voit-il (point S-4) ? **Constaté le 05/12/2026** : vu du seul tireur ;
  corrigé en Knox Visitor 0.5.2 ✅ (l'éclair vu à chaque tir) et Knox Retro Ray Gun 0.5.2 ⏳. Le
  crépitement de la mort, entendu une ou **deux** fois (point M-1 de l'audit, corrigé : attendu **une seule fois**) ?
  Façon A : les deux jeux jouent le son, baisse le volume de l'un pour écouter l'autre.
- Le Rayon garde ses charges (infobulle : charges et prochaine charge), et une charge revient au bout de 5 minutes de
  jeu.
- [ ] ✅ / ❌ : ……

### Étape 4 — La lame et le sabre allumés (5 min)

- **J1** prend la **Lame du Visiteur** en main et l'allume (touche à droite de M, ou clic droit > Allumer).
  **J2** regarde et écoute.
- **On doit voir** chez J2 : la lame **allumée** dans les mains de J1, le bourdonnement, la lumière. J1 éteint : le
  bourdonnement s'arrête chez J2 aussi (point S-5).
- **J2** insère une cellule dans le **sabre à rayons** (clic droit sur le sabre > Insérer une cellule), le prend en
  main et l'allume. **J1** regarde.
- **Attendu depuis Knox Ray Saber 0.2.5 (problème I-1 de l'audit, corrigé)** : J1 entend le bourdonnement et voit
  la **lame allumée** (au plus une demi-seconde après). J2 éteint : la lame disparaît chez J1. Note ce que tu vois
  (capture d'écran).
- Un coup de lame allumée sur un zombie le tue d'un coup, vu par les deux.
- **Constaté à l'essai local du 05/12/2026** : la charge de la Lame et du sabre restait fausse chez l'autre joueur, et
  le jeu de J2 a écrit une erreur Java (`SyncItemModDataPacket`, `NullPointerException`), une fois, dans la première
  partie ; corrigé en Knox Visitor 0.5.2 et Knox Ray Saber 0.2.6 (la charge part au seul porteur). Knox Visitor :
  ✅ plus aucune erreur en 30 minutes de jeu environ ; ⏳ la charge reçue par le porteur (son infobulle doit compter
  juste). Knox Ray Saber : ✅ la charge arrive au porteur (J2 retire la cellule vide, met une pleine : le serveur
  écrit « cell out 0% » puis « cell in 100% », et le sabre de J2 a chez lui charge = 1) ; ✅ plus aucune erreur
  `SyncItemModDataPacket` en 30 minutes de jeu environ. ⚠️ Mineur : « Retirer » puis « Insérer » mis en file d'un
  coup, la seconde action est annulée ; une action à la fois marche.
- [ ] ✅ / ❌ : ……

### Étape 5 — Le joueur 2 conduit le convoi attelé (6 min)

- Trouver le convoi : `grep "convoy: tractor" coop-console.txt` (ligne `tractor at x,y … hitched`).
  `/teleportto x,y,0` pour J1, puis `/teleport "J2" "J1"`.
- **J2** ouvre la portière du tracteur, s'assied, « Démarrer le moteur », roule doucement 30 mètres, tourne, s'arrête.
- **J1** regarde de côté, puis monte comme passager si c'est possible.
- **On doit voir** chez les deux : le tracteur **et** la remorque (avec la moitié de la soucoupe) avancent ensemble,
  sans saut ni tremblement, et s'arrêtent au même endroit chez les deux.
- (0.5.3) **J2** braque à fond à petite vitesse : vers 65°, « La remorque va se décrocher : redressez ! » s'affiche
  au-dessus du tracteur **chez J2 seulement**. S'il continue, la remorque se décroche chez les deux (règle du jeu) et
  le serveur écrit `convoy: the game unhitched the trailer by itself` ; J2 la réattelle par le menu radial.
- Si le convoi n'est pas là : **J1**, sur un terrain plat et dégagé, clic droit sur le sol > [KV debug] > Convoy >
  « Place army convoy (hitched) here, heading north ».
- [ ] ✅ / ❌ : ……

### Étape 6 — Le pilote et son parachute (4 min)

- Trouver le pilote : `grep "pilot at" coop-console.txt` (il naît derrière le camp, à 40-60 cases du centre).
  Il porte une combinaison de vol et un casque de vol.
- **J2** le tue. **J1** ouvre son cadavre.
- **On doit voir** chez les deux : **un** « Parachute » dans le cadavre. Dans le journal : `pilot down: parachute in his
  inventory`. **J1** le prend (il servira à l'étape 9).
- [ ] ✅ / ❌ : ……

### Étape 7 — La balise sur 243,0 MHz, pour les deux (6 min)

- **Les deux** : clic droit sur le talkie-walkie > ouvrir la radio, mettre une pile, allumer, régler **243,0 MHz**.
- **On doit voir chez chacun, pour lui seul** : « …bip… » au-dessus de sa tête toutes les 3 à 6 secondes, avec un petit
  bip, et la radio qui affiche « bip... ... bip... ... bip... ».
- `grep "copilot" coop-console.txt` donne la place du copilote. **J1** s'y téléporte à 100 cases environ, puis
  marche : le bip devient plus fort et plus serré, jusqu'à « BIP-BIP-BIP ». Au bout : une voile pliée, une trousse
  rangée en rang et la **Balise de détresse**. **J2** reste loin.
- **J1** ramasse la balise. **On doit voir** : dans la minute de jeu, le bip s'arrête **chez les deux**, même chez J2 qui
  est loin. Journal : `beacon picked up by J1: the signal stops for everyone`.
- **Constaté sur le serveur dédié (05/12/2026)** : la clé `IGUI_KV_BeaconChannel` s'affichait au lieu du nom de la
  chaîne ; corrigé en Knox Visitor 0.5.2 : sur un serveur qui n'a pas les textes du mod, nom et texte en anglais
  (« Distress beacon », « beep... ... beep... ... beep... »). ✅ le nom ; ⏳ le texte de la radio (la balise avait été
  ramassée dans la partie de l'essai).
- **Depuis la 0.5.4** : la chaîne et le texte sont dans la **langue du serveur**, chez les deux joueurs (« Balise de
  détresse » sur un serveur français). Serveur dédié : sa langue est celle de Java ; lancez-le avec
  `-Duser.language=fr -Duser.country=FR` (journal : « translator: language is FR »). Une langue que le mod n'a pas
  donne l'anglais. ✅ vu le 06/12/2026 : serveur dédié en français, espagnol et allemand, partie hébergée en français.
- [ ] ✅ / ❌ : ……

### Étape 8 — Le générateur à rayons et le Cœur dans la même maison (5 min)

- Les deux lisent d'abord le magazine des groupes électrogènes (clic droit > Lire).
- Dans une maison : **J2** pose le générateur à rayons par terre, puis clic droit > Générateur > **Brancher**, puis
  Générateur > **Insérer des cellules** > Remplir, puis Générateur > **Allumer**.
- **J1** pose le **Cœur du Visiteur** **dans la même maison**, le branche et l'allume.
- **On doit voir** chez les deux : les mêmes modèles (le bocal, l'orbe), la même charge dans Générateur > Infos, la
  lumière dans la maison, le Cœur qui reste plein (Infos).
- **Nouveau en Ray Generator 0.2.2** : restez 2 minutes dans la maison. **Aucune fatigue ne monte**, et la fenêtre
  d'infos du générateur à rayons n'a **pas d'avertissement de fumées**. (Jusqu'à la 0.2.1, chaque mod comptait la
  machine de l'autre comme un générateur qui fume : la maison restait toxique.)
- [ ] ✅ / ❌ : ……

### Étape 9 — Le saut en parachute vu par l'autre (6 min)

- **J1** porte le parachute (clic droit > Porter) et enlève l'invincibilité : `/godmod -false`.
- **J1** : `/teleportto 12633,1976,0` (au pied du parking à étages de Louisville), `/teleport "J2" "J1"`, puis
  `/teleportto 12633,1976,9` (le toit). J2 n'est pas admin : c'est J1 qui l'amène (jusqu'au 05/12/2026, ce plan lui
  faisait taper `/teleportto`, refusé à un joueur sans rôle).
- **J2** sort dans la rue et lève les yeux vers le toit.
- **J1** s'approche de la rambarde et **maintient E** une demi-seconde : il enjambe et tombe, la voile s'ouvre
  (« Voile ouverte ! »), il se dirige avec les touches de déplacement, se pose.
- **On doit voir** chez J2 : J1 en l'air sous sa voile, bras tendus vers elle, qui descend doucement (pas de saut, pas de
  disparition), le son de l'ouverture et du vent, l'atterrissage. Chez J1 : **aucune blessure** ; dans l'inventaire,
  « Parachute à replier ».
- **Nouveau en Knox Parachute 0.1.9** : chez les deux, **aucune tache noire sur le sol** pendant la descente, surtout
  au-dessus du 2e étage.
- **Constaté à l'essai local du 05/12/2026** : chez celui qui regarde, la voile avec des suspentes vides (le corps du
  parachutiste n'était pas dessiné), puis le parachutiste qui glissait de 4,5 cases au sol après l'atterrissage ;
  corrigé en Knox Parachute 0.1.10. ✅ Chez celui qui regarde, la copie du sauteur glisse pendant la descente (environ
  0,8 case par seconde), sa case suit l'étage en l'air, et elle se pose au même point que chez le sauteur, sans
  glissade après. Le corps est déduit de la case courante (✅ par le journal) ; ⏳ aucune image vue de jour.
- **J1** remet l'invincibilité : `/godmod -true`.
- [ ] ✅ / ❌ : ……

### Étape 10 — Le joueur qui revient (3 min)

- **J2** quitte la partie (Échap > Quitter) et revient (façon A : MULTIJOUEUR > FAVORIS > `essai` > SE CONNECTER).
  Jamais J1 : si l'hôte quitte, la partie s'arrête.
- **On doit voir** : il a toujours son Rayon et sa Lame ; à la caisse K-7, rien de plus ; la balise ramassée reste
  muette ; le Cœur et le générateur sont toujours là.
- Avant d'arrêter : `/save`, puis J2 quitte, puis l'hôte.
- [ ] ✅ / ❌ : ……

---

## 4. Les journaux à m'envoyer

### 4.1 Où ils sont

| Qui | Façon A (2 jeux sur ce Mac) | Façon B (HÉBERGER + un ami) | Serveur dédié |
|---|---|---|---|
| Serveur | `~/ZomboidA/coop-console.txt` | `~/Zomboid/coop-console.txt` | `~/Zomboid/server-console.txt` |
| Joueur 1 (toi) | `~/ZomboidA/console.txt` | `~/Zomboid/console.txt` | `~/Zomboid/console.txt` |
| Joueur 2 | `~/ZomboidB/console.txt` | chez l'ami : `~/Zomboid/console.txt` (Mac) ou `C:\Users\<son nom>\Zomboid\console.txt` (Windows ⏳) | chez lui, pareil |
| Réglages utilisés | dans `~/ZomboidA/Server/` | `~/Zomboid/Server/servertest.ini` et `servertest_SandboxVars.lua` | `~/Zomboid/Server/` |

Ces fichiers sont **réécrits à chaque lancement** ; les anciens partent dans `Logs/logs_<date>/` ⏳.
Copie-les **juste après l'essai**, avant de relancer le jeu :

- façon A : `sh docs/multijoueur/deux_jeux.sh journaux` (tout va dans `~/Desktop/journaux_essai`) ;
- façon B :

  ```sh
  mkdir -p ~/Desktop/journaux_essai
  cp ~/Zomboid/console.txt ~/Desktop/journaux_essai/joueur1_console.txt
  cp ~/Zomboid/coop-console.txt ~/Desktop/journaux_essai/serveur_coop-console.txt
  cp ~/Desktop/coop-console_debut.txt ~/Desktop/journaux_essai/
  cp ~/Zomboid/Server/servertest.ini ~/Zomboid/Server/servertest_SandboxVars.lua ~/Desktop/journaux_essai/
  ```

  et ton ami t'envoie son `console.txt`.

Ajoute tes notes (✅ / ❌ de chaque étape) et les captures d'écran. Le fichier `servertest.ini` peut contenir des mots
de passe : regarde-le avant de le partager ailleurs qu'ici. Façon B : enlève `-debug -cachedir=…` des options de lancement de
Steam après l'essai (la façon A ne touche pas à Steam).

### 4.2 Les lignes qui m'intéressent

Toutes les lignes des mods (façon A ; façon B : `~/Zomboid/coop-console.txt`) :

```sh
grep -n -E "\[(KnoxVisitor|RetroRayGun|PlasmaSaber|RayGenerator|KnoxParachute)\]" ~/ZomboidA/coop-console.txt
```

Les erreurs (dans les 3 fichiers) :

```sh
grep -n -i -E "error|exception|stack trace|attempted index" ~/ZomboidA/coop-console.txt | head -50
```

| Ligne | Fichier | Ce qu'elle dit |
|---|---|---|
| `[KnoxVisitor] site: chosen spot X at x,y` | serveur | l'endroit du site (premier lancement seulement) |
| `[KnoxVisitor] site: plan X size L: … squares, … zombies` | serveur | le site prévu (à chaque lancement) |
| `[KnoxVisitor] site: visitor ray for user:…`, `visitor blade for user:…`, `visitor core for world` | serveur | objets donnés à la caisse K-7 |
| `[KnoxVisitor] site: convoy: tractor at x,y and trailer at x,y heading …, hitched` | serveur | le convoi posé et attelé |
| `[KnoxVisitor] site: convoy: the game unhitched the trailer by itself (…), driver …` | serveur | la remorque du convoi s'est décrochée (0.5.3) |
| `[KnoxVisitor] convoy: warning IGUI_KV_ConvoyTooTight at … degrees` (ou `IGUI_KV_ConvoyReverse`) | joueur qui conduit | le message du convoi (0.5.3) |
| `[KnoxVisitor] site: debug command refused for …` | serveur | commande [KV debug] refusée (rôle admin manquant) |
| `[KnoxVisitor] pilot: pilot at x,y` puis `pilot down: parachute in his inventory` | serveur | le pilote né, puis tué |
| `[KnoxVisitor] beacon: channel 243.0 MHz registered`, `copilot's point …`, `copilot's things at …`, `beacon picked up by …` | serveur | la balise |
| `[KnoxVisitor] dress: …`, `site sweep: … naked …` | serveur | zombies rhabillés ; à chaque minute avec les mêmes nombres = point S-2 de l'audit |
| `[KnoxVisitor] ray: …`, `[KnoxVisitor] blade: …` (avec `isClient=` / `isServer=`) | les deux | tirs et lames, en `-debug` seulement ; chez celui qui regarde (0.5.2) : `ray: zombie … killed by … holding the ray (another player): skeleton here too` |
| `[KnoxVisitor] convoy drive: …`, `convoy enter: …` | joueur qui conduit | seulement en `-debug` (J2 : seulement s'il est admin, § 1.2 étape 7) |
| `[RetroRayGun] …`, `[PlasmaSaber] …`, `[RayGenerator] cells in: …` | les deux | en `-debug` seulement |
| `[KnoxParachute] open #… by …, N player(s) told`, `land #…` | serveur | le saut, et combien de joueurs ont été prévenus |
| `ERROR`, `STACK TRACE`, `attempted index` | les trois | une erreur Lua : le plus important à m'envoyer |

Envoie-moi les fichiers entiers plutôt que des morceaux : je chercherai moi-même.
