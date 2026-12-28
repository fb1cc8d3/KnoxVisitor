# Knox Visitor : documentation technique

[README du mod (français)](../README.fr.md) · [English README](../README.md) · [Journal des versions](../CHANGELOG.md)

Le README est écrit pour les joueurs. Ce dossier garde le reste, en français : le fonctionnement prouvé dans le code du
jeu (42.22.2), les adresses, les essais, les sources et les outils. Rien n'a été jeté à la refonte publique du README
(2026-12-04) : chaque passage de l'ancien README est dans un de ces fichiers ou au CHANGELOG.

| Fichier | Contenu |
|---|---|
| [guide.fr.md](guide.fr.md), [guide.md](guide.md) (anglais) | guide du joueur, sorti du README en 0.7.2 : le convoi, la balise, le pilote |
| [technique.md](technique.md) | comment ça marche, point par point, avec la preuve dans le code du jeu ; ce que le mod change dans le jeu ; limites connues en détail ; langues |
| [ou-trouver.md](ou-trouver.md) | le chemin du joueur, le site du crash en détail (tailles, camp, zombies, véhicules, plans et aperçus), les caisses, les papiers (chance par meuble, villes, adresses, plans), la balise du copilote |
| [histoire.md](histoire.md) | **spoilers** : l'histoire, les 9 endroits possibles du site (coordonnées, plans), les textes des papiers, le pilote, le bout de la balise |
| [multijoueur.md](multijoueur.md) | qui exécute quoi, ce que règle l'administrateur, tester à plusieurs, état des tests |
| [multijoueur/](multijoueur/) | plan de l'essai à deux des 5 mods (`test_multijoueur.md`, seul avec `deux_jeux.sh` ou avec un ami), hébergement (`hebergement.md`), audit du code (`audit_04-12-2026.md`) |
| [essais.md](essais.md) | dernier essai en jeu, liste des essais, bancs d'essai hors jeu et leurs mutations |
| [sources.md](sources.md) | ressources de tiers, code du jeu vérifié (tableau complet), documentation de la communauté, mods étudiés, outils, recherches, droits |
| [developper.md](developper.md) | organisation du dépôt, installation par lien symbolique, bancs, commandes qui régénèrent modèles, sons et images ; légendes complètes des rendus |
| [soucoupe.md](soucoupe.md) | la soucoupe et le camion en modèles de sprite : repère, découpe par case, Blender (0.2.0), preuves |
| [convoi.md](convoi.md) | le convoi qui roule : pose, attelage, multijoueur, modèles Blender, calibrage FBX, pneus ; le convoi en jeu (texte joueur) |
| [coeur.md](coeur.md) | le Cœur du Visiteur : sa tuile créée en Lua, le serveur, le feu, le multijoueur |
| [mods_de_carte.md](mods_de_carte.md) | les mods de carte qui recouvrent un des 9 endroits (recherche du 2026-12-01) et l'évitement de la 0.2.1 |
| [plan_0.1.md](plan_0.1.md) | cahier des charges de la 0.1.0 (historique : les nombres de zombies ont changé depuis) |
| [outils/](outils/) | scripts des visuels : Rayon, charge et papiers (`outils/visuels/`, avec son [mode d'emploi](outils/visuels/README.md)), Lame (`outils/lame/`), images du README (`outils/readme/`), aperçus de la zone (`outils/zone/`) |
| [images/](images/) | toutes les images du README et de ces pages ; `images/serie/` : vignettes du bandeau de la série (faites par `serie_sync.py`) |
